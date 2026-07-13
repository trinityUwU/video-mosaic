#!/usr/bin/env bash
# CLI one-shot: "restart" = simplement relancer une extraction avec les mêmes arguments.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"
: > ./logs/video-mosaic.log
exec ./bin/video-mosaic.sh "$@"
