#!/usr/bin/env bash
# Outil CLI one-shot: pas de process long à superviser, start.sh = point d'entrée unique.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
exec ./bin/video-mosaic.sh "$@"
