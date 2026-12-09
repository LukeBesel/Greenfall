# The first hour's words, before and after (track G10, stage 1, 8 Dec 2026)

Every string a player reads on Verdance in the first hour, in the order they meet it, read from
`--autoplay --clarity-log` (70 game minutes), the walks and `locale/greenfall.pot`. What was marked,
and what it says now. The full list of rewrites is `docs/qa/words/stage1.txt` (it is the table
`tools/reword.py` applied).

Marks: **2** = one thing had two names · **T** = said twice · **C** = cute · **P** = padded ·
**V** = vague · **S** = says what the screen already shows · **G** = sounds generated.

Who changes it: rows marked *(G1)* are goal data (`data/objectives.json` and friends): the rewrite
was sent to the goals track through the main session and is not in this branch.

## One name per thing

| Thing | Names found (strings) | Now |
|---|---|---|
| What Lumi picks up | junk (68), trash (35), rubbish, scrap, debris | **trash** |
| The place with the workbench | base (111), station (16), hub (16) | **base** ("outpost" stays: the small scale posts) |
| What flies between bases | rocket (62), shuttle (9) | **rocket** (the yard build is named Rocket) |
| What carries WREN's voice | signal tower (11), relay (9) | **signal tower**; its reading is "Signal 25%" |
| Where things are built | workbench (41), bench (16) | **workbench** |
| The machines Lumi builds | robot (174), bot (34), helper (11), fleet | **robot**; a base's robots are its **crew**; Bot Bay keeps its name |
| The planet view (M) | map (13), globe, survey (10) | **map** |
| Taking trash | scoop, pick up, grab, salvage, recover | verb **pick up**; "scoop" is the tool (Scoop Size, Scoop Reach) |
| The press in Lumi's chest | Baler, Compactor (two upgrades) | **Baler**; upgrades Bale Pressure, Auto Bale |
| Lumi's storage | chest (20), compartment (4), hopper | **chest** (robots' "hopper" texts: next stage) |
| A found part | "Salvaged: X", "Recovered: X" | **"Found: X"** |

Still open (next stages, or G1's files): "junk" in achievements, requests and research text;
"station" in `data/story_reasons.json`; "relay" in the Requests unlock line; "hub" in research text;
"sell" stays the everyday word for a bale on the scale (docs/STORY_VERDANCE.md).

## WREN's voice

Before: three voices. A broken-radio stammer ("...another... voice? No."), a mascot with running
jokes about herself ("I counted. Twice.", "Don't tell the ark, it gets competitive", "One button."),
and a plain guide. Now one: the ark's mind, three hundred years awake, tired and kind. She speaks to
Lumi in short whole sentences, says what she sees from up there and what it means to her, never
jokes about herself, never reads the card aloud. Her weak signal is shown by the subtitle's glitch
and the "Signal 25%" reading, not by dots in the text.

## In play order

| Min | Where | Before | After | Mark |
|---|---|---|---|---|
| 0 | Film (story/intro.gd) | "Still no green down there, Lumi." … "Lumi— I will find you— I will find—" | unchanged: rewritten on the owner's word on 20 Nov, already one voice | |
| 0 | WREN, last message *(G1)* | "Fix the old workbench. Pick up trash, find parts, and build a signal tower so we can talk ag—" | unchanged | |
| 0 | Checklist | "Fix the Settlers' old bench: press E" | "Fix the Settlers' old workbench: press E" | 2 |
| 0 | Checklist | "Pick up trash: hold LMB" | unchanged | |
| 0 | Checklist | "Bring your chest to the trash bin" | "Empty your chest into the trash bin" | V (the chest is part of Lumi) |
| 0 | Checklist *(shared with G1's goal)* | "Buy an upgrade at the bench" | "Buy an upgrade at the workbench" *(sent)* | 2 |
| 0 | Hint | "Your chest is empty. Scoop some trash first." | "Your chest is empty. Pick up some trash first." | 2 |
| 0.7 | Toast | "A part is buried nearby! Walk toward it until it beeps, then dig it up." | "A robot part is buried nearby. Walk toward it. When it beeps, dig." | P |
| 0.7 | Reward line | "Salvaged: Rusty Battery Cell" / "Recovered: Rusty Hopper Liner" | "Found: …" for both | 2 |
| 0.7 | Card *(G1)* | "Buy a bigger chest · Workbench: Chest Size. Fewer trips to the bin." + WREN "A bigger chest means fewer trips. The bench can fit one." | card unchanged; her line dropped *(sent)* | T |
| 0.8 | Upgrade | Scoop Size: "Lock onto one more piece per scoop pulse." | "Pick up one more piece at a time." | G |
| 0.8 | Upgrade | Scoop Width: "Longer arms, wider sweeps." | "A wider sweep." | P |
| 0.8 | Upgrade | Tread Speed: "Oiled treads. Still squeaky." | "Lumi rolls faster." | C |
| 0.8 | Upgrade | Scoop Speed: "Faster arms. Clinkier clinks." | "Pick up trash faster." | C |
| 0.8 | Upgrade | Laser Reach: "Longer focusing lenses: grab junk from further away." | Scoop Reach: "Pick up trash from further away." | 2 G |
| 0.8 | Upgrade | Lift Strength: "Stronger lift beams. Level 1: medium junk (jerrycans, crates). Level 2: large junk (tyres, TVs, fridges)." | "Lift heavier trash. Level 1: cans and crates. Level 2: tyres, TVs and fridges." | 2 P |
| 0.8 | Upgrade | Carry Stack: "Balance one more bale on your back." | "Carry one more bale." | P |
| 0.8 | Upgrade | Compactor Pressure: "Squish harder. Denser bales are worth more." | Bale Pressure: "Press harder. A denser bale makes more cubes." | 2 C |
| 0.8 | Upgrade | Auto Compactor: "Presses a bale by itself when full. Perfect bales you press yourself still pay more." | Auto Bale: "Presses a bale by itself when the chest is full. A perfect bale pressed by hand still makes more cubes." | 2 |
| 0.8 | Upgrade | Magnet Arm: "A few loose pieces nearby drift toward you while scooping. Never heavy ones, never from inside a heap." | "While you pick up trash, a few loose pieces nearby drift to you. Never heavy ones." | P |
| 0.8 | Upgrade | Detector Coil: "A bigger search coil. Picks up buried parts from further away." | "Finds buried parts from further away." | P |
| 0.8 | Upgrade | Signal Finder: "Tunes the detector to strong pings: rare part signals show as a violet beam." | "Rare buried parts show a violet beam." | G |
| 0.8 | Upgrade | Hover Jets: "Little jets under the treads. Lumi floats over lakes instead of stopping at the shore." | "Jets under the treads. Lumi floats across lakes." | P |
| 0.8 | Cubes | "Clean building blocks. The bin's recycler makes them from trash and bales. Everything is built from cubes, and bigger machines need many more. Pays for upgrades, robots, base levels, research, rockets and decorations." | "Clean building blocks. The bin makes them from trash and bales. Everything is built from cubes. Bigger machines need many more." | P S |
| 0.8 | Parts | "Robot parts and building stock salvaged from junk, dug up with the detector, or made by the recycler. Pays for robots and their Mk tiers, base levels, stations, Locker styles, rocket stages and outpost repairs." | "Old machine parts. Found in trash, dug out of the ground, or made by the recycler. Robots and bigger builds need them." | 2 P S |
| 1.7 | Card *(G1)* | "Save up for the Baler · A tight bale wastes nothing, so it makes more cubes." + WREN, the same sentence | card unchanged; her line dropped *(sent)* | T |
| 3.7 | Upgrade | Baler: "Fit the bale press in your chest. A tight bale recycles with nothing wasted: far more cubes than loose trash." | "A press inside your chest. A tight bale wastes nothing, so it makes far more cubes than loose trash." | P |
| 3.7 | Toast | "Baler in! Fill your chest, then press [RMB] for a bale." | "Baler fitted. Fill your chest, then press [RMB] to make a bale." | C |
| 3.9 | Card hint | "Carry your bale to the scale by the bin." / "Your chest is full. Press [RMB] to make a bale." / "Your chest is full. Bring it to the bin." | unchanged | |
| 3.9 | Card hint | "Too heavy. Upgrade Lift at the bench." | "Too heavy. Buy Lift Strength at the workbench." | 2 V (no upgrade is called "Lift") |
| 4.4 | Toast | "Relay signal 25%. WREN can reach you." | "Signal 25%. WREN can reach you." | 2 |
| 4.4 | WREN | "...there you are. The signal's thin, but it's ours. Hello again, Lumi." / "...Lumi? ...It's WREN. Your tower's carrying me. Barely. Keep it standing." | "Lumi. There you are." / "Lumi. I hear you. Thin, but I hear you." | P G |
| 4.5 | WREN *(G1)* | "I run the Cradle, our big ship. I never stopped listening for you." | "It's WREN, up on the Cradle. I never stopped listening for you." *(sent)* | S (the film showed who she is) |
| 4.8 | WREN *(G1)* | "Plants make green light. It fills your Bloom Core, and it shows the Cradle the way home." | "Clean the ground and it turns green by itself. Green charges your Bloom Core, and it shows the Cradle where to land." *(sent; planting is going)* | |
| 4.9 | WREN *(G1)* | "Lumi... something's still holding on to your pod. Small. Lantern-shaped. Patch him up at the bench." | "Something is still holding on to your pod, Lumi. Small, with a lamp. Repair him at the workbench." *(sent)* | 2 |
| 4.9 | Build | Repair Glim: "The little lantern bot who held on to your pod all the way down. Patch him up and he'll follow you and light the way." | "The small lantern robot that held on to your pod. Repaired, he follows you and lights the way." | 2 C |
| 5.4 | Toast | "Hex clean! Green can grow here now." | "Hex clean. Green can grow here now." | |
| 5.4 | Toast | "Press M to see how much of the planet is clean" | unchanged | |
| 5.6 | WREN | "Glim! He held on to your pod the whole way down, just to stay with you. Welcome back, little light." | "That's Glim. He held on to your pod the whole way down." | C T (the card had just said what he does) |
| 5.6 | Toast | "Lumi can't swim. Hover Jets at the workbench let him float over lakes." | unchanged | |
| 5.7 | Toast | "Tap F: Glim scans your hex for junk you missed. Hold F for his upgrades." | "Tap F: Glim shows the trash you missed. Hold F: his upgrades." | 2 |
| 5.7 | Glim's scan | "All clear here!" | "Nothing left here." | C |
| 5.7 | Glim panel | "lantern bot"; Lantern: "A brighter, wider lantern for night shifts."; Hex Scanner: "Pings the junk left in your hex…"; Auto-Scan: "Glim pings on his own every few seconds."; Tidy Tug: "A gentle tractor tug: tiny pieces scoot toward Lumi." | "lantern robot"; "A brighter, wider light at night."; "Shows the trash left in your hex…"; "Glim scans by himself every few seconds."; "Small pieces slide toward Lumi." | 2 C G |
| 5.8 | WREN *(G1)* | "Build a Bot Bay, Lumi. You shouldn't do this alone." | unchanged: the best line of the hour | |
| 7.7 | Build | Bot Bay: "A robot workshop of its own in the yard. Walk up to it to build robots." | "A robot workshop in the yard. Walk up to it to build robots." | P |
| 7.7 | WREN *(G1)* | "The Bot Bay hums! Walk up to it and build a helper." | "The Bot Bay has power. Go and build your first robot." *(sent)* | 2 C |
| 9.3 | Robot | Scoopie: "Small cleaner. Picks junk in its hex and leaves bales behind." | "A small cleaner. It picks up the trash in a hex and leaves bales." | 2 |
| 9.3 | Toast | "Scoopie Sprocket-72 assembled. It looks around, then gets to work." | "Scoopie Sprocket-72 is built. It starts cleaning." | P |
| 9.3 | WREN (once) | "...another... voice? No. It doesn't talk. It just hums." / "...you made a friend. It's very small." | "One of the old cleaners, working again. I had stopped hoping to see that." / "A robot at work down there. The first in three hundred years." | C G |
| 9.4 | Robot's line | "Hello! Looking around." | "Just built. Looking around." | C |
| 12.1 | Toast | "Your robot cleaned a hex! It counts: 3 / 3" | "Your robot cleaned a hex: 3 / 3" | P |
| 12–15 | First seed scene | "Wait. Hold it up to the light." … "That somebody is you, Lumi. Small. Stubborn. Perfect." | not touched: the goals track removes planting | |
| 13.5 | Robot | Haul Bug: "Fork cart. Carries loose bales to the scale." | "A fork cart. It carries bales to the scale." | |
| 13.5 | WREN *(G1)* | "A Haul Bug carries bales for you. Build one at the Bot Bay." and, three minutes later, "Your Scoopie's bales are piling up, Lumi. I found plans for a Haul Bug: it carries bales to the scale. Build one at the Bot Bay!" | "Your robots' bales are piling up. A Haul Bug will carry them to the scale." / "Bales are piling up, Lumi. I found plans for a Haul Bug." *(sent)* | T |
| 14.1 | Toast | "Salvage Surge! A glowing hex south of you: 3x cubes." | "Salvage Surge. A glowing hex south of you: 3x cubes." | |
| 16.1 | Toast | "The surge faded. Next time!" / "The surge faded. You grabbed 119 pieces at triple value; they pay out when you bale." | "The surge faded." / "The surge faded. You picked up 119 pieces at 3x. They pay when you make a bale." | C 2 |
| 18.1 | WREN *(G1)* | "On to ten clean hexes. Your robots are learning from you, Lumi." | "Ten hexes next. Let the robots do their share." *(sent)* | G |
| 19.3 | Toast | "Something shiny turned up in the cleared rubble. An old CD!" | "An old CD lay under the trash." | P 2 |
| 19.3 | Toast | "You found a CD: Clean Sweep! Press … to play it any time." | "You found a CD: Clean Sweep. Press … to play it any time." | |
| 19.4 | Map, first look (WREN, once) | "...that's... us? It's mostly... orange." / "That's the whole planet. The blue is water. The orange is everything else that needs you." / "Look at it spin. It doesn't know it's being looked at." | "That is Verdance. All of it." / "The whole planet. Blue is water. The rest is waiting for you." / "I have looked at this map every day for three hundred years. Today a part of it changed." | C G |
| 19.4 | Map | card title "Survey · Verdance · seed-keeper's survey"; legend "Hubs" | "Map · Verdance"; "Bases" | 2 G |
| 19.5 | WREN *(G1)* | "A bigger base makes more power, and power runs robots. Rebuild it at the workbench." (the card says the same) | "The base is too small for more robots. Rebuild it, Lumi." *(sent)* | T |
| 23.0 | Base level | "An old Settler cleanup station: pipe frame, tin roof, a bench." · level 3 "Depot Station" | "An old Settler cleanup base: a pipe frame, a tin roof, a workbench." · "Depot" | 2 |
| 23.3 | Card and WREN *(G1)* | "Build the shuttle" … "Build a shuttle on the pad and fly there." | "Build the rocket" … "Build a rocket on the pad and fly there." *(sent)* | 2 |
| 23.3 | Rocket panel | "No shuttle yet. Build it at the workbench when WREN finds a place to fly to." | "No rocket yet. You can build one when WREN finds a place to fly to." | 2 |
| 29.4 | Toast | "Shuttle built." | "Rocket built." | 2 |
| 29.4 | Build | Shuttle: "A small one-seat shuttle, built on the pad…" | Rocket: "A small one-seat rocket, built on the pad. It flies Lumi to the other old bases." | 2 |
| 31.3 | Card reason *(G1)* | "A woken station keeps cleaning, and gives its rocket piece." | "A woken base keeps cleaning, and gives its rocket piece." *(sent)* | 2 |
| 35.6 | Toast | "Relay signal 50%. WREN comes through clearer." | "Signal 50%. WREN is clearer now." | 2 |
| 35.6 | WREN | "Much better. I can hear the wind on your end now. And I can tell you more." | "Much better. I can hear the wind where you are." | P (she then tells nothing more) |
| 35.7 | Toasts at the wake | "Windpump is awake. Garden Row keeps cleaning when you fly on." · "Rocket piece: Seed Stock" · "Everything sells for x3.5 now." | unchanged (five toasts in one second: the goals track made the wake one moment) | |
| night | WREN (rare) | "...dark... the dark used to frighten the fleet. Not you, though." / "Night shift. I can see more stars than yesterday. You did that." / "The sky's clearer at night now. I can almost see home." | "Night on your side. I'm still here." / "Night down there. Less haze than before. I can see your lamp." / "The sky is clearer tonight. I can see your town from here." | G |
| any | Trash bin levels | Weigh Skip: "A ribbed skip on a calibrated scale with a warning beacon. Honest weights, better pay." · Shredder: "A clean white shredder with twin rotors and a scanner seam. It shreds every bale and pays the best rate." | "A ribbed skip on a better scale. Bales make more cubes." · "A shredder with twin rotors. It makes the most cubes from every bale." | P G |
| any | Yard builds | Lean-to "…Shelter for the crew." · Generator "…It hums; the yard feels lived in." · CD Player "A chunky old CD player…" · Blink "A little floating camera bot with a big lens for a face. Builds once; then he follows Lumi from base to base and photo mode opens." | "Pipe and sheet iron over the workbench, with a work lamp." · "A patched generator by the lean-to. Power for the yard." · "An old CD player on a crate by the fence. It plays the discs you find." · "A small floating camera robot. Once built, he follows Lumi and opens photo mode." | C P 2 |
| any | Lists | "Nothing new to build right now. New buildings unlock as you play." and "Nothing new to build yet. More opens as the base grows." | the second, in both places | T |
| any | Bot Bay | tabs "Fleet", "Fleet upgrades"; "full: more spots with hub levels" | "Robots", "Robot upgrades"; "full: a higher base level gives more spots" | 2 |
| any | Controls | "Scoop junk", "Globe map" | "Pick up trash", "Map" | 2 |
| any | Fall-back | "Lumi rattles back up into the yard. That was odd." | "Lumi is back in the yard." | C |

## Done after this table (stages 2 to 4, same day)

- WREN's never-spoken pools are deleted, and her curiosity, outpost and museum lines are rewritten, one per signal stage
  (`docs/qa/words/stage2.txt` and data/wren_lines.json). Example, the rubber duck: "A rubber duck on a hydrant. Of all the things
  to survive. I'm weirdly proud of it." is now "A rubber duck on a hydrant. Somebody put it there to make people smile. It still works."
- Last second names (`stage3.txt`); one verb for paying and the Bot Bay's labels (`stage4.txt`).

## Found, and left for the next stage (as written after stage 1)

- WREN's pools that never speak (`Wren.MUTED`: hex_clean, perfect, upgrade, idle, part_rare,
  milestone, egg_found, bloom_milestone) hold about 60 jokey lines that are translated six times
  and never shown. To delete with the code that mutes them.
- The curiosities' lines (about 40 eggs, three lines each) are where the mascot voice is thickest
  ("Honestly? Relatable.", "Of course his name is Gus."). Next stage.
- The Codex, songs and artists, research and achievement names: read, not yet rewritten.
- Robot status words are in two files with two wordings (`robots/robot.gd` "cleaning hex 12 (40%)",
  `crew_talk.gd` "Cleaning this hex."): one set, next stage with G11.
- Levels are called Lv, level, tier and Mk. Rule to apply: Mk for a machine's model (robots, rocket,
  tower), level for the base and for upgrades.
