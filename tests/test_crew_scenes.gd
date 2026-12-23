extends GutTest
## Small scenes among the crew (robots/sphere/crew_scenes.gd): cast, stepped, and let go when work comes.


class Wave extends CrewScene:
	var ended: bool = false

	func cast(near: Array[Dictionary], _lumi: Vector3) -> Array[Dictionary]:
		return [near[0]]

	func step(_delta: float) -> bool:
		return t < 1.0

	func end() -> void:
		ended = true


func _unit() -> Dictionary:
	var b := SphereBot.new()
	b.set_process(false)
	add_child_autofree(b)
	return {"bot": b, "mode": "idle", "job": -1, "bale": -1, "carry": []}


func _playing(u: Dictionary) -> CrewScenes:
	var c := CrewScenes.new()
	add_child_autofree(c)
	c.set_process(false)
	var s := Wave.new()
	s.stage = c
	s.who = [u]
	c.on.append(s)
	return c


func test_a_scene_ends_by_itself() -> void:
	var c := _playing(_unit())
	var s: Wave = c.on[0]
	c._process(0.5)
	assert_eq(c.on.size(), 1)
	assert_true(c.in_scene(s.who[0]))
	c._process(0.6)
	assert_eq(c.on.size(), 0)
	assert_true(s.ended)


func test_work_comes_first() -> void:
	var u: Dictionary = _unit()
	var c := _playing(u)
	var s: Wave = c.on[0]
	u["mode"] = "go"
	c._process(0.1)
	assert_eq(c.on.size(), 0, "a robot with a job is let go at once")
	assert_true(s.ended)


func test_a_robot_that_loses_its_body_ends_the_scene() -> void:
	var u: Dictionary = _unit()
	var c := _playing(u)
	u["bot"] = null
	c._process(0.1)
	assert_eq(c.on.size(), 0)


func test_only_a_robot_with_nothing_to_do_is_spare() -> void:
	var u: Dictionary = _unit()
	assert_true(CrewScenes.spare(u))
	for change: Dictionary in [{"mode": "work"}, {"job": 4}, {"bale": 2}, {"carry": [1]}, {"bot": null}]:
		var busy: Dictionary = u.duplicate()
		busy.merge(change, true)
		assert_false(CrewScenes.spare(busy), str(change))


class Quiet extends Wave:
	func takes_place() -> bool:
		return false


func test_a_quiet_scene_takes_no_place() -> void:
	var c := _playing(_unit())
	assert_eq(c._busy(), 1)
	var q := Quiet.new()
	q.who = [_unit()]
	c.on.append(q)
	assert_eq(c._busy(), 1, "a night's rest keeps no other scene off")
	assert_true(c.in_scene(q.who[0]), "its robots are still taken")
