# Ochre haul road

The editable models in `ochre.mjs` are original Greenfall designs. The printed labels and fastener details use the project transfer sheet built by `art/salvage_decals.gd`. The shader reuses the existing diffuse and ARM maps from [Poly Haven Rusty Metal 02](https://polyhaven.com/a/rusty_metal_02) (CC0) in `art/vendor/polyhaven/textures/rusty_metal_02/`. No outside models or new textures.

In this folder, use Node 22.2 or later to run `node ochre.mjs` and then `node ochre_review.mjs`. This makes the packed library, checks the exported geometry and draws the two proof sheets. These offline views approximate the material.

| Left | Centre | Right |
| --- | --- | --- |
| Ore skip | Cable drum | Three-cone drill bit |
| Lamp helmet | Hauler half shaft | Excavator tooth |
| Torn sample sack | Punctured radiator | Cab lamp |

Ten entries in the globe mix use these nine parts. The two former tailings entries for broken glass and plastic can both yield the broken cab lamp. The helmet and sample sack use different slots that used to share one model. Keep the slot order, weights and volumes when editing. The reel, helmet and axle are already in resting poses, so tipping them again would put their weight on the cable, lamp or brake drum.
