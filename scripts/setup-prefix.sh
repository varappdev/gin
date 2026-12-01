#!/usr/bin/env bash
# Create a Wine prefix that uses the Wayland driver and install Roblox Studio into it.
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
INSTALLER_URL="${INSTALLER_URL:-https://setup.rbxcdn.com/RobloxStudioInstaller.exe}"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/gin"
DXVK_REPO="https://github.com/doitsujin/dxvk"

usage() {
    cat <<EOF
Usage: $(basename "$0") [options]

Create a Wine prefix configured for the Wayland driver and install Roblox Studio.
DISPLAY is unset for every Wine process, so nothing can fall back to X11/XWayland.

Options:
  --wine PATH        Wine to use: a 'wine' binary, or a Wine build/install directory
                     (default: \$WINE, else $ROOT/build/wine, else 'wine' on PATH)
  --prefix DIR       Prefix to create or reuse (default: \$WINEPREFIX, else $ROOT/prefix)
  --installer FILE   Use this RobloxStudioInstaller.exe instead of downloading it
  --no-install       Only set up the prefix; skip installing Studio
  --fresh            Delete the prefix first if it exists
  --kill             Kill Wine processes already running in the prefix (otherwise refuse)
  --no-url-handler   Do not register the roblox-studio(-auth): link handler (needed for login)
  --dxvk VERSION     DXVK release to install, e.g. 3.2 (default: latest)
  --no-dxvk          Do not install DXVK; Direct3D goes through Wine's wined3d
  --scale N          UI scale factor: sets the prefix DPI to 96*N (e.g. 2 -> 192 DPI)
  -h, --help         Show this help

Logs go to <prefix>/gin-logs/. Set WINEDEBUG to override the default (-all).
EOF
}

wine_arg="${WINE:-}" prefix="${WINEPREFIX:-$ROOT/prefix}" installer="" install=1 fresh=0 url_handler=1 dxvk=latest scale="" kill=0
while [[ $# -gt 0 ]]; do
    case "$1" in
        --wine) wine_arg="$2"; shift ;;
        --prefix) prefix="$2"; shift ;;
        --installer) installer="$2"; shift ;;
        --no-install) install=0 ;;
        --fresh) fresh=1 ;;
        --kill) kill=1 ;;
        --no-url-handler) url_handler=0 ;;
        --dxvk) dxvk="${2#v}"; shift ;;
        --no-dxvk) dxvk="" ;;
        --scale) scale="$2"; shift ;;
        -h|--help) usage; exit 0 ;;
        *) echo "error: unknown argument $1" >&2; usage >&2; exit 1 ;;
    esac
    shift
done

# Resolve the wine binary and its matching wineserver.
if [[ -z "$wine_arg" ]]; then
    if [[ -x "$ROOT/build/wine" ]]; then wine_arg="$ROOT/build/wine"; else wine_arg="wine"; fi
fi
if [[ -d "$wine_arg" ]]; then
    for c in "$wine_arg/wine" "$wine_arg/bin/wine"; do
        [[ -x "$c" ]] && { wine_arg="$c"; break; }
    done
fi
WINE="$(command -v "$wine_arg" || true)"
[[ -n "$WINE" && -x "$WINE" ]] || { echo "error: no usable wine at '$wine_arg' (see --wine)" >&2; exit 1; }
WINE="$(cd "$(dirname "$WINE")" && pwd)/$(basename "$WINE")"   # absolute, symlink kept (build/wine -> tools/wine/wine)
wdir="$(dirname "$WINE")"
if [[ -x "$wdir/server/wineserver" ]]; then WINESERVER="$wdir/server/wineserver"   # build tree
elif [[ -x "$wdir/wineserver" ]]; then WINESERVER="$wdir/wineserver"               # install
else WINESERVER="$(command -v wineserver || true)"; fi
[[ -n "$WINESERVER" ]] || { echo "error: no wineserver found next to $WINE" >&2; exit 1; }

dpi=""
if [[ -n "$scale" ]]; then
    dpi="$(awk -v s="$scale" 'BEGIN { if (s+0 <= 0) exit 1; printf "%d", 96 * s + 0.5 }')" \
        || { echo "error: --scale must be a positive number" >&2; exit 1; }
fi

[[ -n "${WAYLAND_DISPLAY:-}" ]] || { echo "error: WAYLAND_DISPLAY is not set; run this from a Wayland session" >&2; exit 1; }

prefix="$(realpath -m "$prefix")"
export WINEPREFIX="$prefix" WINESERVER
export WINEDEBUG="${WINEDEBUG:--all}"
# No Mono/Gecko install prompts during wineboot; Studio needs neither.
export WINEDLLOVERRIDES="${WINEDLLOVERRIDES:-mscoree,mshtml=}"
unset DISPLAY

w() { "$WINE" "$@"; }

echo "wine:       $WINE ($(w --version))"
echo "wineserver: $WINESERVER"
echo "prefix:     $prefix"

# Every step below waits for the wineserver to exit, which never happens while something runs
# in the prefix (the WebView2 installer leaves MicrosoftEdgeUpdate.exe behind, for one).
if [[ -d "$prefix" ]]; then
    sock="${TMPDIR:-/tmp}/.wine-$(id -u)/server-$(stat -c '%d' "$prefix" | xargs printf '%x')-$(stat -c '%i' "$prefix" | xargs printf '%x')/socket"
    if [[ -S "$sock" ]] && "$WINESERVER" -k0 2>/dev/null; then
        if (( kill )); then
            echo "Killing Wine processes running in the prefix"
            "$WINESERVER" -k; "$WINESERVER" -w
        else
            echo "error: Wine processes are running in $prefix; close them or pass --kill" >&2
            exit 1
        fi
    fi
fi

if (( fresh )) && [[ -e "$prefix" ]]; then
    echo "Removing existing prefix"
    "$WINESERVER" -k 2>/dev/null || true
    rm -rf -- "$prefix"
fi

logs="$prefix/gin-logs"
mkdir -p "$prefix"
mkdir -p "$logs"

echo "Initialising prefix (log: $logs/wineboot.log)"
w wineboot -u >"$logs/wineboot.log" 2>&1
"$WINESERVER" -w

echo "Selecting the Wayland graphics driver"
w reg add 'HKCU\Software\Wine\Drivers' /v Graphics /d wayland /f >>"$logs/wineboot.log" 2>&1
"$WINESERVER" -w

if [[ -n "$dpi" ]]; then
    echo "Setting DPI to $dpi (scale $scale)"
    w reg add 'HKCU\Control Panel\Desktop' /v LogPixels /t REG_DWORD /d "$dpi" /f >>"$logs/wineboot.log" 2>&1
    "$WINESERVER" -w
fi

if [[ -n "$dxvk" ]]; then
    if [[ "$dxvk" == latest ]]; then
        dxvk="$(curl -fsSL -o /dev/null -w '%{url_effective}' "$DXVK_REPO/releases/latest")"
        dxvk="${dxvk##*/v}"
    fi
    tarball="$CACHE/dxvk-$dxvk.tar.gz"
    if [[ ! -f "$tarball" ]]; then
        mkdir -p "$CACHE"
        echo "Downloading DXVK $dxvk"
        curl -fL --retry 3 -o "$tarball.part" "$DXVK_REPO/releases/download/v$dxvk/dxvk-$dxvk.tar.gz"
        mv -f "$tarball.part" "$tarball"
    fi
    echo "Installing DXVK $dxvk"
    tmp="$(mktemp -d)"
    tar -xzf "$tarball" -C "$tmp"
    src="$tmp/dxvk-$dxvk"
    win="$prefix/drive_c/windows"
    for d in d3d8 d3d9 d3d10core d3d11 dxgi; do
        cp -f "$src/x64/$d.dll" "$win/system32/"
        cp -f "$src/x32/$d.dll" "$win/syswow64/"
        w reg add 'HKCU\Software\Wine\DllOverrides' /v "$d" /d native /f >>"$logs/wineboot.log" 2>&1
    done
    rm -rf -- "$tmp"
    "$WINESERVER" -w
fi

(( install )) || { echo "Prefix ready (--no-install: skipped the Studio installer)."; exit 0; }

if [[ -z "$installer" ]]; then
    mkdir -p "$CACHE"
    installer="$CACHE/RobloxStudioInstaller.exe"
    echo "Downloading $INSTALLER_URL"
    curl -fL --retry 3 -o "$installer.part" "$INSTALLER_URL"
    mv -f "$installer.part" "$installer"
fi
[[ -f "$installer" ]] || { echo "error: installer not found: $installer" >&2; exit 1; }

# The installer launches Studio once it finishes, so don't wait on wineserver here.
echo "Running the Roblox Studio installer (log: $logs/installer.log)"
status=0
w "$installer" >"$logs/installer.log" 2>&1 || status=$?
echo "Installer exited with status $status"

studio="$(find "$prefix/drive_c/users" -path '*/AppData/Local/Roblox/Versions/*/RobloxStudioBeta.exe' \
          -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -n1 | cut -d' ' -f2-)"
if [[ -z "$studio" ]]; then
    echo "error: RobloxStudioBeta.exe not found after install; see $logs/installer.log" >&2
    exit 1
fi
echo "Studio installed: $studio"

# Studio updates itself into a new Versions/version-* folder and deletes the old one, so a
# launcher with the exe path fixed at install time breaks on the first update. This one looks
# up the newest RobloxStudioBeta.exe in the prefix every time it runs.
launcher="$prefix/gin-studio.sh"
cat >"$launcher" <<EOF
#!/usr/bin/env bash
# Generated by Gin's setup-prefix.sh: run the newest Roblox Studio installed in this prefix,
# on the Wayland driver. Arguments (e.g. a roblox-studio-auth: link) are passed to Studio.
prefix=$(printf '%q' "$prefix")
studio="\$(find "\$prefix/drive_c/users" -path '*/AppData/Local/Roblox/Versions/*/RobloxStudioBeta.exe' \\
          -printf '%T@ %p\\n' 2>/dev/null | sort -rn | head -n1 | cut -d' ' -f2-)"
[[ -n "\$studio" ]] || { echo "error: no RobloxStudioBeta.exe in \$prefix" >&2; exit 1; }
exec env -u DISPLAY WINEPREFIX="\$prefix" WINESERVER=$(printf '%q' "$WINESERVER") \\
    $(printf '%q' "$WINE") "\$studio" "\$@"
EOF
chmod +x "$launcher"

# Studio's login opens the host browser, which hands the token back through a roblox-studio-auth:
# link. Register a Linux handler that passes it to Studio in this prefix; Wine's own menu
# entries call a bare 'wine' that need not be on PATH, and it creates no handler for this scheme.
if (( url_handler )); then
    apps="${XDG_DATA_HOME:-$HOME/.local/share}/applications"
    desktop="gin-roblox-studio.desktop"
    mkdir -p "$apps"
    cat >"$apps/$desktop" <<EOF
[Desktop Entry]
Type=Application
Name=Roblox Studio (Gin)
Comment=Roblox Studio under Wine on Wayland ($prefix)
Exec="$launcher" %u
MimeType=x-scheme-handler/roblox-studio;x-scheme-handler/roblox-studio-auth;
NoDisplay=false
StartupWMClass=robloxstudiobeta.exe
EOF
    xdg-mime default "$desktop" x-scheme-handler/roblox-studio x-scheme-handler/roblox-studio-auth
    update-desktop-database "$apps" 2>/dev/null || true
    echo "Registered $apps/$desktop for roblox-studio: and roblox-studio-auth: links"
fi

echo
echo "Run it with:"
echo "  $launcher"
