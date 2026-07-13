# video-mosaic

Détecte les bornes de chaque scène d'une vidéo (ou l'échantillonne à un fps fixe),
extrait les frames de chaque scène pour couvrir son animation complète, et assemble
des mosaïques — une par scène, plus un index (1ère frame de chaque scène) — pour tout
voir en un coup d'œil sans dérouler la vidéo image par image.

## Stack

- `ffmpeg` / `ffprobe` — détection de coupures, extraction des frames
- `imagemagick` (`montage`) — assemblage des planches

## Usage

```bash
./start.sh -i /chemin/vers/video.mp4 [-m scene|fps] [-t seuil] [-c cap] [-f fps] [-g colsxrows] [-w largeur_px] [-o dossier_sortie]
```

Options:

| Flag | Défaut | Description |
|------|--------|-------------|
| `-i` | — | chemin vidéo source (obligatoire) |
| `-m` | `scene` | mode d'extraction: `scene` (arborescence par scène) ou `fps` (planches sur toute la vidéo, sans découpage) |
| `-t` | 0.03 | seuil de détection de coupure, 0-1 (mode `scene` uniquement — plus bas = plus de scènes détectées) |
| `-c` | 12 | nb max de frames extraites par scène (mode `scene` uniquement) |
| `-f` | 20 | fps d'extraction (mode `fps` uniquement) |
| `-g` | 5x5 | grille de la mosaïque d'index / des planches en mode `fps` |
| `-w` | 384 | largeur des vignettes en pixels |
| `-o` | `./out/<nom_video>` | dossier de sortie |

Le mode `scene` (défaut) détecte les coupures pour délimiter chaque scène, puis
échantillonne l'intérieur de chaque scène à 6fps (jusqu'à `-c` frames) — donc toute
l'animation d'une scène est couverte (fondu, easing, mouvement continu), pas juste son
début/fin.

Sortie (mode `scene`):
- `out/<nom_video>/scenes/scene_NN/frames/` — frames de la scène NN
- `out/<nom_video>/scenes/scene_NN/mosaic.png` — mosaïque de cette scène (animation complète)
- `out/<nom_video>/index_NN.png` — mosaïque d'index (1ère frame de chaque scène, vue d'ensemble du montage)

Une scène dont l'extraction échoue (source vidéo corrompue localement) est ignorée
avec un warning en log plutôt que de faire échouer tout le run — le reste des scènes
reste exploitable.

## Prérequis

`ffmpeg`, `ffprobe` et `imagemagick` installés et dans le `PATH`.
