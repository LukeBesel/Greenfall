"""Material board: the procedural surfaces the two scenes are built from, in mid-morning light.

    python3 material_board.py OUT_DIR [--res 1600x760] [--samples 96]
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gf_kit as K  # noqa: E402
import bpy  # noqa: E402

a = sys.argv[1:]
OUT = a[0] if a and not a[0].startswith("--") else "."
opt = {"res": "1600x760", "samples": "96"}
for i, x in enumerate(a):
    if x.startswith("--") and i + 1 < len(a):
        opt[x[2:]] = a[i + 1]
K.HAZE.update(dist=5000.0, max=0.0)
K.reset(tuple(int(v) for v in opt["res"].split("x")), int(opt["samples"]))
K.sky(35.0, -50.0, horizon="#cfc4b8", zenith="#7f8ea6", clouds=0.35, strength=1.0, glow=0.5)
K.sun(35.0, -50.0, strength=3.2, col="#fff0d8", angle_deg=1.5)

SW = [
    ("ASPHALT, DAMP", K.m_asphalt(0.75)), ("PACKED TRASH", K.m_ground(0.5, -50.0)), ("BRICK", K.m_brick(0.0, "brick0.0")),
    ("QUAY SLAB", K.m_concrete("#8c7671", "quayslab", 0.9)), ("QUAY STONE", K.m_concrete("#75675f", "quaystone", 0.55)),
    ("SEA WATER", K.m_water("#3c4658")),
    ("SHELL WHITE", K.m_painted("#d9d2c4", "sw_shell", 0.5, 0.5, 0.5)), ("TEAL ENAMEL", K.m_painted("#6f8f84", "teal_enamel", 0.7, 0.6, 0.5)),
    ("SERVICE ORANGE", K.m_painted("#d9772b", "sw_orange", 0.4, 0.4, 0.5)), ("RUST", K.m_rust()),
    ("WET WOOD", K.m_wood(False, "sw_wood")), ("CARDBOARD", K.m_cardboard()),
]
floor = K.Mesh()
floor.box((60, 60, 0.1), (0, 0, -0.05), K.m_plain("board_floor", "#3b3634", 0.9, 0.0, 0.2))
floor.to_object("Floor")
ink = K.m_plain("board_ink", "#d9d2c4", 0.8, 0.0, 0.0)
for i, (label, mat) in enumerate(SW):
    col, row = i % 6, i // 6
    x = (col - 2.5) * 2.0
    y = row * 2.6
    z0 = row * 0.9
    m = K.Mesh()
    m.box((1.7, 0.22, 1.7), (0, 0, 0), mat)
    ob = m.to_object(label, 0.02)
    lean = math.radians(-32)
    ob.rotation_euler = (lean, 0, 0)
    ob.location = (x, y, z0 + 0.95)
    if row == 1:
        st = K.Mesh(); st.box((1.9, 1.2, z0), (x, y + 0.35, z0 / 2), K.m_plain("board_floor", "#3b3634", 0.9, 0.0, 0.2)); st.to_object("Step")
    cu = bpy.data.curves.new("T", "FONT"); cu.body = label; cu.size = 0.15; cu.align_x = "CENTER"
    t = bpy.data.objects.new("T", cu); bpy.context.scene.collection.objects.link(t)
    t.data.materials.append(ink)
    t.location = (x, y - 1.05, z0 + 0.012 if row == 0 else z0 + 0.012)
    if row == 1:
        t.location = (x, y - 0.2, z0 + 0.012)
    t.rotation_euler = (math.radians(20), 0, 0)
K.camera((0.0, -10.5, 6.6), (0.0, 1.0, 0.75), 33)
os.makedirs(OUT, exist_ok=True)
K.render(os.path.join(OUT, "material_board.jpg"))
