#!/bin/zsh
set -euo pipefail
SOURCE="${HOME}/Library/Application Support/DevMomentum"
STAMP="$(date +%Y%m%d-%H%M%S)"
DEST="$(cd "$(dirname "$0")/.." && pwd)/backups/DevMomentum-${STAMP}"
if [[ ! -d "$SOURCE" ]]; then
  echo "No store at $SOURCE" >&2
  exit 1
fi
mkdir -p "$(dirname "$DEST")"
ditto "$SOURCE" "$DEST"
echo "Backed up to $DEST"