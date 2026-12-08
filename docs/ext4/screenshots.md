# Greenfall store screenshot plan

Capture actual gameplay at 1920 × 1080 or larger, with the shipping renderer and normal exposure. The first three images in the gallery should explain what you pick up, who helps, and what ground looks like after the work. Favor a clear silhouette and one action per frame. Keep a HUD-on version of the crew-at-work shot and Nell's real shelf UI. World-only frames may use the game's photo mode or its HUD toggle.

| Shot | Place | Time | In frame |
| --- | --- | --- | --- |
| 1 | Bellford, neighborhood beside Landing Yard | Late golden hour | Work-height three-quarter view. Lumi is picking up a recognizable can on the near edge of the clear strip. Keep the near-bank houses in the top half, and patches of old pavement and trash in the same light. The Wend is a separate frame: its center is about 205 m from the pad on #60. |
| 2 | Bellford, repaired Wend bridge | Warm early evening | View along the river at an angle to the deck. Fit both abutments and the near-bank repair joint into the frame with Lumi crossing. The far-bank buildings provide scale. Keep this about Lumi reaching the other side until crew routing over the deck is verified. |
| 3 | Garden Row | Late sun after the failed launch | Camera at the height of the landing legs. Lumi and a clear way to the pad in the foreground, folded gear and one worn panel in the middle distance. Let the damaged ship and surrounding garden carry the story without a word of overlay. |
| 4 | Verdance, Keepsakes shelf | Soft late afternoon | Open Nell's tin rocket and the normal object note. Keep the familiar tin shape large in the menu. Use an early discovery and leave her final letter and the ending for play. |
| 5 | Ochre, The Fallen Wheel | A dry afternoon with low light | Look across the wheel and one terrace wall, with a Sand Sifter's drum actively turning and a Haul Bug taking a bale. Grab one HUD-on variant while there is enough clean ground in view to see what the two robots did. |
| 6 | Tidewell, North Quay | After an afternoon shower | Mangrove roots, rain-dark boards, and a Dredger lifting a dripping clamshell grab from the shallows. Let the water show what was just cleared. |
| 7 | Tidewell, Coral Reach | The end of golden hour | Shoot along the edge where clear water meets the reef. Keep a dirty fringe and a clear shallows patch on the same exposure. The readable difference is the coral and sand beneath the surface. |
| 8 | Rime, Hot Springs | Low afternoon sun | A warm trace along the boardwalk rail, steam over the pool, and a Frost Plow beside the uneven line between cleared and frosted ground. Use the small suns and the ice as the main sources of light. |
| 9 | Anvil, Coilworks | Copper dusk | The sawtooth roof and Gantry Crane behind the Scrap Cutter's broad tracks. Put a clean brick strip and the next pile of steel in the same warm side light. |
| 10 | Anvil, Barge Cut | Blue hour | Lumi under one work lamp with the ore loader above the canal. If the Keeper's post is live on a return visit, include its dish and light. Leave still water between the camera and the next dock. |

## Capture order and readiness

1. Open with **1** for Lumi and the cleanup action, **5** for the crew, and **7** for visible change in the world. Follow with the bridge, Dredger, Rime, and Anvil frames. Place the wreck and keepsake later in the gallery so the opening set reads as gameplay.
2. On Bellford, use the real repaired deck and a current save. Capture **3** only when the failed launch lands at Garden Row in that build. Recreate **4** in the actual Keepsakes screen with the build's current font and interface scale.
3. For later worlds, confirm the specialist design and the named site's land or water model exist together in the capture build. A preset that supplies a close-up of a robot is suitable for framing checks. For store finals, use a camera angle and action players can actually see.
4. Export without prompt overlays, debug text, artificial debris, title slates, or logos. Check late frames at 320 px wide so Lumi and the tool still read in the gallery strip. Keep the source commit, save, camera mode, resolution, time preset, and raw capture alongside the review contact sheet.

## Wend bridge framing check

On Bellford at `ecbb27f`, this 1280 × 720 compatibility-renderer check produced a usable side reference for shot 2. Both ramps and the far-bank street are visible through the bridge arch. Lumi is small from this far back, and ground-level direction markers survive the HUD toggle. For the store frame, move the play or photo camera nearer the near-bank abutment and get a side view of Lumi on the deck with those markers out of frame.

Run from the #60 checkout with a graphical display. Use the existing in-game world for this check. Wait for the loading screen and warm-up to finish before taking the frame. In the software-rendered run, 62 seconds caught the loader and 160 seconds caught the actual scene.

```sh
capture_dir=$(mktemp -d)
godot --path . --audio-driver Dummy --rendering-method gl_compatibility \
  --rendering-driver opengl3 --resolution 1280x720 -- \
  --fresh --orbit --no-intro --quality=0 --no-hud --time=0.72 \
  --bellford-at=bridge --bellford-view=side --bellford-fix \
  --shot="$capture_dir/wend-side.png" --shot-delay=160 --quit-after=171 \
  --save-dir="store_ref_wend_$(date +%s)"
```

[Store capture hooks](../steam/TRAILER.md) · [Bellford and the Wend](https://github.com/LukeBesel/Greenfall/pull/60) · [Steam store graphical asset rules](https://partner.steamgames.com/doc/store/assets/rules)
