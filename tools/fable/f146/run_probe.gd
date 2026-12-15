extends SceneTree
## [F146] godot --headless --path . -s tools/fable/f146/run_probe.gd -- [--f146-seeds=4471,146] [--f146-all] [--f146-list=N] [--f146-fix] [--f146-open-only]
## Walks the game's Garden Row bearing from every bank edge cell and compares with the dry oracle.

## Scripts that name autoloads are loaded after the first frame: a -s script compiles before them.


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	var Fixture: GDScript = load("res://systems/fable/f146/journey_fixture.gd")
	var Probe: GDScript = load("res://systems/fable/f146/bearing_probe.gd")
	var seeds := PackedInt32Array([4471])
	var every := false
	var list := 12
	var fix := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f146-seeds="):
			seeds = PackedInt32Array()
			for s: String in a.get_slice("=", 1).split(","):
				seeds.append(int(s))
		elif a == "--f146-fix":
			fix = true
		elif a == "--f146-all":
			every = true
		elif a.begins_with("--f146-list="):
			list = int(a.get_slice("=", 1))
	for s: int in seeds:
		var fx: RefCounted = Fixture.new()
		fx.build(root, s)
		print("[f146] seed %d home %d pad %d lane %s, straight %.0f m, banks west %d east %d cells" % [s, fx.home, fx.pad_cell, fx.has_lane, fx.globe.grid.distance_m(fx.home, maxi(fx.pad_cell, 0)), fx.town.west_cells.size(), fx.town.east_cells.size()])
		if fx.has_lane:
			for open: bool in ([true] if OS.get_cmdline_user_args().has("--f146-open-only") else [true, false]):
				var t0 := Time.get_ticks_msec()
				var res: Dictionary = Probe.run(fx, open, every)
				Probe.report(fx, res, open, list)
				if fix:
					var field: RefCounted = load("res://systems/fable/f146/lane_field.gd").new(fx.globe, fx.town, fx.home)
					var fixed: Dictionary = Probe.run(fx, open, every, Probe.field_heading(fx, field))
					print("[f146]  with the lane field (one search, %d ms):" % field.build_ms)
					Probe.report(fx, fixed, open, list)
				print("[f146]   (%d ms)" % (Time.get_ticks_msec() - t0))
		fx.restore()
	quit(0)
