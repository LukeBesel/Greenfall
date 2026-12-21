"""S2 LIMB key art: Verdance from high orbit just after sunrise, the ark small against the lit edge.

  python3 s2_limb.py [OUT.jpg] [WIDTH] [SAMPLES]

Honest note: the lamp that lights the crescent stands about 13 degrees higher than the sun disc that is drawn at the
limb. With both at the limb the lit crescent would be a hairline and no land would show.
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import orbit_common as C
from mathutils import Vector, Matrix

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(C.SCRATCH, "key_limb.jpg")
W = int(sys.argv[2]) if len(sys.argv) > 2 else 1920
SAMPLES = int(sys.argv[3]) if len(sys.argv) > 3 else 160
PLANET_ROT = tuple(math.radians(float(v)) for v in os.environ.get("ROT", "62,0,128").split(","))
R = 6000.0; D = 2.0 * R
ALPHA = math.asin(R / D)
LENS = 85.0
PHI = math.radians(float(os.environ.get("PHI", "-11")))            # the sun's place along the limb, left of centre

sc = C.reset(W, W * 9 // 16, SAMPLES)
C.planet(R, rot=PLANET_ROT, haze=float(os.environ.get("HAZE", "0.24")), seg=384 if W >= 1920 else 192, detail=0.6, cloud_detail=0.3)


def limb_dir(above, phi):
	a = ALPHA + math.radians(above)
	return Vector((math.sin(a) * math.sin(phi), math.cos(a), math.sin(a) * math.cos(phi)))


cam_pos = Vector((0, -D, 0))
aim = limb_dir(1.9, 0.0)
cam = C.camera(cam_pos, cam_pos + aim * 1000, LENS)
C.sun(limb_dir(float(os.environ.get("SUNUP", "19")), PHI), float(os.environ.get("SUN", "15")), (1.0, 0.88, 0.74), 0.6)
C.sun((0.3, -1.0, -0.2), 0.035, (0.62, 0.74, 1.0), 20)             # starlight on the night side: readable, not lit
# the sun itself: a small hard disc just clear of the limb (seen by the camera only)
sd = limb_dir(0.42, PHI)
disc = C.prim('sphere', "sun_disc", C.mat_emit("sun_disc", "#fff1dc", 900.0), loc=cam_pos + sd * 4.0e5,
	scale=(2 * 4.0e5 * math.tan(math.radians(0.13)),) * 3, seg=32)
for a in ("visible_diffuse", "visible_glossy", "visible_transmission", "visible_volume_scatter", "visible_shadow"):
	setattr(disc, a, False)
# the ark: small, in front of the lit edge in the right third, drifting left
ark = C.ark(detail=0.6, tex_w=4096)
ad = limb_dir(-0.75, math.radians(11.5))
ark.location = cam_pos + ad * 980.0
ark.rotation_euler = (math.radians(-12), math.radians(6), math.radians(205))
C.star_world(cam, 5.0, 0.35, 0.5)
C.render(os.path.join(C.SCRATCH, "s2_limb.png"))
from bpy_extras.object_utils import world_to_camera_view
sv = world_to_camera_view(sc, cam, disc.location)
warm = (1.0, 0.86, 0.68)
C.finish(os.path.join(C.SCRATCH, "s2_limb.png"), cam, OUT, bloom=0.14, lift=0.024,
	glows=[(sv.x, 1 - sv.y, 0.012, 0.75, warm), (sv.x, 1 - sv.y, 0.04, 0.30, warm), (sv.x, 1 - sv.y, 0.13, 0.10, warm)])
