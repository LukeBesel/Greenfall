# Planet 1 art in progress

These are original, editable mesh and material sources. Keep them out of the game importer. The approval queue is in [the art log](../../../ART_LOG.md). Source files here do not count as separate submissions.

## Editable sources and remaining work

Recheck the lead’s current assets and mount points before export. The last check used Godot 4.7.2. Keep the existing in-game Lumi and Juno unchanged. All seven approved workers use the crew atlas. Keep that atlas independent of the yard machines.

| Source folder | What to reopen | Status and integration |
|---|---|---|
| [workbench](workbench/README.md) | Five near meshes plus five matching far meshes | Submitted in slot 46. Retain the repair animation. The source includes the revised far drawer pulls. |
| [bay](bay/README.md) | Shell, pad, switched indicators and a far assembly | Submitted in slot 47. The source includes the raised plate, service hardware and lamp details. See the placement checks in the log. |
| [incinerator](incinerator/README.md) | Twenty shared parts covering five chest drop-off tiers | Submitted in slot 48. Retain the live mouth, ram and intake events. See the tested lift path and light comparison. |
| [charger](charger/README.md) | Deck, coil post and signal cap at three levels of detail | Submitted in slot 49. Retain the point light, charge field and label. Keep only the post solid. |
| [signal](signal/README.md) | Four mast levels, four Low, four far and two optional signs | Submitted in slot 50. Leave the pulse, data-controlled sign and interaction volume with the game. |
| [shop](shop/README.md) | Display, entrance, interior, pavement and apartment | Complete the shared building textures. Check joined rows in the game for both growth states. |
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

For the planned 2,048² trim sheet, use four 512 px columns. Brick fills the upper left two columns over the first two rows. Limestone and plaster finish row one. Paint and timber finish row two. Row three is paving, floor, iron and bronze. Row four is leaf, stem, glass and fittings. **Leaf, stem and glass are missing.** Test the tint multipliers, texture repeats, UV seams, normals and alpha ordering on adjacent pieces before considering an export.
