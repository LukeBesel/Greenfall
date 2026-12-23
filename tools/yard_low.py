"""Adds the "Low" meshes of the yard machines (docs/bakeoff/codex/checkpoint/*/low/*.npz) to their
game files in assets/yard. Usage, from the repo root: python3 tools/yard_low.py [workbench bot_bay incinerator]

The studies carry shape and part ids but no texture coordinates. Each triangle takes them, its
colour and its material from the nearest triangle, facing the same way, of the same part of the
approved mesh. Run once per file: a mesh that is already there is replaced."""
import json
import struct
import sys

import numpy as np

SRC = "docs/bakeoff/codex/checkpoint"
BENCH = ["Body", "Upper", "Drawer", "Lantern", "Scraps"]
BIN = ["bin_body_core", "bin_body_twin", "bin_shell_teal", "bin_shell_cream", "bin_press_teal", "bin_press_cream",
       "bin_ram", "bin_hearth_core", "bin_hearth_twin", "bin_induction_core"] + ["bin_induction_l%d" % i for i in range(2, 6)]
# (study, low study, mesh whose surface it takes, new mesh)
JOBS = {
    "workbench": [("workbench/%s" % p, "workbench/low/%sLow" % p, p + w, p + w + "Low")
                  for p in BENCH for w in (["", "Worn"] if p != "Scraps" else [""])],
    "bot_bay": [("bay/%s" % p, "bay/low/%sLow" % p, p, p + "Low") for p in ["BayShell", "BayPad", "BayRing"]],
    "incinerator": [("incinerator/%s" % p, "incinerator/low/%s_low" % p, p, p + "Low") for p in BIN],
}
TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


class Glb:
    def __init__(self, path):
        raw = open(path, "rb").read()
        n = struct.unpack("<I", raw[12:16])[0]
        self.path, self.j = path, json.loads(raw[20:20 + n])
        m = struct.unpack("<I", raw[20 + n:24 + n])[0]
        self.b = bytearray(raw[28 + n:28 + n + m])

    def get(self, i):
        a = self.j["accessors"][i]
        v = self.j["bufferViews"][a["bufferView"]]
        t, w = np.dtype(TYPES[a["componentType"]]), WIDTH[a["type"]]
        step = v.get("byteStride", t.itemsize * w)
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        out = np.ndarray((a["count"], w), t, self.b, at, (step, t.itemsize)).copy()
        return out / np.iinfo(t).max if a.get("normalized") else out

    def put(self, arr, kind, comp, target, normalized=False):
        while len(self.b) % 4:
            self.b.append(0)
        data = np.ascontiguousarray(arr.astype(TYPES[comp])).tobytes()
        self.j["bufferViews"].append({"buffer": 0, "byteOffset": len(self.b), "byteLength": len(data), "target": target})
        self.b += data
        acc = {"bufferView": len(self.j["bufferViews"]) - 1, "componentType": comp, "count": len(arr), "type": kind}
        if normalized:
            acc["normalized"] = True
        if comp == 5126 and kind == "VEC3":
            acc["min"], acc["max"] = arr.astype(np.float32).min(0).tolist(), arr.astype(np.float32).max(0).tolist()
        self.j["accessors"].append(acc)
        return len(self.j["accessors"]) - 1

    def mesh(self, name):
        return next((m for m in self.j["meshes"] if m["name"] == name), None)

    def tris(self, name):
        """Per triangle: corners, texture coordinates, colours (or None), surface material."""
        p, t, c, m = [], [], [], []
        for s in self.mesh(name)["primitives"]:
            i = self.get(s["indices"]).reshape(-1, 3)
            at = s["attributes"]
            p.append(self.get(at["POSITION"])[i])
            t.append(self.get(at["TEXCOORD_0"])[i])
            if "COLOR_0" in at:
                c.append(self.get(at["COLOR_0"])[i][..., :3])
            m += [s["material"]] * len(i)
        return np.concatenate(p), np.concatenate(t), np.concatenate(c) if c else None, np.array(m)

    def save(self):
        self.j["buffers"][0]["byteLength"] = len(self.b) + (-len(self.b)) % 4
        self.b += b"\0" * ((-len(self.b)) % 4)
        js = json.dumps(self.j, separators=(",", ":")).encode()
        js += b" " * ((-len(js)) % 4)
        with open(self.path, "wb") as f:
            f.write(struct.pack("<4sII", b"glTF", 2, 28 + len(js) + len(self.b)))
            f.write(struct.pack("<I4s", len(js), b"JSON") + js + struct.pack("<I4s", len(self.b), b"BIN\0") + self.b)


def face_normals(p):
    n = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)


def crease_normals(z):
    """The studies' own rule: smooth across an edge of one material up to the face's `angle`."""
    v, f = z["v"], z["f"]
    p = v[f]
    raw = np.cross(p[:, 1] - p[:, 0], p[:, 2] - p[:, 0])
    n = face_normals(p)
    keys = np.round(v, 5)
    _, same = np.unique(keys, axis=0, return_inverse=True)
    same = same.reshape(-1)[f]
    at = {}
    for i in range(len(f)):
        for c in range(3):
            at.setdefault((same[i, c], z["pid"][i], z["mat"][i]), []).append(i)
    out = np.repeat(n[:, None], 3, 1)
    for i in range(len(f)):
        for c in range(3):
            near = np.array(at[(same[i, c], z["pid"][i], z["mat"][i])])
            near = near[n[near] @ n[i] >= np.cos(np.radians(z["angle"][i])) - 1e-6]
            s = raw[near].sum(0)
            if np.linalg.norm(s) > 1e-12:
                out[i, c] = s / np.linalg.norm(s)
    return out


def bary(tri, q):
    a, b, c = tri
    e, g, h = b - a, c - a, q - a
    ee, eg, gg = e @ e, e @ g, g @ g
    d = ee * gg - eg * eg
    y, x = (gg * (h @ e) - eg * (h @ g)) / d, (ee * (h @ g) - eg * (h @ e)) / d
    return np.stack([1 - y - x, y, x], -1)


def same_part(near, z, k):
    """The two studies' part ids agree only where the Low one kept the part: it then fills the same box."""
    a, b = near["f"][near["pid"] == k], z["f"][z["pid"] == k]
    if len(a) == 0:
        return False
    p, q = near["v"][a].reshape(-1, 3), z["v"][b].reshape(-1, 3)
    slack = 0.012 + 0.12 * (q.max(0) - q.min(0)).max()
    return bool(np.abs(p.min(0) - q.min(0)).max() < slack and np.abs(p.max(0) - q.max(0)).max() < slack)


def add(g, study, low, like, name):
    near, z = (dict(np.load("%s/%s.npz" % (SRC, s), allow_pickle=False)) for s in (study, low))
    np_, nt, nc, nm = g.tris(like)
    # Which part each triangle of the game file is: the study it was made from has the same corners.
    cn = np_.mean(1)
    sc = near["v"][near["f"]].mean(1)
    part = np.array([int(np.argmin(((sc - c) ** 2).sum(1))) for c in cn])
    off = np.sqrt(((sc[part] - cn) ** 2).sum(1)).max()
    assert off < 2e-3, "%s: the study is not the game's mesh (%.4f m)" % (name, off)
    pid, mat = near["pid"][part], near["mat"][part]
    nn = face_normals(np_)
    big = np.linalg.norm(np.cross(np_[:, 1] - np_[:, 0], np_[:, 2] - np_[:, 0]), axis=1)
    tile = np.floor(nt.mean(1) * 4)  # the sheet is 4 by 4 swatches: a triangle stays on its own
    lp, ln = z["v"][z["f"]], face_normals(z["v"][z["f"]])
    ok = np.linalg.norm(np.cross(lp[:, 1] - lp[:, 0], lp[:, 2] - lp[:, 0]), axis=1) > 1e-10
    uv, col, surf = np.zeros((len(lp), 3, 2)), np.ones((len(lp), 3, 3)), np.zeros(len(lp), int)
    loose = 0
    same = {int(k): same_part(near, z, k) for k in np.unique(z["pid"])}
    for i in range(len(lp)):
        pool = np.flatnonzero((pid == z["pid"][i]) & (mat == z["mat"][i]) & (big > 1e-9)) if same[z["pid"][i]] else []
        if len(pool) == 0:
            loose += 1
            pool = np.flatnonzero((mat == z["mat"][i]) & (big > 1e-9))
        if len(pool) == 0:
            pool = np.flatnonzero(big > 1e-9)
        mid = lp[i].mean(0)
        size = np.sqrt(big[pool]).mean() + 1e-3
        cost = (1 - nn[pool] @ ln[i]) * 4 + np.linalg.norm(cn[pool] - mid, axis=1) / size * 0.15 - np.sqrt(big[pool]) / size * 0.1
        k = pool[np.argmin(cost)]
        w = bary(np_[k], lp[i])
        t = w @ nt[k]
        # A larger face can run past its swatch: slide it back, and shrink it only if it can't fit.
        lo = np.array([tile[k][0], tile[k][1]]) / 4 + 0.004
        hi = lo + 0.25 - 0.008
        if t.min() < 0 or (t < lo).any() or (t > hi).any():
            span = np.maximum((t.max(0) - t.min(0)) / (hi - lo), 1).max()
            t = t.mean(0) + (t - t.mean(0)) / span
            t += np.maximum(lo - t.min(0), 0) - np.maximum(t.max(0) - hi, 0)
        uv[i], surf[i] = t, nm[k]
        if nc is not None:
            for c in range(3):
                q = np_[pool].reshape(-1, 3)
                d = ((q - lp[i, c]) ** 2).sum(1) + (1 - np.repeat(nn[pool], 3, 0) @ ln[i]) * 0.02
                col[i, c] = nc[pool].reshape(-1, 3)[np.argmin(d)]
    nr = crease_normals(z)
    prims = []
    for m in [s["material"] for s in g.mesh(like)["primitives"]]:
        s = (surf == m) & ok
        if not s.any():
            continue
        rows = np.concatenate([lp[s], nr[s], uv[s], col[s]], 2).reshape(-1, 11).astype(np.float32)
        u, i = np.unique(np.round(rows, 5), axis=0, return_inverse=True)
        a = {"POSITION": g.put(u[:, :3], "VEC3", 5126, 34962), "NORMAL": g.put(u[:, 3:6] / np.linalg.norm(u[:, 3:6], axis=1, keepdims=True), "VEC3", 5126, 34962),
             "TEXCOORD_0": g.put(u[:, 6:8], "VEC2", 5126, 34962)}
        if nc is not None:
            a["COLOR_0"] = g.put(np.c_[u[:, 8:], np.ones(len(u))], "VEC4", 5126, 34962)
        prims.append({"attributes": a, "indices": g.put(i.reshape(-1, 1), "SCALAR", 5123, 34963), "material": m})
    old = g.mesh(name)
    if old:
        old["primitives"] = prims
    else:
        g.j["meshes"].append({"name": name, "primitives": prims})
        g.j["nodes"].append({"name": name, "mesh": len(g.j["meshes"]) - 1})
        g.j["scenes"][g.j.get("scene", 0)]["nodes"].append(len(g.j["nodes"]) - 1)
    print("%-22s %5d -> %4d triangles, %d surfaces, %d faces from another part" % (name, len(np_), ok.sum(), len(prims), loose))


for which in sys.argv[1:] or JOBS:
    glb = Glb("assets/yard/%s.glb" % which)
    for job in JOBS[which]:
        add(glb, *job)
    glb.save()
