"""Builds the app icon masters in assets/icon from assets/icon/source.png
(a rounded tile on a transparent 1024x1024 canvas).

  full.png        full-bleed square, no transparency (iOS, Android legacy,
                  web/PWA): the platforms round the corners themselves.
  rounded.png     the tile with margins on a transparent canvas (macOS,
                  Windows, favicon).
  foreground.png  the tree alone on transparency, inside Android's adaptive
                  icon safe zone (background colour: BG_HEX below).

Run: python3 tool/make_icon_masters.py, then dart run flutter_launcher_icons
"""
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent.parent / 'assets' / 'icon'
src = np.array(Image.open(HERE / 'source.png').convert('RGBA')).astype(float)
H, W = src.shape[:2]

# The tile: rows/columns with lots of opaque pixels (ignores stray specks).
opaque = src[:, :, 3] > 200
rows = np.where(opaque.sum(1) > 300)[0]
cols = np.where(opaque.sum(0) > 300)[0]
top, bottom, left, right = rows[0], rows[-1], cols[0], cols[-1]
cx, cy = (left + right) / 2, (top + bottom) / 2
yy, xx = np.mgrid[0:H, 0:W]


def rounded_mask(inset, radius):
    m = Image.new('L', (W, H), 0)
    ImageDraw.Draw(m).rounded_rectangle(
        [left + inset, top + inset, right - inset, bottom - inset], radius=radius, fill=255)
    return np.array(m) > 127


# The tree: clearly green pixels inside the tile's border line.
inside = rounded_mask(40, 170)
green = (src[:, :, 1] - src[:, :, 0] > 45) & inside

# Background: a plane fitted to the plain (non-tree) pixels inside the border.
bgpx = inside & ~green & (src[:, :, 3] > 250)
A = np.c_[np.ones(bgpx.sum()), xx[bgpx], yy[bgpx]]
plane = []
for ch in range(3):
    coef, *_ = np.linalg.lstsq(A, src[:, :, ch][bgpx], rcond=None)
    plane.append(coef[0] + coef[1] * xx + coef[2] * yy)
bg = np.clip(np.dstack(plane), 0, 255)
BG = bg[int(cy), int(cx)].round().astype(int)
BG_HEX = '#%02X%02X%02X' % tuple(BG)

# ---- full.png: the clean inside of the tile, border and corners replaced by
# the background gradient, as a square around the tile centre.
# Feather the seam between the original background and the fitted gradient.
soft = rounded_mask(70, 200).astype(np.uint8) * 255
soft = np.array(Image.fromarray(soft, 'L').filter(ImageFilter.GaussianBlur(28))) / 255.0
soft = np.maximum(soft, green)[:, :, None]
full = soft * src[:, :, :3] + (1 - soft) * bg
half = int(max(right - left, bottom - top) / 2) + 10
box = (int(cx - half), int(cy - half), int(cx + half), int(cy + half))
Image.fromarray(full.astype(np.uint8), 'RGB').crop(box).resize((1024, 1024), Image.LANCZOS).save(HERE / 'full.png')

# ---- rounded.png: the tile only (specks dropped), 824px wide on 1024 (macOS grid).
tile_mask = rounded_mask(-2, 120) & (src[:, :, 3] > 0)
tile = src.copy()
tile[:, :, 3] = np.where(tile_mask, src[:, :, 3], 0)
t = Image.fromarray(tile.astype(np.uint8), 'RGBA').crop((left - 2, top - 2, right + 3, bottom + 3))
scale = 824 / max(t.size)
t = t.resize((round(t.size[0] * scale), round(t.size[1] * scale)), Image.LANCZOS)
canvas = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
canvas.paste(t, ((1024 - t.size[0]) // 2, (1024 - t.size[1]) // 2), t)
canvas.save(HERE / 'rounded.png')

# ---- foreground.png: un-mix the tree from the background into colour + alpha.
diff = src[:, :, :3] - bg
alpha = np.clip((src[:, :, 1] - bg[:, :, 1] - 12) / 55, 0, 1) * inside
alpha = np.maximum(alpha, green.astype(float))
safe = alpha > 0.01
col = np.where(safe[:, :, None], bg + diff / np.maximum(alpha, 0.01)[:, :, None], 0)
fg = np.dstack([np.clip(col, 0, 255), alpha * 255]).astype(np.uint8)
ys, xs = np.where(alpha > 0.05)
tree = Image.fromarray(fg, 'RGBA').crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
# Android shows the middle 66% of the 108dp layer: keep the tree inside ~60%.
scale = 1024 * 0.60 / max(tree.size)
tree = tree.resize((round(tree.size[0] * scale), round(tree.size[1] * scale)), Image.LANCZOS)
fgc = Image.new('RGBA', (1024, 1024), (0, 0, 0, 0))
fgc.paste(tree, ((1024 - tree.size[0]) // 2, (1024 - tree.size[1]) // 2), tree)
fgc.save(HERE / 'foreground.png')

print('tile', (left, top, right, bottom), 'background', BG_HEX)
