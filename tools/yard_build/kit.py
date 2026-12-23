"""The yard machines' model kit (docs/ART_PIPELINE.md).

Pure Python and NumPy: no Blender needed. A machine is a short script that calls the primitives
below; `build.py` runs it three times (near, Low, Far) and writes one GLB parts library that uses
the shared yard atlas (assets/yard/yard_color.png, yard_normal.png, yard_orm.png).

Units are metres, +Y up, +Z towards the player, origin on the ground. Rotations are degrees in
Godot's order (Y, then X, then Z), so positions and angles copy straight from the game's code.

A material is "kind:rrggbb": the kind picks a tile of the atlas, the colour tints it through the
vertex colour (the tiles are near white). Kinds are in TILES. "lamp:..." and "pilot:..." go on their
own surfaces ("Lamp", "Pilot"), which the game darkens while a machine has no power.
"""
from __future__ import annotations

import json
import math
import struct

import numpy as np

# The atlas is 4 x 4 tiles; (column, row), row 0 at the top.
TILES = {
    "steel": (0, 0),     # bare brushed metal
    "rust": (1, 0),      # heavy rust, scrap
    "chipped": (2, 0),   # paint with chips knocked out
    "rubber": (3, 0),    # rubber and rigid plastic (not metallic)
    "worn": (0, 1),      # paint, streaked and faded
    "rusty": (1, 1),     # paint with rust creeping in from the edges
    "paint": (2, 1),     # clean enamel
    "panel": (3, 1),     # one framed access panel with four rivets (use fit=True)
    "wood": (0, 2),
    "concrete": (1, 2),
    "cloth": (2, 2),
    "perf": (0, 3),      # perforated sheet (top third of the tile)
    "plate": (2, 3),     # stained floor plate
    "tread": (3, 3),     # diamond tread plate
}
# Sub-rectangles (u0, v0, u1, v1) of the whole atlas for marks; v grows down.
MARKS = {
    "glow": (0.7675, 0.6725, 0.9825, 0.7325),    # the blue grid: lamps, lenses, screens
    "hazard": (0.9307, 0.5830, 0.9860, 0.6520),  # yellow and black stripes
    "tools": (0.8350, 0.5957, 0.8906, 0.6494),   # crossed spanner and hammer
    "dot": (0.8965, 0.6100, 0.9062, 0.6400),     # small orange witness mark
    "marks": (0.7760, 0.5180, 0.9720, 0.5470),   # service marks strip
    "label": (0.0680, 0.8700, 0.1700, 0.8900),   # barcode label on cream
    "turntable": (0.2600, 0.7600, 0.4900, 0.9900),
    "panel": (0.7550, 0.2550, 0.9950, 0.4950),
}
TILE_M = 1.1  # metres one tile covers
PAD = 0.035   # kept clear inside each tile edge

# The family's colours (sRGB hex), taken from the approved incinerator, workbench and Bot Bay.
CREAM = "d9d2c4"
CREAM_D = "bdb5a8"
ORANGE = "d9782b"
TEAL = "388687"
TEAL_D = "2e6a6c"
GREEN = "4e655e"
GREEN_L = "658171"
NAVY = "263748"
GRAPHITE = "2b2d30"
STEEL = "a8adb2"
STEEL_M = "596067"
STEEL_D = "444950"
IRON = "2c2d30"
RUBBER = "131518"
COPPER = "c9844e"
BRASS = "b49054"
OCHRE = "b99a3a"
RUST = "8a3c22"
WOODC = "976335"
WARM = "ffca89"
AMBER = "ff9939"
LAMP = "ffe998"


def srgb_to_linear(hexs: str) -> np.ndarray:
    c = np.array([int(hexs[i:i + 2], 16) for i in (0, 2, 4)], dtype=np.float64) / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def shade(hexs: str, k: float) -> str:
    """The colour `k` times as bright (in sRGB, so 0.9 is a small step)."""
    c = [min(255, max(0, round(int(hexs[i:i + 2], 16) * k))) for i in (0, 2, 4)]
    return "%02x%02x%02x" % tuple(c)


def mix(a: str, b: str, t: float) -> str:
    ca = [int(a[i:i + 2], 16) for i in (0, 2, 4)]
    cb = [int(b[i:i + 2], 16) for i in (0, 2, 4)]
    return "%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(ca, cb))


def euler(rot) -> np.ndarray:
    """Godot's Basis.from_euler for degrees (YXZ)."""
    x, y, z = (math.radians(a) for a in rot)
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    ry = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    rx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]])
    rz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return ry @ rx @ rz


def xform(pos=(0, 0, 0), rot=(0, 0, 0)) -> np.ndarray:
    m = np.eye(4)
    m[:3, :3] = euler(rot)
    m[:3, 3] = pos
    return m


class _Chunk:
    __slots__ = ("p", "n", "uv", "col", "f", "surf", "obb", "ao")


class Part:
    def __init__(self, name: str):
        self.name = name
        self.chunks: list[_Chunk] = []


class Kit:
    """Collects the primitives of one detail level. lod: 0 near, 1 Low, 2 Far."""

    def __init__(self, lod: int = 0, seed: int = 1):
        self.lod = lod
        self.parts: dict[str, Part] = {}
        self._part: Part | None = None
        self._stack = [np.eye(4)]
        self._rng = np.random.default_rng(seed)
        # Smaller than this (m) is left out: bolts and trim vanish on Low, more on Far.
        self.min_size = (0.0, 0.085, 0.34)[lod]
        self.min_bevel = (0.0, 0.035, 9.0)[lod]
        self.ground_ao = True

    # --- structure ---------------------------------------------------------------------------
    def part(self, name: str) -> "Kit":
        self._part = self.parts.setdefault(name, Part(name))
        return self

    def push(self, pos=(0, 0, 0), rot=(0, 0, 0), scale=1.0) -> None:
        """Moves, turns and (evenly) scales what follows, until pop()."""
        m = xform(pos, rot)
        m[:3, :3] *= scale
        self._stack.append(self._stack[-1] @ m)

    def pop(self) -> None:
        self._stack.pop()

    @property
    def near(self) -> bool:
        return self.lod == 0

    @property
    def low(self) -> bool:
        return self.lod == 1

    @property
    def far(self) -> bool:
        return self.lod == 2

    def _skip(self, size: float, keep) -> bool:
        if keep is True:
            return False
        if keep is False:
            return self.lod > 0
        if isinstance(keep, int) and not isinstance(keep, bool):
            return self.lod > keep
        return size < self.min_size

    def _segs(self, seg: int) -> int:
        if self.lod == 1:
            return max(6, int(round(seg * 0.6)))
        if self.lod == 2:
            return max(5, int(round(seg * 0.34)))
        return seg

    # --- emit --------------------------------------------------------------------------------
    def _emit(self, p, n, uvm, f, mat: str, m_local: np.ndarray, half, fit=False, ao=1.0, uv_rect=None) -> None:
        assert self._part is not None, "call part(name) first"
        kind, _, hexs = mat.partition(":")
        mark = None
        if "@" in hexs:
            hexs, _, mark = hexs.partition("@")
        surf = "Yard"
        if kind in ("lamp", "pilot"):
            surf = "Lamp" if kind == "lamp" else "Pilot"
            mark = mark or "glow"
        m = self._stack[-1] @ m_local
        p = np.asarray(p, dtype=np.float64)
        n = np.asarray(n, dtype=np.float64)
        pw = p @ m[:3, :3].T + m[:3, 3]
        nw = n @ m[:3, :3].T
        uvm = np.asarray(uvm, dtype=np.float64)
        if uv_rect is not None:  # uvm is already 0..1 across the rectangle
            r = uv_rect
            uv = np.stack([r[0] + uvm[:, 0] * (r[2] - r[0]), r[1] + uvm[:, 1] * (r[3] - r[1])], axis=1)
        elif mark is not None:
            r = MARKS[mark]
            lo, hi = uvm.min(0), uvm.max(0)
            t = (uvm - lo) / np.maximum(hi - lo, 1e-9)
            uv = np.stack([r[0] + t[:, 0] * (r[2] - r[0]), r[1] + t[:, 1] * (r[3] - r[1])], axis=1)
        else:
            col, row = TILES[kind]
            lo, hi = uvm.min(0), uvm.max(0)
            span = np.maximum(hi - lo, 1e-9)
            room = 1.0 - 2.0 * PAD
            if fit:
                t = (uvm - lo) / span * room + PAD
            else:
                top = 0.30 if kind == "perf" else (0.46 if kind == "cloth" else room)
                lim = np.array([room, top])
                scale = min(1.0, float(np.min(lim * TILE_M / span)))
                size = span * scale / TILE_M
                off = PAD + self._rng.random(2) * np.maximum(lim - size, 0.0)
                t = (uvm - lo) * scale / TILE_M + off
            uv = (np.array([col, row]) + t) / 4.0
        c = _Chunk()
        c.p, c.n, c.uv, c.f, c.surf = pw, nw, uv, np.asarray(f, dtype=np.int64), surf
        jitter = 1.0 if surf != "Yard" else 1.0 + (self._rng.random() - 0.5) * 0.05
        c.col = np.tile(srgb_to_linear(hexs) * jitter, (len(pw), 1))
        c.ao = np.full(len(pw), ao)
        size = float(np.linalg.norm(m[:3, 0]))
        c.obb = (m[:3, 3].copy(), m[:3, :3] / size, np.asarray(half, dtype=np.float64) * size) if half is not None else None
        self._part.chunks.append(c)

    # --- primitives --------------------------------------------------------------------------
    def box(self, size, pos=(0, 0, 0), mat="paint:" + CREAM, rot=(0, 0, 0), bevel=0.02, keep=None, fit=False, ao=1.0, faces="xyzXYZ") -> None:
        """A box with softened edges. faces: which sides to draw (x y z = the negative sides)."""
        sx, sy, sz = (float(v) for v in size)
        if self._skip(max(sx, sy, sz), keep):
            return
        b = min(bevel, 0.45 * min(sx, sy, sz))
        if b < max(self.min_bevel, 1e-4) or (self.lod and min(sx, sy, sz) < 0.06):
            b = 0.0
        h = np.array([sx, sy, sz]) / 2.0
        P, N, U, F = [], [], [], []
        corner = {}  # (face axis, sign, su, sv) -> index
        axes = [(0, 1, 2), (1, 2, 0), (2, 0, 1)]
        for a, u, v in axes:
            for s in (-1.0, 1.0):
                nm = "xyz"[a] if s < 0 else "XYZ"[a]
                base = len(P)
                for su, sv in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                    q = np.zeros(3)
                    q[a] = s * h[a]
                    q[u] = su * (h[u] - b)
                    q[v] = sv * (h[v] - b)
                    nn = np.zeros(3)
                    nn[a] = s
                    corner[(a, s, su, sv)] = len(P)
                    P.append(q)
                    N.append(nn)
                    U.append((q[u] * s, -q[v]) if a != 1 else (q[v], q[u] * s))
                if nm in faces:
                    F += [(base, base + 1, base + 2), (base, base + 2, base + 3)] if s > 0 else [(base, base + 2, base + 1), (base, base + 3, base + 2)]
        if b > 0.0 and faces == "xyzXYZ":
            # edge chamfers: between the faces of axes a and u, along v
            for a, u, v in axes:
                for sa in (-1.0, 1.0):
                    for sb in (-1.0, 1.0):
                        q0 = self._cidx(corner, a, sa, u, sb, v, -1)
                        q1 = self._cidx(corner, a, sa, u, sb, v, 1)
                        r0 = self._cidx(corner, u, sb, a, sa, v, -1)
                        r1 = self._cidx(corner, u, sb, a, sa, v, 1)
                        tri = [(q0, q1, r1), (q0, r1, r0)]
                        self._wind(P, tri, F)
            for sx_ in (-1.0, 1.0):
                for sy_ in (-1.0, 1.0):
                    for sz_ in (-1.0, 1.0):
                        i0 = corner[(0, sx_, sy_, sz_)]
                        i1 = corner[(1, sy_, sz_, sx_)]
                        i2 = corner[(2, sz_, sx_, sy_)]
                        self._wind(P, [(i0, i1, i2)], F)
        self._emit(P, N, U, F, mat, xform(pos, rot), h, fit=fit, ao=ao)

    @staticmethod
    def _cidx(corner, a, sa, u, su, v, sv):
        # the face of axis a (sign sa): its corner at sign su along axis u and sv along axis v
        order = {0: (1, 2), 1: (2, 0), 2: (0, 1)}[a]
        s = {u: su, v: sv}
        return corner[(a, sa, s[order[0]], s[order[1]])]

    @staticmethod
    def _wind(P, tris, F) -> None:
        for t in tris:
            a, b, c = (np.asarray(P[i]) for i in t)
            n = np.cross(b - a, c - a)
            centre = (a + b + c) / 3.0
            F.append(t if np.dot(n, centre) >= 0 else (t[0], t[2], t[1]))

    def lathe(self, profile, pos=(0, 0, 0), mat="steel:" + STEEL, rot=(0, 0, 0), seg=16, keep=None, sweep=360.0, crease=35.0, caps=True, ao=1.0, size=None) -> None:
        """Spins a profile [(radius, y), ...] (bottom to top) round +Y. Sharp turns stay hard."""
        pr = [(float(r), float(y)) for r, y in profile]
        rmax = max(r for r, _ in pr)
        ys = [y for _, y in pr]
        extent = max(2 * rmax, max(ys) - min(ys)) if size is None else size
        if self._skip(extent, keep):
            return
        seg = self._segs(seg)
        if self.lod:  # drop tiny profile steps
            keepers = [pr[0]]
            tol = 0.012 if self.lod == 1 else 0.05
            for q in pr[1:-1]:
                if math.dist(q, keepers[-1]) >= tol:
                    keepers.append(q)
            keepers.append(pr[-1])
            pr = keepers
        cols = seg + 1
        ang = np.radians(np.linspace(0.0, sweep, cols))
        # segment normals in profile space (r, y): outward for a bottom-to-top profile
        segn = []
        for i in range(len(pr) - 1):
            dr, dy = pr[i + 1][0] - pr[i][0], pr[i + 1][1] - pr[i][1]
            ln = math.hypot(dr, dy) or 1.0
            segn.append((dy / ln, -dr / ln))
        P, N, U, F = [], [], [], []
        # one ring per (profile point, smoothing group)
        ring_of = {}
        dist = 0.0
        for i in range(len(pr)):
            if i:
                dist += math.dist(pr[i], pr[i - 1])
            groups = []
            if i > 0:
                groups.append(i - 1)
            if i < len(pr) - 1:
                groups.append(i)
            smooth = len(groups) == 2 and math.degrees(math.acos(max(-1.0, min(1.0, segn[groups[0]][0] * segn[groups[1]][0] + segn[groups[0]][1] * segn[groups[1]][1])))) < crease
            if smooth:
                nr = segn[groups[0]][0] + segn[groups[1]][0]
                ny = segn[groups[0]][1] + segn[groups[1]][1]
                ln = math.hypot(nr, ny) or 1.0
                rings = [((nr / ln, ny / ln), groups)]
            else:
                rings = [(segn[g], [g]) for g in groups]
            for (nr, ny), gs in rings:
                base = len(P)
                r, y = pr[i]
                for j in range(cols):
                    ca, sa = math.cos(ang[j]), math.sin(ang[j])
                    P.append((r * ca, y, r * sa))
                    N.append((nr * ca, ny, nr * sa))
                    if abs(ny) > 0.9:  # nearly flat: planar
                        U.append((r * ca, r * sa))
                    else:
                        U.append((rmax * ang[j], -dist))
                for g in gs:
                    ring_of[(i, g)] = base
        for g in range(len(pr) - 1):
            a0, a1 = ring_of[(g, g)], ring_of[(g + 1, g)]
            for j in range(seg):
                r0, r1 = pr[g][0], pr[g + 1][0]
                q = (a0 + j, a1 + j, a1 + j + 1, a0 + j + 1)
                if r1 > 1e-6:
                    F.append((q[0], q[1], q[2]))
                if r0 > 1e-6:
                    F.append((q[0], q[2], q[3]))
        if caps:
            for end, flip in ((0, True), (len(pr) - 1, False)):
                r, y = pr[end]
                if r > 1e-6:
                    base = len(P)
                    ny = -1.0 if flip else 1.0
                    for j in range(cols):
                        ca, sa = math.cos(ang[j]), math.sin(ang[j])
                        P.append((r * ca, y, r * sa))
                        N.append((0, ny, 0))
                        U.append((r * ca, r * sa))
                    c = len(P)
                    P.append((0, y, 0))
                    N.append((0, ny, 0))
                    U.append((0, 0))
                    for j in range(seg):
                        F.append((c, base + j, base + j + 1) if flip else (c, base + j + 1, base + j))
        ymid = (max(ys) + min(ys)) / 2.0
        m = xform(pos, rot) @ xform((0, ymid, 0))
        P = [(x, y - ymid, z) for x, y, z in P]
        self._emit(P, N, U, F, mat, m, (rmax, (max(ys) - min(ys)) / 2.0, rmax), ao=ao)

    def cyl(self, r, h, pos=(0, 0, 0), mat="steel:" + STEEL, rot=(0, 0, 0), bevel=0.012, seg=16, keep=None, r_top=None, ao=1.0) -> None:
        """A cylinder centred on pos, its axis along local +Y (rot (0,0,90) lays it along X)."""
        rt = r if r_top is None else r_top
        if self._skip(max(2 * max(r, rt), h), keep):
            return
        b = min(bevel, 0.4 * min(r, rt, h)) if min(r, rt) > 0 else 0.0
        if b < max(self.min_bevel, 1e-4):
            b = 0.0
        if b > 0:
            prof = [(r - b, -h / 2), (r, -h / 2 + b), (rt, h / 2 - b), (rt - b, h / 2)]
        else:
            prof = [(r, -h / 2), (rt, h / 2)]
        self.lathe(prof, pos, mat, rot, seg, keep=True, crease=50.0, ao=ao)

    def dome(self, r, pos=(0, 0, 0), mat="steel:" + STEEL, rot=(0, 0, 0), seg=18, rings=6, squash=1.0, keep=None, ao=1.0) -> None:
        if self._skip(2 * r, keep):
            return
        rings = max(2, rings if self.lod == 0 else (rings * 2 // 3 if self.lod == 1 else 2))
        prof = [(r * math.cos(math.pi / 2 * i / rings), r * squash * math.sin(math.pi / 2 * i / rings)) for i in range(rings + 1)]
        self.lathe(prof, pos, mat, rot, seg, keep=True, crease=80.0, ao=ao)

    def tube(self, pts, r, mat="rubber:" + RUBBER, seg=8, keep=None, bend=0.06, ao=1.0, close_ends=False) -> None:
        """A pipe or cable through the points, its corners rounded by `bend` metres."""
        pts = [np.asarray(q, dtype=np.float64) for q in pts]
        length = sum(np.linalg.norm(pts[i + 1] - pts[i]) for i in range(len(pts) - 1))
        if self._skip(max(length * 0.5, 2 * r) if r < 0.03 else length, keep):
            return
        seg = max(4, self._segs(seg)) if self.lod else seg
        steps = 4 if self.lod == 0 else (2 if self.lod == 1 else 1)
        path = [pts[0]]
        for i in range(1, len(pts) - 1):
            a, c, d = pts[i - 1], pts[i], pts[i + 1]
            la, ld = np.linalg.norm(c - a), np.linalg.norm(d - c)
            k = min(bend, 0.45 * la, 0.45 * ld)
            if k < 1e-4 or steps == 1:
                path.append(c)
                continue
            s, e = c + (a - c) / la * k, c + (d - c) / ld * k
            for t in np.linspace(0, 1, steps + 1):
                path.append((1 - t) ** 2 * s + 2 * t * (1 - t) * c + t * t * e)
        path.append(pts[-1])
        path = np.array(path)
        tang = np.zeros_like(path)
        tang[1:-1] = path[2:] - path[:-2]
        tang[0], tang[-1] = path[1] - path[0], path[-1] - path[-2]
        tang /= np.maximum(np.linalg.norm(tang, axis=1, keepdims=True), 1e-9)
        up = np.array([0.0, 1.0, 0.0]) if abs(tang[0][1]) < 0.9 else np.array([1.0, 0.0, 0.0])
        nrm = np.cross(tang[0], up)
        nrm /= np.linalg.norm(nrm)
        P, N, U, F = [], [], [], []
        dist = 0.0
        for i in range(len(path)):
            if i:
                dist += np.linalg.norm(path[i] - path[i - 1])
                nrm = nrm - tang[i] * np.dot(nrm, tang[i])
                nrm /= max(np.linalg.norm(nrm), 1e-9)
            bi = np.cross(tang[i], nrm)
            for j in range(seg + 1):
                a = 2 * math.pi * j / seg
                d = math.cos(a) * nrm + math.sin(a) * bi
                P.append(path[i] + d * r)
                N.append(d)
                U.append((r * a, dist))
        for i in range(len(path) - 1):
            for j in range(seg):
                a, b2 = i * (seg + 1) + j, (i + 1) * (seg + 1) + j
                F += [(a, a + 1, b2 + 1), (a, b2 + 1, b2)]
        if close_ends:
            for end, t in ((0, -tang[0]), (len(path) - 1, tang[-1])):
                base = len(P)
                for j in range(seg):
                    P.append(P[end * (seg + 1) + j])
                    N.append(t)
                    U.append((0, 0))
                for j in range(1, seg - 1):
                    F.append((base, base + j + 1, base + j) if end == 0 else (base, base + j, base + j + 1))
        lo, hi = path.min(0) - r, path.max(0) + r
        ctr = (lo + hi) / 2
        P = [np.asarray(q) - ctr for q in P]
        self._emit(P, N, U, F, mat, xform(ctr), (hi - lo) / 2 * 0.6, ao=ao)

    def prism(self, poly, depth, pos=(0, 0, 0), mat="steel:" + STEEL_M, rot=(0, 0, 0), keep=None, crease=40.0, ao=1.0, fit=False) -> None:
        """A flat shape (points in X, Y, anticlockwise seen from +Z) pushed `depth` along Z, centred."""
        poly = [(float(x), float(y)) for x, y in poly]
        xs, ys = [q[0] for q in poly], [q[1] for q in poly]
        if self._skip(max(max(xs) - min(xs), max(ys) - min(ys), depth), keep):
            return
        tris = _ear_clip(poly)
        n = len(poly)
        P, N, U, F = [], [], [], []
        for z, s in ((depth / 2, 1.0), (-depth / 2, -1.0)):
            base = len(P)
            for x, y in poly:
                P.append((x, y, z))
                N.append((0, 0, s))
                U.append((x * s, -y))
            for a, b2, c in tris:
                F.append((base + a, base + b2, base + c) if s > 0 else (base + a, base + c, base + b2))
        en = []
        for i in range(n):
            x0, y0 = poly[i]
            x1, y1 = poly[(i + 1) % n]
            ln = math.hypot(x1 - x0, y1 - y0) or 1.0
            en.append(((y1 - y0) / ln, -(x1 - x0) / ln))
        dist = 0.0
        for i in range(n):
            j = (i + 1) % n
            pn, nn = en[i - 1], en[j % n]
            me = en[i]

            def vnorm(other):
                d = me[0] * other[0] + me[1] * other[1]
                if math.degrees(math.acos(max(-1, min(1, d)))) < crease:
                    v = (me[0] + other[0], me[1] + other[1])
                    ln2 = math.hypot(*v) or 1.0
                    return (v[0] / ln2, v[1] / ln2)
                return me
            n0, n1 = vnorm(pn), vnorm(nn)
            ln = math.dist(poly[i], poly[j])
            base = len(P)
            for (x, y), nv, dd in ((poly[i], n0, dist), (poly[j], n1, dist + ln)):
                for z in (depth / 2, -depth / 2):
                    P.append((x, y, z))
                    N.append((nv[0], nv[1], 0))
                    U.append((dd, z))
            F += [(base, base + 1, base + 3), (base, base + 3, base + 2)]
            dist += ln
        cx, cy = (max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2
        P = [(x - cx, y - cy, z) for x, y, z in P]
        m = xform(pos, rot) @ xform((cx, cy, 0))
        self._emit(P, N, U, F, mat, m, ((max(xs) - min(xs)) / 2, (max(ys) - min(ys)) / 2, depth / 2), ao=ao, fit=fit)

    def quad(self, size, pos, mat, rot=(0, 0, 0), keep=None, lift=0.002, uv_rect=None, repeat=1) -> None:
        """A flat mark facing local +Z (rot (-90,0,0) lays it on the ground facing up)."""
        w, h = size
        if self._skip(max(w, h), keep):
            return
        P, N, U, F = [], [], [], []
        if "@" in mat and uv_rect is None:
            uv_rect = MARKS[mat.split("@")[1]]
            mat = mat.split("@")[0]
        for i in range(repeat):
            x0, x1 = -w / 2 + w * i / repeat, -w / 2 + w * (i + 1) / repeat
            base = len(P)
            P += [(x0, -h / 2, lift), (x1, -h / 2, lift), (x1, h / 2, lift), (x0, h / 2, lift)]
            N += [(0, 0, 1)] * 4
            U += [(0, 1), (1, 1), (1, 0), (0, 0)] if uv_rect is not None else [(x0, h / 2), (x1, h / 2), (x1, -h / 2), (x0, -h / 2)]
            F += [(base, base + 1, base + 2), (base, base + 2, base + 3)]
        self._emit(P, N, U, F, mat, xform(pos, rot), None, uv_rect=uv_rect)

    # --- dressing ----------------------------------------------------------------------------
    def bolt(self, pos, normal=(0, 0, 1), r=0.014, mat="steel:" + STEEL_M) -> None:
        if self.lod:
            return
        self.cyl(r, r * 0.9, pos, mat, _rot_to(normal), bevel=r * 0.3, seg=6, keep=True)

    def bolts(self, centre, du, dv, normal=(0, 0, 1), r=0.014, mat="steel:" + STEEL_M) -> None:
        """Four bolts at centre +- du +- dv."""
        c, du, dv = (np.asarray(q, dtype=np.float64) for q in (centre, du, dv))
        for su in (-1, 1):
            for sv in (-1, 1):
                self.bolt(c + su * du + sv * dv, normal, r, mat)

    def hazard(self, size, pos, rot=(0, 0, 0), keep=None) -> None:
        """A band of hazard stripes facing local +Z, `size` = (width, height)."""
        w, h = size
        self.quad(size, pos, "paint:ffffff@hazard", rot, keep=keep, repeat=max(1, round(w / h)) if self.lod < 2 else 1)

    def vent(self, w, h, pos, mat="paint:" + CREAM_D, rot=(0, 0, 0), slats=5, depth=0.03) -> None:
        """A louvred vent facing local +Z: a dark recess and tilted slats."""
        kind, _, hexs = mat.partition(":")
        self.push(pos, rot)
        self.box((w, h, depth * 0.5), (0, 0, -depth * 0.2), "steel:" + shade(IRON, 0.7), bevel=0, keep=1 if max(w, h) >= self.min_size else None)
        if self.lod == 0:
            for i in range(slats):
                y = -h / 2 + h * (i + 0.5) / slats
                self.box((w * 0.94, h / slats * 0.62, 0.008), (0, y, depth * 0.25), mat, (-32, 0, 0), bevel=0, keep=True)
            for sx in (-1, 1):
                self.box((0.014, h + 0.02, depth * 0.8), (sx * (w / 2 + 0.005), 0, 0.004), mat, bevel=0.004, keep=True)
            for sy in (-1, 1):
                self.box((w + 0.03, 0.014, depth * 0.8), (0, sy * (h / 2 + 0.005), 0.004), mat, bevel=0.004, keep=True)
        self.pop()

    def handle(self, length, pos, mat="steel:" + STEEL, rot=(0, 0, 0), stand=0.045, r=0.011) -> None:
        """A bar handle along local Y standing off local +Z."""
        if self.lod == 2:
            return
        self.push(pos, rot)
        h = length / 2
        self.tube([(0, -h, 0), (0, -h, stand), (0, h, stand), (0, h, 0)], r, mat, seg=6, keep=1, bend=0.018)
        self.pop()

    def lamp(self, size, pos, mat="lamp:" + LAMP, rot=(0, 0, 0), keep=True) -> None:
        """A lit lens or strip (a thin box) on the Lamp or Pilot surface."""
        self.box(size, pos, mat, rot, bevel=0, keep=keep)

    # --- output ------------------------------------------------------------------------------
    def bake(self) -> dict:
        """{part: {surface: (positions, normals, uvs, colours u8, indices)}} with baked shading."""
        obbs = []
        for part in self.parts.values():
            for c in part.chunks:
                if c.obb is not None and c.surf == "Yard":
                    obbs.append((c, c.obb))
        self._reach = (np.array([o[0] for _, o in obbs]).reshape(-1, 3), np.array([np.linalg.norm(o[2]) for _, o in obbs])) if obbs else None
        out = {}
        for name, part in self.parts.items():
            surfs = {}
            for c in part.chunks:
                shadev = c.ao.copy()
                if c.surf == "Yard":
                    shadev *= _occlusion(c, obbs, self._reach)
                    if self.ground_ao:
                        y = c.p[:, 1]
                        shadev *= 0.72 + 0.28 * np.clip(y / 0.35, 0.0, 1.0)
                col = np.clip(c.col * shadev[:, None], 0.0, 1.0)
                surfs.setdefault(c.surf, []).append((c.p, c.n, c.uv, col, c.f))
            packed = {}
            for surf, items in surfs.items():
                P = np.concatenate([i[0] for i in items])
                N = np.concatenate([i[1] for i in items])
                N /= np.maximum(np.linalg.norm(N, axis=1, keepdims=True), 1e-9)
                UV = np.concatenate([i[2] for i in items])
                C = np.concatenate([i[3] for i in items])
                off, Fs = 0, []
                for i in items:
                    Fs.append(i[4] + off)
                    off += len(i[0])
                F = np.concatenate(Fs)
                C8 = np.concatenate([np.round(C * 255.0), np.full((len(C), 1), 255.0)], axis=1).astype(np.uint8)
                key = np.concatenate([np.round(P * 20000), np.round(N * 500), np.round(UV * 8192), C8[:, :3]], axis=1).astype(np.int64)
                _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
                inv = inv.reshape(-1)
                F = inv[F]
                ok = (F[:, 0] != F[:, 1]) & (F[:, 1] != F[:, 2]) & (F[:, 0] != F[:, 2])
                packed[surf] = (P[first].astype(np.float32), N[first].astype(np.float32), UV[first].astype(np.float32), C8[first], F[ok].astype(np.uint32))
            out[name] = packed
        return out

    def tris(self) -> dict:
        return {name: sum(len(c.f) for c in part.chunks) for name, part in self.parts.items()}


def _rot_to(normal) -> tuple:
    """Degrees (Godot order) that turn local +Y onto `normal` (axis-aligned normals only need this)."""
    x, y, z = normal
    ln = math.sqrt(x * x + y * y + z * z) or 1.0
    x, y, z = x / ln, y / ln, z / ln
    yaw = math.degrees(math.atan2(x, z))
    pitch = math.degrees(math.acos(max(-1.0, min(1.0, y))))
    return (pitch, yaw, 0.0)


def _occlusion(c: _Chunk, obbs, reach) -> np.ndarray:
    """Contact shading: how much of a small hemisphere above each vertex is inside other pieces.
    `reach`: every piece's centre and radius, so only the ones close enough to matter are tried."""
    if not obbs:
        return np.ones(len(c.p))
    mid = (c.p.min(0) + c.p.max(0)) / 2
    r = np.linalg.norm(c.p - mid, axis=1).max() + 0.2
    close = np.nonzero(np.linalg.norm(reach[0] - mid, axis=1) <= reach[1] + r)[0]
    obbs = [obbs[i] for i in close]
    n = c.n / np.maximum(np.linalg.norm(c.n, axis=1, keepdims=True), 1e-9)
    hits = np.zeros(len(c.p))
    dists = (0.03, 0.08, 0.16)
    for d in dists:
        q = c.p + n * d
        inside = np.zeros(len(q), dtype=bool)
        for other, (ctr, rotm, half) in obbs:
            if other is c:
                continue
            loc = (q - ctr) @ rotm
            inside |= np.all(np.abs(loc) <= half + 1e-4, axis=1)
        hits += inside
    return 1.0 - 0.5 * hits / len(dists)


def _ear_clip(poly) -> list:
    idx = list(range(len(poly)))
    area = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1] for i in range(len(poly)))
    if area < 0:
        idx.reverse()
    tris = []

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    guard = 0
    while len(idx) > 3 and guard < 10000:
        guard += 1
        for k in range(len(idx)):
            i0, i1, i2 = idx[k - 1], idx[k], idx[(k + 1) % len(idx)]
            a, b, c = poly[i0], poly[i1], poly[i2]
            if cross(a, b, c) <= 1e-12:
                continue
            if any(m not in (i0, i1, i2) and cross(a, b, poly[m]) >= 0 and cross(b, c, poly[m]) >= 0 and cross(c, a, poly[m]) >= 0 for m in idx):
                continue
            tris.append((i0, i1, i2))
            idx.pop(k)
            break
        else:
            break
    if len(idx) == 3:
        tris.append(tuple(idx))
    if area < 0:
        tris = [(a, c, b) for a, b, c in tris]
    return tris


# --- GLB ---------------------------------------------------------------------------------------

_MATERIALS = [
    {"name": "Yard"},
    {"name": "Lamp", "emissiveFactor": [0.82, 0.48, 0.17]},
    {"name": "Pilot", "emissiveFactor": [0.88, 0.467, 0.08]},
]


def write_glb(path: str, nodes: list) -> dict:
    """nodes: [(name, {surface: (P, N, UV, C8, F)})]. Returns {name: triangles}."""
    binbuf = bytearray()
    views, accessors, meshes, gnodes = [], [], [], []
    counts = {}

    def add(arr: np.ndarray, target, ctype, atype, minmax=False, normalized=False) -> int:
        while len(binbuf) % 4:
            binbuf.append(0)
        data = arr.tobytes()
        views.append({"buffer": 0, "byteOffset": len(binbuf), "byteLength": len(data), "target": target})
        binbuf.extend(data)
        acc = {"bufferView": len(views) - 1, "componentType": ctype, "count": int(arr.shape[0]), "type": atype}
        if normalized:
            acc["normalized"] = True
        if minmax:
            acc["min"] = [float(v) for v in arr.min(0)]
            acc["max"] = [float(v) for v in arr.max(0)]
        accessors.append(acc)
        return len(accessors) - 1

    mats = []
    for m in _MATERIALS:
        g = {"name": m["name"], "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicRoughnessTexture": {"index": 2}},
            "normalTexture": {"index": 1}, "occlusionTexture": {"index": 2}}
        if "emissiveFactor" in m:
            g["emissiveFactor"] = m["emissiveFactor"]
        mats.append(g)
    order = [m["name"] for m in _MATERIALS]
    for name, surfs in nodes:
        prims = []
        n_tris = 0
        for surf in order:
            if surf not in surfs:
                continue
            P, N, UV, C8, F = surfs[surf]
            if len(F) == 0:
                continue
            n_tris += len(F)
            attrs = {
                "POSITION": add(P, 34962, 5126, "VEC3", minmax=True),
                "NORMAL": add(N, 34962, 5126, "VEC3"),
                "TEXCOORD_0": add(UV, 34962, 5126, "VEC2"),
                "COLOR_0": add(C8, 34962, 5121, "VEC4", normalized=True),
            }
            idx = F.reshape(-1)
            if len(P) < 65536:
                ia = add(idx.astype(np.uint16), 34963, 5123, "SCALAR")
            else:
                ia = add(idx.astype(np.uint32), 34963, 5125, "SCALAR")
            prims.append({"attributes": attrs, "indices": ia, "material": order.index(surf)})
        if not prims:
            continue
        meshes.append({"name": name, "primitives": prims})
        gnodes.append({"name": name, "mesh": len(meshes) - 1})
        counts[name] = n_tris
    # Godot 4.7 turns on "vertex colour as albedo" for a material only when an EARLIER primitive of
    # the same mesh had colours. This unseen sliver names every material after a coloured primitive.
    tri = (np.array([[0, -0.01, 0], [0.001, -0.01, 0], [0, -0.01, 0.001]], dtype=np.float32), np.array([[0, 1, 0]] * 3, dtype=np.float32),
        np.full((3, 2), 0.01, dtype=np.float32), np.full((3, 4), 255, dtype=np.uint8), np.array([0, 1, 2], dtype=np.uint16))
    prims = []
    for mi in (0, 1, 2, 0):
        prims.append({"attributes": {"POSITION": add(tri[0], 34962, 5126, "VEC3", minmax=True), "NORMAL": add(tri[1], 34962, 5126, "VEC3"),
            "TEXCOORD_0": add(tri[2], 34962, 5126, "VEC2"), "COLOR_0": add(tri[3], 34962, 5121, "VEC4", normalized=True)},
            "indices": add(tri[4], 34963, 5123, "SCALAR"), "material": mi})
    meshes.append({"name": "MatFlags", "primitives": prims})
    gnodes.append({"name": "MatFlags", "mesh": len(meshes) - 1})
    while len(binbuf) % 4:
        binbuf.append(0)
    doc = {
        "asset": {"version": "2.0", "generator": "Greenfall tools/yard_build"},
        "scene": 0, "scenes": [{"nodes": list(range(len(gnodes)))}], "nodes": gnodes, "meshes": meshes,
        "materials": mats, "textures": [{"source": 0, "sampler": 0}, {"source": 1, "sampler": 0}, {"source": 2, "sampler": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
        "images": [{"uri": "yard_color.png"}, {"uri": "yard_normal.png"}, {"uri": "yard_orm.png"}],
        "buffers": [{"byteLength": len(binbuf)}], "bufferViews": views, "accessors": accessors,
    }
    js = json.dumps(doc, separators=(",", ":")).encode()
    while len(js) % 4:
        js += b" "
    with open(path, "wb") as fh:
        fh.write(struct.pack("<4sII", b"glTF", 2, 12 + 8 + len(js) + 8 + len(binbuf)))
        fh.write(struct.pack("<I4s", len(js), b"JSON"))
        fh.write(js)
        fh.write(struct.pack("<I4s", len(binbuf), b"BIN\x00"))
        fh.write(bytes(binbuf))
    return counts
