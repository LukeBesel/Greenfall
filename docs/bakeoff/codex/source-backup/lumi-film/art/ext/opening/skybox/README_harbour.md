# skybox: dusk over the harbour

- `dusk_harbour.exr`: 2048x1024 equirect, half float, ZIP, linear Rec.709, scene-referred (sun disc about 5.5, sky 0.1 to 1.2).
  Painted in numpy by `source/harbour/harbour_sky.py` (kind `dusk_gold`): no photo, no HDRI.
- `dusk_harbour_preview.jpg`: tone-mapped preview.

It is the same sky as the key art (the paintings use it at 8192 wide). The sun is at u = 0.953, 6.5 degrees up, in a gap
of the cloud deck. The lower half is a dim placeholder for the ground and sea.
Orientation: made for Blender's Environment Texture lookup (`u = 0.5 - atan2(y, x) / 2pi`); in Godot turn the sky so the
bright spot lines up with the sun light. Remake at another size or sun azimuth:
`python3 -c "import harbour_sky as H, math; H.SUN_AZ = math.radians(197) + math.pi; H.save_exr(H.make_sky('dusk_gold', 4096), 'out.exr')"`
