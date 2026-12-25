"""Coats: how hair lies and what each kind's fur is painted like."""
import numpy as np

import sculpt as S
from sculpt import fbm, mix, noise, norm, sstep


def coat(c, flow, length, cell, tips, under, bold=1.0):
	"""Hair over a painted coat. tips, under: colour of the hair's ends and of what shows between them.
	Gives rgb and height; locks of hair part here and there."""
	p, n, f = c["p"], c["n"], c["field"]
	fine = S.flow_hair(f, p, n, flow, length, cell, 3)
	lock = S.flow_hair(f, p, n, flow, length * 1.6, cell * 3.2, 9)
	k = np.clip(0.72 * fine + 0.28 * lock, 0, 1)
	rgb = mix(under, tips, 0.35 + 0.65 * sstep(0.12, 0.62, k))
	rgb = rgb * (1.0 + (fine - 0.5) * 0.16 * bold)[:, None]
	return rgb, (0.55 * lock + 0.45 * fine) * cell * 0.9 * bold


def near(p, c, r0, r1):
	"""1 within r0 of the point (both sides of the body), 0 beyond r1."""
	q = np.stack([np.abs(p[:, 0]), p[:, 1], p[:, 2]], -1)
	return sstep(r1, r0, np.linalg.norm(q - np.asarray(c), axis=1))


def fill(p, rgb):
	return np.tile(rgb, (len(p), 1)).astype(np.float64)
