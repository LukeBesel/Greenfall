extends GutTest
## Street dressing must never get in the way: its only collision sits on hub ground (no junk,
## no plant slots) or outside the junk field, and the build is deterministic from the seed.

var layout: CityLayout
var field: HexField


func before_each() -> void:
	layout = CityLayout.new(4471, 150.0, false)
	field = HexField.new(9, 3.2, 4471, layout)
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	field.generate(types, Vector2i(6, 12))


func _build() -> StreetDressing:
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.build(layout, field)
	return d


func _shapes(n: Node, out: Array) -> void:
	if n is CollisionShape3D:
		out.append(n)
	for c: Node in n.get_children():
		_shapes(c, out)


func test_collision_never_covers_junk() -> void:
	# [world2] Solid props stand anywhere now (lamps, kit, sign posts), but junk inside one is
	# nudged out to its edge (PropColliders.push_out_pieces), so nothing is ever unreachable.
	var d := _build()
	var shapes: Array = []
	_shapes(d, shapes)
	assert_gt(shapes.size(), 0)
	PropColliders.push_out_pieces(d, field)
	for cs: CollisionShape3D in shapes:
		if not cs.has_meta("foot"):
			continue
		var f: Vector3 = cs.get_meta("foot")
		for pid: int in field.pieces_within(Vector3(f.x, 0, f.y), f.z + 0.2):
			fail_test("piece %d still inside the prop at %s" % [pid, str(Vector2(f.x, f.y))])


func test_no_yard_fence_and_props_are_solid() -> void:
	# [world2] The owner walked through the yard fence: it is gone, and props sit on PhysLayers.PROP.
	var d := _build()
	var bodies: Array = d.find_children("*", "StaticBody3D", true, false)
	assert_gt(bodies.size(), 0)
	for b: StaticBody3D in bodies:
		if (b.get_parent() as Node3D).visible:
			assert_eq(b.collision_layer, PhysLayers.PROP)
	assert_false(d.has_method("_build_fence"), "no yard fence builder")


func test_deterministic_and_batched() -> void:
	var a := _build()
	var b := _build()
	assert_eq(a.get_child_count(), b.get_child_count())
	var mm_a: Array = a.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D)
	var mm_b: Array = b.get_children().filter(func(n: Node) -> bool: return n is MultiMeshInstance3D)
	assert_eq(mm_a.size(), mm_b.size())
	for i: int in mm_a.size():
		assert_eq((mm_a[i] as MultiMeshInstance3D).multimesh.instance_count, (mm_b[i] as MultiMeshInstance3D).multimesh.instance_count)
	# Cheap: a few dozen nodes, not hundreds.
	assert_lt(a.get_child_count(), 60)


func test_ruined_base_fixes_up_with_level() -> void:
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.build(layout, field, 3, "Ironside", "", 1)
	var ruin: Node3D = d.get_node("Ruin")
	assert_true(ruin.visible, "a non-starter base starts ruined")
	assert_false((d.get_node("Salvage") as Node3D).visible)
	assert_false((d.get_node("Future") as Node3D).visible)
	d.set_level(3, false)
	assert_false(is_instance_valid(ruin) and ruin.visible, "the ruin is cleared")
	assert_true((d.get_node("Future") as Node3D).visible, "level 3 brings the futuristic kit")
	assert_false((d.get_node("Thrive") as Node3D).visible)
	d.set_level(5, true)  # live: the flourish must not error


func test_starter_yard_is_never_ruined() -> void:
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.build(layout, field, 0, "Old Town", "", 1)
	assert_false(d.has_node("Ruin"))
	assert_false((d.get_node("Yard") as Node3D).visible, "[camp] the starter yard is bare at level 1")
	assert_true((d.get_node("Salvage") as Node3D).visible)
	d.set_level(2, false)
	assert_true((d.get_node("Yard") as Node3D).visible, "[camp] poles, crates and festoons come with level 2")


func test_restored_far_yard_planters_leave_room_at_the_machine_doors() -> void:
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.kit_yard = true
	await d.build(layout, null, 1, "Crane Court", "", 4)
	var shapes := []
	_shapes(d.get_node("Thrive"), shapes)
	assert_eq(shapes.size(), 5, "keep all five planters")
	for id in FarYard.ORDER:
		var spot: Array = FarYard.SPOTS[id]
		var xf := Transform3D(Basis(Vector3.UP, spot[1]), spot[0])
		var size: Vector2 = spot[2]
		var doors: Array[Vector3] = [xf * Vector3(0, 0, size.y * 0.5 + 0.9)]
		if id == "bot_bay":
			var bay := BotBay.new()
			add_child_autofree(bay)
			bay.place(xf)
			doors.append(bay.stand_point())
		for cs: CollisionShape3D in shapes:
			var pot := cs.shape as CylinderShape3D
			for door in doors:
				var gap := Vector2(door.x - cs.position.x, door.z - cs.position.z).length() - pot.radius
				assert_gte(gap, SiteReach.LANE_M, "%s at %s" % [id, door])


## The standing pole's loose lamp string came in over the pad: it hung across the first view at Tank Hill.
func test_no_dead_lamp_string_hangs_over_a_far_bases_pad() -> void:
	for site_seed: int in [4471, 4472, 4473, 4474, 4475]:
		var d := StreetDressing.new()
		add_child_autofree(d)
		d.layout = layout
		d._cur = d
		d.kit_yard = true
		d.start_base = false
		await d._begin("Ruin")
		d._rng.seed = site_seed
		await d._build_ruin()
		assert_gt(d._bulbs.size(), 0, "the pole still trails its strings")
		for bulb: Array in d._bulbs:
			var at: Vector3 = (bulb[0] as Transform3D).origin
			if absf(at.x) < CityLayout.YARD_HALF - 1.0 and at.z > -CityLayout.YARD_HALF + 1.0:
				fail_test("seed %d: a bulb over the pad at %s" % [site_seed, at])
				break


func test_kit_landmark_keeps_its_wake_spot_clear_of_posts_and_wrecks() -> void:
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.layout = layout
	d._cur = d
	d.kit_yard = true
	d.start_base = false
	d._lm_kind = "tower_crane"
	await d._begin("Base")
	d._kit_landmark(Vector3(0, 0, -52))
	var wake := d._lm_pos
	var e := Vector2(wake.x, wake.z)
	# A leg beyond the tower's footprint, but just behind Lumi.
	d._build_billboard(e + Vector2(4.5, 1.1))
	assert_eq(d._body.get_child_count(), 0)
	assert_true(d._deco.v.is_empty(), "no floating rails above removed legs")
	d._build_billboard(e + Vector2(18, 1.1))
	assert_eq(d._body.get_child_count(), 2, "a clear site keeps its sign")
	var street := StreetFurniture.new()
	add_child_autofree(street)
	street.layout = layout
	street._body = PropColliders.body(street)
	street.reserve_landmark(d.landmark_clearance)
	street._car(Vector2(0, -52), 0.0)
	street._car(e + Vector2(0, 3), 0.4)
	street._car(e + Vector2(15, 12), 0.0)
	assert_eq(street._body.get_child_count(), 1)
	assert_eq(street._parking.cars.size(), 1)
	assert_eq(street.prop_rects.size(), 1)
	assert_eq(d.landmark_info().pos, wake)


func test_gantry_wake_clears_the_load_but_keeps_rails_and_console_solid() -> void:
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.layout = layout
	d._cur = d
	d._lm_kind = "crane"
	await d._begin("Base")
	d._kit_landmark(Vector3(33, 0, -52))
	var xf := d._lm_node.global_transform
	var console := d._lm_node.data.kiosk
	for stage: int in [1, 2, 3, 1]:
		d.set_level(stage, true)
		await get_tree().physics_frame
		await get_tree().physics_frame
		var space := d.get_world_3d().direct_space_state
		var path := PhysicsRayQueryParameters3D.create(xf * Vector3(1.7, 0.5, -3), xf * Vector3(1.7, 0.5, 3), PhysLayers.PROP)
		assert_eq(space.intersect_ray(path).is_empty(), stage >= 2, "walk under the raised load at level %d" % stage)
		for foot: Vector3 in [Vector3(-6, 0, 0), Vector3(6, 0, 0), console]:
			var ray := PhysicsRayQueryParameters3D.create(xf * (foot + Vector3.UP * 3), xf * (foot + Vector3.UP * 0.25), PhysLayers.PROP)
			assert_eq(space.intersect_ray(ray).get("collider"), d._lm_body, "solid at %s at level %d" % [foot, stage])


func test_billboard_rails_and_lamps_stay_on_their_posts_after_garden_row_wakes() -> void:
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.layout = layout
	d._cur = d
	d.lm_kind_override = "windpump"
	await d._begin("Base")
	var planet := HubPlan.active_planet
	HubPlan.active_planet = "verdance"
	d._build_billboard(d._billboard_spot())
	HubPlan.active_planet = planet
	var shapes := []
	_shapes(d, shapes)
	assert_eq(shapes.size(), 2, "only the original legs occupy the sidewalk")
	_assert_connected(d._deco.v)
	var before := d._deco.v.size()
	assert_ne(d._garden_rail, Vector3.ZERO)
	d._garden_solar()
	assert_gt(d._deco.v.size(), before)
	_assert_connected(d._deco.v)
	shapes.clear()
	_shapes(d, shapes)
	assert_eq(shapes.size(), 2)


func _assert_connected(vertices: PackedVector3Array) -> void:
	# Each Geo box (including a square rod) has six faces of two triangles.
	var pending: Array[AABB] = []
	var grounded: Array[AABB] = []
	for i: int in range(0, vertices.size(), 36):
		var box := AABB(vertices[i], Vector3.ZERO)
		for j: int in range(i + 1, i + 36):
			box = box.expand(vertices[j])
		if box.position.y <= 0.001:
			grounded.append(box)
		else:
			pending.append(box)
	while not grounded.is_empty():
		var part: AABB = grounded.pop_back()
		for i: int in range(pending.size() - 1, -1, -1):
			if part.grow(0.002).intersects(pending[i]):
				grounded.append(pending.pop_at(i))
	assert_true(pending.is_empty(), "detached sign parts: %s" % str(pending))
