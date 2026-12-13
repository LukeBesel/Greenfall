extends GutTest
## [VD19, issue #98] A paid Bot Fabricator order whose delivery is blocked: the spawn callback
## (BotFabricator.spawn_fn) answers false for three delivery attempts, then true again ("the bay
## reopens"). Contract checked: the order already paid is delivered once, as the type that was
## paid for, and nothing more is charged. Every tick's currency deltas and queue state are logged
## as `[vd19]` lines (docs/qa/claude/vd19.md).
##
## SIMULATED: the blocked bay is a wrapper round the real BotFabricator.spawn_on_globe that returns
## false while blocked (on c11b84d9 spawn_on_globe itself always returns true; the false branch of
## _tick_line is the flat Fleet's path and the spawn_fn contract). The fixture is the one in
## tests/test_bot_fabricator.gd (a level-5 SphereGrid crew, no world). No production file changed.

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


## The harness: a Fabricator on the test crew whose delivery fails while gate[0] > 0 (each failed
## call takes one off), and a log of every spawn call and every robot_made signal.
class Rig:
	var f: BotFabricator
	var crew: SphereCrew
	var gate: Array = [0]
	var calls: Array = []  # [type, ok]
	var made_events: Array = []


func _rig(crew: SphereCrew, block_n: int) -> Rig:
	var r := Rig.new()
	r.crew = crew
	r.gate[0] = block_n
	var f := BotFabricator.new()
	add_child_autofree(f)
	f.planet_id = "vd19_planet"
	f.set_process(false)
	BotFabricator.state("vd19_planet")["built"] = true
	f.cap = 6
	f.only_types = ["scoopie", "haulbug"]
	f.count_fn = func() -> int: return crew.robots().size()
	var gate: Array = r.gate
	var calls: Array = r.calls
	f.spawn_fn = func(t: String, tier: int) -> bool:
		if int(gate[0]) > 0:
			gate[0] = int(gate[0]) - 1
			calls.append([t, false])
			return false
		calls.append([t, true])
		return BotFabricator.spawn_on_globe(crew, [{"cell": 100}], t, tier)
	var ev: Array = r.made_events
	f.robot_made.connect(func(t: String) -> void: ev.append(t))
	r.f = f
	return r


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func _line(tag: String, r: Rig, m0: Vector2, prev: Vector2) -> String:
	var st: Dictionary = BotFabricator.state("vd19_planet")
	var m: Vector2 = _money()
	return "[vd19] %s cubes %+.0f (total %+.0f) parts %+.0f (total %+.0f) cur=%s t=%.2f queue=%s made=%s robots=%d made_events=%d robots_built=%d calls=%s status=%s" % [
		tag, m.x - prev.x, m.x - m0.x, m.y - prev.y, m.y - m0.y, str(st["cur"]), float(st["t"]),
		str(st["queue"]), str(st["made"]), r.crew.robots().size(), r.made_events.size(),
		int(GameState.stats.get("robots_built", 0)), str(r.calls), r.f.status]


## Runs ticks of `dt` until `n_calls` delivery calls happened (or `limit` ticks), logging each tick
## that changed money or the line. Returns the log.
func _run(r: Rig, dt: float, n_calls: int, limit: int) -> Array[String]:
	var out: Array[String] = []
	var m0: Vector2 = _money()
	var prev: Vector2 = m0
	var last_calls: int = 0
	var last_cur: String = ""
	for i: int in limit:
		r.f.tick(dt)
		var cur: String = str(BotFabricator.state("vd19_planet")["cur"])
		if _money() != prev or r.calls.size() != last_calls or cur != last_cur:
			var tag: String = "tick %d (blocked call)" % i if r.calls.size() > last_calls and not bool(r.calls[-1][1]) else "tick %d" % i
			out.append(_line(tag, r, m0, prev))
			prev = _money()
			last_calls = r.calls.size()
			last_cur = cur
		if r.calls.size() >= n_calls:
			break
	return out


func _scenario(dt: float, limit: int) -> Dictionary:
	var crew: SphereCrew = _crew()
	var r: Rig = _rig(crew, 3)
	GameState.currencies["cubes"] = BigNum.from_float(1e6)
	GameState.currencies["parts"] = BigNum.from_float(1e5)
	GameState.stats["robots_built"] = 0
	r.f.set_mix({"scoopie": 1})
	r.f.enqueue("haulbug")  # the paid order: a one-off Haul Bug ahead of a Scoopie-only mix
	var m0: Vector2 = _money()
	var log: Array[String] = _run(r, dt, 4, limit)  # three blocked deliveries, then one open
	for s: String in log:
		print(s)
	var c_h: Dictionary = BotFabricator.robot_cost("haulbug")
	return {"r": r, "spent": m0 - _money(), "cost": Vector2(float(c_h["cubes"]), float(c_h["parts"]))}


func _check(res: Dictionary, what: String) -> void:
	var r: Rig = res["r"]
	var spent: Vector2 = res["spent"]
	var cost: Vector2 = res["cost"]
	print("[vd19] %s: spent %.0f cubes / %.0f parts for %d robot(s); one Haul Bug costs %.0f / %.0f; deliveries %s; robot_made %s" % [
		what, spent.x, spent.y, r.crew.robots().size(), cost.x, cost.y, str(r.calls), str(r.made_events)])
	assert_eq(r.crew.robots().size(), 1, what + ": one robot delivered")
	assert_eq(r.made_events, ["haulbug"], what + ": one robot_made signal, for the paid Haul Bug")
	assert_eq(int(GameState.stats.get("robots_built", 0)), 1, what + ": robots_built counts one")
	assert_eq(str(r.crew.robots()[0]["type"]) if not r.crew.robots().is_empty() else "", "haulbug", what + ": the robot delivered is the type that was paid for")
	assert_almost_eq(spent.x, cost.x, 0.5, what + ": cubes charged once (one Haul Bug)")
	assert_almost_eq(spent.y, cost.y, 0.5, what + ": parts charged once (one Haul Bug)")
	var calls_types: Array = r.calls.map(func(c: Array) -> String: return str(c[0]))
	assert_eq(calls_types, ["haulbug", "haulbug", "haulbug", "haulbug"], what + ": every retry delivers the same order")


## Control: no block. One order, one debit, one delivery.
func test_vd19_control_unblocked_order_delivers_once() -> void:
	var crew: SphereCrew = _crew()
	var r: Rig = _rig(crew, 0)
	GameState.currencies["cubes"] = BigNum.from_float(1e6)
	GameState.currencies["parts"] = BigNum.from_float(1e5)
	GameState.stats["robots_built"] = 0
	r.f.set_mix({"scoopie": 1})
	r.f.enqueue("haulbug")
	var m0: Vector2 = _money()
	var log: Array[String] = _run(r, 1.0 / 60.0, 1, 60 * 60)
	for s: String in log:
		print(s)
	var c_h: Dictionary = BotFabricator.robot_cost("haulbug")
	assert_eq(r.made_events, ["haulbug"])
	assert_almost_eq((m0 - _money()).x, float(c_h["cubes"]), 0.5)
	assert_almost_eq((m0 - _money()).y, float(c_h["parts"]), 0.5)


## Each tick is a whole build (build_s): every tick reaches a delivery.
func test_vd19_blocked_three_whole_build_ticks_then_open() -> void:
	_check(_scenario(float(BotFabricator.cfg()["build_s"]), 20), "whole-build ticks")


## 60 fps frames: the bay stays shut for three delivery attempts (one per build_s while blocked).
func test_vd19_blocked_three_deliveries_at_60fps_then_open() -> void:
	_check(_scenario(1.0 / 60.0, 60 * 60 * 3), "60 fps frames")
