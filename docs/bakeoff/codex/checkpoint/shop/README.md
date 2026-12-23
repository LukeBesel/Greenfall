# Quay shop mesh handoff

Greenfall Cartesian metres. Origin at street-facing right foot of bay. Street +Z, up +Y, width along −X.
For a whole shop, place shop_window at (−3,0,0), shop_entry at (0,0,0), shop_room at (0,0,0), shop_walk at (−3,0,0) and (0,0,0). Use matching suffix _ruined or _overgrown. The two shells share a 3.000 m high, 0.288 m inward edge and <=0.250 m outward relief. The .json maps fitting names to [first pid, exclusive end pid, triangles].
NPZ keys v (V,3) m, f (F,3) vertex indices, mat (F) string, pid (F) solid number, angle (F) normal smoothing degrees and uv (F,3,2) face-corner surface metres. Each axis within [0,3]. Divide by 3 and map to the appropriate atlas field. U runs to screen right on vertical faces, V down. Along +Z, U = X+3 and V = 3−Y. Timber parts turn U to follow the grain. Codes are type:sRGBhex@field[:modifier]. Paint and wood colours are indicative multipliers to a common wood field with grain along U.
Glass (@glass) and leaves (@growth:leaf) are a single geometric surface each and need two-sided shading in engine. Front glass normals +Z. @growth:leaf maps the central vein from (1.5,3) at root to (1.5,0) at tip. All other parts are closed solids, allowing softening and metalness variation by tag.
Windows fit the current 3 m bay and may be rendered with the existing dark recess. Playable interiors require the lead to replace the present solid collision and remove the opaque backing/core and facade game meshes there. Retain the separate awning and street furniture systems.

Door reaches Z −1.0902 m behind the right reveal. All states and proxies leave a +Z to −Z swept aisle X −2.20…−0.66 m (1.54 m clear) from Y 0.023 to ≥2.135 m, giving 2.11 m headroom. The threshold itself sits 20 mm above local tile origin and bronze flutes extend to 21.5 mm. Opposite leaf was removed along with the old shop doors and one retained leaf stands open.
Player check against city_walk.gd BOX (1.10 × 0.95 × 1.00) and patch_model.gd's hover. In aurora.glb the head pivot Y=0.560 and crest reaches 1.411. Sprout reaches 1.276 m plus .17 fit. A tall antenna at anchor .66+head .56−.02 plus a .256 tip reaches 1.456 m. Add 0.04 float, 0.022 crest of idle wave, .05 maximum bob and 7% body stretch = 1.678 m conservative unladen standing hover. Extra full 19.2% stretch only would be ~2.00 m. No guarantee for stacks of bales, jumps or aerial vehicles. Lead should register an open collision hull for this kit.


Room footprint X −6…0, Y 0…3.0, Z −6…−0.288. Floor Y .020, runner y≤.025, overhead shades >2.2 m. The right entry opens onto X −2.2…−.66 through to Z −5.4 m. A cross aisle spans Z −3.18…−.98, in front of the counter and behind the window display. Suggested furnishing footprints follow. Do not replace them with a rectangular shell collider enclosing the room.

| Fixture | X extents | Z extents | Max height |
| Shelf | −5.75…−3.11 | −5.8…−5.12 | 2.64 |
| Counter and scale | −5.61…−2.65 | −4.02…−3.18 | 1.43 |
| Window display | −5.55…−3.33 | −.99…−.33 | 1.30 |

Hanging glass shades and ceramic tins take the @fittings field. The shop glass is a single layer. Rear wall exterior sees the reverse of the rear window, so two-sided transparent shading is required. Room sits behind the separate display/entrance pair, do not place the runtime faux interior backing or dark box core directly behind this real opening. Remove the room's perimeter solids selectively when extending the kit into a deeper shop. Roof cover and wall shells meet the Y=3 snap plane.


Walk spans X −3...0 m and Z 0…2.600 m to the carriageway. Each detached slab is bedded in a shared mortar course. Keep the curb group in place when the corresponding runtime lip is removed. The Road mesh in CityView overlaps the last .20 m at Y .030, so this lip begins at Z 2.384 and rises to .038 (cast drain bolts .040), below road marking height .045 m. The stone flags are near .020 m, joint rosettes peak at .125 m and take the regular @growth:leaf two-sided shading. Flat portal path between X −2.20 and −.66 excludes the taller weeds. No new paving collision needed. Preserve TownRoad dirt and dry-edge masking, and omit these replacement walk sections where dynamic shoreline cuts the existing walk.


Apartment pair shop_flat. Use one complete module per upper storey at multiples of 3 m, same origin as either street bay. X −3…0, Y 0…3, Z −.245…+.237. All four states/tier bounds for @glass match the APT source window_centered_double_01 accessor exactly in metres, X −2.570…−.430, Y .5678…2.0275, Z −.1344…−.0844. The open-wall aperture and the combined sashes, slatted shutter, zinc box, Juliet rail and vegetation make one family. Do not swap in the old insert alone. The guard is a shallow window guard, no raised deck. Keep the separate town fire escape system. Retain the existing room panel and solid core behind these upper storey bays. The patch of missing plaster exposes backing brick at the upper right.

| Stem | Ruined 0/1 | Overgrown 0/1 |
|---|---:|---:|
| shop_window | 3297 / 500 | 4189 / 632 |
| shop_entry | 3652 / 540 | 4694 / 634 |
| shop_room | 4183 / 558 | 4524 / 550 |
| shop_walk | 3450 / 504 | 3960 / 524 |
| shop_flat | 3385 / 523 | 4276 / 636 |

## Game exports

The original `_1` figures above describe an archived draft. The shipped sets below use `_0`, `_low` and `_far` in both states. Load just one mesh per placement. Positions are in metres. Each shares `quay.tres` for the opaque surface and, where needed, `quay_glass.tres` for glass. Use the supplied proxies directly, with both tint and normal strength unchanged. Bypass automatic mesh simplification and additional opacity fades. Keep one source of collision.

| Module | Ruined full / Low / far | Overgrown full / Low / far |
|---|---:|---:|
| `shop_window` | 3,297 / 845 / 577 | 4,189 / 1,079 / 593 |
| `shop_entry` | 3,652 / 932 / 580 | 4,694 / 1,182 / 592 |
| `shop_flat` | 3,385 / 861 / 551 | 4,276 / 1,085 / 598 |

## Entrance collision update

Use one set for every entrance state and distance. The named hulls are collision-only, in the same coordinates as the wall. DoorLeaf is the fourth convex box, for the part of the fixed leaf projecting into the room. For re-export use opposite corners (−0.650, 0.034, −1.092) and (−0.469, 2.122, −0.2875) m with the name `DoorLeaf-convcolonly`. It overlaps the HingePost by 0.5 mm in depth. The passage remains open along Z. Omit these proxies if the building remains sealed.

## Keeping the shadows across the street

In 51–53 the Far mesh carries contact shading in vertex RGB too. Reuse the Low colour at common points where the position, normal, atlas coordinates and paint agree. For unmatched vertices, sample the reduced geometry over 273 mm with 42 rays, excluding panes and leaf cards as occluders. Keep the foot darkening off the upstairs flat. Leave the glass tint, alpha and atlas untouched. The game files already contain these values.

## Balcony rails in slot 53

The four revised apartment Low and Far files preserve the full rail pattern. Retain the two-sided Quayside material. Thin curved strips, bands and pickets are single sheets. The feet and upper and lower rails carry their depth. Some caps inside masonry, posts and the shutter were omitted only where another convex solid enclosed the whole triangle by at least 1.5 mm. Preserve these openings on export. For smoothing, ignore edges with no matching opposite edge. The high-detail fittings, roughness, glass and the Wall proxy are unchanged.
