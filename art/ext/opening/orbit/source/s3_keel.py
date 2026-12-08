"""S3 KEEL key art: under the ark's keel. One cradle has let go and its pod falls away toward the planet.

  python3 s3_keel.py [OUT.jpg] [WIDTH] [SAMPLES]
"""
import sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import orbit_common as C
from mathutils import Vector

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(C.SCRATCH, "key_keel.jpg")
W = int(sys.argv[2]) if len(sys.argv) > 2 else 1920
SAMPLES = int(sys.argv[3]) if len(sys.argv) > 3 else 192
R = 6000.0; ALT = float(os.environ.get("ALT", "230"))

sc = C.reset(W, W * 9 // 16, SAMPLES)
rot = tuple(math.radians(float(v)) for v in os.environ.get("ROT", "95,0,40").split(","))
C.planet(R, center=(0, 0, -(R + ALT)), rot=rot, haze=0.3, seg=384 if W >= 1920 else 192, detail=0.8, cloud_detail=0.5, detail_scale=3.0, night_glow=0.0008)
ark = C.ark(detail=1.0, tex_w=8192 if W >= 1920 else 4096, pods_missing=(1,))
kz = -C._prof(0) - 0.45
# the pod that was let go: a few metres down, turning a little, drifting aft
drop = float(os.environ.get("DROP", "5.4"))
p = C.pod(detail=1.0, number=2)
p.location = (C.POD_XS[1] - 0.5, 0.15, kz - 1.12 - C.POD_H - drop)
p.rotation_euler = (math.radians(7), math.radians(-5), math.radians(24))
# low sun from ahead and to the camera's side; the planet's warm light from below
C.sun((-0.55, -0.78, 0.30), 6.5, (1.0, 0.9, 0.78), 0.6)
C.area((2, 0, -70), (2, 0, 0), 120, 5.0e5 * float(os.environ.get("FILL", "1")), C.lin("#d8ad8c"))
C.sun((0.4, 0.6, 0.5), 0.05, (0.65, 0.75, 1.0), 30)
cam = C.camera((20.5, -4.6, kz - 2.6), (4.0, 0.4, kz - 5.5), 24.0, roll=math.radians(-2.0))
cam.data.dof.use_dof = True; cam.data.dof.focus_distance = 13.0; cam.data.dof.aperture_fstop = 5.6
C.star_world(cam, 2.4, 0.3, 1.0)
C.render(os.path.join(C.SCRATCH, "s3_keel.png"))
C.finish(os.path.join(C.SCRATCH, "s3_keel.png"), cam, OUT, star_exposure=2.2, bloom=0.08, milky_gain=0.3, min_flux=1.0, lift=0.014)
