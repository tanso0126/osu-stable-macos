#!/bin/sh
# Shared helpers. POSIX sh — macOS ships an old bash, so don't rely on bash 4 features.

# Repo root, resolved from this file so it works however install.sh is invoked.
REPO_ROOT=${REPO_ROOT:-$(cd "$(dirname "$0")" 2>/dev/null && pwd)}

CX_APP="${CX_APP:-/Applications/CrossOver.app}"
CX="$CX_APP/Contents/SharedSupport/CrossOver"
BOTTLE_NAME="${BOTTLE_NAME:-osu}"
BOTTLE="$HOME/Library/Application Support/CrossOver/Bottles/$BOTTLE_NAME"
# Consumed by the scripts that source this file, not by common.sh itself.
# shellcheck disable=SC2034
GAME_DIR="$BOTTLE/drive_c/osu!"
# shellcheck disable=SC2034
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/osu-stable-macos"

if [ -t 1 ] && [ -z "${NO_COLOR:-}" ]; then
    C_RESET=$(printf '\033[0m');  C_DIM=$(printf '\033[2m')
    C_RED=$(printf '\033[31m');   C_GRN=$(printf '\033[32m')
    C_YEL=$(printf '\033[33m');   C_BLU=$(printf '\033[34m')
else
    C_RESET=; C_DIM=; C_RED=; C_GRN=; C_YEL=; C_BLU=
fi

step() { printf '%s==>%s %s\n' "$C_BLU" "$C_RESET" "$*"; }
info() { printf '    %s\n' "$*"; }
ok()   { printf '    %s[ok]%s %s\n' "$C_GRN" "$C_RESET" "$*"; }
warn() { printf '    %s[warn]%s %s\n' "$C_YEL" "$C_RESET" "$*" >&2; }
die()  { printf '%serror:%s %s\n' "$C_RED" "$C_RESET" "$*" >&2; exit 1; }
dim()  { printf '    %s%s%s\n' "$C_DIM" "$*" "$C_RESET"; }

# --- CrossOver -------------------------------------------------------------
# $CX/bin/wine is a Perl wrapper: it mangles arguments passed through to the
# Windows binary and needs CX_BOTTLE to be set. $CX/bin/wineloader is the real
# Mach-O wine binary and behaves like upstream wine. Always use wineloader for
# anything scripted.
cx_check() {
    [ -d "$CX_APP" ] || die "CrossOver not found at $CX_APP
       Install it, or set CX_APP=/path/to/CrossOver.app"
    [ -x "$CX/bin/wineloader" ] || die "wineloader missing — is this a valid CrossOver install?"
}

cx_version() {
    /usr/bin/defaults read "$CX_APP/Contents/Info.plist" CFBundleShortVersionString 2>/dev/null \
        || echo "unknown"
}

# Run a Windows program inside the bottle.
wine_run() {
    CX_ROOT="$CX" WINEPREFIX="$BOTTLE" WINEDLLPATH="$CX/lib/wine" WINEDEBUG="${WINEDEBUG:--all}" \
        "$CX/bin/wineloader" "$@"
}

wine_wait() {
    CX_ROOT="$CX" WINEPREFIX="$BOTTLE" "$CX/bin/wineserver" -w 2>/dev/null || true
}

osu_running() { /usr/bin/pgrep -f 'C:\\osu!\\osu!\.exe' >/dev/null 2>&1; }

osu_stop() {
    osu_running || return 0
    step "Stopping osu! (it rewrites its config on exit)"
    /usr/bin/pkill -9 -f 'C:\\osu!\\osu!\.exe' 2>/dev/null || true
    sleep 2
}

# Kill wine daemons left behind by earlier runs. Stale winedevice processes are
# the usual cause of CrossOver's GUI hanging when creating a new bottle.
kill_stale_wine() {
    if /usr/bin/pgrep -f 'winedevice.exe' >/dev/null 2>&1; then
        warn "stale winedevice processes found — terminating"
        /usr/bin/pkill -9 -f 'winedevice.exe' 2>/dev/null || true
        /usr/bin/pkill -9 -f 'wineserver' 2>/dev/null || true
        sleep 2
    fi
}

require_cmd() {
    for c in "$@"; do
        command -v "$c" >/dev/null 2>&1 || die "required command not found: $c"
    done
}

download() {
    # download <url> <dest>
    [ -f "$2" ] && return 0
    mkdir -p "$(dirname "$2")"
    info "downloading $(basename "$2")"
    /usr/bin/curl -fL --progress-bar -o "$2.part" "$1" || { rm -f "$2.part"; return 1; }
    mv "$2.part" "$2"
}

confirm() {
    # confirm <prompt> ; returns 0 on yes. Auto-yes when ASSUME_YES=1.
    [ "${ASSUME_YES:-0}" = "1" ] && return 0
    printf '    %s [y/N] ' "$1"
    read -r a
    case "$a" in [Yy]*) return 0 ;; *) return 1 ;; esac
}
