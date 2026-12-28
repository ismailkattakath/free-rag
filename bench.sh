#!/usr/bin/env bash
# Report the top-1 AI Search hit for each probe query: `ingest.py bench`.
#
# A shim, holding no fact of its own: the route, instance, namespace, corpus and
# token resolution live in ingest.py, the same code that uploads, so the bench can
# never score a different index than ingest wrote. Run it in the dev shell
# (`nix develop --command ./bench.sh <collection>`); `nix run .#ingest -- bench
# <collection>` is the same command.
#
# Usage: ./bench.sh <collection> [probe-file] [--instance I] [--corpus C]
set -euo pipefail
exec python3 "$(dirname "$0")/ingest.py" bench "$@"
