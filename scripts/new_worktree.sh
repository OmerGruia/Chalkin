#!/usr/bin/env bash
set -euo pipefail

# Create a git worktree that is ready to run Godot in seconds.
#
# A bare `git worktree add` has no .godot cache, so the first Godot run re-imports every
# texture. This clones the main checkout's cache (copy-on-write on APFS: no extra disk)
# and then lets Godot import only what differs.
#
#   scripts/new_worktree.sh <branch> [base]      # base defaults to origin/main
#
# Worktrees go to $CHALKIN_WORKTREES (default ~/.t3/worktrees/chalkin).

if [[ $# -lt 1 || $# -gt 2 || "$1" == -* ]]; then
  echo "Usage: $0 <new-branch> [base]" >&2
  exit 2
fi

BRANCH="$1"
BASE="${2:-origin/main}"
HERE="$(cd "$(dirname "$0")/.." && pwd)"
MAIN="$(git -C "$HERE" worktree list --porcelain | sed -n '1s/^worktree //p')"
DEST="${CHALKIN_WORKTREES:-$HOME/.t3/worktrees/chalkin}/${BRANCH//\//-}"
GODOT="${GODOT:-godot}"
CACHE="client-godot/.godot"

if [[ -e "$DEST" ]]; then
  echo "$DEST already exists" >&2
  exit 1
fi

# A cache copied while Godot is writing it may be half finished.
if pgrep -ifl '^[^ ]*godot .*(--import|--export[a-z-]*|--editor|-e)( |$)' >&2; then
  echo "Godot is importing, exporting or open as an editor; try again when it is done" >&2
  exit 1
fi

# If anything below fails, leave nothing behind, so the same command can be run again.
cleanup() {
  local status=$?
  [[ $status -eq 0 ]] && return
  tail -20 "$DEST/client-godot/.godot/import.log" >&2 2>/dev/null || true
  git -C "$MAIN" worktree remove --force "$DEST" >&2 || true
  git -C "$MAIN" branch -D "$BRANCH" >&2 || true
}

git -C "$MAIN" worktree add --no-track -b "$BRANCH" "$DEST" "$BASE" >&2
trap cleanup EXIT

if [[ -d "$MAIN/$CACHE" ]]; then
  # -c clones without using disk, but only on the same volume. There, a failure is a real one.
  if [[ "$(stat -f %d "$MAIN")" == "$(stat -f %d "$DEST")" ]]; then
    cp -cR "$MAIN/$CACHE" "$DEST/$CACHE"
  else
    cp -R "$MAIN/$CACHE" "$DEST/$CACHE"
  fi
fi
mkdir -p "$DEST/$CACHE" # for the log, when the main checkout has no cache yet

"$GODOT" --headless --path "$DEST/client-godot" --import >"$DEST/client-godot/.godot/import.log" 2>&1 || {
  echo "Godot import failed" >&2
  exit 1
}
echo "$DEST"
