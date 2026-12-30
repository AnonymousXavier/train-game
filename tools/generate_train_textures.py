"""
Generates crisp seamless 32x32 vintage pixel-art textures for 3 Days to Die
(matching the Victorian/colonial mahogany, burgundy velvet, and gold floral
wallpaper cutaway reference image). Pure Python, zero dependencies.
"""
import os
import struct
import zlib

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "Assets", "Textures", "Retro"
)
os.makedirs(OUT_DIR, exist_ok=True)


def hex_rgba(h, a=255):
    h = h.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), a)


def write_png(path, w, h, pixels):
    raw = bytearray()
    for y in range(h):
        raw.append(0)
        row = y * w
        for x in range(w):
            raw.extend(pixels[row + x])

    def chunk(tag, data):
        crc = zlib.crc32(tag + data) & 0xFFFFFFFF
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", crc)

    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=9)
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", idat) + chunk(b"IEND", b""))


def make_mahogany():
    w, h = 32, 32
    dk = hex_rgba("#2b130a")
    md = hex_rgba("#4a2414")
    lt = hex_rgba("#69361e")
    hi = hex_rgba("#824728")
    px = [md] * (w * h)
    for y in range(h):
        for x in range(w):
            # Vertical wainscoting panels every 8px
            if x % 8 == 0:
                px[y * w + x] = dk
            elif x % 8 == 1:
                px[y * w + x] = lt
            elif x % 8 == 7:
                px[y * w + x] = dk
            else:
                # Subtle pixel wood grain
                v = (x * 7 + y * 3 + (x // 8) * 11) % 13
                if v == 0:
                    px[y * w + x] = lt
                elif v == 5:
                    px[y * w + x] = dk
                elif v == 9 and x % 8 in (2, 3):
                    px[y * w + x] = hi
            # Horizontal chair-rail moulding near top & bottom
            if y in (0, 1, 30, 31):
                px[y * w + x] = dk if y in (0, 31) else hi
    write_png(os.path.join(OUT_DIR, "mahogany_wood.png"), w, h, px)


def make_floral_wallpaper():
    w, h = 32, 32
    bg = hex_rgba("#c99953")
    bg_dk = hex_rgba("#b5833f")
    bg_lt = hex_rgba("#dbaf69")
    fl_dk = hex_rgba("#7a2224")
    fl_md = hex_rgba("#a8342e")
    fl_hi = hex_rgba("#d45742")
    leaf = hex_rgba("#736b32")
    px = [bg] * (w * h)
    # Subtle vertical damask stripes
    for y in range(h):
        for x in range(w):
            if x % 8 in (0, 1):
                px[y * w + x] = bg_dk
            elif x % 8 == 4 and y % 2 == 0:
                px[y * w + x] = bg_lt

    # Repeating vintage crimson floral motifs (offset grid)
    centers = [(8, 8), (24, 8), (16, 24), (0, 24)]
    for cx, cy in centers:
        # Leaves
        for dx, dy in [(-3, 2), (3, 2), (-2, -3), (2, -3), (0, 4)]:
            px[((cy + dy) % h) * w + ((cx + dx) % w)] = leaf
        # Petals
        for dx, dy in [(0, -2), (0, 2), (-2, 0), (2, 0), (-1, -1), (1, -1), (-1, 1), (1, 1)]:
            px[((cy + dy) % h) * w + ((cx + dx) % w)] = fl_md
        for dx, dy in [(0, -1), (0, 1), (-1, 0), (1, 0)]:
            px[((cy + dy) % h) * w + ((cx + dx) % w)] = fl_hi
        px[(cy % h) * w + (cx % w)] = fl_dk
    write_png(os.path.join(OUT_DIR, "floral_wallpaper.png"), w, h, px)


def make_burgundy_velvet():
    w, h = 32, 32
    dk = hex_rgba("#4a111a")
    md = hex_rgba("#781e2c")
    lt = hex_rgba("#9c2d3e")
    hi = hex_rgba("#b84050")
    gold = hex_rgba("#d4a146")
    px = [md] * (w * h)
    for y in range(h):
        for x in range(w):
            # Quilted velvet weave + subtle tufted diamond buttons
            if (x + y) % 8 == 0 or (x - y) % 8 == 0:
                px[y * w + x] = dk
            elif (x + y) % 4 == 0:
                px[y * w + x] = lt
            if x % 8 == 4 and y % 8 == 4:
                px[y * w + x] = hi
    # Gold piping border along bottom
    for x in range(w):
        px[30 * w + x] = gold
        px[31 * w + x] = dk
    write_png(os.path.join(OUT_DIR, "burgundy_velvet.png"), w, h, px)


def make_oak_planks():
    w, h = 32, 32
    dk = hex_rgba("#381d0f")
    md = hex_rgba("#6e3f22")
    lt = hex_rgba("#8c5530")
    hi = hex_rgba("#ab6f41")
    px = [md] * (w * h)
    for y in range(h):
        plank = y // 8
        for x in range(w):
            if y % 8 == 0:
                px[y * w + x] = dk
            elif y % 8 == 1:
                px[y * w + x] = hi
            elif (x + plank * 13) % 16 == 0:
                px[y * w + x] = dk
            else:
                v = (x * 5 + y * 9) % 11
                if v == 0:
                    px[y * w + x] = lt
                elif v == 4:
                    px[y * w + x] = dk
    write_png(os.path.join(OUT_DIR, "oak_planks.png"), w, h, px)


def make_storage_crate():
    w, h = 32, 32
    dk = hex_rgba("#2b180e")
    md = hex_rgba("#5c361f")
    lt = hex_rgba("#825131")
    iron = hex_rgba("#3a404d")
    px = [md] * (w * h)
    for y in range(h):
        for x in range(w):
            if x in (0, 1, 30, 31) or y in (0, 1, 30, 31):
                px[y * w + x] = dk
            elif x in (2, 3, 28, 29) or y in (2, 3, 28, 29):
                px[y * w + x] = lt
            elif abs(x - y) <= 1:
                px[y * w + x] = lt
            elif y % 6 == 0:
                px[y * w + x] = dk
            if (x < 4 or x > 27) and (y < 4 or y > 27):
                px[y * w + x] = iron
    write_png(os.path.join(OUT_DIR, "storage_crate.png"), w, h, px)


if __name__ == "__main__":
    make_mahogany()
    make_floral_wallpaper()
    make_burgundy_velvet()
    make_oak_planks()
    make_storage_crate()
    print("Generated 5 vintage pixel-art train textures!")
