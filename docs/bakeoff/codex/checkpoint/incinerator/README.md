# Landing yard incinerator for slot 48

The yard's chest station is `YardArt.bin_body(level)` in systems/camp/yard_art.gd. On Verdance it takes the loose contents of Lumi's chest and then the bales. Lumi's own chest, the scale head, the intake pad, the guide beacon and the distant outpost's different skip are unchanged.

Original procedural geometry in metres, Godot +Y up, +Z faces out into the yard, ground origin between the feet. All `bin_*.npz` use metalkit V/F structure (`v,f,mat,angle,pid`), CCW triangles and per-face colour tags. No third-party art, signs or brand assets.

## Assembly

Choose a single level. All listed meshes sit at local identity under the existing `CoreChamber` named `CoreIncinerator`, except both ram variants, which sit at (0, 1.95, 0). Keep the original four contact names Body, Induction, Hearth and Ram. Load each group once. In levels 2–5 the neutral Body part, the selected shell and optional stationary press bridge can be merged offline as long as the optional level switch remains available.

- L1 Core uses `bin_body_core`, `bin_induction_core` and `bin_hearth_core`.
- L2 Twin and L3 Plasma use `bin_body_twin`, `bin_shell_teal`, the matching `bin_induction_l2` or `bin_induction_l3`, and `bin_hearth_twin`.
- L4 Core Press adds `bin_press_teal` and `bin_ram` to the Twin assembly and uses only `bin_induction_l4` for the light.
- L5 Fusion replaces both teal pieces with `bin_shell_cream` and `bin_press_cream` and the light with `bin_induction_l5`. Body, ram and hearth stay as for level 4.
- L1 far uses `bin_far_core`. L2–4 far use `bin_far_teal`. L5 far uses `bin_far_cream`. For levels 4–5 only, also mount `bin_press_teal_far` or `bin_press_cream_far`, and `bin_ram_far`. The far body includes a small cyan and amber cue. It can be merged into one surface if it uses vertex colour and no real emission.

Set `Induction.material_override` to the instance's `root.plasma`, retaining the live intake tween, intensity, audio, cash event and reduced motion option. Keep the separate orange `Hearth` override. Teal #388687 and the warm white final shell #d9d1c4 follow YardArt's own tier colours. A sealed diamond socket on +Z, a seven-bed glowing hearth, the level’s exact count of illuminated bank strips, clamped cables, elongated jaws and visible bronze recirculation lines give each upgrade a purpose.

## Checked dimensions and assembly counts

| Level | Near | Far | Collider width × height × depth in m | Mouth y |
|---|---:|---:|---|---:|
| Core | 5,660 | 424 | 0.96 × 1.25 × 1.02 | 1.43 |
| Twin | 6,424 | 496 | 2.60 × 1.45 × 1.60 | 1.65 |
| Plasma | 6,504 | 496 | 2.60 × 1.45 × 1.60 | 1.65 |
| Core Press | 7,932 | 684 | 2.60 × 2.80 × 1.60 | 1.65 |
| Fusion | 7,956 | 684 | 2.60 × 2.80 × 1.60 | 1.65 |

Preserve the BinBody box, its placement and the original fill at (0,.36,0), scale (.19,.1,.19). The front port reaches 135 mm past the nominal box like the existing socket. Rear hardware reaches 53 mm past and side hardware 27 mm. The press axis sits at local z = −.531 to clear the largest bale. Keep the 1.95 → 1.35 → 1.95 m stroke. The hollow sleeve and moving ram had zero contacts at 601 tested positions per LOD. Every mesh passed closed and positive-volume checks. The 20 visual meshes share the yard PBR maps. Import the three box proxies only for standalone tests. During play keep just the Depot box for the active tier. The ram meshes already have their origin at the start of the stroke. The .npz files store the ram relative to that origin.

In the Twin housing the two graphite rails on the forward rim are cold at level 2. Plasma energises the scuffed rim above the two refractory cassettes at level 3. The two press upgrades keep both rails. Each step powers one additional strip on either side of the central socket. The induction mesh for each tier contains all these lights, driven by one material. The far mesh folds the lights into its single surface. The steel header, orange hydraulic sleeve and clamp cups carry through at distance. The two early JPGs in this folder show the original blocking. Use the gameplay images in the art log when checking the finished meshes.

## For the lead

The live Depot._swallow arc would clip these rims. On the Verdance anchors the pad is (−3.3, 0, 0) in the bin frame. A full bale starting at (−3.3,.34,0) contacted the L1 lip on 10 of 64 sampled positions and the wide lip on 7. No script edits made. The trial kept the final drop and mouth in place. In local space set V = mouth + (0,.205,0). Start mid at V, preserving the start's X if |X| > |Z|, otherwise preserving the start's Z. For t from 0 to 1, lerp start to mid with smoothstep(0,.37,t), then that point to V with smoothstep(.37,1,t). Complete the slerp to the aligned facing over the first phase. Use the existing final tween to mouth minus .5 m. Zero triangle contacts for 1,320 sampled trajectories of 64 positions each, across all five full meshes and the three unique far assemblies, including both press endpoints, full and overstuffed envelopes, twelve starts and five orientations. Numerical tests only.

## Camera and intake brightness

The [follow-camera views](../../production/incinerator48_game.jpg) use Verdance's real start, camera and player. The [material comparison](../../production/incinerator48_pulse.jpg) uses the same tier 3 chamber and light tween twice. First row uses current settings. Second row uses a proposed darker base, tested locally on Low with the Compatibility renderer. Set only the chamber's `plasma.albedo_color` to `Color("#05282a")` and `plasma.emission` to `Color(0.21, 0.415, 0.456)`. Leave the orange heat channel, sound, 1.4 to 3.3 to 1.4 multiplier, timing and reduced-motion handling intact. The tier and intake views use this proposed material. Treat it as a lighting trial for the lead. Measured on the captured JPEGs, 355 cyan pixels in a fixed 147 × 70 patch across the socket and cassettes averaged 195 then 196 in the stock test and 170 then 203 in the trial (8-bit Rec. 709 luma, rounded). These are relative measurements from the two Low renders. No runtime change ships here.

The gameplay shots use a temporary mesh swap. The staged 0.55 m bale sits on the proposed lift path at mouth + (0, 0.205, 0). Keep the original guide beacon and pad. Leave the emission meshes off beyond the distance switch.

## Low study

See the [editable Low study](low/README.md) for geometry, placement and comparison renders. These sources are separate from the approved game model.
