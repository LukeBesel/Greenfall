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

All of it is in the parts that are made in play, 8 s after loading, one at a time (`later_shaders`, `later_materials` and the new `later_layouts`). The loading lists got nothing new, so the loading screen has nothing more to wait for.

**The rocket** (24 Dec 2026). The first one stopped the game for 11.7 s on the 2019 MacBook, and for 3.6 s at the first lift-off on the lead's M5. Nothing of it is in the world until it is built, and nothing had prepared it. The audit builds it too now: new, crashed, patched, mended, Mk I to VII, and the dust and smoke of its first flight. `RobotsAhead` also draws the new one ahead, and reads its model on a thread.

## The first start

The first launch prepares 120 shaders before the build and waits 45 s for them at most. What isn't done by then is not skipped: it goes on beside the build. But the list was in no order, all shaders came before any pipeline, and so a wait that ran out could leave the ground or Lumi unprepared.

- **Order.** 85 entries that the first picture shows now come first, shader and pipelines both. The other 35 (`last` in `data/shader_preheat.json`) are hidden or away at the start and follow. They are about a quarter of the work.
- **Built twice.** Nothing is: an entry is one shader, and the title's are skipped the second time.
- **Never used.** 16 entries are not in the world at the start (18% of the work), for example the animals' fur and eyes. Most were put in on purpose, because they stopped the first walk. They stay, at the end.
- **What each costs:** `tools/scene_freezes/preheat_cost.tscn`. No single one stands out: the dearest, `kit_surface`, is 3%, and the ten dearest are about a fifth.

One first launch on software Vulkan: the first 85 took 30 s, the other 35 took 10 s.

## Not done

- Not measured on a Mac.
- The biggest frame left in the Homecoming (about 125 ms here) is the merge of one plant's parts.
- These views still set their own MSAA, so the first opening of each makes its pipelines on the spot: `ui/globe_view.gd`, `system_map.gd`, `lumi_preview.gd`, `model_preview.gd`, `design_preview.gd`, `treasure_shelf.gd`, `builder_panel.gd`, `to_be_continued.gd`, and `story/verdance_ending.gd`'s stage. `ui/robot_picture.gd` is in PR 239.
- The museum's own meshes are not in the check.
