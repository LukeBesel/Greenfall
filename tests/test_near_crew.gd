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


func _full(bots: Array[RobotVisual]) -> Array:
	return bots.map(func(v: RobotVisual) -> bool: return v.full_body)


func test_far_from_the_camera_only_the_nearest_few_draw_their_full_body() -> void:
	var bots := _crew(12)
	for v: RobotVisual in bots:
		v.position.z -= 14.0  # 18 m and on: past CLOSE_M for all
	for q: int in 4:
		Settings.quality = q
		NearCrew.rank()
		NearCrew.rank()
		assert_eq(_full(bots).count(true), NearCrew.MOST[q], "preset %d" % q)
		assert_false(_full(bots).slice(NearCrew.MOST[q]).has(true), "and they are the nearest")


## Close up the light body shows, so nobody near wears it, except on Low.
func test_close_to_the_camera_all_have_their_full_body() -> void:
	var bots := _crew(10)  # 4 to 13 m
	for q: int in 4:
		Settings.quality = q
		NearCrew.rank()
		assert_eq(_full(bots).count(true), 2 if q == 0 else 10, "preset %d" % q)


func test_a_crowd_at_one_bay_stays_drawable() -> void:
	var bots := _crew(30, 0.2)  # all within 10 m
	for q: int in 4:
		Settings.quality = q
		NearCrew.rank()
		assert_eq(_full(bots).count(true), NearCrew.CLOSE_MOST[q], "preset %d" % q)
		assert_false(_full(bots).slice(NearCrew.CLOSE_MOST[q]).has(true), "the nearest")


## Light bodies look at you with the family's ring eyes, turned to the front and lit.
func test_the_light_body_has_ring_eyes() -> void:
	RobotVisual._load_wparts()
	for part: String in ["sc_far", "sc_far_hover", "hb_far", "hb_far_open", "hb_far_carry", "hb_far_hover", "hb_far_hover_carry"]:
		var a: Array = (RobotVisual._wparts[part] as Mesh).surface_get_arrays(0)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		var seen: Dictionary = {-1.0: 0, 1.0: 0}
		for i: int in range(idx.size() - 108, idx.size(), 3):  # the rings are merged last: 2 x 18
			var p: Vector3 = pos[idx[i]]
			var n: Vector3 = (pos[idx[i + 2]] - p).cross(pos[idx[i + 1]] - p)
			assert_lt(n.z, 0.0, "%s faces forward" % part)
			assert_eq((a[Mesh.ARRAY_COLOR] as PackedColorArray)[idx[i]].g, 1.0)
			seen[signf(p.x)] += 1
		assert_eq(seen, {-1.0: 18, 1.0: 18}, part)


## The light body of a job robot keeps the part that tells it from a Scoopie, in its one mesh.
func test_the_light_body_keeps_its_kit() -> void:
	for look: String in ["salvage", "restored", "modern", "hover"]:
		for kind: String in ["finder", "seedling", "drip", "multibot"]:
			var v := RobotVisual.new()
			add_child_autofree(v)
			v.build(kind, look)
			var plain: Mesh = RobotVisual._wparts["sc_far_hover" if v.hover else "sc_far"]
			var more: int = (v._far.mesh.get_faces().size() - plain.get_faces().size()) / 3
			assert_eq(v._far.mesh.get_surface_count(), 1)
			assert_between(more, 20, 220, "%s/%s kit triangles" % [kind, look])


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
			assert_gt(left, 2000 if v.middle else 4000, "%s has its body" % v.type_id)
		else:
			assert_lt(left, 1500, "%s: nothing of the full body or its kit is left over" % v.type_id)


func test_a_robot_gets_its_body_back() -> void:
	Settings.quality = 0
	var bots := _crew(8)
	NearCrew.rank()
	var v: RobotVisual = bots[7]
	assert_false(v.full_body)
	v.position = Vector3(0, 0, -1.0)
	NearCrew.rank()
	assert_true(v.full_body)
	assert_eq(v._far.visibility_range_begin, RobotVisual.FAR_M)
	for mi: MeshInstance3D in v._near:
		assert_eq(mi.visibility_range_end, RobotVisual.FAR_M)


func test_two_robots_side_by_side_do_not_trade_places() -> void:
	Settings.quality = 0
	var bots := _crew(7, 0.1)
	NearCrew.rank()
	assert_false(bots[6].full_body)
	bots[6].position.z = -3.9  # a hand nearer than the others: not enough
	NearCrew.rank()
	assert_false(bots[6].full_body)


## Robots behind the camera move only every third frame (SphereBot): when the camera turns to them
## the nearest already have their full body.
func test_a_crew_behind_the_camera_is_ready_when_it_turns() -> void:
	Settings.quality = 2
	var surface := SphereSurface.new(500.0)
	var bots: Array[SphereBot] = []
	for i: int in 9:
		var b := SphereBot.new()
		add_child_autofree(b)
		b.setup(surface, Vector3(0.0, 1.0, (18.0 + i * 1.5) / 500.0))
		b.add_visual("scoopie", "restored")
		bots.append(b)
	_cam.global_position = Vector3(0, 502, 0)
	_cam.look_at(Vector3(0, 502, -10))  # they are all behind it
	await wait_seconds(0.8)
	var full: Array = bots.map(func(b: SphereBot) -> bool: return (b.visual as RobotVisual).full_body)
	assert_eq(full, [true, true, true, true, true, true, false, false, false])
	_cam.look_at(Vector3(0, 502, 10))
	await wait_seconds(0.5)
	assert_eq(bots.map(func(b: SphereBot) -> bool: return (b.visual as RobotVisual).full_body), full, "turning changes nothing")
	assert_false((bots[0].visual as RobotVisual)._is_far, "and its springs run")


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
		# The old bodies were 8,225 triangles or more each. (10 of these 26 stand within 14 m.)
		assert_lt(now, int(26 * 8225 * 0.65), "preset %d" % q)
