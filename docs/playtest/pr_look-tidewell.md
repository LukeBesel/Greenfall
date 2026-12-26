Requested by Lucas

# Tidewell: the sea round the piers, and the far shacks checked

## The far shacks (PR 355), checked in code

- **Pop: yes, repaired.** When Lumi came near a shack, a pier or any other piece of the outskirts, and again when the ground round it came clean, the piece was missing until the mesh of its other build was made. Now the build that is there stays until then.
- **Float: the house no, its steps yes, repaired.** The stilts always reach the ground. The steps ended in the air where the ground falls away in front. They now go on down.
- **Sink: no.** No porch lies under the ground.

## New

- **White water** laps at piers, boats, channel marks and rock: a thin line and a loose lace that drifts out. Dim and grey-green until the water is clean.
- **Wet timber:** piles and the hulls afloat have a dark wet edge that rises and falls, weed at the waterline, and boards at a pier's sides that a wave has wetted and that dry again. Wrecks stay as they were.
- **Buoys, small boats, net floats and pontoons ride the water**, each to its own beat. Wrecks and boats on land lie still.
- **Lamps in the evening sea:** the lit lamps of restored piers, channel marks, sea marks and work boats throw a long broken streak on the water at dusk and by night.

## What it costs

- The riding and the wet edge are lines in the outskirts' own shader: no new shader, no draw call.
- White water and lamps are two meshes, so two draws at most, whatever stands there. At most 48 pieces, only near the camera.
- Low: white water to 26 m instead of 48 m, no mirrored lamps. Medium: four lamps. High and Ultra: eight.
- Two small unshaded shaders are new. They are made ready soon after the start, for just the kind of vertices they are drawn with (`later_shaders` and `later_layouts`). Whether the first sight of them still costs a moment is not measured.
- No code moves anything each frame. New patches of water are cut in steps of about a millisecond a frame.

## Files

- `planet/planets/tidewell/sea_looks.gd`, `sea_foam.gdshader`, `sea_lamps.gdshader`: new
- `planet/planets/tidewell/outskirts_field.gd`, `outskirts_meshes.gd`
- `data/planets/tidewell/preload.json`: the two shaders (outside the looks files, four lines)
- `tests/test_tidewell_shacks.gd`, `tests/test_tidewell_sea_looks.gd`: new

## Reviewed by a second helper

- The newest `team/update-one` is merged in. Both had changed the kit's shader for the outskirts and the shader list; the outskirts' shader now takes the shared kit code from its new file.
- The two new shaders were made ready only for a plain box, not for the meshes they are drawn with. Now they are, and a test checks it.
- Read for what else could go wrong: nothing here is solid, so nothing stands on a race course; everything is a child of the outskirts and goes with it; nothing already in the world changes its layers; Low mirrors no lamps.

## Tested

Asked for, no result yet, so nothing here has been run: test_tidewell_sea_looks, test_tidewell_shacks, test_tidewell_outskirts, test_tidewell_coast, test_tidewell_variants, test_shader_preheat, test_planet_files.

## UNTESTED

- **The look.** Nobody has seen any of this drawn: not the foam, the wet edge, the riding, the lamps, nor the scanned buoy under the outskirts' shader.
- Frame times, on any computer and any preset.
- The storm's swell over the white water.

**One place to look:** a restored pier on a clean shore between two bases, at dusk, from the beach beside it: foam at the piles, the wet edge, the lamp's streak, and a channel buoy riding behind it.

🤖 Generated with [Claude Code](https://claude.com/claude-code)
