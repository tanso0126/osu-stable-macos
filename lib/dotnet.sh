#!/bin/sh
# .NET Framework 4.8.
#
# osu!stable is a .NET application. CrossOver ships wine-mono, but osu! crashes
# on it:
#
#   * Assertion at mono/utils/mono-error.c:647,
#     condition `error_code != MONO_ERROR_CLEANUP_CALLED_SENTINEL' not met
#
# The real Microsoft .NET Framework is required. winetricks installs it, but it
# cannot drive CrossOver directly: $CX/bin/wine is a Perl wrapper that mangles
# the arguments winetricks passes ("winewrapper.exe:error: cannot execute ...").
# We put a shim directory on PATH whose `wine`/`wine64` exec the real
# wineloader binary with the bottle's environment pre-set.

WINETRICKS_URL="https://raw.githubusercontent.com/Winetricks/winetricks/master/src/winetricks"

shim_build() {
    SHIM="$CACHE/shim"
    mkdir -p "$SHIM"
    for n in wine wine64; do
        cat > "$SHIM/$n" <<EOF
#!/bin/sh
export CX_ROOT="$CX" WINEPREFIX="$BOTTLE" WINEDLLPATH="$CX/lib/wine" WINEDEBUG=-all
exec "$CX/bin/wineloader" "\$@"
EOF
        chmod +x "$SHIM/$n"
    done
    cat > "$SHIM/wineserver" <<EOF
#!/bin/sh
export CX_ROOT="$CX" WINEPREFIX="$BOTTLE"
exec "$CX/bin/wineserver" "\$@"
EOF
    chmod +x "$SHIM/wineserver"
}

dotnet_installed() {
    [ -f "$BOTTLE/drive_c/windows/dotnet48.installed.workaround" ] && return 0
    grep -aq '"\*mscoree"="native"' "$BOTTLE/user.reg" 2>/dev/null
}

dotnet_install() {
    if dotnet_installed; then
        ok ".NET Framework 4.8 already installed"
        return 0
    fi
    shim_build
    download "$WINETRICKS_URL" "$CACHE/winetricks" || die "could not download winetricks"
    chmod +x "$CACHE/winetricks"

    step "Installing .NET Framework 4.8 (10-20 minutes, downloads ~130 MB)"
    dim "wine-mono cannot run osu!stable — the real .NET is required"
    dim "cabextract is taken from CrossOver, so PATH order matters here"

    osu_stop
    kill_stale_wine

    # $CX/bin is on PATH for cabextract; $SHIM must come first so our wine wins.
    PATH="$CACHE/shim:$CX/bin:$PATH" \
    WINE="$CACHE/shim/wine" WINESERVER="$CACHE/shim/wineserver" \
    WINEPREFIX="$BOTTLE" CX_ROOT="$CX" W_OPT_UNATTENDED=1 WINEDEBUG=-all \
        "$CACHE/winetricks" -q -f nocrashdialog autostart_winedbg=disabled dotnet48 \
        > "$CACHE/winetricks-dotnet48.log" 2>&1

    if dotnet_installed; then
        ok ".NET Framework 4.8 installed"
    else
        die ".NET install failed — see $CACHE/winetricks-dotnet48.log"
    fi
}

# osu-winello (the Linux installer) also applies `gdiplus_winxp` and `meiryo`.
# Do NOT copy that here; see lib/fonts.sh and docs/TROUBLESHOOTING.md.
