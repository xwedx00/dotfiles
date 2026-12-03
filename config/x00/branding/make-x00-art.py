#!/usr/bin/env python3
"""Build the x00 wordmark: a lowercase x and two zeros in the Omarchy logo style.

The zeros are the logo font's "o" (from `omarchy ascii o`). The x is drawn to
x-height with the same 3-block stroke and sits on the same baseline.

Outputs (in this folder):
  x00.txt   text art, full/half-height blocks only (no half-width blocks, which
            terminal fonts draw unevenly)
  x00.pbm   the same pixels, for the boot/login logo PNG

Pixel grid: one text character is 1 pixel wide and 2 pixels tall.
"""
import os

HERE = os.path.dirname(os.path.abspath(__file__))

O = [  # 10 x 8 characters, straight from the logo font
    " ▄██████▄ ",
    "███    ███",
    "███    ███",
    "███    ███",
    "███    ███",
    "███    ███",
    "███    ███",
    " ▀██████▀ ",
]


def to_pixels(lines):
    width = max(len(l) for l in lines)
    px = [[0] * width for _ in range(len(lines) * 2)]
    for r, line in enumerate(lines):
        for c, ch in enumerate(line):
            top = ch in "█▀"
            bottom = ch in "█▄"
            px[2 * r][c] = 1 if top else 0
            px[2 * r + 1][c] = 1 if bottom else 0
    return px


def small_x(height=16, top=5, width=11, stroke=3):
    """Lowercase x: rows top..(height-2), matching the o's baseline."""
    px = [[0] * width for _ in range(height)]
    last = height - 2  # the o's lowest filled pixel row
    rows = last - top + 1
    for i, r in enumerate(range(top, last + 1)):
        c = round(i * (width - stroke) / (rows - 1))
        for k in range(stroke):
            px[r][c + k] = 1
            px[r][width - 1 - c - k] = 1
    return px


def join(*glyphs, gap=2):
    height = len(glyphs[0])
    out = [[] for _ in range(height)]
    for i, g in enumerate(glyphs):
        for r in range(height):
            out[r].extend(g[r] + ([0] * gap if i < len(glyphs) - 1 else []))
    return out


def to_text(px):
    lines = []
    for r in range(0, len(px), 2):
        row = []
        for c in range(len(px[0])):
            t, b = px[r][c], px[r + 1][c]
            row.append("█" if t and b else "▀" if t else "▄" if b else " ")
        lines.append("".join(row).rstrip())
    return lines


o = to_pixels(O)
art = join(small_x(), o, o, gap=2)
text = to_text(art)

with open(os.path.join(HERE, "x00.txt"), "w", encoding="utf-8") as f:
    f.write("\n".join(text) + "\n")
with open(os.path.join(HERE, "x00.pbm"), "w") as f:
    f.write(f"P1\n{len(art[0])} {len(art)}\n")
    for row in art:
        f.write(" ".join(map(str, row)) + "\n")
print("\n".join(text))
