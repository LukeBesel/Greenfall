# What grows in a hundred-hour save

Static audit at `14b4dc060`. **The biggest predictable cost is the grid.** Seven packed values
occupy exactly 28,319,790 bytes of JSON across the five standard worlds, including 11,359,622 on
Anvil alone. Those bytes are there even at first landing once the globe has been saved. After
cleanup, a garden full of young plants can take more space than a mature one.

I found no history that adds an entry for every minute played indefinitely on the five globes.
The largest open-ended disk cost I found in ordinary play is the player's original photographs.
Inside a slot, look first at outstanding bales, decorations and newly planted cells when two saves
at the same percentage differ sharply. Keep recovery files and the player's photographs intact.

## Ten large values at 100%

All paths below start at `orbit`. Each number is the length in bytes of the compact UTF-8 JSON
**value**, including quotes, brackets and internal punctuation. This avoids counting a container
and its children twice. Each world has its own slot. The last column sums the five slots and
determines the order. The subtotal covers these ten values only.

The seven grid strings are exact for a standard campaign with hex levels enabled. The three
dictionaries use the dense, fully grown comparison below. No set of five completed campaign slots was available to measure. A run with more standing
bales, fewer planted cells or many active water histories can change the ranking.

| Rank | Value | Verdance | Ochre | Tidewell | Rime | Anvil | Five slots |
|---:|---|---:|---:|---:|---:|---:|---:|
| 1 | `hub_worlds.0.garden.cells` | 1,600,561 | 1,280,449 | 1,920,673 | 2,560,897 | 3,201,121 | 10,563,701 |
| 2= | `cells.junk` | 873,826 | 633,666 | 1,469,666 | 2,241,346 | 3,495,266 | 8,713,770 |
| 2= | `planet.junk` | 873,826 | 633,666 | 1,469,666 | 2,241,346 | 3,495,266 | 8,713,770 |
| 4= | `cells.flags` | 218,458 | 158,418 | 367,418 | 560,338 | 873,818 | 2,178,450 |
| 4= | `cells.level` | 218,458 | 158,418 | 367,418 | 560,338 | 873,818 | 2,178,450 |
| 4= | `cells.state` | 218,458 | 158,418 | 367,418 | 560,338 | 873,818 | 2,178,450 |
| 4= | `hex_levels.levels` | 218,458 | 158,418 | 367,418 | 560,338 | 873,818 | 2,178,450 |
| 4= | `planet.state` | 218,458 | 158,418 | 367,418 | 560,338 | 873,818 | 2,178,450 |
| 9 | `hex_levels.rings` | 225,721 | 180,577 | 270,865 | 361,153 | 451,441 | 1,489,757 |
| 10 | `hexes_paid` | 143,641 | 114,913 | 172,369 | 229,825 | 287,281 | 948,029 |
| | Seven fixed strings | 2,839,942 | 2,059,422 | 4,776,422 | 7,284,382 | 11,359,622 | 28,319,790 |
| | Ten-value subtotal | 4,809,865 | 3,635,361 | 7,140,329 | 10,436,257 | 15,299,465 | 41,321,277 |

### What the numbers count

The campaign reads 100% from land in all base regions, counted once, excluding water and hub
ground. It can remember a previous high. Clearing ground beyond those regions can still add paid
and planted cells. The headline percentage alone gives no unique garden size.
See `systems/homeward.gd:609–645,671–690`, `data/hub.json:4` and
`planet/sites/site_manager.gd:102–114,701–745`.

| Planet | Frequency | Grid cells N | Bases H | Model rows M | Crew at automatic limit | Crew bytes, approx. | Decor bytes in fill model |
|---|---:|---:|---:|---:|---:|---:|---:|
| Verdance | 128 | 163,842 | 10 | 10,260 | 98 | 53,900 | 97,776 |
| Ochre | 109 | 118,812 | 8 | 8,208 | 71 | 39,050 | 78,220 |
| Tidewell | 166 | 275,562 | 12 | 12,312 | 165 | 90,750 | 117,334 |
| Rime | 205 | 420,252 | 16 | 16,416 | 252 | 138,600 | 156,450 |
| Anvil | 256 | 655,362 | 20 | 20,520 | 393 | 216,150 | 195,566 |

- **Grid.** Take frequency and base count from `data/planets.json:31` and the other four
  `data/planets/<id>/planet.json` files. `N = 10 × frequency² + 2`. There are two float32 junk
  columns and five one-byte columns. For a packed buffer of b bytes use `B(b) = 4 × ceil(b / 3)`
  base64 characters. Each junk value takes `B(4N) + 2` bytes and each other string `B(N) + 2`.
  A cell that has no junk still occupies its place. The data spans the whole globe.
  See `planet/orbit/globe_spec.gd:41–42`, `planet/orbit/orbit_planet.gd:60–69`,
  `planet/planet_data.gd:24–25,350–352`, `planet/sphere/sphere_cells.gd:16–25,206–208`,
  `planet/orbit/sphere_field.gd:161–162` and `plants/hex_levels.gd:467–488`.
- **Rows.** The comparison gives each base an ideal dry, disjoint region of 18 hex rings,
  excluding its centre. That gives `M = H × 3 × 18 × 19`. Use M six-digit keys in each
  dictionary, starting at 100000, with one payment, one mature garden row and one full,
  settled sample window per key. This is a sizing exercise. Actual water, streets, pad extent,
  overlap, pentagons and unsown cells reduce the rows in the regions, particularly on Tidewell.
  The model does not add wilderness rows. `planet/sites/site_manager.gd:27,108` and
  `planet/sphere/sphere_grid.gd:295–309` define the search. The fill tool uses the actual
  eligible cells (`tools/late_save/fill_probe.gd:92–143`).
- **Dictionary arithmetic.** For a nonempty object start with one byte. For each member add
  the digit count of its key, four bytes for quotes, colon and comma, and the value length.
  An empty object takes two bytes. Six-digit keys with `true` therefore cost 14 bytes each,
  plus one for the whole object. First-clean payments reuse the same key even if junk returns
  (`scenes/slice_orbit.gd:530–544`).
- **Garden.** A 10 m hex has nominal area 259.8 m². Dividing by the square of the 2.3 m spacing
  gives about 49 slots. Real slot counts vary with the grid and jitter. An empty row is skipped.
  A settled row with automatic watering and zero progress stores species, stage and an empty
  water string. Its array is `10 + 2 × B(49) = 146` bytes. A row storing both float32 water and
  progress columns takes 677 bytes. At the same M, this moves Anvil from 3,201,121 to
  14,097,241 bytes if every row needs both columns. See `data/plants.json:15`,
  `planet/sphere/sphere_grid.gd:88–90`, `plants/garden.gd:190–217,928–985` and
  `plants/garden_save_job.gd:69–95`.
- **Hex histories.** Automatic growth samples once a second for 420 seconds. New readings
  overwrite old ones. A Thriving row with a full, fully watered window can be
  `["",419,420]` (12 bytes). A three-digit cursor is used throughout the comparison. Keeping the
  full 420-byte buffer adds 560 bytes per row. For the same Anvil rows that means 11,942,641
  bytes instead of 451,441. The encoder reuses equal buffers in memory, but every nonempty string
  still appears in JSON. See `data/hex_levels.json:8,16`, `plants/hex_levels.gd:35–55,328–349,463–488`
  and `tests/test_late_save.gd:127–142`.

## Other costs and their limits

| Saved state | What another hundred hours can add |
|---|---|
| Crew | Estimate 550 JSON bytes per worker from `docs/qa/big_crews.md:23–43`, multiplied by the rounded automatic limit `0.6 × N / 1000` (`data/fabricator.json:27`, `robots/fabricator/bot_fabricator.gd:172–173`). This is a guide. Outstanding Bay hires, story requirements and older rosters can exceed it (`robots/sphere/sphere_fleet.gd:73–79`). Each worker updates 11 log counters. Hub logs have four counters per active hub. Neither records every journey (`robots/sphere/sphere_crew.gd:40,1084,4613–4670`). |
| Placed objects | The comparison adds the lengths of the home `decor` and far `orbit_decor` dictionaries under `orbit.hub_worlds.0`. It uses 14 rounds of all 18 current `data/decor.json` types at each base, the integer positions and turns in `tools/late_save/fill_probe.gd:146–165`, starting empty. Those 252 items per base are a stress fixture. The real game checks footprints and occupation and saves the current items plus retained older types (`systems/decor.gd:164–172,221–226,244–252`). |
| Bales and loose cubes | Every outstanding bale can add a row. The 60 in `robots/sphere/sphere_bales.gd:15,80–155` limits nearby bodies. The save still collects the crew's owned bales (`robots/sphere/sphere_crew.gd:3833–3857,4639–4651`). The example `{"cell":100000,"dir":[0.36,0.48,0.8],"value":570.5,"units":102.5,"crew_tint":"metal"}` takes 85 bytes, or 86,001 for 1,000 rows including the enclosing array. Actual float spellings vary. Hand-made cargo can carry more details. Check `orbit.cubes`, carried loads and machine queues separately. A backlog can grow while production outpaces sales. Sold loads leave no row (`scenes/slice_orbit.gd:1571–1589`, `automation/junk_cube.gd:458–485`). |
| Other cell lists | `field.taken` stores per-cell bit masks for partly picked ground, omitting fully clean cells. `parts_found` retains legacy keys. `unlocked` uses int32 cell IDs. `robots.searched`, painted zones, pending work and unprocessed sowing IDs grow with distinct cells or active work. A list of M six-digit IDs takes `7M + 1` bytes. Check `planet/orbit/sphere_field.gd:1283–1355`, `robots/sphere/sphere_crew.gd:3341,4652–4670` and `plants/garden.gd:978–985`. |
| Production and travel | `income_ticks` and `crew_sale_ticks` each keep at most 601 age/amount pairs, ages 600 through 0 at 10 Hz. Even after 3.6 million ticks, a dense window with amount 1.5 each tick is 4,699 bytes per array. `autoload/GameState.gd:5–8,308–364,392–403`. Away work updates totals and a pending claim, with 24 hours of play elsewhere per stay as the ceiling. Closed-game time adds nothing (`systems/remote_progress.gd:3–24,404–444,640–681`). |
| Recent activity | Four recent event IDs and counts by event, three delivery slips per Fabricator, eight past Anvil awards plus the current selection. See `systems/events.gd:398–410`, `robots/fabricator/bot_fabricator.gd:607–612`, `planet/planets/anvil/fun/awards.gd:215–217` and `data/planets/anvil/fun/awards.json:7`. |
| Album | `flags.album.photos` rolls over at 60 records per world, 300 across five. For a concrete comparison, 64 unescaped ASCII bytes each for `src` and `thumb` and a 12-byte number for `unix` give 10,201 bytes per full list. Actual paths vary. The district table also stores a name and up to four milestone paths per district. Evening photos use the saved party state to rebuild a prop. See `systems/extras/album.gd:10–18,301–308,417–437` and `story/town_evenings.gd:189–195`. |

The active globe uses `orbit.hub_worlds.0`. Counting the same garden again in the top-level
`world` and `districts` would overstate it. Those hold the retained flat state
(`autoload/GameState.gd:433–444,509–526`, `scenes/slice_orbit.gd:125–126,1615–1644`).
Two other tempting false positives are the legacy nursery list and unlimited seeded worlds.
The spherical fleet supplies no flat robots to retire (`robots/fleet.gd:44–54`,
`ui/extras_panel.gd:413–421`). New world seeding is off in `data/homeward.json:20`
and gated at `systems/cradle_mode.gd:532–533` and `ui/ark_bridge.gd:149–150`.

## Disk space outside a slot

- **Photographs.** At one shot per hour on one planet, 100 successful shots leave 100 original
  PNGs. The album keeps 60 references and removes evicted local thumbnails. The original images
  survive. Their size depends on resolution and content. Milestone images reuse a filename per
  district and kind. See `ui/photo_mode.gd:873–894,910–919` and `systems/extras/album.gd:417–437`.
- **Recovery.** A normal slot has a rotating backup and a temporary file during a write. Dated
  copies retain two ten-minute buckets, two hourly buckets and three daily buckets, plus up to
  two session starts, two updates and three kept copies. They can overlap. The 64 MiB history
  target is shared by the profile folder and protects the newest copy of each save. The writer
  skips new copies if reported free space is positive but below 256 MiB. Numbered damaged files
  and separate conflicting writes can accumulate outside that rotation. See
  `systems/save_history.gd:19–29,308–384` and `autoload/SaveManager.gd:661–679,1221–1234,1287–1295`.

## What was measured and what to verify in Godot

The writer seals compact JSON, then uses Zstandard (`autoload/SaveManager.gd:1240–1259,1312–1333`).
The table below is a check on real older files in `tests/fixtures/old_saves/real/`.
They cover different stages of play. I verified the GCPF bookends, the 4,096-byte block size,
the unpacked length at byte offset 12 and the disk length from the block table
(`20 + 4 × blocks + sum(compressed lengths)`). No paths or personal data from inside the saves
were needed. These compression ratios cannot predict the size of a complete save.

| Fixture | Payload bytes | Disk bytes | Blocks |
|---|---:|---:|---:|
| `v1208_verdance/slot_0.save` | 2,864,551 | 68,596 | 700 |
| `v1223a_tidewell/slot_1.save` | 4,890,946 | 98,429 | 1,195 |
| `v1223e_ochre/slot_1.save` | 2,146,490 | 44,117 | 525 |
| `v1223e_rime/slot_1.save` | 7,335,862 | 92,045 | 1,791 |

For a measured five-world ranking, use a disposable copy of a five-world campaign with
`tools/late_save/make.sh` and an empty output directory. Record the reported clean denominator,
planted cells, slot counts, robots, bales and disk bytes for every world. The maker supplies
already mature plants. To check the cost of active histories, compare a naturally cleaned save
with a second pass once its gardens settle. Setting `--ls-hours` changes the
counter only (`tools/late_save/fill_probe.gd:23–49`). Use real simulation steps to test growth.
`tools/late_save/bench_probe.gd:45–67` reports both compressed and uncompressed lengths.

For an exact breakdown, the save owner can log `SaveManager.json_bytes(value).size()` for each
disjoint value just before sealing a completed save, once all worker placeholders are filled.
Count `profile.save`, backups and external images separately. If another reduction is needed,
compare a bitset for `hexes_paid` with its current dictionary. On Anvil that would be 109,230
bytes as a quoted base64 string, including every possible cell, against 287,281 in this model.
Keep the sparse form for small sets. Test old saves, repeat cleaning, away work, byte size after
compression and save/load time before changing the format. No save code changed here.
