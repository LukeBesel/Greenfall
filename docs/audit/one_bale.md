# One bale from press to purse

G185 · Source and data at `77dbf9bf`. These are calculated examples in the normal campaign with no developer overrides. No timing or screen measurements are inferred. The test is [test_scale_receipt.gd](../../tests/test_scale_receipt.gd).

**The local sale balances on all five planets.** The press grades the load, the scale prices it at delivery, and the receipt counts newly spendable whole units. A small bale can pay with no visible receipt. There is a separate rounding fault in the workbench list. A price and an insufficient balance can both read **1.11K**.

## A sale that exposes the price tag

On Tidewell, use the starting bin and hub, no trade routes, Bale Pressure level 4, and the mixed Perfect load below. Start with 1,108 salt.

| Point | Exact value | What the player gets |
|---|---:|---|
| Pressure | 0.30 × (1 + 4 × 0.12) = 0.444 | Workbench rounds the stat to 0.44x |
| Press | 10 × 0.444 × 1.5 = 6.66 stored | PERFECT BALE ×1.5. No cash yet |
| Scale | 6.66 / 3.2 = 2.08125 paid | The dial says kg. The receipt says +2 salt |
| Purse | 1,110.08125 | 1.11K once the counter settles |
| Buy level 5 | ceil(150 × 1.65⁴) = 1,112 | Row 1.11K, selected cost and tooltip 1 112, short by 2. Purchase refused |
| Sell another | 1,112.1625 | +2 salt. The balance still reads 1.11K. Now the purchase succeeds and leaves 0.1625 salt |

The row in `ui/list_detail.gd:654–667` takes the whole cost through `price_units` and then through `Settings.fmt`, which rounds the compact suffix to nearest. The wallet rounds down. The row colour, exact chips (`ui/bench_kit.gd:190`), tooltip (`ListDetail.tag_tip`), shortfall and debit agree. The provider's rounded-up Cost row would say 1.12K, but `squeeze_table` drops it in favour of those exact chips.

**Suggested lead fix** — at line 667 pass `Currencies.display_price(v)` to `BigNum.from_float`. That quotes 1.12K in Short format, in line with the other compact costs. Keep the exact chips and the existing debit. The new test checks the real two-sale boundary and exact quote without enshrining the misleading label.

## Hold the material constant

Use 8.8 units of metal at 1 plus 2 of plastic at 0.6. This is 10.8 units of cargo worth 10 before multipliers (`data/junk.json`). Use an empty purse for **each** comparison. No research, Heirlooms, design buffs, streak, pressure or chest levels unless specified. These controlled loads isolate price differences. A traveller normally keeps their tools, so the no-Baler columns on later worlds are counterfactual comparisons.

The chest holds 12 on four planets and 10.8 on Ochre. The same load fills 90% or 100%, so the press says **PERFECT BALE ×1.5** everywhere. The bin is level 1, the home hub is level 1 and only home is awake. `→ +n` means the exact amount on the left becomes n newly spendable units, also the visible receipt for an isolated on-camera hand sale.

| Planet · unit | Local start × world buffs | Actual stat | Pressure 0 → 1 on bench | Without Baler, loose | With Baler, stored | With Baler, paid |
|---|---|---:|---|---:|---:|---:|
| Verdance · cubes | 100% × 1 | 1 | 1x → 1.12x | 4.0625 → +4 | 15 | 4.6875 → +4 |
| Ochre · glass | 100% × 1.30 | 1.3 | 1.30x → 1.46x | 5.28125 → +5 | 19.5 | 6.09375 → +6 |
| Tidewell · salt | 30% × 1 | 0.3 | 0.30x → 0.34x | 1.21875 → +1 | 4.5 | 1.40625 → +1 |
| Rime · ice | 30% × 1.10 | 0.33 | 0.33x → 0.37x | 1.340625 → +1 | 4.95 | 1.546875 → +1 |
| Anvil · ingots | 30% × 1.10 × 1.20 | 0.396 | 0.40x → 0.44x | 1.60875 → +1 | 5.94 | 1.85625 → +1 |

- `Hub.far_cfg` merges `data/hub.json` and the planet's Homeward entry. `CradleMode.stat_mod` applies `own_bale` once to Lumi's `cube_value_mult` in a loaded profile. `data/cradle.json` then gives Ochre Rich Salvage, Rime Long Nights and Anvil Long Nights plus Heavy Junk. Anvil's 0.40x is rounded from 0.396. The press uses full precision. The first level of Bale Pressure costs 10, the Baler 80 and the first Chest Size 35 (`data/upgrades.json`, `Economy.upgrade_cost`).
- WREN's 30% on the last three planets explicitly precedes bonuses (`systems/story_arc.gd:315–324`). Juno's +30% for a transferred Baler on Ochre describes Rich Salvage (`systems/glim/glim_guide.gd:703–715`). Pressure multiplies by 1 + 0.12 per fitted level. Auto-Sort multiplies by 1.15. Trader's Eye adds 10% per level to its own factor. All three affect loose loads too. The bench shows the combined stat to two decimals via `BenchLists._upgrade_item`.
- **No Baler.** The plate and the bin both empty the chest through `Depot` and `Pace.try_dump`. On the globe the ordinary path pays material × 1.3 × stat × trade. No scale bonus. Dumping consumes the load, ends its streak and emits no sold-bale event. With the Baler fitted, `data/patch.json` disables loose dumping.
- **Baler.** `Economy.evaluate_cube` uses ×2 for a single material, ×1.5 for Perfect, ×0.8 if past the overfill grace. For a hand press it floors the combined grade at the loose rate of 1.3. A mixed ordinary load in a larger chest therefore stores 13 × stat and says BALE READY. The mixed Perfect is 1.5 / 1.3, about 15.38% more at the same starting scale. The displayed ×1.5 is relative to the ungraded material. `WorldEvents.apply_bale_bonus` adds the peak streak, 3% per tier up to five. `Patch.press_grade` folds that into the grade but leaves out the planet and the future sale. A floored load reports grade 1 before streak. Auto Bale on Lumi uses the same press.

## Change the yard while the bale waits

Press before buying Bale Pressure, then fit a Twin Incinerator, reach hub level 2 and wake one far base. Last column presses a fresh bale after fitting Pressure level 1. The workbench's +10% is the hub's contribution. The Twin supplies 1.08. The combined factor is **1.08 + 0.10 = 1.18**. Multiplying them would overpay. The bin's upgrade message quotes only its own tier.

| Planet · first far base | Wake line | Actual trade | Loose | Waiting Perfect | New Perfect, Pressure 1 |
|---|---:|---:|---:|---:|---:|
| Verdance · Garden Row | x3.5 | 1.09375 | 14.21875 → +14 | 19.359375 → +19 | 21.6825 → +21 |
| Ochre · The Fallen Wheel | x3.5 | 1.09375 | 18.484375 → +18 | 25.1671875 → +25 | 28.18725 → +28 |
| Tidewell · North Quay | x3.5 | 1.09375 | 4.265625 → +4 | 5.8078125 → +5 | 6.50475 → +6 |
| Rime · Thaw Springs | x2 | 0.625 | 2.68125 → +2 | 3.650625 → +3 | 4.0887 → +4 |
| Anvil · Coilworks | x3.5 | 1.09375 | 5.630625 → +5 | 7.6663125 → +7 | 8.58627 → +8 |

`JunkCube` saves the press value. The bin's dial swings with fill. It has no separate currency quote. `Depot.sell_factor` reads today's bin and the **home** hub level even at a far yard (`scenes/slice_orbit.gd:491–503,1315–1322`, `planet/sites/far_yard.gd:610–632`). The five bin rates are 1, 1.08, 1.18, 1.30, 1.45. The five hub additions are 0, 0.10, 0.20, 0.35, 0.50. Outposts use a bare scale of 1 plus the hub contribution, then multiply by 1, 1.15 or 1.20 according to tier. None of the regular five biomes has a `data/frontiers.json` value multiplier.

`Hub.trade_mult` counts built sites after site zero. Trade is growth raised to that count, divided by 3.2. `HubPurpose.wake` records the wake and sets the built site. `HubPlan.trade_line` quotes growth relative to the starting price from woken far sites. It drops the common divisor and rounds factors of 10 or more to integers. For example two 3.5 routes show x12 for 12.25. That is a rounded comparison. The sale uses the full factor. For an old save reporting a discrepancy check the saved woken flags against the built array.

## Automation and very small payments

The first three columns use the same improved yard. Direct crew pay is a purse delta even when the hauler is off camera. The last column resets to the starting yard and uses a hand-pressed single unit of paper.

| Planet | Station Auto-baler to scale | Mk I Scoopie, direct haul | Same crew bale by belt | Small first hand bale |
|---|---:|---:|---:|---:|
| Verdance | 10.9703125 → +10 | 5.315625 → +5 | 6.2724375 → +6 | 0.3125 → silent |
| Ochre | 10.9703125 → +10 | 5.315625 → +5 | 6.2724375 → +6 | 0.40625 → silent |
| Tidewell | 10.9703125 → +10 | 5.315625 → +5 | 6.2724375 → +6 | 0.09375 → silent |
| Rime | 6.26875 → +6 | 3.0375 → +3 | 3.58425 → +3 | 0.103125 → silent |
| Anvil | 10.9703125 → +10 | 5.315625 → +5 | 6.2724375 → +6 | 0.12375 → silent |

- `AutoBaler._start_press` takes the same mixed contents after its idle wait. At 10.8 of a 14-unit bale it stores 10 × 0.85 = 8.5. Its explicit multiplier and ungraded press bypass Lumi's stat, Perfect and loose floor. Purity can still count. The resulting physical bale pays at the scale.
- `CrewRate.units_value` values 10.8 units at 0.75 × 0.60 = 4.86 per load for the basic Scoopie. A regular Haul Bug direct delivery pays 4.86 × trade. A belt releases the raw value, pays nothing at handoff and lets the scale pay 4.86 × 1.18 × trade. A crew that adopts Lumi's bale keeps its raw price. A live receiving scale weighs it with today's factor. The fallback record strips trade before `SphereCrew.cash` reapplies it. Already weighed cargo enters `cash` separately and avoids a second trade multiplier (`sphere_bales.gd:454–472`, `sphere_crew.gd:3218–3299,4517–4534`).
- Crew sales can ease above 3 million after Verdance's ending. Work on another planet uses its own built sites and separate away-pay easing (`Currencies.crew_pay`, `RemoteProgress.away_trade_mult`, `away_pay`). A robot's field notes can separately pay 10 per bale and show **Bale bonus** on Verdance before the sale (`Research._process`, `CurrencyCluster._on_bale_bonus`). None is an extra multiplier on the hand sale.
- One paper unit is worth 0.5. A short pure hand press says ×2, pays 1 × stat / 3.2, and can leave the display at zero. On Tidewell eleven such bales pay 1.03125. The first ten produce no amount label. The eleventh says **+1 salt**. The earlier fractions carry into that first whole unit.
- The first **loose** dump has one exception. On Verdance with an unfinished checklist, no upgrades purchased and no Chest Size fitted, `Pace._finish_dump` fills only the remaining shortfall to the first chest price. From zero the same paper pays 0.203125 plus 34.796875, showing +35. The next sale gets only 0.203125. Other planets and pressed bales never use this top-up.

## Reading the counter

`Depot._swallow` claims the bale and credits it before the intake animation. `GameState` keeps the fractional local balance under `cubes`. Below 10¹⁵, `Currencies.local_gain` takes the difference of the two whole balances, snapping floating-point noise. Above that range it uses whole payment units. `CoinFlight._show_receipt` skips a zero gain and can combine same-source arrivals within 4 m and 0.8 s. It needs the camera and visible HUD and keeps crew lines behind Lumi's. The purse counts up as the tokens land. Compact gains and balances round down, so subtracting two abbreviated figures need not recover the receipt.

The 17 GUT cases use the real profile modifiers, cached trade count, a mesh-free Depot, camera, receipt and wallet. They check the same load before and after a wake, a mid-carry upgrade, local prices, both first-sale paths, a double intake, station output and crew cash. They seed the current frame's trade count and hand the belt's final cargo to the scale. `test_haul_scale.gd` and `test_sale_feedback.gd` cover routing, saves and animation. Godot execution remains unverified here.
