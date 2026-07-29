#!/bin/sh
# osu!stable on macOS, via CrossOver.
# https://github.com/tanso0126/osu-stable-macos
set -eu

HERE=$(cd "$(dirname "$0")" && pwd)
REPO_ROOT="$HERE"; export REPO_ROOT
. "$HERE/lib/common.sh"
. "$HERE/lib/bottle.sh"
. "$HERE/lib/dotnet.sh"
. "$HERE/lib/fonts.sh"
. "$HERE/lib/appbundle.sh"

LANG_PACK="${LANG_PACK:-auto}"
DO_APP=1
DO_FONTS=1

usage() {
    cat <<EOF
Usage: ./install.sh [options]

  --lang <ko|ja|zh|none>  CJK font pack. Default: auto-detect from the system
                          locale, so Korean/Japanese/Chinese song titles and
                          menus render correctly.
  --bottle <name>         Bottle name (default: osu)
  --installer <path>      Use a local osu!install.exe instead of downloading
  --no-app                Skip building the .app bundle
  --no-fonts              Skip the CJK font setup
  -y, --yes               Don't prompt
  -h, --help              This message

Environment:
  CX_APP    path to CrossOver.app (default /Applications/CrossOver.app)
EOF
}

while [ $# -gt 0 ]; do
    case "$1" in
        --lang) LANG_PACK="$2"; shift 2 ;;
        --bottle) BOTTLE_NAME="$2"; shift 2
                  BOTTLE="$HOME/Library/Application Support/CrossOver/Bottles/$BOTTLE_NAME"
                  GAME_DIR="$BOTTLE/drive_c/osu!" ;;
        --installer) OSU_INSTALLER="$2"; export OSU_INSTALLER; shift 2 ;;
        --no-app) DO_APP=0; shift ;;
        --no-fonts) DO_FONTS=0; shift ;;
        -y|--yes) ASSUME_YES=1; shift ;;
        -h|--help) usage; exit 0 ;;
        *) die "unknown option: $1 (try --help)" ;;
    esac
done

if [ "$LANG_PACK" = "auto" ]; then
    case "${LANG:-}${LC_ALL:-}" in
        ko*|*ko_KR*) LANG_PACK=ko ;;
        ja*|*ja_JP*) LANG_PACK=ja ;;
        zh*|*zh_CN*|*zh_TW*) LANG_PACK=zh ;;
        *) LANG_PACK=$(/usr/bin/defaults read -g AppleLocale 2>/dev/null | cut -c1-2 | tr 'A-Z' 'a-z')
           case "$LANG_PACK" in ko|ja|zh) ;; *) LANG_PACK=none ;; esac ;;
    esac
fi

printf '\n  osu!stable on macOS  —  CrossOver bottle installer\n\n'
[ "$(uname -s)" = "Darwin" ] || die "this installer is macOS-only"
cx_check
mkdir -p "$CACHE"

info "macOS      $(sw_vers -productVersion) ($(uname -m))"
info "CrossOver  $(cx_version)"
info "bottle     $BOTTLE_NAME"
info "fonts      $LANG_PACK"
printf '\n'

case "$(cx_version)" in
    2[0-4].*|1*) warn "CrossOver $(cx_version) is old; 24+ is recommended on Apple Silicon" ;;
esac

bottle_create
osu_install
dotnet_install
[ "$DO_FONTS" = "1" ] && { fonts_check_gdiplus; fonts_install "$LANG_PACK"; }
if [ "$DO_APP" = "1" ]; then
    app_build
    app_set_default_handler
fi

cat <<EOF

  ${C_GRN}Done.${C_RESET}

  Launch osu! from Launchpad or Spotlight ("$APP_NAME").
  .osz / .osk / .osr files open with it by default.

  Notes
    * Don't use the CrossOver GUI for this bottle — see docs/TROUBLESHOOTING.md
    * Close osu! before editing osu!.<user>.cfg; it rewrites the file on exit
    * Coming from osu!lazer? tools/lazer-migrate/ moves beatmaps and scores

EOF
