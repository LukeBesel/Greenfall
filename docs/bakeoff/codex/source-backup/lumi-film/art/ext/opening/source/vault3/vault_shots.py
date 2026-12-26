"""The five vault shots of the opening film, round 3: 02 window, 04 tend, 05 omen, 08 breach, 09 seal.

    python3 vault_shots.py SHOT [--still F[,F..]] [--frames A-B] [--scale PCT] [--spp N] [--encode]

SHOT is window, tend, omen, breach or seal. Frames go to /tmp/gf3/vault/<shot>/f_NNNN.png; a frame
that exists and opens is skipped, so a killed render picks up where it stopped. `--encode` writes
art/ext/opening/film3/NN_<id>.mp4 and the poster once every frame is there.
What happens and when follows story/intro.gd (`_run_window`, `_run_tend`, `_run_omen`, `_run_breach`,
`_run_seal`) and data/intro_shots.json (cameras, cue times); lengths are the game table's.
"""
import math
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Euler, Matrix, Vector  # noqa: E402
import vault_set as VS  # noqa: E402
from vault_set import G  # noqa: E402

FPS = 24
SCRATCH = "/tmp/gf3/vault"
FILM = os.path.join(VS.OPENING, "film3")
SHOTS = {"window": (2, 156), "tend": (4, 197), "omen": (5, 132), "breach": (8, 134), "seal": (9, 132)}


# ------------------------------------------------------------------------------- easing
def clamp(x, a=0.0, b=1.0):
    return max(a, min(b, x))


def seg(t, a, b):
    return clamp((t - a) / (b - a)) if b > a else (1.0 if t >= b else 0.0)


def smooth(t):
    t = clamp(t)
    return t * t * (3 - 2 * t)


def smoother(t):
    t = clamp(t)
    return t * t * t * (t * (6 * t - 15) + 10)


def ease_out(t):
    t = clamp(t)
    return 1 - (1 - t) ** 3


def ease_in(t):
    t = clamp(t)
    return t * t * t


def back_out(t, s=1.3):
    """Arrives with a small overshoot."""
    t = clamp(t) - 1.0
    return t * t * ((s + 1) * t + s) + 1.0


def settle(t, freq=2.2, damp=4.0, amp=0.12):
    """0 -> 1 with a damped wobble after arriving: weight."""
    t = max(t, 0.0)
    return 1.0 - math.exp(-damp * t) * math.cos(freq * math.tau * t * 0.5) * 1.0 if t > 0 else 0.0


def lerp(a, b, k):
    return a + (b - a) * k


def vlerp(a, b, k):
    return Vector(a).lerp(Vector(b), k)


def wob(t, seed, f=1.0):
    return (math.sin(t * 1.7 * f + seed * 5.1) + 0.6 * math.sin(t * 2.9 * f + seed * 9.7) + 0.3 * math.sin(t * 5.3 * f + seed * 3.3)) / 1.9


# ------------------------------------------------------------------------------- Lumi
REST = {"r": ((-0.2, 0.0, 0.55), -0.75), "l": ((-0.2, 0.0, -0.55), -0.75)}
LOW = {"r": ((0.0, 0.0, 0.32), -0.5), "l": ((0.0, 0.0, -0.32), -0.5)}
HOLD = {"r": ((0.62, 0.42, 0.10), -0.55), "l": ((0.62, -0.42, -0.10), -0.55)}
PRE_HOLD = {"r": ((0.2, 0.1, 0.75), -0.9), "l": ((0.2, -0.1, -0.75), -0.9)}


def pose_mix(a, b, k):
    out = {}
    for s in ("r", "l"):
        (sa, ea), (sb, eb) = a[s], b[s]
        out[s] = (tuple(lerp(sa[i], sb[i], k) for i in range(3)), lerp(ea, eb, k))
    return out


def lumi_set(S, pos, yaw, pitch=0.0, roll=0.0, head=(0.0, 0.0, 0.0), arms=REST):
    rig = S["rig"]
    root = rig["root"]
    root.location = Vector(pos)
    root.rotation_euler = (Matrix.Rotation(yaw, 4, 'Z') @ Matrix.Rotation(pitch, 4, 'X') @ Matrix.Rotation(roll, 4, 'Y')).to_euler()
    VS.BL.set_pose(rig, {"r": arms["r"], "l": arms["l"], "head": head})


def head_to(S, pos, yaw, target, lim=(0.5, 1.1)):
    """Head angles (x up, y left) that turn her face to `target`, for a root at pos / yaw."""
    d = Matrix.Rotation(-yaw, 3, 'Z') @ (Vector(target) - (Vector(pos) + Vector((0, 0, 0.76 * VS.LUMI_SCALE))))
    hy = math.atan2(-d.x, d.y)
    hx = math.atan2(d.z, math.hypot(d.x, d.y))
    return (clamp(hx, -lim[0], lim[0]), clamp(hy, -lim[1], lim[1]), 0.0)


def hmix(a, b, k):
    return tuple(lerp(a[i], b[i], k) for i in range(3))


TRAY_AT = (-0.08, 0.29)


def tray_on_table(S, yaw=0.0, at=TRAY_AT, lift=0.0):
    S["tray"].matrix_world = Matrix.Translation((at[0], at[1], VS.TABLE_H + lift)) @ Matrix.Rotation(yaw, 4, 'Z')


def tray_in_hands(S, k=1.0, table=None, tilt=0.0):
    """The tray between her claws (k = 1), blended from its place on the table (k = 0)."""
    bpy.context.view_layer.update()
    rig = S["rig"]
    root = rig["root"].matrix_world
    wr = (rig["wrist_r"].matrix_world.translation + rig["wrist_l"].matrix_world.translation) * 0.5
    rot = root.to_quaternion()
    fwd = rot @ Vector((0, 1, 0))
    pos = wr + fwd * 0.20 + Vector((0, 0, -0.075))
    held = Matrix.Translation(pos) @ rot.to_matrix().to_4x4() @ Matrix.Rotation(tilt, 4, 'X')
    if table is None or k >= 1.0:
        S["tray"].matrix_world = held
        return
    a = table
    loc = a.translation.lerp(held.translation, k)
    q = a.to_quaternion().slerp(held.to_quaternion(), k)
    S["tray"].matrix_world = Matrix.Translation(loc) @ q.to_matrix().to_4x4()


def seedlings_sway(S, t, wind=0.0, pull=Vector((1, 0, 0)), nudge=None):
    """The seedlings breathe a little under the lamp; in the wind they lie over and flutter."""
    inv = S["tray"].matrix_world.to_3x3().inverted()
    p = inv @ pull
    for k, s in enumerate(S["seedlings"]):
        a = 0.03 * math.sin(t * 1.3 + s["ph"]) + wind * (0.5 + 0.2 * math.sin(t * 17.0 + s["ph"] * 3))
        b = 0.03 * math.sin(t * 1.1 + s["ph"] * 1.7)
        ax = Vector((-p.y, p.x, 0.0))
        if wind > 0.01 and ax.length > 1e-4:
            q = Matrix.Rotation(a, 3, ax.normalized())
        else:
            q = Matrix.Rotation(a, 3, 'X') @ Matrix.Rotation(b, 3, 'Y')
        if nudge and k in nudge:
            q = Matrix.Rotation(nudge[k][0], 3, 'X') @ Matrix.Rotation(nudge[k][1], 3, 'Y') @ q
        s["o"].rotation_euler = q.to_euler()


# ------------------------------------------------------------------------------- camera
def cam_set(S, pos, look, fov, roll=0.0, shake=(0.0, 0.0, 0.0), dof=None):
    cam = S["cam"]
    pos, look = Vector(pos), Vector(look)
    q = (look - pos).to_track_quat('-Z', 'Y')
    m = q.to_matrix().to_4x4() @ Matrix.Rotation(shake[0], 4, 'X') @ Matrix.Rotation(shake[1], 4, 'Y') @ Matrix.Rotation(roll + shake[2], 4, 'Z')
    cam.matrix_world = Matrix.Translation(pos) @ m
    cam.data.angle_y = math.radians(fov)
    if dof:
        cam.data.dof.use_dof = True
        cam.data.dof.focus_distance = dof[0]
        cam.data.dof.aperture_fstop = dof[1]
    else:
        cam.data.dof.use_dof = False


def hand(t, amt, seed=0.0):
    a = amt * 0.006
    return (a * wob(t, seed + 1, 0.9), a * wob(t, seed + 2, 0.8), a * 0.4 * wob(t, seed + 3, 0.7))


def hand2(t, amt, seed=0.0):
    """A held camera, in plate pixels and radians, for the 2D move."""
    return (amt * 9.0 * wob(t, seed + 1, 0.9), amt * 7.0 * wob(t, seed + 2, 0.8), amt * 0.004 * wob(t, seed + 3, 0.7))


# ------------------------------------------------------------------------------- room state
def room_power(S, p=1.0, bay=1.0, strip=1.0):
    """Lamp power: 1 = the calm garden. The lamps and what glows with them."""
    for lo, e in S["grow_bars"] + S["garden_lamps"] + [S["pendant_light"]]:
        lo.data.energy = e * p
    S["bay_lamp"][0].data.energy = S["bay_lamp"][1] * bay
    M = S["M"]
    VS.set_emit(M["bulb"], 9.0 * p)
    VS.set_emit(M["bulb2"], 8.0 * p)
    VS.set_emit(M["bar"], 7.0 * p)
    VS.set_emit(M["strip"], 1.2 * p)
    VS.set_emit(M["tell1"], 2.5 * p)
    VS.set_emit(M["tell2"], 1.8 * p)


def alarm(S, a):
    for o in S["alarm_lights"]:
        o.data.energy = 210.0 * a
    VS.set_emit(S["alarm_mat"], 14.0 * a)


def alarm_pulse(t, period=1.25):
    """A slow swell, not a strobe."""
    x = (t / period) % 1.0
    return 0.22 + 0.78 * math.sin(math.pi * clamp(x / 0.7)) ** 2


def brownout(t):
    """The lamps in the storm: low, with a few short dips (the game flickers at 7 Hz; this is calmer)."""
    p = 0.58 + 0.06 * wob(t, 4.0, 1.6)
    for at, depth, wid in ((0.35, 0.4, 0.07), (0.95, 0.3, 0.05), (1.3, 0.45, 0.1), (2.9, 0.3, 0.06), (4.2, 0.35, 0.08)):
        p -= depth * math.exp(-((t - at) / wid) ** 2)
    return clamp(p, 0.12, 1.0)


def plants_wind(S, t, w, calm=1.0):
    H = VS.hole_point()
    pull = Vector((H.x, H.y, 0)).normalized()
    ax = Vector((-pull.y, pull.x, 0))
    for p in S["plants"]:
        o = p["o"]
        lean = calm * 0.012 * math.sin(t * 0.9 + p["ph"]) + w * (0.26 + 0.07 * math.sin(t * 11.0 + p["ph"] * 3.0) + 0.04 * math.sin(t * 23.0 + p["ph"]))
        lean *= 0.6 + 0.4 * min(p["h"], 1.0)
        o.rotation_euler = (Matrix.Rotation(lean, 3, ax) @ p["rest"].to_matrix()).to_euler()
    sw = 0.006 * math.sin(t * 0.8) * calm + w * (0.2 + 0.06 * math.sin(t * 5.0))
    S["pendant"].rotation_euler = Matrix.Rotation(sw, 3, ax).to_euler()


# ------------------------------------------------------------------------------- the breach
class Breach:
    """The pane that breaks: cracks that run out from the strike, shards that are pulled out into
    space, leaves and dust that the air takes with it."""
    T_GIVE = 1.05

    def __init__(self, S):
        self.S = S
        rng = np.random.default_rng(12)
        self.c0 = np.array((0.56, 0.54))
        seeds = []
        for _ in range(46):
            r = rng.random() ** 1.7 * 0.8
            a = rng.uniform(0, math.tau)
            seeds.append(self.c0 + r * np.array((math.cos(a), math.sin(a))))
        seeds += [rng.uniform(0, 1, 2) for _ in range(16)]
        seeds = [np.clip(s, 0.02, 0.98) for s in seeds]
        self.cells = []
        for i, si in enumerate(seeds):
            poly = [np.array(p, float) for p in ((0, 0), (1, 0), (1, 1), (0, 1))]
            for j, sj in enumerate(seeds):
                if i == j or not poly:
                    continue
                nrm = sj - si
                mid = (si + sj) * 0.5
                out = []
                for k in range(len(poly)):
                    a, b = poly[k], poly[(k + 1) % len(poly)]
                    da, db = np.dot(a - mid, nrm), np.dot(b - mid, nrm)
                    if da <= 0:
                        out.append(a)
                    if (da < 0 < db) or (db < 0 < da):
                        out.append(a + (b - a) * (da / (da - db)))
                poly = out
            if len(poly) >= 3:
                self.cells.append(np.array(poly))
        n = len(self.cells)
        cen = np.array([c.mean(0) for c in self.cells])
        self.d = np.linalg.norm(cen - self.c0, axis=1)
        border = np.array([bool(((c < 1e-6) | (c > 1 - 1e-6)).any()) for c in self.cells])
        self.stay = border & (self.d > 0.30)
        self.t_rel = np.where(self.d < 0.10, -0.7 - rng.random(n) * 0.3, self.T_GIVE + self.d * 0.42 + rng.random(n) * 0.06)
        self.t_rel[self.stay] = 1e9
        # shards mesh
        verts, faces, owner = [], [], []
        self.cen3 = []
        for ci, c in enumerate(self.cells):
            base = len(verts)
            p3 = [VS.pane_uv(u, v) for u, v in c]
            c3 = VS.pane_uv(*cen[ci])
            self.cen3.append(c3)
            verts.append(c3)
            verts += p3
            m = len(p3)
            for k in range(m):
                faces.append((base, base + 1 + k, base + 1 + (k + 1) % m))
            owner += [ci] * (m + 1)
        me = bpy.data.meshes.new("Shards")
        me.from_pydata([tuple(v) for v in verts], [], faces)
        me.materials.append(VS.m_glass("v_shard", dirt=4.0))     # crazed glass: it shows
        o = VS.link(bpy.data.objects.new("Shards", me))
        o.visible_shadow = False
        self.shards = o
        self.v0 = np.array([tuple(v) for v in verts], np.float32)
        self.owner = np.array(owner)
        self.cen3 = np.array([tuple(v) for v in self.cen3], np.float32)
        nrm = np.array([tuple(VS.dome_n(*self._azth(*cen[i]))) for i in range(n)], np.float32)
        self.out = nrm
        self.axis = rng.normal(size=(n, 3)).astype(np.float32)
        self.axis /= np.linalg.norm(self.axis, axis=1)[:, None]
        self.spin = rng.uniform(2.0, 9.0, n).astype(np.float32)
        self.drift = (rng.normal(size=(n, 3)) * 0.5).astype(np.float32)
        # cracks: every edge two cells share
        edges = {}
        for ci, c in enumerate(self.cells):
            m = len(c)
            for k in range(m):
                a, b = c[k], c[(k + 1) % m]
                onb = any(abs(a[q] - e) < 1e-6 and abs(b[q] - e) < 1e-6 for q in (0, 1) for e in (0.0, 1.0))
                if onb or np.linalg.norm(a - b) < 1e-4:
                    continue
                key = tuple(sorted((tuple(np.round(a, 4)), tuple(np.round(b, 4)))))
                edges.setdefault(key, []).append(ci)
        self.edges = []
        for (a, b), cs in edges.items():
            a, b = np.array(a), np.array(b)
            da, db = np.linalg.norm(a - self.c0), np.linalg.norm(b - self.c0)
            if da > db:
                a, b, da, db = b, a, db, da
            self.edges.append((a, b, da, db, cs))
        me = bpy.data.meshes.new("Cracks")
        ne = len(self.edges)
        me.from_pydata([(0, 0, 0)] * (ne * 4), [], [(4 * k, 4 * k + 1, 4 * k + 2, 4 * k + 3) for k in range(ne)])
        g = VS.NT("v_crack")
        g.set("Base Color", (0.85, 0.88, 0.9))
        g.set("Roughness", 0.5)
        g.set("Emission Color", (0.8, 0.86, 0.9))
        g.set("Emission Strength", 0.35)
        me.materials.append(g.m)
        co = VS.link(bpy.data.objects.new("Cracks", me))
        co.visible_shadow = False
        self.cracks = co
        # what the air takes: leaves and dust
        self.leaves = self._swarm("Leaves", 180, (0.044, 0.019), rng, leaf=True)
        self.dust = self._swarm("Dust", 130, (0.005, 0.004), rng, leaf=False)
        self.show(False)

    def _azth(self, u, v):
        a0 = VS.AZ0 + VS.BREACH_J * math.tau / VS.N_MER
        t0 = math.radians(([0.0] + list(VS.RINGS))[VS.BREACH_I])
        t1 = math.radians((list(VS.RINGS) + [VS.CROWN])[VS.BREACH_I])
        return a0 + math.tau / VS.N_MER * u, t0 + (t1 - t0) * v

    def _swarm(self, name, n, size, rng, leaf):
        S = self.S
        me = bpy.data.meshes.new(name)
        me.from_pydata([(0, 0, 0)] * (n * 4), [], [(4 * k, 4 * k + 1, 4 * k + 2, 4 * k + 3) for k in range(n)])
        if leaf:
            cols = ("#3d5a2a", "#4d6a30", "#5c7a3a", "#6a6238")
            for k, c in enumerate(cols):
                m = VS.m_plain("v_fly%d" % k, VS.srgb(c), 0.5)
                me.materials.append(m)
            for p in me.polygons:
                p.material_index = int(rng.integers(0, len(cols)))
        else:
            me.materials.append(VS.m_plain("v_mote", VS.srgb("#b8ad9a"), 0.6, emit=VS.lin((0.9, 0.8, 0.68)), es=0.10))
        o = VS.link(bpy.data.objects.new(name, me))
        o.visible_shadow = False
        # where each one starts
        org = np.zeros((n, 3), np.float32)
        plants = S["plants"]
        for k in range(n):
            if leaf and plants:
                p = plants[int(rng.integers(0, len(plants)))]
                l = p["o"].location
                org[k] = (l.x + rng.normal() * 0.2, l.y + rng.normal() * 0.2, 0.3 + rng.random() * max(p["h"], 0.3))
            else:
                a = rng.uniform(0, math.tau)
                r = 4.6 * math.sqrt(rng.random())
                org[k] = (math.cos(a) * r, math.sin(a) * r, 0.05 + rng.random() ** 2 * 2.2)
        d = {"o": o, "n": n, "org": org, "period": rng.uniform(1.3, 3.0, n).astype(np.float32), "phase": rng.uniform(0, 3.0, n).astype(np.float32),
             "seed": rng.uniform(0, 6.28, (n, 3)).astype(np.float32), "size": np.array(size, np.float32) * rng.uniform(0.7, 1.5, (n, 1)).astype(np.float32),
             "spin": rng.uniform(4, 16, n).astype(np.float32), "leaf": leaf}
        return d

    def show(self, on):
        for o in (self.shards, self.cracks, self.leaves["o"], self.dust["o"]):
            o.hide_render = not on
        self.S["pane"].hide_render = on

    def wind(self, t):
        """How hard the air pulls: a hiss through the first hole, the full pull once the pane gives."""
        return 0.32 + 0.68 * smooth(seg(t, self.T_GIVE, self.T_GIVE + 0.35))

    def crack_r(self, t):
        s = clamp(t / (self.T_GIVE - 0.08))
        k = s * 4.0
        fl = math.floor(k)
        st = (fl + smooth(clamp((k - fl) * 2.5))) / 4.0     # runs out in jerks
        return 0.26 + 0.95 * (0.3 * s + 0.7 * st)

    def apply(self, t, wind_scale=1.0):
        # shards
        tau = np.maximum(t - self.t_rel, 0.0).astype(np.float32)
        tv = tau[self.owner]
        off = self.out[self.owner] * (1.5 * tv + 16.0 * tv * tv)[:, None] + self.drift[self.owner] * tv[:, None]
        ang = (self.spin * tau)[self.owner]
        ax = self.axis[self.owner]
        rel = self.v0 - self.cen3[self.owner]
        c, s = np.cos(ang)[:, None], np.sin(ang)[:, None]
        rot = rel * c + np.cross(ax, rel) * s + ax * (np.sum(ax * rel, axis=1)[:, None]) * (1 - c)
        # a shard far out is gone
        gone = (tv > 1.2)[:, None]
        pos = np.where(gone, self.cen3[self.owner] + self.out[self.owner] * 400.0, self.cen3[self.owner] + rot + off)
        self.shards.data.vertices.foreach_set("co", pos.astype(np.float32).ravel())
        self.shards.data.update()
        # cracks
        r = self.crack_r(t)
        vs = np.zeros((len(self.edges) * 4, 3), np.float32)
        for k, (a, b, da, db, cs) in enumerate(self.edges):
            if all(tau[c2] > 0 for c2 in cs) or any(tau[c2] > 0 for c2 in cs):
                continue
            fr = clamp((r - da) / (db - da + 1e-4))
            if fr <= 0:
                continue
            e = a + (b - a) * fr
            p0, p1 = VS.pane_uv(a[0], a[1], -0.006), VS.pane_uv(e[0], e[1], -0.006)
            n = VS.dome_n(*self._azth(*((a + e) * 0.5)))
            dv = (p1 - p0)
            if dv.length < 1e-5:
                continue
            side = n.cross(dv.normalized()) * (0.0045 + 0.0035 * clamp(1 - da * 1.4))
            vs[4 * k:4 * k + 4] = (tuple(p0 - side), tuple(p0 + side), tuple(p1 + side * 0.6), tuple(p1 - side * 0.6))
        self.cracks.data.vertices.foreach_set("co", vs.ravel())
        self.cracks.data.update()
        self._fly(self.leaves, t, wind_scale, drag=1.6, lift=0.5)
        self._fly(self.dust, t, wind_scale, drag=1.0, lift=0.15)

    def _fly(self, d, t, wscale, drag, lift):
        n = d["n"]
        H = np.array(tuple(VS.hole_point()), np.float32)
        Hn = np.array(tuple(VS.dome_n(*self._azth(0.5, 0.5))), np.float32)
        age = np.mod(t + 4.0 - d["phase"], d["period"])
        t0 = t - age
        dt = 1.0 / 96.0
        steps = int(math.ceil(float(d["period"].max()) / dt))
        p = d["org"].copy()
        v = np.zeros((n, 3), np.float32)
        out = np.zeros(n, bool)
        sd = d["seed"]
        for k in range(steps):
            live = (k * dt) < age
            if not live.any():
                break
            tk = t0 + k * dt
            w = np.array([self.wind(float(x)) for x in tk], np.float32) * wscale
            to = H - p
            dist = np.linalg.norm(to, axis=1) + 1e-4
            out |= (dist < 0.55)
            dirn = np.where(out[:, None], Hn[None, :], to / dist[:, None])
            acc = dirn * (w * (3.0 + 16.0 / (dist + 0.7)))[:, None]
            sw = np.stack([np.sin(p[:, 1] * 2.1 + tk * 3.0 + sd[:, 0]), np.sin(p[:, 2] * 2.3 + tk * 2.6 + sd[:, 1]), np.sin(p[:, 0] * 1.9 + tk * 3.4 + sd[:, 2])], 1)
            acc += sw * (1.6 * w)[:, None]
            acc[:, 2] += lift * w * np.exp(-k * dt * 3.0) * 6.0
            v = v + (acc - v * drag) * dt * live[:, None]
            p = p + v * dt * live[:, None]
            p[:, 2] = np.where(out, p[:, 2], np.maximum(p[:, 2], 0.03))
        # quads: tumbling, drawn out along the way they move (half a frame's travel)
        a1 = d["spin"] * age + sd[:, 0]
        a2 = d["spin"] * 0.6 * age + sd[:, 1]
        e1 = np.stack([np.cos(a1) * np.cos(a2), np.sin(a1) * np.cos(a2), np.sin(a2)], 1)
        up = np.stack([-np.sin(a1), np.cos(a1), np.zeros(n)], 1)
        e2 = np.cross(e1, up)
        sz = d["size"]
        fade = np.clip(age / 0.25, 0, 1) * np.clip((d["period"] - age) / 0.2, 0, 1)
        speed = np.linalg.norm(v, axis=1)
        if not d["leaf"]:
            # a mote shows only when it moves; its streak faces the camera
            cam = np.array(tuple(self.S["cam"].matrix_world.translation), np.float32)
            vw = cam[None, :] - p
            vn = v / (speed[:, None] + 1e-4)
            e2 = np.cross(vn, vw)
            e2 /= (np.linalg.norm(e2, axis=1)[:, None] + 1e-6)
            e1 = vn
            fade = fade * np.clip(speed / 1.5, 0, 1)
        a = e1 * (sz[:, 0:1] * fade[:, None]) + v * (0.5 / FPS) * (fade[:, None] > 0)
        b = e2 * (sz[:, 1:2] * fade[:, None])
        if d["leaf"]:
            q = np.stack([p - a, p - b, p + a, p + b], 1).reshape(-1, 3)
        else:
            q = np.stack([p - a - b, p + a - b, p + a + b, p - a + b], 1).reshape(-1, 3)
        d["o"].data.vertices.foreach_set("co", q.astype(np.float32).ravel())
        d["o"].data.update()


# ------------------------------------------------------------------------------- meteors (omen)
class Streaks:
    def __init__(self, S):
        self.S = S
        self.objs = []
        g = VS.NT("v_streak")
        g.t.nodes.remove(g.b)
        co = g.coords("Object")
        sep = g.n("ShaderNodeSeparateXYZ")
        g.l(co, sep.inputs[0])
        along = g.ramp(sep.outputs[0], -1.0, 0.0)          # 0 at the tail's end, 1 at the head
        al = g.math('POWER', along, 2.2)
        col = g.mix(g.math('POWER', along, 6.0), (1.0, 0.42, 0.14), (1.0, 0.9, 0.72))
        em = g.n("ShaderNodeEmission")
        g.l(col, em.inputs[0])
        g.l(g.math('MULTIPLY', al, 38.0), em.inputs[1])
        tr = g.n("ShaderNodeBsdfTransparent")
        mx = g.n("ShaderNodeMixShader")
        g.l(al, mx.inputs[0])
        g.l(tr.outputs[0], mx.inputs[1])
        g.l(em.outputs[0], mx.inputs[2])
        g.l(mx.outputs[0], g.out.inputs["Surface"])
        self.mat = g.m
        for k in range(4):
            bm = bmesh.new()
            # a tail along -X (length 1), a round head at the origin
            segs = 12
            rings = []
            for i in range(9):
                x = -1.0 + i / 8.0
                r = 0.012 * (i / 8.0) ** 0.7 + 0.0006
                rings.append([bm.verts.new((x, math.cos(math.tau * q / segs) * r, math.sin(math.tau * q / segs) * r)) for q in range(segs)])
            tip = bm.verts.new((0.012, 0, 0))
            for i in range(8):
                for q in range(segs):
                    bm.faces.new((rings[i][q], rings[i][(q + 1) % segs], rings[i + 1][(q + 1) % segs], rings[i + 1][q]))
            for q in range(segs):
                bm.faces.new((rings[8][q], rings[8][(q + 1) % segs], tip))
            o = VS.obj_from_bm("Streak%d" % k, bm, [self.mat], smooth=True)
            o.visible_shadow = False
            o.visible_diffuse = False
            o.hide_render = True
            self.objs.append(o)

    def place(self, k, a, b, u, length):
        """Streak k at fraction u of its way from a to b (hidden outside 0..1)."""
        o = self.objs[k]
        if u <= 0.0 or u >= 1.0:
            o.hide_render = True
            return None
        o.hide_render = False
        a, b = Vector(a), Vector(b)
        p = a.lerp(b, u)
        d = (b - a).normalized()
        o.matrix_world = Matrix.Translation(p) @ d.to_track_quat('X', 'Z').to_matrix().to_4x4() @ Matrix.Scale(length * min(1.0, u * 6.0 + 0.05), 4)
        return p


# ------------------------------------------------------------------------------- the shots
TABLE_SPOT = Vector((TRAY_AT[0] - 0.02, 0.68, 0.40))      # Lumi at the planter table, on the window's side of it
OMEN_A, OMEN_B = Vector((-80, 62, 44)), Vector((95, 44, 10))     # the first streak's way past the glass
TABLE_YAW = math.pi + 0.12                   # facing the tray, a touch toward the camera side


def yaw_to(a, b):
    d = Vector(b) - Vector(a)
    return math.atan2(-d.x, d.y)


def ang_lerp(a, b, k):
    d = (b - a + math.pi) % math.tau - math.pi
    return a + d * k


def clear_bay(S):
    """The dome's ribs and glass run through the pod bay's alcove (and the pod): cut them off at the
    hood's walls and roof. Only the seal shot looks in there."""
    cx, cy = VS.POD_AT.x, VS.POD_AT.y
    x0, x1, yf, zt = cx - 1.55, cx + 1.55, S["bay_front"] + 0.02, 2.77
    for o in (S["ribs"], S["glass"]):
        bm = bmesh.new()
        bm.from_mesh(o.data)
        for co, no in (((x0, 0, 0), (1, 0, 0)), ((x1, 0, 0), (1, 0, 0)), ((0, yf, 0), (0, 1, 0)), ((0, 0, zt), (0, 0, 1))):
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], dist=1e-5, plane_co=co, plane_no=no)
        dead = []
        for f in bm.faces:
            c = f.calc_center_median()
            if x0 < c.x < x1 and c.y < yf and c.z < zt:
                dead.append(f)
        bmesh.ops.delete(bm, geom=dead, context='FACES')
        bm.to_mesh(o.data)
        bm.free()
        o.data.update()


# ------------------------------------------------------------------------------- 04 tend (polish, 11 Dec)
# The owner: in the old tend shot Lumi "kind of just humps the plants" (her whole body pitched at the
# tray over and over). Now: side-on, the body still, the claws do the work and touch the plants.
# Her arms are short for the low table (shoulders 0.84 m, soil 0.53 m: about 10 cm out of reach), so
# here the tray stands on two empty trays, a potting stack, 12 cm up.
TEND_LIFT = 0.12
TEND_XY = (-0.60, 0.25)                       # at the tray's -x end, side-on to the camera
TEND_YAW = -math.pi / 2 + 0.55                # facing +x, turned a little so the right claw is toward the tray
TEND_PITCH = -0.10                            # one small lean, held, never pumped
TEND_HEAD_DOWN = 0.36                         # how far her head bows (more and the visor hides her claws)
TEND_TURN = 0.15                              # the body's one slow turn toward the glass at the end
TEND_PLANET_LOOK = Vector((4.6, 1.9, 1.30))   # out through the glass, the planet below the ark
TEND_CROOKED = 11                             # the seedling that leans over until she straightens it (tray corner nearest her and the camera)
TEND_LEAF = 8                                 # the big seedling next to it, whose leaf she touches
TEND_CROOK = (-0.30, 0.30)                    # seedling 10 leans over (tray-local X, Y radians) until she straightens it
TEND_T = {"go": 0.0, "above": 0.8, "touch": 1.1, "straight0": 1.25, "straight1": 2.05, "off": 2.25, "lifted": 2.6,
          "pause1": 2.6, "to_soil": 2.9, "soil_above": 3.4, "press": 3.62, "press_hold": 3.85, "soil_up": 4.1,
          "to_leaf": 4.35, "leaf_near": 4.85, "leaf_touch": 5.05, "leaf_hold": 5.25, "leaf_off": 5.6, "look": 5.35}
TEND_CACHE = os.path.join(SCRATCH, "tend", "ik_keys_v2.json")


def tend_stack(S):
    """Two empty trays under the working one, a little askew: a potting stack (static, in the plate)."""
    body = next(o for o in S["tray"].children if o.name.startswith("TrayBody"))
    objs = []
    for k, (dz, dx, dy, rz) in enumerate(((0.0, 0.014, -0.008, 0.06), (0.06, -0.004, 0.005, -0.035))):
        o = bpy.data.objects.new("TrayStack%d" % k, body.data)
        VS.link(o)
        o.matrix_world = Matrix.Translation((TRAY_AT[0] + dx, TRAY_AT[1] + dy, VS.TABLE_H + dz)) @ Matrix.Rotation(TABLE_YAW + rz, 4, 'Z')
        objs.append(o)
    S["tend_stack"] = objs
    return objs


def _claw_tip(S, side, tgt):
    pts = [o.matrix_world @ Vector((0, 0.045, 0)) for o in S["lumi_objs"] if o.name.startswith("finger_tip_" + side)]
    return min(pts, key=lambda p: (p - tgt).length)


def reach(S, side, body, other, target, start, reg=0.002, keep_above=None):
    """Shoulder (x, y, z) and elbow angles that put her nearest claw tip on `target` (coordinate descent).
    keep_above = (x0, x1, y0, y1, z): the elbow and wrist stay above z over that box (the tray)."""
    pos, yaw, pitch, head = body
    tgt = Vector(target)
    rig = S["rig"]

    def cost(v):
        arms = {side: ((v[0], v[1], v[2]), v[3]), ("l" if side == "r" else "r"): other}
        lumi_set(S, pos, yaw, pitch=pitch, head=head, arms=arms)
        d = (_claw_tip(S, side, tgt) - tgt).length
        pen = 0.0
        if keep_above:
            x0, x1, y0, y1, z = keep_above
            for j in ("elbow_", "wrist_"):
                p = rig[j + side].matrix_world.translation
                if x0 < p.x < x1 and y0 < p.y < y1 and p.z < z:
                    pen += (z - p.z) * 20.0
        return d * d * 100.0 + pen + reg * sum((v[i] - start[i]) ** 2 for i in range(4)), d

    v = list(start)
    best, dd = cost(v)
    step = 0.2
    while step > 0.002:
        imp = False
        for i in range(4):
            for sg in (1.0, -1.0):
                w = list(v)
                w[i] += sg * step
                c, d = cost(w)
                if c < best:
                    v, best, dd, imp = w, c, d, True
        if not imp:
            step *= 0.6
    return [[v[0], v[1], v[2]], v[3]], dd


def eye_image_gaze(gx, gz, w=1200):
    """build_lumi.eye_image with the pupils moved: (gx, gz) in eye radii from the eye's middle,
    +x her right, +z up (the stock eyes look a little up and to her left: (-0.20, 0.13))."""
    BL = VS.BL
    R, HW, HH, SP = BL.EYE_R, BL.EYE_HALF_W, BL.EYE_HALF_H, BL.EYE_SPACING
    h = int(w * HH / HW)
    x = (np.arange(w) + 0.5) / w * 2 * HW - HW
    z = (np.arange(h) + 0.5) / h * 2 * HH - HH
    X, Z = np.meshgrid(x, z)
    px = np.zeros((h, w, 4), np.float32)
    px[..., 3] = 1.0
    aa = 2.0 * HW / w * 1.5
    for cx in (-SP, SP):
        cz = 0.02 * HH
        Zs = cz + (Z - cz) * BL.HEAD_SQUASH
        r = np.hypot(X - cx, Zs - cz)
        pup_c = (cx + gx * R, cz + gz * R)
        pup_r = 0.60 * R
        rp = np.hypot(X - pup_c[0], Zs - pup_c[1])
        disc = np.clip((R - r) / aa + 0.5, 0, 1)
        hole = np.clip((pup_r - rp) / aa + 0.5, 0, 1)
        core = disc * (1 - hole)
        shade = np.clip(1.0 - np.abs(r - 0.80 * R) / (0.55 * R), 0, 1)
        d_out = np.maximum(r - R, 0) / R
        d_in = np.maximum(pup_r - rp, 0) / R
        halo = (np.exp(-d_out ** 2 * 60) * 0.5 + np.exp(-d_out ** 2 * 6) * 0.05) * (1 - disc) + np.exp(-d_in ** 2 * 80) * 0.25 * hole
        gl = np.hypot(X - (pup_c[0] - 0.30 * pup_r), Zs - (pup_c[1] + 0.34 * pup_r))
        glint = np.clip((0.085 * R - gl) / aa + 0.5, 0, 1)
        px[..., 0] = np.maximum(px[..., 0], core * (0.72 + 0.28 * shade ** 1.5))
        px[..., 1] = np.maximum(px[..., 1], halo)
        px[..., 2] = np.maximum(px[..., 2], glint)
    img = bpy.data.images.new("lumi_eyes_g", w, h, alpha=False, float_buffer=False, is_data=True)
    img.pixels.foreach_set(px.ravel())
    img.pack()
    return img


def lumi_gaze(S, gx, gz):
    """Point her pupils (a new eye image when the look changes by more than a hair)."""
    key = (round(gx / 0.03) * 0.03, round(gz / 0.03) * 0.03)
    if S.get("gaze_key") == key:
        return
    if "eye_nodes" not in S:
        S["eye_nodes"] = [n for m in bpy.data.materials if m.use_nodes for n in m.node_tree.nodes
                          if n.type == 'TEX_IMAGE' and n.image and n.image.name.startswith("lumi_eyes")]
    img = eye_image_gaze(*key)
    old = S.get("gaze_img")
    for n in S["eye_nodes"]:
        n.image = img
    if old is not None:
        bpy.data.images.remove(old)
    S["gaze_img"], S["gaze_key"] = img, key


TEND_GAZE_WORK = (0.26, -0.24)       # pupils down and to her right: on the claw's work
TEND_GAZE_OUT = (0.10, 0.12)         # up and out at the end


def tend_nudges(t):
    """Seedling 10 crooked until she straightens it (a small settle when she lets go, a small give
    when she firms the soil at its foot); seedling 11 gives under the touch on its leaf and swings back."""
    T = TEND_T
    k = smoother(seg(t, T["straight0"], T["straight1"]))
    rel = max(t - T["off"], 0.0)
    wob10 = 0.05 * math.exp(-rel * 4.5) * math.sin(rel * 13.0) if t > T["off"] else 0.0
    pr = math.sin(math.pi * seg(t, T["press"] - 0.05, T["press_hold"] + 0.1)) * 0.03
    n10 = (TEND_CROOK[0] * (1 - k) + wob10 - pr * 0.5, TEND_CROOK[1] * (1 - k) - wob10 * 0.6 + pr)
    push = smooth(seg(t, T["leaf_near"], T["leaf_touch"])) * (1 - smoother(seg(t, T["leaf_hold"], T["leaf_hold"] + 0.12)))
    rel9 = max(t - T["leaf_hold"], 0.0)
    back = 0.14 * math.exp(-rel9 * 3.5) * math.cos(rel9 * 11.0) if t > T["leaf_hold"] else 0.0
    nl = (0.05 * push, -(0.16 * push + back))
    return {TEND_CROOKED: n10, TEND_LEAF: nl}


def tend_solve(S):
    """Key poses for the tend shot (cached in scratch: the solve takes ~half a minute)."""
    import json
    if os.path.exists(TEND_CACHE):
        with open(TEND_CACHE) as f:
            return json.load(f)
    tray_on_table(S, TABLE_YAW, lift=TEND_LIFT)
    bpy.context.view_layer.update()
    # her height: as low as she can be without her body touching the table or the stack
    rig = S["rig"]
    body_o = [o for o in S["lumi_objs"] if o.name in ("body", "thruster", "hatch")]
    pos = Vector((TEND_XY[0], TEND_XY[1], 0.40))
    lumi_set(S, pos, TEND_YAW, pitch=TEND_PITCH, arms=LOW)
    tx = (TRAY_AT[0] - 0.27, TRAY_AT[0] + 0.27, TRAY_AT[1] - 0.19, TRAY_AT[1] + 0.19)
    dz = -9.0
    for o in body_o:
        mw = o.matrix_world
        for v in o.data.vertices:
            p = mw @ v.co
            fl = VS.TABLE_H + 0.03 if math.hypot(p.x, p.y) < 0.57 else -9.0
            if tx[0] < p.x < tx[1] and tx[2] < p.y < tx[3]:
                fl = VS.TABLE_H + TEND_LIFT + 0.10
            dz = max(dz, fl - p.z)
    pos.z += dz + 0.01
    body = (pos, TEND_YAW, TEND_PITCH, (-0.4, 0.0, 0.0))
    top_soil = VS.TABLE_H + TEND_LIFT + 0.079
    keep = (tx[0], tx[1], tx[2], tx[3], top_soil + 0.06)

    def seed_pt(i, h, nud=None):
        seedlings_sway(S, 0.0, nudge={i: nud} if nud else None)
        bpy.context.view_layer.update()
        o = S["seedlings"][i]["o"]
        hgt = max((o.matrix_world @ Vector(c)).z for c in o.bound_box) - o.matrix_world.translation.z
        q = o.matrix_world.to_3x3().normalized()
        return o.matrix_world.translation + q @ Vector((0, 0, hgt * h))

    tgts = {
        "above": seed_pt(TEND_CROOKED, 0.75, TEND_CROOK) + Vector((0.0, -0.035, 0.06)),
        "touch": seed_pt(TEND_CROOKED, 0.75, TEND_CROOK),
        "straight": seed_pt(TEND_CROOKED, 0.75),
        "lifted": seed_pt(TEND_CROOKED, 0.75) + Vector((-0.02, -0.03, 0.07)),
        "soil_above": seed_pt(TEND_CROOKED, 0.0) + Vector((-0.01, -0.035, 0.055)),
        "press": seed_pt(TEND_CROOKED, 0.0) + Vector((-0.01, -0.035, -0.004)),
        "leaf_near": seed_pt(TEND_LEAF, 0.95) + Vector((-0.05, -0.03, 0.03)),
        "leaf_touch": seed_pt(TEND_LEAF, 0.95) + Vector((-0.03, -0.012, 0.0)),
        "steady_l": Vector((TRAY_AT[0] - 0.255, TRAY_AT[1] + 0.06, VS.TABLE_H + TEND_LIFT + 0.08)),
        "rest_r": Vector((TRAY_AT[0] - 0.255, TRAY_AT[1] - 0.17, VS.TABLE_H + TEND_LIFT + 0.085)),     # her claw comes to rest on the tray's corner
    }
    seedlings_sway(S, 0.0)
    starts = [[0.5, 0.0, 0.2, -0.6], [0.7, 0.4, 0.0, -0.9], [0.3, 0.6, 0.1, -1.0], [0.9, 0.2, -0.3, -0.5],
              [0.6, -0.4, 0.3, -1.0], [0.2, 0.2, 0.5, -0.3], [1.0, 0.6, 0.3, -1.2], [0.4, 0.9, -0.2, -0.8]]
    out = {"pos": list(pos), "miss": {}}
    prev = None
    for name in ("above", "touch", "straight", "lifted", "soil_above", "press", "leaf_near", "leaf_touch"):
        best = None
        cands = ([prev[0] + [prev[1]]] if prev else []) + starts
        for st in cands:
            side = "r"
            pz, d = reach(S, side, body, LOW["l"], tgts[name], st, reg=0.004, keep_above=keep if name != "lifted" else None)
            # prefer the pose next to the last one: no flips between keys
            sc = d + (0.02 * sum((pz[0][i] - prev[0][i]) ** 2 for i in range(3)) + 0.02 * (pz[1] - prev[1]) ** 2 if prev else 0.0)
            if best is None or sc < best[2]:
                best = (pz, d, sc)
        out[name] = best[0]
        out["miss"][name] = best[1]
        prev = best[0]
    best = None
    for st in ([0.5, 0.0, -0.2, -0.6], [0.7, -0.4, 0.0, -0.9], [0.3, -0.6, -0.1, -1.0], [0.9, -0.2, 0.3, -0.5]):
        pz, d = reach(S, "l", body, LOW["r"], tgts["steady_l"], st, reg=0.004)
        if best is None or d < best[1]:
            best = (pz, d)
    out["steady_l"] = best[0]
    out["miss"]["steady_l"] = best[1]
    out["ready"] = [[0.30, 0.25, -0.05], -0.75]
    best = None
    for st in ([out["leaf_near"][0] + [out["leaf_near"][1]]] + starts):
        pz, d = reach(S, "r", body, LOW["l"], tgts["rest_r"], st, reg=0.004)
        if best is None or d < best[1]:
            best = (pz, d)
    out["soft_r"] = best[0]
    out["miss"]["rest_r"] = best[1]
    out["soft_l"] = [[0.0, 0.0, -0.34], -0.55]
    out["tgts"] = {k: list(v) for k, v in tgts.items()}
    os.makedirs(os.path.dirname(TEND_CACHE), exist_ok=True)
    import json
    with open(TEND_CACHE, "w") as f:
        json.dump(out, f, indent=1)
    print("[vault] tend keys", {k: round(v, 3) for k, v in out["miss"].items()}, "pos", [round(x, 3) for x in pos], flush=True)
    return out


def _pz(p):
    return {"r": ((p[0][0], p[0][1], p[0][2]), p[1]), "l": LOW["l"]}


def tend_track(K, t):
    """The right claw through its keys, each move eased in and out; holds between."""
    T = TEND_T
    seq = [(T["go"], "ready"), (T["above"], "above"), (T["touch"], "touch"), (T["straight0"], "touch"),
           (T["straight1"], "straight"), (T["off"], "straight"), (T["lifted"], "lifted"), (T["to_soil"], "lifted"),
           (T["soil_above"], "soil_above"), (T["press"], "press"), (T["press_hold"], "press"), (T["soil_up"], "soil_above"),
           (T["to_leaf"], "soil_above"), (T["leaf_near"], "leaf_near"), (T["leaf_touch"], "leaf_touch"),
           (T["leaf_hold"], "leaf_touch"), (T["leaf_off"], "leaf_near"), (99.0, "leaf_near")]
    # the first move starts already under way (the shot opens mid-reach)
    t = max(t, 0.0) + 0.25
    for (ta, a), (tb, b) in zip(seq, seq[1:]):
        if t <= tb:
            k = smoother(seg(t, ta, tb)) if a != b else 0.0
            return pose_mix(_pz(K[a]), _pz(K[b]), k)["r"]
    return _pz(K["leaf_near"])["r"]


def tend_focus(K, t):
    """Where her eyes are: a little ahead of the claw, on the plant it is going to."""
    T = TEND_T
    g = K["tgts"]
    pts = [(0.0, g["touch"]), (T["off"] + 0.2, g["straight"]), (T["to_soil"] - 0.15, g["straight"]), (T["soil_above"] - 0.1, g["press"]),
           (T["soil_up"] + 0.1, g["press"]), (T["leaf_near"] - 0.2, g["leaf_touch"]), (99.0, g["leaf_touch"])]
    for (ta, a), (tb, b) in zip(pts, pts[1:]):
        if t <= tb:
            return vlerp(a, b, smoother(seg(t, ta, tb)))
    return Vector(g["leaf_touch"])


class Shot:
    def __init__(self, S, name):
        self.S = S
        self.name = name
        self.breach = Breach(S) if name in ("breach", "seal") else None
        self.streaks = Streaks(S) if name == "omen" else None
        if name in ("breach", "seal"):
            self.breach.show(True)
        self.tray_tab = None
        if name == "seal":
            clear_bay(S)
            self.gust = Gust(S)
            # a red alarm beacon in the bay's mouth (per-frame pass only: it lights the bay, pod and shaft)
            d = bpy.data.lights.new("BayAlarm", 'POINT')
            d.color = (1.0, 0.10, 0.06)
            d.energy = 0.0
            d.shadow_soft_size = 0.15
            lo = VS.link(bpy.data.objects.new("BayAlarm", d))
            lo.location = (VS.POD_AT.x - 1.2, S["bay_front"] - 0.25, 2.45)
            self.bay_alarm = lo
        if name == "tend":
            tend_stack(S)

    def apply(self, f):
        t = f / FPS
        par = getattr(self, "s_" + self.name)(t)
        VS.set_feather(1.0, *par["feather"])
        bpy.context.view_layer.update()
        return par

    # 02 --------------------------------------------------------------------------------------
    def s_window(self, t):
        S = self.S
        room_power(S, 1.0)
        alarm(S, 0.0)
        plants_wind(S, t, 0.0)
        tray_on_table(S, TABLE_YAW)
        seedlings_sway(S, t)
        dur = 6.5
        bob = 0.012 * math.sin(t * 1.1)
        pos = Vector((-0.1, 4.42, 0.30 + bob))
        yaw0 = -0.42
        droop_at, turn_at = 3.2, 4.7
        # at the glass: her left claw up against it, looking down at the planet
        out = Vector((22.0, 40.0, -7.0))
        down = Vector((7.0, 12.0, -7.5))
        hd = head_to(S, pos, yaw0, pos + out)
        hdd = head_to(S, pos, yaw0, pos + down)
        k = smoother(seg(t, droop_at, droop_at + 1.1))
        head = hmix(hd, hdd, k)
        touch = {"r": ((1.2, -0.05, 0.22), 0.3), "l": LOW["l"]}
        arms = pose_mix(touch, LOW, smoother(seg(t, droop_at + 0.1, droop_at + 1.3)))
        yaw = yaw0
        kt = smoother(seg(t, turn_at, turn_at + 1.45))
        if kt > 0:
            # round to the tray, where there is something to do
            yaw = yaw0 + (math.pi * 0.985 - yaw0) * (kt + 0.035 * math.sin(kt * math.pi) * (1 - kt))
            pos = pos + Vector((0.1, -0.75, 0)) * smooth(seg(t, turn_at + 0.3, dur + 0.6))
            head = hmix(head, (0.02, 0.0, 0.0), smooth(seg(kt, 0.25, 0.9)))
            # the head leads the body round
            head = (head[0], head[1] + 0.45 * math.sin(kt * math.pi), head[2])
            arms = pose_mix(arms, REST, smooth(seg(kt, 0.3, 1.0)))
        lumi_set(S, pos, yaw, pitch=-0.03 * k * (1 - kt), head=head, arms=arms)
        u = smoother(t / dur)
        hx, hy, hr = hand2(t, 0.15)
        return {"move": (lerp(1.035, 1.10, u), lerp(-9, 6, u) + hx, lerp(-5, 7, u) + hy, hr), "w": {"all": 1.0}, "feather": (pos.x, pos.y, 0.62)}

    # 04 --------------------------------------------------------------------------------------
    def s_tend(self, t):
        """Careful work, seen from the side: the body hardly moves (a slow hover drift, one lean held);
        the right claw does three things once each, with a pause between: it straightens a crooked
        seedling, presses the soil beside it, touches a leaf. The left claw steadies the tray's rim.
        Then she straightens and looks out through the glass at the planet (over WREN's
        "And you have kept the last plants alive", from 4.15 s)."""
        S = self.S
        K = self.tend_keys()
        room_power(S, 1.0)
        alarm(S, 0.0)
        plants_wind(S, t, 0.0)
        tray_on_table(S, TABLE_YAW, lift=TEND_LIFT)
        T = TEND_T
        # the body: one held lean, a hover drift too slow and small to read as a rhythm
        up = smoother(seg(t, T["look"], T["look"] + 1.6))
        drift = Vector((0.004 * math.sin(t * 0.55 + 0.4), 0.003 * math.sin(t * 0.42 + 1.1), 0.005 * math.sin(t * 0.7)))
        pos = Vector(K["pos"]) + drift + Vector((-0.02, 0.0, 0.015)) * up
        yaw = TEND_YAW + 0.006 * math.sin(t * 0.37) + TEND_TURN * up
        pitch = TEND_PITCH * (1.0 - up) + 0.03 * up
        # the right claw: key poses, eased one to the next
        right = tend_track(K, t)
        right = pose_mix({"r": right, "l": LOW["l"]}, {"r": tuple(K["soft_r"]), "l": LOW["l"]}, smoother(seg(t, T["look"] + 0.1, T["look"] + 1.3)))["r"]
        left = pose_mix({"l": tuple(K["steady_l"]), "r": LOW["r"]}, {"l": tuple(K["soft_l"]), "r": LOW["r"]}, smoother(seg(t, T["look"] + 0.35, T["look"] + 1.5)))["l"]
        # the head: on the claw's work, then up and round to the glass
        foc = tend_focus(K, t)
        hd = head_to(S, pos, yaw, foc, lim=(TEND_HEAD_DOWN, 1.1))
        hd = (hd[0], hd[1], 0.0)
        insp = math.sin(math.pi * seg(t, T["pause1"], T["pause1"] + 0.55))
        hd = (hd[0], hd[1], 0.07 * insp)                 # a small tilt of the head: is it straight now?
        out = head_to(S, pos, yaw, TEND_PLANET_LOOK, lim=(0.5, 1.1))
        hk = smoother(seg(t, T["look"] - 0.1, T["look"] + 1.25))
        head = hmix(hd, out, hk)
        lumi_set(S, pos, yaw, pitch=pitch, head=head, arms={"r": right, "l": left})
        ge = smoother(seg(t, T["look"] - 0.2, T["look"] + 0.05))      # the eyes go up first, the head follows
        lumi_gaze(S, lerp(TEND_GAZE_WORK[0], TEND_GAZE_OUT[0], ge), lerp(TEND_GAZE_WORK[1], TEND_GAZE_OUT[1], ge))
        seedlings_sway(S, t, nudge=tend_nudges(t))
        u = smoother(t / 8.2)
        hx, hy, hr = hand2(t, 0.08)
        return {"move": (lerp(1.03, 1.085, u), lerp(-6, 4, u) + hx, lerp(4, -3, u) + hy, hr), "w": {"all": 1.0}, "feather": (pos.x, pos.y, 0.3)}

    def tend_keys(self):
        if getattr(self, "_tk", None) is None:
            self._tk = tend_solve(self.S)
        return self._tk

    # 05 --------------------------------------------------------------------------------------
    def s_omen(self, t):
        S = self.S
        alarm(S, 0.0)
        plants_wind(S, t, 0.0)
        tray_on_table(S, TABLE_YAW)
        seedlings_sway(S, t)
        dur = 5.5
        first = 0.5
        sw = t - first
        A, B = OMEN_A, OMEN_B
        u1 = sw / 1.5
        p = self.streaks.place(0, A, B, u1, 26.0)
        flash = math.exp(-((sw - 0.62) / 0.34) ** 2) if sw > -1 else 0.0
        sl = S["streak_light"]
        sl.location = A.lerp(B, clamp(u1)) * 0.16 + Vector((0, 3.0, 1.0))
        sl.data.energy = 26000.0 * flash
        # three more, far off, at 3.0 s
        for i in range(3):
            a = Vector((-80 + i * 22, 75 - i * 9, 70 - i * 6)) * 2.2
            b = Vector((70 + i * 20, 50 + i * 6, 14 + i * 5)) * 2.2
            ui = (t - 2.6 - 0.62 * i) / (1.25 + 0.2 * i)
            self.streaks.place(1 + i, a, b, ui, 44.0)
        late = sum(math.exp(-((t - (3.2 + 0.62 * i)) / 0.3) ** 2) for i in range(3))
        room_power(S, 1.0 - 0.10 * flash - 0.05 * smooth(seg(t, 3.2, 4.2)))
        S["planet_shine"][0].data.energy = S["planet_shine"][1] * (1.0 + 0.5 * flash + 0.14 * late)
        # Lumi: at the tray; the light crosses the room; a start, then head and body round to the glass
        pos = TABLE_SPOT + Vector((0, 0, 0.012 * math.sin(t * 1.1)))
        tray_c = Vector((TRAY_AT[0], TRAY_AT[1], VS.TABLE_H + 0.12))
        hd0 = head_to(S, pos, TABLE_YAW, tray_c)
        react = 0.22
        k = seg(sw, react, react + 1.3)
        ky = smoother(seg(sw, react + 0.12, react + 1.25))
        yaw_glass = yaw_to(pos, Vector((4.6, 3.2, 0)))        # three-quarters from the camera: her ear and cheek stay in view
        yaw = ang_lerp(TABLE_YAW, yaw_glass + math.tau, ky + 0.03 * math.sin(ky * math.pi) * (1 - ky)) if sw > react else TABLE_YAW
        # eyes follow the light across the glass, then stay on the sky
        tgt = vlerp((-4.0, 6.0, 5.5), (5.5, 4.0, 4.2), smooth(seg(sw, react, 1.6)))
        tgt = vlerp(tgt, (4.0, 6.0, 6.0), smooth(seg(t, 2.7, 3.4)))        # up again, to the ones that follow
        hd1 = head_to(S, pos, yaw, tgt, lim=(0.55, 1.2))
        kh = smoother(seg(sw, react, react + 0.55))
        head = hmix(hd0, hd1, kh)
        jolt = math.exp(-max(sw - react, 0) * 5.0) * math.sin(max(sw - react, 0) * 22.0) if sw > react else 0.0
        pos = pos + Vector((0, 0, 0.03 * abs(jolt)))
        # she backs a little from the glass as more come
        back = smooth(seg(t, 3.0, 5.3))
        pos = pos + Vector((-0.12, -0.26, 0)) * back
        arms = pose_mix(LOW, PRE_HOLD, 0.45 * smooth(seg(sw, react, react + 0.35)) * (1 - 0.6 * smooth(seg(sw, 1.4, 2.6))))
        lumi_set(S, pos, yaw, pitch=0.05 * jolt + 0.13 * kh, roll=0.0, head=head, arms=arms)
        u = smoother(t / dur)
        hx, hy, hr = hand2(t, 0.25)
        return {"move": (lerp(1.035, 1.09, u), lerp(-8, 10, u) + hx, lerp(7, -7, u) + hy, hr), "w": {"all": 1.0 - 0.10 * flash - 0.05 * smooth(seg(t, 3.2, 4.2)), "streak_a": flash * (1 - smooth(seg(u1, 0.25, 0.62))), "streak_b": flash * smooth(seg(u1, 0.25, 0.62))},
                "feather": (pos.x, pos.y, 1.2), "shine": 0.5 * flash + 0.14 * late}

    # 08 --------------------------------------------------------------------------------------
    def path(self, k):
        """From the table round it to the pod's ramp (the game's _vault_path), never through the table."""
        a = TABLE_SPOT.copy()
        c = Vector((-2.3, -0.6, 0.38))
        b = Vector((-0.12, -1.55, 0.47))
        return a.lerp(c, k).lerp(c.lerp(b, k), k)

    def s_breach(self, t):
        S = self.S
        br = self.breach
        w = br.wind(t)
        br.apply(t)
        room_power(S, brownout(t), bay=0.9)
        alarm(S, alarm_pulse(t + 0.5))
        plants_wind(S, t, w, calm=0.0)
        H = VS.hole_point()
        pull = Vector((H.x, H.y, 0)).normalized()
        grab, go, go_dur = 1.8, 2.5, 2.9
        k = smoother(seg(t, go, go + go_dur))
        pos = self.path(k)
        drag = 0.14 * math.exp(-max(t - 0.0, 0) * 1.4) + 0.03 * math.sin(t * 11.0) * (1 - k)
        pos = pos + pull * drag
        tray_c = Vector((TRAY_AT[0], TRAY_AT[1], VS.TABLE_H + 0.1))
        yaw = TABLE_YAW
        pitch = 0.0
        if t < 1.0:
            j = math.exp(-t * 3.5) * math.sin(t * 16.0)
            pos = pos + Vector((0, 0, abs(j) * 0.05))
            pitch = j * 0.14
        hd_tray = head_to(S, pos, yaw, tray_c)
        hd_hole = head_to(S, pos, yaw, H, lim=(0.6, 1.25))
        # the hole, then the tray: she will not leave them
        kh = smoother(seg(t, 0.12, 0.5)) * (1 - smoother(seg(t, 1.25, 1.7)))
        head = hmix(hd_tray, hd_hole, kh)
        # arms: thrown up at the blast, then down round the tray
        fl = smooth(seg(t, 0.05, 0.3)) * (1 - smooth(seg(t, 0.9, 1.6)))
        arms = pose_mix(LOW, PRE_HOLD, fl)
        kg = back_out(seg(t, grab - 0.35, grab + 0.25), 1.0)
        arms = pose_mix(arms, HOLD, kg)
        lift = smoother(seg(t, grab + 0.1, grab + 0.6))
        if t >= go:
            ahead = self.path(min(k + 0.06, 1.0)) - self.path(max(k - 0.02, 0.0))
            yaw_path = math.atan2(-ahead.x, ahead.y)
            turn = smoother(seg(t, go - 0.05, go + 0.75))
            yaw = ang_lerp(TABLE_YAW, yaw_path, turn)
            # head down into the wind; level again as she reaches the ramp
            pitch = lerp(0.08, -0.22, ease_out(seg(t, go, go + 0.4))) * (1 - smoother(seg(k, 0.82, 1.0)))
            head = hmix(head, (0.10, 0.0, 0.0), smooth(seg(t, go, go + 0.5)))
        elif t > go - 0.5:
            pitch = 0.08 * smoother(seg(t, go - 0.5, go))      # a lean back before the dash
        roll = 0.045 * math.sin(t * 9.0) * (1 - k * 0.5)
        # lean into the turn
        roll += -0.10 * math.sin(math.pi * seg(k, 0.15, 0.85)) if t >= go else 0.0
        lumi_set(S, pos, yaw, pitch=pitch, roll=roll, head=head, arms=arms)
        tab = Matrix.Translation((TRAY_AT[0], TRAY_AT[1], VS.TABLE_H)) @ Matrix.Rotation(TABLE_YAW, 4, 'Z')
        # the tray: sliding a little toward the hole before she has it
        slide = 0.05 * smooth(seg(t, 1.05, 1.7))
        tab = Matrix.Translation(pull * slide) @ tab
        if t < grab:
            S["tray"].matrix_world = tab
        else:
            tray_in_hands(S, lift, tab, tilt=0.0)
        seedlings_sway(S, t, wind=w * 0.8 * (1 - 0.5 * lift), pull=pull)
        tr = 0.9 * math.exp(-max(t - 0.05, 0) * 2.4) + 0.45 * math.exp(-((t - br.T_GIVE - 0.1) / 0.25) ** 2) + 0.10
        u = smoother(t / 5.6)
        # the frame drifts after her with a little lag
        kl = smoother(seg(t - 0.3, go, go + go_dur))
        return {"move": (lerp(1.04, 1.13, u), lerp(-16, 26, kl) + 9.0 * tr * wob(t, 1.0, 9.0), lerp(-10, 8, kl) + 9.0 * tr * wob(t, 2.0, 8.0), 0.006 * tr * wob(t, 3.0, 7.0)),
                "w": {"const": 1.0, "warm": brownout(t), "red": alarm_pulse(t + 0.5)}, "feather": (pos.x, pos.y, 0.02)}

    # 09 --------------------------------------------------------------------------------------
    # Polish (11 Dec): the owner saw "a weird pause" here: the hatch shut at ~2.5 s and the closed pod
    # then stood still until ~3.8 s. Now she is in fast (she is fleeing), the hatch bangs shut at
    # ~2.05 s and the lift lets go with it (a clunk, then it sinks at once and faster and faster);
    # the pod is down the shaft by ~4.5 s. The alarm's
    # red is stronger in this view, the bay's amber strips blink as the lift runs, and a gust of
    # leaves crosses the bay's mouth toward the hole, so the empty well at the end is not calm.
    SEAL_T = {"in": 0.80, "turn0": 0.30, "turn1": 1.05, "seal": 1.40, "seal_dur": 0.75, "drop": 2.08, "drop_dur": 3.0}

    def warm_seal(self, t):
        return brownout(5.6 + t) * (1 - 0.35 * smooth(seg(t, 1.6, 5.0)))

    def s_seal(self, t):
        S = self.S
        br = self.breach
        T0 = 5.6
        tb = T0 + t
        Q = self.SEAL_T
        air = 1.0 - 0.35 * smooth(seg(t, 0.5, 5.5))        # the room is emptying
        br.apply(tb, wind_scale=air)
        self.gust_apply(t)
        room_power(S, self.warm_seal(t), bay=0.9)
        alarm(S, alarm_pulse(tb + 0.5))
        self.bay_alarm.data.energy = SEAL_BAY_RED * alarm_pulse(tb + 0.5)
        plants_wind(S, tb, air, calm=0.0)
        H = VS.hole_point()
        pull = Vector((H.x, H.y, 0)).normalized()
        seal_at, drop_at = Q["seal"], Q["drop"]
        shut_t = seal_at + Q["seal_dur"]
        # the pod: the hatch swings up fast and bangs shut (a small bounce), the lift lets go at once
        hk = seg(t, seal_at, shut_t)
        shut = smooth(hk) ** 1.5
        bounce = 0.02 * math.exp(-max(t - shut_t, 0) * 10.0) * math.sin(max(t - shut_t, 0) * 34.0) if t > shut_t else 0.0
        VS.POD.set_hatch(S["pod"], clamp(1.0 - shut + abs(bounce)))
        dk = seg(t, drop_at, drop_at + Q["drop_dur"])
        # a clunk as the clamps let go (4 cm at once), then it goes down faster and faster
        clunk = 0.04 * ease_out(seg(t, drop_at, drop_at + 0.12))
        drop = clunk + 3.5 * (0.35 * dk + 0.65 * dk ** 2) if dk > 0 else clunk       # moving at once, then faster
        jolt = 0.012 * math.exp(-max(t - drop_at - 0.12, 0) * 8.0) * math.sin(max(t - drop_at - 0.12, 0) * 30.0) if t > drop_at + 0.12 else 0.0
        S["lift"].location = VS.POD_AT + Vector((0, 0, -drop + jolt))
        run = seg(t, drop_at - 0.05, drop_at + 0.1)
        blink = 0.5 + 0.5 * math.cos(math.tau * 2.2 * max(t - drop_at, 0.0))
        VS.set_emit(S["M"]["amber2"], lerp(1.5, 8.0, smooth(seg(dk, 0.05, 0.6))) * (1.0 - 0.45 * run * (1 - blink)))     # the shaft's strips come up as it goes down
        VS.set_emit(S["M"]["amber"], 3.0 * (1.0 + run * (1.1 * blink - 0.25)))                                   # the posts' strips blink while the lift runs
        bpy.context.view_layer.update()
        # Lumi: up the ramp and in, fast, round to face the room she is leaving
        a = self.path(1.0)
        seat = Vector((0.0, -3.80, 0.46))
        k2 = ease_out(seg(t, 0.0, Q["in"]))
        pos = a.lerp(seat, k2)
        pos.z = lerp(a.z, seat.z, smooth(seg(t, 0.0, 0.5))) + 0.012 * math.sin(tb * 9.0) * (1 - k2)
        yaw0 = yaw_to(a, seat)
        ky = smoother(seg(t, Q["turn0"], Q["turn1"]))
        yaw = ang_lerp(yaw0, 0.0, ky + 0.06 * math.sin(math.pi * ky) * (1 - ky))
        pos = pos + Vector((0, 0, -drop + jolt))
        look_room = Vector((0.0, 0.2, 0.9))
        head = hmix((0.06, 0.0, 0.0), head_to(S, pos, yaw, look_room), smooth(seg(t, Q["turn1"] - 0.3, Q["turn1"] + 0.2)))
        head = (head[0], head[1] + 0.35 * math.sin(ky * math.pi), 0.0)
        lumi_set(S, pos, yaw, pitch=-0.12 * (1 - k2), roll=0.02 * math.sin(tb * 9.0) * (1 - k2), head=head, arms=HOLD)
        tray_in_hands(S, 1.0)
        seedlings_sway(S, tb, wind=0.4 * air * (1 - smooth(seg(t, 0.3, 1.0))), pull=pull)
        tr = 0.12 + 0.45 * math.exp(-((t - shut_t) / 0.10) ** 2) + 0.4 * math.exp(-max(t - drop_at, 0) * 3.0) * (1 if t > drop_at else 0)
        u = smoother(t / 5.5)
        follow = smoother(seg(t, drop_at + 0.2, drop_at + 2.6))          # it follows the pod down a little, late
        red = alarm_pulse(tb + 0.5) * SEAL_RED
        return {"move": (lerp(1.04, 1.12, u), lerp(10, -8, u) + 9.0 * tr * wob(tb, 1.0, 9.0), lerp(-12, -4, u) + 26 * follow + 9.0 * tr * wob(tb, 2.0, 8.0), 0.006 * tr * wob(tb, 3.0, 7.0)),
                "w": {"const": 1.0, "warm": self.warm_seal(t), "red": red}, "feather": (0.0, -3.6, 7.0)}

    def gust_apply(self, t):
        self.gust.apply(t)


SEAL_BAY_RED = 90.0     # W, the bay's own red beacon at the top of its mouth
SEAL_RED = 2.2          # the alarm's red plate, stronger in the seal shot (it hardly showed toward the bay)


class Gust:
    """A few leaves torn off the beds, blown across the bay's mouth toward the hole (seal shot): each
    on its own curving path, tumbling, there for about a second. Analytic, so any frame stands alone."""

    def __init__(self, S, n=22, seed=31):
        self.S = S
        rng = np.random.default_rng(seed)
        self.n = n
        me = bpy.data.meshes.new("Gust")
        me.from_pydata([(0, 0, 0)] * (n * 4), [], [(4 * k, 4 * k + 1, 4 * k + 2, 4 * k + 3) for k in range(n)])
        cols = ("#3d5a2a", "#4d6a30", "#5c7a3a", "#6a6238", "#7a6a3a")
        for k, c in enumerate(cols):
            me.materials.append(VS.m_plain("v_gust%d" % k, VS.srgb(c), 0.5))
        for pl in me.polygons:
            pl.material_index = int(rng.integers(0, len(cols)))
        o = VS.link(bpy.data.objects.new("Gust", me))
        o.visible_shadow = False
        self.o = o
        H = VS.hole_point()
        self.H = np.array(tuple(H), np.float32)
        # starts: low over the beds left of the bay and in the bay's mouth
        self.p0 = np.stack([rng.uniform(-2.4, 0.4, n), rng.uniform(-2.7, -1.3, n), rng.uniform(0.15, 1.3, n)], 1).astype(np.float32)
        self.t0 = (np.sort(rng.uniform(-0.6, 5.2, n)) + rng.uniform(-0.1, 0.1, n)).astype(np.float32)
        self.speed = rng.uniform(2.2, 3.6, n).astype(np.float32)
        self.seed = rng.uniform(0, 6.28, (n, 3)).astype(np.float32)
        self.size = (np.array((0.05, 0.022), np.float32) * rng.uniform(0.8, 1.5, (n, 1))).astype(np.float32)
        self.spin = rng.uniform(5, 14, n).astype(np.float32)

    def apply(self, t):
        n = self.n
        age = (t - self.t0).astype(np.float32)
        live = (age > 0) & (age < 1.6)
        d = self.H[None, :] - self.p0
        d /= np.linalg.norm(d, axis=1)[:, None]
        # picks up speed, lifts, wavers
        s = self.speed * (age * 0.6 + 0.4 * age * age)
        p = self.p0 + d * s[:, None]
        p[:, 2] += 0.25 * age * age
        sw = np.stack([np.sin(age * 5.0 + self.seed[:, 0]), np.sin(age * 4.3 + self.seed[:, 1]), np.sin(age * 6.1 + self.seed[:, 2])], 1)
        p += sw * 0.12 * np.minimum(age, 1.0)[:, None]
        v = d * (self.speed * (0.6 + 0.8 * age))[:, None]
        a1 = self.spin * age + self.seed[:, 0]
        a2 = self.spin * 0.6 * age + self.seed[:, 1]
        e1 = np.stack([np.cos(a1) * np.cos(a2), np.sin(a1) * np.cos(a2), np.sin(a2)], 1)
        up = np.stack([-np.sin(a1), np.cos(a1), np.zeros(n)], 1)
        e2 = np.cross(e1, up)
        fade = (np.clip(age / 0.15, 0, 1) * np.clip((1.6 - age) / 0.2, 0, 1) * live).astype(np.float32)
        A = e1 * (self.size[:, 0:1] * fade[:, None]) + v * (0.5 / FPS) * (fade[:, None] > 0)
        B = e2 * (self.size[:, 1:2] * fade[:, None])
        p = np.where(live[:, None], p, np.array((0.0, 0.0, -50.0), np.float32))
        q = np.stack([p - A, p - B, p + A, p + B], 1).reshape(-1, 3)
        self.o.data.vertices.foreach_set("co", q.astype(np.float32).ravel())
        self.o.data.update()


# ------------------------------------------------------------------------------- layers
# A frame is: OUT plate (planet and stars, one still per shot) under ROOM plates (the static room
# from the shot's fixed camera, one per light group so lamps, alarm and streak can be mixed per
# frame) under the per-frame FG pass (Lumi and whatever moves; everything static is a holdout).
# The camera's move is done in 2D on the layers (the room pushes in more than the planet does).
SPEC = {
    "window": {"ov": 1.10, "cam": (G(1.13, 1.43, -0.95), G(-0.16, 0.98, -5.0), 45.0), "dof": None, "plates": ("all",), "pose_f": 0},
    "tend": {"ov": 1.10, "cam": (Vector((0.95, -1.10, 0.88)), Vector((-0.38, 0.22, 0.90)), 32.0), "dof": 6.0, "focus": (-0.26, 0.18, 0.78), "out_blur": 1.5, "plates": ("all",), "pose_f": 0, "lift": 0.0045},
    "omen": {"ov": 1.10, "cam": (G(-1.5, 0.64, 1.68), G(0.62, 1.85, -3.0), 52.0), "dof": None, "plates": ("all", "streak_a", "streak_b"), "pose_f": 0},
    "breach": {"ov": 1.15, "cam": (Vector((-1.15, -2.55, 1.40)), Vector((0.67, 1.0, 1.15)), 50.0), "dof": None, "plates": ("const", "warm", "red"), "pose_f": 0, "plate_wind": 0.6, "lift": 0.005, "fg_spp": 8},
    "seal": {"ov": 1.15, "cam": (Vector((1.5, 0.3, 1.45)), Vector((0.0, -3.6, 1.0)), 40.0), "dof": None, "plates": ("const", "warm", "red"), "pose_f": 0, "plate_wind": 0.8, "lift": 0.005, "fg_spp": 8},
}
OUT_W, OUT_H = 960, 540


def live_objs(S, shot):
    name = shot.name
    live = list(S["lumi_objs"])
    if name in ("breach", "seal"):
        live += S["tray_objs"]
    if name == "tend":
        live += [S["seedlings"][k]["o"] for k in (TEND_CROOKED, TEND_LEAF)]
    if name == "breach":
        live.append(S["table"])
    if name == "omen":
        live += shot.streaks.objs
    if name in ("breach", "seal"):
        b = shot.breach
        live += [b.shards, b.cracks, b.leaves["o"], b.dust["o"]] + S["pendant_objs"]
        live += shot.hero_plants()
    if name == "seal":
        live += S["pod_objs"] + [S["hood"], S["shaft"], S["shaft_strips"], S["bay_strips"], shot.gust.o]
    return live


def hero_plants(self):
    """The plants that bend in the wind per frame (the rest are in the plate): those in view near the hole."""
    cam = self.S["cam"].matrix_world.translation
    return []


Shot.hero_plants = hero_plants


def lights_state(S, pname):
    """Light groups for the room plates."""
    const = 1.0 if pname in ("all", "const") else 0.0
    warm = 1.0 if pname in ("all", "warm") else 0.0
    red = 1.0 if pname == "red" else 0.0
    streak = 1.0 if pname.startswith("streak") else 0.0
    room_power(S, warm, bay=(0.9 if pname == "const" else (1.0 if pname == "all" else 0.0)))
    alarm(S, red)
    S["planet_shine"][0].data.energy = S["planet_shine"][1] * const
    S["cool_fill"][0].data.energy = S["cool_fill"][1] * const
    VS.set_emit(S["M"]["amber"], 3.0 * const)
    VS.set_emit(S["M"]["amber2"], 1.5 * const)
    for v in VS.VEIL:
        v.inputs[1].default_value = 0.004 * const
    sl = S["streak_light"]
    if streak:
        A, B = OMEN_A, OMEN_B
        sl.location = A.lerp(B, 0.25 if pname == "streak_a" else 0.62) * 0.16 + Vector((0, 3.0, 1.0))
    sl.data.energy = 26000.0 * streak
    S["lumi_hover"].data.energy = 0.0


def lights_live(S):
    """What lights_state turned off for a plate, back on for the per-frame pass."""
    S["planet_shine"][0].data.energy = S["planet_shine"][1]
    S["cool_fill"][0].data.energy = S["cool_fill"][1]
    VS.set_emit(S["M"]["amber"], 3.0)
    VS.set_emit(S["M"]["amber2"], 1.5)
    S["streak_light"].data.energy = 0.0
    S["lumi_hover"].data.energy = 1.6
    for v in VS.VEIL:
        v.inputs[1].default_value = 0.004


def mode(S, shot, kind):
    sc = bpy.context.scene
    meshes = [o for o in bpy.data.objects if o.type == 'MESH']
    live = set(live_objs(S, shot))
    outside = set(S["outside"])
    never = {S["pane"]} if shot.name in ("breach", "seal") else set()
    feathered = {o for o in meshes if any(sl.material and sl.material.name in ("v_deck", "v_deck2") for sl in o.material_slots)}
    for o in meshes:
        o.is_holdout = False
        if kind == "plate":
            o.hide_render = o in live or o in outside or o in never
        elif kind == "out":
            o.hide_render = o not in outside
        else:
            o.hide_render = o in never
            o.is_holdout = (o not in live) and (o not in feathered)
    S["glass"].visible_camera = kind != "fg"
    if "pane" in S:
        S["pane"].visible_camera = kind != "fg"
    VS.set_cheap(kind == "fg", live)
    sc.render.film_transparent = kind != "out"
    VS.set_feather(1.0 if kind == "fg" else 0.0)
    sc.cycles.use_denoising = kind != "out"
    im = sc.render.image_settings
    im.file_format = 'OPEN_EXR'
    im.color_mode = 'RGBA'
    im.color_depth = '16'
    im.exr_codec = 'ZIP'


def set_border(S, shot, par):
    """Render only the part of the frame the live things are in (plus the floor patch round Lumi)."""
    from bpy_extras.object_utils import world_to_camera_view
    sc = bpy.context.scene
    cam = S["cam"]
    pts = []
    for o in live_objs(S, shot):
        if o.hide_render:
            continue
        mw = o.matrix_world
        pts += [mw @ Vector(c) for c in o.bound_box]
    fx, fy, fr = par["feather"]
    for k in range(12):
        a = math.tau * k / 12
        pts.append(Vector((fx + math.cos(a) * fr, fy + math.sin(a) * fr, 0.0)))
    xs, ys = [], []
    behind = False
    for p in pts:
        v = world_to_camera_view(sc, cam, p)
        if v.z <= 0.05:
            behind = True
            continue
        xs.append(v.x)
        ys.append(v.y)
    if behind or not xs:
        x0, x1, y0, y1 = 0.0, 1.0, 0.0, 1.0
    else:
        m = 0.025
        x0, x1, y0, y1 = max(0.0, min(xs) - m), min(1.0, max(xs) + m), max(0.0, min(ys) - m), min(1.0, max(ys) + m)
    if x1 - x0 < 0.02 or y1 - y0 < 0.02:
        x0, x1, y0, y1 = 0.0, 0.05, 0.0, 0.05
    sc.render.use_border = True
    sc.render.use_crop_to_border = False
    sc.render.border_min_x, sc.render.border_max_x = x0, x1
    sc.render.border_min_y, sc.render.border_max_y = y0, y1
    return (x1 - x0) * (y1 - y0)


def render_to(path, spp, adaptive=None):
    sc = bpy.context.scene
    sc.cycles.samples = spp
    sc.cycles.use_adaptive_sampling = adaptive is not None
    if adaptive:
        sc.cycles.adaptive_threshold = adaptive[0]
        sc.cycles.adaptive_min_samples = adaptive[1]
    tmp = path[:-4] + ".tmp.exr"
    sc.render.filepath = tmp
    bpy.ops.render.render(write_still=True)
    os.replace(tmp, path)


def load_exr(path):
    img = bpy.data.images.load(path, check_existing=False)
    w, h = img.size
    a = np.empty(w * h * 4, np.float32)
    img.pixels.foreach_get(a)
    bpy.data.images.remove(img)
    return a.reshape(h, w, 4)[::-1].copy()


def valid_exr(path):
    return os.path.exists(path) and os.path.getsize(path) > 4000


def warp(arr, z, dx, dy, rot, s=1.0):
    """The 2D camera: zoom z (1 = the whole plate), shift (plate pixels at scale 1), roll."""
    from PIL import Image
    H, W = arr.shape[:2]
    ow, oh = int(round(OUT_W * s)), int(round(OUT_H * s))
    a = (W / ow) / z
    c, sn = math.cos(rot), math.sin(rot)
    k = W / (OUT_W * 1.1)
    mx = max(0.0, W / 2 - a * (abs(c) * ow / 2 + abs(sn) * oh / 2) - 1.0)
    my = max(0.0, H / 2 - a * (abs(sn) * ow / 2 + abs(c) * oh / 2) - 1.0)
    cx, cy = W / 2 + clamp(dx * k, -mx, mx), H / 2 + clamp(dy * k, -my, my)
    cox, coy = ow / 2, oh / 2
    coef = (a * c, -a * sn, cx - a * (c * cox - sn * coy), a * sn, a * c, cy - a * (sn * cox + c * coy))
    out = np.empty((oh, ow, arr.shape[2]), np.float32)
    for k in range(arr.shape[2]):
        out[..., k] = np.asarray(Image.fromarray(arr[..., k], 'F').transform((ow, oh), Image.AFFINE, coef, resample=Image.BICUBIC))
    return out


def gblur(a, sigma):
    p = int(sigma * 3) + 1
    a = np.pad(a, ((p, p), (p, p), (0, 0)), mode='edge')
    fy = np.fft.fftfreq(a.shape[0])[:, None]
    fx = np.fft.rfftfreq(a.shape[1])[None, :]
    g = np.exp(-2 * (math.pi * sigma) ** 2 * (fx * fx + fy * fy))[..., None]
    return np.fft.irfft2(np.fft.rfft2(a, axes=(0, 1)) * g, s=a.shape[:2], axes=(0, 1))[p:-p, p:-p].astype(np.float32)


_agx = {}


def agx_save(rgb, path, look='AgX - Medium High Contrast'):
    """Scene-linear float (H, W, 3) -> PNG through Blender's own AgX view (what a Cycles render gets)."""
    h, w = rgb.shape[:2]
    if "scene" not in _agx:
        s = bpy.data.scenes.new("agx")
        s.view_settings.view_transform = 'AgX'
        s.view_settings.look = look
        s.render.image_settings.file_format = 'PNG'
        s.render.image_settings.color_mode = 'RGB'
        s.render.image_settings.color_depth = '8'
        s.render.image_settings.compression = 20
        _agx["scene"] = s
    if (w, h) not in _agx:
        _agx[(w, h)] = bpy.data.images.new("agx_%dx%d" % (w, h), w, h, float_buffer=True, alpha=False)
    im = _agx[(w, h)]
    px = np.ones((h, w, 4), np.float32)
    px[..., :3] = rgb[::-1]
    im.pixels.foreach_set(px.ravel())
    tmp = path + ".tmp.png"
    im.save_render(tmp, scene=_agx["scene"])
    os.replace(tmp, path)


class Comp:
    def __init__(self, name, pdir):
        self.name = name
        self.pdir = pdir
        self.cache = {}

    def plate(self, k):
        if k not in self.cache:
            self.cache[k] = load_exr(os.path.join(self.pdir, k + ".exr"))
        return self.cache[k]

    def frame(self, par, fg_path, out_png):
        w = par["w"]
        room = None
        for k, wk in w.items():
            p = self.plate(k)
            room = p[..., :3] * wk if room is None else room + p[..., :3] * wk
        alpha = self.plate(next(iter(w)))[..., 3:4]
        fg = load_exr(fg_path)
        fa = fg[..., 3:4]
        rgb = fg[..., :3] + room * (1 - fa)
        a = fa + alpha * (1 - fa)
        z, dx, dy, rot = par["move"]
        lay = warp(np.concatenate([rgb, a], 2), z, dx, dy, rot)
        zo = 1.0 + 0.18 * (z - 1.0)
        out = warp(self.plate("out")[..., :3], zo, dx * 0.9, dy * 0.9, rot)
        if SPEC[self.name].get("out_blur"):
            out = gblur(out, SPEC[self.name]["out_blur"])
        la = np.clip(lay[..., 3:4], 0, 1)
        img = np.maximum(lay[..., :3], 0) + np.maximum(out, 0) * (1 - la) * np.array((0.94, 0.965, 0.975), np.float32) * (1.0 + par.get("shine", 0.0) * 0.0)
        # a little glow round the lamps, a soft vignette
        lum = img.mean(2, keepdims=True)
        hot = img * np.clip((lum - 1.6) / 3.0, 0, 1)
        img = img + gblur(hot[::2, ::2], 5.0).repeat(2, 0).repeat(2, 1)[:img.shape[0], :img.shape[1]] * 0.5
        yy, xx = np.mgrid[0:img.shape[0], 0:img.shape[1]].astype(np.float32)
        r2 = ((xx / img.shape[1] - 0.5) ** 2 + (yy / img.shape[0] - 0.5) ** 2 * 0.6)
        img = img * (1.0 - 0.55 * r2)[..., None] + SPEC[self.name].get("lift", 0.0022)      # and a breath of lift: nothing sits at 0
        agx_save(img, out_png)


# ------------------------------------------------------------------------------- run
def valid(path):
    if not os.path.exists(path) or os.path.getsize(path) < 20000:
        return False
    try:
        from PIL import Image
        im = Image.open(path)
        im.load()
        return True
    except Exception:
        return False


def stats(path):
    from PIL import Image
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.float32)
    lum = a.mean(2)
    return "mean %.1f crushed %.2f%% clipped %.2f%%" % (lum.mean(), (a.max(2) <= 2).mean() * 100, (a.min(2) >= 253).mean() * 100)


def encode(name):
    num, n = SHOTS[name]
    d = os.path.join(SCRATCH, name)
    missing = [f for f in range(n) if not valid(os.path.join(d, "f_%04d.png" % f))]
    if missing:
        print("[vault] %s: %d frames missing, not encoded" % (name, len(missing)))
        return False
    os.makedirs(FILM, exist_ok=True)
    out = os.path.join(FILM, "%02d_%s.mp4" % (num, name))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-framerate", "24", "-i", os.path.join(d, "f_%04d.png"), "-frames:v", str(n),
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-preset", "slow", "-movflags", "+faststart", "-threads", "1", out], check=True)
    from PIL import Image
    poster = {"window": 70, "tend": 120, "omen": 40, "breach": 40, "seal": 30}[name]
    Image.open(os.path.join(d, "f_%04d.png" % poster)).convert("RGB").save(os.path.join(FILM, "%02d_%s.jpg" % (num, name)), quality=92)
    print("[vault] wrote", out)
    return True


def main():
    args = sys.argv[1:]
    name = args[0]

    def opt(flag, default=None):
        return args[args.index(flag) + 1] if flag in args else default

    if "--encode-only" in args:
        encode(name)
        return
    num, n = SHOTS[name]
    spec = SPEC[name]
    scale = int(opt("--scale", "100"))
    spp = int(opt("--spp", "14"))
    pspp = int(opt("--plate-spp", "32"))
    still = opt("--still")
    tag = "" if scale == 100 else "_s%d" % scale
    d = os.path.join(SCRATCH, name + tag)
    pdir = os.path.join(d, "plates")
    fdir = os.path.join(d, "fg")
    os.makedirs(pdir, exist_ok=True)
    os.makedirs(fdir, exist_ok=True)
    if still:
        frames = [int(x) for x in still.split(",")]
    elif opt("--frames"):
        a, b = opt("--frames").split("-")
        frames = list(range(int(a), int(b) + 1))
    else:
        frames = list(range(n))
    frames = frames[::int(opt("--step", "1"))]
    recomp = "--recomp" in args
    todo = [f for f in frames if recomp or still or not valid(os.path.join(d, "f_%04d.png" % f))]
    need_fg = [f for f in todo if not valid_exr(os.path.join(fdir, "fg_%04d.exr" % f))]
    need_plates = [k for k in spec["plates"] + ("out",) if not valid_exr(os.path.join(pdir, k + ".exr"))]
    comp = Comp(name, pdir)
    if need_fg or need_plates:
        S = VS.build(samples=spp)
        sc = bpy.context.scene
        ov = spec["ov"]
        sc.render.resolution_x = int(round(OUT_W * ov / 2)) * 2
        sc.render.resolution_y = int(round(OUT_H * ov / 2)) * 2
        sc.render.resolution_percentage = scale
        shot = Shot(S, name)
        cp, look, fov = spec["cam"]
        cam_set(S, cp, look, fov, dof=((Vector(spec.get("focus", (-0.1, 0.5, 0.8))) - Vector(cp)).length, spec["dof"]) if spec["dof"] else None)
        if "--no-plates" in args and need_plates:
            print("[vault] plates missing:", need_plates)
            return
        for k in need_plates:
            t0 = time.time()
            shot.apply(spec["pose_f"])
            if spec.get("plate_wind"):
                plants_wind(S, 1.3, spec["plate_wind"], calm=0.0)     # the plate's plants: bent, still
            if k == "out":
                mode(S, shot, "out")
                bpy.context.scene.render.use_border = False
                render_to(os.path.join(pdir, k + ".exr"), 12)
            else:
                mode(S, shot, "plate")
                lights_state(S, k)
                bpy.context.scene.render.use_border = False
                bpy.context.scene.cycles.use_light_tree = True
                render_to(os.path.join(pdir, k + ".exr"), pspp, (0.03, 12))
            print("[vault] %s plate %s %.1fs" % (name, k, time.time() - t0), flush=True)
        if "--plates-only" in args:
            return
        mode(S, shot, "fg")
        for f in todo:
            fgp = os.path.join(fdir, "fg_%04d.exr" % f)
            t0 = time.time()
            if not valid_exr(fgp) or still:
                mode(S, shot, "fg") if still else None
                lights_live(S)
                par = shot.apply(f)
                area = set_border(S, shot, par)
                t1 = time.time()
                bpy.context.scene.cycles.use_light_tree = True
                # (adaptive sampling does not stop on holdout pixels, so a full-frame pass uses a fixed count)
                render_to(fgp, spec.get("fg_spp", spp), None if spec.get("fg_spp") else (0.07, 4))
                print("[vault]   apply %.1fs render %.1fs area %.2f" % (t1 - t0, time.time() - t1, area), flush=True)
            else:
                par = shot.apply(f)
            path = os.path.join(d, "f_%04d.png" % f)
            comp.frame(par, fgp, path)
            print("[vault] %s f%04d %.1fs %s" % (name, f, time.time() - t0, stats(path)), flush=True)
    else:
        # everything rendered: only the 2D work (needs the shot's numbers, not the set)
        S = VS.build(samples=1, plants=True) if "--full" in args else None
        if S is None:
            S = VS.build(samples=1)
        shot = Shot(S, name)
        for f in todo:
            par = shot.apply(f)
            path = os.path.join(d, "f_%04d.png" % f)
            comp.frame(par, os.path.join(fdir, "fg_%04d.exr" % f), path)
            print("[vault] %s f%04d comp %s" % (name, f, stats(path)), flush=True)
    if "--encode" in args and not still and scale == 100:
        encode(name)


if __name__ == "__main__":
    main()
