# Large junk at the Low distance switch

These editable sources reconstruct the last 80 triangles on the indicated Godot ArrayMesh. They use the existing colour, normal and packed ORM maps in the matching `assets/junk/` folder. Do not change the in-game GLB, collision or any higher detail level when revising this mesh.

Open each compressed NumPy archive with pickling off. The arrays are right-handed Y-up positions `v` in metres, normals `n`, normalized texture coordinates `uv` with a top-left origin, tangent and handedness `t` and zero-based counterclockwise triangle indices `f`. Keep coincident positions split at texture and shading seams. For Godot, swap the last two indices of every face. Rebuild the welded shadow indices at the same switch distances. To check the fit, compare the standing and tipped looks on a road and on open ground.

- [cart_80.npz](cart_80.npz) · Trolley, slot 29. Check the four casters, diagonal braces, upper corners and the middle rail from both sides.

- [car_80.npz](car_80.npz) · Estate car, slot 28. Check the open cabin, motor, glass notch and rear wheel hubs with the body upright and tipped.

- [fridge_80.npz](fridge_80.npz) · Fridge at the cell edge, slot 31. Both shelf heights, forked door pulls and the back of the condenser stay aligned in the four looks.

- [dumpster_80.npz](dumpster_80.npz) · Dumpster at the cell edge, slot 32. Keep the sloping skirt, skid contacts, front ribs and dark openings at opposite ends of the same fork sleeve.

- [washer_80.npz](washer_80.npz) · Washer at the cell edge, slot 30. Check the open hinge, moulded drum seal, partly pulled tray and the stamped flutes on each side.

- [tangle_80.npz](tangle_80.npz) · Demolition tangle at the cell edge, slot 33. Check the open arch behind the folded zinc, the pipe mouth and the hooked bar crossing the sheet.

- [crt_80.npz](crt_80.npz) · CRT monitor at the cell edge, slot 34. Inspect the punctured glass, exposed circuit board and copper lead in both rotations.

- [tower_80.npz](tower_80.npz) · Computer case at the cell edge, slot 35. Compare the tipped drive, empty side, exposed card and crease in the metal cover.

- [hatch_80.npz](hatch_80.npz) · Hatchback at the cell edge, slot 36. Check the recessed blue glass, the surviving lens and the gap beneath the bent tailgate.
