extends "res://tests/support/rime_pieces.gd"
## The seven bases of planet/planets/rime/rime_more_bases.gd as they are built: every number is finite, every
## surface has a material, all that stops Lumi stands on the snow or on something that does, each state of
## the base shows its own things, and nothing of a base is left once it is freed. Which hub gets which base,
## the yard and the landmarks: test_rime_bases.gd.

const MOST: int = 300000   # triangles of a whole base, each member of a crowd counted
const OVER: float = 0.35   # metres a foot may be over the snow in its middle: the ground is not level
const TOUCH: float = 0.15  # metres between two things of which one carries the other

const SHOWN: Array[Array] = [["always", "ruin"], ["always", "green", "mid"], ["always", "green", "future"]]

var _root: Node3D


func before_each() -> void:
	_root = Node3D.new()
	add_child_autofree(_root)


func _raise(hub_id: String) -> RimeHubSite:
	var first: String = RimeBases.BY_HUB[hub_id][0]
	return RimeHubSite.place(first, _root, 0, 0.0, {"hub": {"id": hub_id, "variant": 1, "landmark": {"kind": "lighthouse"}}})


func test_the_seven_newer_bases_are_sound_and_leave_nothing_behind() -> void:
	assert_eq(RimeBases.BY_HUB.size(), 7)
	for hub_id: String in RimeBases.BY_HUB:
		var loose: int = _loose()
		var nodes: int = get_tree().get_node_count()
		var t0: int = Time.get_ticks_msec()
		var s: RimeHubSite = _raise(hub_id)
		var took: int = Time.get_ticks_msec() - t0
		assert_true(RimeBases.is_more(s.site_id), "%s is one of rime_more_bases.gd" % s.site_id)
		_sound(s, hub_id, MOST)
		var box: AABB = _reach(s)
		_seen.append("%s: %d triangles, from %s to %s, built in %d ms" % [hub_id, _tris(s), box.position, box.end, took])
		assert_gt(box.position.y, -3.0, hub_id + ": nothing hangs far under the ice")
		assert_between(box.end.y, 8.0, 28.0, hub_id + ": its highest point")
		var wide: float = maxf(maxf(-box.position.x, box.end.x), maxf(-box.position.z, box.end.z))
		assert_between(wide, 20.0, s.radius * 1.5, hub_id + ": metres from its middle to what is furthest out")
		for stage: int in [1, 2, 0]:
			s.set_state(stage, stage * 0.5)
			assert_eq(_lost(s), "", "%s: every part has a place in state %d" % [hub_id, stage])
			for g: String in s._groups:
				assert_eq((s._groups[g] as Node3D).visible, g in SHOWN[stage], "%s: %s in state %d" % [hub_id, g, stage])
		_goes(s, hub_id, loose, nodes)


func test_all_that_is_solid_in_them_stands_on_something() -> void:
	for hub_id: String in RimeBases.BY_HUB:
		var s: RimeHubSite = _raise(hub_id)
		var boxes: Array[AABB] = _solids(s)
		assert_gt(boxes.size(), 8, hub_id + ": solid things")
		var firm: Array[bool] = []
		for b: AABB in boxes:
			assert_true(b.position.is_finite() and b.size.is_finite() and b.get_shortest_axis_size() > 0.05, "%s: a solid box %s" % [hub_id, b])
			var mid: Vector3 = b.get_center()
			var ground: float = s.ground_y(mid.x, mid.z)
			firm.append(b.position.y <= ground + OVER)
			assert_gt(b.end.y, ground, "%s: the solid box %s is not buried" % [hub_id, b])
		var more: bool = true
		while more:  # what stands on something that stands, stands too
			more = false
			for i: int in boxes.size():
				if firm[i]:
					continue
				for k: int in boxes.size():
					if firm[k] and boxes[k].grow(TOUCH).intersects(boxes[i]):
						firm[i] = true
						more = true
						break
		var floats := PackedStringArray()
		for i: int in boxes.size():
			if not firm[i]:
				floats.append(str(boxes[i]))
		_seen.append("%s: %d solid boxes" % [hub_id, boxes.size()])
		assert_eq(", ".join(floats), "", hub_id + ": solid things in the air")
		s.free()


## Only a wall for the camera alone may be left out above: a solid that is also such a wall still counts.
func test_a_solid_that_is_a_wall_for_the_camera_too_still_counts() -> void:
	var body: StaticBody3D = TideProps.solid_box(_root, Vector3(0, 5, 0), Basis(), Vector3.ZERO, Vector3.ONE)
	body.get_child(0).add_to_group(&"view_wall")
	assert_eq(_solids(_root).size(), 1, "it has a body")
	assert_eq(_shape_boxes(_root, true).size(), 0)
	YardArt.view_wall(_root, Vector3.ONE * 2.0, Vector3.ZERO)
	assert_eq(_solids(_root).size(), 1, "a wall without a body stops nobody")
	assert_eq(_shape_boxes(_root, true).size(), 1)


## The heat pipe of the Pipe Bend runs over Lumi's head: its level runs are walls for the camera alone. Each of
## them lies on a trestle of its own (a solid foot either side of it), or both its ends meet runs that do, seen
## from above: risers and corners join them.
func test_the_heat_pipe_lies_on_its_trestles() -> void:
	var s: RimeHubSite = _raise("pipe_bend")
	var feet := PackedVector2Array()
	for b: AABB in _solids(s):
		if absf(b.size.y - 2.0) < 0.01 and maxf(b.size.x, b.size.z) < 0.7:  # _trestle(): 2 m high, 0.6 m wide
			feet.append(Vector2(b.get_center().x, b.get_center().z))
	var runs: Array[Rect2] = []
	var own: Array[bool] = []
	for b: AABB in _shape_boxes(s, true):
		var mid: Vector3 = b.get_center()
		if b.position.y < s.ground_y(mid.x, mid.z) + 1.5:
			continue  # a machine on the ground, not the pipe
		var run := Rect2(b.position.x, b.position.z, b.size.x, b.size.z)
		var under: int = 0
		for f: Vector2 in feet:
			if run.grow(0.7).has_point(f):
				under += 1
		runs.append(run)
		own.append(under >= 2)
	assert_gt(runs.size(), 5, "level runs of the pipe")
	for i: int in runs.size():
		var ends: int = 0
		for k: int in runs.size():
			if k != i and own[k] and runs[i].grow(0.1).intersects(runs[k]):
				ends += 1
		assert_true(own[i] or ends >= 2, "the run of the pipe at %s is carried" % runs[i])
	s.free()


## The floes that stop Lumi are hulls round their own points.
func test_the_solid_ice_in_them_has_real_shapes() -> void:
	for hub_id: String in RimeBases.BY_HUB:
		var s: RimeHubSite = _raise(hub_id)
		var hulls: int = 0
		var bad: int = 0
		for n: Node in s.find_children("*", "CollisionShape3D", true, false):
			var hull := (n as CollisionShape3D).shape as ConvexPolygonShape3D
			if hull == null:
				continue
			hulls += 1
			for p: Vector3 in hull.points:
				if not p.is_finite():
					bad += 1
			if hull.points.size() < 4 or not (n as CollisionShape3D).transform.is_finite():
				bad += 1
		for st: CPUParticles3D in s._steam:
			if st.mesh == null or not st.position.is_finite():
				bad += 1
		_seen.append("%s: %d solid floes, %d plumes of steam" % [hub_id, hulls, s._steam.size()])
		assert_eq(bad, 0, hub_id + ": floes and steam without a shape or a place")
		s.free()
