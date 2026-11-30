#!/usr/bin/env bash
# Shardfall backup (Job change #64). Makes a git bundle (full history) and a zip
# of the working tree into ~/Backups/shardfall/, dated, keeping the newest 14 of each.
# Nothing is pushed anywhere. Usage: scripts/backup.sh [DEST_DIR]
# Env: BACKUP_KEEP (default 14).
set -euo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
DEST="${1:-$HOME/Backups/shardfall}"
KEEP="${BACKUP_KEEP:-14}"
STAMP="$(date +%Y%m%d-%H%M%S)"

mkdir -p "$DEST"

# Full history as one file; restore with: git clone shardfall-DATE.bundle <dir>
git -C "$REPO" bundle create "$DEST/shardfall-$STAMP.bundle" --all

# Working tree snapshot (skips git metadata and Godot's cache folder).
(cd "$REPO" && zip -q -r "$DEST/shardfall-$STAMP.zip" . -x ".git/*" ".godot/*")

# Keep only the newest $KEEP of each kind (names sort by date).
for ext in bundle zip; do
	ls -1 "$DEST"/shardfall-*."$ext" 2>/dev/null | sort | head -n "-$KEEP" | xargs -r rm -f --
done

echo "Backup written to $DEST (stamp $STAMP, keeping $KEEP)"
