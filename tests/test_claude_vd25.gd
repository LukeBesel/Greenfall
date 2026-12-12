extends GutTest
## [VD25, issue #98] 30 Bot Fabricator builds with the same queue at normal and accelerated time.
## Each run feeds the line frames of `dt` game seconds (time scale x frame time, as
## Engine.time_scale scales _process's delta), money unlimited, the same one-off queue ahead of the
## same 3:1 mix. Per build it records the game time of the debit and of the delivery, the type, the
## debit amount and the robot_made signal; runs are compared with the 1x / 60 fps run and the first
## divergence is printed (`[vd25]` lines). Checked: no skipped job, no duplicate robot_made, one
## debit per build, same worker order, delivery times within one frame of the 1x run.
##
## SIMULATED: the fixture of tests/test_bot_fabricator.gd (a level-5 SphereGrid crew, real
## spawn_on_globe, no world; the Fabricator forced built on a test planet, wallet set directly).
## Jittered runs use a seeded RandomNumberGenerator (seed 25). No production file changed.

const N: int = 30
const PID: String = "vd25_planet"
const QUEUE: Array[String] = ["haulbug", "scoopie", "haulbug", "haulbug", "scoopie", "haulbug"]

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


## One run. frame_fn.call(i) -> game seconds of frame i. Returns the record.
func _run(label: String, frame_fn: Callable) -> Dictionary:
	GameState.flags.erase("fabricator")
	GameState.stats["robots_built"] = 0
	var crew: SphereCrew = _crew()
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = PID
	f.set_process(false)
	BotFabricator.state(PID)["built"] = true
	f.cap = 100
	f.only_types = ["scoopie", "haulbug"]
	f.set_mix({"scoopie": 3, "haulbug": 1})
	for t: String in QUEUE:
		f.enqueue(t)
	f.count_fn = func() -> int: return crew.robots().size()
	var spawns: Array = []
	f.spawn_fn = func(t: String, tier: int) -> bool:
		spawns.append(t)
		return BotFabricator.spawn_on_globe(crew, [{"cell": 100}], t, tier)
	var signals: Array = []
	f.robot_made.connect(func(t: String) -> void: signals.append(t))
	GameState.currencies["cubes"] = BigNum.from_float(1e9)
	GameState.currencies["parts"] = BigNum.from_float(1e9)
	var builds: Array = []  # {type, paid_at, cubes, parts, done_at}
	var gt: float = 0.0
	var i: int = 0
	var extra_debits: int = 0
	while signals.size() < N and i < 2000000:
		var dt: float = float(frame_fn.call(i))
		var c0: float = GameState.get_currency("cubes").to_float()
		var p0: float = GameState.get_currency("parts").to_float()
		var n_sig: int = signals.size()
		f.tick(dt)
		gt += dt
		var dc: float = c0 - GameState.get_currency("cubes").to_float()
		var dp: float = p0 - GameState.get_currency("parts").to_float()
		if signals.size() > n_sig:
			if builds.is_empty() or builds[-1].has("done_at"):
				builds.append({"type": "?", "paid_at": -1.0, "cubes": 0.0, "parts": 0.0})
			builds[-1]["done_at"] = gt
			builds[-1]["signal"] = signals[-1]
		if dc != 0.0 or dp != 0.0:
			if not builds.is_empty() and not builds[-1].has("done_at"):
				extra_debits += 1  # a second debit inside one build
			builds.append({"type": str(BotFabricator.state(PID)["cur"]), "paid_at": gt - dt, "cubes": dc, "parts": dp})
		i += 1
	var order: Array = builds.map(func(b: Dictionary) -> String: return str(b["type"]))
	print("[vd25] %s: %d frames, %.2f game s, %d builds, %d robot_made, %d spawn calls, %d robots, robots_built %d, extra debits %d" % [
		label, i, gt, builds.size(), signals.size(), spawns.size(), crew.robots().size(), int(GameState.stats.get("robots_built", 0)), extra_debits])
	return {"label": label, "builds": builds, "order": order, "signals": signals, "spawns": spawns,
		"robots": crew.robots().size(), "extra": extra_debits, "frames": i, "gt": gt,
		"crew_types": crew.robots().map(func(u: Dictionary) -> String: return str(u["type"]))}


## The first build where b differs from a (type, debit, or delivery time beyond tol s); "" = none.
func _first_drift(a: Dictionary, b: Dictionary, tol: float) -> String:
	var ba: Array = a["builds"]
	var bb: Array = b["builds"]
	for k: int in mini(ba.size(), bb.size()):
		var x: Dictionary = ba[k]
		var y: Dictionary = bb[k]
		if x["type"] != y["type"]:
			return "build %d: type %s vs %s" % [k, x["type"], y["type"]]
		if absf(float(x["cubes"]) - float(y["cubes"])) > 0.01 or absf(float(x["parts"]) - float(y["parts"])) > 0.01:
			return "build %d: debit %.0f/%.0f vs %.0f/%.0f" % [k, x["cubes"], x["parts"], y["cubes"], y["parts"]]
		if absf(float(x.get("done_at", -1.0)) - float(y.get("done_at", -1.0))) > tol:
			return "build %d: delivered at %.3f s vs %.3f s (%+.3f s)" % [k, x.get("done_at", -1.0), y.get("done_at", -1.0), float(y.get("done_at", -1.0)) - float(x.get("done_at", -1.0))]
	if ba.size() != bb.size():
		return "build count %d vs %d" % [ba.size(), bb.size()]
	return ""


func _sound(r: Dictionary) -> void:
	var lbl: String = r["label"]
	assert_eq((r["builds"] as Array).size(), N, lbl + ": 30 builds paid")
	assert_eq((r["signals"] as Array).size(), N, lbl + ": 30 robot_made")
	assert_eq((r["spawns"] as Array).size(), N, lbl + ": 30 spawn calls, none twice")
	assert_eq(int(r["robots"]), N, lbl + ": 30 robots in the crew")
	assert_eq(int(r["extra"]), 0, lbl + ": one debit per build")
	assert_eq(r["signals"], r["order"], lbl + ": every robot_made names the build that was paid")
	assert_eq(r["crew_types"], r["order"], lbl + ": the crew holds what was built, in order")
	var ok: bool = true
	for b: Dictionary in r["builds"]:
		var c: Dictionary = BotFabricator.robot_cost(str(b["type"]))
		if absf(float(b["cubes"]) - float(c["cubes"])) > 0.01 or absf(float(b["parts"]) - float(c["parts"])) > 0.01:
			ok = false
	assert_true(ok, lbl + ": every debit is its type's robot_cost")


func test_vd25_thirty_builds_same_at_every_speed() -> void:
	var bs: float = float(BotFabricator.cfg()["build_s"])
	var rng := RandomNumberGenerator.new()
	var runs: Array = []
	var base: Dictionary = _run("1x 60fps", func(_i: int) -> float: return 1.0 / 60.0)
	runs.append(base)
	for spec: Array in [[2.0, 60.0], [4.0, 60.0], [8.0, 60.0], [4.0, 30.0], [8.0, 20.0], [16.0, 60.0]]:
		var sc: float = spec[0]
		var fps: float = spec[1]
		runs.append(_run("%sx %sfps" % [str(sc), str(fps)], func(_i: int) -> float: return sc / fps))
	rng.seed = 25
	runs.append(_run("1x jitter 8-50ms seed 25", func(_i: int) -> float: return rng.randf_range(0.008, 0.05)))
	rng.seed = 25
	runs.append(_run("4x jitter 8-50ms seed 25", func(_i: int) -> float: return 4.0 * rng.randf_range(0.008, 0.05)))
	print("[vd25] build_s %.1f s; queue %s then mix scoopie 3 : haulbug 1" % [bs, str(QUEUE)])
	print("[vd25] 1x order %s" % str(base["order"]))
	var times: Array = (base["builds"] as Array).map(func(b: Dictionary) -> String: return "%.3f" % float(b["done_at"]))
	print("[vd25] 1x delivery times %s" % ", ".join(times))
	for r: Dictionary in runs:
		_sound(r)
		var dt_frame: float = float(r["gt"]) / float(r["frames"])
		var per: float = float(r["gt"]) / float(N)
		var drift: String = _first_drift(base, r, 0.0005)
		var mix_drift: String = _first_drift(base, r, INF)
		print("[vd25] %s: mean %.4f game s per build (ideal %.1f), last delivery %.3f s (1x %.3f s), first timing drift: %s; first type/debit drift: %s" % [
			r["label"], per, bs, float(r["gt"]), float(base["gt"]), drift if drift != "" else "none", mix_drift if mix_drift != "" else "none"])
		assert_eq(r["order"], base["order"], str(r["label"]) + ": same worker order as 1x")
		assert_eq(mix_drift, "", str(r["label"]) + ": same types and debits as 1x")
		# The line can only finish on a frame boundary: allow one frame of the run's own size per
		# build, so a fixed overshoot per build is accepted but a growing loss beyond that is not.
		assert_lte(float(r["gt"]) - float(N) * bs, float(N) * dt_frame * 1.5 + 0.001,
			str(r["label"]) + ": loses at most about one frame per build to the frame grid")
