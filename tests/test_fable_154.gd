extends GutTest
## F154 | Rosters in which robots share a name, played against the same roster with the names
## made different. Report: F154_REPORT=1.

const Twin := preload("res://tools/fable/f154/twin_roster.gd")
const Candidate := preload("res://systems/fable/f154/crew_slot_centres.gd")
const TICKS := 2400  # four minutes
const SHAPES := {
	"two cleaners": [[0, 1]],
	"two haulers": [[2, 5]],
	"a cleaner and a hauler": [[0, 2]],
	"three cleaners and two haulers": [[0, 1, 3], [2, 5]],
}

var _g: SphereGrid
var _keep: Array


func before_all() -> void:
	_g = SphereGrid.for_hex_size(5, 10.0)


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(true), GameState.stats.duplicate(true), GameState.flags.duplicate(true)]


func after_each() -> void:
	GameState.currencies = _keep[0]
	GameState.stats = _keep[1]
	GameState.flags = _keep[2]


func _by_name(u: Dictionary) -> String:
	return "bot:" + str(u["name"])


func _run(saved: Dictionary, script: Script = null) -> Dictionary:
	var w := Twin.build(self, _g, saved, script)
	var crew: SphereCrew = w["crew"]
	var key := _by_name if script == null else Callable(crew, "_centre_key")
	var out := Twin.play(w, TICKS, key)
	out["robots"] = crew.units.size()
	Twin.drop(w)
	return out


func test_a_roster_with_shared_names_loads_whole_and_touches_nothing_else() -> void:
	GameState.flags["bay_orders_verdance"] = {"home": {"type": "scoopie", "paid": {"parts": 30.0, "cubes": 150.0}, "left": 0.0}}
	GameState.flags["robot_designs"] = {"scoopie": {"theme": "aurora", "glow": "mint"}}
	var flags := JSON.stringify(GameState.flags)
	var wallet := JSON.stringify(GameState.to_dict()["currencies"])
	var saved := Twin.roster(_g, 1, 6, SHAPES["three cleaners and two haulers"])
	var w := Twin.build(self, _g, saved)
	var back: Dictionary = JSON.parse_string(JSON.stringify((w["crew"] as SphereCrew).to_dict()))
	assert_eq((back["robots"] as Array).size(), 6, "no robot is merged into its namesake")
	for i: int in 6:
		var was: Dictionary = saved["robots"][i]
		var now: Dictionary = back["robots"][i]
		assert_eq([now["name"], now["type"], now["role"], now["carry"]], [was["name"], was["type"], was["role"], was["carry"]], "robot %d" % i)
		assert_almost_eq(float(now["hopper"]), float(was["hopper"]), 0.0001)
		assert_almost_eq(float(now["log"]["junk"]), float(was["log"]["junk"]), 0.0001)
	assert_eq(JSON.stringify(GameState.flags), flags, "the Bot Bay order and the type looks are as they were")
	assert_eq(JSON.stringify(GameState.to_dict()["currencies"]), wallet, "loading pays nothing")
	Twin.drop(w)


func test_names_alone_do_not_steer_the_crew() -> void:
	# Control for the comparison below: with no shared name, renaming every robot changes nothing.
	var saved := Twin.roster(_g, 2, 6, [])
	var other: Dictionary = saved.duplicate(true)
	for r: Dictionary in other["robots"]:
		r["name"] = "X" + str(r["name"])
	var a := _run(saved)
	var b := _run(other)
	assert_eq(Twin.first_split(a["trace"], b["trace"]), -1)
	assert_eq(a["starved"], 0)
	assert_gt(int(a["busy"]), 1000)


func test_shared_names_against_the_same_roster_renamed() -> void:
	var starved_total := 0
	var splits := 0
	var runs := 0
	for shape: String in SHAPES:
		for s: int in [11, 12, 13]:
			var saved := Twin.roster(_g, s, 6, SHAPES[shape])
			var a := _run(saved)
			var b := _run(Twin.renamed(saved))
			runs += 1
			var split := Twin.first_split(a["trace"], b["trace"])
			splits += 1 if split >= 0 else 0
			starved_total += int(a["starved"])
			if OS.get_environment("F154_REPORT") != "":
				print("F154 | %s | seed %d | first split at %s s | shared names: sold %.1f, dirty left %d, no-ring robot-ticks %d of %d | renamed: sold %.1f, dirty left %d, no-ring %d" % [
					shape, s, ("%.0f" % (split * 10 * Twin.DT)) if split >= 0 else "never", a["end"]["sold"], a["end"]["dirty"], a["starved"], a["busy"],
					b["end"]["sold"], b["end"]["dirty"], b["starved"]])
			for side: Dictionary in [a, b]:
				assert_eq(side["robots"], 6)
				assert_eq(side["shared"], 0, "%s seed %d: no two robots on one bale or one hex" % [shape, s])
				assert_lt(float(side["gap_drift"]), 0.01, "%s seed %d: every cube scooped is in a hopper, a bale, a load or sold once" % [shape, s])
			assert_eq(b["starved"], 0, "with different names every working robot keeps its junk ring")
	if OS.get_environment("F154_REPORT") != "":
		print("F154 | %d roster pairs | traces that split: %d | robot-ticks with no junk ring under shared names: %d" % [runs, splits, starved_total])
	if starved_total > 0 or splits > 0:
		pending("shared names change the run in %d of %d rosters and leave working robots without a junk ring for %d robot-ticks (docs/fable/F154.md)" % [splits, runs, starved_total])


func test_the_candidate_keeps_every_ring_and_changes_nothing_else() -> void:
	for shape: String in ["two cleaners", "three cleaners and two haulers"]:
		var saved := Twin.roster(_g, 11, 6, SHAPES[shape])
		var plain := _run(saved)
		var fixed := _run(saved, Candidate)
		assert_eq(fixed["starved"], 0, shape)
		assert_eq(Twin.first_split(plain["trace"], fixed["trace"]), -1, "%s: the crew does the same work" % shape)


func test_new_names_step_past_a_taken_one_on_verdance_only() -> void:
	var saved := Twin.roster(_g, 3, 3, [])
	var w := Twin.build(self, _g, saved)
	var crew: SphereCrew = w["crew"]
	var taken := str(saved["robots"][0]["name"])
	var stem := taken.get_slice("-", 0)
	assert_ne(crew.generated_name(stem, 0, true), taken)
	crew.planet_id = "ochre"
	var again := crew.generated_name(stem, 0, true)
	Twin.drop(w)
	# 16 stems and 100 numbers: the chance that a crew of n hired at a Bot Bay holds a repeat.
	var odds := {}
	for n: int in [6, 12, 24, 40]:
		var none := 1.0
		for i: int in n:
			none *= 1.0 - float(i) / float(Fleet.NAMES.size() * 100)
		odds[n] = snappedf(100.0 * (1.0 - none), 0.1)
	if OS.get_environment("F154_REPORT") != "":
		print("F154 | off Verdance a hire can repeat a name: asked for %s, got %s | chance of a repeat by crew size, percent: %s" % [taken, again, odds])
	if again == taken:
		pending("off Verdance a new hire can still be given a name already in the crew (%s percent by crew size)" % [odds])
