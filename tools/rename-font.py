#!/usr/bin/env python3
"""Rewrite a font's internal name table so Wine resolves it as a Windows font.

Wine matches fonts by the family name inside the file, not by filename. Copying
NotoSansKR-Regular.otf to malgun.ttf therefore does nothing: Wine still sees
"Noto Sans KR" and its Korean fallback chain, which asks for "Malgun Gothic",
never finds it.

This rewrites nameIDs 1/2/4/6 (and drops the typographic 16/17 pair, which would
otherwise override the family) so the file really is called e.g. "Gulim".

    rename-font.py <src> <dst> <family> [subfamily]
"""
import os
import sys

try:
    from fontTools.ttLib import TTFont
except ImportError:
    sys.exit("fontTools is required:  python3 -m pip install --user fonttools")

WIN, MAC = (3, 1, 0x409), (1, 0, 0)


def rename(src, dst, family, subfamily="Regular"):
    font = TTFont(src)
    name = font["name"]

    # 16/17 (typographic family/subfamily) win over 1/2 when present.
    for record in list(name.names):
        if record.nameID in (16, 17):
            name.names.remove(record)

    full = family if subfamily.lower() == "regular" else f"{family} {subfamily}"
    postscript = full.replace(" ", "")
    values = {1: family, 2: subfamily, 3: f"{full}:osu-stable-macos", 4: full, 6: postscript}

    for name_id, value in values.items():
        for platform in (WIN, MAC):
            name.setName(value, name_id, *platform)

    os.makedirs(os.path.dirname(dst) or ".", exist_ok=True)
    font.save(dst)
    return full


if __name__ == "__main__":
    if not 4 <= len(sys.argv) <= 5:
        sys.exit(__doc__)
    result = rename(sys.argv[1], sys.argv[2], sys.argv[3],
                    sys.argv[4] if len(sys.argv) == 5 else "Regular")
    print(f"{os.path.basename(sys.argv[2])} -> {result}")
