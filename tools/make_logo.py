"""Generate the Kwasman Links Ventures brand icons as PNGs.

Pure Python (zlib + struct only) so it runs anywhere, including Termux with
no Pillow. Draws a rounded-square badge in the brand orange with a white
"K" monogram, supersampled 4x for antialiasing.

Usage:
    python3 tools/make_logo.py

Writes:
    web/favicon.png
    web/icons/Icon-192.png
    web/icons/Icon-512.png
    web/icons/Icon-maskable-192.png
    web/icons/Icon-maskable-512.png
    assets/images/logo.png
"""
import os
import struct
import zlib

BRAND = (0xF9, 0x73, 0x16)      # AppColors.brand
BACKGROUND = (0x0F, 0x17, 0x2A)  # AppColors.background
WHITE = (0xFF, 0xFF, 0xFF)

SS = 4  # supersampling factor


def write_png(path, width, height, pixels):
    """pixels: bytearray of RGBA rows, length width*height*4."""
    raw = bytearray()
    stride = width * 4
    for y in range(height):
        raw.append(0)  # filter type 0 (None)
        raw.extend(pixels[y * stride:(y + 1) * stride])

    def chunk(tag, data):
        out = struct.pack('>I', len(data)) + tag + data
        return out + struct.pack('>I', zlib.crc32(tag + data) & 0xFFFFFFFF)

    png = b'\x89PNG\r\n\x1a\n'
    png += chunk(b'IHDR', struct.pack('>IIBBBBB', width, height, 8, 6, 0, 0, 0))
    png += chunk(b'IDAT', zlib.compress(bytes(raw), 9))
    png += chunk(b'IEND', b'')
    os.makedirs(os.path.dirname(path) or '.', exist_ok=True)
    with open(path, 'wb') as fh:
        fh.write(png)


def rounded_rect_alpha(x, y, size, radius):
    """Coverage in [0,1] for a rounded square filling the canvas."""
    cx = min(max(x, radius), size - radius)
    cy = min(max(y, radius), size - radius)
    dx, dy = x - cx, y - cy
    dist = (dx * dx + dy * dy) ** 0.5
    if dist <= radius:
        return 1.0
    return 0.0


def in_k(x, y, size):
    """True if (x, y) lies inside the 'K' monogram strokes.

    Coordinates are normalised to a 0..1 box, then mapped to a glyph area
    inset from the badge edge.
    """
    u = (x / size - 0.28) / 0.44
    v = (y / size - 0.24) / 0.52
    if not (0.0 <= u <= 1.0 and 0.0 <= v <= 1.0):
        return False
    stem = 0.0 <= u <= 0.26
    # Upper arm: from the stem's mid-point up to the top-right.
    if 0.26 <= u <= 1.0:
        t = (u - 0.26) / 0.74
        arm_y = 0.5 - 0.5 * t
        if abs(v - arm_y) <= 0.14:
            return True
        # Lower leg: from the stem's mid-point down to the bottom-right.
        leg_y = 0.5 + 0.5 * t
        if abs(v - leg_y) <= 0.14:
            return True
    return stem


def render(size, maskable=False):
    """Render one icon at `size` px. Maskable icons get extra safe padding."""
    big = size * SS
    # Maskable icons must keep their content inside the central 80% circle.
    scale = 0.72 if maskable else 1.0
    radius = big * (0.5 if maskable else 0.22)

    pixels = bytearray(size * size * 4)
    for py in range(size):
        for px in range(size):
            acc = [0.0, 0.0, 0.0, 0.0]
            for sy in range(SS):
                for sx in range(SS):
                    x = px * SS + sx + 0.5
                    y = py * SS + sy + 0.5
                    # Centre the glyph, then shrink for maskable padding.
                    gx = (x - big / 2) / scale + big / 2
                    gy = (y - big / 2) / scale + big / 2

                    if maskable:
                        # Full-bleed background, no rounded corners.
                        bg_a = 1.0
                    else:
                        bg_a = rounded_rect_alpha(x, y, big, radius)

                    if bg_a <= 0.0:
                        continue

                    if in_k(gx, gy, big):
                        r, g, b = WHITE
                    else:
                        r, g, b = BRAND

                    acc[0] += r * bg_a
                    acc[1] += g * bg_a
                    acc[2] += b * bg_a
                    acc[3] += 255.0 * bg_a

            n = SS * SS
            a = acc[3] / n
            if a <= 0.0:
                continue
            # Un-premultiply so edges blend correctly over any backdrop.
            r = acc[0] / n / (a / 255.0)
            g = acc[1] / n / (a / 255.0)
            b = acc[2] / n / (a / 255.0)
            i = (py * size + px) * 4
            pixels[i] = min(255, int(r + 0.5))
            pixels[i + 1] = min(255, int(g + 0.5))
            pixels[i + 2] = min(255, int(b + 0.5))
            pixels[i + 3] = min(255, int(a + 0.5))
    return pixels


def main():
    targets = [
        ('web/favicon.png', 64, False),
        ('web/icons/Icon-192.png', 192, False),
        ('web/icons/Icon-512.png', 512, False),
        ('web/icons/Icon-maskable-192.png', 192, True),
        ('web/icons/Icon-maskable-512.png', 512, True),
        ('assets/images/logo.png', 256, False),
    ]
    for path, size, maskable in targets:
        write_png(path, size, size, render(size, maskable))
        print('wrote %s (%dx%d)' % (path, size, size))


if __name__ == '__main__':
    main()
