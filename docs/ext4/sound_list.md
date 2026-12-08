# Greenfall sound list

Build the palette from close, dry recordings of tools and materials. Give the five worlds different surfaces and weather, then let each robot's tool identify it. Keep machinery sounds close to the player and give each event time to decay before a similar take can repeat.

## Shared actions

| Cue | Sound |
| --- | --- |
| Lumi rolls and stops | A short rubber roll with a muted shell creak as weight comes off the drive. Match the contact surface. |
| Scoop and chest | One soft sleeve of air, a small material-specific impact, and a padded chest latch. Batch a handful of pickups into one sound. |
| Empty, press, and drop a bale | Loose pieces falling into a lined bin, a short loaded motor and a single settled weight. The bale drop should scale with mass. |
| Workbench and repair | Wood-backed tool contact, one turn of a ratchet, then the sound of the actual part taking load. |
| UI focus and confirm | A cloth-damped mechanical switch. Make focus quieter than confirm. Neither needs a pitched tone. |
| Clean boundary or collectible | Use the object’s own material: a tin settles, a card slides, paper folds. Keep the same confirmation readable on screen. |
| WREN and radio | A low, dry mic contact at the start of a radio exchange. Leave it off repeated lines in that exchange and give the subtitle its full read time. |
| Rocket departure and landing | Low pressure rising slowly, two landing feet settling, then falling away into the local wind. Fade the mix during a skip. |

## Planet beds and local effects

| World | Cue | Sound |
| --- | --- | --- |
| Verdance | Bellford and the Wend | River wash against stone, separately localized from the town's light air. Leave a gap in the bed under WREN. |
| Verdance | Street contact | Fine grit on brick, with a hollow change on loose paving and a slightly wetter tire near the bank. |
| Verdance | Wend bridge | A toothed lift taking strain, then the deck resting on stops. Crossing gives one quiet deck resonance. |
| Verdance | Garden Row after the crash | Wind on a bent panel and a slow cooling contraction. The yard has leaves and canvas in the same air. |
| Verdance | Clean verge and wildlife | Loose leaves, a brief bird at a distance, or a single landing in grass. Keep several seconds of quiet between calls. |
| Ochre | Pit wind | A dry pass along each terrace. Let a pause in the wind expose the closer granular texture. |
| Ochre | Dry ground and finds | Sand turning over rubber, soft grains spilling from slag, and a dull struck note when glass pieces meet. |
| Ochre | Fallen Wheel | Soft debris dragging in the bucket once per loaded turn, with a short axle knock. |
| Ochre | Mirror Field | A slow, quiet linkage adjustment and a small tension click as the rack settles. |
| Ochre | Spring Terraces | One shaded trickle and a little water under the dome floor. Keep the surface hiss out of the dry pits. |
| Tidewell | Sheltered sea and rain | Low wavelets under boards. Mix rain on sea, canvas, and a roof as separate layers, with room between showers. |
| Tidewell | Raft and dock | Wet rope pulled across wood and a pontoon shifting once under load. |
| Tidewell | Finds and bale placement | A sodden net drag, a glass knock softened by water, and a draining bale as it settles on a deck. |
| Tidewell | North Quay pump | A low suction pull and a soft discharge into the channel. Stop and start on the actual pump cycle. |
| Tidewell | Bell Moorings | One low bronze sound from the buoy on a wider swell, audible only nearby. |
| Rime | Wind and ice | Thin wind that falls away behind buildings. A distant ice settlement should be rare and broad. |
| Rime | Surface contact | Powder dragged over a crust, with a short coarse crunch where a track breaks through. |
| Rime | Frozen debris | A brittle rim separating from steel, with a muted impact when it drops into the chest. |
| Rime | Drill Camp and derrick | Tight cabin timber, then a small belt slip under load at the geothermal tap. |
| Rime | Hot Springs | Close steam and a small, steady seep. Steam has a local source at the pool and falls away behind the bathhouse. |
| Anvil | Foundry air | A low draft through an open stack, with distant plant noise only while the machinery is turning. |
| Anvil | Yard surfaces and scrap | Short rough track movement on slag, dull steel contact on the floor, and quieter steps inside the sheds. |
| Anvil | Coilworks crane | A tired geared lift, cable settling against its drum, and one clear loaded hook sound. |
| Anvil | Cooling towers | Low moving water and a falling trickle from one downspout. |
| Anvil | Barge Cut or The Pour | Water against stone at Barge Cut. A thick, low flow and occasional cooling contraction at the furnace. Keep these local to their sites. |

## Crew effects

| Robot | Move or idle | Tool action |
| --- | --- | --- |
| Scoopie | Small rubber wheels with a lightly loaded gear. | Claw closes on the material, stubby press seats the bale. |
| Haul Bug | Low fork-cart tread with an extra weight shift while loaded. | Forks slip under the bale, then set it down with one solid contact. |
| Seedling | Short soft wheels over soil and an occasional hopper seed shuffle. | One punch into soil and the faint dry drop through the tube. |
| Drip | Half-full tank sway close up. | Brief spray, pump release, and a single glug on refill. |
| Multibot | Uneven rubber contact on mixed ground. | One latch change as it switches tools. Use quieter versions of the matching work sounds. |
| Skimmer | Low float wash and a deck frame flex. | Hoop enters at the edge of the water, wet net lifts and drains, basket settles. |
| Sand Sifter | Wide tires over soft sand. | Loose grains sift through the drum and a trapped piece makes one padded knock. |
| Dredger | Pontoon motion and an occasional short rope strain. | Clamshell lowers, closes under water, drains, and rests. Let the drain do the work of the cue. |
| Frost Plow | Rubber tracks over a crust, slower and heavier than Lumi. | A broad blade scrape, short break in the ice and a small fall of dry powder. |
| Scrap Cutter | Heavy tread with one slack joint at stops. | A low saw load against scrap, dropping in pitch with resistance and stopping at contact release. |
| Keeper | Stationary shell and a faint textile-damped mast swivel. | A gentle dish detent. A visual lamp can show that a report was sent. |

## Trigger and mix notes

| Layer | Start and stop | Mix behavior |
| --- | --- | --- |
| Long work loops | Start only while the tool is turning under load. Fade the loop before the final contact sound. Keep an open spool, an idle crane, and an unstaffed machine quiet. | Keep the nearest example of a tool foregrounded. Attenuate other examples in the same group before they reach the SFX bus. |
| Contacts | Record three or four materially different takes of each high-frequency contact. Use the actual pickup or timed tool-contact moment. Gate several light objects in one burst to one chest sound. | Play contacts in world space. Prefer pitch movement from the recorded action over random pitch movement on the whole take. |
| World beds | Seamless low beds for air and water, plus a few quiet local layers from a fixed source. Keep near water, distant weather, and wildlife separately adjustable in the mix. | Route weather and intermittent animal calls through Ambience. Crossfade by location. A change from hard rain to sheltered air should leave the foreground tool readable. |
| UI and confirmation | Focus is a short, dry tap. Consecutive focus moves can share a quiet gap. Reserve a different, lower contact for a blocked button. | Keep UI, Jingles, and world SFX separate so existing volume controls remain meaningful. One kept object uses one short confirmation even when the associated notice and shelf both update. |
| Dialogue | Have one radio start and one short close for a sequence. Leave a gap before the next local machine transient if the same action also triggers WREN. | Duck the space around speech, then release it gently. Captions or the card should identify the speaker and any action the player needs. |

## Listening checks

- At a busy Bot Bay, move between one pressed bale and three working robots. The nearby contact should read once, and the other crews should still sound farther away.
- Stand beside a quay pump during a shower, then step inside a shack. The rain layer should change before the pump level does. Read WREN's line at the same spot.
- Complete the same action at a quiet ice base and on an active Anvil floor. The contact should be recognizable on both, with the surface changing its attack and tail.
- Turn Ambience, Jingles, and UI down independently. With all sound muted, verify that readiness, refusal, and progress remain visible.'"

The role and movement descriptions follow [the robot draft](https://github.com/LukeBesel/Greenfall/pull/66). Compare the shared cues against [the sound pass](https://github.com/LukeBesel/Greenfall/pull/54) and [the wildlife pass](https://github.com/LukeBesel/Greenfall/pull/68) before adding new recordings.
