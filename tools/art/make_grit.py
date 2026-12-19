"""Writes assets/Images/ui/grit.png: a tiling grime texture (fine grain, soft
stains, a few specks) laid over every screen by the Grit autoload for the
"Punk Edge" look. Dark speckles on transparent, so it only ever darkens.
Run: python3 tools/art/make_grit.py"""
import os
import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(7)

def tile_noise(scale):
    """Smooth tileable noise: random grid upsampled with wrap-around."""
    g = rng.random((N // scale, N // scale))
    big = np.kron(g, np.ones((scale, scale)))
    # blur by averaging shifted copies (wraps, so it tiles)
    out = np.zeros_like(big)
    k = max(1, scale // 2)
    for dx in range(-k, k + 1, max(1, k // 2)):
        for dy in range(-k, k + 1, max(1, k // 2)):
            out += np.roll(np.roll(big, dx, 0), dy, 1)
    out -= out.min()
    return out / out.max()

grain = rng.random((N, N))
stains = tile_noise(64) * 0.6 + tile_noise(16) * 0.4
alpha = np.clip((grain - 0.55) * 120, 0, 46)                 # fine grain
alpha += np.clip((stains - 0.55) * 160, 0, 40)               # soft blotches
specks = rng.random((N, N)) > 0.9985
alpha[specks] = 120
alpha = np.clip(alpha, 0, 140).astype(np.uint8)
rgb = np.zeros((N, N, 3), np.uint8)
rgb[..., 0], rgb[..., 1], rgb[..., 2] = 22, 14, 26           # sooty purple-black
img = Image.fromarray(np.dstack([rgb, alpha]), "RGBA")
out = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "Images", "ui", "grit.png")
img.save(out)
print("wrote", os.path.normpath(out))
