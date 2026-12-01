#!/usr/bin/env bash
# Clone (or update) a Wine source tree and check out the commit pinned in ./upstream-commit.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WINE_REPO="${WINE_REPO:-https://gitlab.winehq.org/wine/wine.git}"
DEST="${1:-$ROOT/wine}"
COMMIT="$(grep -v '^\s*#' "$ROOT/upstream-commit" | tr -d '[:space:]')"

if [[ -z "$COMMIT" ]]; then
    echo "error: upstream-commit is empty" >&2
    exit 1
fi

if [[ ! -d "$DEST/.git" ]]; then
    echo "Cloning $WINE_REPO into $DEST"
    git clone "$WINE_REPO" "$DEST"
else
    echo "Fetching updates in $DEST"
    git -C "$DEST" fetch --tags origin
fi

git -C "$DEST" checkout --detach "$COMMIT"
echo "Wine tree at $DEST is now at $(git -C "$DEST" describe --tags --always)"
