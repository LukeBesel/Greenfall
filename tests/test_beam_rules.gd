extends GutTest
## Owner, 8 Dec: "make sure the mission indicator ... points only when there is a mission and it
## brings you to where you need to be". The pure rules of the purple beam (story/objectives.gd);
## the whole game is played through by tools/beam_audit.gd (--beam-audit).


class Hud extends Node:
	pass


class World extends Node:
	var goals: Goals
	var hud: Node
	var patch: Node3D
	var field: HexField


func _world() -> World:
	var w := World.new()
	add_child_autofree(w)
	w.hud = Hud.new()
	w.add_child(w.hud)
	w.goals = Goals.new()
	w.add_child(w.goals)
	w.goals.world = w
	return w


func _objectives(w: World, chain: Array) -> Objectives:
	var o: Objectives = autofree(Objectives.new())
	o.world = w
	o.chain = chain
	o.revealed = true
	return o


func test_robots_pressing_bales_has_no_place() -> void:
	var o: Objectives = _objectives(_world(), [])
	var t: Dictionary = o.step_target({"id": "bales_20", "type": "stat", "key": "robot_bales", "target": 20, "_goal": 0})
	assert_eq(str(t.get("to", "?")), "", "the robots press them where they work: no beam (it stood on the scale)")
	assert_eq(t.get("pos", null), null)
	assert_true("robot_bales" in Objectives.NO_PLACE_STATS)


func test_recycling_goes_to_the_recycler_not_the_scale() -> void:
	var o: Objectives = _objectives(_world(), [])
	var t: Dictionary = o.step_target({"id": "recycle_5", "type": "stat", "key": "bales_recycled", "target": 5, "_goal": 0})
	assert_ne(str(t.get("to", "")), "depot", "not the scale")
	assert_eq(t.get("row", []), ["research", "recycler"], "no plans yet: the bench has no row for it, the study comes first")
	var was: Variant = GameState.flags.get("research")
	GameState.flags["research"] = {"done": ["recycler"]}
	t = o.step_target({"id": "recycle_5", "type": "stat", "key": "bales_recycled", "target": 5, "_goal": 0})
	assert_ne(str(t.get("to", "")), "depot", "not the scale")
	assert_eq(t.get("row", []), ["patch", "recycler"], "no Recycler yet: the bench's row for it")
	if was == null:
		GameState.flags.erase("research")
	else:
		GameState.flags["research"] = was


func test_the_second_base_grows_by_cleaning_it_not_at_the_bench() -> void:
	var o: Objectives = _objectives(_world(), [])
	var t: Dictionary = o.step_target({"id": "base2_3", "type": "hub_level", "hub": "second", "target": 3, "_goal": 0})
	assert_ne(str(t.get("to", "")), "bench", "the home bench can't level a far base")
	var t2: Dictionary = o.step_target({"id": "base_4", "type": "hub_level", "target": 4, "_goal": 0})
	assert_eq(str(t2.get("to", "")), "bench", "the home base's own level is bought at the bench")


func test_a_priced_step_sends_you_to_earn_until_it_can_be_paid() -> void:
	var was_lv: int = GameState.level_of("lift_strength")
	var was_c: BigNum = GameState.get_currency("cubes")
	GameState.upgrades["lift_strength"] = 0
	var o: Objectives = _objectives(_world(), [{"id": "x_lift", "text": "Lift", "type": "upgrade", "key": "lift_strength", "target": 1}])
	o.step = 0
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	var t: Dictionary = o.step_target(o.current())
	assert_eq(str(t.get("to", "")), "hex", "short: out to the junk (the bench could only say no)")
	assert_eq(t.get("row", []), [], "a default bench step has no row")
	GameState.currencies["cubes"] = BigNum.from_float(1.0e9)
	assert_eq(str(o.step_target(o.current()).get("to", "")), "bench", "with the price: the bench")
	GameState.currencies["cubes"] = was_c
	GameState.upgrades["lift_strength"] = was_lv


func test_earn_first_only_judges_the_step_on_the_card() -> void:
	var o: Objectives = _objectives(_world(), [{"id": "a", "text": "A", "type": "stat", "key": "beam_rules_a", "target": 1}])
	o.step = 0
	var out: Dictionary = o._earn_first({"id": "other"}, {"to": "bench", "row": []})
	assert_eq(str(out["to"]), "bench", "another step's price is not read")
	assert_eq(str(o._earn_first({"id": "a"}, {"to": "depot", "row": []})["to"]), "depot", "only bench steps")


func test_too_heavy_points_at_the_bench_only_when_lift_can_be_paid() -> void:
	var was_c: BigNum = GameState.get_currency("cubes")
	var o: Objectives = _objectives(_world(), [])
	o.situation = "Too heavy. Buy Lift Strength at the workbench."
	o.situation_to = "bench"
	GameState.currencies["cubes"] = BigNum.from_float(0.0)
	assert_eq(o.situation_target(), [], "no cubes: the step's own target holds")
	GameState.currencies["cubes"] = BigNum.from_float(1.0e12)
	assert_eq(o.situation_target().size(), 1, "with the cubes: the bench")
	GameState.currencies["cubes"] = was_c


func test_no_beam_without_a_world_or_through_the_finale() -> void:
	var o: Objectives = _objectives(null, [])
	assert_true(o.guide_off(), "no world: nothing to point at")
	var o2: Objectives = _objectives(_world(), [])
	assert_false(o2.guide_off(), "a plain world: the beam may show")
	BloomFinale.playing = true
	assert_true(o2.guide_off(), "the finale playing: no beam")
	BloomFinale.playing = false


func test_no_card_no_beam() -> void:
	var o: Objectives = _objectives(_world(), [])
	o.revealed = false
	assert_true(o.current().is_empty())
	assert_eq(o.step_target(o.current()).get("pos", null), null)


## A later planet's own steps for the workbench: the beam stood on dirty ground while the card asked
## for a tower, a bench tier, a machine or a finished request.
func test_a_later_planets_bench_steps_point_at_the_bench() -> void:
	var state := GameState.to_dict()
	var planet := PlanetCfg.current
	PlanetCfg.current = "rime"
	GameState.new_game()
	var w := _world()
	for def: Dictionary in [
		{"_planet": "rime", "id": "a", "type": "tower", "target": 1, "row": "signal_tower"},
		{"_planet": "rime", "id": "b", "type": "bench", "target": 2, "row": "bench_tier"},
		{"_planet": "rime", "id": "c", "type": "build", "key": "telescope", "target": 1, "row": "telescope"},
		{"_planet": "rime", "id": "d", "type": "stat", "key": "contracts_done", "needs_bench": 4, "target": 3, "row": "bench_tier"},
	]:
		var o := _objectives(w, [def])
		GameState.currencies["cubes"] = BigNum.from_float(1.0e12)
		GameState.currencies["parts"] = BigNum.from_float(1.0e6)
		var t := o.step_target(o.current())
		assert_eq(t.to, "bench", str(def.id))
		assert_eq(t.row, ["patch", def.row], str(def.id))
	GameState.flags["bench_tier"] = 4
	var board := _objectives(w, [{"_planet": "rime", "id": "d", "type": "stat", "key": "contracts_done", "needs_bench": 4, "target": 3}])
	Contracts.state()["slots"] = [{"state": "active"}]
	assert_eq(board.step_target(board.current()).to, "hex", "a request is filled by cleaning")
	Contracts.state()["slots"] = [{"state": "active"}, {"state": "done"}]
	assert_eq(board.step_target(board.current()).to, "bench", "and claimed on the board")
	PlanetCfg.current = planet
	GameState.from_dict(state)
