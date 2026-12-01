#!/usr/bin/env bash
# Fetch a Wine source tree at the commit pinned in ./upstream-commit.
# Shallow (depth 1) by default; set WINE_DEPTH=0 for full history.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
WINE_REPO="${WINE_REPO:-https://gitlab.winehq.org/wine/wine.git}"
WINE_DEPTH="${WINE_DEPTH:-1}"
DEST="${1:-$ROOT/wine}"
COMMIT="$(grep -v '^\s*#' "$ROOT/upstream-commit" | tr -d '[:space:]')"

if [[ -z "$COMMIT" ]]; then
    echo "error: upstream-commit is empty" >&2
    exit 1
fi

if [[ ! -d "$DEST/.git" ]]; then
    echo "Initialising $DEST (remote $WINE_REPO)"
    git init -q "$DEST"
    git -C "$DEST" remote add origin "$WINE_REPO"
fi

depth=()
(( WINE_DEPTH > 0 )) && depth=(--depth "$WINE_DEPTH")

# A tag is fetched as a tag so 'git describe' works; anything else is fetched as a commit.
echo "Fetching $COMMIT${depth:+ (depth $WINE_DEPTH)}"
if git -C "$DEST" ls-remote --exit-code --tags origin "refs/tags/$COMMIT" >/dev/null; then
    git -C "$DEST" fetch --progress "${depth[@]}" origin "+refs/tags/$COMMIT:refs/tags/$COMMIT"
    target="refs/tags/$COMMIT"
else
    git -C "$DEST" fetch --progress "${depth[@]}" origin "$COMMIT"
    target=FETCH_HEAD
fi

git -C "$DEST" checkout -q --detach "$target"
echo "Wine tree at $DEST is now at $(git -C "$DEST" describe --tags --always)"
