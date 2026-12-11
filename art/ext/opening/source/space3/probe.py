import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../space"))
import bpy
from mathutils import Vector
import orbit_r1
O = orbit_r1.load(w=64, spp=1, seg=16)
ark = O.build_ark(1.0)
dg = bpy.context.evaluated_depsgraph_get(); bpy.context.view_layer.update()
def cast(o, d):
	ok, loc, n, idx, ob, _ = O.sc.ray_cast(dg, Vector(o), Vector(d))
	return (tuple(round(c, 2) for c in loc), ob.name, tuple(round(c, 2) for c in n)) if ok else None
print("down grid (x,y)->z:")
for y in (-19, -17, -15.5, -14, -12, -8.5, -5, 0, 4.5, 10, 15):
	print(y, [(x, (cast((x, y, 50), (0, 0, -1)) or [(0,0,None), ''])[0][2], (cast((x, y, 50), (0, 0, -1)) or [0, ''])[1][4:9]) for x in (0, 3, 6, 9.6, 14, 20, 25, 27)])
print("up from below at x=0:", [(y, cast((0, y, -50), (0, 0, 1))) for y in (-12, -8.5, -5, 0, 5)])
print("breach ray:", cast((0 + 0.75 * 20, 4.5 + 0.35 * 20, 6.3 + 0.55 * 20), (-0.75, -0.35, -0.55)))
print("from aft at z:", [(x, z, cast((x, -60, z), (0, 1, 0))) for x, z in ((0, 2.6), (3, 4.9), (9.6, 1.7), (0, 6), (0, 9), (0, 11), (6, 8))])
