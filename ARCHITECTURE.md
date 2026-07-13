# ARCHITECTURE — video-mosaic

Outil CLI one-shot, pas de service persistant.

## Domaines

- `bin/` — logique métier: le script `video-mosaic.sh` fait extraction (ffmpeg) +
  assemblage (montage) en une seule passe séquentielle. Pas de découpage supplémentaire
  car c'est un seul flux linéaire, pas plusieurs domaines métier distincts.
- `out/` — sorties générées (frames + mosaïques), un sous-dossier par vidéo traitée.
  Ignoré du contrôle de version si le projet est versionné un jour.
- `logs/` — logs d'exécution, réinitialisés par `restart.sh`.

## Pourquoi pas de PID management dans start/stop/restart

Le projet est un CLI synchrone (extraction + assemblage puis sortie), pas un daemon.
`start.sh` est un simple point d'entrée, `stop.sh` n'a rien à faire, `restart.sh` vide
le log puis relance. Pas de process à superviser.
