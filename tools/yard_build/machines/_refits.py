"""Build grade-specific replacement shells without changing the stock moving parts.

The level-zero machines stay authoritative. Strip only whole castings in a
named service volume, then graft on a new assembly. Baking each level in a
separate Kit keeps equipment at other levels from casting shadows on it.
All coordinates are in the stock local frame, including those of Upper.
"""
import numpy as np

import kit


def _remove_castings(surface, volumes, expected, *, extract=False):
    """Weld positions for connectivity only. Keep UV and hard-normal seams."""
    p, n, uv, color, faces = surface
    if not expected:
        return surface
    _, parent = np.unique(np.rint(p.astype(float) * 100000).astype(np.int64),
                          axis=0, return_inverse=True)
    parent = parent.reshape(-1)
    roots = list(range(int(parent.max()) + 1))

    def find(i):
        while roots[i] != i:
            roots[i] = roots[roots[i]]
            i = roots[i]
        return i

    for a, b, c in parent[faces]:
        root = find(a)
        roots[find(b)] = root
        roots[find(c)] = root
    labels = np.array([find(v) for v in parent])
    drop = np.zeros(len(roots), dtype=bool)
    for lo, hi in volumes:
        inside = ((p >= np.array(lo) - 1e-6) & (p <= np.array(hi) + 1e-6)).all(axis=1)
        whole = np.ones(len(roots), dtype=bool)
        np.logical_and.at(whole, labels, inside)
        drop |= whole
    remove = drop[labels[faces[:, 0]]]
    if remove.sum() != expected:
        raise ValueError(f"Stock casting changed: expected {expected} faces, found {remove.sum()}")
    kept = faces[remove if extract else ~remove]
    used, remap = np.unique(kept.reshape(-1), return_inverse=True)
    return p[used], n[used], uv[used], color[used], remap.reshape(-1, 3)


def _append(k, name, surfaces):
    """Feed baked data back through the standard yard packer, preserving AO."""
    for material, (p, n, uv, color, faces) in surfaces.items():
        c = kit._Chunk()
        c.p, c.n, c.uv = p.astype(float), n.astype(float), uv.astype(float)
        c.col = color[:, :3].astype(float) / 255.0
        c.f = faces.astype(np.int64)
        c.ao = np.ones(len(p))
        c.obb = None
        c.surf = material
        k.parts[name].chunks.append(c)


def fit(k, names, draw, stock=None, part=None, volumes=(), removed=(), base=None):
    """Generate one shell per (name, level). With no stock module, use the pre-baked base."""
    if base is None:
        base = {}
    if stock is not None:
        model = kit.Kit(k.lod, seed=getattr(stock, "SEED", 7))
        stock.build(model)
        base = model.bake()[part]
        base["Yard"] = _remove_castings(base["Yard"], volumes, removed[k.lod])

    k.ground_ao = False
    for name, level in names:
        gear = kit.Kit(k.lod, seed=42)
        gear.part("Fittings")
        draw(gear, level)
        k.part(name)
        _append(k, name, base)
        _append(k, name, gear.bake()["Fittings"])
