extends GutTest
## [O244] Verdance Bot Fabricator: a priority order ("Build next") placed while a paid job is in
## assembly, paused, saving for the reserve, cancelled, hit by a manual hire or carried across a
## Continue. Seeded fuzz with an independent ledger (tools/opus/o244/priority_fuzz.gd, checks L1-L6).

const Fuzz := preload("res://tools/opus/o244/priority_fuzz.gd")


## A broken line for the ledger to catch: it ignores the queue and always builds from the mix.
class QueueBlindFab extends BotFabricator:
	func _order(st: Dictionary, allowed: Array[String]) -> String:
		if str(st.get("cur", "")) != "":
			return ""
		return _mix_order(st, st.made, allowed)

	func _pay_robot(nt: String) -> bool:
		var q: Array = BotFabricator.state(planet_id).get("queue", [])
		var keep := q.duplicate()
		var ok := super(nt)
		if ok and not keep.is_empty() and str(keep[0]) != nt:
			BotFabricator.state(planet_id)["queue"] = keep  # the request stays behind
		return ok


var _g: SphereGrid
var _t: SphereTerrain
var _flags: Dictionary
var _orbit: Dictionary
var _cur: Dictionary


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_orbit = GameState.orbit.duplicate(true)
	_cur = {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}


func after_each() -> void:
	GameState.flags = _flags
	GameState.orbit = _orbit
	for id: String in _cur:
		GameState.currencies[id] = BigNum.from_float(float(_cur[id]))


func _run(run_seed: int, steps: int, script: GDScript = null) -> Dictionary:
	var f := Fuzz.new()
	f.fab_script = script
	f.build(self, _g, _t, run_seed)
	for i: int in steps:
		f.step()
	var row := f.row()
	row["first"] = f.faults[0] if not f.faults.is_empty() else ""
	f.finish()
	return row


func test_priority_during_assembly_keeps_every_ledger_rule() -> void:
	var busy := 0
	var paid := 0
	var continues := 0
	for s: int in range(1, 11):
		var row := _run(s, 600)
		assert_eq(int(row.faults), 0, "seed %d: %s" % [s, row.first])
		busy += int(row.busy_requests)
		paid += int(row.requests_paid)
		continues += int(row.continues)
	assert_gt(busy, 50, "many requests were placed while another robot was being built")
	assert_gt(paid, 30)
	assert_gt(continues, 100)


func test_the_ledger_catches_a_line_that_skips_the_request() -> void:
	var faults := 0
	for s: int in range(1, 6):
		faults += int(_run(s, 600, QueueBlindFab).faults)
	assert_gt(faults, 0, "L3 fires when the mix is paid ahead of a waiting request")
