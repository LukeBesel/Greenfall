"""Joins the frames in DIR into contact_sheet.jpg (uses Blender's own image code, no other library).

    python3 contact_sheet.py DIR
"""
import os
import sys

import bpy
import numpy as np

D = sys.argv[1] if len(sys.argv) > 1 else "."
NAMES = ["crash_town_wide", "crash_town_low", "crash_town_door", "harbour_quay", "harbour_high", "harbour_slip"]
TW, TH, PAD, COLS = 640, 360, 12, 3
rows = (len(NAMES) + COLS - 1) // COLS
W = COLS * TW + (COLS + 1) * PAD
Hh = rows * TH + (rows + 1) * PAD
sheet = np.zeros((Hh, W, 4), dtype=np.float32)
sheet[..., :3] = 0.03
sheet[..., 3] = 1.0
for i, n in enumerate(NAMES):
    p = os.path.join(D, n + ".jpg")
    if not os.path.exists(p):
        continue
    im = bpy.data.images.load(p)
    im.scale(TW, TH)
    px = np.empty(TW * TH * 4, dtype=np.float32)
    im.pixels.foreach_get(px)
    px = px.reshape(TH, TW, 4)
    c, r = i % COLS, i // COLS
    x0 = PAD + c * (TW + PAD)
    y0 = Hh - (PAD + (r + 1) * TH + r * PAD)  # Blender rows run bottom-up
    sheet[y0:y0 + TH, x0:x0 + TW] = px
out = bpy.data.images.new("sheet", W, Hh)
out.pixels.foreach_set(sheet.ravel())
sc = bpy.context.scene
sc.view_settings.view_transform = "Standard"
sc.render.image_settings.file_format = "JPEG"
sc.render.image_settings.quality = 86
out.save_render(os.path.join(D, "contact_sheet.jpg"), scene=sc)
print("wrote contact_sheet.jpg")
