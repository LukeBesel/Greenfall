"""Scratch look at the ark (round 2 livery) from a few sides. python3 look0.py OUTPREFIX"""
import os, sys, math
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "../space"))
import bpy
from mathutils import Vector
import orbit_r1
O = orbit_r1.load(w=640, spp=12, seg=32)
sc = O.sc
ark = O.build_ark(1.0)
for m in bpy.data.materials: print("MAT", m.name)
bpy.context.view_layer.update()
mn = Vector((1e9,)*3); mx = Vector((-1e9,)*3)
for o in bpy.data.objects:
	if o.type == 'MESH':
		print("OBJ", o.name, len(o.data.polygons), [m.name for m in o.data.materials])
		for c in o.bound_box:
			w = o.matrix_world @ Vector(c)
			for i in range(3): mn[i] = min(mn[i], w[i]); mx[i] = max(mx[i], w[i])
print("BB", mn, mx)
O.sun_lamp(Vector((0.6, -0.3, 0.6)), 6.0)
O.sun_lamp(Vector((-0.5, 0.3, -0.8)), 1.0, (1.0, 0.84, 0.68), 120)
cam = O.make_camera(40); cam.data.clip_start = 0.1; cam.data.clip_end = 5000
for name, pos, tgt in (("side", (70, 5, 12), (0, 0, 2)), ("q", (45, 45, 25), (0, 0, 2)), ("aft", (30, -60, 20), (0, -5, 2)), ("top", (5, 0, 80), (0, 0, 0)), ("under", (30, -30, -30), (0, 0, 0))):
	O.look(cam, Vector(pos), Vector(tgt) - Vector(pos))
	sc.render.filepath = sys.argv[1] + name + ".png"
	bpy.ops.render.render(write_still=True)
