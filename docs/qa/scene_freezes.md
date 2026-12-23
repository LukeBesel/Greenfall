# Freezes in scenes and at finds

23 Dec 2026, from an hour of play on the second MacBook (2019 Intel, Radeon Pro 5300M, Low, commit d29a05307) with `--hitch` and stack samples.

## What stopped the game

| On the MacBook | Cause | Now |
| --- | --- | --- |
| 3.1 s in the 25% core scene | `Cine.open_stage()` built the whole film stage in one frame: ark, vault and garden. The scene shows only the garden. Nearly all of the time went into thinning the vault's plants (`AssetLib.lite`), as the stack sample says too. | Only the garden is built, a piece a frame, while the first shot plays |
| 0.65 s right after it, 18 draw pipelines | The stage had MSAA 2x. Godot makes pipelines ahead only for the project's own antialiasing (none), so a view with another kind makes each one in the frame that first draws it | No MSAA on stages opened in play: FXAA, and 1.4x the resolution on High and Ultra |
| 5.6 s at a hat find | `systems/glim/glim_fabric.gdshader` was on no list | Prepared after loading, with its vertex format |
| 0.97 s, 19 draw pipelines | The same MSAA fault in Lumi's radio portrait (`ui/receiver_avatar.gd`) | 1.4x the resolution instead of MSAA |

The Homecoming and "the Cradle answers" scenes opened their stage the same way and use the new path too. The Homecoming vault is built while the rocket docks. The 50% and 75% core steps don't open a stage. The opening film is unchanged: its stage is built behind the loading screen.

## Measured in the cloud (no graphics card, so not Mac figures)

Longest frame while the stage is built (`tools/scene_freezes/bench.tscn`, headless):

| Scene | In one go | In pieces |
| --- | ---: | ---: |
| Core 25% | 1,120 to 1,220 ms | 51 to 64 ms |
| Homecoming | 1,170 to 1,190 ms | 119 to 129 ms |
| The Cradle answers | 108 to 114 ms | 57 to 59 ms |

First picture on software Vulkan, Forward+, Low:

| | Before | After |
| --- | ---: | ---: |
| Garden, draw pipelines | 18 | 0 |
| Radio portrait, draw pipelines | 4 | 0 |
| A cloth hat | 3,540 ms, 1 surface pipeline | 32 ms, 0 |
| The wind-up hat | 2,927 ms, 1 surface pipeline | 28 ms, 0 |

The garden before gives the MacBook's own count (18 draw, 18 special). Pictures of the garden and the portrait, old and new, look the same.

## Every find and cosmetic

`tools/scene_freezes/find_audit.tscn` builds all 190: hats, curiosities, keepsakes, relics, CDs, the old television, robot extras, Lumi's parts and looks, Juno's designs. It found 21 shaders or vertex formats that nothing prepared; now none. `-- --write` adds what a new one needs, and `tests/test_finds_ready.gd` fails when one is missing.

All of it is in the parts that are made in play, 8 s after loading, one at a time (`later_shaders`, `later_materials` and the new `later_layouts`). The loading lists are unchanged, so the loading screen has nothing more to wait for.

## Not done

- Not measured on a Mac.
- The biggest frame left in the Homecoming (about 125 ms here) is the merge of one plant's parts.
- These views still set their own MSAA, so the first opening of each makes its pipelines on the spot: `ui/globe_view.gd`, `system_map.gd`, `lumi_preview.gd`, `model_preview.gd`, `design_preview.gd`, `treasure_shelf.gd`, `builder_panel.gd`, `to_be_continued.gd`, and `story/verdance_ending.gd`'s stage. `ui/robot_picture.gd` is in PR 239.
- The museum's own meshes are not in the check.
