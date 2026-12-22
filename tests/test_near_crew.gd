extends GutTest
## The cap on robots that draw their full body at once (robots/near_crew.gd).

const NearCrew := preload("res://robots/near_crew.gd")
const KINDS: Array[String] = ["scoopie", "haulbug", "seedling", "drip", "multibot", "finder", "skimmer"]
var _q: int
var _cam: Camera3D


func before_each() -> void:
	_q = Settings.quality
	_cam = Camera3D.new()
	add_child_autofree(_cam)
	_cam.make_current()


func after_each() -> void:
	Settings.quality = _q


func _crew(n: int, gap: float = 1.0) -> Array[RobotVisual]:
	var out: Array[RobotVisual] = []
	for i: int in n:
		var v := RobotVisual.new()
		add_child_autofree(v)
		v.build(KINDS[i % KINDS.size()], ["salvage", "restored", "modern", "hover"][i % 4])
		v.position = Vector3(0, 0, -4.0 - gap * i)
		out.append(v)
	return out


## Triangles the camera would draw of one robot at distance d.
func _tris(v: RobotVisual, d: float) -> int:
	var t: int = 0
	for n: Node in v.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.is_visible_in_tree() or d < mi.visibility_range_begin or (mi.visibility_range_end > 0.0 and d > mi.visibility_range_end):
			continue
		for s: int in mi.mesh.get_surface_count():
			var a: Array = mi.mesh.surface_get_arrays(s)
			t += ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if a[Mesh.ARRAY_INDEX] != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return t


func test_only_the_nearest_few_draw_their_full_body() -> void:
	var bots := _crew(12)
	for q: int in 4:
		Settings.quality = q
		NearCrew.rank()
		var full: Array = bots.map(func(v: RobotVisual) -> bool: return v.full_body)
		assert_eq(full.count(true), NearCrew.MOST[q], "preset %d" % q)
		assert_false(full.slice(NearCrew.MOST[q]).has(true), "and they are the nearest")


func test_each_robot_shows_exactly_one_body() -> void:
	Settings.quality = 0
	var bots := _crew(8)
	NearCrew.rank()
	for i: int in bots.size():
		var v: RobotVisual = bots[i]
		var d: float = 4.0 + i
		assert_eq(d >= v._far.visibility_range_begin, not v.full_body, "far mesh of %s" % v.type_id)
		var left: int = _tris(v, d)
		if v.full_body:
			assert_gt(left, 4000, "%s has its body" % v.type_id)
		else:
			assert_lt(left, 1500, "%s: nothing of the full body or its kit is left over" % v.type_id)


func test_a_robot_gets_its_body_back() -> void:
	Settings.quality = 0
	var bots := _crew(6)
	NearCrew.rank()
	var v: RobotVisual = bots[5]
	assert_false(v.full_body)
	v.position = Vector3(0, 0, -1.0)
	NearCrew.rank()
	assert_true(v.full_body)
	assert_eq(v._far.visibility_range_begin, RobotVisual.FAR_M)
	for mi: MeshInstance3D in v._near:
		assert_eq(mi.visibility_range_end, RobotVisual.FAR_M)


func test_two_robots_side_by_side_do_not_trade_places() -> void:
	Settings.quality = 0
	var bots := _crew(3, 0.1)
	NearCrew.rank()
	assert_false(bots[2].full_body)
	bots[2].position.z = -3.9  # a hand nearer than the others: not enough
	NearCrew.rank()
	assert_false(bots[2].full_body)


func test_a_load_that_comes_later_stays_hidden_with_the_body() -> void:
	Settings.quality = 0
	var bots := _crew(8)
	NearCrew.rank()
	var v: RobotVisual = bots[7]  # a Scoopie
	v.set_hopper(0.8)
	assert_lt(_tris(v, 11.0), 1500)


## 26 robots in one street, the late game: far below what they cost before the cap.
func test_a_late_crew_costs_less_than_before() -> void:
	var bots := _crew(26, 1.0)
	var all: int = 0
	for i: int in bots.size():
		all += _tris(bots[i], 4.0 + i)
	for q: int in 4:
		Settings.quality = q
		NearCrew.rank()
		var now: int = 0
		for i: int in bots.size():
			now += _tris(bots[i], 4.0 + i)
		gut.p("[crew] preset %d: %d triangles, %d without the cap" % [q, now, all])
		# The old bodies were 8,225 triangles or more each.
		assert_lt(now, 26 * 8225 / 2, "preset %d" % q)
