# ARBORESCENCE — video-mosaic

```
video-mosaic/
├── bin/
│   └── video-mosaic.sh     # script principal: extraction ffmpeg + assemblage montage
├── logs/
│   └── video-mosaic.log    # log d'exécution, réinitialisé par restart.sh
├── out/                    # généré à l'exécution: out/<nom_video>/{frames,mosaics}
├── start.sh                # point d'entrée: relaie les args vers bin/video-mosaic.sh
├── stop.sh                 # no-op (pas de process persistant)
├── restart.sh              # vide le log puis relance
├── README.md                # usage et options
├── STATE.md                 # état du projet, décisions, suite
├── TODO.md                  # backlog
├── ARCHITECTURE.md          # domaines et rationale structure
├── ARBORESCENCE.md          # ce fichier
└── .env.example             # aucune variable requise
```
