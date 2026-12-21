"""The ground shots of "Landfall", round 2: S5 HARBOUR, S6 TOUCHDOWN, S8 FIRST LOOK, S9 FIRST STEPS.
(S7 EYES is s07_eyes.py: it needs no set.)

    python3 shots.py s8 --frames 1,96,192 --res 480x270      # stills to /tmp/gf2/ground/s8/test_*.png
    python3 shots.py s8 --anim                                # all frames, 960x540, to /tmp/gf2/ground/s8/f_####.png
    python3 shots.py s8 --anim --from 60 --to 90              # a range (frames already on disk are skipped)
    python3 shots.py s5c --anim                               # S5 as in the film: the second look (v2), 16 samples
                                                              # ("s5" is the first, pinker look; "s5b" v2 at 6 samples)

Everything moves on Blender keyframes with bezier handles; frames are rendered one by one, 24 fps.
"""
import math
import os
import random
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gset  # noqa: E402  (imports bpy first)
import bpy   # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

POD = gset.POD
BL = gset.BL
FPS = 24


def arg(name, default=None):
    if name in sys.argv:
        return sys.argv[sys.argv.index(name) + 1]
    return default


def ease(t):
    t = max(0.0, min(1.0, t))
    return t * t * (3 - 2 * t)


def ease_out(t):
    t = max(0.0, min(1.0, t))
    return 1 - (1 - t) ** 3


def lerp(a, b, t):
    return a + (b - a) * t


def key(obj, path, frame, value=None, index=-1):
    if value is not None:
        setattr(obj, path, value)
    obj.keyframe_insert(path, frame=frame, index=index)


def key_value(node, frame, v):
    node.outputs[0].default_value = v
    node.outputs[0].keyframe_insert("default_value", frame=frame)


def smooth_tree(nt):
    ad = nt.animation_data
    if ad and ad.action:
        for fc in gset.fcurves(ad.action):
            for k in fc.keyframe_points:
                k.interpolation = 'BEZIER'
                k.handle_left_type = k.handle_right_type = 'AUTO_CLAMPED'


def target_cam(lens, clip=(0.05, 4000.0)):
    cam = gset.camera("Cam", lens, clip)
    tgt = bpy.data.objects.new("CamTarget", None)
    bpy.context.scene.collection.objects.link(tgt)
    c = cam.constraints.new('TRACK_TO')
    c.target = tgt
    c.track_axis = 'TRACK_NEGATIVE_Z'
    c.up_axis = 'UP_Y'
    return cam, tgt


def lumi_extras(rig, power=2.2):
    """Lumi's hover glow on the ground under her: a small soft cyan light, hers only."""
    d = bpy.data.lights.new("LumiHover", 'POINT')
    d.color = BL.CYAN[:3]
    d.energy = power
    d.shadow_soft_size = 0.18
    o = bpy.data.objects.new("LumiHover", d)
    bpy.context.scene.collection.objects.link(o)
    o.parent = rig["root"]
    o.location = (0, 0, 0.06)
    return o


def lumi_path(rig, fn, f0, f1, step=3):
    """Keys Lumi's root from fn(frame) -> (x, y, z, yaw, pitch) every `step` frames (bezier)."""
    root = rig["root"]
    root.rotation_mode = 'ZXY'
    for f in list(range(f0, f1 + 1, step)) + [f1]:
        x, y, z, yaw, pitch = fn(f)
        root.location = (x, y, z)
        root.rotation_euler = (pitch, 0.0, yaw)
        root.keyframe_insert("location", frame=f)
        root.keyframe_insert("rotation_euler", frame=f)
    gset.bezier(root)


def head_keys(rig, keys):
    """keys: (frame, pitch, yaw, roll) in the game's radians."""
    h = rig["head"]
    for f, hx, hy, hz in keys:
        h.rotation_euler = BL.godot_rot(hx, hy, hz).to_euler()
        h.keyframe_insert("rotation_euler", frame=f)
    gset.bezier(h)


RAMP = 1.42     # hatch_open past 1: the door comes down as a ramp that reaches the quay


def landed_pod(hatch=0.0, lift=0.2):
    pod = POD.build_pod(hatch_open=hatch, legs=1.0, lift=lift)
    pod.location = (0, 0, lift)
    pod.rotation_euler = (0, 0, math.radians(-90))      # the door faces west, down the quay
    return pod


# =============================================================================== S8 FIRST LOOK
def s8(res, samples):
    """8.0 s. The hatch swings down, Lumi floats out and stops on the quay, the camera cranes up
    behind her and the harbour opens: wet asphalt, heaps, the sea on the left, the town in haze."""
    n = 192
    rig = gset.start(res, samples)
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, n
    gset.world(1.0)
    gset.sun_lamp(4.2)
    M = gset.set_materials()
    H = gset.build(M)
    pod = landed_pod()
    lumi_extras(rig)
    # hatch: eased, a little past open, back, still
    for f, t in ((1, 0.0), (6, 0.0), (30, 1.035), (37, 0.985), (44, 1.0)):
        POD.set_hatch(pod, t * RAMP, frame=f)
    gset.bezier(bpy.data.objects[pod["hatch"]])
    # Lumi: out along the ramp, down to her hover height, a soft stop a little past, settle; bob
    X1 = -4.9

    def path(f):
        t = (f - 34) / (122 - 34)
        e = ease(t)
        x = lerp(0.05, X1, e)
        if f > 122:                                     # overshoot and settle
            u = (f - 122) / 24.0
            x = X1 - 0.07 * math.sin(min(u, 1.0) * math.pi) * (1 - min(u, 1.0) * 0.5)
        zt = ease((-x - 0.7) / 1.9)                     # down the ramp to her hover height
        z = lerp(0.57, 0.17, zt)
        bob = 0.022 * math.sin(f / FPS * math.tau / 2.3) + 0.008 * math.sin(f / FPS * math.tau / 0.9)
        speed = math.sin(max(0.0, min(1.0, t)) * math.pi)
        pitch = -0.07 * speed                           # leans into the move a little
        return x, 0.02 * math.sin(f / 40.0), z + bob * (0.4 + 0.6 * zt), math.radians(90), pitch
    lumi_path(rig, path, 1, n, 3)
    # her first look: left to the sea, right to the town, back
    head_keys(rig, ((1, 0, 0, 0), (118, 0.0, 0.0, 0.0), (140, -0.06, 0.42, 0.03), (158, -0.05, 0.36, 0.02), (180, -0.02, -0.30, -0.02), (192, -0.02, -0.26, -0.02)))
    # camera: beside the pod's door, low; then up and back behind Lumi
    cam, tgt = target_cam(24.0)
    c0, t0 = Vector((-0.9, 4.3, 0.95)), Vector((-2.6, -0.4, 0.95))
    c1, t1 = Vector((4.5, 2.3, 4.7)), Vector((-14.0, -1.3, 1.2))
    for f, c in ((1, c0), (26, c0 + Vector((0.03, -0.02, 0.01))), (108, c1), (192, c1 + Vector((0.22, 0.02, 0.16)))):
        cam.location = c
        cam.keyframe_insert("location", frame=f)
    for f, t in ((1, t0), (30, t0 + Vector((-0.1, 0, 0))), (66, Vector((-4.2, -0.4, 0.9))), (108, t1), (192, t1 + Vector((-0.5, 0.0, 0.0)))):
        tgt.location = t
        tgt.keyframe_insert("location", frame=f)
    gset.bezier(cam)
    gset.bezier(tgt)
    gset.haze_cards((4.5, 2.3), (-1, -0.12))
    water_anim(M, n)
    return sc


def water_anim(M, n, rate=0.35):
    nt = M["water"].node_tree
    v = nt.nodes["t"]
    key_value(v, 1, 0.0)
    key_value(v, n, rate * n / FPS)
    ad = nt.animation_data
    for fc in gset.fcurves(ad.action):
        for k in fc.keyframe_points:
            k.interpolation = 'LINEAR'      # the sea does not ease



# =============================================================================== S9 FIRST STEPS
CAN = Vector((-7.75, 0.0, 0.0))
CELL = (-8.3, -0.55, -7.2, 0.55)


def m_can():
    """The crushed can: red paint, scuffed to bare metal on its creases. (Plain object-space noise:
    the kit mesh's own axes are not the can's.)"""
    g = gset.G("gf_can")
    O = g.obj()
    n = g.noise(O, 45.0, 2.0, 0.6).outputs["Fac"]
    n2 = g.noise(O, 9.0, 1.0, 0.5).outputs["Fac"]
    col = g.mix(g.ramp(n2, 0.35, 0.7), gset.srgb("#a51f14")[:3], gset.srgb("#d0352a")[:3])
    scuff = g.ramp(n, 0.63, 0.70)
    col = g.mix(scuff, col, (0.55, 0.55, 0.56))
    g.set("Base Color", col)
    g.set("Metallic", g.ramp(scuff, 0.0, 1.0, 0.25, 0.9))
    g.set("Roughness", 0.3)
    g.set("Coat Weight", 0.3)
    return g.m


def m_beam(strength=2.6):
    """The scoop beam: thin, soft, cyan (Lumi's colour only). Brightest along its axis, fading to
    nothing at its edge; an Object Info colour alpha fades the whole beam in and out."""
    g = gset.G("gf_beam")
    for nn in list(g.t.nodes):
        g.t.nodes.remove(nn)
    out = g.n("ShaderNodeOutputMaterial")
    lw = g.n("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.5
    oi = g.n("ShaderNodeObjectInfo")
    core = g.math('POWER', g.math('SUBTRACT', 1.0, lw.outputs["Facing"]), 2.2)
    a = g.math('MULTIPLY', core, oi.outputs["Alpha"])
    em = g.n("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*BL.CYAN[:3], 1)
    em.inputs["Strength"].default_value = strength
    tr = g.n("ShaderNodeBsdfTransparent")
    mx = g.n("ShaderNodeMixShader")
    g.l(g.math('MULTIPLY', a, 0.22), mx.inputs[0])
    g.l(tr.outputs[0], mx.inputs[1])
    g.l(em.outputs[0], mx.inputs[2])
    g.l(mx.outputs[0], out.inputs["Surface"])
    return g.m


def s9(res, samples):
    """6.0 s. Low and close. Lumi glides to a crushed red can and stops; at 2.0 s the thin cyan
    scoop beam lifts it into her hold, and where it lay the ground is clean: a crisp cell of dark
    wet asphalt in the grime. The camera rises a little and settles on the patch."""
    n = 144
    rig = gset.start(res, samples)
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, n
    gset.world(1.0)
    gset.sun_lamp(5.2)
    M = gset.set_materials(clean=CELL)
    H = gset.build(M, east=True)
    pod = landed_pod(hatch=RAMP)
    hover = lumi_extras(rig, 2.6)
    X0, X1 = -5.0, -7.0

    def path(f):
        t = (f - 2) / 50.0
        x = lerp(X0, X1, ease(t))
        if f > 52:
            u = min((f - 52) / 20.0, 1.0)
            x = X1 - 0.05 * math.sin(u * math.pi) * (1 - 0.5 * u)
        bob = 0.02 * math.sin(f / FPS * math.tau / 2.3 + 1.0) + 0.007 * math.sin(f / FPS * math.tau / 0.9)
        speed = math.sin(max(0.0, min(1.0, t)) * math.pi)
        happy = 0.035 * math.sin(max(0.0, min(1.0, (f - 90) / 26.0)) * math.pi)     # a small lift when the can is in
        return x, 0.0, 0.17 + bob + happy, math.radians(90), -0.08 * speed
    lumi_path(rig, path, 1, n, 2)
    head_keys(rig, ((1, 0, 0, 0), (36, 0.0, 0.0, 0.0), (54, 0.26, 0.0, 0.0), (88, 0.24, 0.0, 0.0), (104, 0.05, 0.0, 0.05), (126, 0.30, 0.0, 0.0), (144, 0.30, 0.0, 0.0)))
    # her left arm reaches toward the can while the beam works (the game's own arm angles)
    for side, key_ in (("l", "l"),):
        sh, el = rig["shoulder_" + side], rig["elbow_" + side]
        for f, pose in ((1, "rest"), (42, "rest"), (54, "reach"), (86, "reach"), (102, "rest")):
            (sx, sy, sz), ex = BL.POSES[pose][key_]
            sh.rotation_euler = BL.godot_rot(sx, sy, sz).to_euler()
            el.rotation_euler = BL.godot_rot(ex, 0, 0).to_euler()
            sh.keyframe_insert("rotation_euler", frame=f)
            el.keyframe_insert("rotation_euler", frame=f)
        gset.bezier(sh)
        gset.bezier(el)
    # scraps on the grime round the cell (none inside it)
    rr = random.Random(4)
    g = gset.Geo()
    for _ in range(13):
        a, d = rr.uniform(0, 6.28), rr.uniform(0.95, 3.2)
        x, y = CAN.x + d * math.cos(a), CAN.y + d * math.sin(a)
        if CELL[0] - 0.08 < x < CELL[2] + 0.08 and CELL[1] - 0.08 < y < CELL[3] + 0.08:
            continue
        w, h = rr.uniform(0.04, 0.16), rr.uniform(0.03, 0.11)
        Mx = Matrix.Translation((x, y, 0.003)) @ Matrix.Rotation(rr.uniform(0, 6.28), 4, 'Z') @ Matrix.Rotation(rr.uniform(-0.12, 0.12), 4, 'X')
        g.box((-w / 2, -h / 2, 0), (w / 2, h / 2, 0.003), rr.choice((0, 1, 1)), Mx)
    g.obj("scraps", [M["card"], M["paper"]])
    # the can
    P = H["props"]
    cm = m_can()
    can = P.place("kit_can_crushed", Matrix.Identity(4), cm)[0]
    can.rotation_mode = 'XYZ'
    rest_rot = Vector((math.radians(90), 0.0, math.radians(35)))
    S = 1.6
    rest = CAN + Vector((0, 0, 0.045 * S))

    def chest(f):
        x, y, z, yaw, pitch = path(f)
        return Vector((x - 0.30 * gset.LUMI_SCALE, 0.0, z + 0.42 * gset.LUMI_SCALE))
    for f in range(1, n + 1):
        if f < 52:
            loc, rot, sca, vis = rest, rest_rot, S, True
        else:
            t = (f - 56) / 30.0
            if f < 56:                                  # the beam takes hold: a small shiver
                w = (f - 52) / 4.0
                loc = rest + Vector((0, 0, 0.004 * math.sin(w * 9.0)))
                rot = rest_rot + Vector((0, 0.05 * math.sin(w * 12.0), 0))
                sca = S
            else:
                e = ease(t)
                c = chest(f)
                loc = rest.lerp(c, e) + Vector((0, 0, 0.16 * math.sin(min(t, 1.0) * math.pi)))
                rot = rest_rot + Vector((0.8 * e, 2.4 * e, 1.6 * e))
                sca = S * lerp(1.0, 0.35, ease((t - 0.7) / 0.3))
            vis = f <= 88
        can.location, can.rotation_euler, can.scale = loc, rot, (sca,) * 3
        can.hide_render = not vis
        if f % 2 == 0 or f in (1, 52, 53, 56, 87, 88, 89):
            can.keyframe_insert("location", frame=f)
            can.keyframe_insert("rotation_euler", frame=f)
            can.keyframe_insert("scale", frame=f)
        if f in (1, 88, 89):
            can.keyframe_insert("hide_render", frame=f)
    gset.bezier(can)
    # the beam: a thin cone from her chest hatch to the can
    g = gset.Geo()
    POD._cyl(g.bm, 0.02, 1.0, Matrix.Translation((0, 0, 0.5)), 0, 16, 0.065)
    beam = g.obj("beam", [m_beam()], smooth=True)
    beam.rotation_mode = 'QUATERNION'
    for attr in ("visible_shadow", "visible_diffuse"):
        setattr(beam, attr, False)
    glow = bpy.data.lights.new("BeamGlow", 'POINT')
    glow.color = BL.CYAN[:3]
    glow.shadow_soft_size = 0.08
    glo = bpy.data.objects.new("BeamGlow", glow)
    sc.collection.objects.link(glo)
    for f in range(44, 96):
        a = ease((f - 48) / 5.0) * (1.0 - ease((f - 85) / 5.0))
        c = chest(f)
        sc.frame_set(f)
        tip = can.matrix_world.translation.copy() if f <= 88 else c + Vector((-0.05, 0, 0))
        d = tip - c
        beam.location = c
        beam.rotation_quaternion = d.to_track_quat('Z', 'Y')
        beam.scale = (1, 1, max(d.length, 0.02))
        beam.color = (1, 1, 1, a)
        glo.location = tip + Vector((0, 0, 0.06))
        glow.energy = 1.6 * a
        for o, paths in ((beam, ("location", "rotation_quaternion", "scale", "color")), (glo, ("location",))):
            for pth in paths:
                o.keyframe_insert(pth, frame=f)
        glow.keyframe_insert("energy", frame=f)
    beam.hide_render = True
    beam.keyframe_insert("hide_render", frame=1)
    beam.hide_render = False
    beam.keyframe_insert("hide_render", frame=46)
    beam.hide_render = True
    beam.keyframe_insert("hide_render", frame=93)
    # the clean cell opens from where the can lay
    cv = M["ground"].node_tree.nodes["clean_r"]
    for f, v in ((1, 0.0), (54, 0.0), (60, 0.10), (90, 0.95), (100, 1.0)):
        key_value(cv, f, v)
    smooth_tree(M["ground"].node_tree)
    # camera: ahead of Lumi and to the sea side, low; it drifts with her, then rises onto the patch
    cam, tgt = target_cam(28.0)
    for f, c in ((1, Vector((-8.7, 3.2, 0.58))), (58, Vector((-9.85, 2.35, 0.62))), (118, Vector((-10.1, 1.9, 1.12))), (144, Vector((-10.13, 1.87, 1.15)))):
        cam.location = c
        cam.keyframe_insert("location", frame=f)
    for f, t in ((1, Vector((-5.6, 0.1, 0.62))), (58, Vector((-7.25, 0.05, 0.5))), (118, Vector((-7.55, 0.0, 0.3))), (144, Vector((-7.56, 0.0, 0.29)))):
        tgt.location = t
        tgt.keyframe_insert("location", frame=f)
    gset.bezier(cam)
    gset.bezier(tgt)
    # no depth of field: at 5 samples it boils, and the frame budget has no room for more
    gset.haze_cards((-10.0, 2.0), (1, -0.8), dists=(48, 95, 170), col=(0.50, 0.44, 0.42), alpha=0.15)
    sc.view_settings.exposure = 0.6
    water_anim(M, n)
    return sc

# =============================================================================== S6 TOUCHDOWN
def m_puff(name, col, strength=1.0, soft=1.6, noise_scale=1.3):
    """A soft puff of dust or steam: lit-looking colour mixed with transparency; thin at its rim,
    broken up by noise; the object's colour alpha is its density (keyed)."""
    g = gset.G(name)
    for nn in list(g.t.nodes):
        g.t.nodes.remove(nn)
    out = g.n("ShaderNodeOutputMaterial")
    lw = g.n("ShaderNodeLayerWeight")
    lw.inputs["Blend"].default_value = 0.5
    oi = g.n("ShaderNodeObjectInfo")
    core = g.math('POWER', g.math('SUBTRACT', 1.0, lw.outputs["Facing"]), soft)
    nz = g.noise(g.obj(), noise_scale, 2.0, 0.6).outputs["Fac"]
    a = g.math('MULTIPLY', core, g.ramp(nz, 0.25, 0.75, 0.25, 1.0))
    a = g.math('MULTIPLY', a, oi.outputs["Alpha"])
    s = g.n("ShaderNodeSeparateXYZ")
    g.l(g.pos(), s.inputs[0])
    lit = g.ramp(s.outputs[2], 0.0, 2.2, 0.55, 1.15)         # brighter where it rises into the low sun
    em = g.n("ShaderNodeEmission")
    em.inputs["Color"].default_value = (*col, 1)
    g.l(g.math('MULTIPLY', lit, strength), em.inputs["Strength"])
    tr = g.n("ShaderNodeBsdfTransparent")
    mx = g.n("ShaderNodeMixShader")
    g.l(a, mx.inputs[0])
    g.l(tr.outputs[0], mx.inputs[1])
    g.l(em.outputs[0], mx.inputs[2])
    g.l(mx.outputs[0], out.inputs["Surface"])
    return g.m


def puff_mesh(name, mat):
    import bmesh
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    for f in bm.faces:
        f.smooth = True
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat)
    return me


def puffs(me, items, prefix="puff"):
    """items: (birth, life, p0, vel, drag, r0, r1, alpha, squash). Each puff is an instance keyed
    every 3 frames: it runs out and slows, swells, thins."""
    sc = bpy.context.scene
    for k, (b, life, p0, vel, drag, r0, r1, alpha, squash) in enumerate(items):
        o = bpy.data.objects.new("%s%d" % (prefix, k), me)
        sc.collection.objects.link(o)
        for attr in ("visible_shadow", "visible_diffuse", "visible_glossy"):
            setattr(o, attr, False)
        o.rotation_euler = (0, 0, k * 1.7)
        frames = sorted(set([max(1, b - 1), b] + list(range(b, b + life + 1, 3)) + [b + life]))
        for f in frames:
            t = max(0.0, (f - b) / FPS)
            u = max(0.0, min(1.0, (f - b) / life))
            d = (1 - math.exp(-drag * t)) / drag
            r = lerp(r0, r1, ease_out(u))
            loc = Vector(p0) + Vector(vel) * d
            loc.z = max(loc.z, r * squash * 0.55)
            o.location = loc
            o.scale = (r, r, r * squash)
            a = alpha * min(1.0, (f - b + 1) / 4.0) * (1 - u) ** 1.5 if f >= b else 0.0
            o.color = (1, 1, 1, a)
            o.keyframe_insert("location", frame=f)
            o.keyframe_insert("scale", frame=f)
            o.keyframe_insert("color", frame=f)
        o.hide_render = True
        o.keyframe_insert("hide_render", frame=max(1, b - 2))
        o.hide_render = False
        o.keyframe_insert("hide_render", frame=max(1, b - 1))
        o.hide_render = True
        o.keyframe_insert("hide_render", frame=b + life + 1)
        gset.bezier(o)


def build_gull(M):
    """A herring gull, about 0.42 m long with a 1.05 m span. Root at its feet; it faces +Y.
    Returns (root, wing_l, tip_l, wing_r, tip_r)."""
    white = gset.m_plain("gull_white", (0.72, 0.70, 0.66), 0.6)
    grey = gset.m_plain("gull_grey", (0.22, 0.24, 0.27), 0.6)
    dark = gset.m_plain("gull_dark", (0.03, 0.03, 0.035), 0.6)
    beak = gset.m_plain("gull_beak", (0.55, 0.36, 0.08), 0.5)
    root = bpy.data.objects.new("Gull", None)
    bpy.context.scene.collection.objects.link(root)
    import bmesh
    bm = bmesh.new()
    r = bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=8, radius=1.0)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0, 0, 0.17)) @ Matrix.Diagonal((0.075, 0.19, 0.08, 1.0)), verts=r["verts"])
    r = bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=1.0)
    bmesh.ops.transform(bm, matrix=Matrix.Translation((0, 0.17, 0.235)) @ Matrix.Diagonal((0.042, 0.05, 0.042, 1.0)), verts=r["verts"])
    for f in bm.faces:
        f.smooth = True
    n0 = len(bm.faces)
    POD._cyl(bm, 0.012, 0.06, Matrix.Translation((0, 0.235, 0.228)) @ Matrix.Rotation(math.radians(-80), 4, 'X'), 3, 6, 0.004)
    POD._box(bm, (0.07, 0.12, 0.012), Matrix.Translation((0, -0.2, 0.16)), 2)
    for sx in (-0.02, 0.02):
        POD._cyl(bm, 0.005, 0.1, Matrix.Translation((sx, 0.0, 0.05)), 3, 5)
    me = bpy.data.meshes.new("gull_body")
    bm.to_mesh(me)
    bm.free()
    for m in (white, grey, dark, beak):
        me.materials.append(m)
    body = bpy.data.objects.new("gull_body", me)
    bpy.context.scene.collection.objects.link(body)
    body.parent = root
    parts = [root]
    for side in (1, -1):
        g = gset.Geo()
        # inner wing: from the shoulder out 0.26 m; a thin bent plate
        g.quad((0, 0.07, 0), (side * 0.26, 0.085, 0.0), (side * 0.26, -0.075, 0.0), (0, -0.09, 0), 0)
        w = g.obj("gull_wing", [grey])
        w.parent = root
        w.location = (side * 0.05, 0.02, 0.215)
        g = gset.Geo()
        g.quad((0, 0.085, 0), (side * 0.15, 0.06, 0.0), (side * 0.15, -0.05, 0.0), (0, -0.075, 0), 0)
        g.quad((side * 0.15, 0.06, 0), (side * 0.27, 0.0, 0.0), (side * 0.25, -0.035, 0.0), (side * 0.15, -0.05, 0), 1)
        t = g.obj("gull_tip", [grey, dark])
        t.parent = w
        t.location = (side * 0.26, 0, 0)
        for o in (w, t):
            md = o.modifiers.new("t", 'SOLIDIFY')
            md.thickness = 0.008
        parts += [w, t]
    return parts


def flap_gull(parts, f0, f1, takeoff, rate=3.6):
    """Wings folded until `takeoff`, then beating: the tip follows the inner wing a little late."""
    root, wl, tl, wr, tr = parts
    for f in range(f0, f1 + 1):
        if f < takeoff:
            a, b = math.radians(-78), math.radians(-150)        # folded along the body
            sweep = math.radians(60)
        else:
            t = (f - takeoff) / FPS
            ph = t * rate * math.tau
            amp = math.radians(48)
            a = amp * math.sin(ph + 1.2) + math.radians(6)
            b = math.radians(26) * math.sin(ph + 1.2 - 0.9) - math.radians(8)
            sweep = 0.0
        for side, w, tip in ((1, wl, tl), (-1, wr, tr)):
            w.rotation_euler = (0, -side * a, -side * sweep)
            tip.rotation_euler = (0, -side * b, 0) if f >= takeoff else (0, 0, -side * math.radians(150))
            w.keyframe_insert("rotation_euler", frame=f)
            tip.keyframe_insert("rotation_euler", frame=f)


def s6(res, samples):
    """3.0 s. Ground level, 21 m back, looking down the quay into the light. The pod comes down
    on its retro burn, settles on its legs (0.33 m of compression, a small rebound, still). Warm
    grey dust rolls out low and thins; steam ticks from the vents; a gull lifts off and leaves."""
    n = 72
    gset.start(res, samples, lumi=False)
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, n
    gset.world(1.0)
    gset.sun_lamp(4.2)
    M = gset.set_materials()
    H = gset.build(M, skip=(19,))                # the heap at (14, 2) would stand in front of the pod
    TD = 22                                     # touchdown frame
    pod = POD.build_pod(hatch_open=0.0, legs=1.0, lift=0.45)
    pod.rotation_mode = 'XYZ'
    pod.rotation_euler = (0, 0, math.radians(-90))
    bpy.data.objects[pod["cabin_light"]].data.energy = 0.0

    def pod_z(f):
        if f <= TD:
            t = (TD - f) / FPS
            return 0.45 + 1.25 * t + 0.5 * 6.4 * t * t
        keys = ((TD, 0.45), (TD + 5, 0.12), (TD + 12, 0.265), (TD + 19, 0.185), (TD + 26, 0.2))
        for (fa, za), (fb, zb) in zip(keys, keys[1:]):
            if f <= fb:
                u = (f - fa) / (fb - fa)
                if fa == TD:
                    return lerp(za, zb, 1 - (1 - u) ** 2)        # arrives with speed, slows into the legs
                return lerp(za, zb, ease(u))
        return 0.2
    for f in range(1, n + 1):
        z = pod_z(f)
        pod.location = (0, 0, z)
        sway = math.radians(1.6) * math.exp(-max(0, f - 1) / 16.0) * math.sin(f / 5.0) if f < TD else math.radians(0.5) * math.exp(-(f - TD) / 6.0) * math.sin((f - TD) / 2.2)
        pod.rotation_euler = (sway, sway * 0.6, math.radians(-90))
        pod.keyframe_insert("location", frame=f)
        pod.keyframe_insert("rotation_euler", frame=f)
        POD.pose_legs(pod, 1.0, min(z, 0.45), frame=f)
    # retro flames: on from the start, fluttering, out at touchdown
    rr = random.Random(6)
    glow = bpy.data.lights.new("RetroGlow", 'POINT')
    glow.color = (1.0, 0.55, 0.25)
    glow.shadow_soft_size = 0.6
    glo = bpy.data.objects.new("RetroGlow", glow)
    sc.collection.objects.link(glo)
    glo.parent = pod
    glo.location = (0, 0, -0.25)
    flames = []
    for p in POD.retro_points():
        fl = POD.build_flame(length=1.05, radius=0.2, name="Retro")
        fl.parent = pod
        fl.location = p
        flames.append(fl)
    for f in range(1, TD + 8):
        k = 1.0 - ease((f - (TD - 1)) / 5.0)
        for fl in flames:
            s_ = k * rr.uniform(0.82, 1.1)
            fl.scale = (0.8 + 0.2 * s_, 0.8 + 0.2 * s_, max(s_, 0.001))
            fl.keyframe_insert("scale", frame=f)
        glow.energy = 900.0 * k * rr.uniform(0.85, 1.0)
        glow.keyframe_insert("energy", frame=f)
    for fl in flames:
        fl.hide_render = False
        fl.keyframe_insert("hide_render", frame=1)
        fl.hide_render = True
        fl.keyframe_insert("hide_render", frame=TD + 6)
    # dust: the burn's wash first, then the ring thrown out at touchdown
    dust = puff_mesh("dust", m_puff("gf_dust", (0.62, 0.47, 0.35), 1.25, soft=2.2))
    items = []
    for k in range(10):                          # wash from the burn, thin, from frame 6
        a = rr.uniform(0, math.tau)
        v = rr.uniform(2.5, 4.5)
        items.append((rr.randint(6, TD - 2), rr.randint(34, 46), (math.cos(a) * 0.7, math.sin(a) * 0.7, 0.15),
                      (math.cos(a) * v, math.sin(a) * v, 0.15), 2.2, 0.35, rr.uniform(1.2, 1.9), 0.24, 0.4))
    for k in range(22):                          # the touchdown ring
        a = k / 22.0 * math.tau + rr.uniform(-0.1, 0.1)
        v = rr.uniform(4.0, 7.5)
        items.append((TD + rr.randint(-1, 3), rr.randint(38, 50), (math.cos(a) * 1.0, math.sin(a) * 1.0, 0.2),
                      (math.cos(a) * v, math.sin(a) * v, rr.uniform(0.0, 0.4)), 1.9, 0.45, rr.uniform(1.5, 2.6), rr.uniform(0.38, 0.55), rr.uniform(0.3, 0.5)))
    for k in range(5):                           # a taller roll behind the pod that hangs
        a = rr.uniform(0, math.tau)
        items.append((TD + rr.randint(1, 5), 46, (math.cos(a) * 0.6, math.sin(a) * 0.6, 0.4),
                      (math.cos(a) * 1.6, math.sin(a) * 1.6, 0.7), 1.5, 0.6, rr.uniform(1.6, 2.2), 0.3, 0.6))
    puffs(dust, items, "dust")
    # steam ticks from the shoulder vents: three short breaths, irregular
    steam = puff_mesh("steam", m_puff("gf_steam", (0.80, 0.74, 0.68), 2.6, soft=1.6, noise_scale=3.0))
    items = []
    for b, side in ((TD + 12, 1), (TD + 25, -1), (TD + 38, 1)):
        for j in range(4):
            items.append((b + j * 2, 20, (0.1, side * 0.75, 1.95), (rr.uniform(-0.3, 0.3), side * rr.uniform(1.4, 2.2), rr.uniform(1.0, 1.6)), 3.0, 0.08, rr.uniform(0.3, 0.45), 0.4, 1.0))
    puffs(steam, items, "steam")
    # the gull: on a crate in the middle distance; it goes at the first noise
    P = H["props"]
    perch = Vector((10.5, -0.3, 0.0))
    if "wooden_crate_02" in P.lib:
        P.place("wooden_crate_02", Matrix.Translation(perch) @ Matrix.Rotation(0.5, 4, 'Z'))
        top = P.size("wooden_crate_02").z
    else:
        top = 0.0
    parts = build_gull(M)
    gull = parts[0]
    gull.rotation_mode = 'ZXY'
    TO = 12
    g0 = perch + Vector((0, 0, top))
    pts = ((1, g0, 0.0), (TO - 3, g0 + Vector((0, 0, -0.02)), 0.0), (TO, g0 + Vector((0, 0, 0.05)), 0.2), (TO + 8, g0 + Vector((-0.5, -0.9, 0.9)), 0.45),
           (TO + 20, g0 + Vector((-1.8, -4.0, 2.4)), 0.3), (TO + 36, g0 + Vector((-4.0, -9.5, 4.6)), 0.15), (72, g0 + Vector((-8.0, -20.0, 7.5)), 0.1))
    for f, p, pitch in pts:
        gull.location = p
        gull.rotation_euler = (pitch, 0.0, math.radians(165))
        gull.keyframe_insert("location", frame=f)
        gull.keyframe_insert("rotation_euler", frame=f)
    gset.bezier(gull)
    flap_gull(parts, 1, n, TO)
    # camera: static, 0.6 m up, with a breath of hand-held (0.08 degrees)
    cam = gset.camera("Cam", 40.0)
    cam.location = (21.0, 4.5, 0.6)
    gset.aim(cam, (0.0, 0.4, 2.25))
    base = cam.rotation_euler.copy()
    for f in range(1, n + 1, 4):
        cam.rotation_euler = (base.x + math.radians(0.08) * math.sin(f * 0.21 + 1.0), base.y + math.radians(0.04) * math.sin(f * 0.13), base.z + math.radians(0.08) * math.sin(f * 0.17))
        cam.keyframe_insert("rotation_euler", frame=f)
    gset.bezier(cam)
    gset.haze_cards((21.0, 4.5), (-1, -0.2), dists=(60, 115, 195))
    sc.view_settings.exposure = -0.8
    sc.cycles.transparent_max_bounces = 96      # the dust is many thin layers
    M["ground"].node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = 0.38
    water_anim(M, n)
    return sc

# =============================================================================== S5 HARBOUR
def s5(res, samples, v2=False):
    """6.0 s. Under the cloud: a wide aerial of the harbour town at low sun, from over the water.
    The pod comes down small under its drogue; at 4.0 s the chute lets go and the warm retro burn
    lights for the last metres. The camera pushes in slowly and tilts down with the pod."""
    n = 144
    gset.start(res, samples, lumi=False)
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, n
    gset.world(1.0)
    gset.sun_lamp(4.2)
    M = gset.set_materials()
    H = gset.build(M, far=True, third_crane=v2)
    BURN = 96
    pod = POD.build_pod(hatch_open=0.0, legs=1.0, lift=0.45)
    pod.rotation_mode = 'XYZ'
    bpy.data.objects[pod["cabin_light"]].data.energy = 0.0
    chute = POD.build_drogue(radius=3.1, lines=5.6)
    chute.rotation_mode = 'XYZ'

    def pod_state(f):
        if f <= BURN:
            z = 16.0 + 7.5 * (BURN - f) / FPS
        else:
            t = (f - BURN) / FPS
            z = 16.0 - 7.5 * t + 0.5 * 2.0 * t * t
        u = (f - 1) / (n - 1.0)
        x = lerp(5.0, 0.3, ease_out(u))
        y = lerp(-2.5, 0.0, ease_out(u))
        damp = 1.0 if f <= BURN else math.exp(-(f - BURN) / 14.0)
        sx = math.radians(3.2) * math.sin(f / FPS * math.tau / 2.6) * damp
        sy = math.radians(2.4) * math.sin(f / FPS * math.tau / 3.4 + 1.0) * damp
        return Vector((x, y, z)), sx, sy
    for f in range(1, n + 1):
        p, sx, sy = pod_state(f)
        pod.location = p
        pod.rotation_euler = (sx, sy, math.radians(-90))
        pod.keyframe_insert("location", frame=f)
        pod.keyframe_insert("rotation_euler", frame=f)
        top = p + Matrix.Rotation(sx, 3, 'X') @ Vector((0, 0, 2.26))
        if f <= BURN:
            chute.location = top
            chute.rotation_euler = (-sx * 1.5, -sy * 1.5, 0.3)
            chute.scale = (1, 1, 1)
        else:                                           # let go: it lags behind, tips and folds
            t = (f - BURN) / FPS
            p96, _, _ = pod_state(BURN)
            # the wind takes it west along the quay (away from the camera) while it spills its air,
            # tips over and sinks: a canopy going slack, not a ball hanging in the sky
            c = p96 + Vector((0, 0, 2.26)) + Vector((-3.4 * t * t / (t + 0.5), 1.1 * t, -7.5 * t * math.exp(-t * 1.4) - 1.5 * t * t))
            chute.location = c
            e = ease(t / 1.5)
            chute.rotation_euler = (0.25 * e, -1.15 * e, 0.3 + 0.5 * e)
            chute.scale = (lerp(1.0, 0.92, e), lerp(1.0, 0.62, e), lerp(1.0, 0.42, e))
        for pth in ("location", "rotation_euler", "scale"):
            chute.keyframe_insert(pth, frame=f)
    # retro burn from BURN: three flames, a warm glow on the hull and the ground below
    rr = random.Random(8)
    glow = bpy.data.lights.new("RetroGlow", 'POINT')
    glow.color = (1.0, 0.55, 0.25)
    glow.shadow_soft_size = 0.8
    glo = bpy.data.objects.new("RetroGlow", glow)
    sc.collection.objects.link(glo)
    glo.parent = pod
    glo.location = (0, 0, -0.6)
    flames = []
    for p in POD.retro_points():
        fl = POD.build_flame(length=2.6, radius=0.3, name="Retro")
        fl.parent = pod
        fl.location = p
        flames.append(fl)
    for f in range(BURN - 2, n + 1):
        k = ease((f - BURN) / 4.0)
        for fl in flames:
            s_ = k * rr.uniform(0.85, 1.1)
            fl.scale = (0.8 + 0.2 * s_, 0.8 + 0.2 * s_, max(s_, 0.001))
            fl.keyframe_insert("scale", frame=f)
        glow.energy = 5000.0 * k * rr.uniform(0.85, 1.0)
        glow.keyframe_insert("energy", frame=f)
    for fl in flames:
        fl.hide_render = True
        fl.keyframe_insert("hide_render", frame=1)
        fl.hide_render = False
        fl.keyframe_insert("hide_render", frame=BURN)
    # camera: over the water, a slow descending push; the target follows the pod loosely
    cam, tgt = target_cam(50.0, clip=(1.0, 6000.0))
    c0, c1 = Vector((94.0, -27.0, 57.0)), Vector((86.0, -24.5, 51.5))
    for f, c in ((1, c0), (n, c1)):
        cam.location = c
        cam.keyframe_insert("location", frame=f)
    for f in (1, 30, 60, 96, 120, 144):
        p, _, _ = pod_state(f)
        tgt.location = Vector((-9.0, -7.0, p.z * 0.78 - 1.2))
        tgt.keyframe_insert("location", frame=f)
    gset.bezier(cam)
    gset.bezier(tgt)
    if v2:
        # second pass at the look: thinner, less pink air; the sea keeps its grey-green under it
        M["water"].node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.03, 0.085, 0.09, 1)
        gset.depth_haze(col=(0.70, 0.60, 0.52), d0=95.0, d1=640.0, amount=0.92, skip=("pod_flame", "gf_water"))
        gset.depth_haze(col=(0.52, 0.55, 0.56), d0=120.0, d1=640.0, amount=0.85, only=("gf_water",))
        sc.view_settings.look = 'AgX - High Contrast'
    else:
        gset.depth_haze(col=(0.72, 0.58, 0.48), d0=70.0, d1=620.0, amount=0.95, skip=("pod_flame",))
    water_anim(M, n)
    return sc


def s5b(res, samples):
    return s5(res, samples, v2=True)


# =============================================================================== runner
SHOTS = {"s8": s8, "s9": s9, "s6": s6, "s5": s5, "s5b": s5b, "s5c": s5b}      # s5c: the film's S5 (the v2 look at 16 samples)
DEFAULTS = {"s8": ("960x540", 8), "s9": ("960x540", 5), "s6": ("960x540", 6), "s5": ("960x540", 5), "s5b": ("960x540", 6), "s5c": ("960x540", 16)}


def main():
    name = sys.argv[1]
    # Samples per shot: the CPU was shared by more render processes than planned (load 5-7 on
    # 4 cores), so the later shots run at 5-6 samples to fit the session.
    d_res, d_samples = DEFAULTS.get(name, ("960x540", 8))
    res = tuple(int(x) for x in arg("--res", d_res).split("x"))
    samples = int(arg("--samples", str(d_samples)))
    out = os.path.join(gset.SCRATCH, name)
    os.makedirs(out, exist_ok=True)
    t0 = time.time()
    sc = SHOTS[name](res, samples)
    print("[shot] built %s in %.1f s" % (name, time.time() - t0), flush=True)
    if "--anim" in sys.argv:
        f0 = int(arg("--from", sc.frame_start))
        f1 = int(arg("--to", sc.frame_end))
        frames = list(range(f0, f1 + 1))
        fmt = os.path.join(out, "f_%04d.png")
    else:
        frames = [int(x) for x in arg("--frames", "1").split(",")]
        fmt = os.path.join(out, "test_%04d.png")
    times = []
    for f in frames:
        p = fmt % f
        if "--anim" in sys.argv and os.path.exists(p):
            continue
        sc.frame_set(f)
        sc.render.filepath = p
        t = time.time()
        bpy.ops.render.render(write_still=True)
        times.append(time.time() - t)
        print("[shot] %s frame %d  %.1f s  %s" % (name, f, times[-1], gset.stats(p) if "--anim" not in sys.argv else ""), flush=True)
    if times:
        print("[shot] %s: %d frames, mean %.1f s, max %.1f s" % (name, len(times), sum(times) / len(times), max(times)), flush=True)


if __name__ == "__main__":
    main()
