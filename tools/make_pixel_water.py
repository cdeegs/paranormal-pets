"""Pixel-art water tiles for the lighthouse sea (Charlie, v157 playtest: 'can we change the water to our pixel design?').
Two seamless 64x64 tiles, upscaled 8x with nearest-neighbour so Roblox keeps the pixels crisp. Mostly see-through (the Sea part's own
colour and the jellyfish under it still show), with blocky ripple crests and a few sparkles. Run: python tools/make_pixel_water.py <outDir>
"""
import math
import random
import sys
from PIL import Image

N, UP = 64, 8
out = sys.argv[1]


def tile(seed, crest_rgb, mid_rgb, sparkle):
    rng = random.Random(seed)
    img = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    px = img.load()
    for y in range(N):  # soft blue mosaic: one random shade per 2x2 block
        for x in range(N):
            r = random.Random(seed * 7919 + (x // 2) * 131 + (y // 2)).random()
            if r < 0.35:
                px[x, y] = (*mid_rgb, 46)
            elif r < 0.5:
                px[x, y] = (10, 30, 70, 40)
    for k in range(7):  # ripple crests: short stepped lines that wrap round the tile edges
        y0 = rng.randrange(N)
        x0 = rng.randrange(N)
        length = rng.randrange(10, 22)
        for i in range(length):
            x = (x0 + i) % N
            y = (y0 + int(round(math.sin(i / length * math.pi) * -2))) % N
            px[x, y] = (*crest_rgb, 190)
            if 2 < i < length - 3:
                px[x, (y + 1) % N] = (*mid_rgb, 120)
    for k in range(sparkle):
        x, y = rng.randrange(N), rng.randrange(N)
        px[x, y] = (230, 245, 255, 230)
    return img.resize((N * UP, N * UP), Image.NEAREST)


tile(3, (120, 190, 235), (60, 120, 180), 6).save(f"{out}/pixel_water_a.png")
tile(11, (90, 160, 220), (40, 95, 160), 3).save(f"{out}/pixel_water_b.png")
print("ok")
