# Planet 1 art in progress

These are original, editable mesh and material sources. Keep them out of the game importer. The approval queue is in [the art log](../../../ART_LOG.md). Source files here do not count as separate submissions.

## Editable sources and remaining work

Recheck the lead’s current assets and mount points before export. The last check used Godot 4.7.2. Keep the existing in-game Lumi and Juno unchanged. All seven approved workers use the crew atlas. Keep that atlas independent of the yard machines.

| Source folder | What to reopen | Status and integration |
|---|---|---|
| [field](field/README.md) | Lightest field meshes | The original atlases, material, collision and landmark meshes stay in use. |
| [mid](mid/README.md) | Worker light meshes, face sockets and eye bindings | Use the approved pivots. See the art log for status by role. |
| [workbench](workbench/README.md) | Five near meshes plus five matching far meshes | Submitted in slot 46. Retain the repair animation. The source includes the revised far drawer pulls. |
| [bay](bay/README.md) | Shell, pad, switched indicators and a far assembly | Submitted in slot 47. The source includes the raised plate, service hardware and lamp details. See the placement checks in the log. |
| [incinerator](incinerator/README.md) | Twenty shared parts covering five chest drop-off tiers | Submitted in slot 48. Retain the live mouth, ram and intake events. See the tested lift path and light comparison. |
| [charger](charger/README.md) | Deck, coil post and signal cap at three levels of detail | Submitted in slot 49. Retain the point light, charge field and label. Keep only the post solid. |
| [signal](signal/README.md) | Four mast levels, four Low, four far and two optional signs | Submitted in slot 50. Leave the pulse, data-controlled sign and interaction volume with the game. |
| [shop](shop/README.md) | Display, entrance, interior, pavement and apartment | Display 51, entrance 52 and apartment 53 share the 2K Quay sheet. Check paving 54 at the kerb, then room 55 at an entrance without a shutter or pots. |
| [factory](factory/README.md) | Mill window and freight door | Use the same building sheet. Verify against the current factory wall grid and windows. |

All five yard machines share the same textures. The building studies need a separate shared trim sheet and must replace existing surfaces. Preserve the original openings and the current building count. Keep each far mesh below 600 triangles.

## How to read the mesh files

Each NPZ is a ZIP of standard NumPy arrays. Open with NumPy’s `load` using `allow_pickle=False`. These files preserve the original authored positions, part groups, material masks and smoothing instructions before the GLB bake. They contain no executable code. The raster previews show construction only. See the art log for the latest gameplay views and lighting checks.

| Key | Meaning |
|---|---|
| `v` | XYZ in metres, Y up. Use the local coordinates as supplied. |
| `f` | Zero-based triangular vertex indices, counterclockwise. |
| `mat` | Per-face material and sRGB tint. An optional suffix after @ picks the tile or custom mark. |
| `angle` | Per-face crease threshold in degrees. Split at material boundaries too. |
| `pid` | Per-face solid ID for isolating pieces. |
| `uv` | Buildings only. Three pairs per triangle in metres across a 3 m swatch. V grows down. The JSON next to each file groups part ranges. |

## Materials

For the yard use one shared sheet for the five machines. The geometry separates paint, machined steel, copper, rigid plastic, rubber, wood, cloth, concrete, screen glass and powered strips. Add sparse wear at exposed edges, darken joints and hand grips, and keep lettering out of the far meshes. Store colour, tangent-space normal and packed occlusion, roughness and metallic maps. Use `compress/high_quality=false` for every new texture. Check alignment on the unlit and lit states.

The building material study is in `quay_fields.npz`. The ten existing fields have one six-channel uint8 array named `FIELD_rgborm` containing sRGB plus linear occlusion, roughness and metallic, and a signed 16-bit `FIELD_relief` array in micrometres. Bake normals from height in metres before packing. Each field covers 3 m. Allow 12 px of dilated padding inside each edge. Brick is 1,000 px across before padding. The others are 488 px.

The finished 2,048² sheet uses four columns of 512 px. Brick fills the left half of the first two rows. The right half holds limestone and plaster above paint and timber. Row three contains paving, floor, iron and bronze. Row four contains leaf, stem, glass and fittings. The first three fields on that row are in `quay_extra.npz`, with the same encoding. Keep mass colour and contact shading in linear vertex colours. The material references in each GLB import enable this in Godot. The generated model and the shared files in [assets/buildings](../../../../assets/buildings/) are the runtime copies. Keep the editable archives here.
