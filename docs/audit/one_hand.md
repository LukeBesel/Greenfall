# Playing with one hand

**A single three-button mouse layout cannot cover every activity.** The wheel bar covers ordinary travel and cleanup. Several jobs read the movement switches directly. Anvil's engine alone distinguishes four directions, Interact and Drop while the bar is unavailable. Extra bindable buttons help. The failures below concern specific activities, including optional ones. They do not establish that the story cannot be finished.

**The keyboard has a route through the controls reviewed**, including the camera and Juno's later tabs after this change. Some actions still require a sustained press, reaching the arrows or two fingers together. A single-switch playthrough is a different requirement.

Source audit at `375a65ce9` plus this patch. I searched 1,381 production GDScripts for input polling, fixed mouse buttons, key codes and modifiers, then followed the relevant calls. References use the patched line numbers. No Godot run, physical-device test or complete playthrough yet.

## Set up

- **Mouse** — Settings → Accessibility → Hold or tap → Play with the mouse only. Steer by moving the mouse. Middle toggles walking, left toggles the current tool, right uses or makes a bale, wheel up jumps and wheel down opens the bar. A two-finger scroll works. Hold left and click right for another way to open the bar when both buttons are free for it. A trackpad with neither scroll nor simultaneous clicks needs another way to open the bar.
- **Keyboard** — Keep WASD, E for Interact, X for Scoop, C for Bale, Q for Drop and Space for Jump. In Controls → More controls → In play, assign the four Look directions to reachable keys. They start with stick bindings only. For example, try T and Y to turn, B and N to tilt. Assign Zoom in and Zoom out too. Under In menus, give both Juno tab actions keys, for example R and F. Menu directions remain the engine's arrow controls. Rebinding walking does not move them.
- **Fewer holds** — Set Scoop and Boost to Toggle and enable Full jump with a tap. A keyboard scoop press lasting 0.30 s or longer can still act as a hold. Mouse-only clicks toggle even when slow. Double-tap forward is keyboard-only. Boost ends after 0.30 s idle or when empty. Bar Boost also starts Walk. Full jump supplies 0.50 s of hold.

See `ui/access_rows.gd:54–60`, `ui/settings_panel.gd:625–681,1095`, `autoload/Settings.gd:501–556`, `ui/menu_nav.gd:24,67–75`, `planet/sphere/sphere_cam.gd:573–588`, `planet/sphere/sphere_input.gd:146–174,249–275,472–500,543–585` and `data/patch.json:107–115`.

## What rebinding accepts

Controls offers 13 primary rows. More controls exposes 8 older actions including Drop, 4 Look directions, 8 menu, 8 robot order and 14 photo actions. Desktop and controller slots are separate. A new binding can swap with a primary or remove a spare. Check the feedback, especially after taking X or C. Interact and Jump may share one control, but a usable target can take the jump. Keep them separate for precise hops.

| Attempt | Result |
|---|---|
| Make a modifier chord, reassign Esc or use the wheel as another key | Capture records one physical key. Esc cancels except in the keyboard Pause and Back slots. The wheel scrolls except over the listening zoom slot. To assign left click, press the listening slot itself after the 0.15 s guard. |
| Assign a mouse button to Robot orders or Photo mode | Capture cancels. Those views have their own pointer gestures. They also reserve the movement and other shared controls listed in `ALSO_IN`. |
| Remove the last way to move, use, jump, open Juno or get back | Protected actions lack the clear option. A swap that cannot leave a required action a control is refused. Reset keys and buttons restores the whole map. |

Sources include `autoload/Settings.gd:19–52,852–879,950–1000,1030–1036`, `ui/settings_panel.gd:631–639,718,889–948,973–980` and `player/patch.gd:849–855`.

## Checks by activity

Paths starting with a planet name are relative to `planet/planets/`.

| Activity | Mouse route or limit | Keyboard and simultaneous inputs | Evidence |
|---|---|---|---|
| Start, menus and workbench | Click Play with the default name. Amount and Pin have buttons. Custom text may need a keyboard. | Submit the name or move to Play. Shift alone cycles purchase amounts. G pins a price. | `ui/profile_picker.gd:333–364`, `ui/bench_amount.gd:98–108` |
| Juno, robot orders | Click a tab for Scan, Lens or the robot map. Click an empty cell to paint, right drag to erase, middle click to dispatch. Shift-drag is optional. | 1–9 open visible tabs directly. Step to a later mode and confirm. Pan with movement, paint or erase with X or C. Shift plus Pin clears a pin, as does pinning the same cell again. | `ui/juno_hub.gd:19–29,392–397,434–470,507–517`, `robots/sphere/sphere_command.gd:507–514,551–556,590–594,624–628,675–682,711–731` |
| Maps, travel and photos | Drag and scroll the globe. Click Fly, Close or Skip. Photo settings include a field-of-view slider instead of Ctrl-wheel. | Move or Look turns the globe. Zoom accepts rebound keys. Confirm flies, Pause or Back skips. Photo Fast plus a direction only increases speed. | `ui/globe_view.gd:1244–1258,1547–1549`, `ui/rocket_picker.gd:104,125,372–381`, `automation/rocket.gd:737–747,883`, `ui/photo_mode.gd:361–369,622–635,789–809` |
| Garden, sled, boat | In the garden left places or lifts, middle rotates, wheel changes item and right closes. Sled Use dismounts even with a load. The mail boat and sled use Lumi's motor. | Garden uses movement, E, X, C and 2/3. Steer while moving or switch direction in steps. Use Boost toggle to free a finger. | `ui/garden_placer.gd:354–371,556–576`, `player/vehicle.gd:154–173,312–325`, `tidewell/mail_boat.gd:2–3,97–100`, `planet/sphere/sphere_input.gd:516–521,590–601` |
| Throws, glide and races | Hold left to aim in the throwing games, release to throw. Free throws need a physical Drop binding. Wheel jumps cannot sustain a long glide. Bind Jump to a holdable button. | Hold Scoop or Drop while adjusting Look for a moving aim. Free throws require Drop. After unlocking glide, press Jump again in the air and hold while steering. A running jump can need movement plus Jump. | `planet/games/throw_game.gd:61–81`, `planet/games/free_throw.gd:56–74`, `planet/sphere/sphere_motor.gd:342–351`, `player/patch.gd:842–856` |
| Anvil train and night shift | **Bar unavailable in the seat.** Bind physical movement, Interact and Drop before sitting. With just three buttons some controls remain inaccessible. The cable release also reads Drop directly. | W/S drive and A/D choose points or couplings. Hold E for water. Q leaves when stopped. Night Shift uses A/D to select, E to switch and Q to stand. | `anvil/machine_seat.gd:63–77,152–170`, `anvil/engine_nine.gd:775–833`, `anvil/night_shift.gd:1142,1232–1254` |
| Rime bells, dishes and rides | Walk supplies forward only. Turning the camera cannot substitute for a sideways switch on a fixed dial. Bind directions for these jobs. | Tap left, forward and right for ropes, back to clear or replay. Dish tilt and rotation may be adjusted separately. The late ride reads left and right. | `rime/jobs/bells.gd:36,446–473`, `rime/jobs/memos.gd:513–535`, `rime/jobs/pulse.gd:1047–1057`, `systems/late/late_ride.gd:542–543` |
| Tidewell bearings, dive and watch | Aim the scope or hook with motion. Bind Interact to left or a side button. Right closes both views in mouse-only mode, even when rebound. The watch reads left/right switches. | Take a bearing with Interact. Move to the mark, release the opening press, then hold Interact to lower or haul. The watch accepts A/D or arrows. | `tidewell/lost_scope.gd:529–549,643–644`, `tidewell/lost_dive.gd:390–401,414–438,759–768`, `tidewell/wind_watch.gd:605–618`, `ui/mouse_close.gd:65–68` |

## Repairs and retest

1. Bind Look to middle and right. Turn without walking or using. Bind forward to left and press right while moving. The default left-plus-right shortcut should still open the bar on reset. See `planet/sphere/sphere_input.gd:532–564`.
2. With left reassigned, toggle the active tool from the bar. While carrying a bale next to a pickup or station, choose Drop. It should place exactly one, without using the target. It should disappear with empty hands. Drop here is a single gameplay press. It cannot hold a free throw or release a cable. See `player/patch.gd:1702–1722`, `ui/mouse_bar.gd:118–137,158–187`.
3. Bind Pause to left. Open the bar by scrolling, click a control, then try a click outside. Neither should leak a gameplay press. Cover the bar with another screen, return and check the tool is off. See `ui/mouse_bar.gd:84–115,193–215`.
4. Step to Photo when ten or more tabs are available. Confirm once with the keyboard, then repeat with a controller. A held key, typing in a field and reopening Juno must not start another mode. See `ui/juno_hub.gd:434–470`.

Six new cases in `tests/test_one_hand.gd` cover these paths. Run it with `tests/test_screen_input.gd`, `tests/test_bughunt_keys.gd` and `tests/test_bughunt_key_settings.gd`. Verify pointer capture, controller handoff, button placement at maximum interface scale and each special activity on real hardware. A follow-up for three-button mice would need controls inside the machine and aiming views that can stay held without opening the walking bar.
