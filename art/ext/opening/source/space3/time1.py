import os, sys, math, time
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../space")); sys.path.insert(0, HERE)
import bpy
from mathutils import Vector
import orbit_r1, ark3
O = orbit_r1.load(w=960, spp=12, seg=32)
sc = O.sc; sc.cycles.use_adaptive_sampling = False; sc.render.use_persistent_data = True
A = ark3.build(O)
O.sun_lamp(Vector((-0.75, 0.25, 0.35)), 6.0)
O.sun_lamp(Vector((0.2, 0.1, -1.0)), 1.2, (1.0, 0.84, 0.68), 120)
cam = O.make_camera(42); cam.data.clip_start = 0.1; cam.data.clip_end = 5000
O.look(cam, Vector((17, -36, 15)), Vector((1, -3, 4)) - Vector((17, -36, 15)))
ark3.set_state(A, alarm=0.6, power=0.35, thrust=0.0, breach=True, craze=1.0, fire=1.0, garden=0.3)
def go(tag):
	sc.render.filepath = "/tmp/gf3/space/time1_%s.png" % tag
	t0 = time.time(); bpy.ops.render.render(write_still=True); print("RENDER", tag, "%.1f s" % (time.time() - t0), flush=True)
go("base12"); go("base12_again")
sc.cycles.max_bounces = 3; sc.cycles.diffuse_bounces = 1; sc.cycles.glossy_bounces = 1; sc.cycles.volume_bounces = 0; sc.cycles.transparent_max_bounces = 6; sc.cycles.transmission_bounces = 1
go("lowb")
sc.cycles.denoising_prefilter = 'FAST'
try: sc.cycles.denoising_quality = 'FAST'
except Exception as e: print(e)
go("fastdn")
sc.cycles.use_denoising = False
go("nodn")
sc.cycles.use_denoising = True
for l in A.alarm_lamps: l.hide_render = True
go("noalarm")
