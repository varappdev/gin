#!/usr/bin/env bash
# Scaffold a new, empty patchset directory with a definition file.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if [[ $# -ne 1 || ! "$1" =~ ^[A-Za-z0-9._-]+$ ]]; then
    echo "Usage: $(basename "$0") <patchset-name>   (letters, digits, '.', '_', '-')" >&2
    exit 1
fi

dir="$ROOT/patches/$1"
if [[ -e "$dir" ]]; then
    echo "error: $dir already exists" >&2
    exit 1
fi

mkdir -p "$dir"
cat > "$dir/definition" <<'EOF'
Title: TODO describe this patchset
# Fixes: [bug number] Short description
# Depends: other-patchset
# Disabled: true
EOF
echo "Created $dir"
