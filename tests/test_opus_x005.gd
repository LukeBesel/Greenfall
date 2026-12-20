extends GutTest
## X005 · far robots take turns (the diff in docs/opus/X005.md, ported from Fable F094's
## systems/fable/f094/far_turns.gd onto SphereCrew.tick). Production SphereCrew on a level-5 grid
## (as tests/test_opus_251.gd builds it), every robot far. Checks: no frame steps more than
## ceil(far / K) far robots; every robot steps about once per far_every and is handed all of its
## time (no time lost or counted twice); the turn count grows with the far crew and is capped;
## run_far does not hand its time on twice; nothing new is saved. Pending on a crew without the diff.

const MIX: Array[String] = ["scoopie", "scoopie", "scoopie", "haulbug"]
const DT := 1.0 / 60.0

var grid: SphereGrid
var _saved: Dictionary
var _active: SphereCrew


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)


func before_each() -> void:
	_saved = {"c": GameState.currencies, "s": GameState.stats, "f": GameState.flags, "i": GameState._income_log}
	_active = SphereCrew.active
	GameState.currencies = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log = []


func after_each() -> void:
	GameState.currencies = _saved["c"]
	GameState.stats = _saved["s"]
	GameState.flags = _saved["f"]
	GameState._income_log = _saved["i"]
	SphereCrew.active = _active


func _crew(n: int) -> SphereCrew:
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = func(_d: Vector3) -> float: return 0.0
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.set_process(false)
	crew.setup(grid, SphereCells.new(grid.cell_count()), null, surface, SphereSwarm.new(surface))
	var hubs := PackedInt32Array([0, grid.cell_count() / 3, 2 * grid.cell_count() / 3])
	crew.hub_cell = hubs[0]
	crew.depot_cell = hubs[0]
	crew.hubs = hubs
	crew.rings = 6
	for k: int in n:
		var hub: int = hubs[k % hubs.size()]
		var around := grid.cells_around(hub, 2)
		crew.spawn(MIX[(k / hubs.size()) % MIX.size()], 0, around[(k + 1) % around.size()], hub, "X005-%04d" % k)
	return crew


## Ticks the crew for `seconds` at DT; per robot: steps, time handed on, longest gap.
func _drive(crew: SphereCrew, seconds: float) -> Dictionary:
	var n := crew.units.size()
	var steps := PackedInt32Array()
	steps.resize(n)
	var handed := PackedFloat64Array()
	handed.resize(n)
	var gap := PackedFloat64Array()
	gap.resize(n)
	var most := 0
	var ticks := int(round(seconds / DT))
	for i: int in ticks:
		var before := PackedFloat64Array()
		before.resize(n)
		for j: int in n:
			before[j] = float(crew.units[j]["far_t"])
		crew.tick(DT)
		var stepped := 0
		for j: int in n:
			var now: float = float(crew.units[j]["far_t"])
			if now != before[j]:
				stepped += 1
				steps[j] += 1
				handed[j] += now - before[j]
				gap[j] = maxf(gap[j], now - before[j])
		most = maxi(most, stepped)
	return {"steps": steps, "handed": handed, "gap": gap, "most": most, "ticks": ticks}


func test_turns_bound_each_frame_and_keep_every_robots_time() -> void:
	var crew := _crew(500)
	if not "far_turns" in crew:
		pending("far turns diff not applied (base)")
		return
	assert_eq(crew.near_count(), 0, "no focus: every robot is far")
	var start := crew._t
	var r := _drive(crew, 20.0)
	var k: int = crew._far_k
	assert_eq(k, maxi(crew.far_turns, ceili(500.0 / float(crew.far_per_turn))), "turns from the far crew's size, at least far_turns")
	assert_lte(int(r["most"]), ceili(500.0 / float(k)), "no frame steps more than one group")
	var elapsed: float = crew._t - start
	for j: int in 500:
		var handed: float = float(r["handed"][j])
		# All time up to this robot's last step was handed on; what is left is under one round.
		assert_between(elapsed - handed, -1e-6, crew.far_every + 2.0 * DT, "robot %d keeps its time" % j)
		assert_lte(float(r["gap"][j]), crew.far_every + 2.0 * DT + 1e-6, "robot %d steps once per far_every" % j)
		assert_between(int(r["steps"][j]), 70, 81, "robot %d steps ~4 a second" % j)


func test_turn_count_scales_with_fleet_and_is_capped() -> void:
	# [robots, far_per_turn, turns]: the default 240 gives 4 up to 960 far robots and 9 at 2000.
	for case: Array in [[98, 240, 4], [500, 240, 4], [1000, 240, 5], [2000, 240, 9], [500, 120, 5], [2000, 120, 16], [2000, 0, 4]]:
		var crew := _crew(int(case[0]))
		if not "far_turns" in crew:
			pending("far turns diff not applied (base)")
			return
		crew.far_per_turn = int(case[1])
		var r := _drive(crew, 1.0)
		assert_eq(crew._far_k, int(case[2]), "%d robots, %d per turn" % [case[0], case[1]])
		assert_lte(int(r["most"]), ceili(float(case[0]) / float(crew._far_k)), "%d robots: one group a frame" % case[0])
		crew.queue_free()


func test_one_turn_steps_everyone_together_like_base() -> void:
	var crew := _crew(98)
	if not "far_turns" in crew:
		pending("far turns diff not applied (base)")
		return
	crew.far_turns = 1
	crew.far_per_turn = 0
	var r := _drive(crew, 5.0)
	assert_eq(int(r["most"]), 98, "K=1 is the old schedule: the whole far crew in one frame")
	for j: int in 98:
		assert_between(int(r["steps"][j]), 18, 20)


func test_run_far_time_is_not_handed_on_twice_and_nothing_new_is_saved() -> void:
	var crew := _crew(98)
	if not "far_turns" in crew:
		pending("far turns diff not applied (base)")
		return
	crew.run_far(30.0)
	var r := _drive(crew, 1.0)
	for j: int in 98:
		assert_lte(float(r["gap"][j]), crew.far_every + 2.0 * DT + 1e-6, "robot %d: no 30 s step after run_far" % j)
	var d: Dictionary = crew.to_dict()
	for rec: Dictionary in d["robots"]:
		assert_false(rec.has("far_t"), "far_t is runtime only")
	var back := _crew(0)
	back.from_dict(JSON.parse_string(JSON.stringify(d)))
	assert_eq(back.units.size(), 98, "same roster after a round trip")
	var names: Dictionary = {}
	for u: Dictionary in back.units:
		names[u["name"]] = true
		assert_true(u.has("far_t"), "a loaded robot has a far clock")
	assert_eq(names.size(), 98, "no duplicate names")


func test_a_long_frame_steps_every_group_that_came_due() -> void:
	var crew := _crew(98)
	if not "far_turns" in crew:
		pending("far turns diff not applied (base)")
		return
	var before: Array[float] = []
	for u: Dictionary in crew.units:
		before.append(float(u["far_t"]))
	crew.tick(0.3)  # longer than far_every: every robot is due, as with the old schedule
	for j: int in 98:
		assert_ne(float(crew.units[j]["far_t"]), before[j], "robot %d stepped in the long frame" % j)
	crew.tick(0.13)  # two turns' worth (0.0625 each): two groups
	var stepped := 0
	for u: Dictionary in crew.units:
		if is_equal_approx(float(u["far_t"]), crew._t):
			stepped += 1
	assert_eq(stepped, 50, "two of four groups: slots 0 and 1 mod 4 (25 + 25 of 98)")
