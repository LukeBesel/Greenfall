# Tidewell working harbour

The editable models in `tidewell.mjs` are original Greenfall designs. Their labels and fittings use the in-house transfer sheet from `art/salvage_decals.gd`. The deck material reuses the diffuse and ARM maps for [Poly Haven Rusty Metal 02](https://polyhaven.com/a/rusty_metal_02) (CC0) already in `art/vendor/polyhaven/textures/rusty_metal_02/`. The left halves of the comparison pairs use CC0 meshes already in `art/vendor/polyhaven/models/`. The list of mesh IDs in order is in `tidewell_review.mjs`. Only original geometry goes into the new GLB.

Use Node 22.2 or later in this folder. Run `node tidewell.mjs` and then `node tidewell_review.mjs` to make the mesh library, inspect it, draw both proof sheets and compare each piece to its old slot. These offline sheets approximate the finish.

| Left | Centre | Right |
| --- | --- | --- |
| Crab pot | Mended net | Channel buoy |
| Broken porthole plate | Parted hawser | Fish box |
| Sheared propeller | Longline tub | Skiff bow |

Only the globe replaces models. The net and the tub share the old plastic can slot. The box and the bow share the wooden crate slot. Each pair splits the original weight evenly, keeps the volume and consumes one draw. The boots retain their existing size limit. The district table, drifting objects, rafts and water remain independent.
