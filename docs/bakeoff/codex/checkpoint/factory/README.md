# Quayside mill • frozen preproduction meshes

Two original ground-floor 3 × 3 m Verdance FAC modules. Each has ruined and overgrown states, each supplied as full detail and a deliberate gameplay proxy. The geometry, tags, measured bounds and quick lens checks are ready for the production material pass. The current JPEGs are private geometry previews. The owner still needs in-engine PBR renders before review.

| Stem | Full triangles | Proxy triangles | Matched FAC slot |
|---|---:|---:|---|
| mill_window_ruined | 3,683 | 579 | window_tall_large_01 |
| mill_window_overgrown | 4,696 | 588 | window_tall_large_01 |
| mill_door_ruined | 4,079 | 577 | door_centered_large_01 |
| mill_door_overgrown | 4,686 | 592 | door_centered_large_01 |

## Files and shading

Each `_0.npz` is full detail and each `_1.npz` is its distance proxy. Keys match the storefront source package. Positions `v` are metres, `f` is indexed triangles, `pid` is the source part number, `angle` is a smoothing cutoff in degrees, `mat` is a string per triangle and `uv` is per-triangle corner data shaped (F,3,2). All coordinates fit a single [0,3] × [0,3] m field. Map UVs to the appropriate 3 × 3 m atlas cell, U right and V down. On the front brick face U = X+3, V = 3−Y, matching courses across bay edges. The local wood-grain axis runs along U. Each sidecar JSON maps group names to [first PID, exclusive end PID, triangle count].

`type:sRGBhex@field[:modifier]` follows the shop package. Opaque fields use brick, limestone, timber, fittings, iron and bronze. Break up repeated tint across same-field painted planks, exposed soldier bricks and oxidized mounting plates using the recorded colours. The mechanical switch lens and brass lock stay subdued. The lamp has a stained warm diffuser and a physical cage. It needs no point light.

Use two-sided shading on the one-layer window glass tagged `@glass` and on ivy leaves tagged `@growth:leaf`. The leaf vein runs from (1.5,3) at the root to (1.5,0) at the terminal point. Stems are closed solids tagged `@growth:stem`. Atlas glass is clear enough to retain the room backing. The fan and opening cutouts have no backing pane.

## Alignment and gameplay

Both origins are at the exterior street-right foot. Width runs toward −X, +Y is up and +Z is outside. Tile X −3…0, Y 0…3, pitch exactly 3 m. The left module in the paired preview is the window and the right module is the door. With door pivot (0,0,0), use window pivot (−3,0,0). Keep existing transforms unmirrored. The optional FAC rainwater pipe fits the unobstructed 215 mm band at either edge. The built-in hopper, folding hoods and cornice remain with the lead.

The shopfront model uses a separate walkable interior. These are closed factory bays supporting the existing solid building footprint. Preserve that collider. If a standalone test rig needs collision, use one box per bay with dimensions (3,3,0.33) m and centre (−1.5,1.5,−0.165). This covers the masonry to the room backing. Do not add colliders to the fan, glass, hardware, leaves, plinth or sill. If the lead wants separate structural test colliders, the door alternative comprises two jambs (0.70,3,0.207) centred at (−2.65,1.5,−0.1035) and (−0.35,1.5,−0.1035), a header (1.60,0.80,0.207) centred at (−1.5,2.6,−0.1035) and a closed leaf blocker (1.60,2.20,0.20) centred at (−1.5,1.10,−0.10). Those are alternatives to the single full box, never additional duplicates.

Window backing stops at Z −.236, including the motor. Door backing stops at −.207. The FAC room panel at −.330 and dark core at −.350 remain clear. Exterior relief including vines is at most .183 m. The window’s single glazing envelope matches the source accessor to 0.1 mm in all exports, X −2.465…−.535, Y 1.170…2.9647, Z −.1677. The original 0.75 m high outer plinth remains below that window, with no overlap. Keep it absent beneath the door. The door throat is X −2.30…−.70, Y 0…2.20, measured from the wall polygon. The borrowed dimensions are from the recorded FAC source and placement code. All geometry is original.

For `CityView` preserve the correspondence between wall and insert suffixes. Suggested new wall groups are `Shell` on the window and `Wall` on the door. The remainder are removable inserts for restoration, including the cable tied to the extractor. Retain the procedural decision to suppress damaged inserts and repair them later. Avoid stacking the runtime factory ivy cards over the new physical ivy. Existing town code calls `AssetLib.lite` with 600 triangles divided among surfaces. Every proxy is under 600 triangles total. To avoid a further per-surface resimplification, pass each authored proxy through as-is, or supply the glass, foliage and opaque sections as distinct one-surface meshes in the batch. Reserve full meshes for close inspection.

## Geometry checks

The original alignment check covered all 256 ordered adjacent module pairs at four rotations. Glass and leaves are the only open surfaces. The image paired_lens.jpg compares the raw near and far geometry with provisional colours. Repeat the comparison with the actual in-game camera.
