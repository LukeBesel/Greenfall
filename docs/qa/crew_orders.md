# Calling one cleaner in a six-base save

## Aiming around the crew card

Hold X over a clear patch of the map and sweep the pointer across the crew
card and instructions. The highlight and paint should pause under each
panel and resume on exposed ground. Start on a panel and drag out. No
stroke should start until you press again. Try the same with C, then
press V over the panel and Command-V over an open job. Neither should
send a cleaner. The count buttons still adjust the crew. Pan with WASD
to aim from the centre again.

The [Command tests](../../tests/test_v8bot.gd) use projected ground and
simulated input. Repeat on a MacBook to check the physical trackpad.

At Stack Works, open Command with B or D-pad down. Paint one block with the left mouse button or A. Use the minus button or D-pad left to call just one of the two cleaners. Close Command with Escape or controller B and keep working. The other cleaner continues on its own. The same job at a different base keeps its own count.

## Observed on December 12

The starting point was a copy of an earned Verdance save from the Stack Works leg of route 218. There were two local Scoopies and one Haul Bug. The walk made no purchases. Godot ran the globe at 1× in a headless 1440×810 viewport with a fixed 30 updates per second. These are game seconds with scripted input.

| Check | Observed |
| --- | --- |
| One click down and up between frames | The projected cursor and painted block both resolved to 29221. |
| D-pad left before dispatch | One of two local cleaners selected. |
| Actual route distances | Tin-91 had 155.37 m to travel. Tack-76 had 323.40 m. |
| Assignment | Tin-91 accepted the job, reached it in 42.8 seconds and finished by 87.9 seconds. |
| Continue from the resulting save | One marked block and a count of one. D-pad right changed that yard to both cleaners. |
| Close Command twice across the two sessions | B returned movement to Lumi. |

The first short Continue run reported an open resource at engine shutdown after saving. A verbose repeat from the same untouched copy passed and exited cleanly. Both read the saved call correctly. Headless input cannot verify the appearance of the native pointer.

## Reproduce on a copy

Use a separate data directory and copy a staffed Stack Works slot into the test save directory for `crewcheck`. The first run expects a yard without paint and at least two local cleaners. It writes its result into that copy. Keep the same test directory for the second command.

```sh
godot --headless --fixed-fps 30 --path . --resolution 1440x810 -- --orbit --no-intro --no-steam --walk-opening --walk-opening-full --walk-opening-command --time-scale=1 --quality=1 --save-dir=crewcheck
godot --headless --fixed-fps 30 --path . --resolution 1440x810 -- --orbit --no-intro --no-steam --walk-opening --walk-opening-full --walk-opening-command=resume --walk-opening-pad --time-scale=1 --quality=1 --save-dir=crewcheck
```

The reusable fixtures in `tests/test_v8bot.gd` cover rapid taps, releases over the count control, repainting without losing a hopper, and yard-specific overrides of an older shared count. `tests/test_overlay_keys.gd` sends job shortcuts through the real scene, opens the map while painting and verifies that closing it restores the correct controls.

## Changing your mind

The three-to-one fixture initially left both dismissed cleaners on marked cells, even though the count had changed. It now checks that both jobs are released, each hopper keeps its contents and the two cleaners resume outside work. With no outside work left, cleaners can still finish what remains.

Middle-click requests now use road distance within the destination yard. Clicking a finished block, a claimed block or an unstaffed yard leaves the crew alone. The crew, Bellford, unattended-base and Command checks passed 95 tests with 1,051 assertions after these changes.
