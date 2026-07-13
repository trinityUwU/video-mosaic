#!/usr/bin/env bash
# Découpe une vidéo en scènes (bornes détectées par coupure), extrait les frames de
# chaque scène pour couvrir son animation complète, et assemble mosaïques par scène
# + une mosaïque d'index (1ère frame de chaque scène).
set -euo pipefail

PROJECT_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOG_FILE="${PROJECT_ROOT}/logs/video-mosaic.log"
INTRA_SCENE_FPS=6

log() {
  local level="$1"; shift
  echo "$(date '+%Y-%m-%d %H:%M:%S') [${level}] $*" | tee -a "$LOG_FILE"
}

usage() {
  cat <<EOF
Usage: $(basename "$0") -i <video> [-m mode] [-t threshold] [-c cap] [-f fps] [-g cols x rows] [-w thumb_width] [-o output_dir]

  -i  chemin de la vidéo source (obligatoire)
  -m  mode d'extraction: scene (défaut) | fps
      scene: détecte les bornes de chaque scène, extrait toutes les frames de son
             animation (jusqu'à -c), une arborescence + mosaïque par scène
      fps:   une frame toutes les 1/fps secondes sur toute la vidéo, sans découpage
  -t  seuil de détection de coupure, 0-1 (défaut: 0.03, mode scene uniquement)
      plus bas = plus sensible = plus de scènes détectées
  -c  nb max de frames extraites par scène (défaut: 12, mode scene uniquement)
  -f  fps d'extraction (défaut: 20, mode fps uniquement)
  -g  grille de la mosaïque d'index / des planches fps (défaut: 5x5)
  -w  largeur des vignettes en pixels (défaut: 384)
  -o  dossier de sortie (défaut: ./out/<nom_video>)
EOF
  exit 1
}

mode="scene"
threshold=0.03
cap=12
fps=20
grid="5x5"
thumb_width=384
output_dir=""
video=""

while getopts "i:m:t:c:f:g:w:o:h" opt; do
  case "$opt" in
    i) video="$OPTARG" ;;
    m) mode="$OPTARG" ;;
    t) threshold="$OPTARG" ;;
    c) cap="$OPTARG" ;;
    f) fps="$OPTARG" ;;
    g) grid="$OPTARG" ;;
    w) thumb_width="$OPTARG" ;;
    o) output_dir="$OPTARG" ;;
    h) usage ;;
    *) usage ;;
  esac
done

if [[ "$mode" != "scene" && "$mode" != "fps" ]]; then
  echo "Mode invalide: $mode (attendu: scene | fps)" >&2
  exit 1
fi

[[ -z "$video" ]] && usage
if [[ ! -f "$video" ]]; then
  log "ERROR" "Fichier vidéo introuvable: $video"
  exit 1
fi

if ! command -v ffmpeg >/dev/null 2>&1 || ! command -v ffprobe >/dev/null 2>&1 \
  || ! command -v montage >/dev/null 2>&1; then
  log "ERROR" "ffmpeg, ffprobe et imagemagick (montage) sont requis"
  exit 1
fi

cols="${grid%x*}"
rows="${grid#*x}"
if ! [[ "$cols" =~ ^[0-9]+$ ]] || ! [[ "$rows" =~ ^[0-9]+$ ]]; then
  log "ERROR" "Grille invalide: $grid (format attendu COLSxROWS, ex: 5x5)"
  exit 1
fi
batch=$((cols * rows))

video_name="$(basename "${video%.*}")"
output_dir="${output_dir:-${PROJECT_ROOT}/out/${video_name}}"
mkdir -p "$output_dir"

montage_dynamic() {
  local out_file="$1"; shift
  local files=("$@")
  local cnt=${#files[@]}
  local mcols mrows
  mcols=$(awk -v n="$cnt" 'BEGIN{c=sqrt(n); r=int(c); if(r*r<n) r++; print r}')
  mrows=$(awk -v n="$cnt" -v c="$mcols" 'BEGIN{r=int(n/c); if(r*c<n) r++; print r}')
  montage "${files[@]}" -tile "${mcols}x${mrows}" -geometry "${thumb_width}x+3+3" \
    -background "#808080" "$out_file" >>"$LOG_FILE" 2>&1
}

if [[ "$mode" == "fps" ]]; then
  frames_dir="${output_dir}/frames"
  mosaics_dir="${output_dir}/mosaics"
  mkdir -p "$frames_dir" "$mosaics_dir"

  log "INFO" "Extraction des frames: ${video} @ ${fps}fps -> ${frames_dir}"
  if ! ffmpeg -y -i "$video" -vf "fps=${fps},scale=${thumb_width}:-1" -start_number 1 \
    "${frames_dir}/frame_%04d.png" >>"$LOG_FILE" 2>&1; then
    log "ERROR" "Échec de l'extraction ffmpeg, voir ${LOG_FILE}"
    exit 1
  fi

  frames=("${frames_dir}"/*.png)
  total=${#frames[@]}
  if [[ "$total" -eq 0 ]]; then
    log "ERROR" "Aucune frame extraite"
    exit 1
  fi
  log "INFO" "${total} frames extraites, assemblage en planches ${cols}x${rows} (${batch} frames/planche)"

  sheet=1
  for ((i = 0; i < total; i += batch)); do
    chunk=("${frames[@]:i:batch}")
    n=$(printf "%02d" "$sheet")
    if ! montage_dynamic "${mosaics_dir}/sheet_${n}.png" "${chunk[@]}"; then
      log "ERROR" "Échec montage planche ${n}, voir ${LOG_FILE}"
      exit 1
    fi
    sheet=$((sheet + 1))
  done

  log "INFO" "Terminé: $((sheet - 1)) planches générées dans ${mosaics_dir}"
  exit 0
fi

# --- mode scene ---
scenes_dir="${output_dir}/scenes"
mkdir -p "$scenes_dir"

duration=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$video")
log "INFO" "Détection des coupures: ${video} @ scene>${threshold} (durée ${duration}s)"

cuts_raw=$(ffmpeg -i "$video" -vf "select='gt(scene\,${threshold})',showinfo" -vsync vfr \
  -f null - 2>&1 | grep -oP 'pts_time:\K[0-9.]+' || true)

boundaries=$(awk -v dur="$duration" -v minlen="0.3" '
BEGIN { printf "0.000000\n" }
{ arr[NR] = $1 }
END {
  prev = 0
  for (i = 1; i <= NR; i++) {
    c = arr[i]
    if (c - prev >= minlen && dur - c >= minlen) { print c; prev = c }
  }
  print dur
}' <<<"$cuts_raw")

readarray -t bounds <<<"$boundaries"
n_scenes=$((${#bounds[@]} - 1))
log "INFO" "${n_scenes} scène(s) détectée(s)"

index_frames=()
for ((i = 0; i < n_scenes; i++)); do
  start="${bounds[i]}"
  end="${bounds[i + 1]}"
  dur_i=$(awk -v s="$start" -v e="$end" 'BEGIN{print e-s}')
  n=$(printf "%02d" "$((i + 1))")
  scene_dir="${scenes_dir}/scene_${n}"
  frames_dir="${scene_dir}/frames"
  mkdir -p "$frames_dir"

  nframes=$(awk -v d="$dur_i" -v cap="$cap" -v fps="$INTRA_SCENE_FPS" \
    'BEGIN{v=d*fps; if(v<2)v=2; if(v>cap)v=cap; printf "%d", v+0.5}')
  fps_i=$(awk -v n="$nframes" -v d="$dur_i" 'BEGIN{if(d<=0)d=0.1; printf "%.4f", n/d}')

  log "INFO" "Scène ${n}: ${start}s -> ${end}s (${dur_i}s), ${nframes} frames @ ${fps_i}fps"
  if ! ffmpeg -y -ss "$start" -i "$video" -t "$dur_i" \
    -vf "fps=${fps_i},scale=${thumb_width}:-1" -start_number 1 \
    "${frames_dir}/frame_%03d.png" >>"$LOG_FILE" 2>&1; then
    log "WARN" "Échec extraction scène ${n} (source corrompue ? voir ${LOG_FILE}) — scène ignorée"
    continue
  fi

  scene_frames=("${frames_dir}"/*.png)
  if [[ ! -e "${scene_frames[0]}" ]]; then
    log "WARN" "Aucune frame extraite pour la scène ${n} (source corrompue ?) — scène ignorée"
    continue
  fi
  if ! montage_dynamic "${scene_dir}/mosaic.png" "${scene_frames[@]}"; then
    log "WARN" "Échec montage scène ${n}, voir ${LOG_FILE} — scène ignorée pour l'index"
    continue
  fi
  index_frames+=("${scene_frames[0]}")
done

sheet=1
for ((i = 0; i < ${#index_frames[@]}; i += batch)); do
  chunk=("${index_frames[@]:i:batch}")
  n=$(printf "%02d" "$sheet")
  if ! montage_dynamic "${output_dir}/index_${n}.png" "${chunk[@]}"; then
    log "ERROR" "Échec montage index ${n}, voir ${LOG_FILE}"
    exit 1
  fi
  sheet=$((sheet + 1))
done

skipped=$((n_scenes - ${#index_frames[@]}))
log "INFO" "Terminé: ${#index_frames[@]}/${n_scenes} scènes traitées (${skipped} ignorée(s)) dans ${scenes_dir}, $((sheet - 1)) planche(s) d'index dans ${output_dir}"
