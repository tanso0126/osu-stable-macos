#!/bin/sh
# Bottle creation.
#
# Why not just use the CrossOver GUI?
# On CrossOver 25.x the installer UI can deadlock in
# `installationCompleted -> revealNewBottle`: the main thread waits on Python's
# GIL while a worker thread waits on the main thread. The app hangs and has to
# be force-quit, and no bottle is produced. `cxbottle` does the same work from
# the command line without touching that code path.

bottle_exists() { [ -f "$BOTTLE/system.reg" ]; }

bottle_create() {
    if bottle_exists; then
        ok "bottle '$BOTTLE_NAME' already exists"
        return 0
    fi
    kill_stale_wine
    step "Creating 64-bit Windows 10 bottle '$BOTTLE_NAME'"
    dim "using cxbottle CLI (the GUI deadlocks on CrossOver 25.x)"
    "$CX/bin/cxbottle" --bottle "$BOTTLE_NAME" --create \
        --template win10_64 --description "osu!stable" >/dev/null 2>&1 \
        || die "cxbottle failed to create the bottle"
    bottle_exists || die "bottle directory was not created: $BOTTLE"
    ok "bottle created at $BOTTLE"
}

# osu!'s own installer downloads the game, so all we do is drop the stub in and
# run it. It renames itself to osu!.exe and pulls the rest from ppy's CDN.
osu_install() {
    if [ -f "$GAME_DIR/osu!.exe" ] && [ -f "$GAME_DIR/osu!.cfg" ]; then
        ok "osu! already installed"
        return 0
    fi
    mkdir -p "$GAME_DIR"

    installer="${OSU_INSTALLER:-}"
    if [ -n "$installer" ]; then
        [ -f "$installer" ] || die "installer not found: $installer"
    else
        installer="$CACHE/osu!install.exe"
        download "https://m1.ppy.sh/r/osu!install.exe" "$installer" \
            || die "could not download the osu! installer.
       Grab it from https://osu.ppy.sh/home/download and re-run with:
       OSU_INSTALLER=/path/to/osu!install.exe ./install.sh"
    fi

    cp "$installer" "$GAME_DIR/osu!install.exe"
    step "Running the osu! installer (downloads ~100 MB, please wait)"
    ( cd "$GAME_DIR" && wine_run 'C:\osu!\osu!install.exe' >/dev/null 2>&1 & )

    i=0
    while [ "$i" -lt 600 ]; do
        [ -f "$GAME_DIR/osu!.cfg" ] && break
        sleep 2
        i=$((i + 2))
        [ $((i % 60)) -eq 0 ] && info "still downloading... (${i}s)"
    done
    [ -f "$GAME_DIR/osu!.cfg" ] || die "osu! install did not complete — check $GAME_DIR/Logs/"

    sleep 3
    /usr/bin/pkill -9 -f 'osu!install.exe' 2>/dev/null || true
    rm -f "$GAME_DIR/osu!install.exe"
    ok "osu! installed ($(du -sh "$GAME_DIR" 2>/dev/null | cut -f1))"
}
