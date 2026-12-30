"""
Generates a seamless 32x32 pixel-art vintage cloth & crosshatch shading grain texture
so palette-mapped character models get crisp tactile pixel-art surface texture matching
the vintage train interior.
"""
import os
import struct
import zlib

OUT_DIR = os.path.join(
    os.path.dirname(os.path.dirname(os.path.abspath(__file__))),
    "Assets", "Textures", "Retro"
)
os.makedirs(OUT_DIR, exist_ok=True)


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


def make_cloth_grain():
    w, h = 32, 32
    px = []
    for y in range(h):
        for x in range(w):
            # Subtle vintage tweed / woven wool pixel pattern centered around 216 (neutral ~0.85..1.0)
            v = 224
            if (x + y) % 2 == 0:
                v += 12
            else:
                v -= 12
            # Subtle vertical tailored seam / twill diagonal accent
            if (x + y * 2) % 8 == 0:
                v -= 18
            elif (x - y) % 12 == 0:
                v += 14
            # Occasional subtle organic pixel tooth
            hval = (x * 17 + y * 31) % 19
            if hval == 0:
                v -= 22
            elif hval == 7:
                v += 16
            v = max(145, min(255, v))
            px.append((v, v, v, 255))
    write_png(os.path.join(OUT_DIR, "char_cloth_grain.png"), w, h, px)
    print("Generated char_cloth_grain.png!")


if __name__ == "__main__":
    make_cloth_grain()
