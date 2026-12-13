# Anvil pad walks and unloading

I flew from Cinder Gate to sites 1 through 9 in order and returned to Cinder Gate. This was a headless development build with a fresh isolated Anvil slot, seed 4471, all sites at level 1. The route used the full flight animations. It selected the destinations directly and supplied one seven-unit test bale before boarding each time. It did not earn those flights or collect the cargo in the field.

After each automatic touchdown save I waited six physics ticks, then supplied movement through the player's input source. Lumi walked away from the cockpit, onto the sale scale, to the bin and workbench, then back to the ship. At the bin, outside the scale's radius, I put one loose unit of metal in the compartment and let the bin take it. No jumps, position changes or direct payment calls were used for the walk.

## First pass

All ten landings kept the carried bale and each scale credited it once at its local rate. Every bin cleared the compartment and counted one loose unload. Every bench came within interaction range. The largest distance from Lumi to the intended exit was under 1 mm on touchdown and under 14 cm after walking back.

| Stop | What the route met |
| --- | --- |
| Cinder Gate | The depot body deflected the line to the bin. Lumi made it both ways. |
| Coilworks through Barge Cut | No movement contacts on the recorded paths. |
| The Pour | Lumi reached everything. The separate flight check found a solid over part of the pad. |
| Old Smelt | The bin, lamp post and smelter frame deflected the walk. Lumi reached each target and returned. |
| Tallstack | The landing and sale positions were **inside the tower's concrete base**. Walking and getting paid both worked inside the hollow collision mesh. The lamp post and depot deflected the walk. |

## Yard placement

On a separate tilted globe I sampled the collision surfaces on a half-metre grid at levels 1 and 5. At Tallstack both the old pad and exit had tower geometry about 89 m overhead. Testing just the space around Lumi had missed the enclosed yard. The tower remains in place and the yard now lies east of it, with its pad at site coordinates (17, 0, −2). At The Pour the pad now sits at (−6.5, 0, 7), on the dry side of the furnace.

The [site tests](../../../tests/test_hub_sites.gd) compare the destination before streaming with the built pad, check the deck, sky, exit and landmark approach and place all five yard spots on real collision geometry. Tallstack also checks that recovery is limited to positions inside the old foundation.

At both sites, levels 1 and 5, the deck was within 2 cm of the expected height. Rays through the pad centre, exit and corners of 4 m and 10 m squares found no overhead collision up to 150 m. The suite passed 17 tests and 380 assertions.

## Continue and the new route

I started a new process, selected Continue on the title screen and loaded a copy of the Tallstack checkpoint made before the move. Lumi stood within 1 mm of the new exit carrying the original bale. The rocket and interaction marker both matched the destination. The scale paid 2.1875 and the bin paid 0.40625, each once. Lumi came within 1.29 m of the workbench and 1.74 m of the tower controls, brushed the parked hull on the way back and reached the exit within 14 cm.

From there I flew to The Pour. The closest approach over the town was 11.4 m. Lumi stepped off within 1 mm of the expected exit and walked to the scale, bin and workbench without any collision. On the way to the furnace controls Lumi slid along the parked hull, got within 1.77 m of the controls and made it back to the ship. The next flight to Old Smelt reproduced the earlier contacts and successful walk. No cone blocked a walk between the ship and a bench.

On the flight back to Tallstack the least clearance was 10.2 m. The test flagged a second sale at this depot. I had expected `Depot.cashed` to start at zero on each visit. It counts sales at that depot for the whole session. Rechecking the log by site gave two arrivals with one bale each and cumulative counts of one and two. Each sale added exactly 2.1875 to the wallet and one to `cubes_cashed`, leaving no carried bale. I changed the walk check to compare the count before and after the sale.

Finally I started a fresh process and selected Continue on a copy of the new touchdown save at The Pour. The rocket was on its pad and Lumi was within 2 mm of the exit with one bale. The scale and bin each paid once. Passing 4.5 m to the left of the pad centre cleared the hull in both directions. Lumi got within 1.28 m of the bench, 1.74 m of the furnace controls and 14 cm of the exit. The movement check recorded no contacts on this walk.
