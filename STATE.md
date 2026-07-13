# STATE — video-mosaic

## Statut

Script fonctionnel, testé sur `stockiop-ops-tutorial-draft.mp4` (13.5s, 1080p, 30fps
source) et `ads-test-b44.mp4` (52.7s, 24fps source): architecture par scène (bornes
détectées + arborescence + mosaïque par scène + index) — 27 scènes détectées, 26
traitées avec succès (1 scène ignorée, source corrompue localement autour de 32s).

Historique des itérations sur `ads-test-b44.mp4` (642 frames en fps fixe de départ):
fps fixe (642 frames/26 planches) → coupures seules (49 frames/2 planches, animations
manquées) → coupures+plancher (95 frames/4 planches, bon compromis mais planches
mélangeant plusieurs scènes) → **scènes segmentées** (arborescence par scène, chaque
scène a sa mosaïque avec sa propre animation complète, cap 12 frames/scène) — solution
retenue, proposée par Chris pour remplacer l'approche plancher.

## Décisions

- ffmpeg/ffprobe pour la détection de coupure et l'extraction (`select scene`,
  `fps`, `scale`), imagemagick `montage` pour l'assemblage — plus simple que de
  recoder le tiling à la main en ffmpeg.
- Mode `scene` (défaut): détecte les timestamps de coupure (`select='gt(scene,T)',showinfo`
  parsé pour les `pts_time`), construit la liste des bornes de scène (0, cuts...,
  durée), puis extrait chaque scène séparément à 6fps (constante interne, pas exposée
  en flag) plafonné à `-c` frames (défaut 12). Bornes trop proches (<0.3s) fusionnées
  pour éviter des micro-scènes dégénérées.
  Pourquoi ce design plutôt que le plancher précédent: le plancher produisait des
  planches mélangeant plusieurs scènes sans distinction claire, alors que segmenter en
  amont donne une arborescence navigable (`scenes/scene_NN/`) où chaque mosaïque montre
  l'animation complète d'un seul plan, plus une mosaïque d'index (1ère frame de chaque
  scène) pour la vue d'ensemble du montage.
- Une scène dont l'extraction ffmpeg échoue ou ne produit aucune frame est **ignorée
  avec un warning**, pas un `exit 1` global — testé en conditions réelles: le fichier
  `ads-test-b44.mp4` a un paquet H.264 corrompu vers 32s (`Invalid NAL unit size`,
  `partial file`) qui empêche le seek direct sur cette scène (alors que le décodage
  séquentiel fps fixe le tolérait en resynchronisant). Résilience nécessaire dès qu'on
  fait du seek ciblé par scène sur une source potentiellement imparfaite.
  `-ss` utilisé en option d'input + `-t` en option d'output (durée), pas `-to`, pour
  éviter l'ambiguïté de `-to` relatif au seek vs relatif à l'origine du fichier.
- Échapper les virgules dans l'expression `select` ffmpeg (`gt(scene\,T)`) —
  nécessaire dès qu'il y a plusieurs arguments dans une fonction à l'intérieur du
  filtergraph, sinon ffmpeg les interprète comme séparateurs de filtres.
- Vignettes redimensionnées (défaut 384px de large) pour garder les planches gérables
  en taille de fichier et en résolution d'affichage.
- Gouttière montage 3px avec fond `#808080` (gris neutre) au lieu de noir: sépare
  visiblement les vignettes quel que soit le contenu (clair ou sombre) sans ajouter de
  vrai cadre par image.
- Outil CLI one-shot, pas de service: pas de PID management pertinent malgré la
  structure de projet standard.

## Usage réel — recréation HTML à partir des scènes

Après génération des mosaïques, Chris a demandé de recréer plusieurs scènes de
`ads-test-b44.mp4` en HTML/CSS/JS autonome (publié en Artifact) pour tester le workflow
"analyser une vidéo → en reproduire un effet". Limite découverte à cette occasion : la
mosaïque par défaut (12 frames/scène, 384px) **cache le contenu réel des scènes denses**
(UI qui se construit vite, texte qui tape, transitions de thème) — Chris a dû signaler
"j'ai regardé l'équivalent de 10 images, il y a bien plus de choses que ça" avant qu'une
réextraction manuelle ciblée (12-15fps, 640px, sur la plage horaire précise) révèle le
vrai niveau de détail (thème sombre/clair, shimmer de chargement, badges, curseur qui
bouge, vendeur/rating). Procédure de recréation détaillée (avec pièges JS notamment)
capturée dans le skill `~/.claude/skills/recreate-reference-html/SKILL.md`.

## Prochaines étapes possibles

- Envisager un mode `--closeup START DURATION` dans `video-mosaic.sh` qui automatise la
  réextraction haute densité (12-15fps, 640px) sur une plage horaire ciblée, plutôt que
  de la refaire à la main en bash à chaque fois (fait 2x cette session pour
  `ads-test-b44.mp4`).
