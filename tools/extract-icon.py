#!/usr/bin/env python3
"""Pull the application icon out of a Windows PE binary and write a .icns.

Walks the PE resource directory for RT_GROUP_ICON / RT_ICON, rebuilds a .ico in
memory, then hands the largest image to iconutil. Avoids a dependency on
wrestool/icoutils, which are not on macOS by default.

    extract-icon.py <exe> <out.icns>
"""
import os
import struct
import subprocess
import sys
import tempfile

RT_ICON, RT_GROUP_ICON = 3, 14


def _resource_root(data):
    pe = struct.unpack_from("<I", data, 0x3C)[0]
    if data[pe:pe + 4] != b"PE\0\0":
        raise ValueError("not a PE binary")
    n_sections, opt_size = struct.unpack_from("<HH", data, pe + 6)[0], struct.unpack_from("<H", data, pe + 20)[0]
    magic = struct.unpack_from("<H", data, pe + 24)[0]
    dd = pe + 24 + (96 if magic == 0x10B else 112)
    res_rva = struct.unpack_from("<I", data, dd + 2 * 8)[0]

    sections = []
    base = pe + 24 + opt_size
    for i in range(n_sections):
        off = base + 40 * i
        vsize, vaddr, rsize, raddr = struct.unpack_from("<IIII", data, off + 8)
        sections.append((vaddr, vsize, raddr, rsize))

    def rva_to_off(rva):
        for vaddr, vsize, raddr, rsize in sections:
            if vaddr <= rva < vaddr + max(vsize, rsize):
                return raddr + (rva - vaddr)
        raise KeyError(rva)

    return rva_to_off(res_rva), rva_to_off


def _entries(data, off):
    n_named, n_id = struct.unpack_from("<HH", data, off + 12)
    out = []
    for i in range(n_named + n_id):
        name, offset = struct.unpack_from("<II", data, off + 16 + 8 * i)
        out.append((name & 0x7FFFFFFF, name >> 31, offset & 0x7FFFFFFF, offset >> 31))
    return out


def extract_ico(exe):
    data = open(exe, "rb").read()
    root, rva_to_off = _resource_root(data)

    def find(off, wanted):
        for nid, is_named, doff, is_dir in _entries(data, off):
            if not is_named and nid == wanted:
                return root + doff
        return None

    def leaf(off):
        for _, _, doff, is_dir in _entries(data, off):
            if is_dir:
                return leaf(root + doff)
            rva, size = struct.unpack_from("<II", data, root + doff)
            start = rva_to_off(rva)
            return data[start:start + size]

    icons = {}
    icon_dir = find(root, RT_ICON)
    for nid, _, doff, _ in _entries(data, icon_dir):
        icons[nid] = leaf(root + doff)

    group_dir = find(root, RT_GROUP_ICON)
    group = leaf(root + _entries(data, group_dir)[0][2])

    count = struct.unpack_from("<H", group, 4)[0]
    header, images, offset = bytearray(struct.pack("<HHH", 0, 1, count)), [], 6 + 16 * count
    for i in range(count):
        w, h, colours, res, planes, bits, size, ident = struct.unpack_from("<BBBBHHIH", group, 6 + 14 * i)
        blob = icons[ident]
        header += struct.pack("<BBBBHHII", w, h, colours, res, planes, bits, len(blob), offset)
        images.append(blob)
        offset += len(blob)
    return bytes(header + b"".join(images))


def main(exe, out):
    try:
        from PIL import Image
    except ImportError:
        sys.exit("Pillow is required:  python3 -m pip install --user pillow")
    import io

    ico = Image.open(io.BytesIO(extract_ico(exe)))
    best = None
    for size in ico.ico.sizes():
        try:
            frame = ico.ico.getimage(size).convert("RGBA")
        except Exception:
            continue
        if best is None or frame.size[0] * frame.size[1] > best.size[0] * best.size[1]:
            best = frame
    if best is None:
        sys.exit("no usable icon image found")

    with tempfile.TemporaryDirectory() as tmp:
        iconset = os.path.join(tmp, "icon.iconset")
        os.makedirs(iconset)
        for px in (16, 32, 128, 256, 512):
            best.resize((px, px), Image.LANCZOS).save(f"{iconset}/icon_{px}x{px}.png")
            best.resize((px * 2, px * 2), Image.LANCZOS).save(f"{iconset}/icon_{px}x{px}@2x.png")
        subprocess.run(["iconutil", "-c", "icns", iconset, "-o", out], check=True)
    print(f"{out}  (source {best.size[0]}x{best.size[1]})")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
