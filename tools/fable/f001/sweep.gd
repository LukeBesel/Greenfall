extends Node
## F001. Runs the hire interleaving search and prints what it finds.
## godot --headless --path . res://tools/fable/f001/sweep.tscn -- --no-steam --depth=5 [--hook-depth=3] [--after-spawn=1]
## Exit 1 when any sequence breaks the ledger.

const Interleave := preload("res://tools/fable/f001/interleave.gd")


func _ready() -> void:
	run.call_deferred()


func _arg(name: String, fallback: int) -> int:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return int(a.get_slice("=", 1))
	return fallback


func run() -> void:
	var sim := Interleave.new(self)
	sim.hold_game()
	var bad := 0
	var t0 := Time.get_ticks_msec()
	var plain: Dictionary = sim.sweep(_arg("depth", 4))
	print("[f001] tick-boundary sweep: %d sequences, %d steps, %d faults, %d ms" % [plain.runs, plain.steps, plain.faults.size(), Time.get_ticks_msec() - t0])
	bad += _report(plain)
	t0 = Time.get_ticks_msec()
	# --after-spawn=1 adds the one moment the line cannot cover alone: the crew
	# already has the robot and the order is not cleared yet (docs/fable/F001.md).
	sim.hook_after_spawn = _arg("after-spawn", 0) == 1
	var hooks: Dictionary = sim.sweep_hooks(_arg("hook-depth", 2))
	print("[f001] in-signal sweep: %d runs, %d steps, %d faults, %d ms, points %s" % [hooks.runs, hooks.steps, hooks.faults.size(), Time.get_ticks_msec() - t0, hooks.points])
	bad += _report(hooks)
	sim.restore_game()
	print("[f001] %s" % ("PASS" if bad == 0 else "FAIL"))
	get_tree().quit(1 if bad > 0 else 0)


func _report(result: Dictionary) -> int:
	for group: Dictionary in Interleave.summary(result):
		var f: Dictionary = group.first
		print("[f001] FAULT x%d  start=%s ops=%s%s\n         %s" % [group.n, f.start, f.ops,
			"  inject %s at '%s'" % [f.act, f.hook] if f.has("act") else "", f.why])
	return result.faults.size()
