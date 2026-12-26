"""Scratch: the round-3 ark in its states from a few cameras. python3 look1.py OUTPREFIX"""
import os, sys, math, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../space")); sys.path.insert(0, HERE)
import bpy
from mathutils import Vector
import orbit_r1, ark3
O = orbit_r1.load(w=int(os.environ.get("W", 640)), spp=16, seg=32)
sc = O.sc; sc.cycles.use_adaptive_sampling = False
A = ark3.build(O)
O.sun_lamp(Vector((-0.75, 0.25, 0.35)), 6.0)                       # low, from behind-left: a rim
O.sun_lamp(Vector((0.2, 0.1, -1.0)), 1.2, (1.0, 0.84, 0.68), 120)  # planetshine
O.sun_lamp(Vector((0.6, -1, 0.4)), 0.12, (0.6, 0.7, 0.9), 40)
cam = O.make_camera(34); cam.data.clip_start = 0.1; cam.data.clip_end = 5000
V = {"a03": ((40, 30, 6), (-2, 0, 2.5), 34), "a07": ((17, -36, 15), (1, -3, 4), 42), "side": ((60, 0, 3), (0, 0, 2), 40)}
S = {"calm": dict(), "alarm": dict(alarm=1.0, power=0.8), "hurt": dict(alarm=0.6, power=0.35, thrust=0.0, breach=True, craze=1.0, fire=1.0, garden=0.3)}
for v in sys.argv[2].split(","):
	for s in sys.argv[3].split(","):
		pos, tgt, fov = V[v]
		cam.data.lens = 12.0 / math.tan(math.radians(fov) / 2)
		O.look(cam, Vector(pos), Vector(tgt) - Vector(pos))
		ark3.set_state(A, **S[s])
		sc.render.filepath = sys.argv[1] + v + "_" + s + ".png"
		t0 = time.time(); bpy.ops.render.render(write_still=True); print("RENDER", v, s, "%.1f s" % (time.time() - t0), flush=True)
