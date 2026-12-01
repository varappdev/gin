#!/usr/bin/env bash
# Apply Gin patchsets to a Wine source tree, resolving Depends: in definition files.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PATCHDIR="$ROOT/patches"

usage() {
    cat <<EOF
Usage: $(basename "$0") [options] <wine-dir> [patchset...]
       $(basename "$0") --list

Options:
  --all         Apply all enabled patchsets
  --list        List patchsets and exit
  --dry-run     Print the patches that would be applied, in order
  --no-commit   Apply with 'git apply' instead of 'git am' (no commits are created)
  -h, --help    Show this help
EOF
}

# def_values <patchset> <key>  -> prints each value of Key: in the definition file
def_values() {
    local def="$PATCHDIR/$1/definition"
    [[ -f "$def" ]] || return 0
    sed -n "s/^$2:[[:space:]]*//p" "$def" | sed 's/[[:space:]]*$//'
}

is_disabled() {
    [[ "$(def_values "$1" Disabled | tail -n1)" == "true" ]]
}

all_patchsets() {
    find "$PATCHDIR" -mindepth 1 -maxdepth 1 -type d -printf '%f\n' | sort
}

list_patchsets() {
    local p title
    while read -r p; do
        title="$(def_values "$p" Title | head -n1)"
        if is_disabled "$p"; then
            printf '  %-32s [disabled] %s\n' "$p" "$title"
        else
            printf '  %-32s %s\n' "$p" "$title"
        fi
    done < <(all_patchsets)
}

all=0 dry_run=0 no_commit=0
args=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --all) all=1 ;;
        --list) list_patchsets; exit 0 ;;
        --dry-run) dry_run=1 ;;
        --no-commit) no_commit=1 ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "error: unknown option $1" >&2; usage >&2; exit 1 ;;
        *) args+=("$1") ;;
    esac
    shift
done

if [[ ${#args[@]} -lt 1 ]]; then
    usage >&2
    exit 1
fi
WINEDIR="${args[0]}"
requested=("${args[@]:1}")

if [[ $all -eq 1 ]]; then
    while read -r p; do
        is_disabled "$p" || requested+=("$p")
    done < <(all_patchsets)
fi

if [[ ${#requested[@]} -eq 0 ]]; then
    echo "error: no patchsets selected (use --all or name some)" >&2
    exit 1
fi

if [[ $dry_run -eq 0 && ! -d "$WINEDIR/.git" ]]; then
    echo "error: $WINEDIR is not a git checkout of Wine" >&2
    exit 1
fi

# Collect the requested patchsets plus their transitive dependencies,
# emitting "dep patchset" edges for tsort.
declare -A seen=()
edges=()
queue=("${requested[@]}")
while [[ ${#queue[@]} -gt 0 ]]; do
    p="${queue[0]}"; queue=("${queue[@]:1}")
    [[ -n "${seen[$p]:-}" ]] && continue
    if [[ ! -d "$PATCHDIR/$p" ]]; then
        echo "error: unknown patchset '$p'" >&2
        exit 1
    fi
    seen[$p]=1
    edges+=("$p $p")
    while read -r dep; do
        [[ -z "$dep" ]] && continue
        edges+=("$dep $p")
        queue+=("$dep")
    done < <(def_values "$p" Depends)
done

if ! order="$(printf '%s\n' "${edges[@]}" | tsort 2>&1)"; then
    echo "error: dependency cycle detected:" >&2
    echo "$order" >&2
    exit 1
fi

while read -r p; do
    mapfile -t patches < <(find "$PATCHDIR/$p" -maxdepth 1 -name '*.patch' | sort)
    if [[ ${#patches[@]} -eq 0 ]]; then
        echo "==> $p (no patches)"
        continue
    fi
    echo "==> $p"
    for patch in "${patches[@]}"; do
        echo "    $(basename "$patch")"
        [[ $dry_run -eq 1 ]] && continue
        if [[ $no_commit -eq 1 ]]; then
            git -C "$WINEDIR" apply --index "$patch"
        else
            git -C "$WINEDIR" am --3way --keep-cr "$patch" || {
                echo "error: failed to apply $patch (run 'git am --abort' in $WINEDIR)" >&2
                exit 1
            }
        fi
    done
done <<< "$order"

echo "Done."
