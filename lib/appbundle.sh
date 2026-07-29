#!/bin/sh
# The .app bundle.
#
# Two things matter here.
#
# 1. It must not go through the CrossOver GUI. The bundle calls wineloader
#    directly, so the code path that deadlocks is never touched.
#
# 2. It has to be an AppleScript applet, not a shell script. macOS does not pass
#    file arguments to a shell-script bundle as argv; it sends an `odoc` Apple
#    Event, which a shell script cannot receive. So double-clicking a .osz would
#    just launch the game and drop the file. An AppleScript applet has a real
#    `on open` handler, so file association actually works.

APP_NAME="${APP_NAME:-osu!stable}"
APP_DIR="${APP_DIR:-/Applications}"
APP="$APP_DIR/$APP_NAME.app"

app_write_launcher() {
    cat > "$1" <<EOF
#!/bin/sh
# Launch osu!stable inside the CrossOver bottle, optionally importing files.
# Display and skin settings are left alone — osu! owns its own config.

CX="$CX"
BOTTLE="$BOTTLE"

fail() {
    /usr/bin/osascript -e "display alert \"$APP_NAME\" message \"\$1\" as critical" >/dev/null 2>&1
    exit 1
}
[ -x "\$CX/bin/wineloader" ] || fail "CrossOver not found at \$CX"
[ -f "\$BOTTLE/drive_c/osu!/osu!.exe" ] || fail "osu! is not installed in the bottle"

export CX_ROOT="\$CX" WINEPREFIX="\$BOTTLE" WINEDLLPATH="\$CX/lib/wine" WINEDEBUG=-all
cd "\$BOTTLE/drive_c/osu!" || fail "cannot enter the game directory"

running() { /usr/bin/pgrep -f 'C:\\\\osu!\\\\osu!\\.exe' >/dev/null 2>&1; }
focus() {
    /usr/bin/osascript -e 'tell application "System Events" to set frontmost of (first process whose name contains "wineloader") to true' >/dev/null 2>&1
}

if [ \$# -eq 0 ]; then
    if running; then focus; exit 0; fi
    exec "\$CX/bin/wineloader" 'C:\\osu!\\osu!.exe'
fi

# The bottle maps z: to /, so a POSIX path becomes Z:\\...
# osu! forwards to an existing instance when one is already running.
was_running=0
running && was_running=1
first=1
for f in "\$@"; do
    [ -e "\$f" ] || continue
    win="Z:\$(printf '%s' "\$f" | sed 's|/|\\\\|g')"
    if [ "\$was_running" = 0 ] && [ "\$first" = 1 ]; then
        "\$CX/bin/wineloader" 'C:\\osu!\\osu!.exe' "\$win" &
        i=0
        while [ \$i -lt 90 ]; do running && break; /bin/sleep 1; i=\$((i+1)); done
        /bin/sleep 3
        was_running=1
    else
        "\$CX/bin/wineloader" 'C:\\osu!\\osu!.exe' "\$win" >/dev/null 2>&1
    fi
    first=0
done
focus
EOF
    chmod +x "$1"
}

app_build() {
    require_cmd osacompile iconutil
    tmp=$(mktemp -d)
    trap 'rm -rf "$tmp"' EXIT

    cat > "$tmp/main.applescript" <<'AS'
on runLauncher(argList)
	set shPath to POSIX path of (path to resource "launch.sh")
	set cmd to quoted form of shPath
	repeat with a in argList
		set cmd to cmd & " " & quoted form of (a as text)
	end repeat
	do shell script cmd & " > /dev/null 2>&1 &"
end runLauncher

on run
	runLauncher({})
end run

on open theFiles
	set posixList to {}
	repeat with f in theFiles
		set end of posixList to POSIX path of f
	end repeat
	runLauncher(posixList)
end open
AS

    step "Building $APP_NAME.app"
    osacompile -o "$tmp/app.app" "$tmp/main.applescript" >/dev/null 2>&1 \
        || die "osacompile failed"

    app_write_launcher "$tmp/app.app/Contents/Resources/launch.sh"

    if [ -f "$GAME_DIR/osu!.exe" ]; then
        if "$REPO_ROOT/tools/extract-icon.py" "$GAME_DIR/osu!.exe" \
             "$tmp/app.app/Contents/Resources/osu.icns" >/dev/null 2>&1; then
            info "icon extracted from osu!.exe"
        else
            warn "could not extract the icon — using the default applet icon"
        fi
    fi
    # The stock applet ships its own icon in Assets.car, which would win.
    rm -f "$tmp/app.app/Contents/Resources/droplet.icns" \
          "$tmp/app.app/Contents/Resources/Assets.car"

    /usr/bin/env python3 - "$tmp/app.app/Contents/Info.plist" "$APP_NAME" <<'PY'
import plistlib, sys
path, name = sys.argv[1], sys.argv[2]
with open(path, "rb") as fh:
    plist = plistlib.load(fh)

def doc(desc, ext, uti):
    return {"CFBundleTypeName": desc, "CFBundleTypeRole": "Viewer",
            "LSHandlerRank": "Owner", "CFBundleTypeExtensions": [ext],
            "CFBundleTypeIconFile": "osu.icns", "LSItemContentTypes": [uti]}

def uti(ident, desc, ext, zipped=True):
    conforms = ["public.data"] + (["public.zip-archive"] if zipped else [])
    return {"UTTypeIdentifier": ident, "UTTypeDescription": desc,
            "UTTypeConformsTo": conforms,
            "UTTypeTagSpecification": {"public.filename-extension": [ext]}}

plist.update({
    "CFBundleName": name, "CFBundleDisplayName": name,
    "CFBundleIdentifier": "local.osu.stable.crossover",
    "CFBundleIconFile": "osu.icns",
    "CFBundleShortVersionString": "1.0", "CFBundleVersion": "1.0",
    "LSApplicationCategoryType": "public.app-category.games",
    "LSMinimumSystemVersion": "11.0", "NSHighResolutionCapable": True,
    "CFBundleDocumentTypes": [
        doc("osu! beatmap archive", "osz", "sh.ppy.osu.beatmap"),
        doc("osu! skin", "osk", "sh.ppy.osu.skin"),
        doc("osu! replay", "osr", "sh.ppy.osu.replay"),
    ],
    "UTExportedTypeDeclarations": [
        uti("sh.ppy.osu.beatmap", "osu! beatmap archive", "osz"),
        uti("sh.ppy.osu.skin", "osu! skin", "osk"),
        uti("sh.ppy.osu.replay", "osu! replay", "osr", zipped=False),
    ],
})
plist.pop("CFBundleIconName", None)     # would pull the applet icon back in
with open(path, "wb") as fh:
    plistlib.dump(plist, fh)
PY

    rm -rf "$APP"
    mkdir -p "$APP_DIR"
    cp -R "$tmp/app.app" "$APP"
    /usr/bin/codesign --force --deep -s - "$APP" >/dev/null 2>&1 || true

    LSREG=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
    [ -x "$LSREG" ] && "$LSREG" -f "$APP"
    ok "installed $APP"
}

app_set_default_handler() {
    /usr/bin/env python3 - <<'PY' 2>/dev/null || warn "could not set the default handler (pyobjc missing?)"
import LaunchServices as LS
BUNDLE = "local.osu.stable.crossover"
for uti in ("sh.ppy.osu.beatmap", "sh.ppy.osu.skin", "sh.ppy.osu.replay"):
    LS.LSSetDefaultRoleHandlerForContentType(uti, LS.kLSRolesAll, BUNDLE)
print("    .osz / .osk / .osr now open with osu!stable")
PY
}
