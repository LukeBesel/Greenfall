"""S7 EYES of "Landfall", round 2 (5.0 s, 120 frames at 24 fps).

The dark cabin of the pod (source/shared/pod.py) with the real Lumi (lumi/build_lumi.py) strapped in
the cradle. Her visor is dark. At 1.2 s the two cyan eyes fade on over 0.6 s, the first cyan in the
film; her ear rings and chest seam follow a moment later. At 2.8 s she blinks once, softly. A thin
warm line of daylight comes through the hatch seam, a little cool light through the window row.
Dark, but nothing crushed: the cabin's shapes read. Camera: 65 mm, straight on at eye height, locked.
The storyboard's 5 cm push-in is a real camera move (eased), so all 120 frames are rendered
(12 samples, about 18 s a frame). The black rubber of Lumi's bezel and joints renders at 0 in this
light whatever the fill; encode.py --lift 0.013 raises the toe a little so nothing sits at 0.
The camera sees the cabin
through the door side of the shell, which is hidden from it.

    python3 s07_eyes.py --frames 1,40,70,120 --res 480x270
    python3 s07_eyes.py --anim
"""
import math
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gset  # noqa: E402
import bpy   # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

POD = gset.POD
BL = gset.BL
N = 120
EYES_ON, EYES_FULL = 29, 44
BLINK = 67


def arg(name, default=None):
    return sys.argv[sys.argv.index(name) + 1] if name in sys.argv else default


def key_socket(sock, frame, v):
    sock.default_value = v
    sock.keyframe_insert("default_value", frame=frame)


def bezier_tree(nt):
    ad = nt.animation_data
    if ad and ad.action:
        for fc in gset.fcurves(ad.action):
            for k in fc.keyframe_points:
                k.interpolation = 'BEZIER'
                k.handle_left_type = k.handle_right_type = 'AUTO_CLAMPED'


def area(name, loc, target, sx, sy, power, col):
    d = bpy.data.lights.new(name, 'AREA')
    d.shape = 'RECTANGLE'
    d.size, d.size_y = sx, sy
    d.energy = power
    d.color = col
    o = bpy.data.objects.new(name, d)
    bpy.context.scene.collection.objects.link(o)
    o.location = loc
    gset.aim(o, target)
    return o


def build(res, samples):
    rig = gset.start(res, samples, pose="sheet")
    sc = bpy.context.scene
    sc.frame_start, sc.frame_end = 1, N
    c = sc.cycles
    c.max_bounces = 3
    c.diffuse_bounces = 1
    c.glossy_bounces = 2
    w = bpy.data.worlds.new("dark")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.020, 0.018, 0.018, 1)     # never pure black past the shell
    sc.world = w
    pod = POD.build_pod(hatch_open=0.0, legs=1.0)
    bpy.data.objects[pod["cabin_light"]].data.energy = 0.0
    bpy.data.materials["pod_lamp"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 0.0
    # The camera looks in from the door side. The whole pod stays in the scene for light and
    # reflections but is hidden from the camera; a copy of the shell with its door side cut away
    # is what the camera sees.
    import bmesh
    body = bpy.data.objects[pod["body"]]
    seen = body.copy()
    seen.data = body.data.copy()
    sc.collection.objects.link(seen)
    bm = bmesh.new()
    bm.from_mesh(seen.data)
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.calc_center_median().y < -0.38], context='FACES')
    bm.to_mesh(seen.data)
    bm.free()
    for name in (pod["body"], pod["hatch"], "HatchTrim", "Details"):
        bpy.data.objects[name].visible_camera = False
        bpy.data.objects[name].visible_shadow = False     # the faint fill from the camera side passes
    # Lumi in the cradle, facing the door (-Y)
    root = rig["root"]
    root.location = (0.0, 0.2, 0.74)
    root.rotation_euler = (0, 0, math.pi)
    eye_z = 0.74 + 0.866 * gset.LUMI_SCALE
    # the harness: two belts from the headrest over her front to a buckle
    g = gset.Geo()
    web = gset.m_plain("s7_web", gset.srgb("#b8a98c"), 0.85)
    steel = gset.m_plain("s7_buckle", (0.5, 0.5, 0.52), 0.35, 1.0)
    buckle = Vector((0.0, -0.105, 0.99))
    for sx in (-1, 1):
        pts = [Vector((sx * 0.16, 0.50, 1.50)), Vector((sx * 0.30, 0.16, 1.30)), Vector((sx * 0.25, -0.06, 1.17)), buckle + Vector((sx * 0.03, 0, 0.02))]
        for a, b in zip(pts, pts[1:]):
            m, ln = POD._between(a, b)
            POD._box(g.bm, (0.05, 0.012, ln), m, 0, 0.003)
    POD._box(g.bm, (0.09, 0.03, 0.07), Matrix.Translation(buckle), 1, 0.008)
    g.obj("harness", [web, steel])
    # light: a thin warm line of day through the hatch seam, cool dusk through the window row
    area("Seam", (0.47, -0.60, 1.05), (-0.25, 0.45, 1.25), 0.012, 1.0, 0.55, gset.srgb("#ffb070")[:3])
    area("Windows", (0.0, -0.42, 1.82), (0.0, 0.25, 1.35), 0.7, 0.14, 1.0, gset.srgb("#7f8ea6")[:3])
    area("Floor", (0.0, -0.3, 0.5), (0.0, 0.3, 1.3), 0.8, 0.5, 0.8, gset.srgb("#cda287")[:3])      # the cabin's own bounce: nothing at 0
    area("Fill", (0.0, -2.3, eye_z + 0.5), (0.0, 0.2, eye_z - 0.2), 1.6, 1.0, 1.7, (0.55, 0.60, 0.70))   # lifts the blacks, no more
    # every light on Lumi starts dark; the eyes come first
    fm = bpy.data.materials["face"]
    nt = fm.node_tree
    # eyes = picture x level + a faint floor, so the dark visor is glass with depth, not a hole at 0
    ec = nt.nodes["Principled BSDF"].inputs["Emission Color"]
    esrc = ec.links[0].from_socket
    lvl = nt.nodes.new("ShaderNodeMix")
    lvl.data_type = 'RGBA'
    lvl.blend_type = 'MULTIPLY'
    lvl.inputs[0].default_value = 1.0
    nt.links.new(esrc, lvl.inputs[6])
    val = nt.nodes.new("ShaderNodeValue")
    nt.links.new(val.outputs[0], lvl.inputs[7])
    add = nt.nodes.new("ShaderNodeMix")
    add.data_type = 'RGBA'
    add.blend_type = 'ADD'
    add.inputs[0].default_value = 1.0
    nt.links.new(lvl.outputs[2], add.inputs[6])
    add.inputs[7].default_value = (0.006, 0.008, 0.011, 1.0)
    nt.links.new(add.outputs[2], ec)
    for f, v in ((1, 0.0), (EYES_ON, 0.0), (EYES_FULL, 1.0), (BLINK - 1, 1.0), (BLINK + 4, 0.55), (BLINK + 11, 1.0), (N, 1.0)):
        key_socket(val.outputs[0], f, v)
    # the blink: the eye picture is pressed flat about its middle, then lets go
    div = next(n for n in nt.nodes if n.type == 'MATH' and n.operation == 'DIVIDE' and abs(n.inputs[1].default_value - 2 * BL.EYE_HALF_H) < 1e-5)
    src = div.inputs[0].links[0].from_socket
    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = 'MULTIPLY'
    nt.links.new(src, mul.inputs[0])
    nt.links.new(mul.outputs[0], div.inputs[0])
    # keyed by the eye's height (1 / factor), a key a frame: easing the factor itself shut the
    # eyes in two frames and popped them open in one, a snap, not a soft blink
    heights = (1.0, 0.86, 0.60, 0.30, 0.10, 0.07, 0.09, 0.20, 0.42, 0.66, 0.85, 0.96, 1.0)     # frames BLINK-1 .. BLINK+11
    key_socket(mul.inputs[1], 1, 1.0)
    for k, hgt in enumerate(heights):
        key_socket(mul.inputs[1], BLINK - 1 + k, 1.0 / hgt)
    key_socket(mul.inputs[1], N, 1.0)
    bezier_tree(nt)
    for name, delay in (("glow", 5), ("glow_soft", 5), ("thruster", 9), ("thruster_core", 9), ("lamp_accent", 12), ("latch", 12), ("paddle_edge", 14)):
        m = bpy.data.materials.get(name)
        if not m:
            continue
        s = m.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"]
        v = s.default_value
        for f, x in ((1, 0.0), (EYES_ON + delay, 0.0), (EYES_FULL + delay + 6, v), (N, v)):
            key_socket(s, f, x)
        bezier_tree(m.node_tree)
    # her eyes light the visor's rim and the belts a little
    d = bpy.data.lights.new("EyeGlow", 'POINT')
    d.color = BL.CYAN[:3]
    d.shadow_soft_size = 0.2
    eg = bpy.data.objects.new("EyeGlow", d)
    sc.collection.objects.link(eg)
    eg.location = (0.0, -0.30, eye_z - 0.05)
    for f, v in ((1, 0.0), (EYES_ON, 0.0), (EYES_FULL, 0.42), (BLINK - 1, 0.42), (BLINK + 4, 0.2), (BLINK + 11, 0.42), (N, 0.42)):
        d.energy = v
        d.keyframe_insert("energy", frame=f)
    # a small lift of the head as she wakes
    h = rig["head"]
    for f, hx in ((1, 0.10), (EYES_ON + 4, 0.10), (EYES_FULL + 14, 0.0), (N, 0.0)):
        h.rotation_euler = BL.godot_rot(hx, 0, 0).to_euler()
        h.keyframe_insert("rotation_euler", frame=f)
    gset.bezier(h)
    # camera
    cam = gset.camera("Cam", 65.0, clip=(0.1, 50.0))
    for f, y in ((1, -2.75), (N, -2.70)):          # the storyboard's 5 cm push-in, eased
        cam.location = (0.0, y, eye_z - 0.04)
        gset.aim(cam, (0.0, 0.2, eye_z - 0.09))
        cam.keyframe_insert("location", frame=f)
    gset.bezier(cam)
    sc.view_settings.look = 'AgX - Base Contrast'
    sc.view_settings.exposure = 0.7
    return sc


def held(f):
    """The frame whose render frame f shares: nothing moves in 1-29, 65-66 and 77-120."""
    return f        # the camera moves now: every frame is its own render


def main():
    res = tuple(int(x) for x in arg("--res", "960x540").split("x"))
    samples = int(arg("--samples", "12"))
    out = os.path.join(gset.SCRATCH, "s7")
    os.makedirs(out, exist_ok=True)
    sc = build(res, samples)
    anim = "--anim" in sys.argv
    frames = list(range(int(arg("--from", 1)), int(arg("--to", N)) + 1)) if anim else [int(x) for x in arg("--frames", "1").split(",")]
    times = []
    import shutil
    for f in frames:
        p = os.path.join(out, ("f_%04d.png" if anim else "test_%04d.png") % f)
        if anim and os.path.exists(p):
            continue
        src = held(f)
        if anim and src != f:
            q = os.path.join(out, "f_%04d.png" % src)
            if os.path.exists(q):
                shutil.copyfile(q, p)
                continue
        sc.frame_set(f)
        sc.render.filepath = p
        t = time.time()
        bpy.ops.render.render(write_still=True)
        times.append(time.time() - t)
        print("[shot] s7 frame %d  %.1f s  %s" % (f, times[-1], "" if anim else gset.stats(p)), flush=True)
    if times:
        print("[shot] s7: %d frames, mean %.1f s, max %.1f s" % (len(times), sum(times) / len(times), max(times)), flush=True)


if __name__ == "__main__":
    main()
