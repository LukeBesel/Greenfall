extends GutTest
## [VD23, issue #98] The Bot Fabricator short of cubes only, of parts only, then of both. Each time
## the wallet is topped up to exactly one build (the next robot's cost; one cube or part less first),
## and every debit is accounted for: what it was for, whether it equals that type's robot_cost, and
## whether the job the line waits on (upcoming(1) while "Waiting for cubes and parts.") is the job it
## then builds. The build order must equal an unlimited-money control's. `[vd23]` lines.
##
## SIMULATED: the fixture of tests/test_bot_fabricator.gd (a level-5 SphereGrid crew, real
## spawn_on_globe, no world; the Fabricator is a Tidewell unlock, here forced built on a test planet).
## No production file changed.

const N_BUILDS: int = 8
const PID: String = "vd23_planet"

var _g5: SphereGrid
var _t5: SphereTerrain
var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = {}
	for id: String in ["cubes", "parts"]:
		_cur[id] = GameState.get_currency(id).to_float()


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))


func _crew() -> SphereCrew:
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	return crew


func _fab(crew: SphereCrew, made_log: Array) -> BotFabricator:
	GameState.flags.erase("fabricator")
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = PID
	f.set_process(false)
	BotFabricator.state(PID)["built"] = true
	f.cap = 50
	f.only_types = ["scoopie", "haulbug"]
	f.set_mix({"scoopie": 3, "haulbug": 1})
	f.enqueue("haulbug")  # one one-off ahead of the mix, so the first job is the dear one
	f.count_fn = func() -> int: return crew.robots().size()
	f.spawn_fn = func(t: String, tier: int) -> bool: return BotFabricator.spawn_on_globe(crew, [{"cell": 100}], t, tier)
	f.robot_made.connect(func(t: String) -> void: made_log.append(t))
	return f


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func _wallet(c: float, p: float) -> void:
	GameState.currencies["cubes"] = BigNum.from_float(c)
	GameState.currencies["parts"] = BigNum.from_float(p)


func _ticks(f: BotFabricator, n: int, dt: float) -> Array:
	## Ticks n frames; returns the debits seen, [frame, d_cubes, d_parts, cur after].
	var out: Array = []
	for i: int in n:
		var m: Vector2 = _money()
		f.tick(dt)
		var d: Vector2 = m - _money()
		if d != Vector2.ZERO:
			out.append([i, d.x, d.y, str(BotFabricator.state(PID)["cur"])])
	return out


## Unlimited money: the order the line builds.
func _control() -> Array:
	var crew: SphereCrew = _crew()
	var made: Array = []
	var f: BotFabricator = _fab(crew, made)
	_wallet(1e9, 1e9)
	var bs: float = float(BotFabricator.cfg()["build_s"])
	for i: int in N_BUILDS:
		f.tick(0.01)
		f.tick(bs)
	return made


## mode: "cubes" (cubes short, parts plenty), "parts", "both". Returns the build order and checks.
func _short(mode: String) -> Dictionary:
	var crew: SphereCrew = _crew()
	var made: Array = []
	var f: BotFabricator = _fab(crew, made)
	var plenty: float = 1e6
	_wallet(0.0 if mode != "parts" else plenty, 0.0 if mode != "cubes" else plenty)
	var bs: float = float(BotFabricator.cfg()["build_s"])
	var faults: Array[String] = []
	var debits: Array = []
	for b: int in N_BUILDS:
		# Starved: three seconds of 60 fps frames, nothing may be charged or started.
		var d0: Array = _ticks(f, 180, 1.0 / 60.0)
		var want: String = f.upcoming(1)[0] if not f.upcoming(1).is_empty() else ""
		var waited_on: String = want
		if not d0.is_empty():
			faults.append("build %d: charged while short %s" % [b, str(d0)])
		if f.status != "Waiting for cubes and parts.":
			faults.append("build %d: status '%s' while short" % [b, f.status])
		var c: Dictionary = BotFabricator.robot_cost(want)
		var need: Vector2 = Vector2(float(c["cubes"]), float(c["parts"]))
		# One under first: still nothing.
		var m: Vector2 = _money()
		var under: Vector2 = Vector2(need.x - 1.0 if mode != "parts" else m.x, need.y - 1.0 if mode != "cubes" else m.y)
		_wallet(under.x, under.y)
		var d1: Array = _ticks(f, 60, 1.0 / 60.0)
		if not d1.is_empty():
			faults.append("build %d: charged one short %s" % [b, str(d1)])
		want = f.upcoming(1)[0]
		if want != waited_on:
			faults.append("build %d: blocked job changed %s -> %s with no player input" % [b, waited_on, want])
		# Exactly one build.
		_wallet(need.x if mode != "parts" else under.x, need.y if mode != "cubes" else under.y)
		var before: Vector2 = _money()
		var d2: Array = _ticks(f, 2, 1.0 / 60.0)
		var started: String = str(BotFabricator.state(PID)["cur"])
		var n_before: int = made.size()
		var d3: Array = _ticks(f, int(ceil(bs * 60.0)) + 2, 1.0 / 60.0)
		var after: Vector2 = _money()
		var spent: Vector2 = before - after
		var got: String = str(made[n_before]) if made.size() > n_before else ""
		var line: String = "[vd23] %s build %d: waited on %s (cost %.0f / %.0f), topped up to %.0f / %.0f, started %s, delivered %s, debits %s then %s, spent %.0f / %.0f, left %.0f / %.0f" % [
			mode, b, waited_on, need.x, need.y, before.x, before.y, started, got, str(d2), str(d3), spent.x, spent.y, after.x, after.y]
		print(line)
		debits.append([waited_on, spent.x, spent.y])
		if started != waited_on:
			faults.append("build %d: waited on %s, started %s" % [b, waited_on, started])
		if got != waited_on:
			faults.append("build %d: waited on %s, delivered %s" % [b, waited_on, got])
		if d2.size() + d3.size() != 1:
			faults.append("build %d: %d debits for one build %s %s" % [b, d2.size() + d3.size(), str(d2), str(d3)])
		var expect_spent: Vector2 = Vector2(need.x, need.y)
		if absf(spent.x - expect_spent.x) > 0.01 or absf(spent.y - expect_spent.y) > 0.01:
			faults.append("build %d: spent %s, cost %s" % [b, str(spent), str(expect_spent)])
		if mode != "parts" and after.x > 0.01:
			faults.append("build %d: %.2f cubes left after an exact top-up" % [b, after.x])
		if mode != "cubes" and after.y > 0.01:
			faults.append("build %d: %.2f parts left after an exact top-up" % [b, after.y])
	for s: String in faults:
		print("[vd23] %s FAULT %s" % [mode, s])
	return {"order": made, "faults": faults, "debits": debits}


func _run(mode: String) -> void:
	var ctl: Array = _control()
	var r: Dictionary = _short(mode)
	print("[vd23] %s order %s, control %s" % [mode, str(r["order"]), str(ctl)])
	assert_eq(r["faults"], [] as Array[String], mode + ": every debit accounted for")
	assert_eq(r["order"], ctl, mode + ": same build order as with unlimited money")
	assert_eq(int(BotFabricator.state(PID)["made"].get("haulbug", 0)) + int(BotFabricator.state(PID)["made"].get("scoopie", 0)), N_BUILDS)


func test_vd23_short_of_cubes_only() -> void:
	_run("cubes")


func test_vd23_short_of_parts_only() -> void:
	_run("parts")


func test_vd23_short_of_both() -> void:
	_run("both")


## The player changes the mix while the line waits: the waited-on job follows the new mix (shown so
## the report can say whether the blocked job changes; nothing has been paid, so no debit moves).
func test_vd23_blocked_job_follows_a_mix_change_without_a_debit() -> void:
	var crew: SphereCrew = _crew()
	var made: Array = []
	var f: BotFabricator = _fab(crew, made)
	f.clear_queue()
	_wallet(0.0, 0.0)
	_ticks(f, 30, 1.0 / 60.0)
	var a: String = f.upcoming(1)[0]
	f.set_mix({"scoopie": 0, "haulbug": 1})
	var d: Array = _ticks(f, 30, 1.0 / 60.0)
	var b: String = f.upcoming(1)[0]
	print("[vd23] mix change while short: waited on %s, then %s; debits %s; cur '%s'" % [a, b, str(d), str(BotFabricator.state(PID)["cur"])])
	assert_eq(a, "scoopie")
	assert_eq(b, "haulbug", "nothing paid yet, so the waited-on job follows the mix")
	assert_eq(d, [], "no debit while short")
	assert_eq(str(BotFabricator.state(PID)["cur"]), "", "no job held in the bay while short")
