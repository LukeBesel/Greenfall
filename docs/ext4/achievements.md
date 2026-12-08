# Greenfall achievements

Forty proposed achievements, eight per world. Keep the conditions visible in the collection. Use the campaign's permanent clean fraction for planet milestones, and count crew cleanup alongside Lumi's. None of these require a deadline, a streak, a particular time of day, or an event bonus.

For an achievement that replaces an existing one, preserve the old unlock and Steam ID. Read permanent progress from the right planet slot and award missed milestones quietly on load, as the existing achievement system does. A condition marked **Record** needs a saved event or total. Award it from the action that actually happened, once per world and event, and avoid trying to infer it from a current balance. Site names are player-facing. In code use the stable hub ID, or a site ID until a hub ID is assigned.

## Verdance

| Name | Description | Condition |
| --- | --- | --- |
| Where the Pod Landed | Leave a clear patch beside the crash yard. | One cleared hex in Landing Yard. Reuse the first-clean achievement slot if the Verdance opening is its guaranteed first opportunity. |
| Across the Wend | Repair Bellford's bridge and reach the other bank. | **Record** the first far-bank arrival after a player traversal of the repaired deck. A legacy slot without Bellford has no eligible deck to cross. |
| One Light in the Yard | Get Glim working again. | Save flag `glim_repaired`. |
| All on the Same Shift | Let the first crew take a bale from trash pile to scale. | **Record** a crew-produced bale cleared and sold at one Verdance base, with a Scoopie doing the cleanup and a Haul Bug delivering. |
| Back on Its Feet | Get the damaged rocket back in flying shape. | **Record** the first completed repair after the failed launch at Garden Row, when that sequence is wired. |
| In the Order They Fit | Fit the recovered pieces to Verdance's long-range rocket. | The campaign rocket has thrusters, hull plates, power cell, fuel, and star chart fitted. Use persistent rocket-part state after #61 is integrated. |
| Kept for Nell | Find all six of Nell's belongings. | The six entries in Nell's existing Treasure shelf are found. The later-world collectible proposals aren't part of the set. |
| Up to the Cradle | Finish the cleanup on Verdance. | Verdance reaches the campaign's fully clean state. |

## Ochre

| Name | Description | Condition |
| --- | --- | --- |
| A New Kind of Pay | Sell a bale for Glass. | At least one bale is sold on Ochre. Use the local bale-sale stat, which keeps its internal key when the money name changes. |
| What the Drum Kept | Give a Sand Sifter a patch to clear. | **Record** a Sand Sifter completing a cleanup task in an Ochre region. |
| First Pit Road | Wake The Fallen Wheel and Bench Cut. | Ochre's `fallen_wheel` and `bench_cut` both reach the wake level. |
| Water Downhill | Bring Spring Terraces back into use. | Wake `spring_terraces`. |
| Both Suns | Get the mirrors working at Mirror Field. | Wake `mirror_field`. Evaluate the repaired receiver state if it is saved separately from the base. |
| Off the Haul Road | Wake the two outlying bases at Slag Dunes and Sun-Glass Flats. | Wake both optional hubs, `slag_dunes` and `glass_flats`. |
| A Little More While You Were Away | Return to Ochre and see what the crew cleared. | **Record** a return with a positive permanent cleanup gain applied by the away crew. Time spent with the game closed doesn't contribute. |
| Down to the Pit Floor | Finish the cleanup on Ochre. | Ochre reaches the campaign's fully clean state. |

## Tidewell

| Name | Description | Condition |
| --- | --- | --- |
| Salt at the Scale | Sell three bales for Salt. | Three bale sales in the Tidewell slot, matching its early mission. |
| Out of the Shallows | Bring trash up from Tidewell's seabed. | **Record** a Dredger completing one submerged cleanup task. |
| More Room on the Pans | Rebuild Saltpan Landing for a larger crew. | `saltpan_landing` reaches level 3. |
| Where They Planted the Mangroves | Get North Quay's pump working. | Wake `north_quay`, the quay-pump hub. |
| Back Across the Channel | Reopen Old Ferry Dock. | Wake the optional `ferry_dock` base. |
| Bell and Beacon | Wake Coral Reach and Bell Moorings. | Wake both `coral_reach` and `bell_moorings`. No requirement to hear an audio cue. |
| Across to Rime | Leave Tidewell for Rime. | Record the first successful campaign arrival on Rime via Tidewell's unlocked route. The direct-start tool isn't a campaign arrival. |
| A Quiet Radio | Finish the cleanup on Tidewell. | Tidewell reaches the campaign's fully clean state. |

## Rime

| Name | Description | Condition |
| --- | --- | --- |
| A Line in the Frost | Open a first strip of ground at Drill Camp. | Clear a hex in Drill Camp's home region. |
| The Warm Blade | Put a Frost Plow to work. | **Record** a Frost Plow completing a cleanup task on Rime. |
| Lift the Ice | Clear the old drilling sites. | Wake the hubs assigned to Frozen Derrick and The Borehole. Bind these when hub IDs are assigned. |
| Warm Water Again | Bring the old bathhouse site back. | Wake the hub assigned to Hot Springs. |
| One More Load | Set up a working haul crew on Rime. | **Record** a Haul Bug selling a bale at a Rime scale. |
| Cabins With the Lights On | Wake every base on Rime's main route. | All configured Rime main-route hub IDs have reached the wake level. Wait for the main-route list before shipping this condition. |
| The Distant Yard | Leave Rime for Anvil. | Record the first successful campaign arrival on Anvil via Rime's unlocked route. |
| Steam on the Lake | Finish the cleanup on Rime. | Rime reaches the campaign's fully clean state. |

## Anvil and home

| Name | Description | Condition |
| --- | --- | --- |
| The First Casting | Sell a bale for Ingots. | At least one bale sold in the Anvil slot. |
| Fits in the Press | Put a Scrap Cutter to work on heavy metal. | **Record** a Scrap Cutter finishing a heavy-scrap task on Anvil. If the current job doesn't expose material class, require a completed cleanup task by the Cutter. |
| A Light at the Canteen | Bring Furnace Row back into use. | Wake `furnace_row`. |
| From the Mill to the Water | Restore Coilworks and Barge Cut. | Wake both `coilworks` and `barge_cut`. |
| The Cooling Circuit | Reopen Stillwater Towers and cool The Pour. | Wake both `stillwater` and `the_pour`. Use a separate furnace completion flag if the cooling sequence has one. |
| The Old Shift Route | Wake Anvil's two off-route works. | Wake both `old_smelt` and `tallstack`. |
| The Last Pour | Finish the cleanup on Anvil. | Anvil reaches the campaign's fully clean state. |
| Open the Doors | Bring the Cradle home. | The campaign homecoming completion is saved after all five worlds have reached their fully clean state. Award on the saved ending beat, including a film skip that completes it. |

[Existing achievement data](../../data/achievements.json) · [Five-world progression](https://github.com/LukeBesel/Greenfall/pull/57) · [Robot roles](https://github.com/LukeBesel/Greenfall/pull/66)
