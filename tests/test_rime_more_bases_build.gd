extends "res://tests/support/rime_pieces.gd"
## The seven bases of planet/planets/rime/rime_more_bases.gd as they are built: every number is finite, every
## surface has a material, all that stops Lumi stands on the snow or on something that does, each state of
## the base shows its own things, and nothing of a base is left once it is freed. Which hub gets which base,
## the yard and the landmarks: test_rime_bases.gd.

const MOST: int = 900000   # triangles of a whole base, each member of a crowd counted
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
		assert_gt(box.position.y, -8.0, hub_id + ": nothing hangs far under the ice")
		assert_between(box.end.y, 8.0, 45.0, hub_id + ": its highest point")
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
