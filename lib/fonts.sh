#!/bin/sh
# CJK fonts.
#
# A fresh CrossOver bottle has an EMPTY drive_c/windows/Fonts. Every glyph comes
# from the host's macOS fonts through Wine's font bridge. For Latin text that is
# fine. For CJK it is not:
#
#   * Wine registers every font in ~/Library/Fonts. On a machine with a few
#     hundred display fonts installed, Korean text can land on a novelty face
#     (e.g. "777Flowerbear"), and the pick changes when the font cache is
#     rebuilt — so the game looks different after a restart.
#
#   * Wine's FontLink\SystemLink chain asks for specific Windows families:
#     Korean -> GULIM.TTC,Gulim ... MALGUN.TTF,Malgun Gothic
#     Japanese -> MSGOTHIC.TTC,MS UI Gothic
#     Chinese -> SIMSUN.TTC,SimSun / MSYH.TTC,Microsoft YaHei
#     Gulim is first in the Korean chain, so installing only Malgun Gothic is
#     not enough.
#
#   * CrossOver additionally maps those names elsewhere, e.g.
#     [Software\Wine\Fonts\Replacements] "Gulim"="NanumGothic"
#     which sends the request straight back into the host font pile.
#
# Fix: install a real CJK font whose *internal* family name has been rewritten to
# the Windows name Wine is looking for, register it, and delete the Replacements
# entries. Nothing else on the system is called "Gulim", so the result is stable.

NOTO_BASE="https://github.com/googlefonts/noto-cjk/raw/main/Sans/SubsetOTF"

# fonts_targets <lang> -> "file:family:subfamily" lines
fonts_targets() {
    case "$1" in
        ko) cat <<'EOF'
gulim.ttf:Gulim:Regular
dotum.ttf:Dotum:Regular
batang.ttf:Batang:Regular
malgun.ttf:Malgun Gothic:Regular
EOF
            ;;
        ja) cat <<'EOF'
msgothic.ttf:MS Gothic:Regular
msgothic-ui.ttf:MS UI Gothic:Regular
mspgothic.ttf:MS PGothic:Regular
meiryo.ttf:Meiryo:Regular
EOF
            ;;
        zh) cat <<'EOF'
simsun.ttf:SimSun:Regular
simhei.ttf:SimHei:Regular
msyh.ttf:Microsoft YaHei:Regular
EOF
            ;;
    esac
}

fonts_source() {
    case "$1" in
        ko) echo "KR" ;;
        ja) echo "JP" ;;
        zh) echo "SC" ;;
    esac
}

fonts_have_python_deps() {
    /usr/bin/env python3 -c 'import fontTools' >/dev/null 2>&1
}

fonts_install() {
    lang="$1"
    [ -z "$lang" ] && return 0
    [ "$lang" = "none" ] && { dim "skipping CJK font setup"; return 0; }

    fontdir="$BOTTLE/drive_c/windows/Fonts"
    mkdir -p "$fontdir"

    if ! fonts_have_python_deps; then
        step "Installing fontTools (needed to rewrite font names)"
        /usr/bin/env python3 -m pip install --user --quiet fonttools \
            || die "could not install fontTools. Run: python3 -m pip install --user fonttools"
    fi

    src_tag=$(fonts_source "$lang")
    src="$CACHE/NotoSans${src_tag}-Regular.otf"
    download "$NOTO_BASE/$src_tag/NotoSans${src_tag}-Regular.otf" "$src" \
        || die "could not download Noto Sans $src_tag"

    step "Installing CJK fonts into the bottle ($lang)"
    dim "internal family names are rewritten so Wine's fallback chain finds them"

    fonts_targets "$lang" | while IFS=: read -r file family sub; do
        [ -n "$file" ] || continue
        "$REPO_ROOT/tools/rename-font.py" "$src" "$fontdir/$file" "$family" "$sub" \
            | sed 's/^/    /'
    done

    # Registry: register the files and drop CrossOver's redirections.
    /usr/bin/env python3 - "$BOTTLE" "$lang" <<'PY'
import re, sys, pathlib

bottle, lang = sys.argv[1], sys.argv[2]
targets = {
    "ko": [("Gulim", "gulim.ttf"), ("Dotum", "dotum.ttf"), ("Batang", "batang.ttf"),
           ("Malgun Gothic", "malgun.ttf")],
    "ja": [("MS Gothic", "msgothic.ttf"), ("MS UI Gothic", "msgothic-ui.ttf"),
           ("MS PGothic", "mspgothic.ttf"), ("Meiryo", "meiryo.ttf")],
    "zh": [("SimSun", "simsun.ttf"), ("SimHei", "simhei.ttf"),
           ("Microsoft YaHei", "msyh.ttf")],
}[lang]

families = {family for family, _ in targets}
add = [f'"{family} (TrueType)"="{file}"' for family, file in targets]
keys = ("[Software\\\\Microsoft\\\\Windows\\\\CurrentVersion\\\\Fonts]",
        "[Software\\\\Microsoft\\\\Windows NT\\\\CurrentVersion\\\\Fonts]")

system = pathlib.Path(bottle) / "system.reg"
text = system.read_bytes().decode("utf-8", "surrogateescape")
out = []
for line in text.split("\n"):
    if any(line.startswith(f'"{f} (TrueType)"') for f in families):
        continue                                    # replace, don't duplicate
    out.append(line)
    if line.startswith(keys):
        out.extend(add)
system.write_text("\n".join(out), errors="surrogateescape")

# [Software\Wine\Fonts\Replacements] would redirect our names back to host fonts.
user = pathlib.Path(bottle) / "user.reg"
text = user.read_bytes().decode("utf-8", "surrogateescape")
kept, removed = [], 0
for line in text.split("\n"):
    if any(line.startswith(f'"{f}"=') for f in families):
        removed += 1
        continue
    kept.append(line)
user.write_text("\n".join(kept), errors="surrogateescape")
print(f"    registered {len(add)} families, removed {removed} replacement entries")
PY
    ok "CJK fonts pinned — the choice will not drift between launches"
}

# Anti-pattern guard ---------------------------------------------------------
# osu-winello installs `gdiplus_winxp`, which on macOS replaces
# drive_c/windows/syswow64/gdiplus.dll with the native Windows XP GDI+ and sets
# "*gdiplus"="native". Native GDI+ resolves fonts itself and cannot reach
# CrossOver's macOS font bridge, so every CJK glyph renders as a tofu box.
# 32-bit apps such as osu!stable load syswow64, so they hit this.
fonts_check_gdiplus() {
    grep -aq '"\*gdiplus"="native"' "$BOTTLE/user.reg" 2>/dev/null || return 0
    warn "gdiplus is set to 'native' — this breaks CJK text rendering"
    if confirm "Revert gdiplus to Wine's built-in?"; then
        /usr/bin/env python3 - "$BOTTLE" <<'PY'
import sys, pathlib
user = pathlib.Path(sys.argv[1]) / "user.reg"
text = user.read_bytes().decode("utf-8", "surrogateescape")
kept = [l for l in text.split("\n") if l.strip() != '"*gdiplus"="native"']
user.write_text("\n".join(kept), errors="surrogateescape")
PY
        builtin="$CX/lib/wine/i386-windows/gdiplus.dll"
        [ -f "$builtin" ] && cp "$builtin" "$BOTTLE/drive_c/windows/syswow64/gdiplus.dll"
        ok "gdiplus reverted to built-in"
    fi
}
