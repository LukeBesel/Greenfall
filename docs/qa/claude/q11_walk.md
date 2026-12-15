# Anvil’s optional bases with cargo

The [Q11 flight check](q11.md) cleared the geometry at all eleven stops. With a bale aboard, **two flights sold it before landing**. The scale measured how far Lumi was from the centre of its plate in two dimensions. A shuttle directly above the plate counted as a customer.

## Reproduce

Use a fresh, isolated Anvil test slot in Godot 4.7.2 with seed 4471. Fly from Cinder Gate to sites 10 through 19 in order, then back to 0. Keep the flight animations enabled. The two legs to watch are Kiln Street to Bucket Bend and Lantern Court to Cinder Gate.

1. At the rocket, pick up one bale with a base value of 7. Record the local balance, `cubes_cashed` and the number of bales on Lumi’s stack.
2. Fly to the next base. After touchdown, wait six physics ticks and let `SaveManager.finish_write()` complete. Check the same values in the slot, including `orbit.lumi.cargo.carried`. With no working crew on this route, the balance and sale count should be unchanged and Lumi should still have one bale.
3. Walk onto the scale and check for exactly one sale. Walk to the bin, outside the scale, and deliver one loose unit of metal. Check that the chest empties and `junk_dumps` advances once. Walk into workbench range and back to the rocket exit.

I ran this headless using `--fresh --orbit --orbit-planet=anvil --no-intro --no-steam` in an isolated save directory. A test driver selected destinations with `OrbitSites.hop_to`, supplied the bale through `Patch.pick_up` and put the loose metal in the compartment at the bin. It steered Lumi through the movement input without jumps or teleports. It bypassed the campaign unlocks and field collection.

For a repeatable check without loading a globe, run the [intake tests](../../../tests/test_sale_feedback.gd) from the project root after import. They use the real boarding path, carry a bale and loose metal over a tilted yard, and leave a separate delivery on the ground. They also check the reach of the scale, recycler and conveyor on opposite sides of a planet.

```bash
XDG_DATA_HOME=$(mktemp -d) godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_sale_feedback.gd -gexit
```

All nine intake tests passed. With the depot resume, soak faults, stations, bale access and haul scale tests included, the run passed 39 tests and 370 assertions.

## Receipts

The test bin’s first sale raised the new slot’s balance to 35 for the starter upgrade. The isolated test starts in world slot zero. Each subsequent loose delivery paid 0.40625 and each bale paid 2.1875.

| Touchdown save | Balance | Bales sold | Bales carried | Loose deliveries |
| --- | ---: | ---: | ---: | ---: |
| Bucket Bend before the fix | 42.375 | 4 | 0 | 3 |
| Bucket Bend after the fix | 40.1875 | 3 | 1 | 3 |
| Cinder Gate before the fix | 60.53125 | 11 | 0 | 10 |
| Cinder Gate after the fix | 58.34375 | 10 | 1 | 10 |

On the repeat flight to Bucket Bend, the shuttle passed 13.19 m above Kiln Street’s scale and 1.49 m from its centre horizontally. On the way home it crossed Lantern Court’s scale at 12.82 m high and 1.46 m from centre. Both passed inside the old 1.7 m radius. Each early sale had already paid the full 2.1875. Existing saves keep that payment.

All eleven flights now left the wallet and sale count unchanged. Each touchdown save held one bale. Every scale paid once after Lumi walked onto it and every bin emptied the chest once. The eleven bale payments totalled 24.0625. Bin receipts including the starter payment added 36.875, for a final balance of 60.9375.

The parked ship and its interaction marker matched the pad at each stop. Lumi landed within 1 mm of the intended exit, approached every workbench within 1.32 m and walked back to within 13 cm of the exit. No collision was recorded at any of the ten optional yards. At Cinder Gate the depot body deflected the route to the bin and back into the lane. Lumi reached both without jumping. No yard moved.
