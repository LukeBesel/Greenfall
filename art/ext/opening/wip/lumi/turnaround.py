"""Lookdev turnaround: five views of the re-shaded aurora.glb on a warm-grey studio cyc, 3-point rig.
python3 turnaround.py [--test] [--debug=chip|edge|ao|cav|grime|dust|scratch] -> ../lookdev_turnaround.jpg (2400x800)."""
import math
import os
import sys
import time
import bpy
from mathutils import Matrix
import lumi_common as L

test = "--test" in sys.argv
debug = ([a.split("=")[1] for a in sys.argv if a.startswith("--debug=")] + [None])[0]
W, H = (1200, 400) if test else (2400, 800)
sc = L.reset(W, H, samples=24 if test else 160)
mats = L.build_materials(debug=debug)
parts = L.load_parts(mats)

# five views like the concept sheet: front, 3/4, side, 3/4 back, back (he turns; the rig stays)
YAWS = [0, 40, 90, 140, 180]
SP = 1.16
HOVER = 0.10
for i, yaw in enumerate(YAWS):
    root = Matrix.Translation(((2 - i) * SP, 0, HOVER)) @ Matrix.Rotation(math.radians(yaw), 4, "Z")
    L.place(parts, root, tag="v%d" % i)
    L.hover_light(root, power=2.2)

# studio: seamless warm-grey cyc (floor + back wall with a swept fillet)
import bmesh
bm = bmesh.new()
prof = [(30.0, 0.0), (-2.0, 0.0)]
R = 2.0
for k in range(1, 13):
    a = math.radians(90 * k / 12)
    prof.append((-2.0 - R * math.sin(a), R - R * math.cos(a)))
prof.append((-4.0, 9.0))
vs = []
for x in (-12, 12):
    vs.append([bm.verts.new((x, y, z)) for y, z in prof])
for k in range(len(prof) - 1):
    bm.faces.new((vs[0][k], vs[1][k], vs[1][k + 1], vs[0][k + 1]))
me = bpy.data.meshes.new("cyc")
bm.to_mesh(me)
for p in me.polygons:
    p.use_smooth = True
cyc = bpy.data.objects.new("cyc", me)
sc.collection.objects.link(cyc)
cyc.data.materials.append(L.simple("cyc", "#7d7770", rough=0.55))

w = sc.world
w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = L.lin("#8a8580")
w.node_tree.nodes["Background"].inputs[1].default_value = 0.10

# 3-point rig, fixed to the camera: warm key high on camera left, cool fill on the right, warm rim behind
L.area("key", (4.2, 6.0, 4.6), (0, 0, 0.7), 4.5, 900, (1.0, 0.93, 0.84), size_y=3.0)
L.area("fill", (-5.5, 5.0, 1.8), (0, 0, 0.7), 5.0, 170, (0.80, 0.88, 1.0), size_y=3.0)
L.area("rim", (-2.5, -3.4, 3.4), (0, 0, 0.9), 7.0, 1100, (1.0, 0.86, 0.70), size_y=1.2, visible=False)
L.area("rim2", (3.5, -3.4, 2.6), (0, 0, 0.9), 6.0, 350, (0.85, 0.92, 1.0), size_y=1.0, visible=False)

L.camera((0, 40, 4.6), (0, 0, 0.70), ortho=SP * 5 + 0.02)
out = os.path.join(L.SCRATCH, "turn_%s.png" % (debug or ("test" if test else "final")))
t = time.time()
L.render(out)
print("render %.0f s" % (time.time() - t), out, L.stats(out))
if not test and not debug:
    from PIL import Image
    Image.open(out).convert("RGB").save(os.path.join(L.OUT, "lookdev_turnaround.jpg"), quality=91, subsampling=0)
