#!/usr/bin/env python3
"""Draws art/flora/dead_twigs.png: the bare stems of a dead shrub on a clear ground, for the
cards in planet/sites/character/green_kit.gd. Run from the repo root (needs Pillow)."""
import math
import os
import random

from PIL import Image, ImageDraw

SIZE, S = 512, 3
rng = random.Random(7)
img = Image.new("RGBA", (SIZE * S, SIZE * S), (74, 62, 48, 0))
d = ImageDraw.Draw(img)


def twig(x, y, ang, length, thick, depth):
	steps = 6
	for i in range(steps):
		ang += rng.uniform(-0.17, 0.17)
		x2, y2 = x + math.cos(ang) * length / steps, y - math.sin(ang) * length / steps
		w = max(thick * (1 - 0.5 * i / steps), 3.4 * S)
		shade = rng.uniform(0.75, 1.25)
		col = tuple(int(c * shade) for c in (84, 70, 54)) + (255,)
		d.line((x, y, x2, y2), fill=col, width=int(w))
		d.ellipse((x2 - w / 2, y2 - w / 2, x2 + w / 2, y2 + w / 2), fill=col)
		x, y = x2, y2
		if depth and i >= 1 and rng.random() < 0.62:
			twig(x, y, ang + rng.choice((-1, 1)) * rng.uniform(0.35, 0.85), length * rng.uniform(0.38, 0.6), w * 0.62, depth - 1)
	if depth < 2 and rng.random() < 0.3:  # a curled leaf still on it
		r = rng.uniform(5, 9) * S
		d.ellipse((x - r, y - r * 0.5, x + r, y + r * 0.5), fill=(104, 78, 48, 255))


for k in range(13):
	at = (k + 0.5) / 13 + rng.uniform(-0.03, 0.03)
	twig(at * SIZE * S, SIZE * S, math.pi / 2 + (0.5 - at) * 0.5 + rng.uniform(-0.2, 0.2), SIZE * S * rng.uniform(0.5, 0.86), 11 * S, 3)
os.makedirs("art/flora", exist_ok=True)
img.resize((SIZE, SIZE), Image.LANCZOS).save("art/flora/dead_twigs.png")
