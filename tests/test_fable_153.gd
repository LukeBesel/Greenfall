extends GutTest
## F153 | One Continue with a ready robot, a played scratched CD, unfinished paint and a called crew.
## Every order of the player's next actions is run with the save at every point between them, and
## the countable result is compared with the same actions played without leaving the game.
## Report: F153_REPORT=1.

const Lab := preload("res://tools/fable/f153/resume_lab.gd")
const Candidate := preload("res://systems/fable/f153/crew_keeps_pending.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

var _g: SphereGrid
var _t: SphereTerrain
var _state: Dictionary
var _profile: Dictionary
var _lab: RefCounted


func before_all() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)


func before_each() -> void:
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_profile = CradleMode.profile
	_lab = Lab.new(self, _g, _t)


func after_each() -> void:
	_lab.drop()
	CradleMode.profile = _profile
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


# --- Scripts -------------------------------------------------------------------------------
# R release the robot, D play the disc, A robots work until one painted hex is left,
# L Lumi cleans what is left of the paint, B two more seconds of the clock, Z robots finish the paint.

func _do(step: String) -> void:
	match step:
		"R":
			_lab.release()
		"D":
			_lab.spend()
		"A":
			_lab.run(func() -> bool: return _lab.dirty_paint().size() <= 1, 3000)
		"L":
			_lab.lumi_cleans(_lab.dirty_paint())
		"B":
			_lab.run(func() -> bool: return false, 20)
		"Z":
			_lab.run(func() -> bool: return _lab.zone_left() == 0, 3000)


## Plays `script`, leaving and continuing before step `save_at` (-1: never leaves).
func _play(script: String, save_at: int, with: Dictionary = {}) -> Dictionary:
	_lab.fresh(with)
	for i: int in script.length():
		if i == save_at:
			_lab.resume(_lab.save())
		_do(script[i])
	if save_at == script.length():
		_lab.resume(_lab.save())
	_lab.run(func() -> bool: return false, 20)
	var out: Dictionary = _lab.outcome()
	_lab.drop()
	return out


func _orders(fixed: String, free: String) -> Array[String]:
	# Every interleaving that keeps `fixed` in its order.
	var out: Array[String] = [fixed]
	for ch: String in free:
		var next: Array[String] = []
		for s: String in out:
			for at: int in s.length() + 1:
				next.append(s.substr(0, at) + ch + s.substr(at))
		out = next
	return out


func _differences(a: Dictionary, b: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for k: String in a:
		if a[k] != b[k]:
			out.append("%s %s, not %s" % [k, b[k], a[k]])
	return out


func _sweep(scripts: Array[String], with: Dictionary = {}) -> Dictionary:
	var runs := 0
	var odd := {}
	var refs := {}
	for script: String in scripts:
		var ref := _play(script, -1, with)
		refs[str(ref)] = int(refs.get(str(ref), 0)) + 1
		for at: int in script.length() + 1:
			runs += 1
			var d := _differences(ref, _play(script, at, with))
			if not d.is_empty():
				odd["%s saved before step %d" % [script, at + 1]] = d
	return {"runs": runs, "odd": odd, "refs": refs}


func test_the_four_survive_one_continue_in_every_order_when_robots_finish_the_paint() -> void:
	var r := _sweep(_orders("Z", "RD"))
	if OS.get_environment("F153_REPORT") != "":
		print("F153 | robots finish the paint | %d resumed runs | distinct results without leaving: %d | differences: %s" % [r["runs"], r["refs"].size(), r["odd"]])
	assert_eq(r["refs"].size(), 1, "the order of the three actions does not change what can be counted: %s" % [r["refs"].keys()])
	assert_eq(r["odd"], {}, "a Continue anywhere gives the same counts")
	var one: Dictionary = _play("RDZ", 1)
	assert_eq(one["scoopies"], 3)
	assert_eq(one["robots_built"], 1)
	assert_eq(one["order_waiting"], 0)
	assert_almost_eq(float(one["parts_paid"]), _lab.order_parts, 0.011)
	assert_eq([one["disc_in_case"], one["disc_plays"], one["discs_played_stat"], one["disc_after_next_continue"]], [0, 1, 1, 0])
	assert_eq([one["paint_left"], one["paint_dirty"], one["paint_pending"]], [0, 0, 0])
	assert_eq(one["area_clean_cues"], [4])


func test_the_called_crew_is_called_again_after_continue() -> void:
	_lab.fresh()
	_lab.run(func() -> bool: return false, 30)
	var before: int = _lab.called()
	_lab.resume(_lab.save())
	_lab.run(func() -> bool: return false, 30)
	assert_gt(before, 0)
	assert_eq(_lab.called(), before)
	assert_eq(_lab.crew._pending_area.size(), 4)
	assert_eq(_lab.fleet.bay_orders().size(), 1)
	assert_true(_lab.release())
	assert_false(_lab.release())


func test_lumi_finishing_the_paint_in_every_order() -> void:
	var r := _sweep(_orders("ALB", "RD"))
	var kinds := {}
	for where: String in r["odd"]:
		var what := "; ".join(r["odd"][where])
		kinds[what] = int(kinds.get(what, 0)) + 1
	if OS.get_environment("F153_REPORT") != "":
		print("F153 | Lumi finishes the paint | %d resumed runs | distinct results without leaving: %d | runs that differ: %d | kinds: %s" % [
			r["runs"], r["refs"].size(), r["odd"].size(), kinds])
		for where: String in r["odd"]:
			print("F153 |   ", where, " | ", r["odd"][where])
	assert_eq(r["refs"].size(), 1, "the order of the actions does not change what can be counted: %s" % [r["refs"].keys()])
	# Minimised: does the difference need the robot or the disc at all?
	var smallest := _sweep(["ALB"], {"robot": false, "disc": false})
	if OS.get_environment("F153_REPORT") != "":
		print("F153 | paint alone, Lumi finishes | %d resumed runs | differences: %s" % [smallest["runs"], smallest["odd"]])
	if not r["odd"].is_empty():
		pending("%d of %d resumed runs differ, all of one kind: %s (docs/fable/F153.md)" % [r["odd"].size(), r["runs"], kinds.keys()])


func test_the_candidate_crew_gives_the_cue_wherever_the_save_falls() -> void:
	_lab.crew_script = Candidate
	var r := _sweep(_orders("ALB", "RD"))
	var plain := _sweep(_orders("Z", "RD"))
	if OS.get_environment("F153_REPORT") != "":
		print("F153 | candidate crew | Lumi finishes: %d resumed runs, differences %d | robots finish: %d resumed runs, differences %d" % [
			r["runs"], r["odd"].size(), plain["runs"], plain["odd"].size()])
	assert_eq(r["odd"], {})
	assert_eq(plain["odd"], {})
	assert_eq(r["refs"].size(), 1)
	# A save written by today's crew still loads.
	_lab.crew_script = null
	_lab.fresh()
	var old: Dictionary = _lab.save()
	_lab.crew_script = Candidate
	_lab.resume(old)
	assert_eq(_lab.crew._pending_area.size(), 4)
	_do("Z")
	assert_eq(_lab.finished, [4] as Array[int])
