# When the radio goes quiet

**G72 · First visits · Source audit and timing estimate · 26 December 2026**

The clearest place to trim is **Anvil**. In the first-visit model, WREN and Juno both speak on 43 local story steps. On 21 of those steps the second voice starts within ten seconds of the first. Keep the practical direction available on request when the card and WREN have already given it. On **Verdance**, check `hex20` first. The two speakers can read exactly the same sentence. The comparison here includes the old automatic lines only.

**These are deterministic estimates.** There is no recorded subtitle-by-subtitle run in this audit and no claim of a Godot playthrough. The measured inputs are the scripted test players’ milestone times in [PACING](../PACING.md). That file has several revisions and wallets. The shorter route through a world is a different sample from a leisurely return at 100%. No human-speed multiplier is applied.

## Reading the count

Use the first story visit through the next chart or Anvil’s home light, with a little time for the radio to drain. A world starts its own clock at the opening or arrival. Count one new player-facing message, including each short chat bubble, a timed film line, a single wake banner including its reward, or a notice. A line wrapping or splitting into several subtitle chunks still counts once. W is WREN, J is Juno, L is Lumi thinking and N is a notice or written caption. The latter two are visual interruptions. The **gap** is in seconds from the previous start on this world, including reading time. Zero-based minute 53 covers 53:00 to 53:59.

The first table includes a deliberately busy robot-event scenario. The final column removes those alerts and the ordinary random chats from the same ledger without rescheduling anything else. Wake asides are local story reactions and stay in that column. The five busiest minutes per world use the full scenario. They rank by starts, then by the number of within-minute gaps of ten seconds or less, then by the shorter span and earlier minute. A conversation can win by itself. A cut against a single conversation is lower priority than a repeated instruction.

| World | W | J | L | N | Starts | Gaps ≤10 s | Without chat or events |
|---|---|---|---|---|---|---|---|
| Verdance | 51 | 77 | 16 | 39 | 183 | 66 | 133 |
| Ochre | 58 | 93 | 16 | 45 | 212 | 70 | 154 |
| Tidewell | 103 | 121 | 19 | 122 | 365 | 117 | 309 |
| Rime | 97 | 97 | 18 | 60 | 272 | 104 | 224 |
| Anvil | 109 | 230 | 22 | 82 | 443 | 169 | 367 |
| Total | 418 | 618 | 91 | 348 | 1475 | 526 | 1187 |

The 51 main-path wakes are included. For the local story count a pair means a WREN step and a Juno guide with the same route ID. An aside or chapter introduction does not count as a second guide. A pair may carry different information. Reviewing both lines is more useful than applying a global delay.

| World | Story rows | Wakes | Wake asides | Random chats | Alert notices | Paired steps | Pairs ≤10 s |
|---|---|---|---|---|---|---|---|
| Verdance | 26 | 5 | 0 | 12 | 16 | 2 | 1 |
| Ochre | 64 | 7 | 7 | 13 | 21 | 0 | 0 |
| Tidewell | 95 | 11 | 10 | 14 | 19 | 2 | 2 |
| Rime | 86 | 10 | 9 | 12 | 15 | 8 | 3 |
| Anvil | 84 | 18 | 17 | 17 | 25 | 43 | 21 |

## Busiest minutes

Each range points into the numbered ledger below it. The last column gives suggestions for review. No game files change.

### Verdance

Normal column of `docs/PACING.md` lines 96–108. First robot 9.5, Haul Bug 18.4, west bank 45.3, Stack Works awake 104.1, 15% at 130.2, free play 133. The opening runs unskipped. WREN’s two ground messages are already the crash brief. The tower brings a different pair. The first grass appears after contact. This path picks up the first CD, finds the seed tin after five hexes and waters it, works both banks, has a home sale while crossing, takes the Gantry diversion and personally cleans near each later landmark. No extra 400th thriving-block cue is assumed. The Baler card covers its key. `off_ground` yields to the departure scene and the 13% preview uses up one departure line.

| Minute | Starts | ≤10 s inside | Cue numbers | Proposed cut or move |
|---|---|---|---|---|
| 80 | 7 | 4 | 120–126 | Keep the mast wake. Let the card carry the solar-panel reminder and save the bottle chat for a quiet patch. |
| 57 | 6 | 3 | 88–93 | Keep the forced-landing explanation and repair marker. Let the rocket joke wait until the yard is working. |
| 0 | 6 | 3 | 1–6 | Keep the warning and pod order. If the opening needs a pause, leave the promise to the garden shot and cut the spoken recap there. |
| 128 | 5 | 4 | 171–175 | One five-beat exchange. Keep the outside-pod punchline. The single-word reply can go if the bubbles need shortening. |
| 16 | 5 | 3 | 34–38 | Keep WREN’s new plans and the seed reveal. Suppress Juno’s matching Haul Bug order when the card already points to the Bay. |

WREN and Juno on the same step within ten seconds include `hex3` (10 s).

The repeated `hex20` sentence lands at 65:38 and 65:50, just outside this filter. Claude has this item in the 08:17 orders.

Estimated expiries include `hub_wake_3.bin` at 57:13.

Scene sources include story/intro.gd · story/wren.gd · planet/bellford/bellford.gd · story/first_seed.gd · planet/sites/hub_hop.gd · systems/research.gd.

<details>
<summary>Verdance · estimated route clock and 183 message starts</summary>

The following route clock gives the assumed card boundary in minutes and seconds. The first Verdance card is approximate while the opening hands back control. A satisfied card can fold with no speech. A listed hub number includes the home base.

| At | Step | At | Step | At | Step |
|---|---|---|---|---|---|
| 1:48 | `dump3` | 2:24 | `compartment` | 3:12 | `baler` |
| 4:06 | `power` | 4:54 | `tower` | 5:30 | `glim` |
| 6:24 | `hex` | 7:12 | `bench2` | 8:30 | `robot` |
| 9:30 | `hex3` | 11:24 | `robot2` | 12:12 | `hex10` |
| 16:12 | `haul` | 18:24 | `base2` | 20:06 | `hub_fly_2` |
| 48:00 | `hub_wake_2` | 54:30 | `shuttle` | 55:30 | `hub_fly_3` |
| 56:48 | `hub_wake_3` | 63:00 | `tower2` | 64:18 | `research1` |
| 65:36 | `hex20` | 68:00 | `rocket_tier_2` | 70:12 | `base3` |
| 73:12 | `hub_fly_4` | 74:12 | `hub_wake_4` | 80:30 | `base_4` |
| 82:42 | `hub_fly_5` | 83:36 | `hub_wake_5` | 89:48 | `rocket_tier_3` |
| 92:12 | `base_5` | 96:48 | `hub_fly_6` | 97:42 | `hub_wake_6` |
| 104:06 | `pct_17` | 106:00 | `tier_1` | 108:00 | `pct_21` |
| 121:12 | `pct_25` | 130:12 | `home_drive_5` | 132:24 | `home_land_1` |

**Message starts.** Due is the modelled cue time. Start includes estimated waits. Gap is measured in seconds. Source IDs identify the step, location, scene or chat. A suffix names a substep or beat. Text identifies the cue in English, with live values and control names represented by labels. Chapter and reward combinations use the leading text. Wake rows show the headline.

| # | Due | Start | Gap | Who | Kind | Source | Cue |
|---|---|---|---|---|---|---|---|
| 1 | 0:08 | 0:08 | – | W | film | `intro.first` | 300 years over Verdance. See a green place to land yet, Lumi? |
| 2 | 0:15 | 0:15 | 7 | W | film | `intro.wait` | Our people sleep aboard the Cradle. We can wake them when all five worlds grow green again. |
| 3 | 0:25 | 0:25 | 10 | W | film | `intro.keep` | You promised the children a garden. I hear you sing to the last plants every night. |
| 4 | 0:36 | 0:36 | 11 | W | film | `intro.glass` | Meteors! Lumi, get away from the glass! |
| 5 | 0:49 | 0:49 | 13 | W | film | `intro.breach` | The dome is breaking! Take the tray. Get to the pod! |
| 6 | 0:55 | 0:55 | 6 | W | film | `intro.send` | I have to let you go. Keep that garden alive. |
| 7 | 1:01 | 1:01 | 6 | W | film | `intro.engines` | They hit my engines. I can't come after you. |
| 8 | 1:06 | 1:06 | 5 | W | film | `intro.find` | Lumi— I will find you— I will find— |
| 9 | 1:40 | 1:40 | 34 | W | film | `intro.brief_0` | Lumi? It's WREN. Clear the trash so sunlight can reach the seeds below. |
| 10 | 1:47 | 1:47 | 7 | W | film | `intro.brief_1` | Fix the old workbench. That trash has Parts for a signal tower. I'll guide you (glitch)ho—(/glitch) |
| 11 | 4:54 | 4:54 | 187 | N | chapter end | `done.crash_yard` | The old base has power again. |
| 12 | 5:30 | 5:30 | 36 | W | signal | `wake` | Lumi. There you are. |
| 13 | 5:30 | 5:35 | 5 | W | signal | `brief.1` | Your light’s on aboard the Cradle. I want you home when the children wake, Lumi. |
| 14 | 5:30 | 5:43 | 8 | W | signal | `brief.2` | No lift. The crash broke your lift coil. Verdance has a spare at Garden Row. |
| 15 | 5:32 | 6:02 | 19 | W | radio | `glim` | Juno is still holding on to your pod, Lumi. Small, with a lamp. Repair him at the workbench. |
| 16 | 6:28 | 6:28 | 26 | J | guide | `hello` | Lumi! Follow my light. For music, open (receiver). |
| 17 | 6:40 | 6:40 | 12 | N | card | `first_cd` | New CD found, playing now! Sunbaked … |
| 18 | 6:46 | 6:50 | 10 | J | guide | `scan` | Press (Juno) and choose Scan. I’ll light up what’s left. My upgrades are there too. |
| 19 | 7:12 | 7:12 | 22 | W | place | `first_grass` | Lumi, look! Grass. All those years we looked for green, and it was waiting for sunlight. |
| 20 | 7:14 | 7:23 | 11 | W | chapter | `chapter.first_crew` | This base used to build robots. I think it still can. |
| 21 | 7:12 | 7:30 | 7 | N | chapter end | `done.voice` | WREN can reach you, and Juno is back. |
| 22 | 7:15 | 7:45 | 15 | J | guide | `bench2` | Let's build a Bot Bay at the workbench. I could use a hand. |
| 23 | 8:33 | 8:33 | 48 | J | guide | `robot` | The Bot Bay is ready. Let's make our first robot! |
| 24 | 9:30 | 9:30 | 57 | W | signal | `robot_built` | A new cleaner, built today. I had stopped hoping to see that. |
| 25 | 9:32 | 9:37 | 7 | W | radio | `hex3` | A garden here, Lumi? Start beside the patch you cleared. Grass grows faster there. |
| 26 | 9:33 | 9:47 | 10 | J | guide | `hex3` | Let's clear three hexes. Scoopie's work counts too. |
| 27 | 10:04 | 10:04 | 17 | J | guide | `command_map` | Press (Juno) and choose Robots. Pick a dirty hex to send Scoopie there first. |
| 28 | 10:15 | 10:15 | 11 | L | chat | `nine_lefts.1` | Nine boots so far. All left. |
| 29 | 10:18 | 10:18 | 3 | J | chat | `nine_lefts.2` | So the right ones got away. |
| 30 | 10:21 | 10:21 | 3 | L | chat | `nine_lefts.3` | Good for them. |
| 31 | 10:36 | 10:36 | 15 | J | guide | `crew_bale` | Scoopie made a bale! Press (E) beside it and take it to the scale. |
| 32 | 11:27 | 11:27 | 51 | J | guide | `robot2` | Back to the Bot Bay. Let's give our cleaner a partner. |
| 33 | 12:15 | 12:15 | 48 | J | guide | `hex10` | Let's clear five hexes. I'll count the crew's, too. |
| 34 | 16:12 | 16:12 | 237 | W | plans | `haul_rig` | Bales are piling up, Lumi. I found plans for a Haul Bug. |
| 35 | 16:15 | 16:19 | 7 | J | guide | `haul` | Build a Haul Bug. It will burn bales while we are away. |
| 36 | 16:48 | 16:48 | 29 | W | film | `seed.1` | Wait. Hold it up to the light. |
| 37 | 16:52 | 16:52 | 4 | W | film | `seed.2` | A seed tin! The Settlers left it here, long ago. |
| 38 | 16:56 | 16:57 | 5 | W | film | `seed.3` | Nothing grows here on its own any more. Somebody has to plant it. |
| 39 | 17:01 | 17:03 | 6 | W | film | `seed.4` | That somebody is you, Lumi. You kept our garden alive. |
| 40 | 17:06 | 17:09 | 6 | W | film | `seed.5` | Find clean ground. Plant the seed. Then water it. |
| 41 | 17:38 | 17:38 | 29 | W | film | `sprout.1` | ...It's green. Lumi, it's actually green. |
| 42 | 17:49 | 17:49 | 11 | W | film | `sprout.2` | Keep it watered. Every bloom gives seeds back, and a little green light for your core. This is how it starts. |
| 43 | 18:27 | 18:27 | 38 | J | guide | `base2` | The crew needs room, Lumi. Choose the Workshop at the workbench. |
| 44 | 20:06 | 20:06 | 99 | N | chapter end | `done.first_crew` | Your crew can clean and burn bales without you. |
| 45 | 20:08 | 20:13 | 7 | W | chapter | `chapter.coast` | The last launch pad on this coast is at Garden Row. |
| 46 | 20:12 | 20:20 | 7 | J | guide | `wend_approach` | There are rocket parts on both banks. Start on this side of the Wend. |
| 47 | 21:53 | 21:53 | 93 | L | chat | `suspect_a_city.1` | There was a street under here. |
| 48 | 21:56 | 21:56 | 3 | J | chat | `suspect_a_city.2` | There's a street under all of it. |
| 49 | 22:00 | 22:00 | 4 | J | chat | `suspect_a_city.3` | I'm starting to suspect a city. |
| 50 | 23:12 | 23:12 | 72 | N | notice | `wend.toolbox` | Halfway to the bridge! The crew found a Settler toolbox: (contents). |
| 51 | 25:00 | 25:00 | 108 | N | event | `hiccup.1` | (robot) has the hiccups. Walk over and press (E). |
| 52 | 26:06 | 26:06 | 66 | J | guide | `wend_repair` | The controls are at the west end. Fix the bridge so your crew can cross. |
| 53 | 27:12 | 27:12 | 66 | N | notice | `wend.open` | Wend Bridge open. Your crew can cross now. |
| 54 | 27:21 | 27:21 | 9 | J | guide | `wend_east` | Follow my light to the east bank. |
| 55 | 30:06 | 30:06 | 165 | W | place | `wend.sale` | I can hear your crew from orbit, Lumi. The yard scale just rang. |
| 56 | 31:45 | 31:45 | 99 | N | event | `hiccup.2` | (robot) has the hiccups. Walk over and press (E). |
| 57 | 32:34 | 32:34 | 49 | J | chat | `hiccups.1` | Do robots get hiccups from eating too fast? |
| 58 | 32:38 | 32:38 | 4 | L | chat | `hiccups.2` | Robots don't eat. |
| 59 | 32:41 | 32:41 | 3 | J | chat | `hiccups.3` | You eat all day. |
| 60 | 35:00 | 35:00 | 139 | J | guide | `wend_west` | Clear this bank for rocket parts. I'll light the way. |
| 61 | 38:00 | 38:00 | 180 | N | hint | `cd_rubble` | An old CD lay under the trash. |
| 62 | 38:30 | 38:30 | 30 | N | event | `hiccup.3` | (robot) has the hiccups. Walk over and press (E). |
| 63 | 44:14 | 44:14 | 344 | L | chat | `shoes.1` | I don't have feet. Why do I keep finding shoes? |
| 64 | 44:30 | 44:30 | 16 | W | plans | `skimmer_rig` | Trash floats on the lakes too, Lumi. I found plans for a Skimmer. It nets what floats. |
| 65 | 45:15 | 45:15 | 45 | N | event | `hiccup.4` | (robot) has the hiccups. Walk over and press (E). |
| 66 | 45:18 | 45:22 | 7 | N | notice | `wend.parts` | Rocket parts recovered from both banks. |
| 67 | 45:33 | 45:33 | 11 | W | radio | `hub_fly_2` | The Windpump has a spare lift coil. Your crew can keep working here. |
| 68 | 45:50 | 45:50 | 17 | J | flight | `hub_fly_2` | This way to Garden Row. Double-tap (W) to boost. |
| 69 | 46:39 | 46:39 | 49 | W | place | `walk_half` | Halfway, Lumi. Your crew burned a load back home. |
| 70 | 47:24 | 47:24 | 45 | W | place | `walk_sea` | Is that the sea, Lumi? Leave the channel open a little longer. |
| 71 | 48:08 | 48:08 | 44 | J | yard | `hub_wake_2.bin` | Nothing is set up here. Let's build the trash bin first. |
| 72 | 48:25 | 48:25 | 17 | N | receipt | `far_built` | Built: Trash bin. It belongs to this base. |
| 73 | 48:27 | 48:33 | 8 | J | yard | `hub_wake_2.spot` | I see Garden Row’s Windpump! Clear one hex for our crew. |
| 74 | 48:58 | 48:58 | 25 | J | yard | `hub_wake_2.bench` | I've marked a spot for the Workbench. |
| 75 | 49:16 | 49:16 | 18 | J | yard | `hub_wake_2.bot_bay` | I've marked a spot for the Bot Bay. |
| 76 | 50:01 | 50:01 | 45 | J | yard | `hub_wake_2.clear` | The crew can help us clear the rest of this patch. |
| 77 | 50:18 | 50:18 | 17 | J | chat | `evenings.1` | The new robot hasn't stopped since we switched it on. |
| 78 | 50:23 | 50:23 | 5 | J | chat | `evenings.2` | Should we tell it about evenings? |
| 79 | 50:27 | 50:27 | 4 | L | chat | `evenings.3` | Not yet. |
| 80 | 52:00 | 52:00 | 93 | N | event | `hiccup.5` | (robot) has the hiccups. Walk over and press (E). |
| 81 | 54:01 | 54:01 | 121 | J | yard | `hub_wake_2.wake` | Wake the Windpump and every bale makes 3.5× as much! |
| 82 | 54:30 | 54:30 | 29 | N | wake | `hub_wake_2` | Windpump is awake. Garden Row keeps cleaning after you leave. |
| 83 | 54:32 | 54:38 | 8 | W | radio | `shuttle` | That coil can lift a little rocket. Let's try to get you home. |
| 84 | 55:32 | 55:32 | 54 | W | chapter | `chapter.by_air` | Let's try for orbit over Gantry Works. I'll guide you up, Lumi. |
| 85 | 55:33 | 55:39 | 7 | J | flight | `hub_fly_3` | Pick Gantry Works at the rocket. I'm riding inside this time! |
| 86 | 56:30 | 56:30 | 51 | W | film | `gantry.drop` | Losing height. Set down at Gantry Works. |
| 87 | 56:56 | 56:56 | 26 | W | place | `gantry.1` | Lumi? There you are. Verdance's gravity is stronger than I calculated. |
| 88 | 56:56 | 57:03 | 7 | W | place | `gantry.2` | For orbit we need a stronger frame, guidance, a fuel cell and thrusters. One short hop at a time. |
| 89 | 57:15 | 57:15 | 12 | J | yard | `hub_wake_3.spot` | I'm still with you, Lumi. Clear one hex for our repair crew. |
| 90 | 57:32 | 57:32 | 17 | J | chat | `only_said_up.1` | To be fair, the rocket did go up. |
| 91 | 57:36 | 57:36 | 4 | L | chat | `only_said_up.2` | And then? |
| 92 | 57:38 | 57:38 | 2 | J | chat | `only_said_up.3` | I only said up. |
| 93 | 57:46 | 57:46 | 8 | J | yard | `hub_wake_3.bench` | I've marked a spot for the Workbench. |
| 94 | 58:02 | 58:02 | 16 | W | place | `garden.gantry_works` | Lumi, you saved the seed tray when the rocket fell. I thought you’d reach for the controls. |
| 95 | 58:04 | 58:13 | 11 | J | yard | `hub_wake_3.bot_bay` | I've marked a spot for the Bot Bay. |
| 96 | 58:49 | 58:49 | 36 | J | yard | `hub_wake_3.clear` | Help the crew clear the yard for the crane. |
| 97 | 59:25 | 59:25 | 36 | N | event | `hiccup.6` | (robot) has the hiccups. Walk over and press (E). |
| 98 | 60:35 | 60:35 | 70 | J | yard | `hub_wake_3.outpost` | This outpost needs repairs. Follow me! |
| 99 | 62:31 | 62:31 | 116 | J | yard | `hub_wake_3.wake` | Wake the crane. Let's get those plates on our rocket. |
| 100 | 63:00 | 63:00 | 29 | N | wake | `hub_wake_3` | Gantry Crane is awake. Gantry Works keeps cleaning after you leave. |
| 101 | 63:02 | 63:08 | 8 | W | radio | `tower2` | Boost the tower. I'll listen for the next town. |
| 102 | 64:18 | 64:18 | 70 | W | signal | `signal_up.2` | Much better. I can hear the wind where you are. |
| 103 | 64:21 | 64:24 | 6 | J | guide | `research1` | Pick a project under Research. I'll watch the clock. |
| 104 | 65:38 | 65:38 | 74 | W | radio | `hex20` | Twenty hexes next. The Settlers had a name for the day they could plant again. Greenfall. |
| 105 | 65:39 | 65:50 | 12 | J | guide | `hex20` | Twenty hexes next. The Settlers had a name for the day they could plant again. Greenfall. |
| 106 | 66:10 | 66:10 | 20 | N | event | `hiccup.7` | (robot) has the hiccups. Walk over and press (E). |
| 107 | 67:00 | 67:00 | 50 | N | receipt | `research.first` | Research complete: (first project). |
| 108 | 69:11 | 69:11 | 131 | J | chat | `pigeon.1` | A pigeon looked at our clean street and moved in. |
| 109 | 69:15 | 69:15 | 4 | L | chat | `pigeon.2` | Did it say thank you? |
| 110 | 69:18 | 69:18 | 3 | J | chat | `pigeon.3` | Yes. On your head. |
| 111 | 70:15 | 70:15 | 57 | J | guide | `base3` | We can upgrade Landing Yard from this workbench, Lumi. |
| 112 | 72:55 | 72:55 | 160 | N | event | `hiccup.8` | (robot) has the hiccups. Walk over and press (E). |
| 113 | 73:15 | 73:15 | 20 | J | flight | `hub_fly_4` | Pick Signal Heights at the rocket. We need that star chart. |
| 114 | 74:20 | 74:20 | 65 | J | yard | `hub_wake_4.bin` | Nothing is set up here. Let's build the trash bin first. |
| 115 | 74:39 | 74:39 | 19 | J | yard | `hub_wake_4.spot` | Let's clear a spot for our crew at Signal Heights. |
| 116 | 75:10 | 75:10 | 31 | J | yard | `hub_wake_4.bench` | I've marked a spot for the Workbench. |
| 117 | 75:26 | 75:26 | 16 | W | place | `garden.signal_heights` | I heard you singing to those seeds again. Shall I send that tune to the other worlds? |
| 118 | 75:28 | 75:37 | 11 | J | yard | `hub_wake_4.bot_bay` | I've marked a spot for the Bot Bay. |
| 119 | 76:13 | 76:13 | 36 | J | yard | `hub_wake_4.clear` | Help the crew clear the streets below the mast. |
| 120 | 80:01 | 80:01 | 228 | J | yard | `hub_wake_4.wake` | Time to wake the Signal Mast. Right this way! |
| 121 | 80:30 | 80:30 | 29 | N | wake | `hub_wake_4` | Signal Mast is awake. Signal Heights keeps cleaning after you leave. |
| 122 | 80:33 | 80:39 | 9 | J | guide | `base_4` | Use this workbench to add solar panels to Landing Yard. |
| 123 | 80:51 | 80:51 | 12 | J | chat | `cleaner.1` | Someone threw away eleven bottles of cleaner. |
| 124 | 80:55 | 80:55 | 4 | L | chat | `cleaner.2` | Empty? |
| 125 | 80:57 | 80:57 | 2 | J | chat | `cleaner.3` | Full. |
| 126 | 80:59 | 80:59 | 2 | L | chat | `cleaner.4` | That explains a lot. |
| 127 | 81:26 | 81:26 | 27 | N | event | `hiccup.9` | (robot) has the hiccups. Walk over and press (E). |
| 128 | 82:42 | 82:42 | 76 | N | receipt | `base_4.paid` | Goal complete · Upgrade the base to level 4 |
| 129 | 82:44 | 82:49 | 7 | W | chapter | `chapter.big_wheel` | The Settlers told me what to show them first. The Big Wheel won. |
| 130 | 82:45 | 82:56 | 7 | J | flight | `hub_fly_5` | Fly to Fairground. The Big Wheel has a fuel cell. |
| 131 | 83:36 | 83:36 | 40 | N | receipt | `hub_fly_5.paid` | Goal complete · Fly to the next base |
| 132 | 83:44 | 83:44 | 8 | J | yard | `hub_wake_5.bin` | Nothing is set up here. Let's build the trash bin first. |
| 133 | 84:03 | 84:03 | 19 | J | yard | `hub_wake_5.spot` | Let's clear a spot for our crew at Fairground. |
| 134 | 84:34 | 84:34 | 31 | J | yard | `hub_wake_5.bench` | I've marked a spot for the Workbench. |
| 135 | 84:50 | 84:50 | 16 | W | place | `garden.fairground` | Lumi, that song you sing to the seeds… the Big Wheel used to play it every night. |
| 136 | 84:52 | 85:00 | 10 | J | yard | `hub_wake_5.bot_bay` | I've marked a spot for the Bot Bay. |
| 137 | 85:37 | 85:37 | 37 | J | yard | `hub_wake_5.clear` | Let’s help the crew. I want to see that wheel turn! |
| 138 | 88:37 | 88:37 | 180 | N | event | `hiccup.10` | (robot) has the hiccups. Walk over and press (E). |
| 139 | 89:19 | 89:19 | 42 | J | yard | `hub_wake_5.wake` | Time to wake the Big Wheel. Right this way! |
| 140 | 89:48 | 89:48 | 29 | N | wake | `hub_wake_5` | Big Wheel is awake. Fairground keeps cleaning after you leave. |
| 141 | 89:51 | 89:57 | 9 | J | guide | `rocket_tier_3` | Fit Mk III Halo at the workbench to supply Stack Works. |
| 142 | 92:12 | 92:12 | 135 | N | receipt | `rocket_tier_3.paid` | Goal complete · Upgrade the rocket to Mk III |
| 143 | 92:15 | 92:20 | 8 | J | guide | `base_5` | Finish Landing Yard's wind turbine at this workbench. |
| 144 | 92:32 | 92:32 | 12 | L | chat | `sofas.1` | I was built to water seedlings. Nobody mentioned sofas. |
| 145 | 95:22 | 95:22 | 170 | N | event | `hiccup.11` | (robot) has the hiccups. Walk over and press (E). |
| 146 | 96:48 | 96:48 | 86 | N | receipt | `base_5.paid` | Goal complete · Upgrade the base to level 5 |
| 147 | 96:50 | 96:55 | 7 | W | chapter | `chapter.tall_stack` | One child wrote: 'The tall chimney. Then I know we are home.' |
| 148 | 96:51 | 97:02 | 7 | J | flight | `hub_fly_6` | Fly to Stack Works for the thrusters. Let's beat gravity! |
| 149 | 97:42 | 97:42 | 40 | N | receipt | `hub_fly_6.paid` | Goal complete · Fly to the next base |
| 150 | 97:50 | 97:50 | 8 | J | yard | `hub_wake_6.bin` | Nothing is set up here. Let's build the trash bin first. |
| 151 | 98:09 | 98:09 | 19 | J | yard | `hub_wake_6.spot` | Let's clear a spot for our crew at Stack Works. |
| 152 | 98:40 | 98:40 | 31 | J | yard | `hub_wake_6.bench` | I've marked a spot for the Workbench. |
| 153 | 98:56 | 98:56 | 16 | W | place | `garden.stack_works` | You’ve marked five gardens on our flight chart, Lumi. One on every world. Let’s plant them. |
| 154 | 98:58 | 99:07 | 11 | J | yard | `hub_wake_6.bot_bay` | I've marked a spot for the Bot Bay. |
| 155 | 99:43 | 99:43 | 36 | J | yard | `hub_wake_6.clear` | Six crews! Let's clear the last hexes for the thrusters. |
| 156 | 102:33 | 102:33 | 170 | N | event | `hiccup.12` | (robot) has the hiccups. Walk over and press (E). |
| 157 | 103:37 | 103:37 | 64 | J | yard | `hub_wake_6.wake` | Time to wake the Tall Stack. Right this way! |
| 158 | 104:06 | 104:06 | 29 | N | wake | `hub_wake_6` | Tall Stack is awake. Stack Works keeps cleaning after you leave. |
| 159 | 104:08 | 104:14 | 8 | W | chapter | `chapter.quarter` | Clean around our bases, Lumi. At 15% we can fit the Orbital drive. |
| 160 | 104:24 | 104:24 | 10 | L | chat | `fridge.1` | A fridge. Don't open it. Don't open it. |
| 161 | 104:28 | 104:28 | 4 | L | chat | `fridge.2` | I opened it. |
| 162 | 106:03 | 106:03 | 95 | J | guide | `tier_1` | Bot Bay, Models. One upgrade helps every robot of that type. |
| 163 | 108:00 | 108:00 | 117 | N | receipt | `tier_1.paid` | Goal complete · Upgrade a robot type to Mk II |
| 164 | 109:18 | 109:18 | 78 | N | event | `hiccup.13` | (robot) has the hiccups. Walk over and press (E). |
| 165 | 116:03 | 116:03 | 405 | N | event | `hiccup.14` | (robot) has the hiccups. Walk over and press (E). |
| 166 | 116:52 | 116:52 | 49 | J | chat | `eleven_metres.1` | I've mapped everything within ten metres. |
| 167 | 116:56 | 116:56 | 4 | L | chat | `eleven_metres.2` | What's at eleven? |
| 168 | 116:59 | 116:59 | 3 | J | chat | `eleven_metres.3` | Trash. But that's a guess. |
| 169 | 121:14 | 121:14 | 255 | W | departure | `exit.voice.1` | The children can wake when four more worlds have a garden like this. Ochre next, Lumi? |
| 170 | 122:48 | 122:48 | 94 | N | event | `hiccup.15` | (robot) has the hiccups. Walk over and press (E). |
| 171 | 128:32 | 128:32 | 344 | J | chat | `outside_pod.1` | You know you rode inside the pod? |
| 172 | 128:36 | 128:36 | 4 | L | chat | `outside_pod.2` | Yes. |
| 173 | 128:38 | 128:38 | 2 | J | chat | `outside_pod.3` | I rode on the outside. |
| 174 | 128:41 | 128:41 | 3 | L | chat | `outside_pod.4` | You never mentioned it. |
| 175 | 128:44 | 128:44 | 3 | J | chat | `outside_pod.5` | I'm mentioning it. |
| 176 | 129:33 | 129:33 | 49 | N | event | `hiccup.16` | (robot) has the hiccups. Walk over and press (E). |
| 177 | 130:15 | 130:15 | 42 | W | departure | `exit.gate` | Your robots can keep working while we're away, Lumi. |
| 178 | 130:15 | 130:21 | 6 | W | departure | `exit.meter` | To go home we need 10 fuel and 10 power. We have 2 fuel and 2 power. |
| 179 | 130:15 | 130:28 | 7 | W | departure | `exit.next` | Ochre is next. Its mirrors can turn two suns into power for the trip home. |
| 180 | 130:15 | 130:48 | 20 | J | guide | `home_drive_5` | At the rocket, choose Other planets to fit the Orbital drive. |
| 181 | 132:24 | 132:24 | 96 | N | receipt | `home_drive_5.paid` | Goal complete · Build the Mk V Orbital drive |
| 182 | 132:24 | 132:31 | 7 | N | receipt | `orbit.drive` | Rocket drive built: Mk V Orbital. |
| 183 | 132:27 | 132:38 | 7 | J | guide | `home_land_1` | Choose Ochre on the system map. Your robots stay at work. |

</details>

### Ochre

Use the revised 25 December run in `docs/PACING.md` lines 50–65. The last-base stretch reaches the lamps around minute 97. Modelled interleaves start at 99, 128 and 150. The Deep Drill arrives at 25% near 188 and the next planet opens at 190. Sam’s three keepsakes are collected in order. Lamp roads produce reward-class toasts, filtered by the HUD. The switch and Load 42 films each have three spoken cues. The first return invitation can crowd the exit even with zero duplicate local radio steps.

| Minute | Starts | ≤10 s inside | Cue numbers | Proposed cut or move |
|---|---|---|---|---|
| 190 | 6 | 4 | 207–212 | Defer the whole-pit invitation until the player stays. The gate and final destination both name Tidewell. Keep the destination and the hourly call. |
| 143 | 5 | 3 | 173–177 | Keep Sam’s photo and the actionable robot alert. Drop the laptop chat when a route story is in progress. |
| 12 | 5 | 2 | 21–25 | The wheel has visibly turned. Drop its chapter-end notice under the named Shift Tally receipt. |
| 162 | 5 | 1 | 185–189 | The film shows the roads lighting up. Drop the last-road completion and keep the truck stop call. |
| 30 | 4 | 3 | 49–52 | A single four-beat chat. Keep its setup and last answer, cut the middle question only if the exchange is rewritten. |

No eligible cue expired in the chosen slots. Additional silent cards include `rocket_tier_2`  (card only).

Scene sources include planet/planets/ochre/ochre_lamp_switch.gd · ochre_last_haul.gd · data/planets/ochre/story.json.

<details>
<summary>Ochre · estimated route clock and 212 message starts</summary>

The following route clock gives the assumed card boundary in minutes and seconds. The first Verdance card is approximate while the opening hands back control. A satisfied card can fold with no speech. A listed hub number includes the home base.

| At | Step | At | Step | At | Step |
|---|---|---|---|---|---|
| 0:00 | `ochre_depot` | 2:12 | `tower` | 3:18 | `ochre_sam_1` |
| 4:24 | `hub_fly_2` | 5:18 | `hub_wake_2` | 11:48 | `ochre_sam_2` |
| 12:24 | `ochre_bay` | 13:42 | `ochre_base2` | 15:24 | `ochre_sifter` |
| 17:12 | `ochre_hex20` | 20:24 | `hub_fly_3` | 21:06 | `hub_wake_3` |
| 28:00 | `ochre_sam_3` | 29:00 | `ochre_green` | 32:36 | `ochre_base3` |
| 34:36 | `rocket_tier_2` | 36:30 | `hub_fly_4` | 37:18 | `hub_wake_4` |
| 44:24 | `ochre_seed` | 45:54 | `hub_fly_5` | 46:42 | `hub_wake_5` |
| 54:06 | `ochre_sifters3` | 55:36 | `ochre_power` | 56:54 | `rocket_tier_3` |
| 58:00 | `hub_fly_6` | 58:48 | `hub_wake_6` | 66:48 | `ochre_base4` |
| 68:54 | `ochre_charge` | 70:48 | `hub_fly_7` | 71:42 | `hub_wake_7` |
| 80:12 | `ochre_sifters5` | 82:54 | `hub_fly_8` | 83:48 | `hub_wake_8` |
| 94:48 | `ochre_lamp_1` | 95:36 | `ochre_road_glass` | 99:00 | `ochre_camps_two` |
| 101:06 | `ochre_road_spring` | 107:00 | `ochre_gates` | 109:00 | `ochre_sifters8` |
| 110:42 | `ochre_road_slag` | 116:30 | `ochre_bells` | 118:42 | `ochre_road_wheel` |
| 124:00 | `ochre_camps` | 125:18 | `ochre_road_bench` | 128:00 | `ochre_organ` |
| 130:06 | `ochre_base5` | 132:30 | `ochre_drawings` | 135:00 | `ochre_road_truck_half` |
| 139:00 | `ochre_road_truck` | 143:00 | `ochre_photos` | 145:00 | `ochre_road_far_half` |
| 148:00 | `ochre_road_far` | 150:00 | `ochre_mirrors` | 152:30 | `ochre_road_last` |
| 160:30 | `ochre_switch` | 162:48 | `ochre_haul_call` | 164:48 | `ochre_load_glass` |
| 168:00 | `ochre_haul_spring` | 171:18 | `ochre_load_green` | 174:06 | `ochre_haul_flats` |
| 177:12 | `ochre_haul_mirror` | 180:36 | `ochre_haul_home` | 183:30 | `ochre_garden` |
| 187:00 | `ochre_exit` |  |  |  |  |

**Message starts.** Due is the modelled cue time. Start includes estimated waits. Gap is measured in seconds. Source IDs identify the step, location, scene or chat. A suffix names a substep or beat. Text identifies the cue in English, with live values and control names represented by labels. Chapter and reward combinations use the leading text. Wake rows show the headline.

| # | Due | Start | Gap | Who | Kind | Source | Cue |
|---|---|---|---|---|---|---|---|
| 1 | 0:08 | 0:08 | – | N | record | `codex.arrive` | Codex (Juno) · Site closure notice, Ochre Open Pit 1 |
| 2 | 0:26 | 0:26 | 18 | N | record | `museum.note` | Verdance can have a museum of its own now, at its home base. |
| 3 | 0:28 | 0:35 | 9 | J | guide | `ochre_depot` | Three hexes, Lumi. Let's see where those tracks go. |
| 4 | 2:15 | 2:15 | 100 | J | guide | `tower` | WREN can't hear us yet. The tower is in the workbench, under Base. |
| 5 | 3:18 | 3:18 | 63 | W | signal | `arrive.1` | Two suns over Ochre. Enough light for a garden. You can fly back to Verdance from this pad. |
| 6 | 3:20 | 3:29 | 11 | W | radio | `ochre_sam_1` | Someone left a lunch tin out here, Lumi. There's still a name on the lid. |
| 7 | 4:22 | 4:22 | 53 | N | pickup | `find.lunch_tin` | New for your Collection: Sam's Lunch Tin. See it in the Codex (Juno). |
| 8 | 4:26 | 4:30 | 8 | W | chapter | `chapter.fallen_wheel` | The big wheel fell the day the mine closed. Let's set it grinding. |
| 9 | 4:24 | 4:38 | 8 | N | chapter end | `done.two_suns` | The old depot is clear, and WREN is on the air. |
| 10 | 4:27 | 4:55 | 17 | J | flight | `hub_fly_2` | Next stop, The Fallen Wheel. Pick it at the rocket. |
| 11 | 5:26 | 5:26 | 31 | J | yard | `hub_wake_2.bin` | The digger lay down for a rest and stayed. We start with the trash bin. |
| 12 | 5:37 | 5:37 | 11 | J | chat | `checking_the_insides.1` | You had your eyes shut the whole flight. |
| 13 | 5:41 | 5:41 | 4 | L | chat | `checking_the_insides.2` | I was checking the insides. |
| 14 | 5:45 | 5:45 | 4 | J | yard | `hub_wake_2.spot` | Let's clear a spot for our crew at The Fallen Wheel. |
| 15 | 6:16 | 6:16 | 31 | J | yard | `hub_wake_2.bench` | I've marked a spot for the Workbench. |
| 16 | 6:34 | 6:34 | 18 | J | yard | `hub_wake_2.bot_bay` | I've marked a spot for the Bot Bay. |
| 17 | 7:19 | 7:19 | 45 | J | yard | `hub_wake_2.clear` | Clear the hexes round the Bucket Wheel. It hasn't turned since the last shift. |
| 18 | 11:19 | 11:19 | 240 | J | yard | `hub_wake_2.wake` | The Bucket Wheel is ready. Wake it, and then we both take a step back. |
| 19 | 11:48 | 11:48 | 29 | N | wake | `hub_wake_2` | The Bucket Wheel grinds slag into sand. |
| 20 | 11:50 | 11:54 | 6 | W | radio | `ochre_sam_2` | Sam Okafor, B shift. He hung his tally on the board every morning. |
| 21 | 11:55 | 12:00 | 6 | J | wake aside | `fallen_wheel.1` | I can count the turns by that one dark bulb. |
| 22 | 12:22 | 12:22 | 22 | N | pickup | `find.shift_tally` | New for your Collection: Shift Tally. See it in the Codex (Juno). |
| 23 | 12:26 | 12:30 | 8 | W | chapter | `chapter.own_depot` | They walked out and left the door open. Let's make this depot ours. |
| 24 | 12:24 | 12:38 | 8 | N | chapter end | `done.fallen_wheel` | The Bucket Wheel is turning again. |
| 25 | 12:27 | 12:55 | 17 | J | guide | `ochre_bay` | The miners left their robot workshop in its crate. Let's unpack it. |
| 26 | 13:45 | 13:45 | 50 | J | guide | `ochre_base2` | Put a roof on the old depot, Lumi. The crew will need the shade. |
| 27 | 15:27 | 15:27 | 102 | J | guide | `ochre_sifter` | Ochre has a robot of its own. Soft tyres, so it never sinks in a dune. |
| 28 | 17:14 | 17:14 | 107 | W | radio | `ochre_hex20` | The wheel has ground the slag fine. Let the Sifter take the sand and you take the rest. |
| 29 | 17:28 | 17:28 | 14 | J | chat | `count.1` | I counted all the trash we have left. |
| 30 | 17:32 | 17:32 | 4 | L | chat | `count.2` | And? |
| 31 | 17:34 | 17:34 | 2 | J | chat | `count.3` | Let's talk about something else. |
| 32 | 20:24 | 20:24 | 170 | N | chapter end | `done.own_depot` | The depot has a Bot Bay, a roof and a Sand Sifter. |
| 33 | 20:26 | 20:31 | 7 | W | chapter | `chapter.water_under_glass` | There is water under Ochre. I can hear it in the old pipes. |
| 34 | 20:27 | 20:38 | 7 | J | flight | `hub_fly_3` | Next stop, Spring Terraces. Pick it at the rocket. |
| 35 | 21:14 | 21:14 | 36 | J | yard | `hub_wake_3.bin` | Somebody built a glass house for a spring. Let's build it a trash bin. |
| 36 | 21:33 | 21:33 | 19 | J | yard | `hub_wake_3.spot` | Let's clear a spot for our crew at Spring Terraces. |
| 37 | 22:00 | 22:00 | 27 | N | event | `hiccup.1` | (robot) has the hiccups. Walk over and press (E). |
| 38 | 22:04 | 22:08 | 8 | J | yard | `hub_wake_3.bench` | I've marked a spot for the Workbench. |
| 39 | 22:22 | 22:22 | 14 | J | yard | `hub_wake_3.bot_bay` | I've marked a spot for the Bot Bay. |
| 40 | 23:07 | 23:07 | 45 | J | yard | `hub_wake_3.clear` | Clear the hexes round the Spring Dome. Water doesn't like climbing over trash. |
| 41 | 27:31 | 27:31 | 264 | J | yard | `hub_wake_3.wake` | The Spring Dome is ready. Ochre has been thirsty for a long time. |
| 42 | 28:00 | 28:00 | 29 | N | wake | `hub_wake_3` | Water flows from the Spring Dome. |
| 43 | 28:02 | 28:06 | 6 | W | radio | `ochre_sam_3` | Sam took his breaks up here, in the shade. I think he left his goggles. |
| 44 | 28:07 | 28:13 | 7 | J | wake aside | `spring_terraces.1` | I'd forgotten how dark wet sand gets. |
| 45 | 28:58 | 28:58 | 45 | N | pickup | `find.dust_goggles` | New for your Collection: Dust Goggles. See it in the Codex (Juno). |
| 46 | 29:02 | 29:06 | 8 | W | radio | `ochre_green` | Look at the terraces, Lumi. That is the first green Ochre has grown since the mine closed. |
| 47 | 29:01 | 29:17 | 11 | N | letter | `set.ochre` | Last shift |
| 48 | 29:25 | 29:27 | 10 | N | event | `hiccup.2` | (robot) has the hiccups. Walk over and press (E). |
| 49 | 30:14 | 30:14 | 47 | J | chat | `plan.1` | What's the plan for today? |
| 50 | 30:17 | 30:17 | 3 | L | chat | `plan.2` | Pick it up. |
| 51 | 30:19 | 30:19 | 2 | J | chat | `plan.3` | And tomorrow? |
| 52 | 30:21 | 30:21 | 2 | L | chat | `plan.4` | Pick up the rest. |
| 53 | 32:39 | 32:39 | 138 | J | guide | `ochre_base3` | There is water on Ochre now. The depot can grow with it. |
| 54 | 34:36 | 34:36 | 117 | N | chapter end | `done.water_under_glass` | The spring is open, and grass is following it. |
| 55 | 34:38 | 34:43 | 7 | W | chapter | `chapter.wind_and_mirrors` | Now the power, Lumi. Wind from the pit and light from two suns. |
| 56 | 36:10 | 36:10 | 87 | N | event | `hiccup.3` | (robot) has the hiccups. Walk over and press (E). |
| 57 | 36:33 | 36:33 | 23 | J | flight | `hub_fly_4` | Next stop, Bench Cut. Pick it at the rocket. |
| 58 | 37:26 | 37:26 | 53 | J | yard | `hub_wake_4.bin` | These steps were cut for diggers, not for us. Trash bin first, down here. |
| 59 | 37:45 | 37:45 | 19 | J | yard | `hub_wake_4.spot` | Let's clear a spot for our crew at Bench Cut. |
| 60 | 38:16 | 38:16 | 31 | J | yard | `hub_wake_4.bench` | I've marked a spot for the Workbench. |
| 61 | 38:34 | 38:34 | 18 | J | yard | `hub_wake_4.bot_bay` | I've marked a spot for the Bot Bay. |
| 62 | 39:19 | 39:19 | 45 | J | yard | `hub_wake_4.clear` | Clear the hexes round the Wind Pump. Hold on to the light pieces. |
| 63 | 41:38 | 41:38 | 139 | J | yard | `hub_wake_4.outpost` | This outpost needs repairs. Follow me! |
| 64 | 41:54 | 41:54 | 16 | J | chat | `humming.1` | You're humming again. |
| 65 | 41:57 | 41:57 | 3 | L | chat | `humming.2` | I'm not. |
| 66 | 41:59 | 41:59 | 2 | J | chat | `humming.3` | It's the chorus now. |
| 67 | 43:21 | 43:21 | 82 | N | event | `hiccup.4` | (robot) has the hiccups. Walk over and press (E). |
| 68 | 43:55 | 43:55 | 34 | J | yard | `hub_wake_4.wake` | The Wind Pump is ready, and the wind never left. Let's introduce them. |
| 69 | 44:24 | 44:24 | 29 | N | wake | `hub_wake_4` | The Wind Pump powers the depot. |
| 70 | 44:26 | 44:30 | 6 | W | radio | `ochre_seed` | The wind used to carry dust across the whole pit. Today it carried a seed. |
| 71 | 44:31 | 44:37 | 7 | J | wake aside | `bench_cut.1` | Could they hear that bell at the bottom of the pit? |
| 72 | 45:57 | 45:57 | 80 | J | flight | `hub_fly_5` | Next stop, Mirror Field. Pick it at the rocket. |
| 73 | 46:50 | 46:50 | 53 | J | yard | `hub_wake_5.bin` | So many mirrors, and I can't see myself in one. Trash bin first! |
| 74 | 47:09 | 47:09 | 19 | J | yard | `hub_wake_5.spot` | Let's clear a spot for our crew at Mirror Field. |
| 75 | 47:40 | 47:40 | 31 | J | yard | `hub_wake_5.bench` | I've marked a spot for the Workbench. |
| 76 | 47:58 | 47:58 | 18 | J | yard | `hub_wake_5.bot_bay` | I've marked a spot for the Bot Bay. |
| 77 | 48:43 | 48:43 | 45 | J | yard | `hub_wake_5.clear` | Clear the hexes round the Sun Mirrors. They can't shine through all this. |
| 78 | 50:32 | 50:32 | 109 | N | event | `hiccup.5` | (robot) has the hiccups. Walk over and press (E). |
| 79 | 53:37 | 53:37 | 185 | J | yard | `hub_wake_5.wake` | The Sun Mirrors are ready. Two suns at once, so don't look straight in. |
| 80 | 53:48 | 53:48 | 11 | L | chat | `crumb.1` | There's a crumb in my chest. I can feel it rolling. |
| 81 | 54:06 | 54:06 | 18 | N | wake | `hub_wake_5` | The Sun Mirrors draw power from both suns. |
| 82 | 54:13 | 54:13 | 7 | J | wake aside | `mirror_field.1` | Think WREN saw that from up there? |
| 83 | 54:09 | 54:18 | 5 | J | guide | `ochre_sifters3` | The mirrors stand knee deep in sand. Sifters can clear it without a scratch. |
| 84 | 55:38 | 55:38 | 80 | W | radio | `ochre_power` | Wind and two suns, Lumi. That is all of Ochre's power. Now we need a full tank. |
| 85 | 56:54 | 56:54 | 76 | N | chapter end | `done.wind_and_mirrors` | The wind pump and the mirrors are charging the rocket. |
| 86 | 56:56 | 57:01 | 7 | W | chapter | `chapter.load_42` | One haul truck never left. He is still on the clock. |
| 87 | 56:57 | 57:08 | 7 | J | guide | `rocket_tier_3` | A bigger rocket can fly to more bases. |
| 88 | 57:17 | 57:26 | 18 | N | event | `hiccup.6` | (robot) has the hiccups. Walk over and press (E). |
| 89 | 58:03 | 58:03 | 37 | J | flight | `hub_fly_6` | Next stop, Truck Stop OH-7. Pick it at the rocket. |
| 90 | 58:56 | 58:56 | 53 | J | yard | `hub_wake_6.bin` | A truck, a diner and no customers. We'll open with a trash bin. |
| 91 | 59:15 | 59:15 | 19 | J | yard | `hub_wake_6.spot` | Let's clear a spot for our crew at Truck Stop OH-7. |
| 92 | 59:46 | 59:46 | 31 | J | yard | `hub_wake_6.bench` | I've marked a spot for the Workbench. |
| 93 | 60:04 | 60:04 | 18 | J | yard | `hub_wake_6.bot_bay` | I've marked a spot for the Bot Bay. |
| 94 | 60:49 | 60:49 | 45 | J | yard | `hub_wake_6.clear` | Clear the hexes round Haul Truck OH-7. There are very small tracks by his bumper. |
| 95 | 63:41 | 63:41 | 172 | J | yard | `hub_wake_6.outpost` | This outpost needs repairs. Follow me! |
| 96 | 64:28 | 64:28 | 47 | N | event | `hiccup.7` | (robot) has the hiccups. Walk over and press (E). |
| 97 | 65:23 | 65:23 | 55 | J | chat | `bins.1` | Do you ever just think about bins? |
| 98 | 65:27 | 65:27 | 4 | L | chat | `bins.2` | Every day. |
| 99 | 65:29 | 65:29 | 2 | J | chat | `bins.3` | Good. I thought it was only me. |
| 100 | 66:19 | 66:19 | 50 | J | yard | `hub_wake_6.wake` | Let's wake Haul Truck OH-7. That was a very long lunch break. |
| 101 | 66:48 | 66:48 | 29 | N | wake | `hub_wake_6` | Haul Truck OH-7 has fuel for the flight home. |
| 102 | 66:55 | 66:55 | 7 | J | wake aside | `truck_stop.1` | I'd leave a light on for the lizard. |
| 103 | 66:51 | 67:00 | 5 | J | guide | `ochre_base4` | The mirrors have light to spare. Give the depot a roof that makes power. |
| 104 | 68:56 | 68:56 | 116 | W | radio | `ochre_charge` | OH-7's fuel is aboard and the cells are charging. Now the dust, Lumi. |
| 105 | 70:48 | 70:48 | 112 | N | chapter end | `done.load_42` | OH-7's fuel is aboard, and the depot runs on the suns. |
| 106 | 70:50 | 70:55 | 7 | W | chapter | `chapter.slag_and_glass` | Two bases left, Lumi. The smelter, and the glass past it. |
| 107 | 70:51 | 71:02 | 7 | J | flight | `hub_fly_7` | Next stop, Slag Dunes. Pick it at the rocket. |
| 108 | 71:50 | 71:50 | 48 | J | yard | `hub_wake_7.bin` | Even the sand is black here, and soon I will be too. Trash bin first. |
| 109 | 72:09 | 72:09 | 19 | J | yard | `hub_wake_7.spot` | Let's clear a spot for our crew at Slag Dunes. |
| 110 | 72:19 | 72:19 | 10 | N | event | `hiccup.8` | (robot) has the hiccups. Walk over and press (E). |
| 111 | 72:40 | 72:40 | 21 | J | yard | `hub_wake_7.bench` | I've marked a spot for the Workbench. |
| 112 | 72:58 | 72:58 | 18 | J | yard | `hub_wake_7.bot_bay` | I've marked a spot for the Bot Bay. |
| 113 | 73:43 | 73:43 | 45 | J | yard | `hub_wake_7.clear` | Clear the hexes round the Smelter Stack. Its top is lying down here with us. |
| 114 | 76:53 | 76:53 | 190 | J | yard | `hub_wake_7.outpost` | This outpost needs repairs. Follow me! |
| 115 | 77:02 | 77:02 | 9 | J | chat | `sit_down.1` | What will you do when it's all clean? |
| 116 | 77:06 | 77:06 | 4 | L | chat | `sit_down.2` | Sit down. |
| 117 | 77:08 | 77:08 | 2 | J | chat | `sit_down.3` | You can't sit down. |
| 118 | 77:11 | 77:11 | 3 | L | chat | `sit_down.4` | I'll have time to learn. |
| 119 | 79:04 | 79:04 | 113 | N | event | `hiccup.9` | (robot) has the hiccups. Walk over and press (E). |
| 120 | 79:43 | 79:43 | 39 | J | yard | `hub_wake_7.wake` | The Smelter Stack is ready. It only ever wanted to make glass. |
| 121 | 80:12 | 80:12 | 29 | N | wake | `hub_wake_7` | The Smelter Stack calls the next shift. |
| 122 | 80:15 | 80:19 | 7 | J | guide | `ochre_sifters5` | The stack is lit, and the dunes round it are loose. Five Sifters could keep up. |
| 123 | 80:19 | 80:26 | 7 | J | wake aside | `slag_dunes.1` | An echo would have hit the same note. |
| 124 | 82:57 | 82:57 | 151 | J | flight | `hub_fly_8` | Next stop, Sun-Glass Flats. Pick it at the rocket. |
| 125 | 83:56 | 83:56 | 59 | J | yard | `hub_wake_8.bin` | The ground is glass here, so put things down gently. Trash bin first. |
| 126 | 84:15 | 84:15 | 19 | J | yard | `hub_wake_8.spot` | Let's clear a spot for our crew at Sun-Glass Flats. |
| 127 | 84:46 | 84:46 | 31 | J | yard | `hub_wake_8.bench` | I've marked a spot for the Workbench. |
| 128 | 85:04 | 85:04 | 18 | J | yard | `hub_wake_8.bot_bay` | I've marked a spot for the Bot Bay. |
| 129 | 85:49 | 85:49 | 45 | J | yard | `hub_wake_8.clear` | Clear the hexes round the Survey Mast. It has bent down to look at something. |
| 130 | 86:15 | 86:15 | 26 | N | event | `hiccup.10` | (robot) has the hiccups. Walk over and press (E). |
| 131 | 88:44 | 88:44 | 149 | J | chat | `morale.1` | I carry things too, you know. |
| 132 | 88:47 | 88:47 | 3 | L | chat | `morale.2` | What do you carry? |
| 133 | 88:50 | 88:50 | 3 | J | chat | `morale.3` | Morale. |
| 134 | 90:31 | 90:31 | 101 | J | yard | `hub_wake_8.outpost` | This outpost needs repairs. Follow me! |
| 135 | 93:00 | 93:00 | 149 | N | event | `hiccup.11` | (robot) has the hiccups. Walk over and press (E). |
| 136 | 94:19 | 94:19 | 79 | J | yard | `hub_wake_8.wake` | The Survey Mast is ready. Time to stand up straight again. |
| 137 | 94:48 | 94:48 | 29 | N | wake | `hub_wake_8` | The Survey Mast can see all eight bases. |
| 138 | 94:50 | 94:54 | 6 | W | chapter | `chapter.lamp_line` | Sam left one job unfinished, Lumi. The lamps along the haul roads. |
| 139 | 94:50 | 95:01 | 7 | W | radio | `ochre_lamp_1` | I found Sam's map, Lumi. A lamp every forty paces, so nobody got lost in the dust. |
| 140 | 94:48 | 95:20 | 19 | N | chapter end | `done.slag_and_glass` | All eight bases are awake, and WREN hears a call in the static. |
| 141 | 94:55 | 95:28 | 8 | J | wake aside | `glass_flats.1` | We'd be one dot on that map, you and me. |
| 142 | 95:38 | 95:38 | 10 | W | radio | `ochre_road_glass` | It still works. Walk the road and the rest will wake. The rocket will meet you at the far end. |
| 143 | 99:02 | 99:02 | 204 | W | radio | `ochre_camps_two` | B shift slept out here when the dust closed the roads, Lumi. Look in at two of their camps. |
| 144 | 99:45 | 99:45 | 43 | N | event | `hiccup.12` | (robot) has the hiccups. Walk over and press (E). |
| 145 | 100:34 | 100:34 | 49 | J | chat | `shortcut.1` | I know a short cut. |
| 146 | 100:37 | 100:37 | 3 | L | chat | `shortcut.2` | You said that last time. |
| 147 | 100:40 | 100:40 | 3 | J | chat | `shortcut.3` | It was short. It just went somewhere else. |
| 148 | 101:08 | 101:08 | 28 | W | radio | `ochre_road_spring` | Sam wrote inside the last lid: goggles on at the Flats, even at night. |
| 149 | 107:02 | 107:02 | 354 | W | radio | `ochre_gates` | The spring is awake, Lumi, and six old gardens beside it are still dry. |
| 150 | 107:10 | 107:10 | 8 | N | event | `hiccup.13` | (robot) has the hiccups. Walk over and press (E). |
| 151 | 109:03 | 109:03 | 113 | J | guide | `ochre_sifters8` | At the spring he wrote: fill every bottle. The dune road is next. Send more Sifters ahead. |
| 152 | 110:44 | 110:44 | 101 | W | radio | `ochre_road_slag` | For the dune road he wrote: if the dust comes, stay by a lamp. One of us will come. |
| 153 | 116:32 | 116:32 | 348 | W | radio | `ochre_bells` | The smelter crew blew glass bells here after work, Lumi. Their hooks are empty now. |
| 154 | 116:35 | 116:43 | 11 | N | event | `hiccup.14` | (robot) has the hiccups. Walk over and press (E). |
| 155 | 117:24 | 117:24 | 41 | J | chat | `heavy_and_fizzy.1` | What does a full chest feel like? |
| 156 | 117:28 | 117:28 | 4 | L | chat | `heavy_and_fizzy.2` | Heavy. And a bit fizzy. |
| 157 | 117:31 | 117:31 | 3 | J | chat | `heavy_and_fizzy.3` | That's the batteries. |
| 158 | 118:44 | 118:44 | 73 | W | radio | `ochre_road_wheel` | At the smelter: warm your hands, then keep walking. He knew every lamp by heart. |
| 159 | 124:00 | 124:00 | 316 | N | event | `hiccup.15` | (robot) has the hiccups. Walk over and press (E). |
| 160 | 124:02 | 124:07 | 7 | W | radio | `ochre_camps` | Two camps are awake, Lumi. Three more are out there, and the rocket knows the way. |
| 161 | 125:20 | 125:20 | 73 | W | radio | `ochre_road_bench` | Sam brought all of B shift down this road in the big storm. He counted them twice. |
| 162 | 128:02 | 128:02 | 162 | W | radio | `ochre_organ` | Hear the wind up here? B shift bolted old drill pipes to the rim, so it could play them something. |
| 163 | 129:04 | 129:04 | 62 | J | chat | `soup.1` | That microwave still has someone's soup in it. |
| 164 | 129:08 | 129:08 | 4 | L | chat | `soup.2` | Is it still good? |
| 165 | 129:11 | 129:11 | 3 | J | chat | `soup.3` | It waved at me. |
| 166 | 130:06 | 130:06 | 55 | N | chapter end | `done.lamp_line` | The high roads are lit, from the depot to Bench Cut. |
| 167 | 130:08 | 130:13 | 7 | W | chapter | `chapter.last_road` | Half the line is lit. The other half goes the long way round. |
| 168 | 130:09 | 130:20 | 7 | J | guide | `ochre_base5` | That is the high side lit. The long roads need more power than the depot has now. |
| 169 | 130:45 | 130:45 | 25 | N | event | `hiccup.16` | (robot) has the hiccups. Walk over and press (E). |
| 170 | 132:32 | 132:32 | 107 | W | radio | `ochre_drawings` | Somebody drew big plans for this pad, Lumi. Have a look before the long road. |
| 171 | 135:02 | 135:02 | 150 | W | radio | `ochre_road_truck_half` | The longest road of all, Lumi. Sam says to bring a song for this one. |
| 172 | 139:02 | 139:02 | 240 | W | radio | `ochre_road_truck` | Halfway. Sam slept here once, against the wheel of a truck. Best night of the job, he wrote. |
| 173 | 143:02 | 143:02 | 240 | W | radio | `ochre_photos` | Sam had a camera, Lumi. His tin box still stands by the diner. |
| 174 | 143:12 | 143:12 | 10 | J | chat | `updates.1` | This laptop wants to install some updates. |
| 175 | 143:16 | 143:16 | 4 | L | chat | `updates.2` | How many? |
| 176 | 143:18 | 143:18 | 2 | J | chat | `updates.3` | All of them. |
| 177 | 143:30 | 143:30 | 12 | N | event | `hiccup.17` | (robot) has the hiccups. Walk over and press (E). |
| 178 | 145:02 | 145:02 | 92 | W | radio | `ochre_road_far_half` | At the truck stop: say good night to the lizard. So it was here all along. |
| 179 | 148:02 | 148:02 | 180 | W | radio | `ochre_road_far` | He wrote about rain in this one. It rained here once. He drew a star next to it. |
| 180 | 150:02 | 150:02 | 120 | W | radio | `ochre_mirrors` | Sam led the sun across this yard with hand mirrors, all the way to his tea boiler. |
| 181 | 150:15 | 150:15 | 13 | N | event | `hiccup.18` | (robot) has the hiccups. Walk over and press (E). |
| 182 | 152:32 | 152:32 | 137 | W | radio | `ochre_road_last` | No note in the next one. The mine closed before Sam got this far. It is ours to finish. |
| 183 | 160:32 | 160:32 | 480 | W | radio | `ochre_switch` | That was the last lamp. The switch for the line is at the depot's tower. Let's go home. |
| 184 | 161:00 | 161:00 | 28 | N | event | `hiccup.19` | (robot) has the hiccups. Walk over and press (E). |
| 185 | 162:07 | 162:07 | 67 | W | film | `lamps.1` | Here it comes. |
| 186 | 162:19 | 162:19 | 12 | W | film | `lamps.2` | Every road on Ochre, Sam. You can stop counting now. |
| 187 | 162:31 | 162:31 | 12 | W | film | `lamps.3` | Whoever is out there in the dust, there is a light to walk to. |
| 188 | 162:48 | 162:48 | 17 | N | chapter end | `done.last_road` | Every road on Ochre is lit. Nobody gets lost here again. |
| 189 | 162:50 | 162:55 | 7 | W | chapter | `chapter.last_order` | Somebody saw the lights, Lumi. He is calling from the truck stop. |
| 190 | 162:50 | 163:03 | 8 | W | radio | `ochre_haul_call` | It is OH-7, Lumi. After all these years, the old truck is calling the depot. |
| 191 | 164:50 | 164:50 | 107 | W | radio | `ochre_load_glass` | One order was never sent: load 42. OH-7 can't roll now, but his little brother OH-3 can. |
| 192 | 168:02 | 168:02 | 192 | W | radio | `ochre_haul_spring` | Glass bricks, for a wall. The rest is at the spring. Walk ahead, Lumi, and he won't have to stop. |
| 193 | 171:19 | 171:19 | 197 | N | event | `hiccup.20` | (robot) has the hiccups. Walk over and press (E). |
| 194 | 171:20 | 171:26 | 7 | W | radio | `ochre_load_green` | So that is load 42, a garden. The truck stop's cook ordered it, for the shade. |
| 195 | 174:08 | 174:08 | 162 | W | radio | `ochre_haul_flats` | Gently now, OH-3. The palms have never been on a truck before. |
| 196 | 177:14 | 177:14 | 186 | W | radio | `ochre_haul_mirror` | OH-7 keeps asking where his load is. I told him: under the lights, and on its way. |
| 197 | 180:38 | 180:38 | 204 | W | radio | `ochre_haul_home` | Last stretch, Lumi. OH-7 has switched on his headlights. One of them still works. |
| 198 | 183:32 | 183:32 | 174 | W | radio | `ochre_garden` | Right here, by his bumper. Leave the middle free. Somebody lives there. |
| 199 | 184:04 | 184:04 | 32 | N | event | `hiccup.21` | (robot) has the hiccups. Walk over and press (E). |
| 200 | 186:19 | 186:19 | 135 | W | film | `load_42.1` | New page in his log. Load 42: delivered. |
| 201 | 186:31 | 186:31 | 12 | W | film | `load_42.2` | Signed for by one lizard. |
| 202 | 186:43 | 186:43 | 12 | W | film | `load_42.3` | No more orders, OH-7. You can rest now. We'll leave the lights on. |
| 203 | 187:02 | 187:02 | 19 | W | radio | `ochre_exit` | There's a voice under the static. Let's see if we can get a fix on it. |
| 204 | 187:13 | 187:13 | 11 | L | chat | `gerald.1` | I have to stop giving the tyres names. |
| 205 | 187:17 | 187:17 | 4 | L | chat | `gerald.2` | Goodbye, Gerald. |
| 206 | 188:03 | 188:03 | 46 | N | receipt | `tech.deep_drill` | New tech: Deep Drill. Ochre's drill lets Verdance recover beyond 68%. |
| 207 | 190:00 | 190:00 | 117 | N | chapter end | `done.last_order` | Load 42 is delivered. OH-7 has a garden, and no more orders. |
| 208 | 190:02 | 190:08 | 8 | W | chapter | `chapter.whole_pit` | The crews can hold Ochre now. I would still like to see it green. |
| 209 | 190:03 | 190:15 | 7 | W | departure | `exit.gate` | Ochre will keep going without us. Tidewell is open. |
| 210 | 190:03 | 190:32 | 17 | W | departure | `exit.meter` | To go home we need 10 fuel and 10 power. We have 3 fuel and 5 power. |
| 211 | 190:03 | 190:40 | 8 | W | departure | `exit.voice.1` | The voice is on Tidewell, Lumi. It calls every hour, on the hour. Nobody has answered yet. |
| 212 | 190:03 | 190:50 | 10 | W | departure | `exit.next` | Tidewell is next. Its sea water can be made into fuel. And someone is calling. |

</details>

### Tidewell

Use the right-hand 25 December run in `docs/PACING.md` lines 35–48. Base 6 begins at 41. The base 6–9 run goes to 124, with about 12, 17 and 12 minutes at 6, 8 and 9. Finish mail on the way to Tern Rocks. Rime opens at 239 with 30% clean. Later shorter tasks can bring this forward. Assume the 2%, 4%, 6% and 25% cards have already been met, with one screen-free visit to Saltpan, North Quay and the Old Ferry Dock after their boot thresholds. The mail counts 16 non-buoy finds over seven legs. Take the watch without losing the beam, then recover the six shore items. No optional Far Light.

| Minute | Starts | ≤10 s inside | Cue numbers | Proposed cut or move |
|---|---|---|---|---|
| 53 | 6 | 4 | 104–109 | The wake and the chapter ending both report the bell. Cut the ending, then postpone the boot until after the boat instruction. |
| 239 | 6 | 4 | 358–363 | Keep the discovery about Rime. Let the map carry the chart notice and delay Ruth’s evening count until a return. |
| 228 | 6 | 2 | 331–336 | Keep Ruth’s log and the bearing. Drop the spoken recap about the lamps while the horizon already shows them. |
| 225 | 5 | 3 | 318–322 | Keep the first bearing and how to turn the light. Trim the tide description after WREN’s watch introduction. |
| 141 | 5 | 3 | 220–224 | The wake covers the terns. Cut the chapter-end recap and keep the first radio instruction about the whale. |

WREN and Juno on the same step within ten seconds include `tw_grove_3` (8 s), `tw_grove_5` (7 s).

Estimated expiries include `hub_fly_3` at 15:22, `sunk_pier.1` at 173:46. Additional silent cards include `rocket_tier_2`  (card only), `tw_pct10`  (already met), `tw_pct15`  (already met), `tw_pct20`  (already met), `tw_pct25`  (already met).

Scene sources include planet/planets/tidewell/ · mail_run.gd · song_run.gd · grove_run.gd · lost_run.gd · wind_watch.gd · wind_shore.gd · harbour_answer.gd and the matching words files.

<details>
<summary>Tidewell · estimated route clock and 365 message starts</summary>

The following route clock gives the assumed card boundary in minutes and seconds. The first Verdance card is approximate while the opening hands back control. A satisfied card can fold with no speech. A listed hub number includes the home base.

| At | Step | At | Step | At | Step |
|---|---|---|---|---|---|
| 0:00 | `tw_pad` | 1:54 | `tower` | 2:42 | `tw_salt` |
| 3:30 | `tw_dredger` | 4:36 | `tw_keepsake` | 5:42 | `hub_fly_2` |
| 6:30 | `hub_wake_2` | 10:48 | `tw_keepsake2` | 11:30 | `tw_haulbug` |
| 12:06 | `tw_hex25` | 13:12 | `tw_base3` | 14:06 | `tw_tower2` |
| 14:54 | `hub_fly_3` | 15:36 | `hub_wake_3` | 20:00 | `tw_keepsake3` |
| 20:48 | `tw_crew10` | 21:48 | `tw_research3` | 22:54 | `tw_hex50` |
| 23:54 | `rocket_tier_2` | 24:30 | `hub_fly_4` | 25:12 | `hub_wake_4` |
| 29:42 | `tw_cd` | 30:24 | `tw_dredger2` | 31:00 | `tw_hex100` |
| 32:24 | `hub_fly_5` | 33:06 | `hub_wake_5` | 38:06 | `tw_tower3` |
| 39:12 | `tw_pct10` | 39:36 | `rocket_tier_3` | 40:18 | `hub_fly_6` |
| 41:00 | `hub_wake_6` | 53:00 | `tw_mail_boat` | 56:00 | `tw_mail_reef` |
| 61:00 | `tw_dredger_3` | 62:00 | `tw_base4` | 63:00 | `hub_fly_7` |
| 64:00 | `hub_wake_7` | 75:00 | `tw_mail_quay` | 80:00 | `tw_crew15` |
| 82:00 | `tw_pct15` | 83:00 | `hub_fly_8` | 84:00 | `hub_wake_8` |
| 101:00 | `tw_mail_ferry` | 105:00 | `tw_mail_barge` | 109:00 | `tw_research8` |
| 110:00 | `tw_pct20` | 111:00 | `hub_fly_9` | 112:00 | `hub_wake_9` |
| 124:00 | `tw_dredger_4` | 125:00 | `tw_mail_hill` | 127:00 | `tw_mail_bell` |
| 129:00 | `tw_mail_home` | 131:00 | `hub_fly_10` | 132:00 | `hub_wake_10` |
| 141:00 | `tw_song_boat` | 143:00 | `tw_song_1` | 145:00 | `tw_song_2` |
| 147:00 | `tw_song_3` | 149:00 | `tw_song_free` | 151:00 | `tw_song_breath` |
| 153:00 | `tw_song_feed` | 155:00 | `tw_song_bells` | 157:00 | `tw_song_horn` |
| 159:00 | `tw_song_deep` | 161:00 | `tw_song_log` | 163:00 | `hub_fly_11` |
| 164:00 | `hub_wake_11` | 173:00 | `tw_grove_load` | 175:00 | `tw_grove_1` |
| 177:00 | `tw_grove_2` | 179:00 | `tw_grove_3` | 181:00 | `tw_grove_4` |
| 183:00 | `tw_grove_5` | 185:00 | `tw_grove_quay` | 187:00 | `hub_fly_12` |
| 188:00 | `hub_wake_12` | 198:00 | `tw_lost_log` | 200:00 | `tw_lost_1` |
| 202:00 | `tw_lost_2` | 204:00 | `tw_lost_3` | 206:00 | `tw_lost_chart` |
| 208:00 | `tw_lost_sound` | 210:00 | `tw_lost_raise` | 212:00 | `tw_lost_home` |
| 214:00 | `tw_wind_warn` | 216:00 | `tw_wind_1` | 218:00 | `tw_wind_2` |
| 220:00 | `tw_wind_3` | 222:00 | `tw_wind_4` | 224:00 | `tw_wind_5` |
| 225:00 | `tw_wind_watch` | 231:00 | `tw_wind_shore` | 233:48 | `tw_wind_lamp` |
| 235:24 | `tw_answer` | 236:30 | `tw_pct25` |  |  |

**Message starts.** Due is the modelled cue time. Start includes estimated waits. Gap is measured in seconds. Source IDs identify the step, location, scene or chat. A suffix names a substep or beat. Text identifies the cue in English, with live values and control names represented by labels. Chapter and reward combinations use the leading text. Wake rows show the headline.

| # | Due | Start | Gap | Who | Kind | Source | Cue |
|---|---|---|---|---|---|---|---|
| 1 | 0:08 | 0:08 | – | N | record | `codex.arrive` | Codex (Juno) · Dredging schedule, final revision |
| 2 | 0:17 | 0:17 | 9 | J | guide | `tw_pad` | Clear a little ground by the pad, Lumi. Then we listen. |
| 3 | 0:26 | 0:26 | 9 | N | record | `museum.note` | Ochre can have a museum of its own now, at its home base. |
| 4 | 1:57 | 1:57 | 91 | J | guide | `tower` | This radio only plays the harbour's old call. A tower would let WREN through. |
| 5 | 2:42 | 2:42 | 45 | W | signal | `arrive.1` | Tidewell. You kept a seed safe for 300 years, Lumi. Hear that radio? The gardeners left a message. |
| 6 | 2:44 | 2:53 | 11 | W | radio | `tw_salt` | The islanders paid each other in Salt. Every bale we burn makes more. |
| 7 | 3:30 | 3:30 | 37 | N | chapter end | `done.tw_radio` | The tower stands, and WREN can hear the harbour. |
| 8 | 3:32 | 3:37 | 7 | W | chapter | `chapter.tw_under` | Most of the trash here is under the water, Lumi. |
| 9 | 3:33 | 3:43 | 6 | J | guide | `tw_dredger` | A Dredger lifts trash out of the water and leaves bales on the shore. |
| 10 | 4:38 | 4:38 | 55 | W | radio | `tw_keepsake` | Someone kept that radio going, Lumi. I'd like to know who they were. |
| 11 | 5:40 | 5:40 | 62 | N | pickup | `find.keeper_log` | New for your Collection: Keeper's Log. See it in the Codex (Juno). |
| 12 | 5:44 | 5:48 | 8 | W | chapter | `chapter.tw_quay` | The radio asks about mangroves on the north quay. |
| 13 | 5:42 | 5:55 | 7 | N | chapter end | `done.tw_under` | A Dredger is lifting the trash off the seabed. |
| 14 | 5:45 | 6:13 | 18 | J | flight | `hub_fly_2` | Next stop, North Quay. Pick it at the rocket. |
| 15 | 6:38 | 6:38 | 25 | J | yard | `hub_wake_2.bin` | Little stakes in the mud, all in a row. Trash bin first, then we look closer. |
| 16 | 6:57 | 6:57 | 19 | J | yard | `hub_wake_2.spot` | Let's clear a spot for our crew at North Quay. |
| 17 | 7:28 | 7:28 | 31 | J | yard | `hub_wake_2.bench` | I've marked a spot for the Workbench. |
| 18 | 7:46 | 7:46 | 18 | J | yard | `hub_wake_2.bot_bay` | I've marked a spot for the Bot Bay. |
| 19 | 7:55 | 7:55 | 9 | L | chat | `football.1` | Someone kicked this and went home for dinner. |
| 20 | 7:59 | 7:59 | 4 | L | chat | `football.2` | It must be my turn by now. |
| 21 | 8:31 | 8:31 | 32 | J | yard | `hub_wake_2.clear` | Clear the hexes round the Quay Pump. The mangroves are waiting for their water. |
| 22 | 10:19 | 10:19 | 108 | J | yard | `hub_wake_2.wake` | The Quay Pump is ready. One good push, and the trees get a drink. |
| 23 | 10:48 | 10:48 | 29 | N | wake | `hub_wake_2` | The Quay Pump waters the mangroves again. |
| 24 | 10:50 | 10:55 | 7 | W | radio | `tw_keepsake2` | A can a week, two in a storm. That lamp burned for years after the last boat left. |
| 25 | 10:55 | 11:04 | 9 | J | wake aside | `north_quay.1` | Somebody walked home with one wet foot. |
| 26 | 11:28 | 11:28 | 24 | N | pickup | `find.oil_can` | New for your Collection: Lamp Oil Can. See it in the Codex (Juno). |
| 27 | 11:33 | 11:37 | 9 | J | guide | `tw_haulbug` | The salt pans had carts for this once. A Haul Bug will do nicely. |
| 28 | 12:08 | 12:08 | 31 | W | radio | `tw_hex25` | The mangroves are alive, Lumi. They are only as tall as your lamp. |
| 29 | 13:15 | 13:15 | 67 | J | guide | `tw_base3` | The pans can power more robots if you build the base up. |
| 30 | 14:08 | 14:08 | 53 | W | radio | `tw_tower2` | Boost the tower, Lumi. I want to answer that harbour call on its own channel. |
| 31 | 14:54 | 14:54 | 46 | W | signal | `signal_up.2` | Much better. I can hear the wind where you are. |
| 32 | 14:56 | 15:00 | 6 | W | chapter | `chapter.tw_corran` | Corran dredged this whole sea. Its rig is still out there. |
| 33 | 14:54 | 15:07 | 7 | N | chapter end | `done.tw_quay` | The mangroves are alive, and North Quay is awake. |
| 34 | 15:44 | 15:44 | 37 | J | yard | `hub_wake_3.bin` | Corran took everything but the rig. Let's add a trash bin. |
| 35 | 16:03 | 16:03 | 19 | J | yard | `hub_wake_3.spot` | Let's clear a spot for our crew at Corran Rig. |
| 36 | 16:34 | 16:34 | 31 | J | yard | `hub_wake_3.bench` | I've marked a spot for the Workbench. |
| 37 | 16:52 | 16:52 | 18 | J | yard | `hub_wake_3.bot_bay` | I've marked a spot for the Bot Bay. |
| 38 | 17:37 | 17:37 | 45 | J | yard | `hub_wake_3.clear` | Clear the hexes round the Bucket Crane. The gulls have been using it as a chair. |
| 39 | 18:17 | 18:17 | 40 | J | yard | `hub_wake_3.outpost` | This outpost needs repairs. Follow me! |
| 40 | 19:31 | 19:31 | 74 | J | yard | `hub_wake_3.wake` | Let's wake the Bucket Crane. It has a lot to make up for. |
| 41 | 19:41 | 19:41 | 10 | J | chat | `best_before.1` | This says 'best before', and then it's rubbed off. |
| 42 | 19:45 | 19:45 | 4 | L | chat | `best_before.2` | Before what? |
| 43 | 19:47 | 19:47 | 2 | J | chat | `best_before.3` | Before us, I think. |
| 44 | 20:00 | 20:00 | 13 | N | wake | `hub_wake_3` | The Bucket Crane now lifts silt off the reef. |
| 45 | 20:02 | 20:07 | 7 | W | radio | `tw_keepsake3` | Channel 9, every hour on the hour. She never knew if anyone was listening. We are. |
| 46 | 20:07 | 20:17 | 10 | J | wake aside | `corran_rig.1` | That last gull nearly slept through it. |
| 47 | 20:46 | 20:46 | 29 | N | pickup | `find.headset` | New for your Collection: Radio Headset. See it in the Codex (Juno). |
| 48 | 20:50 | 20:54 | 8 | W | radio | `tw_crew10` | Corran dug this seabed bare in a few years. Putting it right will take longer. I do not mind. |
| 49 | 20:49 | 21:06 | 12 | N | letter | `set.tidewell` | Leave the radio on |
| 50 | 21:00 | 21:16 | 10 | N | event | `hiccup.1` | (robot) has the hiccups. Walk over and press (E). |
| 51 | 21:50 | 21:50 | 34 | W | radio | `tw_research3` | The rig crew wrote down every trick they had for heavy trash. Let's use them for something better. |
| 52 | 22:56 | 22:56 | 66 | W | radio | `tw_hex50` | Ruth stayed behind to keep this radio on. Let's clean up her harbour. |
| 53 | 24:33 | 24:33 | 97 | J | flight | `hub_fly_4` | Next stop, The Ore Barge. Pick it at the rocket. |
| 54 | 25:20 | 25:20 | 47 | J | yard | `hub_wake_4.bin` | It's only half sunk, and I like the other half. Trash bin first. |
| 55 | 25:39 | 25:39 | 19 | J | yard | `hub_wake_4.spot` | Let's clear a spot for our crew at The Ore Barge. |
| 56 | 26:10 | 26:10 | 31 | J | yard | `hub_wake_4.bench` | I've marked a spot for the Workbench. |
| 57 | 26:28 | 26:28 | 18 | J | yard | `hub_wake_4.bot_bay` | I've marked a spot for the Bot Bay. |
| 58 | 27:13 | 27:13 | 45 | J | yard | `hub_wake_4.clear` | Clear the hexes round the Barge Stack. This ship has carried enough. |
| 59 | 27:57 | 27:57 | 44 | J | yard | `hub_wake_4.outpost` | This outpost needs repairs. Follow me! |
| 60 | 28:11 | 28:11 | 14 | N | event | `hiccup.2` | (robot) has the hiccups. Walk over and press (E). |
| 61 | 29:13 | 29:13 | 62 | J | yard | `hub_wake_4.wake` | Let's wake the Barge Stack. And no more leaking after this, barge. |
| 62 | 29:42 | 29:42 | 29 | N | wake | `hub_wake_4` | The Ore Barge has stopped leaking. |
| 63 | 29:44 | 29:48 | 6 | W | radio | `tw_cd` | It was a long shift out on the rigs. They must have had something to listen to. |
| 64 | 29:49 | 29:55 | 7 | J | wake aside | `ore_barge.1` | Was that an echo or another boat? |
| 65 | 30:22 | 30:22 | 27 | N | pickup | `disc.tidewell` | New CD: (title) by (artist), from (world). Press (Juno) at the CD player. Juno’s Music upgrade lets you play anywhere. |
| 66 | 30:26 | 30:35 | 13 | W | radio | `tw_dredger2` | Corran ran forty dredgers on this sea. Two of ours can start putting it back. |
| 67 | 31:02 | 31:02 | 27 | W | radio | `tw_hex100` | The barge's log says the tide used to bring driftwood. Now it brings drums. I would like the driftwood back. |
| 68 | 31:25 | 31:25 | 23 | J | chat | `message.1` | All these bottles, and not one message. |
| 69 | 31:29 | 31:29 | 4 | L | chat | `message.2` | This one has a spider in it. |
| 70 | 31:32 | 31:32 | 3 | J | chat | `message.3` | Did it write anything? |
| 71 | 32:24 | 32:24 | 52 | N | chapter end | `done.tw_corran` | The rig lifts silt now, and the barge has stopped leaking. |
| 72 | 32:26 | 32:31 | 7 | W | chapter | `chapter.tw_reef` | Clean water is reaching the reef. The nets are still on it, Lumi. |
| 73 | 32:27 | 32:38 | 7 | J | flight | `hub_fly_5` | Next stop, Coral Reach. Pick it at the rocket. |
| 74 | 33:14 | 33:14 | 36 | J | yard | `hub_wake_5.bin` | The coral is as white as snow, and it shouldn't be. Trash bin first. |
| 75 | 33:33 | 33:33 | 19 | J | yard | `hub_wake_5.spot` | Let's clear a spot for our crew at Coral Reach. |
| 76 | 34:04 | 34:04 | 31 | J | yard | `hub_wake_5.bench` | I've marked a spot for the Workbench. |
| 77 | 34:22 | 34:22 | 18 | J | yard | `hub_wake_5.bot_bay` | I've marked a spot for the Bot Bay. |
| 78 | 35:07 | 35:07 | 45 | J | yard | `hub_wake_5.clear` | Clear the hexes round the Reef Beacon. What we pick up can't fall into the sea. |
| 79 | 36:00 | 36:00 | 53 | N | mark call | `tw_boot_post.call` | There is a boot on a post at Saltpan Landing now. |
| 80 | 36:09 | 36:09 | 9 | J | yard | `hub_wake_5.outpost` | This outpost needs repairs. Follow me! |
| 81 | 37:19 | 37:19 | 70 | N | job | `hub_wake_5.nets` | The nets are off. The coral already has some of its colour back. |
| 82 | 37:37 | 37:37 | 18 | J | yard | `hub_wake_5.wake` | Let's light the Reef Beacon. I hope the fish are still looking this way. |
| 83 | 38:06 | 38:06 | 29 | N | wake | `hub_wake_5` | The Reef Beacon calls the fish back. |
| 84 | 38:08 | 38:12 | 6 | W | radio | `tw_tower3` | The far islands only reach me as a crackle. A taller tower would fix that. |
| 85 | 38:13 | 38:19 | 7 | J | wake aside | `coral_reach.1` | Can the fish hear us through all that water? |
| 86 | 39:12 | 39:12 | 53 | W | signal | `signal_up.3` | Clear now. As if you were still up here in the dome. |
| 87 | 39:22 | 39:22 | 10 | N | event | `hiccup.3` | (robot) has the hiccups. Walk over and press (E). |
| 88 | 39:39 | 39:39 | 17 | J | guide | `rocket_tier_3` | A bigger rocket can fly to more bases. |
| 89 | 40:18 | 40:18 | 39 | N | chapter end | `done.tw_reef` | The reef is free of nets, and its beacon is lit. |
| 90 | 40:20 | 40:25 | 7 | W | chapter | `chapter.tw_bell` | The boats here steered home by a bell. Let's ring it. |
| 91 | 40:21 | 40:32 | 7 | J | flight | `hub_fly_6` | Next stop, Bell Moorings. Pick it at the rocket. |
| 92 | 41:08 | 41:08 | 36 | J | yard | `hub_wake_6.bin` | Buoys in rows, and not one boat. Then we'll moor a trash bin here. |
| 93 | 41:27 | 41:27 | 19 | J | yard | `hub_wake_6.spot` | Let's clear a spot for our crew at Bell Moorings. |
| 94 | 41:58 | 41:58 | 31 | J | yard | `hub_wake_6.bench` | I've marked a spot for the Workbench. |
| 95 | 42:16 | 42:16 | 18 | J | yard | `hub_wake_6.bot_bay` | I've marked a spot for the Bot Bay. |
| 96 | 43:01 | 43:01 | 45 | J | yard | `hub_wake_6.clear` | Clear the hexes round the Bell Buoy. Nobody can ring with their mouth full. |
| 97 | 43:12 | 43:12 | 11 | J | chat | `this_way_up.1` | The box says 'this way up'. |
| 98 | 43:15 | 43:15 | 3 | L | chat | `this_way_up.2` | It's upside down. |
| 99 | 43:18 | 43:18 | 3 | J | chat | `this_way_up.3` | Or we are. The box sounds very sure. |
| 100 | 46:33 | 46:33 | 195 | N | event | `hiccup.4` | (robot) has the hiccups. Walk over and press (E). |
| 101 | 48:19 | 48:19 | 106 | J | yard | `hub_wake_6.outpost` | This outpost needs repairs. Follow me! |
| 102 | 52:13 | 52:13 | 234 | N | job | `hub_wake_6.lamps` | Every mooring lamp is lit. Now ring the bell and the boats can find their way. |
| 103 | 52:31 | 52:31 | 18 | J | yard | `hub_wake_6.wake` | The Bell Buoy is ready. It's had three hundred years to think of a good note. |
| 104 | 53:00 | 53:00 | 29 | N | wake | `hub_wake_6` | The Bell Buoy guides boats through fog again. |
| 105 | 53:02 | 53:07 | 7 | W | chapter | `chapter.tw_mail` | Seven letters and one old boat, Lumi. Let's see if she still sails. |
| 106 | 53:02 | 53:14 | 7 | W | radio | `tw_mail_boat` | There is an old mail boat off the landing, Lumi. Its sacks are still full. |
| 107 | 53:00 | 53:32 | 18 | N | chapter end | `done.tw_bell` | The bell is ringing. The outer islands can hear it. |
| 108 | 53:07 | 53:39 | 7 | J | wake aside | `bell_moorings.1` | I felt that last ring in my bolts. |
| 109 | 53:44 | 53:44 | 5 | J | mark | `tw_boot_post` | One wet boot. Up there, somebody may see it and come back for it. |
| 110 | 56:02 | 56:02 | 138 | W | radio | `tw_mail_reef` | Seven letters nobody brought. The first is for Coral Reach. The old captain steered by the bells, so let's stand them up again. |
| 111 | 57:53 | 57:53 | 111 | N | pickup | `tw_mail_reef.3` | A postcard: "The soup was better at your place. Don't tell Mum." |
| 112 | 59:45 | 59:45 | 112 | N | pickup | `tw_mail_reef.6` | A postcard: "Saw a whale. Bram says it was a rock. It waved." |
| 113 | 61:03 | 61:03 | 78 | J | guide | `tw_dredger_3` | Three Dredgers can work the deep channel between the islands. |
| 114 | 61:18 | 61:18 | 15 | N | event | `hiccup.5` | (robot) has the hiccups. Walk over and press (E). |
| 115 | 62:02 | 62:02 | 44 | W | radio | `tw_base4` | The salt works ran three shifts once. Build it up and it can run ours. |
| 116 | 62:13 | 62:13 | 11 | L | chat | `gloves.1` | Gardening gloves! Now I only need a garden. And hands. |
| 117 | 63:00 | 63:00 | 47 | N | chapter end | `done.tw_mail` | The first letter is home, and the first bells are ringing. |
| 118 | 63:02 | 63:07 | 7 | W | chapter | `chapter.tw_outer` | Three more islands, Lumi. A child wrote to us from the first one. |
| 119 | 63:03 | 63:14 | 7 | J | flight | `hub_fly_7` | Next stop, Pim's Hill. Pick it at the rocket. |
| 120 | 64:08 | 64:08 | 54 | J | yard | `hub_wake_7.bin` | There's a view up here, behind all that trash. Let's start with the bin. |
| 121 | 64:27 | 64:27 | 19 | J | yard | `hub_wake_7.spot` | Let's clear a spot for our crew at Pim's Hill. |
| 122 | 64:58 | 64:58 | 31 | J | yard | `hub_wake_7.bench` | I've marked a spot for the Workbench. |
| 123 | 65:16 | 65:16 | 18 | J | yard | `hub_wake_7.bot_bay` | I've marked a spot for the Bot Bay. |
| 124 | 66:01 | 66:01 | 45 | J | yard | `hub_wake_7.clear` | Clear the hexes round the Hill Pump. Pim would want to see the water from here. |
| 125 | 68:29 | 68:29 | 148 | N | event | `hiccup.6` | (robot) has the hiccups. Walk over and press (E). |
| 126 | 70:43 | 70:43 | 134 | J | yard | `hub_wake_7.outpost` | This outpost needs repairs. Follow me! |
| 127 | 73:48 | 73:48 | 185 | L | chat | `spoon.1` | I found a nice spoon. |
| 128 | 73:51 | 73:51 | 3 | J | chat | `spoon.2` | That's trash. |
| 129 | 73:53 | 73:53 | 2 | L | chat | `spoon.3` | It's a nice spoon. |
| 130 | 73:56 | 73:56 | 3 | J | chat | `spoon.4` | Keep the spoon. |
| 131 | 74:13 | 74:13 | 17 | N | job | `hub_wake_7.pages` | That is the whole letter. Let's make this hill worth looking out from again. |
| 132 | 74:31 | 74:31 | 18 | J | yard | `hub_wake_7.wake` | The Hill Pump is ready. After that, I'd like to just look at the sea for a bit. |
| 133 | 75:00 | 75:00 | 29 | N | wake | `hub_wake_7` | The Hill Pump can water Grandad's tree. |
| 134 | 75:02 | 75:06 | 6 | W | radio | `tw_mail_quay` | Hear that? A bell, and another one answering. The next letter is a reply to a complaint. |
| 135 | 75:07 | 75:16 | 10 | J | wake aside | `pims_hill.1` | We could put our reply in that bottle. |
| 136 | 75:00 | 75:21 | 5 | N | mark call | `tw_left_pegs.call` | The crew at North Quay has hung something up to dry. |
| 137 | 76:02 | 76:02 | 41 | L | mark | `tw_left_pegs` | Ten pegs, five boots. Every one of them is a left one. |
| 138 | 76:15 | 76:15 | 13 | N | pickup | `tw_mail_quay.2` | A lunch box with Mr. Haddow's name on it. Something with a beak has opened it. |
| 139 | 78:08 | 78:08 | 113 | N | pickup | `tw_mail_quay.5` | Another lunch box. The note inside says: "For the gulls. Don't tell the harbour office." |
| 140 | 79:23 | 79:23 | 75 | N | pickup | `tw_mail_quay.7` | A postcard: "Your left boot is here. Your right boot is anyone's guess." |
| 141 | 80:03 | 80:03 | 40 | J | guide | `tw_crew15` | Four hundred people used to work this harbour. Fifteen robots and you will have to do. |
| 142 | 80:34 | 80:34 | 31 | N | event | `hiccup.7` | (robot) has the hiccups. Walk over and press (E). |
| 143 | 83:03 | 83:03 | 149 | J | flight | `hub_fly_8` | Next stop, Old Ferry Dock. Pick it at the rocket. |
| 144 | 84:08 | 84:08 | 65 | J | yard | `hub_wake_8.bin` | Look, lines to queue in! We're first, so let's build the trash bin. |
| 145 | 84:27 | 84:27 | 19 | J | yard | `hub_wake_8.spot` | Let's clear a spot for our crew at Old Ferry Dock. |
| 146 | 84:58 | 84:58 | 31 | J | yard | `hub_wake_8.bench` | I've marked a spot for the Workbench. |
| 147 | 85:16 | 85:16 | 18 | J | yard | `hub_wake_8.bot_bay` | I've marked a spot for the Bot Bay. |
| 148 | 85:29 | 85:29 | 13 | J | chat | `lantern.1` | Don't be afraid of the dark. I'm a lantern. |
| 149 | 85:33 | 85:33 | 4 | L | chat | `lantern.2` | I'm not afraid. |
| 150 | 85:36 | 85:36 | 3 | J | chat | `lantern.3` | I'll stay close anyway. For you. |
| 151 | 86:01 | 86:01 | 25 | J | yard | `hub_wake_8.clear` | Clear the hexes round the Ferry Crane. People stood here with all their bags. |
| 152 | 87:45 | 87:45 | 104 | N | event | `hiccup.8` | (robot) has the hiccups. Walk over and press (E). |
| 153 | 94:22 | 94:22 | 397 | J | yard | `hub_wake_8.outpost` | This outpost needs repairs. Follow me! |
| 154 | 94:30 | 94:30 | 8 | N | event | `hiccup.9` | (robot) has the hiccups. Walk over and press (E). |
| 155 | 97:09 | 97:09 | 159 | L | chat | `bag.1` | Something moved over there. |
| 156 | 97:12 | 97:12 | 3 | J | chat | `bag.2` | It's a bag. |
| 157 | 97:14 | 97:14 | 2 | L | chat | `bag.3` | It looked at me. |
| 158 | 97:17 | 97:17 | 3 | J | chat | `bag.4` | Then say good evening. |
| 159 | 100:13 | 100:13 | 176 | N | job | `hub_wake_8.freight` | All the freight is back at the dock. The crane can do the rest. |
| 160 | 100:31 | 100:31 | 18 | J | yard | `hub_wake_8.wake` | You carried the crates, I counted them. Now let's wake the Ferry Crane. |
| 161 | 101:00 | 101:00 | 29 | N | wake | `hub_wake_8` | The Ferry Crane is unloading freight again. |
| 162 | 101:02 | 101:07 | 7 | W | radio | `tw_mail_ferry` | I would have liked Mr. Haddow. This one has the ferry's stamp on it, Lumi. |
| 163 | 101:07 | 101:14 | 7 | J | wake aside | `ferry_dock.1` | Did the ferry leave at one, Lumi? |
| 164 | 102:09 | 102:09 | 55 | N | pickup | `tw_mail_ferry.2` | A seat from the ferry. Somebody scratched "best view" into the back. |
| 165 | 103:17 | 103:17 | 68 | N | pickup | `tw_mail_ferry.4` | Another ferry seat. The cushion was knitted by hand. |
| 166 | 104:26 | 104:26 | 69 | N | pickup | `tw_mail_ferry.6` | A third seat. That made room for six more people. |
| 167 | 105:00 | 105:00 | 34 | N | mark call | `tw_boot_mat.call` | There is a new bench at the Old Ferry Dock. |
| 168 | 105:02 | 105:07 | 7 | W | radio | `tw_mail_barge` | They took out the seats. So that is how everyone got away. On to the barge. The night shift is owed some mail. |
| 169 | 106:20 | 106:20 | 73 | N | pickup | `tw_mail_barge.3` | A postcard: "We named the new gull after you. It is also very loud." |
| 170 | 107:02 | 107:02 | 42 | J | mark | `tw_boot_mat` | There is room for a pair here. The sea only brought half of one. |
| 171 | 107:40 | 107:40 | 38 | N | pickup | `tw_mail_barge.6` | A postcard: "Practice on Tuesday. Bring the other half of the tuba." |
| 172 | 109:02 | 109:02 | 82 | W | radio | `tw_research8` | The ferry ran between every island on this sea. Its timetable is still on the wall. We can run one too. |
| 173 | 109:15 | 109:15 | 13 | N | event | `hiccup.10` | (robot) has the hiccups. Walk over and press (E). |
| 174 | 110:04 | 110:04 | 49 | J | chat | `something_on_your_face.1` | Do you think WREN can see us from up there? |
| 175 | 110:08 | 110:08 | 4 | L | chat | `something_on_your_face.2` | He sees everything. |
| 176 | 110:11 | 110:11 | 3 | J | chat | `something_on_your_face.3` | Then you should know there's jam on your face. |
| 177 | 111:03 | 111:03 | 52 | J | flight | `hub_fly_9` | Next stop, Kelp Shallows. Pick it at the rocket. |
| 178 | 112:08 | 112:08 | 65 | J | yard | `hub_wake_9.bin` | It's very bare down there. Trash bin first, and then we do some gardening. |
| 179 | 112:27 | 112:27 | 19 | J | yard | `hub_wake_9.spot` | Let's clear a spot for our crew at Kelp Shallows. |
| 180 | 112:58 | 112:58 | 31 | J | yard | `hub_wake_9.bench` | I've marked a spot for the Workbench. |
| 181 | 113:16 | 113:16 | 18 | J | yard | `hub_wake_9.bot_bay` | I've marked a spot for the Bot Bay. |
| 182 | 114:01 | 114:01 | 45 | J | yard | `hub_wake_9.clear` | Clear the hexes round the Kelp Mast. Kelp likes light, and trash only makes shade. |
| 183 | 116:26 | 116:26 | 145 | N | event | `hiccup.11` | (robot) has the hiccups. Walk over and press (E). |
| 184 | 119:19 | 119:19 | 173 | J | yard | `hub_wake_9.outpost` | This outpost needs repairs. Follow me! |
| 185 | 121:45 | 121:45 | 146 | J | chat | `resting_or_thinking.1` | Are we resting or thinking? |
| 186 | 121:48 | 121:48 | 3 | L | chat | `resting_or_thinking.2` | Which one looks better? |
| 187 | 121:51 | 121:51 | 3 | J | chat | `resting_or_thinking.3` | Thinking. |
| 188 | 121:53 | 121:53 | 2 | L | chat | `resting_or_thinking.4` | Then we're thinking. |
| 189 | 123:11 | 123:11 | 78 | N | event | `hiccup.12` | (robot) has the hiccups. Walk over and press (E). |
| 190 | 123:13 | 123:18 | 7 | N | job | `hub_wake_9.kelp` | The kelp lines are planted. The fish will find them. |
| 191 | 123:31 | 123:31 | 13 | J | yard | `hub_wake_9.wake` | The Kelp Mast is ready. Soon the fish can play hide and seek again. |
| 192 | 124:00 | 124:00 | 29 | N | wake | `hub_wake_9` | The Kelp Mast shows the way to the beds. |
| 193 | 124:02 | 124:06 | 6 | W | radio | `tw_dredger_4` | The dredging schedule called the kelp beds overburden. I call them a nursery. |
| 194 | 124:07 | 124:13 | 7 | J | wake aside | `kelp_shallows.1` | Looks like kelp grows in the wind, too. |
| 195 | 125:00 | 125:00 | 47 | N | chapter end | `done.tw_outer` | Pim's Hill, the ferry dock and the kelp beds are awake. |
| 196 | 125:02 | 125:07 | 7 | W | chapter | `chapter.tw_letters` | The islands are awake, and three letters are left in the sack. |
| 197 | 125:02 | 125:14 | 7 | W | radio | `tw_mail_hill` | The next letter has Pim's name on it. The writing is very large and very neat. |
| 198 | 125:20 | 125:32 | 18 | N | pickup | `tw_mail_hill.1` | A toy boat with a paper sail. On its side it says: Pim the First. |
| 199 | 126:00 | 126:00 | 28 | N | pickup | `tw_mail_hill.3` | Another toy boat: Pim the Faster. It has a bigger sail. |
| 200 | 126:40 | 126:40 | 40 | N | pickup | `tw_mail_hill.5` | The third toy boat: Pim the Unsinkable. It has been mended twice. |
| 201 | 127:02 | 127:02 | 22 | W | radio | `tw_mail_bell` | This one has no island on it. It says: to whoever hears the big bell. That is a long way out. |
| 202 | 128:30 | 128:30 | 88 | N | pickup | `tw_mail_bell.3` | A postcard: "Happy birthday! The cake is in the second sack. Was." |
| 203 | 129:02 | 129:02 | 32 | W | radio | `tw_mail_home` | I can hear it up here, Lumi. Every crew on the sea has stopped to listen. One letter left, and the box is at home. |
| 204 | 129:30 | 129:30 | 28 | N | pickup | `tw_mail_home.1` | A string of flags. It goes from the mast to the bow. |
| 205 | 130:30 | 130:30 | 60 | N | pickup | `tw_mail_home.3` | The other string of flags. Now she looks like a boat that somebody is waiting for. |
| 206 | 131:00 | 131:00 | 30 | N | chapter end | `done.tw_letters` | Every letter is home, and every bell on the sea is ringing. |
| 207 | 131:02 | 131:08 | 8 | W | chapter | `chapter.tw_terns` | The terns keep circling over Tern Rocks. Their chicks are lost, Lumi. |
| 208 | 131:03 | 131:16 | 8 | J | flight | `hub_fly_10` | Next stop, Tern Rocks. Pick it at the rocket. |
| 209 | 132:08 | 132:08 | 52 | J | yard | `hub_wake_10.bin` | The terns are watching us. Let's show them how a trash bin works. |
| 210 | 132:22 | 132:22 | 14 | N | event | `hiccup.13` | (robot) has the hiccups. Walk over and press (E). |
| 211 | 132:27 | 132:27 | 5 | J | yard | `hub_wake_10.bench` | I've marked a spot for the Workbench. |
| 212 | 132:45 | 132:45 | 18 | J | yard | `hub_wake_10.bot_bay` | I've marked a spot for the Bot Bay. |
| 213 | 133:03 | 133:03 | 18 | J | yard | `hub_wake_10.clear` | Clear the hexes round the Tern Light. Terns peck whoever is tallest. That's me. |
| 214 | 133:26 | 133:26 | 23 | J | chat | `not_going_anywhere.1` | Take your time. The trash isn't going anywhere. |
| 215 | 133:30 | 133:30 | 4 | L | chat | `not_going_anywhere.2` | That's the whole problem. |
| 216 | 139:00 | 139:00 | 330 | N | mark call | `tw_rain_boot.call` | WREN measures the rain at the Ore Barge now. With a boot. |
| 217 | 139:47 | 139:47 | 47 | N | event | `hiccup.14` | (robot) has the hiccups. Walk over and press (E). |
| 218 | 140:13 | 140:13 | 26 | N | job | `hub_wake_10.terns` | All six broods are home, and the terns are sitting with them. |
| 219 | 140:31 | 140:31 | 18 | J | yard | `hub_wake_10.wake` | Let's light the Tern Light. Quietly, the chicks have walked a long way. |
| 220 | 141:00 | 141:00 | 29 | N | wake | `hub_wake_10` | The Tern Light marks the rocks at night. |
| 221 | 141:02 | 141:06 | 6 | W | chapter | `chapter.tw_song` | Listen to the radio, Lumi. Something is singing, and it isn't us. |
| 222 | 141:02 | 141:13 | 7 | W | radio | `tw_song_boat` | Do you hear that, Lumi? It's on every channel. I thought the radio was broken. It isn't a bell and it isn't a ship. I think something is singing down there. |
| 223 | 141:00 | 141:32 | 19 | N | chapter end | `done.tw_terns` | The terns have landed. Every nest under the light is full. |
| 224 | 141:07 | 141:39 | 7 | J | wake aside | `tern_rocks.1` | Six whole broods and hardly a peep. |
| 225 | 143:02 | 143:02 | 83 | W | radio | `tw_song_1` | There is no place on the map for a song, Lumi. Listen, and steer to where it gets louder. I'll listen too. |
| 226 | 144:46 | 144:46 | 104 | N | story | `song.547.1` | Something dark, bigger than the boat. It breathed, and now it is gone. |
| 227 | 145:02 | 145:02 | 16 | W | radio | `tw_song_2` | A whale. A real one, Lumi. I have nothing in my files that is still alive and that big. It's calling again, further out. |
| 228 | 146:46 | 146:46 | 104 | N | story | `song.548.1` | There it is again. It pulls something behind it. |
| 229 | 147:02 | 147:02 | 16 | W | radio | `tw_song_3` | Whales heard: one. That was years ago, and it's still the same one. Why would it stay here? |
| 230 | 148:46 | 148:46 | 104 | N | story | `song.548.2` | It is tired. It hardly comes up any more. |
| 231 | 149:02 | 149:02 | 16 | W | radio | `tw_song_free` | Those are Corran's nets. They hung them here and went home. Go gently, Lumi. It doesn't know yet that you're different. |
| 232 | 150:52 | 150:52 | 110 | N | story | `song.825.1` | The last net is off. It could swim anywhere now, but it stays by the boat. |
| 233 | 151:02 | 151:02 | 10 | W | radio | `tw_song_breath` | It's worn out, Lumi. It has to lie still at the top and just breathe for a while. And look what the current is bringing, right at it. Can you keep the water clear? |
| 234 | 151:35 | 151:35 | 33 | N | story | `song.971.1` | Its breath gets slower. More trash comes in with the current. |
| 235 | 152:10 | 152:10 | 35 | N | story | `song.971.2` | Nearly there. It has opened its eye and looks at the boat. |
| 236 | 152:50 | 152:50 | 40 | N | story | `song.998.1` | It takes one long breath and lifts its head. It is ready to go. |
| 237 | 153:02 | 153:02 | 12 | W | radio | `tw_song_feed` | Fish, Lumi. A whole shoal! I bet it hasn't had a proper meal since the nets. It's too tired to chase them. But if you sail round them in circles, they'll bunch up. |
| 238 | 153:48 | 153:48 | 46 | N | story | `song.1077.1` | A whole mouthful. There is another shoal further on. |
| 239 | 154:50 | 154:50 | 62 | N | story | `song.1077.2` | That was good. It swims like a different whale now. |
| 240 | 155:02 | 155:02 | 12 | W | radio | `tw_song_bells` | It listens to find its way, and all it can hear is scrap. Every one of those wreck bells is clanging. Sail ahead, tie them up, and it will follow you out. |
| 241 | 156:51 | 156:51 | 109 | N | story | `song.900.1` | The last bell is quiet. Listen to how still it is now. |
| 242 | 157:02 | 157:02 | 11 | W | radio | `tw_song_horn` | That was the last bell. I can hear waves, Lumi. Only waves. And... did you hear that? Something called back! Point the boat at it and sound the horn, so it knows where we are. |
| 243 | 157:30 | 157:30 | 28 | N | story | `song.1171.1` | It heard you. It is still far away. |
| 244 | 158:05 | 158:05 | 35 | N | story | `song.1171.2` | It has moved. It is much nearer now. |
| 245 | 158:51 | 158:51 | 46 | N | story | `song.1171.3` | It is coming. Our whale can hardly wait. |
| 246 | 159:02 | 159:02 | 11 | W | radio | `tw_song_deep` | It's coming, Lumi. It's really coming. Take our whale out to where it's deep. |
| 247 | 159:29 | 159:29 | 27 | N | story | `song.1331.1` | The small one turns round. The others are calling it. |
| 248 | 160:50 | 160:50 | 81 | N | story | `song.1409.1` | There they are. They know the boat now. |
| 249 | 161:02 | 161:02 | 12 | W | radio | `tw_song_log` | All that time one was calling, and the other one was calling back. And look, Lumi. The small one wants to race you. |
| 250 | 163:00 | 163:00 | 118 | N | chapter end | `done.tw_song` | Three whales are out in deep water, and they are not quiet about it. |
| 251 | 163:02 | 163:08 | 8 | W | chapter | `chapter.tw_cannery` | The old cannery is still leaking. Somebody has to close the valves. |
| 252 | 163:03 | 163:15 | 7 | J | flight | `hub_fly_11` | Next stop, Sunk Pier. Pick it at the rocket. |
| 253 | 163:36 | 163:36 | 21 | L | chat | `grow_something.1` | If I stand still long enough, something might grow on me. |
| 254 | 164:08 | 164:08 | 32 | J | yard | `hub_wake_11.bin` | This pier ends under water. We'll build the trash bin at the dry end. |
| 255 | 164:18 | 164:18 | 10 | N | event | `hiccup.15` | (robot) has the hiccups. Walk over and press (E). |
| 256 | 164:27 | 164:27 | 9 | J | yard | `hub_wake_11.bench` | I've marked a spot for the Workbench. |
| 257 | 164:45 | 164:45 | 18 | J | yard | `hub_wake_11.bot_bay` | I've marked a spot for the Bot Bay. |
| 258 | 165:03 | 165:03 | 18 | J | yard | `hub_wake_11.clear` | Clear the hexes round the Pier Stack. So many cans, and we forgot the opener. |
| 259 | 171:03 | 171:03 | 360 | N | event | `hiccup.16` | (robot) has the hiccups. Walk over and press (E). |
| 260 | 172:13 | 172:13 | 70 | N | job | `hub_wake_11.valves` | The last valve is shut. Nothing more washes out of the cannery. |
| 261 | 172:31 | 172:31 | 18 | J | yard | `hub_wake_11.wake` | Let's wake the Pier Stack. I still can't get that rhyme out of my head. |
| 262 | 173:00 | 173:00 | 29 | N | wake | `hub_wake_11` | The cannery no longer drains into the bay. |
| 263 | 173:02 | 173:07 | 7 | W | chapter | `chapter.tw_grove` | Mangroves walk, Lumi. Very slowly. Let's carry them the first bit. |
| 264 | 173:02 | 173:14 | 7 | W | radio | `tw_grove_load` | There are islets out there that no crew can reach, Lumi. Too small for a shuttle, and still full of trash. Somebody left a tray of young mangroves on the quay. Their roots can hold a shore together. |
| 265 | 173:00 | 173:36 | 22 | N | chapter end | `done.tw_cannery` | The valves are shut, and the bay is clearing. |
| 266 | 173:00 | 173:43 | 7 | N | mark call | `tw_boot_slide.call` | There is a small slide at Coral Reach. It is not for robots. |
| 267 | 175:02 | 175:02 | 79 | W | radio | `tw_grove_1` | The farthest one first, then we work our way back. The chart calls it Chair Islet. I don't know why. It is a very small chart. |
| 268 | 176:54 | 176:54 | 112 | N | story | `grove.1` | The first mangroves are in. Their roots will hold this shore together. |
| 269 | 177:02 | 177:02 | 8 | W | radio | `tw_grove_2` | A. Haddow. That is the man who complained about the seagulls. The next islet has his handwriting on it, in very large letters. |
| 270 | 178:54 | 178:54 | 112 | N | story | `grove.2` | Two islets planted. The sign says NO GULLS. A gull is sitting on it. |
| 271 | 179:02 | 179:02 | 8 | W | radio | `tw_grove_3` | It is only a short way to the next one. He did not get far from those gulls. |
| 272 | 179:03 | 179:10 | 8 | J | guide | `tw_grove_3` | Two islets have their roots in the water now, Lumi. Plant one here, and I think they will clear the next hex for you. |
| 273 | 180:54 | 180:54 | 104 | N | story | `grove.3` | Three islets planted. The kettle is singing again. |
| 274 | 181:02 | 181:02 | 8 | W | radio | `tw_grove_4` | Something is moving on the next islet, Lumi. Slowly. I think it needs you. |
| 275 | 182:54 | 182:54 | 112 | N | story | `grove.4` | Four islets planted. The turtle is back in the water. |
| 276 | 183:02 | 183:02 | 8 | W | radio | `tw_grove_5` | One islet left. From up here I can see six stakes and one hat. |
| 277 | 183:03 | 183:09 | 7 | J | guide | `tw_grove_5` | Plant the first one and step back. The whole forest wants to help. |
| 278 | 184:54 | 184:54 | 105 | N | story | `grove.5` | All five islets are planted. The roots keep them clean from now on. |
| 279 | 185:02 | 185:02 | 8 | W | radio | `tw_grove_quay` | So those are his trees on the quay. All that quiet, and he planted a home for the gulls. Take him his hat back, Lumi. |
| 280 | 186:54 | 186:54 | 112 | N | story | `grove.hat` | Mr. Haddow's hat hangs on the quay. A gull is already looking at it. |
| 281 | 187:00 | 187:00 | 6 | N | chapter end | `done.tw_grove` | Five islets are green, and their roots keep the sea clean. |
| 282 | 187:02 | 187:07 | 7 | W | chapter | `chapter.tw_far` | One island left. The charts stop there, and so did the last light. |
| 283 | 187:03 | 187:27 | 20 | J | flight | `hub_fly_12` | Next stop, Far Rig. Pick it at the rocket. |
| 284 | 187:36 | 187:36 | 9 | L | chat | `supervising.1` | Don't mind me. I'm supervising. |
| 285 | 188:08 | 188:08 | 32 | J | yard | `hub_wake_12.bin` | … so I drew us on it. Trash bin first. |
| 286 | 188:14 | 188:14 | 6 | N | event | `hiccup.17` | (robot) has the hiccups. Walk over and press (E). |
| 287 | 188:27 | 188:27 | 13 | J | yard | `hub_wake_12.bench` | I've marked a spot for the Workbench. |
| 288 | 188:45 | 188:45 | 18 | J | yard | `hub_wake_12.bot_bay` | I've marked a spot for the Bot Bay. |
| 289 | 189:03 | 189:03 | 18 | J | yard | `hub_wake_12.clear` | Clear the hexes round the Far Crane. It hasn't had visitors in a very long time. |
| 290 | 194:59 | 194:59 | 356 | N | event | `hiccup.18` | (robot) has the hiccups. Walk over and press (E). |
| 291 | 196:00 | 196:00 | 61 | N | mark call | `tw_boot_chart.call` | WREN has drawn something for you at Bell Moorings. |
| 292 | 197:13 | 197:13 | 73 | N | job | `hub_wake_12.crane` | The Far Light stands again. It shines past the edge of the charts. |
| 293 | 197:31 | 197:31 | 18 | J | yard | `hub_wake_12.wake` | The Far Crane is ready. Past here it's only sea, and now the sea has a light. |
| 294 | 198:00 | 198:00 | 29 | N | wake | `hub_wake_12` | Robots now work in the outer shallows. |
| 295 | 198:02 | 198:06 | 6 | W | chapter | `chapter.tw_lost` | The last ferry sailed into the fog. Let's find out where it went. |
| 296 | 198:02 | 198:13 | 7 | W | radio | `tw_lost_log` | Pim's letter keeps coming back to me, Lumi. They left on the last ferry. I have looked through every harbour book on this sea, and nobody wrote down that it came in. |
| 297 | 198:00 | 198:32 | 19 | N | chapter end | `done.tw_far` | The Far Light is shining. Now the whole sea can find its way home. |
| 298 | 198:07 | 198:40 | 8 | J | wake aside | `far_rig.1` | I want to draw the light beside us. |
| 299 | 200:02 | 200:02 | 82 | W | radio | `tw_lost_1` | Three people saw her lamp. If we know which way each of them was looking, we know where she was. The first lookout is on Red Cape. |
| 300 | 202:02 | 202:02 | 120 | W | radio | `tw_lost_2` | One line on the chart. She was somewhere along it. A second line will cross it, and then we have a place. |
| 301 | 204:02 | 204:02 | 120 | W | radio | `tw_lost_3` | Two lines cross in open water. I would like to be sure, though. The last lookout had two people in it. They will have argued about it. |
| 302 | 206:02 | 206:02 | 120 | W | radio | `tw_lost_chart` | All three meet, Lumi. Mark the spot. |
| 303 | 208:02 | 208:02 | 120 | W | radio | `tw_lost_sound` | That is where they saw her, not where she lies. She may have drifted. There is a sounding line on the boat: a lead weight and a lot of rope. The sea floor should rise where she is. |
| 304 | 209:52 | 209:52 | 110 | N | story | `lost.deck` | (depth) m, and a knock on wood. That is her deck. |
| 305 | 210:02 | 210:02 | 10 | W | radio | `tw_lost_raise` | Wood. That is her deck, Lumi. I am not going to guess what is down there. You have a hook and a steady hand. Look for her bell, and for the purser's box. |
| 306 | 212:00 | 212:00 | 118 | N | mark call | `tw_boot_vane.call` | Something is turning on top of Pim's Hill. |
| 307 | 212:02 | 212:07 | 7 | W | radio | `tw_lost_home` | Four hundred and twelve people, and every name has a tick beside it. I have read it three times. Take her bell home, Lumi. |
| 308 | 212:03 | 212:20 | 13 | N | receipt | `tech.tide_pump` | New tech: Tide Pump. Tidewell's pump lets Verdance recover beyond 80%. |
| 309 | 213:54 | 213:54 | 94 | N | story | `lost.dock` | The Marigold's bell hangs at the dock again. Everyone on her list got home. |
| 310 | 214:02 | 214:02 | 8 | W | chapter | `chapter.tw_wind` | There is weather coming. The islands have been through it before. |
| 311 | 214:02 | 214:09 | 7 | W | radio | `tw_wind_warn` | The harbour radio has changed its song, Lumi. This one is short, and it repeats. I looked it up. It means: big wind. |
| 312 | 214:00 | 214:26 | 17 | N | chapter end | `done.tw_lost` | The Marigold's bell hangs at the dock. Everyone got home. |
| 313 | 216:02 | 216:02 | 96 | W | radio | `tw_wind_1` | The storm is still far out, and it is in no hurry. You choose where to begin. The open islands feel it first. |
| 314 | 218:02 | 218:02 | 120 | W | radio | `tw_wind_2` | One island ready. The wind has noticed us. It is only saying hello for now. |
| 315 | 220:02 | 220:02 | 120 | W | radio | `tw_wind_3` | I can see it from up here. It is very large and very slow, like a thought somebody is still having. |
| 316 | 222:02 | 222:02 | 120 | W | radio | `tw_wind_4` | The gulls have all sat down. They always know. Two islands left. |
| 317 | 224:02 | 224:02 | 120 | W | radio | `tw_wind_5` | One left, Lumi. After that there is nothing more to do, and that is the hard part. |
| 318 | 225:02 | 225:02 | 60 | W | radio | `tw_wind_watch` | Everything is tied down. In Pim's letter Ruth stayed at the light. On nights like this one, I think I know why. |
| 319 | 225:09 | 225:13 | 11 | W | film | `watch.125` | The tide is over the flats. From up here it is all sea. |
| 320 | 225:18 | 225:19 | 6 | W | film | `watch.126` | Anyone who is still out there will look for this light. You turn it, Lumi. I will listen. |
| 321 | 225:27 | 225:29 | 10 | W | film | `watch.terns.side` | Listen. Terns, somewhere to the left. |
| 322 | 225:35 | 225:35 | 6 | W | film | `watch.terns.found` | They see it. Keep the light on them and they will follow it in. |
| 323 | 226:04 | 226:04 | 29 | W | film | `watch.terns.home` | Eight terns on the railing. They do not look grateful. Terns never do. |
| 324 | 226:14 | 226:14 | 10 | N | film | `watch.log.189` | Ruth's log: "Counted the lights this evening. Eleven boats, all in. I counted twice, because I like the number." |
| 325 | 226:25 | 226:25 | 11 | W | film | `watch.raft.side` | A small lamp, far to the right. That is no star. |
| 326 | 226:33 | 226:33 | 8 | W | film | `watch.raft.found` | Two Skimmers on a raft. They were told to be home by four. |
| 327 | 227:05 | 227:05 | 32 | W | film | `watch.raft.home` | The raft is in. Both of them say this was the plan. |
| 328 | 227:15 | 227:15 | 10 | N | film | `watch.log.190` | Ruth's log: "Bad night. Ten in by one o'clock. The eleventh wanted to finish his soup first." |
| 329 | 227:26 | 227:26 | 11 | W | film | `watch.whales.side` | Something is breathing, to the left. Slow, and very large. |
| 330 | 227:34 | 227:34 | 8 | W | film | `watch.whales.found` | A mother and her calf. The calf follows the light, and she follows the calf. |
| 331 | 228:07 | 228:07 | 33 | W | film | `watch.whales.home` | They will rest here, out of the wind. Bram once said it was a rock. It was not a rock. |
| 332 | 228:17 | 228:17 | 10 | N | film | `watch.log.191` | Ruth's log: "They ask why I sit up. I ask them who else would count." |
| 333 | 228:28 | 228:28 | 11 | W | film | `watch.202` | Lower the light a moment. Look at the horizon. |
| 334 | 228:39 | 228:39 | 11 | W | film | `watch.212` | Those are the islands you made ready. Every lamp is still burning. |
| 335 | 228:50 | 228:50 | 11 | W | film | `watch.boat.side` | Wait. Very far out, to the right. Something is blinking. |
| 336 | 228:58 | 228:58 | 8 | W | film | `watch.boat.found` | It answers us. Three short. That is the mail boat's lantern. |
| 337 | 229:32 | 229:32 | 34 | W | film | `watch.boat.home` | She slipped her rope, and there is nobody aboard. Olga's lantern still answers this light. She came home by it. |
| 338 | 229:42 | 229:43 | 11 | W | film | `watch.231` | The wind is going round. That was the worst of it. |
| 339 | 229:51 | 229:51 | 8 | N | film | `watch.log.235` | Ruth's log: "Morning. All in. I am going to bed." |
| 340 | 231:02 | 231:02 | 71 | W | radio | `tw_wind_shore` | Good morning. Count the islands, Lumi. I did. They are all still there. The sea has brought something back, too. |
| 341 | 231:18 | 231:18 | 16 | N | pickup | `shore.1` | Three hundred years at sea, and the tea is still dry. |
| 342 | 231:43 | 231:43 | 25 | N | pickup | `shore.2` | Pim's boat is on her way again. |
| 343 | 232:08 | 232:08 | 25 | N | pickup | `shore.3` | Two boots, both of them left. The right ones are still anyone's guess. |
| 344 | 232:33 | 232:33 | 25 | N | pickup | `shore.4` | Somebody was living in it. The cup stays. The tenant is going home. |
| 345 | 232:58 | 232:58 | 25 | N | pickup | `shore.5` | Ruth got home. One more thing is out there. |
| 346 | 233:23 | 233:23 | 25 | N | pickup | `shore.6` | Scratched into its foot: RUTH, PAN LIGHT. PLEASE LEAVE IT ON. |
| 347 | 233:50 | 233:50 | 27 | W | radio | `tw_wind_lamp` | So it was hers. It has been out there all this time. Take it home to the light, Lumi. |
| 348 | 235:19 | 235:19 | 89 | N | story | `shore.lantern` | Ruth's lantern is home, and it is lit. You can see it from the water. |
| 349 | 235:26 | 235:26 | 7 | W | radio | `tw_answer` | The mail is out and the bells are ringing. The harbour radio is still asking if anyone is there. Go and tell it, Lumi. |
| 350 | 235:51 | 235:51 | 25 | W | film | `answer.1` | Sent. Listen, the masts are passing it on, island to island: someone is here. |
| 351 | 236:01 | 236:01 | 10 | W | film | `answer.2` | The gardeners asked for one thing, Lumi. Somebody to look after the mangroves. Now they have you. |
| 352 | 236:11 | 236:12 | 11 | W | film | `answer.3` | The rest of the sea can take its time. So can we. |
| 353 | 236:39 | 236:39 | 27 | N | event | `hiccup.19` | (robot) has the hiccups. Walk over and press (E). |
| 354 | 237:28 | 237:28 | 49 | J | chat | `look_busy.1` | The crew works faster when you look busy. |
| 355 | 237:32 | 237:32 | 4 | L | chat | `look_busy.2` | I am busy. |
| 356 | 237:34 | 237:34 | 2 | J | chat | `look_busy.3` | I said look. |
| 357 | 238:00 | 238:00 | 26 | N | mark call | `tw_boot_crate.call` | A crate is waiting at the Sunk Pier. It is full of boots. |
| 358 | 239:00 | 239:00 | 60 | N | chapter end | `done.tw_wind` | The big wind has passed, and Ruth's lantern hangs at the Pan Light. |
| 359 | 239:02 | 239:08 | 8 | W | chapter | `chapter.tw_tide` | Ruth counted the lights every evening. I do it now. Twelve so far. |
| 360 | 239:03 | 239:15 | 7 | W | departure | `exit.gate` | The harbour can manage now. We have the chart for Rime. |
| 361 | 239:03 | 239:32 | 17 | W | departure | `exit.meter` | To go home we need 10 fuel and 10 power. We have 6 fuel and 6 power. |
| 362 | 239:03 | 239:40 | 8 | W | departure | `exit.voice.1` | The mangroves have new leaves. I found something in the logs. The miners sold Rime’s heat. |
| 363 | 239:03 | 239:50 | 10 | W | departure | `exit.next` | Rime is next. Its ice is frozen fuel, and there is lots of it. |
| 364 | 240:04 | 240:04 | 14 | N | receipt | `orbit.drive` | Rocket drive built: Mk VI Interplanetary. |
| 365 | 240:05 | 240:12 | 8 | N | receipt | `drive.paid` | Goal complete · Build the Mk VI drive for Rime |

</details>

### Rime

Use the two runs in `docs/PACING.md` lines 20–33 as constraints. First-run base arrivals 3, 5, 7, 9 and 10 at 22, 44, 75, 101 and 115. Second-run base 11 at 159, awake at 168, savings from 169 to 180, Anvil at 183. Assume 4% and 9% already met when their cards come up. The player examines Inger’s boots, uncovers the buried observations, takes the right flags, skates without penalties and buys the three remaining signal levels at the Mk IV step. The first two crew finds stand uncollected so a third cannot queue. Kettles are out of sight on these crossings.

| Minute | Starts | ≤10 s inside | Cue numbers | Proposed cut or move |
|---|---|---|---|---|
| 91 | 7 | 5 | 153–159 | The eight-project instruction is already visible. Move Juno’s drip detail later or make it available on request. Skip the boots chat at the chapter change. |
| 58 | 6 | 4 | 106–111 | The second building is already marked. Keep a single marker reminder for the yard and defer the floating joke. |
| 115 | 6 | 4 | 205–210 | Keep the Cold Store directions. Move the four bottle bubbles away from the first clearance. |
| 107 | 6 | 4 | 183–188 | Keep the skates instruction. Drop the Ferry Lantern recap and save the tea aside for a quieter return. |
| 183 | 6 | 4 | 267–272 | The kettle can wait for Thaw Springs. Keep the order, the invitation to return and one mention of Anvil. |

WREN and Juno on the same step within ten seconds include `rime_requests` (8 s), `rime_research8` (8 s), `rime_plow5` (10 s).

Estimated expiries include `hub_fly_3` at 21:46, `lantern_lake.1` at 37:16. Additional silent cards include `rocket_tier_2`  (card only), `rime_pct10`  (already met), `rime_pct9`  (already met).

Scene sources include planet/planets/rime/tales/ · tracks.gd · long_night.gd · lake.gd · hall.gd · wish.gd · data/planets/rime/marks.json.

<details>
<summary>Rime · estimated route clock and 272 message starts</summary>

The following route clock gives the assumed card boundary in minutes and seconds. The first Verdance card is approximate while the opening hands back control. A satisfied card can fold with no speech. A listed hub number includes the home base.

| At | Step | At | Step | At | Step |
|---|---|---|---|---|---|
| 0:00 | `rime_camp` | 2:00 | `tower` | 3:00 | `rime_ice` |
| 4:06 | `rime_heater` | 5:30 | `hub_fly_2` | 6:12 | `hub_wake_2` |
| 13:30 | `rime_cd` | 14:24 | `rime_heater2` | 15:18 | `rime_base3` |
| 17:18 | `rime_plow` | 19:00 | `rime_keepsake` | 21:18 | `hub_fly_3` |
| 22:00 | `hub_wake_3` | 27:54 | `rime_research3` | 29:00 | `rocket_tier_2` |
| 30:12 | `hub_fly_4` | 31:00 | `hub_wake_4` | 36:30 | `rime_tracks_boots` |
| 37:30 | `rime_tracks_1` | 38:06 | `rime_tracks_2` | 38:48 | `rime_tracks_3` |
| 39:36 | `rime_tracks_4` | 40:18 | `rime_tracks_5` | 41:00 | `rime_tracks_6` |
| 41:36 | `rime_tracks_shelter` | 42:12 | `rime_recycle` | 42:42 | `rime_pipes` |
| 43:18 | `hub_fly_5` | 44:00 | `hub_wake_5` | 51:00 | `rime_plow2` |
| 53:00 | `rime_requests` | 55:00 | `rocket_tier_3` | 56:00 | `hub_fly_6` |
| 57:00 | `hub_wake_6` | 66:00 | `rime_keepsakes` | 68:00 | `rime_base4` |
| 74:18 | `hub_fly_7` | 75:00 | `hub_wake_7` | 82:00 | `rime_light_lamp` |
| 83:30 | `rime_light_1` | 84:30 | `rime_light_2` | 85:30 | `rime_light_3` |
| 86:30 | `rime_light_4` | 87:30 | `rime_light_5` | 88:30 | `rime_light_6` |
| 89:30 | `rime_light_7` | 90:30 | `rime_light_dawn` | 91:00 | `rime_research8` |
| 91:48 | `hub_fly_8` | 92:30 | `hub_wake_8` | 98:42 | `rime_telescope` |
| 100:18 | `hub_fly_9` | 101:00 | `hub_wake_9` | 107:00 | `rime_lake_skates` |
| 107:42 | `rime_lake_1` | 108:18 | `rime_lake_2` | 109:00 | `rime_lake_3` |
| 109:42 | `rime_lake_4` | 110:24 | `rime_lake_5` | 111:06 | `rime_lake_6` |
| 111:54 | `rime_lake_7` | 112:36 | `rime_lake_voice` | 113:18 | `rime_plow5` |
| 114:18 | `hub_fly_10` | 115:00 | `hub_wake_10` | 126:00 | `rime_pct10` |
| 128:00 | `rime_base5` | 132:00 | `rime_hall_bell` | 133:00 | `rime_hall_1` |
| 135:30 | `rime_hall_2` | 138:00 | `rime_hall_3` | 140:30 | `rime_hall_4` |
| 143:00 | `rime_hall_5` | 145:30 | `rime_hall_6` | 148:00 | `rime_hall_7` |
| 150:30 | `rime_hall_8` | 153:00 | `rime_hall_lamps` | 155:00 | `rime_hall_feast` |
| 157:00 | `rime_tower4` | 158:18 | `hub_fly_11` | 159:00 | `hub_wake_11` |
| 168:00 | `rime_pct9` | 168:30 | `rime_wish_drawings` | 169:00 | `rime_wish_run` |
| 180:00 | `rime_wish_ride` | 182:00 | `rime_exit` |  |  |

**Message starts.** Due is the modelled cue time. Start includes estimated waits. Gap is measured in seconds. Source IDs identify the step, location, scene or chat. A suffix names a substep or beat. Text identifies the cue in English, with live values and control names represented by labels. Chapter and reward combinations use the leading text. Wake rows show the headline.

| # | Due | Start | Gap | Who | Kind | Source | Cue |
|---|---|---|---|---|---|---|---|
| 1 | 0:08 | 0:08 | – | N | record | `codex.arrive` | Codex (Juno) · Core tap report, Rime |
| 2 | 0:17 | 0:17 | 9 | J | guide | `rime_camp` | Nothing makes a sound here, Lumi. Three hexes to start. |
| 3 | 0:26 | 0:26 | 9 | N | record | `museum.note` | Tidewell can have a museum of its own now, at its home base. |
| 4 | 2:03 | 2:03 | 97 | J | guide | `tower` | My radio only hears wind. A signal tower would reach WREN. |
| 5 | 3:00 | 3:00 | 57 | W | signal | `arrive.1` | Rime. You used to ask me what a lake sounds like. Let's wake this one up so you can hear it. |
| 6 | 3:00 | 3:11 | 11 | W | signal | `arrive.2` | Melt enough of that ice and the rocket can fly on it, Lumi. |
| 7 | 3:02 | 3:18 | 7 | W | radio | `rime_ice` | The miners paid each other in Ice. Clear bricks, frozen from meltwater. |
| 8 | 4:08 | 4:08 | 50 | W | radio | `rime_heater` | You'll frost over out there, Lumi. Fit a Heater before you go far. |
| 9 | 5:30 | 5:30 | 82 | N | chapter end | `done.rime_frozen_camp` | Drill Camp has a voice, a Heater and a little Ice. |
| 10 | 5:32 | 5:37 | 7 | W | chapter | `chapter.rime_steam` | A warm spring on a frozen moon. I would like a closer look. |
| 11 | 5:33 | 5:44 | 7 | J | flight | `hub_fly_2` | Next stop, Thaw Springs. Pick it at the rocket. |
| 12 | 6:20 | 6:20 | 36 | J | yard | `hub_wake_2.bin` | Everything's wet here. The trash bin first, before we slip. |
| 13 | 6:39 | 6:39 | 19 | J | yard | `hub_wake_2.clear` | Clear the hexes round the Spring Tank. Mind the puddles. |
| 14 | 7:24 | 7:24 | 45 | J | yard | `hub_wake_2.bench` | I've marked a spot for the Workbench. |
| 15 | 7:42 | 7:42 | 18 | J | yard | `hub_wake_2.bot_bay` | I've marked a spot for the Bot Bay. |
| 16 | 8:49 | 8:49 | 67 | J | chat | `sweep_song.1` | This song makes me want to sweep. |
| 17 | 8:53 | 8:53 | 4 | L | chat | `sweep_song.2` | You don't have a broom. |
| 18 | 8:56 | 8:56 | 3 | J | chat | `sweep_song.3` | Don't ruin it. |
| 19 | 12:43 | 12:43 | 227 | N | job | `hub_wake_2.baths` | Three warm baths and one free duck. Somebody should be in one of them. |
| 20 | 13:01 | 13:01 | 18 | J | yard | `hub_wake_2.wake` | The Spring Tank gurgles already. Come and wake it! |
| 21 | 13:30 | 13:30 | 29 | N | wake | `hub_wake_2` | Warm water runs from Thaw Springs to camp again. |
| 22 | 13:32 | 13:37 | 7 | W | radio | `rime_cd` | Somebody danced in that bathhouse, Lumi. On wet tiles. Brave. |
| 23 | 13:37 | 13:43 | 6 | J | wake aside | `thaw_springs.1` | Who takes a bath in one sock? |
| 24 | 14:22 | 14:22 | 39 | N | pickup | `disc.rime` | New CD: (title) by (artist), from (world). Press (Juno) at the CD player. Juno’s Music upgrade lets you play anywhere. |
| 25 | 14:26 | 14:35 | 13 | W | radio | `rime_heater2` | The springs still had a spare coil. Your Heater can take it. |
| 26 | 15:18 | 15:18 | 43 | N | chapter end | `done.rime_steam` | Thaw Springs is awake, and the camp has heat. |
| 27 | 15:20 | 15:25 | 7 | W | chapter | `chapter.rime_crew` | This frost holds on to its trash. We need a plow. |
| 28 | 15:20 | 15:31 | 6 | W | radio | `rime_base3` | Your crew was built for grass, Lumi. Make room at the camp for one more. |
| 29 | 17:20 | 17:20 | 109 | W | radio | `rime_plow` | A Frost Plow has a warm blade. It thaws the trash loose and leaves bales behind. |
| 30 | 19:02 | 19:02 | 102 | W | radio | `rime_keepsake` | Someone scratched TOMAS by the camp door. See if he left anything, Lumi. |
| 31 | 20:28 | 20:28 | 86 | L | chat | `dancing.1` | My fin is moving by itself. |
| 32 | 20:31 | 20:31 | 3 | J | chat | `dancing.2` | That's called dancing. |
| 33 | 20:34 | 20:34 | 3 | L | chat | `dancing.3` | Should I get it fixed? |
| 34 | 20:37 | 20:37 | 3 | J | chat | `dancing.4` | Never. |
| 35 | 21:16 | 21:16 | 39 | N | pickup | `find.thermos` | New for your Collection: Thermos. See it in the Codex (Juno). |
| 36 | 21:20 | 21:24 | 8 | W | chapter | `chapter.rime_fuel` | The rocket will need ice, Lumi. A lot of it, and cut to size. |
| 37 | 21:18 | 21:32 | 8 | N | chapter end | `done.rime_crew` | The Frost Plow thaws the ice, and the camp looks lived in again. |
| 38 | 22:08 | 22:08 | 36 | J | yard | `hub_wake_3.bin` | The sledges are still loaded. We'll need a trash bin. |
| 39 | 22:27 | 22:27 | 19 | J | yard | `hub_wake_3.clear` | Clear the hexes round the Drill Derrick. It wants room to swing. |
| 40 | 23:00 | 23:00 | 33 | N | event | `hiccup.1` | (robot) has the hiccups. Walk over and press (E). |
| 41 | 23:12 | 23:12 | 12 | J | yard | `hub_wake_3.bench` | I've marked a spot for the Workbench. |
| 42 | 23:30 | 23:30 | 18 | J | yard | `hub_wake_3.bot_bay` | I've marked a spot for the Bot Bay. |
| 43 | 27:07 | 27:07 | 217 | N | job | `hub_wake_3.sledges` | All the sledges are home. That is a winter of ice for the derrick. |
| 44 | 27:25 | 27:25 | 18 | J | yard | `hub_wake_3.wake` | The Drill Derrick can lift again. Do you want to wake it? |
| 45 | 27:54 | 27:54 | 29 | N | wake | `hub_wake_3` | The Drill Derrick can lift ice again. |
| 46 | 27:56 | 28:00 | 6 | W | radio | `rime_research3` | The rig crew wrote down everything the cold broke. That's a long list, and a useful one. |
| 47 | 28:01 | 28:10 | 10 | J | wake aside | `derrick_nine.1` | I bet the night shift fought over that armchair. |
| 48 | 27:57 | 28:15 | 5 | J | guide | `rime_research3` | My radio hears a tick under the ice. Three projects while I listen. |
| 49 | 29:45 | 29:45 | 90 | N | event | `hiccup.2` | (robot) has the hiccups. Walk over and press (E). |
| 50 | 30:15 | 30:15 | 30 | J | flight | `hub_fly_4` | Next stop, Lantern Lake. Pick it at the rocket. |
| 51 | 31:08 | 31:08 | 53 | J | yard | `hub_wake_4.bin` | Fishing huts! Let's put the trash bin down, off the ice. |
| 52 | 31:27 | 31:27 | 19 | J | yard | `hub_wake_4.clear` | Clear the hexes round the Lantern Tower. It wants to be seen. |
| 53 | 32:12 | 32:12 | 45 | J | yard | `hub_wake_4.bench` | I've marked a spot for the Workbench. |
| 54 | 32:21 | 32:21 | 9 | J | chat | `proud_scoopie.1` | Scoopie made a bale, then just stood there looking at it. |
| 55 | 32:26 | 32:26 | 5 | L | chat | `proud_scoopie.2` | I do that. |
| 56 | 32:30 | 32:30 | 4 | J | yard | `hub_wake_4.bot_bay` | I've marked a spot for the Bot Bay. |
| 57 | 34:21 | 34:21 | 111 | J | yard | `hub_wake_4.outpost` | This outpost needs repairs. Follow me! |
| 58 | 35:43 | 35:43 | 82 | N | job | `hub_wake_4.fishing` | All five are on the shelf, and the lake has its lanterns back. |
| 59 | 36:01 | 36:01 | 18 | J | yard | `hub_wake_4.wake` | Let's light the Lantern Tower. Somebody always did. |
| 60 | 36:30 | 36:30 | 29 | N | wake | `hub_wake_4` | The Lantern Tower lights the fishing huts again. |
| 61 | 36:32 | 36:37 | 7 | W | chapter | `chapter.rime_tracks` | One of them walked the wrong way, Lumi. I want to know why. |
| 62 | 36:32 | 36:44 | 7 | W | radio | `rime_tracks_boots` | On the last day they all walked to the pads. One line of tracks goes the other way. |
| 63 | 36:30 | 37:02 | 18 | N | chapter end | `done.rime_fuel` | There is Ice on the sledges again, and a light at Lantern Lake. |
| 64 | 37:07 | 37:10 | 8 | W | pickup | `tracks.inger` | INGER, second pair. Square bars across the sole, like a ladder. Look for those. |
| 65 | 37:32 | 37:32 | 22 | W | radio | `rime_tracks_1` | The snow they trod on turned to ice. The wind took the rest, so the tracks stand up. |
| 66 | 38:08 | 38:08 | 36 | W | radio | `rime_tracks_2` | It has snowed on this one. Go gently, Lumi. She has waited a long while already. |
| 67 | 38:26 | 38:26 | 18 | W | place | `tracks.find.2` | She stood still here, both feet together. I think she looked back at the lake. |
| 68 | 38:50 | 38:50 | 24 | W | radio | `rime_tracks_3` | Half the winder house had those boots. They did not all have her legs. |
| 69 | 39:38 | 39:38 | 48 | W | radio | `rime_tracks_4` | There is the mark of a box here. With it in her arms, she began to drag one foot. |
| 70 | 40:20 | 40:20 | 42 | W | radio | `rime_tracks_5` | Now there are runners, and one foot pushing. I hope she enjoyed that part. |
| 71 | 41:00 | 41:00 | 40 | N | mark call | `kettle_one.call` | Something round has come up out of the snow at Drill Camp. |
| 72 | 41:02 | 41:07 | 7 | W | radio | `rime_tracks_6` | The wind turned her round. She left this snow twice. Only the last time counts. |
| 73 | 41:38 | 41:38 | 31 | W | radio | `rime_tracks_shelter` | There is something ahead, low and round. Somebody built that with care. |
| 74 | 41:40 | 41:45 | 7 | W | film | `tracks.1` | She put it where it is cold and dry, so that the wood would keep. It kept. |
| 75 | 41:47 | 41:52 | 7 | W | film | `tracks.2` | Look at the snow outside. Two lines go back to the pads. Nailed boots, right beside hers. |
| 76 | 41:54 | 42:02 | 10 | W | film | `tracks.3` | So Marit came to fetch her. Good. I have wondered about that for a very long time. |
| 77 | 42:14 | 42:17 | 15 | W | radio | `rime_recycle` | Drill bits, cable, half a stove. The Recycler can make Parts out of all of it. |
| 78 | 42:20 | 42:26 | 9 | N | event | `hiccup.3` | (robot) has the hiccups. Walk over and press (E). |
| 79 | 42:15 | 42:35 | 9 | J | guide | `rime_recycle` | The tick is faster where we cleaned. Twelve bales for the Recycler. |
| 80 | 42:44 | 42:49 | 14 | W | chapter | `chapter.rime_follow` | Every pipe here runs the same way. Let's see where. |
| 81 | 42:44 | 42:58 | 9 | W | radio | `rime_pipes` | The miners took heat from under the ice. A lot of it, by the size of the pipes. |
| 82 | 42:42 | 43:07 | 9 | N | chapter end | `done.rime_tracks` | Inger's fiddle is safe in the cold, and she did not go home alone. |
| 83 | 43:21 | 43:21 | 14 | J | flight | `hub_fly_5` | Next stop, Melt Works. Pick it at the rocket. |
| 84 | 44:08 | 44:08 | 47 | J | yard | `hub_wake_5.bin` | All the pipes end here. So does our trash. Bin first! |
| 85 | 44:27 | 44:27 | 19 | J | yard | `hub_wake_5.clear` | Clear the hexes round the Melt Stack. It's going to get warm. |
| 86 | 44:37 | 44:37 | 10 | J | chat | `reversing.1` | The Haul Bug beeps when it backs up. |
| 87 | 44:41 | 44:41 | 4 | L | chat | `reversing.2` | That's for safety. |
| 88 | 44:44 | 44:44 | 3 | J | chat | `reversing.3` | It was going forwards. |
| 89 | 45:12 | 45:12 | 28 | J | yard | `hub_wake_5.bench` | I've marked a spot for the Workbench. |
| 90 | 45:30 | 45:30 | 18 | J | yard | `hub_wake_5.bot_bay` | I've marked a spot for the Bot Bay. |
| 91 | 49:31 | 49:31 | 241 | N | event | `hiccup.4` | (robot) has the hiccups. Walk over and press (E). |
| 92 | 50:13 | 50:13 | 42 | N | job | `hub_wake_5.belts` | Clear, blue and grey, each where it belongs. |
| 93 | 50:31 | 50:31 | 18 | J | yard | `hub_wake_5.wake` | The Melt Stack is ready. I'm not cold, I just like warm. |
| 94 | 51:00 | 51:00 | 29 | N | wake | `hub_wake_5` | The shift whistle blows again at Melt Works. |
| 95 | 51:02 | 51:07 | 7 | W | radio | `rime_plow2` | Melt Works filled a tanker a day from this ice. We only need one rocket's worth. |
| 96 | 51:07 | 51:14 | 7 | J | wake aside | `melt_works.1` | Even the hills remember the tune. |
| 97 | 53:02 | 53:02 | 108 | W | radio | `rime_requests` | The mine's job board still works. Nobody told it that the miners left. |
| 98 | 53:03 | 53:10 | 8 | J | guide | `rime_requests` | That's no tick, Lumi. That's a drip. Three requests to fill. |
| 99 | 55:03 | 55:03 | 113 | J | guide | `rocket_tier_3` | A bigger rocket can fly to more bases. |
| 100 | 56:00 | 56:00 | 57 | N | chapter end | `done.rime_follow` | Melt Works can turn ice into fuel again. |
| 101 | 56:02 | 56:06 | 6 | W | chapter | `chapter.rime_heart` | They drilled for years down there. Let's see what is left. |
| 102 | 56:03 | 56:13 | 7 | J | flight | `hub_fly_6` | Next stop, The Borehole. Pick it at the rocket. |
| 103 | 57:08 | 57:08 | 55 | J | yard | `hub_wake_6.bin` | It's a very deep hole. Let's build the trash bin away from it. |
| 104 | 57:22 | 57:22 | 14 | N | event | `hiccup.5` | (robot) has the hiccups. Walk over and press (E). |
| 105 | 57:27 | 57:27 | 5 | J | yard | `hub_wake_6.clear` | Clear the hexes round the Headframe. Nothing goes down the hole, please. |
| 106 | 58:12 | 58:12 | 45 | J | yard | `hub_wake_6.bench` | I've marked a spot for the Workbench. |
| 107 | 58:30 | 58:30 | 18 | J | yard | `hub_wake_6.bot_bay` | I've marked a spot for the Bot Bay. |
| 108 | 58:39 | 58:39 | 9 | J | chat | `float_higher.1` | This one's clean! |
| 109 | 58:42 | 58:42 | 3 | L | chat | `float_higher.2` | Don't touch it. |
| 110 | 58:45 | 58:45 | 3 | J | chat | `float_higher.3` | I'm floating. |
| 111 | 58:47 | 58:47 | 2 | L | chat | `float_higher.4` | Float higher. |
| 112 | 62:00 | 62:00 | 193 | N | notice | `ri_iced_spoon` | Something shiny in a lump of ice. The crew wants a second opinion. Look for the orange flag, (direction) of you. |
| 113 | 62:29 | 62:29 | 29 | J | yard | `hub_wake_6.outpost` | This outpost needs repairs. Follow me! |
| 114 | 64:07 | 64:07 | 98 | N | event | `hiccup.6` | (robot) has the hiccups. Walk over and press (E). |
| 115 | 65:13 | 65:13 | 66 | N | job | `hub_wake_6.shaft` | That's all of them, right down to where the heat was. |
| 116 | 65:31 | 65:31 | 18 | J | yard | `hub_wake_6.wake` | The Headframe is ready to wake. I'll stay up here. |
| 117 | 66:00 | 66:00 | 29 | N | wake | `hub_wake_6` | The lamps around the Headframe come on. |
| 118 | 66:02 | 66:06 | 6 | W | radio | `rime_keepsakes` | Tomas took readings here for years. I think he saw where the heat went. |
| 119 | 66:07 | 66:13 | 7 | J | wake aside | `the_borehole.1` | Now the little lamp down there has company. |
| 120 | 67:30 | 67:30 | 77 | N | pickup | `find.mitten` | New for your Collection: One Mitten. See it in the Codex (Juno). |
| 121 | 67:58 | 67:58 | 28 | N | pickup | `find.pocket_thermometer` | New for your Collection: Pocket Thermometer. See it in the Codex (Juno). |
| 122 | 68:02 | 68:06 | 8 | W | radio | `rime_base4` | They drilled down to this moon's warm heart and sold it by the tanker. So the lakes froze. |
| 123 | 68:01 | 68:18 | 12 | N | letter | `set.rime` | Where the heat went |
| 124 | 68:03 | 68:29 | 11 | J | guide | `rime_base4` | Two drips now. One is down the shaft. Drill Camp needs level 4. |
| 125 | 70:19 | 70:19 | 110 | L | chat | `corners.1` | Look at those corners. |
| 126 | 70:22 | 70:22 | 3 | J | chat | `corners.2` | A minute ago that was a toaster. |
| 127 | 70:25 | 70:25 | 3 | L | chat | `corners.3` | I always believed in it. |
| 128 | 70:52 | 70:52 | 27 | N | event | `hiccup.7` | (robot) has the hiccups. Walk over and press (E). |
| 129 | 74:21 | 74:21 | 209 | J | flight | `hub_fly_7` | Next stop, Glasshouse Ridge. Pick it at the rocket. |
| 130 | 75:08 | 75:08 | 47 | J | yard | `hub_wake_7.bin` | Glass everywhere, and most of it whole! The trash bin first. |
| 131 | 75:27 | 75:27 | 19 | J | yard | `hub_wake_7.clear` | Clear the hexes round the Ridge Tank. The domes want their water. |
| 132 | 76:12 | 76:12 | 45 | J | yard | `hub_wake_7.bench` | I've marked a spot for the Workbench. |
| 133 | 76:30 | 76:30 | 18 | J | yard | `hub_wake_7.bot_bay` | I've marked a spot for the Bot Bay. |
| 134 | 78:03 | 78:03 | 93 | N | event | `hiccup.8` | (robot) has the hiccups. Walk over and press (E). |
| 135 | 81:13 | 81:13 | 190 | N | job | `hub_wake_7.beds` | Five beds, just as the diary has them. |
| 136 | 81:31 | 81:31 | 18 | J | yard | `hub_wake_7.wake` | The Ridge Tank can fill the domes again. Shall we? |
| 137 | 82:00 | 82:00 | 29 | N | wake | `hub_wake_7` | The robots plant a garden by the Ridge Tank. |
| 138 | 82:02 | 82:07 | 7 | W | chapter | `chapter.rime_long_night` | The keeper was Tomas, Lumi. One lantern, and a very long night. |
| 139 | 82:02 | 82:14 | 7 | W | radio | `rime_light_lamp` | The seedlings are warm now, Lumi. But there is no sun out here until spring. |
| 140 | 82:00 | 82:32 | 18 | N | chapter end | `done.rime_heart` | We know what the miners took, and the domes are warm. |
| 141 | 82:07 | 82:39 | 7 | J | wake aside | `glasshouse_ridge.1` | We'll need a bigger coat this time. |
| 142 | 83:32 | 83:32 | 53 | W | radio | `rime_light_1` | Tomas cut that lens out of the lake. Clear ice bends light as well as glass does. |
| 143 | 84:32 | 84:32 | 60 | W | radio | `rime_light_2` | He kept a whole garden alive with one lantern. He was stubborn. I like him. |
| 144 | 85:32 | 85:32 | 60 | W | radio | `rime_light_3` | There is ice in the way. Light is patient with ice. We can be, too. |
| 145 | 86:32 | 86:32 | 60 | W | radio | `rime_light_4` | That one is not a lens. It takes the light apart. He wrote "careful" on its case. |
| 146 | 87:32 | 87:32 | 60 | W | radio | `rime_light_5` | Some of them only grow in green, some only in violet. I knew a crew like that. |
| 147 | 88:32 | 88:32 | 60 | W | radio | `rime_light_6` | One lens froze in where he left it. Thaw it, and it goes wherever you want it. |
| 148 | 89:32 | 89:32 | 60 | W | radio | `rime_light_7` | This is the big one. It took him three winters. We have all night. |
| 149 | 90:32 | 90:32 | 60 | W | radio | `rime_light_dawn` | Every bed is lit. One lamp left, Lumi. Then look up for a minute. |
| 150 | 90:38 | 90:38 | 6 | W | film | `light.1` | There. They think it is morning. |
| 151 | 90:43 | 90:43 | 5 | W | film | `light.2` | He did this every night for eleven years, so that something here would be green. |
| 152 | 90:48 | 90:50 | 7 | W | film | `light.3` | I said it was a long night, Lumi. I never said it was a bad one. |
| 153 | 91:02 | 91:10 | 20 | W | radio | `rime_research8` | The keeper wrote down how to grow beans in the frost. We can use that, Lumi. |
| 154 | 91:03 | 91:18 | 8 | J | guide | `rime_research8` | Five drips, and one is off the beat. Let's finish eight projects. |
| 155 | 91:28 | 91:28 | 10 | L | chat | `nine_lefts.1` | Nine boots so far. All left. |
| 156 | 91:31 | 91:31 | 3 | J | chat | `nine_lefts.2` | So the right ones got away. |
| 157 | 91:34 | 91:34 | 3 | L | chat | `nine_lefts.3` | Good for them. |
| 158 | 91:48 | 91:48 | 14 | N | chapter end | `done.rime_long_night` | Every glass bed is lit, and the seedlings are up. |
| 159 | 91:50 | 91:55 | 7 | W | chapter | `chapter.rime_lakes` | Somebody watched these lakes freeze, Lumi. They kept notes. |
| 160 | 91:51 | 92:02 | 7 | J | flight | `hub_fly_8` | Next stop, Snowcat Depot. Pick it at the rocket. |
| 161 | 92:38 | 92:38 | 36 | J | yard | `hub_wake_8.bin` | So many snowcats, and no bin. Let's fix that. |
| 162 | 92:57 | 92:57 | 19 | J | yard | `hub_wake_8.clear` | Clear the hexes round the Last Snowcat. It would like to see out. |
| 163 | 93:00 | 93:05 | 8 | N | notice | `ri_nailed_boot` | One boot. It isn't going anywhere, the crew says. Look for the orange flag, (direction) of you. |
| 164 | 93:14 | 93:17 | 12 | N | event | `hiccup.9` | (robot) has the hiccups. Walk over and press (E). |
| 165 | 93:42 | 93:42 | 25 | J | yard | `hub_wake_8.bench` | I've marked a spot for the Workbench. |
| 166 | 94:00 | 94:00 | 18 | J | yard | `hub_wake_8.bot_bay` | I've marked a spot for the Bot Bay. |
| 167 | 97:55 | 97:55 | 235 | N | job | `hub_wake_8.snowcat` | One smooth ring round the whole depot. The snowcat is yours to drive. |
| 168 | 98:13 | 98:13 | 18 | J | yard | `hub_wake_8.wake` | The Last Snowcat has waited long enough. Wake it! |
| 169 | 98:42 | 98:42 | 29 | N | wake | `hub_wake_8` | The Last Snowcat starts up on the ramp. |
| 170 | 98:44 | 98:48 | 6 | W | radio | `rime_telescope` | The weather crew only ever looked down. Let's look up. I miss Verdance a little. |
| 171 | 98:49 | 98:55 | 7 | J | wake aside | `snowcat_depot.1` | I thought it was the door that squeaked. |
| 172 | 98:45 | 99:00 | 5 | J | guide | `rime_telescope` | Nothing drips up there, as far as I know. The Telescope will tell us. |
| 173 | 100:21 | 100:21 | 81 | J | flight | `hub_fly_9` | Next stop, Relay Ridge. Pick it at the rocket. |
| 174 | 101:08 | 101:08 | 47 | J | yard | `hub_wake_9.bin` | I can hear every other base from up here. Bin first, then we listen. |
| 175 | 101:27 | 101:27 | 19 | J | yard | `hub_wake_9.clear` | Clear the hexes round the Relay Mast. I want to hear more. |
| 176 | 101:45 | 101:45 | 18 | N | event | `hiccup.10` | (robot) has the hiccups. Walk over and press (E). |
| 177 | 102:12 | 102:12 | 27 | J | yard | `hub_wake_9.bench` | I've marked a spot for the Workbench. |
| 178 | 102:30 | 102:30 | 18 | J | yard | `hub_wake_9.bot_bay` | I've marked a spot for the Bot Bay. |
| 179 | 103:06 | 103:06 | 36 | L | chat | `shoes.1` | I don't have feet. Why do I keep finding shoes? |
| 180 | 104:40 | 104:40 | 94 | J | yard | `hub_wake_9.outpost` | This outpost needs repairs. Follow me! |
| 181 | 106:13 | 106:13 | 93 | N | job | `hub_wake_9.memos` | Four memos, one name under all of them: Head Office, Anvil. |
| 182 | 106:31 | 106:31 | 18 | J | yard | `hub_wake_9.wake` | The Relay Mast is ready. Say something nice when it wakes. |
| 183 | 107:00 | 107:00 | 29 | N | wake | `hub_wake_9` | The loudspeakers at Relay Ridge are back on. |
| 184 | 107:02 | 107:07 | 7 | W | chapter | `chapter.rime_lake` | I promised you a lake, Lumi. I think I know how it is done. |
| 185 | 107:02 | 107:14 | 7 | W | radio | `rime_lake_skates` | The ferry crew never owned a drill, Lumi. The log says they opened the lake on skates. |
| 186 | 107:00 | 107:32 | 18 | N | chapter end | `done.rime_lakes` | The Ferry Lantern is lit. There is water under that ice. |
| 187 | 107:07 | 107:39 | 7 | J | wake aside | `relay_ridge.1` | To whoever left the tea, thank you. |
| 188 | 107:44 | 107:44 | 5 | W | radio | `rime_lake_1` | The crew hung these so nobody lost the way in the dark. Take your time. I have plenty. |
| 189 | 108:20 | 108:20 | 36 | W | radio | `rime_lake_2` | There are old lines in the ice. They skated the same ones every spring until it let go. |
| 190 | 109:02 | 109:02 | 42 | W | radio | `rime_lake_3` | This part is thicker. It says here: do not push the ice. Lean on it, and keep moving. |
| 191 | 109:44 | 109:44 | 42 | W | radio | `rime_lake_4` | White ice is thick and says nothing. Dark ice is thin, and it rings. Look before you go. |
| 192 | 110:26 | 110:26 | 42 | W | radio | `rime_lake_5` | They tied that knot in every rope they owned. Then somebody tied it in a lake. |
| 193 | 111:08 | 111:08 | 42 | W | radio | `rime_lake_6` | No line to follow here, Lumi. The fishermen's holes are enough. The way is up to you. |
| 194 | 111:56 | 111:56 | 48 | W | radio | `rime_lake_7` | This is the last line in their log. After it there was nobody left to skate one. |
| 195 | 112:38 | 112:38 | 42 | W | radio | `rime_lake_voice` | Come and sit down, Lumi. I said I would do this, and I am late enough already. |
| 196 | 112:46 | 112:46 | 8 | W | film | `lake_voice.1` | There. It groans a little, and then it talks. I had almost forgotten. |
| 197 | 112:51 | 112:53 | 7 | W | film | `lake_voice.2` | You asked me every night, Lumi. I always said tomorrow. This is tomorrow. |
| 198 | 112:56 | 113:00 | 7 | W | film | `lake_voice.3` | We can stay a while. Nobody is waiting, and it has a lot to say. |
| 199 | 113:20 | 113:20 | 20 | W | radio | `rime_plow5` | Ice closes again if nobody minds it. Five plows can keep that channel open for us. |
| 200 | 113:21 | 113:30 | 10 | J | guide | `rime_plow5` | I lost count of the drips. It's a lake now. Five plows will mind it. |
| 201 | 113:50 | 113:50 | 20 | N | event | `hiccup.11` | (robot) has the hiccups. Walk over and press (E). |
| 202 | 114:18 | 114:18 | 28 | N | chapter end | `done.rime_lake` | The ice let go. Lantern Lake can be heard from the shore. |
| 203 | 114:20 | 114:25 | 7 | W | chapter | `chapter.rime_sold` | Back to the pipes, Lumi. The biggest one never warmed a single hut. |
| 204 | 114:21 | 114:32 | 7 | J | flight | `hub_fly_10` | Next stop, Cold Store. Pick it at the rocket. |
| 205 | 115:08 | 115:08 | 36 | J | yard | `hub_wake_10.bin` | It's colder inside the Cold Store than out here. Trash bin first. |
| 206 | 115:27 | 115:27 | 19 | J | yard | `hub_wake_10.clear` | Clear the hexes round the Store Stack. Somebody labelled everything. |
| 207 | 115:37 | 115:37 | 10 | J | chat | `cleaner.1` | Someone threw away eleven bottles of cleaner. |
| 208 | 115:41 | 115:41 | 4 | L | chat | `cleaner.2` | Empty? |
| 209 | 115:43 | 115:43 | 2 | J | chat | `cleaner.3` | Full. |
| 210 | 115:45 | 115:45 | 2 | L | chat | `cleaner.4` | That explains a lot. |
| 211 | 116:12 | 116:12 | 27 | J | yard | `hub_wake_10.bench` | I've marked a spot for the Workbench. |
| 212 | 116:30 | 116:30 | 18 | J | yard | `hub_wake_10.bot_bay` | I've marked a spot for the Bot Bay. |
| 213 | 121:01 | 121:01 | 271 | N | event | `hiccup.12` | (robot) has the hiccups. Walk over and press (E). |
| 214 | 122:00 | 122:00 | 59 | N | mark call | `kettle_board.call` | The snow has let go of something at Drill Camp. It has writing on it. |
| 215 | 125:13 | 125:13 | 193 | N | job | `hub_wake_10.scales` | Four loads weighed. The Cold Store delivers again. |
| 216 | 125:31 | 125:31 | 18 | J | yard | `hub_wake_10.wake` | The Store Stack is ready. It keeps things cold. On this moon. |
| 217 | 126:00 | 126:00 | 29 | N | wake | `hub_wake_10` | The loading bell rings at the Cold Store. |
| 218 | 126:07 | 126:07 | 7 | J | wake aside | `cold_store.1` | How many mice ordered all that cheese? |
| 219 | 127:37 | 127:37 | 90 | L | chat | `sofas.1` | I was built to water seedlings. Nobody mentioned sofas. |
| 220 | 127:46 | 127:46 | 9 | N | event | `hiccup.13` | (robot) has the hiccups. Walk over and press (E). |
| 221 | 128:02 | 128:02 | 16 | W | radio | `rime_base5` | Drill Camp was built to be left behind. Build it to stay, Lumi. |
| 222 | 132:00 | 132:00 | 238 | N | chapter end | `done.rime_sold` | The heat went up the pipe, onto the ships, and away. |
| 223 | 132:02 | 132:07 | 7 | W | chapter | `chapter.rime_hall` | They never finished their last hall. We could, Lumi. |
| 224 | 132:02 | 132:13 | 6 | W | radio | `rime_hall_bell` | Every midwinter they built a hall of ice here. The last one was never finished. |
| 225 | 133:02 | 133:02 | 49 | W | radio | `rime_hall_1` | They had the blocks cut. Then the shuttle came early. We have time, Lumi. |
| 226 | 135:32 | 135:32 | 150 | W | radio | `rime_hall_2` | Ice has one rule. It goes on until something tells it to stop. I know the feeling. |
| 227 | 138:02 | 138:02 | 150 | W | radio | `rime_hall_3` | Nobody moved a block alone here. One always had to stand still for the other. |
| 228 | 140:32 | 140:32 | 150 | W | radio | `rime_hall_4` | A door wide enough for two people and a soup pot. That was in the plans. |
| 229 | 143:02 | 143:02 | 150 | W | radio | `rime_hall_5` | One block always went in the water. They called it the lake's share. |
| 230 | 145:32 | 145:32 | 150 | W | radio | `rime_hall_6` | The long ones took six people and a song. You can leave out the song. |
| 231 | 148:02 | 148:02 | 150 | W | radio | `rime_hall_7` | The youngest of the crew always set the keystone. That would be you, Lumi. |
| 232 | 150:32 | 150:32 | 150 | W | radio | `rime_hall_8` | They only got this far on paper. Nobody has seen it finished. Take all the time you want. |
| 233 | 153:02 | 153:02 | 150 | W | radio | `rime_hall_lamps` | Everyone brought the lamp from their own door. Light them all, Lumi. |
| 234 | 155:02 | 155:02 | 120 | W | radio | `rime_hall_feast` | Eight places. We lay them all, even if it is only the two of us tonight. |
| 235 | 156:28 | 156:28 | 86 | W | film | `hall.1` | Once a year they sat here and nobody talked about work. There is no memo about it. |
| 236 | 156:37 | 156:37 | 9 | W | film | `hall.2` | This is the sky they came out to look at. It never sent anyone a bill. |
| 237 | 156:46 | 156:46 | 9 | W | film | `hall.3` | The door stays open. If anyone comes back, they will see the light from the ridge. |
| 238 | 157:00 | 157:00 | 14 | N | chapter end | `done.rime_hall` | A hall of ice stands at Lantern Lake, with its lamps lit. |
| 239 | 157:02 | 157:09 | 9 | W | chapter | `chapter.rime_office` | Every memo on this moon has the same stamp. Whose is it? |
| 240 | 157:02 | 157:18 | 9 | W | radio | `rime_tower4` | Relay Ridge is still sending, Lumi. Nobody has answered it for three hundred years. |
| 241 | 157:12 | 157:32 | 14 | W | signal | `signal_up.2` | Much better. I can hear the wind where you are. |
| 242 | 157:35 | 157:41 | 9 | W | signal | `signal_up.3` | Clear now. As if you were still up here in the dome. |
| 243 | 157:19 | 157:50 | 9 | N | event | `hiccup.14` | (robot) has the hiccups. Walk over and press (E). |
| 244 | 158:08 | 158:08 | 18 | L | chat | `fridge.1` | A fridge. Don't open it. Don't open it. |
| 245 | 158:12 | 158:12 | 4 | L | chat | `fridge.2` | I opened it. |
| 246 | 158:18 | 158:18 | 6 | W | signal | `signal_up.4` | Clear now. As if you were still up here in the dome. |
| 247 | 158:21 | 158:25 | 7 | J | flight | `hub_fly_11` | Next stop, Mess Hall. Pick it at the rocket. |
| 248 | 159:08 | 159:08 | 43 | J | yard | `hub_wake_11.bin` | The menu says soup. Let's start with the trash bin. |
| 249 | 159:27 | 159:27 | 19 | J | yard | `hub_wake_11.clear` | Clear the hexes round the Hall Tank. People ate here, so it's a mess. |
| 250 | 160:12 | 160:12 | 45 | J | yard | `hub_wake_11.bench` | I've marked a spot for the Workbench. |
| 251 | 160:30 | 160:30 | 18 | J | yard | `hub_wake_11.bot_bay` | I've marked a spot for the Bot Bay. |
| 252 | 164:30 | 164:30 | 240 | N | event | `hiccup.15` | (robot) has the hiccups. Walk over and press (E). |
| 253 | 167:13 | 167:13 | 163 | N | job | `hub_wake_11.soup` | Soup for forty. There are two of us. |
| 254 | 167:31 | 167:31 | 18 | J | yard | `hub_wake_11.wake` | Hot water for the kitchen! Let's wake the Hall Tank. |
| 255 | 168:00 | 168:00 | 29 | N | wake | `hub_wake_11` | The Hall Tank sends hot water to the kitchen. |
| 256 | 168:07 | 168:07 | 7 | J | wake aside | `mess_hall.1` | Let's hope the gulls like herring soup. |
| 257 | 168:30 | 168:30 | 23 | N | chapter end | `done.rime_office` | Four memos, one stamp. Rime was sold a page at a time. |
| 258 | 168:32 | 168:37 | 7 | W | chapter | `chapter.rime_wish` | The memos were about heat. The crew left something else, Lumi. |
| 259 | 168:32 | 168:44 | 7 | W | radio | `rime_wish_drawings` | Four memos about heat, and not one about the people. The people left drawings. Go and see. |
| 260 | 169:02 | 169:02 | 18 | W | radio | `rime_wish_run` | Head Office would never have paid for this one. We can. We have more ice than plans, Lumi. |
| 261 | 180:02 | 180:02 | 660 | W | radio | `rime_wish_ride` | Somebody has to go first. I held a vote, Lumi. It is you. |
| 262 | 182:02 | 182:02 | 120 | W | radio | `rime_exit` | The domes are fogging up again, Lumi. And look at the heat bill. Anvil bought enough for a whole city. |
| 263 | 182:03 | 182:14 | 12 | J | guide | `rime_exit` | The whole moon drips in time, Lumi. Ten percent, and we can fly. |
| 264 | 182:24 | 182:24 | 10 | J | chat | `eleven_metres.1` | I've mapped everything within ten metres. |
| 265 | 182:28 | 182:28 | 4 | L | chat | `eleven_metres.2` | What's at eleven? |
| 266 | 182:31 | 182:31 | 3 | J | chat | `eleven_metres.3` | Trash. But that's a guess. |
| 267 | 183:00 | 183:00 | 29 | N | mark call | `kettle_sunk.call` | Something is steaming in the snow at Thaw Springs. |
| 268 | 183:03 | 183:07 | 7 | W | departure | `exit.gate` | Rime is warming, slowly. Anvil is open. |
| 269 | 183:03 | 183:12 | 5 | W | departure | `exit.meter` | To go home we need 10 fuel and 10 power. We have 9 fuel and 7 power. |
| 270 | 183:03 | 183:32 | 20 | W | departure | `exit.voice.1` | I found the order to drain the heat. It came from the head office on Anvil. |
| 271 | 183:03 | 183:39 | 7 | W | departure | `exit.voice.2` | Let's go and see who signed it. The lake will still be talking when we come back. |
| 272 | 183:03 | 183:49 | 10 | W | departure | `exit.next` | Anvil is next. The miners' head office. Its last furnace has the power we still need. |

</details>

### Anvil

The 212-minute 20% record in `docs/PACING.md` lines 81–94 predates Engine Nine and the home light. Add the stated 17 and 18 minutes. This gives a **247-minute scenario**, with Engine Nine at 148–165, 20% around 229 and the light at 247. There is no flight at the end. The last planet has no `leave.pct` on this revision. `StoryArc.leave_open(4)` falls through to the 50% chart, so its home meter and leave lines fall outside this first pass. The train stops at both signals, sounds its horn and delivers the wagons. Wrong fuses, excessive speed and failed jobs are excluded.

| Minute | Starts | ≤10 s inside | Cue numbers | Proposed cut or move |
|---|---|---|---|---|
| 11 | 7 | 6 | 20–26 | A five-beat pod chat interrupts the build sequence. Hold it until the first crew starts. |
| 216 | 7 | 4 | 389–395 | The lanterns and the chapter ending both mark progress. Cut the recap and leave the level-five prompt on the card during the alert. |
| 165 | 7 | 4 | 297–303 | Keep one six-Cutter instruction. Drop the duplicate and withhold the laptop chat until the crew alert is clear. |
| 148 | 6 | 4 | 255–260 | Eight engines and a ninth track are explained twice. Keep the rail-office discovery, lose the chapter opener and the older ore-line recap. |
| 129 | 6 | 3 | 227–232 | Keep the first clearance and bench markers. Move the battery joke out of this build sequence. |

WREN and Juno on the same step within ten seconds include `anvil_hex10` (8 s), `anvil_stamp` (8 s), `anvil_base2` (7 s), `anvil_hex30` (8 s), `anvil_night_line1` (8 s), `anvil_night_street` (8 s), `anvil_night_line2` (7 s), `anvil_night_share` (8 s), `anvil_night_on` (7 s), `anvil_tower2` (8 s), `anvil_base4` (7 s), `anvil_nine_shunt` (7 s), `anvil_nine_run1` (7 s), `anvil_nine_pots` (7 s), `anvil_nine_water` (7 s), `anvil_nine_run2` (7 s), `anvil_nine_deliver` (7 s), `anvil_nine_book` (7 s), `anvil_cutters6` (7 s), `anvil_light_copper` (8 s), `anvil_light_bronze` (8 s).

Estimated expiries include `roundhouse_end.1` at 148:46. Additional silent cards include `rocket_tier_2`  (card only).

Scene sources include planet/planets/anvil/ · night_shift.gd · engine_nine.gd · home_light.gd · light_scene.gd and night_words.gd, nine_words.gd, light_words.gd.

<details>
<summary>Anvil · estimated route clock and 443 message starts</summary>

The following route clock gives the assumed card boundary in minutes and seconds. The first Verdance card is approximate while the opening hands back control. A satisfied card can fold with no speech. A listed hub number includes the home base.

| At | Step | At | Step | At | Step |
|---|---|---|---|---|---|
| 0:00 | `anvil_gate` | 2:06 | `tower` | 3:12 | `anvil_ingots` |
| 5:00 | `anvil_bay` | 6:42 | `anvil_hex10` | 8:12 | `anvil_stamp` |
| 10:00 | `hub_fly_2` | 10:48 | `hub_wake_2` | 17:12 | `anvil_roll` |
| 18:12 | `anvil_base2` | 20:06 | `hub_fly_3` | 21:00 | `hub_wake_3` |
| 28:00 | `anvil_edwin` | 30:00 | `anvil_base3` | 33:00 | `anvil_cutter` |
| 35:00 | `rocket_tier_2` | 37:00 | `hub_fly_4` | 38:00 | `hub_wake_4` |
| 46:30 | `anvil_disc` | 48:00 | `anvil_hex30` | 51:00 | `anvil_night_fuses` |
| 53:00 | `anvil_night_line1` | 55:12 | `anvil_night_street` | 57:30 | `anvil_night_line2` |
| 59:48 | `anvil_night_share` | 62:06 | `anvil_night_line3` | 64:18 | `anvil_night_on` |
| 66:24 | `hub_fly_5` | 67:12 | `hub_wake_5` | 74:30 | `anvil_hex60` |
| 76:00 | `rocket_tier_3` | 78:00 | `hub_fly_6` | 79:00 | `hub_wake_6` |
| 86:00 | `anvil_cutters3` | 88:00 | `anvil_tower2` | 90:00 | `hub_fly_7` |
| 91:00 | `hub_wake_7` | 98:06 | `hub_fly_8` | 99:00 | `hub_wake_8` |
| 106:12 | `hub_fly_9` | 107:00 | `hub_wake_9` | 115:00 | `anvil_trail` |
| 117:00 | `anvil_base4` | 120:00 | `hub_fly_10` | 121:00 | `hub_wake_10` |
| 128:06 | `hub_fly_11` | 129:00 | `hub_wake_11` | 136:12 | `anvil_crew14` |
| 139:00 | `hub_fly_12` | 140:00 | `hub_wake_12` | 148:00 | `anvil_nine_wake` |
| 150:00 | `anvil_nine_shunt` | 152:00 | `anvil_nine_run1` | 154:00 | `anvil_nine_pots` |
| 156:00 | `anvil_nine_water` | 158:00 | `anvil_nine_run2` | 160:00 | `anvil_nine_deliver` |
| 163:00 | `anvil_nine_book` | 165:00 | `anvil_cutters6` | 167:00 | `hub_fly_13` |
| 168:00 | `hub_wake_13` | 175:00 | `hub_fly_14` | 176:00 | `hub_wake_14` |
| 183:00 | `anvil_hex150` | 185:00 | `hub_fly_15` | 186:00 | `hub_wake_15` |
| 192:12 | `hub_fly_16` | 193:00 | `hub_wake_16` | 199:06 | `hub_fly_17` |
| 200:00 | `hub_wake_17` | 207:00 | `anvil_tower3` | 209:00 | `hub_fly_18` |
| 210:00 | `hub_wake_18` | 216:00 | `anvil_base5` | 218:00 | `hub_fly_19` |
| 219:00 | `hub_wake_19` | 226:00 | `anvil_count` | 229:00 | `anvil_light_yard` |
| 231:00 | `anvil_light_copper` | 234:00 | `anvil_light_glass` | 237:00 | `anvil_light_bronze` |
| 240:00 | `anvil_light_cold` | 243:00 | `anvil_light_steel` | 245:30 | `anvil_light_on` |

**Message starts.** Due is the modelled cue time. Start includes estimated waits. Gap is measured in seconds. Source IDs identify the step, location, scene or chat. A suffix names a substep or beat. Text identifies the cue in English, with live values and control names represented by labels. Chapter and reward combinations use the leading text. Wake rows show the headline.

| # | Due | Start | Gap | Who | Kind | Source | Cue |
|---|---|---|---|---|---|---|---|
| 1 | 0:08 | 0:08 | – | N | record | `codex.arrive` | Codex (Juno) · Board minutes, the final meeting |
| 2 | 0:17 | 0:17 | 9 | J | guide | `anvil_gate` | Three hexes, Lumi. Follow my light. |
| 3 | 0:26 | 0:26 | 9 | N | record | `museum.note` | Rime can have a museum of its own now, at its home base. |
| 4 | 2:09 | 2:09 | 103 | J | guide | `tower` | WREN can't hear us yet. The tower is in the workbench, under Base. |
| 5 | 3:12 | 3:12 | 63 | W | signal | `arrive.1` | Anvil. One light in the whole office. Someone else has been keeping watch. |
| 6 | 3:15 | 3:20 | 8 | J | guide | `anvil_ingots` | Press what you carry into bales. The scale pays in Ingots here. |
| 7 | 5:00 | 5:00 | 100 | N | chapter end | `done.cinder_gate` | WREN can reach you on Anvil. |
| 8 | 5:02 | 5:06 | 6 | W | chapter | `chapter.office_light` | Give Cinder Gate a crew. Then we find out who kept that light on. |
| 9 | 5:02 | 5:13 | 7 | W | radio | `anvil_bay` | That office window is still lit, Lumi. The miners left three hundred years ago. |
| 10 | 5:03 | 5:33 | 20 | J | guide | `anvil_bay` | A Bot Bay next. Workbench, under Base. |
| 11 | 6:44 | 6:44 | 71 | W | radio | `anvil_hex10` | The switchboard at Cinder Gate still has one live wire. It runs to the mill. |
| 12 | 6:45 | 6:52 | 8 | J | guide | `anvil_hex10` | Ten hexes. The crew's hexes count too. |
| 13 | 8:14 | 8:14 | 82 | W | radio | `anvil_stamp` | Edwin Marsh kept the books in the head office. He left some things behind. |
| 14 | 8:15 | 8:22 | 8 | J | guide | `anvil_stamp` | Something small is under the trash here. Clean the marked hexes. |
| 15 | 9:58 | 9:58 | 96 | N | pickup | `find.approved_stamp` | New for your Collection: Approved Stamp. See it in the Codex (Juno). |
| 16 | 10:02 | 10:06 | 8 | W | chapter | `chapter.live_wire` | Follow the live wire, Lumi. It runs from base to base. |
| 17 | 10:00 | 10:13 | 7 | N | chapter end | `done.office_light` | Cinder Gate has a crew of its own. |
| 18 | 10:03 | 10:31 | 18 | J | flight | `hub_fly_2` | The live wire runs to Coilworks. Board the rocket and choose it. |
| 19 | 10:56 | 10:56 | 25 | J | yard | `hub_wake_2.bin` | They rolled their steel up like cinnamon buns. Trash bin first. |
| 20 | 11:15 | 11:15 | 19 | J | yard | `hub_wake_2.spot` | Let's clear a spot for our crew at Coilworks. |
| 21 | 11:24 | 11:24 | 9 | J | chat | `outside_pod.1` | You know you rode inside the pod? |
| 22 | 11:28 | 11:28 | 4 | L | chat | `outside_pod.2` | Yes. |
| 23 | 11:30 | 11:30 | 2 | J | chat | `outside_pod.3` | I rode on the outside. |
| 24 | 11:33 | 11:33 | 3 | L | chat | `outside_pod.4` | You never mentioned it. |
| 25 | 11:36 | 11:36 | 3 | J | chat | `outside_pod.5` | I'm mentioning it. |
| 26 | 11:46 | 11:46 | 10 | J | yard | `hub_wake_2.bench` | I've marked a spot for the Workbench. |
| 27 | 12:04 | 12:04 | 18 | J | yard | `hub_wake_2.bot_bay` | I've marked a spot for the Bot Bay. |
| 28 | 12:49 | 12:49 | 45 | J | yard | `hub_wake_2.clear` | Clear the hexes round the Gantry Crane. It runs on rails, and they're full of trash. |
| 29 | 16:43 | 16:43 | 234 | J | yard | `hub_wake_2.wake` | The Gantry Crane is ready. Let it do the heavy lifting for once. |
| 30 | 17:12 | 17:12 | 29 | N | wake | `hub_wake_2` | The crane at Coilworks lifts its first coil. |
| 31 | 17:14 | 17:19 | 7 | W | radio | `anvil_roll` | There's more of Edwin's at Coilworks. He carried his work from base to base. |
| 32 | 17:19 | 17:26 | 7 | J | wake aside | `coilworks.1` | All that work to put it right back where it was. |
| 33 | 17:15 | 17:31 | 5 | J | guide | `anvil_roll` | Another of Edwin's things is under the trash at Coilworks. |
| 34 | 18:10 | 18:10 | 39 | N | pickup | `find.adding_roll` | New for your Collection: Adding Machine Roll. See it in the Codex (Juno). |
| 35 | 18:14 | 18:18 | 8 | W | radio | `anvil_base2` | Cinder Gate was built for heavy loads. Build it up, Lumi. |
| 36 | 18:15 | 18:25 | 7 | J | guide | `anvil_base2` | Level 2 for Cinder Gate. Workbench, Upgrades tab. |
| 37 | 20:09 | 20:09 | 104 | J | flight | `hub_fly_3` | Furnace Row next. I wonder what the canteen served. |
| 38 | 21:08 | 21:08 | 59 | N | event | `hiccup.1` | (robot) has the hiccups. Walk over and press (E). |
| 39 | 21:08 | 21:16 | 8 | J | yard | `hub_wake_3.bin` | Somebody swept the steps and left no bin. Let's build one. |
| 40 | 21:27 | 21:29 | 13 | J | yard | `hub_wake_3.spot` | Let's clear a spot for our crew at Furnace Row. |
| 41 | 21:58 | 21:58 | 29 | J | yard | `hub_wake_3.bench` | I've marked a spot for the Workbench. |
| 42 | 22:16 | 22:16 | 18 | J | yard | `hub_wake_3.bot_bay` | I've marked a spot for the Bot Bay. |
| 43 | 23:01 | 23:01 | 45 | J | yard | `hub_wake_3.clear` | Clear the hexes round the Canteen Sign. Nobody should have to climb to lunch. |
| 44 | 23:12 | 23:12 | 11 | J | chat | `count.1` | I counted all the trash we have left. |
| 45 | 23:16 | 23:16 | 4 | L | chat | `count.2` | And? |
| 46 | 23:18 | 23:18 | 2 | J | chat | `count.3` | Let's talk about something else. |
| 47 | 25:16 | 25:16 | 118 | J | yard | `hub_wake_3.outpost` | This outpost needs repairs. Follow me! |
| 48 | 27:13 | 27:13 | 117 | N | job | `hub_wake_3.chairs` | Five chairs round one long table. It feels like someone lives here. |
| 49 | 27:31 | 27:31 | 18 | J | yard | `hub_wake_3.wake` | The chairs are back, so let's light the Canteen Sign. I'll pretend I smell soup. |
| 50 | 28:00 | 28:00 | 29 | N | wake | `hub_wake_3` | The canteen sign lights up at Furnace Row. |
| 51 | 28:02 | 28:07 | 7 | W | radio | `anvil_edwin` | Edwin wrote a letter to whoever cleans up. Find the rest of his things and we can read it. |
| 52 | 28:07 | 28:17 | 10 | J | wake aside | `furnace_row.1` | I'll save you a seat by the window, Lumi. |
| 53 | 28:03 | 28:22 | 5 | J | guide | `anvil_edwin` | The last of Edwin's things is at Furnace Row. |
| 54 | 29:13 | 29:13 | 51 | N | event | `hiccup.2` | (robot) has the hiccups. Walk over and press (E). |
| 55 | 29:58 | 29:58 | 45 | N | pickup | `find.name_plate` | New for your Collection: Desk Nameplate. See it in the Codex (Juno). |
| 56 | 30:02 | 30:06 | 8 | W | radio | `anvil_base3` | Somebody swept the canteen steps this morning, Lumi. It wasn't one of ours. |
| 57 | 30:01 | 30:14 | 8 | N | letter | `set.anvil` | To whoever cleans up |
| 58 | 30:03 | 30:25 | 11 | J | guide | `anvil_base3` | One more level and there's room for a Scrap Cutter. |
| 59 | 33:00 | 33:00 | 155 | N | chapter end | `done.live_wire` | Edwin's letter is read. Someone has to tell the counting robot. |
| 60 | 33:02 | 33:08 | 8 | W | chapter | `chapter.rails_meet` | Big scrap blocks the rails. A Scrap Cutter can clear them. |
| 61 | 33:02 | 33:15 | 7 | W | radio | `anvil_cutter` | This scrap will not fit in any baler, Lumi. A Scrap Cutter can take it apart. |
| 62 | 33:03 | 33:33 | 18 | J | guide | `anvil_cutter` | The Bot Bay can build a Scrap Cutter now. Watch the sparks. |
| 63 | 34:51 | 34:51 | 78 | J | chat | `plan.1` | What's the plan for today? |
| 64 | 34:54 | 34:54 | 3 | L | chat | `plan.2` | Pick it up. |
| 65 | 34:56 | 34:56 | 2 | J | chat | `plan.3` | And tomorrow? |
| 66 | 34:58 | 34:58 | 2 | L | chat | `plan.4` | Pick up the rest. |
| 67 | 35:58 | 35:58 | 60 | N | event | `hiccup.3` | (robot) has the hiccups. Walk over and press (E). |
| 68 | 37:03 | 37:03 | 65 | J | flight | `hub_fly_4` | Tipple Junction next. There are wagons on the sidings. |
| 69 | 38:08 | 38:08 | 65 | J | yard | `hub_wake_4.bin` | Look left, look right, no train. Good, then we can build the trash bin. |
| 70 | 38:27 | 38:27 | 19 | J | yard | `hub_wake_4.spot` | Let's clear a spot for our crew at Tipple Junction. |
| 71 | 38:58 | 38:58 | 31 | J | yard | `hub_wake_4.bench` | I've marked a spot for the Workbench. |
| 72 | 39:16 | 39:16 | 18 | J | yard | `hub_wake_4.bot_bay` | I've marked a spot for the Bot Bay. |
| 73 | 40:01 | 40:01 | 45 | J | yard | `hub_wake_4.clear` | Clear the hexes round the Signal Gantry. Look how its arms droop, poor thing. |
| 74 | 43:09 | 43:09 | 188 | N | event | `hiccup.4` | (robot) has the hiccups. Walk over and press (E). |
| 75 | 43:11 | 43:17 | 8 | J | yard | `hub_wake_4.outpost` | This outpost needs repairs. Follow me! |
| 76 | 45:43 | 45:43 | 146 | N | job | `hub_wake_4.clocks` | Six clocks, all telling the same time. The rail crews would like that. |
| 77 | 46:01 | 46:01 | 18 | J | yard | `hub_wake_4.wake` | Every clock says the same: it's time to wake the Signal Gantry. |
| 78 | 46:30 | 46:30 | 29 | N | wake | `hub_wake_4` | The signals at Tipple Junction turn green one by one. |
| 79 | 46:32 | 46:37 | 7 | W | radio | `anvil_disc` | Kiln Street had a dance hall once. The rail crews carried its music up and down the line. |
| 80 | 46:37 | 46:47 | 10 | J | wake aside | `tipple_junction.1` | For a second I thought we'd hear a train. |
| 81 | 46:33 | 46:52 | 5 | J | guide | `anvil_disc` | A music disc is under the trash at Tipple Junction. |
| 82 | 47:58 | 47:58 | 66 | N | pickup | `disc.anvil` | New CD: (title) by (artist), from (world). Press (Juno) at the CD player. Juno’s Music upgrade lets you play anywhere. |
| 83 | 48:02 | 48:11 | 13 | W | radio | `anvil_hex30` | The signals are green, Lumi. Let's clear the ground beside the rails. |
| 84 | 48:03 | 48:19 | 8 | J | guide | `anvil_hex30` | Thirty hexes. The rails are a good place to start. |
| 85 | 48:34 | 48:34 | 15 | J | chat | `humming.1` | You're humming again. |
| 86 | 48:37 | 48:37 | 3 | L | chat | `humming.2` | I'm not. |
| 87 | 48:39 | 48:39 | 2 | J | chat | `humming.3` | It's the chorus now. |
| 88 | 49:54 | 49:54 | 75 | N | event | `hiccup.5` | (robot) has the hiccups. Walk over and press (E). |
| 89 | 51:00 | 51:00 | 66 | N | chapter end | `done.rails_meet` | Four bases are awake, and the rails are clear. |
| 90 | 51:02 | 51:07 | 7 | W | chapter | `chapter.night_shift` | One window on Anvil has light. It is time the streets had some too. |
| 91 | 51:02 | 51:14 | 7 | W | radio | `anvil_night_fuses` | Furnace Row is awake, but the streets behind it are dark at night. The company switched those off first. |
| 92 | 51:25 | 51:32 | 18 | W | scene | `night.found` | That's the one. Three fuses, three boxes. Each box has its number on the door. |
| 93 | 51:03 | 51:40 | 8 | J | guide | `anvil_night_fuses` | Three fuses, all close to the substation. |
| 94 | 52:52 | 52:52 | 72 | W | scene | `night.fuses` | Listen to that. It hums a little flat, but so do I. |
| 95 | 53:02 | 53:02 | 10 | W | radio | `anvil_night_line1` | The lines came down years ago. There is good cable left on the drums. |
| 96 | 53:03 | 53:10 | 8 | J | guide | `anvil_night_line1` | Take the end from the drum. I'll tell you how much is left. |
| 97 | 55:06 | 55:06 | 116 | W | scene | `night.line1` | One street down. The pylons do the heavy part, you only have to walk. |
| 98 | 55:14 | 55:14 | 8 | W | radio | `anvil_night_street` | The board is older than you and me, Lumi. It needs to be asked nicely. |
| 99 | 55:15 | 55:22 | 8 | J | guide | `anvil_night_street` | Close one switch at a time and watch the needle. |
| 100 | 55:29 | 55:38 | 16 | W | scene | `night.board` | Lamps are easy. Motors are greedy when they start and polite afterwards. |
| 101 | 57:24 | 57:24 | 106 | W | scene | `night.street` | It holds. I'll leave the main switch off until every street has its cable. Then we do it properly. |
| 102 | 57:32 | 57:35 | 11 | W | radio | `anvil_night_line2` | Whole families lived in those houses. One drum has to be enough. |
| 103 | 57:33 | 57:42 | 7 | J | guide | `anvil_night_line2` | The straight way isn't always the short one. |
| 104 | 59:42 | 59:42 | 120 | W | scene | `night.line2` | You found the short one. I had my money on the other side. |
| 105 | 59:50 | 59:50 | 8 | W | radio | `anvil_night_share` | Everyone wants current at the same time. It was like that every evening at six. |
| 106 | 59:51 | 59:58 | 8 | J | guide | `anvil_night_share` | Pumps first, then the small things. |
| 107 | 60:06 | 60:14 | 16 | W | scene | `night.share` | The whole canteen street is on one switch now. You may have to turn it off to make room for something bigger. |
| 108 | 62:00 | 62:00 | 106 | W | scene | `night.shared` | Everyone at once, and nothing went dark. They never managed that when I was new. |
| 109 | 62:08 | 62:08 | 8 | W | radio | `anvil_night_line3` | One building is left, the Row's own dance hall. They danced on Saturdays, until the lights went out. |
| 110 | 62:09 | 62:19 | 11 | J | guide | `anvil_night_line3` | Two drums this time. The joint box is on the tall pylon. |
| 111 | 62:54 | 62:54 | 35 | W | scene | `night.box` | That's half of it. There is a second drum at the dance hall. Start from there and walk back. |
| 112 | 62:54 | 63:06 | 12 | N | notice | `night.box.note` | The cable reaches the box. The other half comes from the dance hall. |
| 113 | 64:11 | 64:11 | 65 | W | scene | `night.joined` | Two halves, one line. That was the last street. |
| 114 | 64:20 | 64:20 | 9 | W | radio | `anvil_night_on` | Every street has its cable. Let's do this at dusk, so we can see it. |
| 115 | 64:21 | 64:27 | 7 | J | guide | `anvil_night_on` | The big lever, Lumi. Then turn round. |
| 116 | 65:30 | 65:30 | 63 | W | film | `night.close.1` | Go on, Lumi. All the way up. |
| 117 | 65:39 | 65:39 | 9 | W | film | `night.close.2` | The canteen street. Somebody will want soup. |
| 118 | 65:48 | 65:48 | 9 | W | film | `night.close.3` | The brick houses. Every kitchen had a lamp of its own. |
| 119 | 65:57 | 65:57 | 9 | W | film | `night.close.4` | And the dance hall. It's Saturday somewhere. |
| 120 | 66:06 | 66:06 | 9 | W | film | `night.close.5` | That window, far out. It has been lit all this time. Did it just blink at us? |
| 121 | 66:24 | 66:24 | 18 | N | chapter end | `done.night_shift` | Furnace Row has light at night again. |
| 122 | 66:26 | 66:30 | 6 | W | chapter | `chapter.borrowed_heat` | Anvil took Rime's heat. These pipes are where it went. |
| 123 | 66:27 | 66:39 | 9 | J | flight | `hub_fly_5` | Slagback Quarry next. Look for flower pots on the slag. |
| 124 | 67:20 | 67:20 | 41 | J | yard | `hub_wake_5.bin` | Somebody put flower pots up there. Let's put a trash bin down here. |
| 125 | 67:31 | 67:31 | 11 | N | event | `hiccup.6` | (robot) has the hiccups. Walk over and press (E). |
| 126 | 67:39 | 67:39 | 8 | J | yard | `hub_wake_5.spot` | Let's clear a spot for our crew at Slagback Quarry. |
| 127 | 68:10 | 68:10 | 31 | J | yard | `hub_wake_5.bench` | I've marked a spot for the Workbench. |
| 128 | 68:20 | 68:20 | 10 | L | chat | `crumb.1` | There's a crumb in my chest. I can feel it rolling. |
| 129 | 68:28 | 68:28 | 8 | J | yard | `hub_wake_5.bot_bay` | I've marked a spot for the Bot Bay. |
| 130 | 69:13 | 69:13 | 45 | J | yard | `hub_wake_5.clear` | Clear the hexes round the Winch House. Not the flower pots, they're doing so well. |
| 131 | 73:43 | 73:43 | 270 | N | job | `hub_wake_5.turf` | Six green patches on the slag. The flower pots have company now. |
| 132 | 74:01 | 74:01 | 18 | J | yard | `hub_wake_5.wake` | There's grass on the slag now! Let's wake the Winch House and show it. |
| 133 | 74:30 | 74:30 | 29 | N | wake | `hub_wake_5` | The winch at Slagback Quarry hauls a load out of the pit. |
| 134 | 74:32 | 74:37 | 7 | W | radio | `anvil_hex60` | Flower pots on the slag tips, each one with a number. Who is counting them? |
| 135 | 74:37 | 74:44 | 7 | J | wake aside | `slagback.1` | One little jolt and down came years of dust. |
| 136 | 74:33 | 74:49 | 5 | J | guide | `anvil_hex60` | Sixty hexes. Every base's crew is helping. |
| 137 | 75:36 | 75:36 | 47 | N | event | `hiccup.7` | (robot) has the hiccups. Walk over and press (E). |
| 138 | 76:03 | 76:03 | 27 | J | guide | `rocket_tier_3` | A bigger rocket can fly to more bases. |
| 139 | 78:03 | 78:03 | 120 | J | flight | `hub_fly_6` | Follow the big pipes to Stillwater Towers. |
| 140 | 79:08 | 79:08 | 65 | J | yard | `hub_wake_6.bin` | These towers look like teacups for giants. Trash bin first. |
| 141 | 79:27 | 79:27 | 19 | J | yard | `hub_wake_6.spot` | Let's clear a spot for our crew at Stillwater Towers. |
| 142 | 79:58 | 79:58 | 31 | J | yard | `hub_wake_6.bench` | I've marked a spot for the Workbench. |
| 143 | 80:16 | 80:16 | 18 | J | yard | `hub_wake_6.bot_bay` | I've marked a spot for the Bot Bay. |
| 144 | 80:25 | 80:25 | 9 | J | chat | `bins.1` | Do you ever just think about bins? |
| 145 | 80:29 | 80:29 | 4 | L | chat | `bins.2` | Every day. |
| 146 | 80:31 | 80:31 | 2 | J | chat | `bins.3` | Good. I thought it was only me. |
| 147 | 81:01 | 81:01 | 30 | J | yard | `hub_wake_6.clear` | Clear the hexes round the Pump House. If you lose me, follow a pipe. |
| 148 | 82:47 | 82:47 | 106 | N | event | `hiccup.8` | (robot) has the hiccups. Walk over and press (E). |
| 149 | 83:16 | 83:16 | 29 | J | yard | `hub_wake_6.outpost` | This outpost needs repairs. Follow me! |
| 150 | 85:13 | 85:13 | 117 | N | job | `hub_wake_6.valves` | Six valves open, and the first water is running. Now for the pumps. |
| 151 | 85:31 | 85:31 | 18 | J | yard | `hub_wake_6.wake` | The valves are open, so let's wake the Pump House. Mind your feet, it may splash. |
| 152 | 86:00 | 86:00 | 29 | N | wake | `hub_wake_6` | Water flows into the basin at Stillwater Towers again. |
| 153 | 86:02 | 86:07 | 7 | W | radio | `anvil_cutters3` | The basins are filling. Two more Scrap Cutters would clear the pipes. |
| 154 | 86:07 | 86:14 | 7 | J | wake aside | `stillwater.1` | There's the float. I thought it was stuck to the bottom. |
| 155 | 86:03 | 86:20 | 6 | J | guide | `anvil_cutters3` | Two more Scrap Cutters. Any Bot Bay can build them. |
| 156 | 88:02 | 88:02 | 102 | W | radio | `anvil_tower2` | There's a second signal down there, Lumi. Very faint. It sounds like counting. |
| 157 | 88:03 | 88:10 | 8 | J | guide | `anvil_tower2` | The signal tower has another level. Workbench, under Base. |
| 158 | 89:32 | 89:32 | 82 | N | event | `hiccup.9` | (robot) has the hiccups. Walk over and press (E). |
| 159 | 90:00 | 90:00 | 28 | W | signal | `signal_up.2` | Much better. I can hear the wind where you are. |
| 160 | 90:02 | 90:06 | 6 | W | chapter | `chapter.canal` | The pumps run again. Let's clear the canal, so the water can get by. |
| 161 | 90:00 | 90:14 | 8 | N | chapter end | `done.borrowed_heat` | The cooling towers have clean water again. |
| 162 | 90:03 | 90:33 | 19 | J | flight | `hub_fly_7` | Barge Cut is next. The canal starts there. |
| 163 | 91:08 | 91:08 | 35 | J | yard | `hub_wake_7.bin` | A canal with no water in it. At least the trash bin won't float away. |
| 164 | 91:27 | 91:27 | 19 | J | yard | `hub_wake_7.spot` | Let's clear a spot for our crew at Barge Cut. |
| 165 | 91:58 | 91:58 | 31 | J | yard | `hub_wake_7.bench` | I've marked a spot for the Workbench. |
| 166 | 92:16 | 92:16 | 18 | J | yard | `hub_wake_7.bot_bay` | I've marked a spot for the Bot Bay. |
| 167 | 92:25 | 92:25 | 9 | J | chat | `sit_down.1` | What will you do when it's all clean? |
| 168 | 92:29 | 92:29 | 4 | L | chat | `sit_down.2` | Sit down. |
| 169 | 92:31 | 92:31 | 2 | J | chat | `sit_down.3` | You can't sit down. |
| 170 | 92:34 | 92:34 | 3 | L | chat | `sit_down.4` | I'll have time to learn. |
| 171 | 93:01 | 93:01 | 27 | J | yard | `hub_wake_7.clear` | Clear the hexes round the Ship Loader. The barges will wait, they have no choice. |
| 172 | 95:20 | 95:20 | 139 | J | yard | `hub_wake_7.outpost` | This outpost needs repairs. Follow me! |
| 173 | 96:43 | 96:43 | 83 | N | event | `hiccup.10` | (robot) has the hiccups. Walk over and press (E). |
| 174 | 97:19 | 97:19 | 36 | N | job | `hub_wake_7.moorings` | Five posts, five new ropes. The barges have somewhere to tie up again. |
| 175 | 97:37 | 97:37 | 18 | J | yard | `hub_wake_7.wake` | The barges are tied up with new rope. Let's wake the Ship Loader! |
| 176 | 98:06 | 98:06 | 29 | N | wake | `hub_wake_7` | The ore chute at Barge Cut opens again. |
| 177 | 98:09 | 98:13 | 7 | J | flight | `hub_fly_8` | Bucket Bend is just down the canal. |
| 178 | 98:13 | 98:18 | 5 | J | wake aside | `barge_cut.1` | I'd have put a bigger tub under that. |
| 179 | 99:08 | 99:08 | 50 | J | yard | `hub_wake_8.bin` | The barges are queueing, and nobody is at the front. Trash bin first. |
| 180 | 99:27 | 99:27 | 19 | J | yard | `hub_wake_8.spot` | Let's clear a spot for our crew at Bucket Bend. |
| 181 | 99:58 | 99:58 | 31 | J | yard | `hub_wake_8.bench` | I've marked a spot for the Workbench. |
| 182 | 100:16 | 100:16 | 18 | J | yard | `hub_wake_8.bot_bay` | I've marked a spot for the Bot Bay. |
| 183 | 101:01 | 101:01 | 45 | J | yard | `hub_wake_8.clear` | Clear the hexes round the Bucket Wheel. That's a very long arm for one wheel. |
| 184 | 103:54 | 103:54 | 173 | N | event | `hiccup.11` | (robot) has the hiccups. Walk over and press (E). |
| 185 | 104:43 | 104:43 | 49 | J | chat | `morale.1` | I carry things too, you know. |
| 186 | 104:46 | 104:46 | 3 | L | chat | `morale.2` | What do you carry? |
| 187 | 104:49 | 104:49 | 3 | J | chat | `morale.3` | Morale. |
| 188 | 105:25 | 105:25 | 36 | N | job | `hub_wake_8.buckets` | Five buckets, all back in a row. The wheel can clear the bend again. |
| 189 | 105:43 | 105:43 | 18 | J | yard | `hub_wake_8.wake` | All its buckets are back, so let's wake the Bucket Wheel. It looks hungry. |
| 190 | 106:12 | 106:12 | 29 | N | wake | `hub_wake_8` | The big wheel at Bucket Bend dips into the canal. |
| 191 | 106:19 | 106:19 | 7 | J | wake aside | `bucket_bend.1` | I was well out of the way. Still got wet. |
| 192 | 106:15 | 106:24 | 5 | J | flight | `hub_fly_9` | Raincatch next. Look for the tall funnels. |
| 193 | 107:08 | 107:08 | 44 | J | yard | `hub_wake_9.bin` | The funnels look up, and we look down. Trash bin first. |
| 194 | 107:27 | 107:27 | 19 | J | yard | `hub_wake_9.spot` | Let's clear a spot for our crew at Raincatch. |
| 195 | 107:58 | 107:58 | 31 | J | yard | `hub_wake_9.bench` | I've marked a spot for the Workbench. |
| 196 | 108:16 | 108:16 | 18 | J | yard | `hub_wake_9.bot_bay` | I've marked a spot for the Bot Bay. |
| 197 | 109:01 | 109:01 | 45 | J | yard | `hub_wake_9.clear` | Clear the hexes round the Great Funnel. It should catch rain, not old cans. |
| 198 | 111:05 | 111:05 | 124 | N | event | `hiccup.12` | (robot) has the hiccups. Walk over and press (E). |
| 199 | 111:53 | 111:53 | 48 | J | yard | `hub_wake_9.outpost` | This outpost needs repairs. Follow me! |
| 200 | 114:13 | 114:13 | 140 | N | job | `hub_wake_9.funnels` | Seven funnels are up again. Now it only has to rain. |
| 201 | 114:31 | 114:31 | 18 | J | yard | `hub_wake_9.wake` | The Great Funnel is ready. Did you bring an umbrella? Me neither. |
| 202 | 115:00 | 115:00 | 29 | N | wake | `hub_wake_9` | Rain spills from cup to cup at Raincatch. |
| 203 | 115:02 | 115:07 | 7 | W | radio | `anvil_trail` | Nine bases awake, Lumi. The red dust is starting to settle. |
| 204 | 115:07 | 115:13 | 6 | J | wake aside | `raincatch.1` | That last splash in the barrel was my favourite. |
| 205 | 115:03 | 115:18 | 5 | J | guide | `anvil_trail` | Clear the marked hexes, or fly on. Both help. |
| 206 | 116:43 | 116:43 | 85 | J | chat | `shortcut.1` | I know a short cut. |
| 207 | 116:46 | 116:46 | 3 | L | chat | `shortcut.2` | You said that last time. |
| 208 | 116:49 | 116:49 | 3 | J | chat | `shortcut.3` | It was short. It just went somewhere else. |
| 209 | 117:02 | 117:02 | 13 | W | radio | `anvil_base4` | There is water in the canal. Cinder Gate is thirsty. |
| 210 | 117:03 | 117:09 | 7 | J | guide | `anvil_base4` | Level 4 for Cinder Gate. Upgrades tab. |
| 211 | 117:50 | 117:50 | 41 | N | event | `hiccup.13` | (robot) has the hiccups. Walk over and press (E). |
| 212 | 120:00 | 120:00 | 130 | N | chapter end | `done.canal` | The canal is full, and the barges can move. |
| 213 | 120:02 | 120:07 | 7 | W | chapter | `chapter.brick_and_rail` | Anvil's people lived along this line. The bricks came from here too. |
| 214 | 120:03 | 120:14 | 7 | J | flight | `hub_fly_10` | Kiln Street. Look for three round kilns. |
| 215 | 121:08 | 121:08 | 54 | J | yard | `hub_wake_10.bin` | Ovens shaped like bottles! I like this street. Trash bin first. |
| 216 | 121:27 | 121:27 | 19 | J | yard | `hub_wake_10.spot` | Let's clear a spot for our crew at Kiln Street. |
| 217 | 121:58 | 121:58 | 31 | J | yard | `hub_wake_10.bench` | I've marked a spot for the Workbench. |
| 218 | 122:16 | 122:16 | 18 | J | yard | `hub_wake_10.bot_bay` | I've marked a spot for the Bot Bay. |
| 219 | 123:01 | 123:01 | 45 | J | yard | `hub_wake_10.clear` | Clear the hexes round the Bottle Kilns. Watch out for cups without handles. |
| 220 | 125:01 | 125:01 | 120 | N | event | `hiccup.14` | (robot) has the hiccups. Walk over and press (E). |
| 221 | 125:20 | 125:20 | 19 | J | yard | `hub_wake_10.outpost` | This outpost needs repairs. Follow me! |
| 222 | 127:19 | 127:19 | 119 | N | job | `hub_wake_10.bricks` | Seven neat stacks. The potters could start again tomorrow. |
| 223 | 127:37 | 127:37 | 18 | J | yard | `hub_wake_10.wake` | The Bottle Kilns are ready, and the bricks are stacked. Let's warm them up. |
| 224 | 128:06 | 128:06 | 29 | N | wake | `hub_wake_10` | All three kilns at Kiln Street are warm again. |
| 225 | 128:13 | 128:13 | 7 | J | wake aside | `kiln_street.1` | Lumi, do you remember how cold we were on Rime? |
| 226 | 128:09 | 128:18 | 5 | J | flight | `hub_fly_11` | Switchback Yard. The track zigzags up the bank. |
| 227 | 129:08 | 129:08 | 50 | J | yard | `hub_wake_11.bin` | There are wagons parked on that hill. Let's build the trash bin to one side. |
| 228 | 129:27 | 129:27 | 19 | J | yard | `hub_wake_11.spot` | Let's clear a spot for our crew at Switchback Yard. |
| 229 | 129:43 | 129:43 | 16 | J | chat | `heavy_and_fizzy.1` | What does a full chest feel like? |
| 230 | 129:47 | 129:47 | 4 | L | chat | `heavy_and_fizzy.2` | Heavy. And a bit fizzy. |
| 231 | 129:50 | 129:50 | 3 | J | chat | `heavy_and_fizzy.3` | That's the batteries. |
| 232 | 129:58 | 129:58 | 8 | J | yard | `hub_wake_11.bench` | I've marked a spot for the Workbench. |
| 233 | 130:16 | 130:16 | 18 | J | yard | `hub_wake_11.bot_bay` | I've marked a spot for the Bot Bay. |
| 234 | 131:01 | 131:01 | 45 | J | yard | `hub_wake_11.clear` | Clear the hexes round the Signal Box. It needs a good view of that hill. |
| 235 | 132:12 | 132:12 | 71 | N | event | `hiccup.15` | (robot) has the hiccups. Walk over and press (E). |
| 236 | 135:25 | 135:25 | 193 | N | job | `hub_wake_11.points` | The points are set. Now the wagons need a signal. |
| 237 | 135:43 | 135:43 | 18 | J | yard | `hub_wake_11.wake` | That was the last lever, so let's wake the Signal Box. Then we get off the track. |
| 238 | 136:12 | 136:12 | 29 | N | wake | `hub_wake_11` | An iron ball rolls down the tracks at Switchback Yard. |
| 239 | 136:14 | 136:19 | 7 | W | radio | `anvil_crew14` | The crews are spread thin, Lumi. We need more hands. |
| 240 | 136:19 | 136:25 | 6 | J | wake aside | `switchback_yard.1` | I nearly cheered when it hit the bell. |
| 241 | 136:15 | 136:30 | 5 | J | guide | `anvil_crew14` | Fourteen robots. Build some at each Bot Bay. |
| 242 | 139:03 | 139:03 | 153 | J | flight | `hub_fly_12` | Roundhouse End is the end of the line. |
| 243 | 140:08 | 140:08 | 65 | J | yard | `hub_wake_12.bin` | Eight beds for eight engines, and nobody tidied up. Trash bin first. |
| 244 | 140:27 | 140:27 | 19 | J | yard | `hub_wake_12.spot` | Let's clear a spot for our crew at Roundhouse End. |
| 245 | 140:43 | 140:43 | 16 | N | event | `hiccup.16` | (robot) has the hiccups. Walk over and press (E). |
| 246 | 140:58 | 140:58 | 15 | J | yard | `hub_wake_12.bench` | I've marked a spot for the Workbench. |
| 247 | 141:16 | 141:16 | 18 | J | yard | `hub_wake_12.bot_bay` | I've marked a spot for the Bot Bay. |
| 248 | 141:32 | 141:32 | 16 | J | chat | `soup.1` | That microwave still has someone's soup in it. |
| 249 | 141:36 | 141:36 | 4 | L | chat | `soup.2` | Is it still good? |
| 250 | 141:39 | 141:39 | 3 | J | chat | `soup.3` | It waved at me. |
| 251 | 142:01 | 142:01 | 22 | J | yard | `hub_wake_12.clear` | Clear the hexes round the Roundhouse. An engine needs plenty of room to turn. |
| 252 | 144:53 | 144:53 | 172 | J | yard | `hub_wake_12.outpost` | This outpost needs repairs. Follow me! |
| 253 | 147:13 | 147:13 | 140 | N | job | `hub_wake_12.wheels` | Not one squeak left. Now they need their turntable. |
| 254 | 147:31 | 147:31 | 18 | J | yard | `hub_wake_12.wake` | The wheels are oiled. Let's wake the Roundhouse and give everyone a turn. |
| 255 | 148:00 | 148:00 | 29 | N | wake | `hub_wake_12` | The turntable at Roundhouse End swings the engine round. |
| 256 | 148:02 | 148:07 | 7 | W | chapter | `chapter.engine_nine` | Eight engines in the book, and tracks from a ninth. |
| 257 | 148:02 | 148:13 | 6 | W | radio | `anvil_nine_wake` | The rail office lists eight engines. Those fresh wheel tracks belong to a ninth. |
| 258 | 148:23 | 148:32 | 19 | W | scene | `nine.doors` | There it is. Swept floor, oiled wheels. Somebody looked after this engine. |
| 259 | 148:00 | 148:40 | 8 | N | chapter end | `done.brick_and_rail` | The ore line is open from end to end. |
| 260 | 148:03 | 148:47 | 7 | J | guide | `anvil_nine_wake` | Doors, fuse, brake. Then climb into the cab. |
| 261 | 148:48 | 149:04 | 17 | W | scene | `nine.cab` | It starts at the first try. I have not said that about many things on Anvil. |
| 262 | 150:02 | 150:02 | 58 | W | radio | `anvil_nine_shunt` | Soil, water, saplings, glass. That is not a coal train, Lumi. |
| 263 | 150:03 | 150:09 | 7 | J | guide | `anvil_nine_shunt` | The board by the points shows the order. Take your time. |
| 264 | 150:15 | 150:15 | 6 | W | scene | `nine.yard` | The sidings are a puzzle, Lumi. One of them is empty. I would use it. |
| 265 | 151:44 | 151:44 | 89 | W | scene | `nine.made` | That's the whole list. Off you go, garden train. |
| 266 | 152:02 | 152:02 | 18 | W | radio | `anvil_nine_run1` | His timetable says Kiln Street, just after midnight. Every night. |
| 267 | 152:03 | 152:09 | 7 | J | guide | `anvil_nine_run1` | Hold forward and let the plough do the work. |
| 268 | 152:27 | 152:27 | 18 | W | scene | `nine.view_flues` | Look at that. Every light out there used to be a furnace. Now some of them are windows. |
| 269 | 152:57 | 152:57 | 30 | W | scene | `nine.signal` | Red. He stopped here every night, for nobody at all. Rules are rules. |
| 270 | 153:31 | 153:31 | 34 | W | scene | `nine.bell` | Did you hear that? Somebody hung a bell in that garden, just to answer him. |
| 271 | 153:53 | 153:53 | 22 | W | scene | `nine.kiln` | Three hundred pots, all fired and never collected. They were waiting for a train. |
| 272 | 154:02 | 154:03 | 10 | W | radio | `anvil_nine_pots` | Somebody ordered three hundred pots there and never said what for. |
| 273 | 154:03 | 154:10 | 7 | J | guide | `anvil_nine_pots` | Slowly, Lumi. One bay at a time under the loader. |
| 274 | 155:50 | 155:50 | 100 | W | scene | `nine.pots_done` | I would like to see what grows in those. |
| 275 | 156:02 | 156:02 | 12 | W | radio | `anvil_nine_water` | Dry gardens are no use to anyone. There is a water crane on the way. |
| 276 | 156:03 | 156:09 | 7 | J | guide | `anvil_nine_water` | The water crane is halfway. Roll up to it gently. |
| 277 | 156:17 | 156:22 | 13 | W | scene | `nine.view_red` | The dust is thinner here. I can almost see your wheels from up here, Lumi. |
| 278 | 156:54 | 156:54 | 32 | W | scene | `nine.crane` | The crane still has water. It has been running all this time, one drip a minute. |
| 279 | 157:52 | 157:52 | 58 | W | scene | `nine.tank_done` | Full. That is a lot of watering cans. |
| 280 | 158:02 | 158:02 | 10 | W | radio | `anvil_nine_run2` | The quarry next. That is where you found the first numbered pots. |
| 281 | 158:03 | 158:09 | 7 | J | guide | `anvil_nine_run2` | A heavy train takes a while to stop. Let go early. |
| 282 | 158:14 | 158:24 | 15 | W | scene | `nine.downhill` | A little downhill from here. Heavy trains take their time to stop, so give it some. |
| 283 | 158:42 | 158:42 | 18 | W | scene | `nine.garden_bell` | Another bell. There must be one in every garden along this line. |
| 284 | 159:06 | 159:06 | 24 | W | scene | `nine.siding` | Red again. There is a side track behind it. That will do for a coal wagon. |
| 285 | 159:30 | 159:30 | 24 | N | notice | `nine.stray` | The coal wagon is out of the way. |
| 286 | 159:54 | 159:54 | 24 | W | scene | `nine.quarry` | Five tracks, five gardens. He built himself a railway station for vegetables. |
| 287 | 160:02 | 160:02 | 8 | W | radio | `anvil_nine_deliver` | Five wagons and five gardens. Someone planned this very carefully. |
| 288 | 160:03 | 160:09 | 7 | J | guide | `anvil_nine_deliver` | Every wagon has a sign, and so has every garden. |
| 289 | 160:29 | 160:29 | 20 | W | scene | `nine.first_garden` | One home. The bed was ready. It was only waiting for the soil. |
| 290 | 162:50 | 162:50 | 141 | W | scene | `nine.last_garden` | That was the last one. It is very quiet down there now. Nice quiet. |
| 291 | 163:02 | 163:02 | 12 | W | radio | `anvil_nine_book` | He must have kept a book. He counts everything else. |
| 292 | 163:03 | 163:09 | 7 | J | guide | `anvil_nine_book` | There's a book on the seat in the cab. |
| 293 | 164:15 | 164:15 | 66 | W | film | `nine.close.1` | Look up, Lumi. The terraces. |
| 294 | 164:24 | 164:24 | 9 | W | film | `nine.close.2` | They must have waited for the train to come in. Now they are all putting their lights on. |
| 295 | 164:33 | 164:34 | 10 | W | film | `nine.close.3` | One line a night, for years. He never wrote down why. I think he didn't know it was kindness. |
| 296 | 164:42 | 164:44 | 10 | W | film | `nine.close.4` | Three hundred pots, and only five gardens here. There must be more. Let's find them. |
| 297 | 165:00 | 165:00 | 16 | N | chapter end | `done.engine_nine` | The garden train has made its last delivery. |
| 298 | 165:05 | 165:06 | 6 | N | event | `hiccup.17` | (robot) has the hiccups. Walk over and press (E). |
| 299 | 165:02 | 165:16 | 10 | W | chapter | `chapter.gardens` | He gave every pot a number. Let's see how many gardens he found. |
| 300 | 165:02 | 165:32 | 16 | W | radio | `anvil_cutters6` | The next bank is solid slag. Bring more Scrap Cutters, Lumi. |
| 301 | 165:03 | 165:39 | 7 | J | guide | `anvil_cutters6` | Six Scrap Cutters. Any Bot Bay can build them. |
| 302 | 165:54 | 165:54 | 15 | J | chat | `updates.1` | This laptop wants to install some updates. |
| 303 | 165:58 | 165:58 | 4 | L | chat | `updates.2` | How many? |
| 304 | 166:00 | 166:00 | 2 | J | chat | `updates.3` | All of them. |
| 305 | 167:03 | 167:03 | 63 | J | flight | `hub_fly_13` | Blackglass Cut. It shines from a long way off. |
| 306 | 168:08 | 168:08 | 65 | J | yard | `hub_wake_13.bin` | Look, there's a Lumi in the black glass. Now there are two of you! Trash bin first. |
| 307 | 168:27 | 168:27 | 19 | J | yard | `hub_wake_13.spot` | Let's clear a spot for our crew at Blackglass Cut. |
| 308 | 168:58 | 168:58 | 31 | J | yard | `hub_wake_13.bench` | I've marked a spot for the Workbench. |
| 309 | 169:16 | 169:16 | 18 | J | yard | `hub_wake_13.bot_bay` | I've marked a spot for the Bot Bay. |
| 310 | 170:01 | 170:01 | 45 | J | yard | `hub_wake_13.clear` | Clear the hexes round the Glass Face. It's sharp, so let the scoop do the work. |
| 311 | 172:16 | 172:16 | 135 | N | event | `hiccup.18` | (robot) has the hiccups. Walk over and press (E). |
| 312 | 174:13 | 174:13 | 117 | N | job | `hub_wake_13.pots` | Eight pots, all growing. Someone up there has written that down. |
| 313 | 174:31 | 174:31 | 18 | J | yard | `hub_wake_13.wake` | The pots have their water, so let's wake the Glass Face. Smile, it'll smile back. |
| 314 | 175:00 | 175:00 | 29 | N | wake | `hub_wake_13` | A streak of light crosses the glass at Blackglass Cut. |
| 315 | 175:07 | 175:07 | 7 | J | wake aside | `blackglass_cut.1` | I could follow that light with my eyes shut. |
| 316 | 175:03 | 175:12 | 5 | J | flight | `hub_fly_14` | Pipe Orchard. I want to see that fruit tree. |
| 317 | 176:08 | 176:08 | 56 | J | yard | `hub_wake_14.bin` | An orchard made of pipes. I don't think that fruit is ripe. Trash bin first. |
| 318 | 176:27 | 176:27 | 19 | J | yard | `hub_wake_14.spot` | Let's clear a spot for our crew at Pipe Orchard. |
| 319 | 176:58 | 176:58 | 31 | J | yard | `hub_wake_14.bench` | I've marked a spot for the Workbench. |
| 320 | 177:16 | 177:16 | 18 | J | yard | `hub_wake_14.bot_bay` | I've marked a spot for the Bot Bay. |
| 321 | 177:32 | 177:32 | 16 | L | chat | `gerald.1` | I have to stop giving the tyres names. |
| 322 | 177:36 | 177:36 | 4 | L | chat | `gerald.2` | Goodbye, Gerald. |
| 323 | 178:01 | 178:01 | 25 | J | yard | `hub_wake_14.clear` | Clear the hexes round the Manifold Tree. It's the biggest tree here, and it's iron. |
| 324 | 179:27 | 179:27 | 86 | N | event | `hiccup.19` | (robot) has the hiccups. Walk over and press (E). |
| 325 | 180:16 | 180:16 | 49 | J | yard | `hub_wake_14.outpost` | This outpost needs repairs. Follow me! |
| 326 | 182:13 | 182:13 | 117 | N | job | `hub_wake_14.orchard` | Nine fruit trees among the pipes. It's a real orchard now. |
| 327 | 182:31 | 182:31 | 18 | J | yard | `hub_wake_14.wake` | The young trees are in. Let's wake the Manifold Tree, so somebody waters them. |
| 328 | 183:00 | 183:00 | 29 | N | wake | `hub_wake_14` | A fine mist falls from the pipes at Pipe Orchard. |
| 329 | 183:02 | 183:07 | 7 | W | radio | `anvil_hex150` | The fruit tree has company, Lumi. There are gardens all along these pipes. |
| 330 | 183:07 | 183:14 | 7 | J | wake aside | `pipe_orchard.1` | I never saw a tree grow a rainbow before. |
| 331 | 183:03 | 183:19 | 5 | J | guide | `anvil_hex150` | A hundred and fifty hexes. The crews are well on their way. |
| 332 | 185:00 | 185:00 | 101 | N | chapter end | `done.gardens` | The gardens along the pipes have room to grow. |
| 333 | 185:02 | 185:07 | 7 | W | chapter | `chapter.tall_stack` | He is still counting, Lumi. Let's find a way to talk to that office. |
| 334 | 185:03 | 185:14 | 7 | J | flight | `hub_fly_15` | Twin Flues. Two chimneys and one broken bridge. |
| 335 | 186:08 | 186:08 | 54 | J | yard | `hub_wake_15.bin` | Two chimneys, and a gap where they held hands. Trash bin first. |
| 336 | 186:27 | 186:27 | 19 | J | yard | `hub_wake_15.spot` | Let's clear a spot for our crew at Twin Flues. |
| 337 | 186:38 | 186:38 | 11 | N | event | `hiccup.20` | (robot) has the hiccups. Walk over and press (E). |
| 338 | 186:58 | 186:58 | 20 | J | yard | `hub_wake_15.bench` | I've marked a spot for the Workbench. |
| 339 | 187:16 | 187:16 | 18 | J | yard | `hub_wake_15.bot_bay` | I've marked a spot for the Bot Bay. |
| 340 | 188:01 | 188:01 | 45 | J | yard | `hub_wake_15.clear` | Clear the hexes round the Flue Bridge. One chimney can't reach the other on its own. |
| 341 | 189:09 | 189:09 | 68 | L | chat | `football.1` | Someone kicked this and went home for dinner. |
| 342 | 189:13 | 189:13 | 4 | L | chat | `football.2` | It must be my turn by now. |
| 343 | 189:47 | 189:47 | 34 | J | yard | `hub_wake_15.outpost` | This outpost needs repairs. Follow me! |
| 344 | 191:25 | 191:25 | 98 | N | job | `hub_wake_15.beams` | That's every beam. The bridge can be whole again. |
| 345 | 191:43 | 191:43 | 18 | J | yard | `hub_wake_15.wake` | Let's wake the Flue Bridge. Those two chimneys have missed each other. |
| 346 | 192:12 | 192:12 | 29 | N | wake | `hub_wake_15` | Lights run along the bridge at Twin Flues. |
| 347 | 192:19 | 192:19 | 7 | J | wake aside | `twin_flues.1` | You take the low note, Lumi. I'll take the high one. |
| 348 | 192:15 | 192:25 | 6 | J | flight | `hub_fly_16` | Ribbon Mill. The steel there is as thin as paper. |
| 349 | 193:08 | 193:08 | 43 | J | yard | `hub_wake_16.bin` | Steel ribbon everywhere, like after a birthday. Trash bin first. |
| 350 | 193:27 | 193:27 | 19 | J | yard | `hub_wake_16.spot` | Let's clear a spot for our crew at Ribbon Mill. |
| 351 | 193:49 | 193:49 | 22 | N | event | `hiccup.21` | (robot) has the hiccups. Walk over and press (E). |
| 352 | 193:58 | 193:58 | 9 | J | yard | `hub_wake_16.bench` | I've marked a spot for the Workbench. |
| 353 | 194:16 | 194:16 | 18 | J | yard | `hub_wake_16.bot_bay` | I've marked a spot for the Bot Bay. |
| 354 | 195:01 | 195:01 | 45 | J | yard | `hub_wake_16.clear` | Clear the hexes round the Looping Tower. Don't pull the ribbon, please. |
| 355 | 198:19 | 198:19 | 198 | N | job | `hub_wake_16.stands` | Every stand has stopped. Listen to how quiet it is. |
| 356 | 198:37 | 198:37 | 18 | J | yard | `hub_wake_16.wake` | The Looping Tower is ready. One last ribbon, and then it can rest. |
| 357 | 199:06 | 199:06 | 29 | N | wake | `hub_wake_16` | A ribbon of steel unrolls at Ribbon Mill. |
| 358 | 199:13 | 199:13 | 7 | J | wake aside | `ribbon_mill.1` | I never knew steel could flutter like that. |
| 359 | 199:09 | 199:18 | 5 | J | flight | `hub_fly_17` | Tallstack. My light doesn't reach the top of it. |
| 360 | 200:08 | 200:08 | 50 | J | yard | `hub_wake_17.bin` | I think this chimney holds up the sky. Trash bin first, just in case. |
| 361 | 200:27 | 200:27 | 19 | J | yard | `hub_wake_17.spot` | Let's clear a spot for our crew at Tallstack. |
| 362 | 200:46 | 200:46 | 19 | J | chat | `best_before.1` | This says 'best before', and then it's rubbed off. |
| 363 | 200:50 | 200:50 | 4 | L | chat | `best_before.2` | Before what? |
| 364 | 200:52 | 200:52 | 2 | J | chat | `best_before.3` | Before us, I think. |
| 365 | 200:58 | 200:58 | 6 | J | yard | `hub_wake_17.bench` | I've marked a spot for the Workbench. |
| 366 | 201:00 | 201:04 | 6 | N | event | `hiccup.22` | (robot) has the hiccups. Walk over and press (E). |
| 367 | 201:16 | 201:16 | 12 | J | yard | `hub_wake_17.bot_bay` | I've marked a spot for the Bot Bay. |
| 368 | 202:01 | 202:01 | 45 | J | yard | `hub_wake_17.clear` | Clear the hexes round the Foundry Tower. We only do the bottom, it's very tall. |
| 369 | 206:13 | 206:13 | 252 | N | job | `hub_wake_17.logbooks` | All six logbooks have gone up. The counting robot has his numbers back. |
| 370 | 206:31 | 206:31 | 18 | J | yard | `hub_wake_17.wake` | The Foundry Tower is ready. After you, Lumi, I'm still looking up. |
| 371 | 207:00 | 207:00 | 29 | N | wake | `hub_wake_17` | Light climbs the tower at Tallstack. |
| 372 | 207:02 | 207:06 | 6 | W | radio | `anvil_tower3` | Your signal clears every chimney on Anvil now. I can hear the office, and somebody counting. |
| 373 | 207:07 | 207:16 | 10 | J | wake aside | `tallstack.1` | A letter! Do you think it's for us? |
| 374 | 207:03 | 207:21 | 5 | J | guide | `anvil_tower3` | One more level for the signal tower. Workbench, under Base. |
| 375 | 208:25 | 208:25 | 64 | N | event | `hiccup.23` | (robot) has the hiccups. Walk over and press (E). |
| 376 | 209:00 | 209:00 | 35 | W | signal | `signal_up.3` | Clear now. As if you were still up here in the dome. |
| 377 | 209:03 | 209:07 | 7 | J | flight | `hub_fly_18` | Lantern Court. Let's light it up. |
| 378 | 210:08 | 210:08 | 61 | J | yard | `hub_wake_18.bin` | Good place for a party. First the trash bin, then the lanterns. |
| 379 | 210:27 | 210:27 | 19 | J | yard | `hub_wake_18.spot` | Let's clear a spot for our crew at Lantern Court. |
| 380 | 210:58 | 210:58 | 31 | J | yard | `hub_wake_18.bench` | I've marked a spot for the Workbench. |
| 381 | 211:16 | 211:16 | 18 | J | yard | `hub_wake_18.bot_bay` | I've marked a spot for the Bot Bay. |
| 382 | 212:01 | 212:01 | 45 | J | yard | `hub_wake_18.clear` | Clear the hexes round the Great Lantern. My own lamp feels very small here. |
| 383 | 212:25 | 212:25 | 24 | J | chat | `message.1` | All these bottles, and not one message. |
| 384 | 212:29 | 212:29 | 4 | L | chat | `message.2` | This one has a spider in it. |
| 385 | 212:32 | 212:32 | 3 | J | chat | `message.3` | Did it write anything? |
| 386 | 213:40 | 213:40 | 68 | J | yard | `hub_wake_18.outpost` | This outpost needs repairs. Follow me! |
| 387 | 215:13 | 215:13 | 93 | N | job | `hub_wake_18.lanterns` | The whole court is lit. Now for the big one. |
| 388 | 215:31 | 215:31 | 18 | J | yard | `hub_wake_18.wake` | Let's light the Great Lantern. The small ones are looking up at it already. |
| 389 | 216:00 | 216:00 | 29 | N | wake | `hub_wake_18` | Paper lanterns drift above the roofs of Lantern Court. |
| 390 | 216:02 | 216:07 | 7 | W | chapter | `chapter.last_furnace` | I read the counting robot Edwin's letter. He asked to hear it twice. |
| 391 | 216:02 | 216:14 | 7 | W | radio | `anvil_base5` | The counting robot saw the lanterns. He stopped for a whole minute. |
| 392 | 216:00 | 216:32 | 18 | N | chapter end | `done.tall_stack` | WREN can talk to the head office now. |
| 393 | 216:07 | 216:39 | 7 | J | wake aside | `lantern_court.1` | I hope WREN can see these from up there. |
| 394 | 216:03 | 216:44 | 5 | J | guide | `anvil_base5` | Level 5. That's as big as Cinder Gate gets. |
| 395 | 216:56 | 216:56 | 12 | N | event | `hiccup.24` | (robot) has the hiccups. Walk over and press (E). |
| 396 | 218:03 | 218:03 | 67 | J | flight | `hub_fly_19` | The Pour. I can feel the heat from here. |
| 397 | 219:08 | 219:08 | 65 | J | yard | `hub_wake_19.bin` | This furnace never had a day off. We start with the trash bin. |
| 398 | 219:27 | 219:27 | 19 | J | yard | `hub_wake_19.spot` | Let's clear a spot for our crew at The Pour. |
| 399 | 219:58 | 219:58 | 31 | J | yard | `hub_wake_19.bench` | I've marked a spot for the Workbench. |
| 400 | 220:16 | 220:16 | 18 | J | yard | `hub_wake_19.bot_bay` | I've marked a spot for the Bot Bay. |
| 401 | 221:01 | 221:01 | 45 | J | yard | `hub_wake_19.clear` | Clear the hexes round the Lava Forge. If your feet get warm, keep moving. |
| 402 | 223:16 | 223:16 | 135 | J | yard | `hub_wake_19.outpost` | This outpost needs repairs. Follow me! |
| 403 | 224:07 | 224:07 | 51 | N | event | `hiccup.25` | (robot) has the hiccups. Walk over and press (E). |
| 404 | 224:56 | 224:56 | 49 | J | chat | `this_way_up.1` | The box says 'this way up'. |
| 405 | 224:59 | 224:59 | 3 | L | chat | `this_way_up.2` | It's upside down. |
| 406 | 225:02 | 225:02 | 3 | J | chat | `this_way_up.3` | Or we are. The box sounds very sure. |
| 407 | 225:13 | 225:13 | 11 | N | job | `hub_wake_19.gates` | The slag has stopped. Only the furnace itself is left. |
| 408 | 225:31 | 225:31 | 18 | J | yard | `hub_wake_19.wake` | The gates are shut, so let's wake the Lava Forge. Then it can slow down at last. |
| 409 | 226:00 | 226:00 | 29 | N | wake | `hub_wake_19` | Three stoves at The Pour let off steam. |
| 410 | 226:02 | 226:06 | 6 | W | radio | `anvil_count` | The furnace is low, and its power is ours. Give the counting robot more green to look at. |
| 411 | 226:07 | 226:16 | 10 | J | wake aside | `the_pour.1` | Look, Lumi. A few coals are still glowing. |
| 412 | 226:03 | 226:21 | 5 | J | guide | `anvil_count` | The counting robot is at his window. Wave, Lumi. |
| 413 | 229:00 | 229:00 | 159 | N | chapter end | `done.last_furnace` | The last furnace is low. The counting robot can rest. |
| 414 | 229:02 | 229:07 | 7 | W | chapter | `chapter.home_light` | Something from each of the five planets, for one light. |
| 415 | 229:02 | 229:13 | 6 | W | radio | `anvil_light_yard` | He can rest now. There is one more thing I would like to build, Lumi. A light the Cradle can steer by. |
| 416 | 229:03 | 229:33 | 20 | J | guide | `anvil_light_yard` | Three covers to pull off. The yard is right beside The Pour. |
| 417 | 230:45 | 230:45 | 72 | W | scene | `ring.open` | Somebody has greased these machines every spring, Lumi. I think I know who. |
| 418 | 231:02 | 231:02 | 17 | W | radio | `anvil_light_copper` | Five planets, five rings. Verdance sent copper from the old bridge in Bellford. |
| 419 | 231:03 | 231:10 | 8 | J | guide | `anvil_light_copper` | Crane first, then the furnace, then the ladle. |
| 420 | 233:40 | 233:40 | 150 | W | scene | `ring.copper.1` | Bellford has lit every lamp on the bridge. It is noon there, Lumi. |
| 421 | 233:40 | 233:47 | 7 | W | scene | `ring.copper.2` | They say you should see it anyway. |
| 422 | 234:02 | 234:02 | 15 | W | radio | `anvil_light_glass` | Ochre sent broken mirrors. OH-7 brought them to the pad himself, he says. |
| 423 | 234:03 | 234:13 | 11 | J | guide | `anvil_light_glass` | Glass likes it low and steady. |
| 424 | 236:40 | 236:40 | 147 | W | scene | `ring.glass.1` | That was OH-7's horn. Once to say thank you, and once because he likes the horn. |
| 425 | 237:02 | 237:02 | 22 | W | radio | `anvil_light_bronze` | This one is from Tidewell. It was a bell once. It can be heard again, in a way. |
| 426 | 237:03 | 237:10 | 8 | J | guide | `anvil_light_bronze` | Three of copper, one of tin. I'll count with you. |
| 427 | 239:40 | 239:40 | 150 | W | scene | `ring.bronze.1` | Tidewell is ringing the harbour bell. They kept one back, just for this. |
| 428 | 240:02 | 240:02 | 22 | W | radio | `anvil_light_cold` | Rime sent a length of cold pipe. Anvil took their heat for years. They sent it anyway. |
| 429 | 240:03 | 240:13 | 11 | J | guide | `anvil_light_cold` | Watch the colours. Cool the bright side first. |
| 430 | 242:40 | 242:40 | 147 | W | scene | `ring.cold.1` | Rime has no bell and no horn. They have put a lamp in every window instead. |
| 431 | 242:40 | 242:47 | 7 | W | scene | `ring.cold.2` | It looks warm down there. I never thought I would say that. |
| 432 | 243:02 | 243:02 | 15 | W | radio | `anvil_light_steel` | The last ring is Anvil's own. The furnace that never went out can do some good. |
| 433 | 243:03 | 243:13 | 11 | J | guide | `anvil_light_steel` | The big one. Follow the mould round. |
| 434 | 245:10 | 245:10 | 117 | W | scene | `ring.steel.1` | The window in the head office has gone dark, and nobody is counting. |
| 435 | 245:10 | 245:17 | 7 | W | scene | `ring.steel.2` | It's all right. He has only gone outside to look. |
| 436 | 245:32 | 245:32 | 15 | W | radio | `anvil_light_on` | Five rings on one mast. All it needs is a lamp. |
| 437 | 245:33 | 245:43 | 11 | J | guide | `anvil_light_on` | The lamp goes on top. The switch is at the foot of the mast. |
| 438 | 246:18 | 246:18 | 35 | W | film | `light.rings` | One from each of them. |
| 439 | 246:27 | 246:27 | 9 | W | film | `light.white` | Five colours, and together they come out white. |
| 440 | 246:36 | 246:36 | 9 | W | film | `light.far` | I can see it from the Cradle, Lumi. I don't even need the good telescope. |
| 441 | 246:45 | 246:45 | 9 | W | film | `light.end` | Leave it on, please. |
| 442 | 247:00 | 247:00 | 15 | N | chapter end | `done.home_light` | The Cradle has a light to steer by. |
| 443 | 247:02 | 247:08 | 8 | W | chapter | `chapter.open_door` | The counting robot is still outside, Lumi. He has left the door open. |

</details>

## How the estimate was built

The reference is `3040868762cc25c7c76b423076f6b2db4a16adf0`. English, standard subtitle hold, companion chats on, uninterrupted main route, repaired Juno, no reloads, no manual replays or calls for help. The player reads mandatory finds and completes the story puzzles successfully. A bill can be met when advice is sampled, the plot does not outrun its speaker except where noted, and quick hires use the visible card. These are choices for the trace. Wealth, existing research, thresholds reached early, puzzle time and route detours can change all of them.

1. Expand the 355 story objectives with `story/planet_steps.gd:130–148,217–256`, using the main entries in hub order, a bigger rocket before bases 4 and 6, then the flight and wake. Verdance continues into the visible part of `data/goals.json` through `home_land_1`. A hub number includes home. A site number belongs to the local file and can differ. Follow `data/objectives.json`, `data/chapters.json`, `data/planets.json` and the later planets’ `route.json`, `story.json`, `chapters.json`, `planet.json` and `base_lines.json`. The table at each world records the estimated start of each route segment, even when no line starts there.
2. Use the published anchors below. Allocate the intervals between them to travel, earning, jobs and scenes in route order. These allocations are assumptions. A normal new card gets about two seconds after the previous job, including `NEXT_DELAY_S` of 1.5. WREN gets the chapter before the step. With a companion he keeps radio scenes, the coast, the pad and the tower upgrade. A passed step, locked wait flag or already-satisfied task can drop a queued line. The first chapter is a card before the tower. Later worlds wait for the tower before releasing the welcome. No replay of the Verdance repair briefing. See `story/objectives.gd:3648–3734,3839–3885`, `story/wren.gd:230–253,341–384`, `systems/cradle_mode.gd:815` and `systems/homeward_director.gd:744–783`.
3. Juno rechecks every 0.35 s, needs a stable second and waits 11 s after a line. Estimate 12 s between guide starts. He checks for a free bar, pending WREN, screens, tutorial, paid orders, current funds and repeated topics. A matching compact or expanded card title can silence him. He has no general fallback to the planet’s step lines. The special Mk III instruction uses the generic prefix reason on later planets. See `systems/glim/glim_guide.gd:17–92,158–286,371–405,565–727,766–873`. Old local `juno` values on a radio step are opportunities for overlap even when differently worded.
4. Follow `planet/sites/hub_plan.gd:171–203` for bin, early clearance, build, robot, remaining clearance, any job and wake. Allow a short arrival title, a bin at +8 s, a clearance at about +27 s, builds about 18 s apart, 27 s for the hire and 29 s between the final guide and wake. Counts assume no separate hire or puzzle tip repeats the current title. Keep one named job completion where configured. `planet/sites/hub_purpose.gd:423–440` combines the wake line and first benefit. `data/wakes/<world>.json` supplies later-world lines and asides. Verdance uses the fallback. A wake aside needs the same site and quiet after the effect, with a 1.5 s floor and a 40 s timeout in `planet/sites/wake/wake_moment.gd:35–36,260–262,293–300`. Approximate its window from +7 to +46 s or boarding, whichever comes first.
5. Use `ui/subtitles.gd:215–276,316–348,466–513,752–773,1029–1083`. Approximate the English reading time per chunk by max(2.5, 1.2 + 0.055 × characters) plus 0.6 s fade and 0.45 s gap. Break at sentences or words near 80 characters. Allow 2 s gaps around notices, another 0.6 s on WREN’s own queue, and round the next free slot up to a second. Estimate the next ready film cue, WREN line, notice, guide or chat in that order on a tie. Three ordinary starts fit a rolling 32 s window, with 20 s between hints. A genuine warning can take an extra slot. Film cues on the low HUD can bypass the wait, and their voiced starts can still affect the next window. The separate Cradle transmission bypasses the count. Keep films and letters clear of ordinary chat. Film offsets outside the opening are estimated from the scenes. The CD sleeve and keepsake letters are counted as visual starts and allowed 7 and 8 s. A letter can take as long as the reader wants.
6. The timing model approximates frame-level behaviour. The ledger lists the assumed trigger and the estimated start after waiting. For chat it gives the selected quiet opening. Travel, user-selected reading speed, split points, merged notices, queue limits, an unavailable marker, changing objectives, modal screens, races and the held-toast queue can move or remove starts. `ui/subtitles.gd:47–56,138–145,192–212,750–763` has separate queue caps, stale times and a 30 s guide escape under continuous notices. `reward`, `achievement`, `level` and `low` are cut. A paid item or a visible change often has no toast. A wake or survey receipt can be on the card already. Chapter ends can share the goal receipt. See `story/objectives.gd:2103–2197,2215–2228`.
7. Ordinary chat uses `data/banter.json` and `story/banter.gd:89–106,126–187,210–264,340–444`. Carry the clock and seen list across worlds. Start no earlier than 600 s and four quiet seconds, use the 690 s midpoint of 480–900 after the last beat, allow a 360 s reaction and a 90 s hold after an aside. Choose a valid first chat and take Verdance-specific ones early, then file order among unseen common entries, with the listed material, time, music, idle or action condition assumed true at that opening. Reactions use selected recent hires, repairs or landings. Allow each beat max(1.9, 1.2 + 0.055 × characters) rounded up. Wait for a gap that fits the whole exchange. The game can interrupt one and retry. The deck can turn over after all ordinary chats. A different random pick will move the busy minutes.
8. For a reproducible high-alert case, assume five robots and an eligible land robot from roughly minutes 25, 22, 21, 23 and 21 in planet order. Assume no four planted beds or wildlife photo lesson. Start a hiccup when a candidate is available, resolve it in 45 s and wait another 360 s. Allow 40 s retries away from crews or around a landing, wake, mark or scene. No small talk while it is active. Real rules in `data/events.json` and `systems/events.gd:74–125,220–279,365–411,958–985,1018–1031` need two hexes, then 210 s initially, 240–480 s between events and an eligible non-water robot 12–120 m away. It can recover on departure. A passing shower has no spoken announcement. A wildlife visit needs a taught camera and a level-four hex. Supply drop is disabled. WREN mutes event chatter. The alert scenario tests a plausible source of interruptions. The rate is unmeasured.

## What can change the count

**Integration boundary.** In the 08:03 direction retained in the 08:17 orders, the extra #478 directions move to `ways`. Those are for requests or lost players. They add **zero** routine lines here. The old `juno` field still speaks by itself. Rime’s original rocket wording retains the base names. This revision has no `ways` reader, so all actual pair IDs below describe the pinned source. Claude has the Verdance `hex20` follow-up. The matching line is WREN’s radio step plus Juno’s ordinary non-planet fallback. No dialogue edits accompany this count.

* **Films and handback.** The 08:03 note reports #489 still under revision. There is no assumed eight-second post-film promise here. Check the first two actual starts when the bar returns, especially alongside a held story notice. See `story/intro.gd:414–442,482–503` with `data/intro_shots.json`, `story/first_seed.gd:14–20,267–269,314–316`, `story/cine.gd:170–180` and the named planet scripts below.
* **Choice and timing.** No extra lines for a manual objective read, Juno button, map directions, bench browsing, optional speech, TV, galleries, photo prompts, controller changes, races, unplayed side trips, decorative job prompts or static signs. Each bubble is a message, but a permanent HUD label, timer, achievement counter or sound alone is not. Emergency warnings, unpaid bills, early or already-owned upgrades, crew backlogs, optional finds and timeouts have no fixed minute without a player trace. The exact variation is unknown.
* **Cards and finds.** `planet/cd_finds.gd:240–256,304–336,491–496` and `data/songs.json` gate the starter after 270 play seconds and a suitable scoop. Its card can clash with a bubble before G75. Without that CD the later disc step passes silently in `story/planet_steps.gd:30–40`. Other tracks use a variable title and artist. `story/treasures.gd:518–557,569–592` adds the collection receipt, optional aside when authored and one set letter. `story/crew_finds.gd:15–22,63–76,103–145` waits 40 s, spaces finds by 150 s and allows two outstanding flags. `systems/museum_guide.gd:71–113` can name the previous museum after six calm seconds at home. The model keeps that early reminder. G76 proposes a longer wait. The optional local pair needs an unlocked, unbuilt museum, and affordability on Anvil. No return to that bench with the full reserve is assumed.
* **Marks.** `systems/marks/clean_marks.gd:18–37,191–205,333–355,411–453` separates an off-site call from the close-up. Wait 25 s to settle, 90 s between moments and 240 s between calls, then about 1.2 s for the line with up to 20 s of waiting. It needs a free, grounded player and the right position, normally within 90 m. Several thresholds in one jump keep the highest. Calls below select remote positions. Tidewell crosses 2, 4, 6, 10, 15, 20, 25 and 30% near minutes 36, 75, 105, 139, 173, 196, 212 and 238. Rime crosses 1, 4 and 10% near 41, 122 and 183. Only the first three Tidewell sights are approached in this scenario. Other close-ups remain pending. The pinned base has those two marks files. Extra worlds or later additions need a fresh pass.
* **Late radio.** G71 is separate. Assume zero extra lines on this first visit. On a return, test a live 50.9% to 51% crossing after the story with a free bar, then the same crossing with WREN blocked. Record one new start only when speech really begins. A jump to 80%, an old save at 60%, a reload, travel, films, races and 100% should create no catch-up burst. The existing half response, Codex notice and Anvil’s home meter can all be close to that first new threshold. Count those before adding the newest eligible line. No new #487 or later chat pack is mixed in.
* **After the story.** `systems/homeward_director.gd:343–387,660–720` and `systems/story_arc.gd:315–365` control existing half, slower-crew, exit and restoration paths. No 100% film, return-to-Verdance transmission or final credits are part of a first visit. A later return should use a separate clock. Do not use an extrapolated completion time as an observed message time.

### Favour calls on later builds

No post-story note was opened in the pinned first visits. The following are explicit **additional scenarios** from the favour submissions identified by the lead for the next build. Each clock starts when the story gate opens. A finished job’s thanks requires a player and has no automatic completion minute.

| World and code | First possible interruption | Subsequent interruption and cut |
|---|---|---|
| Verdance and Ochre | No automatic crew-note pack from these three submissions. | Optional jobs require the player to take them. Keep the ordinary route separate. |
| Tidewell #485 · `planet/planets/tidewell/fun_favours.gd` and `fun_favours.json` | At +1:40 or later with 9 s settled and room for WREN, one island request then the orange-pennant direction. The current island goes first. | Bottles, crab, seamark, sign, pipe, lantern, terns and phone. One open request. Next clock 480 s after a finish, or after an untouched request times out away from its island at 1,500 s. Keep the request and put the second direction on the marker. |
| Rime #481 · `planet/planets/rime/fun/favours.gd` | A red-pennant hint after 3 s at a ready note, otherwise a direction after 6 s when an eligible crew exists. It can land in the departure minute. | Brood, lamps, beans, crates, supper and vanes. Completion permits the next direction. Wait through the departure radio before naming a second place. |
| Anvil #491 · `planet/planets/anvil/fun/favours.gd` | A striped-flag call after at least 75 s and a 12 s settled stay, subject to a free channel and an awake crew. | Sites 4, 6, 8, 9, 11 and 14, one call per untouched job. Earliest intervals are 360 s. Site 8 is optional. Preserve the first invitation and defer the others while travelling. |

## Spot-check in a playable build

Log world-relative play seconds, final displayed text, speaker, source key, live step and first chunk at the actual subtitle start in `ui/subtitles.gd:1071–1082`. Include bubble starts in `story/banter.gd:363–385` and separate card or letter openings. Compare a default run with a quiet run with companion chats off. Record attempts that expire without a start, especially after a film, through the first 45 s at a base, and at a chapter transition. Rebuild these bins from the starts before changing cooldowns.
