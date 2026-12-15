# Handoff · F104 and F105 (manual Bot Bay)

Branch fable/verdance-F104-44b7733, base codex/planet-one 44b77337. New files only. No PR.

- F104 done: docs/fable/F104.md. Releases never exceed finished orders. A burst that
  releases can also buy (26 of 398 bursts). Fix: systems/fable/f104/press_gate.gd plus one
  line in ListDetail._do (diff in the report). One test stays pending until then.
- F105 done: docs/fable/F105.md. Today the paid robot is refunded when the player is away
  over four minutes. Keeping its place deadlocks the line. Recommended: token release
  (four line diff in release_order). Lucas decided 22:59Z: yes, one over per Bay, so apply the token diff.
- Reusable: tools/fable/f104/bay_rig.gd (real crew, fleet, Bay and ListDetail panel, virtual
  clock, press scripts), tools/fable/f105/slot_rig.gd (adds the real BotFabricator).
- Not done: the full UpgradesScreen input path, more than one yard, the crew working the
  ground. Full tools/run_tests.sh was not run.

Run both: `godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tests/test_fable_104.gd,res://tests/test_fable_105.gd -gexit`
