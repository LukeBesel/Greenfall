# Late works: state and next steps (23 Dec 2026)

Work stopped here because the account reached its weekly limit. `docs/LATE_WORKS.md` has the rules.

## Ochre (`team/late-goals`, PR 296)
Finished and played by script. Left: a look on a real graphics card, translation of its texts, sounds.

## Tidewell, Rime, Anvil (`team/late-models`, on top of Ochre)
Nine models are built and were looked at in the model viewer only (`tools/late_view.sh`). **None is in the game yet**: they have
no entry in `data/late_works.json`. The three rides passed a copy of `tools/late_ride_test.gd` made for them.

For each planet: `--late-works-probe` for free ground near base 0, then an entry in `data/late_works.json` like Ochre's
(name, texts, prices, `pos`, `size`, `board`, `clear`, `sketch`, `beauty`), then every check in the head of
`tools/walk_late_works.gd`, then a pull request per planet.

All numbers are metres in the model's own space, +Z to the yard. "Board" is where Lumi buys.

| Work (file in `planet/late/<planet>/`) | Stages | Solid ground x by z | Board | Mind |
|---|---|---|---|---|
| Tidewell `rain_tree` | 4: The Roots, The Trunk, The Branches, The Crown | 33.8 x 32.1 | -5, 19 | 51 m high; sand or shallow water |
| Tidewell `reef_hall` | 3: The Upturned Hull, The Reef Tunnel, The Living Garden | 29.5 x 43.4 | -5.5, 20.4 | flat ground: a rise over 0.25 m shows through the water |
| Tidewell `kite_flight` (ride, 43 s) | 2: The Launch Mast, The Night Rigging | mast 17.9 x 17.4, deck x 11.1..20.9 z 19.1..30.8 | -5, 12 | keep x 3..21, z -24..42 clear; the flight reaches 95 m out to -Z and the sides |
| Rime `winter_wheel` | 4: The Four Derricks, The Great Rim, The Cabins, The Snow Star | 40 x 26 | 0, 16 | the wheel is 57 m wide from 14 m up |
| Rime `bath_house` | 3: The Lower Hall, The Terraces, The Upper House | 31.8 x 41.3 (x -15.6..16.2, z -22.1..19.2) | 2.6, 19.6 | |
| Rime `ice_run` (ride, 41 s) | 2: The Run, The Night Dress | 91 x 69 (x -45.2..45.6, z -33.7..35.4) | -20, 37.5 | the biggest plot |
| Anvil `great_orrery` | 4: The Great Gears, The Dark Sun, Three Worlds, Five Worlds | 27.5 x 29.4 | 4.5, 17 | arms reach 23.2 m, 12.6 m up |
| Anvil `hanging_gardens` | 3: The Bare Hall, The Terraces, The Crown | 28 x 44 | 6.4, 20.6 | |
| Anvil `long_wire` (ride, 47 s) | 2: The Wire, The Night Dress | 64.4 x 71 (x -30.5..33.9, z -31.9..39.1) | 10, 36 | wheels overhead: x -38..40, z -38.6..39.1 |

Several models build on Ochre's files (`night_sun_geo.gd`, `palm_house_geo.gd`, `palm_house_plants.gd`, `palm_house_leaf.gdshader`): keep them.

### Texts (what the player reads, then the caption)
- **Rain Tree** 1 "A round basin on arching roots of old pipe, with a ring of low jets." / "Those pipes used to carry silt." 2 "A braided trunk, 30 metres tall, with a channel of water winding down it." / "The water takes the long way down." 3 "Five broad leaves of sea glass, each letting a curtain of water fall." / "You can stand behind the rain now, Lumi." 4 "Twenty more leaves, up to 51 metres, with water falling from leaf to leaf and lit from inside at night." / "It has never once been late with the rain."
- **Reef Hall** 1 "A long hall of bent timber and sea-green glass on a pier, with one great reef tank inside." / "Somebody built a boat upside down. It still holds water." 2 "The hall grows longer, and a glass tunnel runs under the water below a round skylight." / "You can walk under the sea now. Your feet stay dry." 3 "Reef tanks along the walls, coral towers by the door, and jellyfish drifting in a tall glass cylinder." / "The jellyfish have the best view. They have not said so."
- **Kite Flight** 1 "A tall dredger's mast with a lift, a launch rail and a sailcloth glider, and a landing deck by the yard." / "It has no engine. I checked twice." 2 "Two tall striped sails, rows of signal flags, a second glider, and lights on the wings, the landing deck and the water." / "The flags say something. Probably hello."
- **Winter Wheel** 1 "Four old drill derricks lean together on a stone base in the snow, with a steel hub between them." / "They spent years going down. Now they hold something up." 2 "A double steel rim on tight spokes, with rubber drive wheels at its foot. It stands still." / "It is very round, Lumi. I checked." 3 "Eighteen round cabins with warm windows and two boarding decks. The wheel makes one turn in four minutes." / "Four minutes to go round. Nobody here is late for anything." 4 "A star of icicle-glass between the spokes, lamps along them, and a small plaza with lanterns, firs in tubs and benches." / "The biggest snowflake on Rime. It does not melt. I asked."
- **Warm House** 1 "A timber hall under deep snow, with one big warm pool, a stone hearth and a tall chimney." / "Wipe your feet, Lumi. It has a proper floor." 2 "Two open-air pools on stone terraces, and a covered walk with paper windows up to a small tower." / "Outside, in the snow, in warm water. I see the point now." 3 "A tall house with a roof lantern, a third pool, a warm waterfall, moss, winter flowers and strings of lamps." / "The miners drilled for heat for years. It was just waiting to be asked."
- **Ice Run** 1 "A start house on a derrick tower, a lift, and 485 metres of banked blue ice, through a block of ice and down to the yard." / "They drilled down for years. You can go down in forty seconds." 2 "Lamps frozen into the ice walls, lanterns on the trestles, flags, and a small grandstand with guests made of snow." / "The crowd is cold, but they mean well."
- **Great Orrery** 1 "A round plinth of slag and iron, with three great wheels half sunk in the ground and firelight under them." / "Someone wound this up and forgot to add the clock." 2 "A tall iron pillar with gears turning in its housings, and a ball of black glass held in iron claws." / "It is a very good sun. It is just not on." 3 "Three riveted arms carry Tidewell, Verdance and Ochre slowly round the pillar." / "Mind your head, Lumi. That one is an ocean." 4 "Rime and Anvil join on a mast above, every planet has its moons, and the sun is lit." / "All five in one place. I can stop using the map."
- **Hanging Gardens** 1 "The old casting hall swept clean, with its crane, the first beds and a ramp up to the first terrace." / "They took the roof. I call that a skylight." 2 "Two more terraces with bridges, ladles full of green on chains, and water running down the old pouring channel." / "That channel used to carry iron. Water is easier to stand next to." 3 "Trees on the roof terrace, a great slow fan, moss, blossom, and lamps in the old furnace doors." / "The fan was for the smoke. Now it just likes turning."
- **Long Wire** 1 "A winch tower with a freight lift, four pylons with great wheels, and one long cable down through the old crane to the yard." / "The brake works. I checked it twice." 2 "Ember glass in the wheels, a furnace in every pylon, and lanterns along the cable that wake as you pass." / "Now I can see where you are. Mostly up."

### Places
- **Tidewell, Saltpan Landing:** keep free `Museum.ground("tidewell")`, the Pan Light, the mail boat's landing and its lane to the
  sea (`mail_run.gd` `dock_xf(8)`, `mail_lane.gd`) and the bund of the home yard. Shallow water beside the pad, away from the boat,
  suits the Reef Hall. The glider must not start while Lumi has the meta "aboard". Newest branch: `team/tidewell-more`.
- **Anvil, Cinder Gate:** the new chapters use no ground there.
- **Rime, Drill Camp:** the new chapters use no ground near it (their ice sheets lie 72 to 250 m from bases 6, 13 and 3).

### Prices
Aim: first stage about 5 minutes of late income, last ones 20 to 35, 2 to 3 hours a planet, no Parts (late players lack them).
Measured late income a minute: Tidewell 56M Salt (with 2.5 billion in hand), Anvil 78M Ingots at base 10 of 19 (each later base
multiplies it by 3.5), Rime 0.2M Ice (provisional). Final numbers come from the planets thread.
