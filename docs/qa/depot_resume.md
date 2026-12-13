# Depot intake across Quit and Continue

This follow-up to [Q06](claude/q06.md) runs the Verdance slice in two separate
Godot processes. The first process saves during the chute animation and exits.
The second opens the title, activates Continue and waits for the conveyor to
finish both outstanding deliveries.

## Reproduce

Run from the project root with Godot 4.7.2 after importing the project. Use a
new directory name for each pair of commands. Both processes must use the same
name. The first command starts a fresh profile.

```bash
dir=qa_depot_$(date +%s)
godot --headless --path . res://tools/qa_depot_resume.tscn -- \
  --save-dir="$dir" --no-intro --no-steam --fresh --stations=conveyor &&
godot --headless --path . res://tools/qa_depot_resume.tscn -- \
  --save-dir="$dir" --no-intro --no-steam --menu
```

Each process must exit with code 0 and print `[depot QA] PASS`. The slot path
appears on that line. The second process finishes by writing the settled game
back to the same isolated slot.

## Evidence

The fixture creates four bales with distinct base values, tags the crew cargo
and stages one belt delivery at the end of the line. It uses the real player
stack, conveyor handoff, turntable and depot intake. The test requests a
synchronous `SaveManager.save_game()` after 0.12 seconds and checks that both
paid bales still exist in the 0.54-second animation. It reads the compressed
save back from disk at each checkpoint.

| Observed checkpoint | Wallet | Lifetime earnings | Sales | Lumi XP | Unpaid bales |
| --- | ---: | ---: | ---: | ---: | --- |
| New game | 0 | 0 | 0 | 0 | None |
| Saved during intake | 8.75 | 8.75 | 2 | 8 | 29 on belt, 43 on turntable |
| Immediately after Continue | 8.75 | 8.75 | 2 | 8 | 29 and 43 at feeder |
| Settled save | 31.25 | 31.25 | 4 | 16 | None |

Both launches passed. The starting bin paid 0.3125 times the base values.
Lumi handed over the 11 bale, clearing its old crew marker. The belt retained
the crew marker for the 17 bale. Neither sale replayed on Continue. The 29
and 43 bales kept their respective player and crew attribution, each triggered
one sale, and left no cargo on the belt, in the world or on Lumi.

The focused test in `tests/test_depot_resume.gd` also caught both restored
bales missing a rotated hopper. Attaching Stations ran its restore step before
its local transform was set. Setting the transform first placed both bales on
the feeder and the resumed run delivered them without player intervention.

```bash
godot --headless --path . -s addons/gut/gut_cmdln.gd \
  -gtest=res://tests/test_depot_resume.gd,res://tests/test_stations.gd,res://tests/test_sale_feedback.gd -gexit
```
