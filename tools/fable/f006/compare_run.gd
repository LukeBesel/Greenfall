extends Node
## Worker for compare.gd (loaded after the autoloads exist).

const Replay := preload("res://systems/fable/f006/line_replay.gd")

var _grid: SphereGrid
var _terrain: SphereTerrain


func _line(pid: String) -> BotFabricator:
	var cells := SphereCells.new(_grid.cell_count())
	var surface := SphereSurface.new(_grid.radius_m)
	surface.height_fn = _terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child(crew)
	crew.setup(_grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var sites: Array = [{"cell": 100}, {"cell": 3000}]
	var f := BotFabricator.new()
	crew.add_child(f)
	f.planet_id = pid
	f.set_process(false)
	var st := BotFabricator.state(pid)
	st["built"] = true
	st["mix"] = {"scoopie": 1}
	if pid == "verdance":
		st["protected"] = true
	f.cap = 400
	f.only_types = ["scoopie"]
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, sites, t, tier)
	return f


func _one(pid: String, deltas: PackedFloat64Array, start: Vector2, opts: Dictionary) -> Replay.Ledger:
	GameState.flags = {}
	GameState.currencies = {"cubes": BigNum.from_float(start.x), "parts": BigNum.from_float(start.y)}
	var f := _line(pid)
	var led := Replay.run(f, deltas, opts)
	f.get_parent().free()
	return led


func report() -> void:
	_grid = SphereGrid.new()
	_grid.generate(5)
	_grid.radius_m = SphereGrid.radius_for(5, 10.0)
	_terrain = SphereTerrain.new(_grid, 7)
	var keep := [GameState.flags, GameState.currencies, GameState.stats, GameState._income_log]
	GameState.stats = {}
	GameState._income_log = []
	for pid: String in ["verdance", "test_planet"]:
		var build := float(BotFabricator.settings(pid).build_s)
		var price := BotFabricator.robot_cost("scoopie", pid)
		var reserve := BotFabricator.reserve_for(null, pid) if pid == "verdance" else {}
		var total := build * 40.0
		var patterns := [["fixed 1/60 s", Replay.schedule("fixed", total)], ["fixed 0.1 s", Replay.schedule("fixed", total, 0.1)],
			["jitter 2% hitches", Replay.schedule("jitter", total, 0.0, 300, 0.02)],
			["jitter 26% hitches", Replay.schedule("jitter", total, 0.0, 303, 0.26)],
			["frames of 0.5 build", Replay.schedule("catchup", total, build * 0.5)],
			["frames of 0.9 build", Replay.schedule("catchup", total, build * 0.9)],
			["frames of 1 build", Replay.schedule("catchup", total, build)],
			["frames of 5 builds", Replay.schedule("catchup", total, build * 5.0)],
			["one frame", Replay.schedule("catchup", total, total)]]
		for mode: String in ["rich", "recursive"]:
			var opts := {}
			var start := Vector2(1e9, 1e9)
			if mode == "recursive":
				opts = {"rate": {"cubes": float(price.cubes) / (2.0 * build), "parts": float(price.parts) / (2.0 * build)}}
				start = Vector2(float(price.cubes) + float(reserve.get("cubes", 0.0)), float(price.parts) + float(reserve.get("parts", 0.0)))
			print("[f006] %s line, build %.0f s, %.0f s elapsed, %s wallet, ceiling %d robots" % [pid, build, total, mode, Replay.ceiling(total, build)])
			print("[f006]   %-20s %8s %5s %5s %9s %9s %9s %11s %6s" % ["pattern", "frames", "paid", "made", "max/tick", "same-tick", "avg build", "worst tick", "faults"])
			for p: Array in patterns:
				var led := _one(pid, p[1], start, opts)
				var avg := 0.0
				for b: float in led.build_times:
					avg += b / float(led.build_times.size())
				print("[f006]   %-20s %8d %5d %5d %9d %9d %8.1fs %9dus %6d" % [p[0], led.frames, led.paid, led.made,
					maxi(led.max_paid_in_tick, led.max_made_in_tick), led.same_tick_builds, avg, led.worst_tick_usec, led.faults.size()])
	GameState.flags = keep[0]
	GameState.currencies = keep[1]
	GameState.stats = keep[2]
	GameState._income_log = keep[3]
