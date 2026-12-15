extends GutTest
## [v1guide] Owner playtest 2026-11-08: the objective beam stands straight on the globe (#17), WREN
## says why Lumi picks up junk (#18), the bale how-to names the key (#21).


func test_the_badge_stands_above_the_bench() -> void:
	assert_gt(Waypoint.Badge.LIFT_M, 2.0)
	assert_lt(Waypoint.Badge.LIFT_M, 4.0)


func test_tutorial_and_objectives_share_the_same_locator() -> void:
	assert_eq(TutorialMarker.Badge, Waypoint.Badge)
	assert_eq(TutorialMarker.HEIGHTS["bench"], Waypoint.Badge.LIFT_M)


func test_brief_says_why() -> void:
	var lines: Array = Intro.brief_lines()
	var all: String = " ".join(lines).to_lower()
	# [GF-032] The brief names the chain: trash into cubes at the bin, cubes into robots and the tower.
	assert_true((all.contains("junk") or all.contains("trash")) and all.contains("cubes") and all.contains("signal tower"), "trash into cubes, cubes build the tower")
	assert_true(all.contains("[glitch]"), "WREN still breaks up")


func test_glyphs_and_bale_howto_name_the_key() -> void:
	var g: String = "[%s]" % Settings.glyph("cube")
	assert_true(Objectives.glyphs("Press {cube} now").contains(g))
	assert_eq(Objectives.glyphs("no {such_action} here"), "no {such_action} here")
	assert_true(Objectives.bale_howto().contains(g))
	var o: Array[String] = Objectives.texts({"text": "Power", "desc": "Press {cube} for a bale"})
	assert_false(o[1].contains("{cube}"))


# --- One goal timeline (owner 2026-11-08) ---------------------------------------------------------

class FakeWorld extends Node:
	var goals: Goals
	var patch: Patch
	var field: HexField
	var hud: Node
	var fleet: Node
	var depot: Node3D


func _timeline() -> Array:
	var w := FakeWorld.new()
	add_child_autofree(w)
	var g := Goals.new()
	w.add_child(g)
	w.goals = g
	var o := Objectives.new()
	o.world = w
	o.chain = [{"id": "a", "text": "A", "desc": "a", "type": "stat", "key": "v1g_a", "target": 1}]
	o.revealed = true
	return [w, g, o]


func test_one_step_at_a_time_story_then_goals() -> void:
	var saved_f: Dictionary = GameState.flags.duplicate(true)
	var saved_s: Dictionary = GameState.stats.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}
	var t: Array = _timeline()
	var g: Goals = t[1]
	var o: Objectives = t[2]
	g.driven = true
	assert_eq(str(o.current().get("id", "")), "a", "the story step first")
	GameState.stats["junk_scooped"] = 99.0
	assert_eq(g.check(), -1, "goals never finish on their own while the card drives them")
	o.step = 1
	var d: Dictionary = o.current()
	assert_true(d.has("_goal"), "then the goal chain, on the same card")
	assert_eq(int(d["_goal"]), g.current()[0])
	o.free()
	GameState.flags = saved_f
	GameState.stats = saved_s


func test_folded_goals_pay_their_rewards_quietly() -> void:
	var saved_f: Dictionary = GameState.flags.duplicate(true)
	var saved_s: Dictionary = GameState.stats.duplicate(true)
	GameState.flags = {}
	GameState.stats = {"junk_scooped": 99.0, "junk_dumps": 1.0}
	var t: Array = _timeline()
	var g: Goals = t[1]
	var r: Dictionary = g.absorb()
	assert_gt(float(r.get("cubes", 0.0)), 0.0, "rewards folded in")
	assert_true(g.is_done(0) and g.is_done(1), "scoop and dump goals done")
	(t[2] as Objectives).free()
	GameState.flags = saved_f
	GameState.stats = saved_s


func test_every_step_has_a_target() -> void:
	var t: Array = _timeline()
	var g: Goals = t[1]
	var o: Objectives = t[2]
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/objectives.json"))
	for d: Dictionary in cfg["objectives"]:
		if str(d["id"]) == "map":
			continue  # [v10pace] a key press (the card shows the map key), nothing to walk to
		assert_ne(str(o.step_target(d).get("to", "")), "", "story step %s points somewhere" % d["id"])
	for i: int in g.chain.size():
		var d2: Dictionary = (g.chain[i] as Dictionary).duplicate()
		d2["_goal"] = i
		# [clarity] Owner, 8 Dec: the beam leads only to places. A goal with no place (a cat, a deer,
		# a perfect bale, clean air, curiosities, Garden Mode) gets no beam and no outlined hex: it
		# used to outline a dirty hex or stand on the bench, which pointed at the wrong thing.
		var placeless: bool = str(d2.get("key", "")) in Objectives.NO_PLACE_STATS or str(d2.get("key", "")) == "seen_deer"
		if placeless:
			assert_eq(str(o.step_target(d2).get("to", "")), "", "goal %s has no place: no beam" % d2["id"])
		else:
			assert_ne(str(o.step_target(d2).get("to", "")), "", "goal %s points somewhere" % d2["id"])
	o.free()
