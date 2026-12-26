# Anvil casting line

The editable models in `anvil.mjs` are original Greenfall designs. Their labels and fittings use the in-house transfer sheet from `art/salvage_decals.gd`. The deck material reuses the diffuse and ARM maps for [Poly Haven Rusty Metal 02](https://polyhaven.com/a/rusty_metal_02) (CC0) already in `art/vendor/polyhaven/textures/rusty_metal_02/`. The left halves of the comparison pairs use CC0 meshes already in `art/vendor/polyhaven/models/`. The list of mesh IDs in order is in `anvil_review.mjs`. Only original geometry goes into the new GLB.

Use Node 22.2 or later in this folder. Run `node anvil.mjs` and then `node anvil_review.mjs` to make the mesh library, inspect it, draw both proof sheets and compare each piece to its old slot. These offline sheets approximate the finish.

| Left | Centre | Right |
| --- | --- | --- |
| Chipped crucible | Timber sand mould | Broken lift chain |
| Slag cake | Rejected gear blank | Bent ladle track |
| Forging tongs | Feeder belt | Seized return sheave |

Only the globe changes. The pot and cake split the old drum slot. The chain and tongs split the pump slot. The belt and sheave split the tyre slot. The new parts keep the old weights in total, volumes, pickup categories and draw count. All nine are modelled in their resting positions. The flat district and the landmark catalogue retain their old IDs.
