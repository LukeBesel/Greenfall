extends GutTest
## Life at Anvil's restored bases (planet/planets/anvil/fun/life.gd): what the table promises, and
## that every scene stands up, runs, answers and has moved on at the next visit.

const Scenes := preload("res://planet/planets/anvil/fun/life_scenes.gd")
const Scene := preload("res://planet/planets/anvil/fun/life_scene.gd")
const CREW: Array = [["scoopie", "salvage"], ["haulbug", "salvage"]]


func _data() -> Dictionary:
	return AnvilFun.data("life")


func _make(entry: Dictionary, visits: int) -> Scene:
	var opts: Dictionary = entry.duplicate()
	opts.merge({"visits": visits, "used": 0, "step": 2, "robots": CREW, "moves": _data()["chess"]}, true)
	var s: Scene = Scenes.build(str(entry["kind"]), opts)
	add_child_autofree(s)
	return s


func test_every_base_wakes_up_in_steps_with_one_scene_of_its_own_that_answers() -> void:
	var bases: Dictionary = _data()["bases"]
	var owners: Dictionary = {}
	for site: String in bases:
		var last: float = 0.0
		for entry: Dictionary in bases[site]:
			assert_gt(float(entry["share"]), last, "base %s: a step at a time" % site)
			last = float(entry["share"])
			owners[entry["kind"]] = (owners.get(entry["kind"], []) as Array) + [site]
	for e: Dictionary in HubPlan.entries("anvil"):
		var list: Array = bases.get(str(int(e["site"])), [])
		assert_gt(list.size(), 2, str(e["id"]))
		var own: String = str(list[0]["kind"])
		assert_eq((owners[own] as Array).size(), 1, "%s has %s to itself" % [e["id"], own])
		assert_ne(str((_data()["scenes"] as Dictionary)[own].get("prompt", "")), "", own)
		assert_true(own in Scenes.MOVES_ON, own + " has moved on at the next visit")


func test_scenes_run_answer_and_never_crowd_a_base_with_robots() -> void:
	for site: String in _data()["bases"]:
		var robots: int = 0
		var lights: int = 0
		for entry: Dictionary in _data()["bases"][site]:
			var s: Scene = _make(entry, 2)
			robots += s.robots.size()
			lights += s.find_children("*", "OmniLight3D", true, false).size()
			s.set_awake(true)
			s.meet(s.global_position + Vector3(0, 0.8, 3))
			for k: int in 3:
				s._process(0.1)
			assert_gt(s.find_children("*", "MeshInstance3D", true, false).size(), 0, str(entry["kind"]))
			if s.answer.is_valid():
				assert_true(s.use(), s.kind + " answers")
				assert_false(s.use(), s.kind + " finishes before it answers again")
				s._process(0.1)
			s.set_awake(false)
			assert_false(s.is_processing(), s.kind + " rests when he is far off")
		assert_lt(robots, 5, "base %s" % site)
		assert_lt(lights, 3, "base %s" % site)


func test_what_moves_on_looks_different_at_the_next_visit() -> void:
	var tried: Dictionary = {}
	for list: Array in (_data()["bases"] as Dictionary).values():
		for entry: Dictionary in list:
			if entry["kind"] in Scenes.MOVES_ON and not tried.has(entry["kind"]):
				tried[entry["kind"]] = true
				assert_ne(_shape(_make(entry, 1)), _shape(_make(entry, 2)), str(entry["kind"]))
	assert_eq(tried.size(), Scenes.MOVES_ON.size())


func test_the_game_of_chess_is_played_by_the_rules_of_the_board() -> void:
	var moves: Array = _data()["chess"]
	for ply: int in moves.size():
		var men: Dictionary = Scenes.board_after(moves, ply)
		var mover: String = str(men.get(Scenes._where(str(moves[ply]).substr(0, 2)), ""))
		assert_ne(mover, "", "%s moves a piece" % moves[ply])
		assert_eq(mover == mover.to_upper(), ply % 2 == 0, "%s: they take turns" % moves[ply])
		var taken: String = str(men.get(Scenes._where(str(moves[ply]).substr(2, 2)), ""))
		assert_true(taken == "" or (taken == taken.to_upper()) != (mover == mover.to_upper()), "%s takes no piece of its own" % moves[ply])


## The scene's still parts, without the robots (their looks are partly dice).
func _shape(s: Scene) -> int:
	var all: Array = []
	for n: Node in s.find_children("*", "MeshInstance3D", true, false):
		if s.robots.any(func(v: RobotVisual) -> bool: return v.is_ancestor_of(n)):
			continue
		all.append((n as MeshInstance3D).mesh.get_faces())
	return hash(all)
