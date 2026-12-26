# Incinerator detail study · 48

[All five levels](../../../production/chest48lo_levels.jpg) · [Press detail](../../../production/chest48lo_piston.jpg) · [Bale intake](../../../production/chest48lo_press.jpg)

From the first level down to the fifth, the left column shows the game’s current assembly. The right column shows the light pieces joined on those same nodes. These are 2× crops of the 62° Verdance chase view at 7.25 m. The close comparison pairs the high and low press. The Low press retains the feed hoses, orange cylinder, steel seals, bright piston and black hazard rail.

| Tier | Original | Low | Existing far |
|---|---:|---:|---:|
| Core | 5,660 | 1,408 | 424 |
| Twin | 6,424 | 1,510 | 496 |
| Plasma | 6,504 | 1,578 | 496 |
| Core Press | 7,932 | 2,014 | 684 |
| Fusion | 7,956 | 2,026 | 684 |

Give the 14 reduced parts the same names as Near with the suffix `_low`. Use Near’s UV rules and the shared yard maps. Choose one level. The common twin body still needs the corresponding painted shell on levels 2–5. Include the fixed press from level 4. Keep Body joined to two surfaces with a separate cache key for the light assembly. Keep Induction and Hearth separate with the current plasma and fire overrides. Leave Ram at its own original pivot. Retain the existing far assembly for distance.

The private Godot test used the lead’s level builder, mouth and collision, then substituted the Low meshes. All five levels went from 1.4 to 3.3 and back to 1.4 on intake. Reduced motion held 1.4. The press returned to 1.95 m from 1.35 m. Local geometry checks sampled 601 positions per stroke and 480 bale approaches across both press levels, two ram heights and two bale shapes. No intersections were found in these tests. The live selector still needs the Low choice for the bin.
