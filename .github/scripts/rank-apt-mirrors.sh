#!/usr/bin/env bash
# Rank Ubuntu archive mirrors by measured download speed and point apt at them,
# fastest first, through apt's mirror+file: method (priority:N per line, so apt
# tries them in that order and falls back down the list when a mirror fails).
# Ubuntu's own mirrors sometimes stall on large files, which turns a one-minute
# install into twenty.
#
# Candidates: the runner's existing mirror list (if any) plus a few large mirrors.
# Each is timed on the same byte range of a file that never changes for a release.
set -euo pipefail

LIST=/etc/apt/gin-mirrors.txt
CODENAME="$(. /etc/os-release && echo "$VERSION_CODENAME")"
PROBE="dists/$CODENAME/Contents-amd64.gz"
BYTES=10485759          # 10 MiB
MAX_TIME=8              # seconds per probe

candidates=(
    http://archive.ubuntu.com/ubuntu
    http://azure.archive.ubuntu.com/ubuntu
    http://us.archive.ubuntu.com/ubuntu
    https://mirrors.edge.kernel.org/ubuntu
    http://mirrors.mit.edu/ubuntu
    http://mirror.math.princeton.edu/pub/ubuntu
)
[[ -f /etc/apt/apt-mirrors.txt ]] && mapfile -t -O "${#candidates[@]}" candidates \
    < <(grep -Eo '^https?://[^[:space:]]+' /etc/apt/apt-mirrors.txt)
mapfile -t candidates < <(printf '%s\n' "${candidates[@]}" | sed 's:/*$::' | awk '!seen[$0]++')

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
i=0
for m in "${candidates[@]}"; do
    # speed_download is bytes/s; a mirror that errors or is cut off by
    # --max-time before finishing the range scores what it managed, or 0.
    ( speed="$(curl -sS -o /dev/null -r "0-$BYTES" --max-time "$MAX_TIME" \
                   -w '%{http_code} %{speed_download}' "$m/$PROBE" 2>/dev/null || true)"
      read -r code bps <<<"${speed:-000 0}"
      [[ "$code" == 206 || "$code" == 200 ]] || bps=0
      printf '%s %s\n' "${bps%.*}" "$m" >"$tmp/$i" ) &
    i=$((i + 1))
done
wait

sort -rn "$tmp"/* >"$tmp/ranked"
echo "Mirror speeds (MiB/s):"
awk '{ printf "  %8.1f  %s\n", $1 / 1048576, $2 }' "$tmp/ranked"

# Keep every mirror that answered at all, fastest first; dead ones are dropped.
# Without an explicit priority apt picks among the listed mirrors at random.
awk '$1 > 0 { printf "%s\tpriority:%d\n", $2, ++n }' "$tmp/ranked" | sudo tee "$LIST" >/dev/null
if [[ ! -s "$LIST" ]]; then
    echo "No mirror answered; leaving apt sources unchanged." >&2
    exit 0
fi

# Point every archive (not security) source at the ranked list.
uri_re='(mirror\+file:/etc/apt/apt-mirrors\.txt|https?://([a-z0-9.-]+\.)?archive\.ubuntu\.com/ubuntu/?)'
for f in /etc/apt/sources.list /etc/apt/sources.list.d/*.sources /etc/apt/sources.list.d/*.list; do
    [[ -f "$f" ]] || continue
    sudo sed -Ei "s#$uri_re([[:space:]]|\$)#mirror+file:$LIST\\3#g" "$f"
done
echo "apt now uses $LIST:"
sed 's/^/  /' "$LIST"
