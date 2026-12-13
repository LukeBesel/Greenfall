# Sun on the Landing Yard and its streets

The waterfront references have a clear wet sheen, a legible path between piles and quiet areas where the direct sun is blocked. The test question was whether an approaching player could see the marks in the pad and where a building cut off the sky.

## Street and gutter

Each town generates a 320 × 320 single-channel image from the final building rectangles. One pixel covers one metre. The 100 KiB image serves both streets and sidewalks. High and Ultra sample along the reflected ray over nearby pools, up to 12 taps. Looking into an open street leaves a sky reflection. Looking toward a building cuts it down. Low and Medium skip this tracing. All presets keep the same sweep, contact shadows and regrowth.

This approximates the building silhouette. It omits moving actors, projecting balconies and small props. The patch boundary follows the aggregate and fades its fine variation with distance. The water normal stays flat.

The December 12 OpenGL check used four real three-floor town blocks, seed 4471 and the production sky and paving in a 960 × 540 test scene. From three angles, the same six frames with the tracing switch off and on kept gaps visible over the streets and muted the wall-facing side of the gutter. The fixture holds the four buildings and sky fixed. It has no playable crew or surrounding city. Frame times on software graphics vary too much to infer the effect on a gaming GPU.

## Pad

The pad test used the 21 m start mesh, real workbench and sky. The camera looked along the sun axis from nine metres away, 3.5 m high. All three wet finishes used the same paint, joints, contact and camera. For comparison the table gives the percentage of pixels above luminance 208 out of 255 in the same 860 × 284 crop beginning at (50, 232).

| Local day fraction | Prior | Intermediate | Selected |
| --- | ---: | ---: | ---: |
| 0.295 | 3.2% | 2.9% | 1.7% |
| 0.712 | 3.0% | 2.8% | 1.0% |
| 0.335, close inspection | 0% | 0% | 0% |

The selected finish spreads the reflection and keeps the worn slab boundaries in view. It adds no lighting pass. The fixed-angle comparison retained 7, 68 and 61 draws across the three views. Hardware frame rate and outdoor readability on a handheld remain to be measured.

`tests/test_street_shading.gd` checks the generated roof heights, open landing yard, image size, material sharing, quality changes and isolation from the bridge. It also covers the wet daylight handoff, removed pieces and cleaned trail.

## From the curb

In the same four-block setup, the lower panes of a shop on the sunlit side of the road looked like white paint. The sky probe had no opposite building in it. Turn to the right from the high street view and compare the first shop under the blue canopy.

- In a new block, the glass now shows the brick back wall, a nearer empty counter and cupboards. Walking past moves the layers separately. The top rail and three panes stay put. The roller shutter still covers any part of the window it extends across.
- After cleanup the shelf fills and the shutter rises. The warm interior light still needs planting and dusk. The near facade kits use the same room shader behind their glass.
- The five scallops and piping follow the edge of the canopy regardless of street direction. Cloth fits the existing block detail batch. The sloped sheet still uses its original shape. The hanging edge now uses 40 triangles instead of ten. The support points and building seed are unchanged.

The 960 × 540 High OpenGL checks used one camera at walking height and another looking along the street. The comparisons used the original buildings and textures, then controlled the block life and evening light inputs. These are art checks. The crew progression and restoration tests run separately. See [shopfront checks](../../tests/test_shopfronts.gd) for the four compass directions, shelf clearance and continuity of the street layout.

## After lifting one can

[Old contact map](../progress/street_edges_before.png) · [Updated contact map](../progress/street_edges_after.png)

These 800 × 450 OpenGL close-ups use a small street scene with the same paving, sun, camera, can pickup, and five remaining objects. The first image uses the old stamp routine, the second uses the updated routine. Both use the same updated street material. The shadow under the box, bottle and bag should stay in place when the can leaves. The bright patch of washed pavement can extend under them.

The swept channel matched for every texel. The old contact channel fell from the five objects’ expected sum of 1,616 to 191 after lifting the can. The new one retained 1,616 and went to zero after lifting the other five pieces. In an initial comparison both pictures used the new map. Repeating with separate texture bindings isolated the difference. The new image matched the normal in-place texture update pixel for pixel.

When Lumi walks around a bulky piece, the trail now starts again on clear ground. The old continuous line crossed 3.2 m of ground the scoop had skipped in the movement test. Taking the item instead keeps a continuous stroke. A new squeeze checks the mouth again even during the previous 100 ms check interval.

There is one texture sample for both channels. A 91-cell synthetic street with 18,200 items covered all 1,850 small item centers inside the sample window. On this shared machine a full redraw of the map in one loop took a median of 11.9 ms, up from 8.8 ms in 13 alternating samples. During play the map redraw is split over frames with a 1.2 ms budget. Unchanged cells do no new contact work. This test does not measure GPU frame rate.
