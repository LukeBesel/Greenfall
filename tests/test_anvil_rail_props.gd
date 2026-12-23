extends GutTest
## Every model of Anvil's Engine Nine chapter (planet/planets/anvil/rail_props.gd): it builds, has the
## parts the chapter moves by name, the size and origin the track is laid out for, and stays light.

const Props := preload("res://planet/planets/anvil/rail_props.gd")

const ENGINE_TRIS: int = 45000
const WAGON_TRIS: int = 12000
const TRACK_TRIS_8M: int = 1200
const YARD_TRIS: int = 30000


## The box round every mesh under root, in root's space, and its triangles.
func _measure(root: Node3D, skip: Array[String] = []) -> Dictionary:
	var box := AABB()
	var tris: int = 0
	var first: bool = true
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.append(root)
	for n: Node in meshes:
		var xf := Transform3D.IDENTITY
		var up: Node = n
		var skipped: bool = false
		while up != root:
			skipped = skipped or skip.has(str(up.name))
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			tris += AutoLod.triangles(mesh.surface_get_arrays(s))
			assert_not_null((n as MeshInstance3D).get_active_material(s), "%s has a material on surface %d" % [n.name, s])
		if skipped:
			continue
		var own: AABB = xf * mesh.get_aabb()
		box = own if first else box.merge(own)
		first = false
	return {"box": box, "tris": tris}


func _has(root: Node3D, names: Array[String]) -> void:
	for n: String in names:
		assert_true(root.get_node_or_null(n) is Node3D, "%s has %s" % [root.name, n])


func _check_vehicle(v: Node3D, length: float) -> Dictionary:
	_has(v, ["Front", "Rear", "Body"])
	var front: Node3D = v.get_node("Front")
	var rear: Node3D = v.get_node("Rear")
	assert_almost_eq(front.position.z, -length * 0.5, 0.001)
	assert_almost_eq(rear.position.z, length * 0.5, 0.001)
	assert_almost_eq(front.position.y, rear.position.y, 0.001, "couplers meet")
	assert_gt((-rear.basis.z).z, 0.99, "the rear coupler looks back")
	var m: Dictionary = _measure(v)
	var box: AABB = m["box"]
	assert_almost_eq(box.position.z, -length * 0.5, 0.06, "nothing sticks out past the front coupler")
	assert_almost_eq(box.end.z, length * 0.5, 0.06, "nor past the rear one")
	assert_between(box.position.y, -0.05, 0.03, "stands on the rails")
	assert_lt(maxf(-box.position.x, box.end.x), 1.4, "fits between platforms")
	var wheels: Array = v.get_meta("wheels")
	var r: float = v.get_meta("wheel_r")
	assert_eq(wheels.size(), 2)
	for w: Node3D in wheels:
		assert_almost_eq(w.position.y, r, 0.001, "wheels rest on the rail top")
	Props.roll(v, r * PI * 0.5)
	assert_almost_eq(((wheels[0] as Node3D).basis * Vector3.UP).z, -1.0, 0.01, "rolling ahead carries a wheel's top forward")
	return m


func test_engine() -> void:
	var e: Node3D = Props.engine()
	add_child_autofree(e)
	_has(e, ["Seat", "Look", "Smoke", "Plough", "Lamps", "Shelf"])
	var m: Dictionary = _check_vehicle(e, 8.0)
	gut.p("engine: %d triangles, %s" % [m["tris"], m["box"]])
	assert_lt(int(m["tris"]), ENGINE_TRIS)
	assert_between((m["box"] as AABB).end.y, 2.8, 3.6, "a small engine")
	var seat: Node3D = e.get_node("Seat")
	assert_gt((-seat.basis.z).dot(Vector3.FORWARD), 0.99, "he faces ahead")
	(e.get_node("Lamps") as Node3D).visible = false
	assert_false((e.get_node("Lamps/Beam") as Light3D).is_visible_in_tree(), "all light goes with Lamps")


func test_wagons() -> void:
	for kind: String in Props.KINDS:
		var w: Node3D = Props.wagon(kind)
		add_child_autofree(w)
		_has(w, ["Sign"])
		if kind == "pots":
			_has(w, ["Load0", "Load1", "Load2"])
			for i: int in 3:
				assert_almost_eq((w.get_node("Load%d" % i) as Node3D).position.z, Props.POT_BAYS[i], 0.001)
		else:
			_has(w, ["Load"])
		var m: Dictionary = _check_vehicle(w, 6.4)
		gut.p("%s: %d triangles, %s" % [kind, m["tris"], m["box"]])
		assert_lt(int(m["tris"]), WAGON_TRIS, kind)


func test_water_level() -> void:
	var w: Node3D = Props.wagon("water")
	add_child_autofree(w)
	var level: Node3D = w.get_node("Level")
	Props.set_level(w, 0.0)
	assert_false(level.visible)
	Props.set_level(w, 0.5)
	assert_true(level.visible)
	assert_almost_eq(level.scale.y, 0.5, 0.001)


func test_the_yard() -> void:
	var made: Array = [
		[Props.switch_stand(), ["Lever", "Arrow"], Vector3(2.2, 2.2, 1.4)],
		[Props.buffer_stop(), [], Vector3(3.6, 1.8, 3.6)],
		[Props.signal_post(), ["Arm", "Lamp", "Lamp/Red", "Lamp/Green"], Vector3(2.4, 6.0, 1.6)],
		[Props.shed(), ["DoorL", "DoorR"], Vector3(8.0, 8.0, 13.0)],
		[Props.fuse_box(), ["Fuse", "Door"], Vector3(0.8, 2.3, 0.6)],
		[Props.brake_wheel(), ["Wheel"], Vector3(0.7, 1.4, 0.7)],
		[Props.waybill_board(), ["Slots", "Slots/Slot0", "Slots/Slot1", "Slots/Slot2", "Slots/Slot3"], Vector3(4.2, 3.2, 1.0)],
		[Props.platform(14.0), [], Vector3(4.0, 5.2, 17.0)],
		[Props.loader(), ["Arm", "Arm/Hook", "Arm/Hook/Pots"], Vector3(5.0, 4.8, 1.8)],
		[Props.water_crane(), ["Spout", "Spout/Stream"], Vector3(4.5, 5.4, 2.5)],
		[Props.turntable(9.0), ["Deck"], Vector3(12.6, 2.2, 13.0)],
		[Props.fallen_pipe(), ["Hook"], Vector3(7.8, 1.5, 3.4)],
		[Props.book(), [], Vector3(0.3, 0.1, 0.3)],
	]
	for kind: String in Props.KINDS:
		made.append([Props.sign_plate(kind), [], Vector3(0.55, 0.55, 0.1)])
		made.append([Props.garden_bed(kind), ["Before", "After", "After/Light"], Vector3(7.0, 3.6, 5.4)])
	for m: Array in made:
		var n: Node3D = m[0]
		add_child_autofree(n)
		for want: String in m[1]:
			assert_true(n.get_node_or_null(want) is Node3D, "%s has %s" % [n.name, want])
		var got: Dictionary = _measure(n)
		var size: Vector3 = (got["box"] as AABB).size
		var most: Vector3 = m[2]
		gut.p("%s: %d triangles, %s" % [n.name, got["tris"], got["box"]])
		assert_gt(int(got["tris"]), 0, n.name)
		assert_lt(int(got["tris"]), YARD_TRIS, n.name)
		assert_true(size.x < most.x and size.y < most.y and size.z < most.z, "%s keeps to its size: %s" % [n.name, size])


func test_moving_parts_of_the_yard() -> void:
	var stand: Node3D = Props.switch_stand()
	add_child_autofree(stand)
	Props.set_switch(stand, -1.0)
	assert_almost_eq(((stand.get_node("Arrow") as Node3D).basis * Vector3.RIGHT).x, -1.0, 0.001, "the arrow points to -X")
	assert_lt(((stand.get_node("Lever") as Node3D).basis * Vector3.UP).x, -0.3, "and the lever leans there")
	var post: Node3D = Props.signal_post()
	add_child_autofree(post)
	assert_true((post.get_node("Lamp/Red") as Node3D).visible, "stands at stop")
	Props.set_signal(post, 1.0)
	assert_gt(((post.get_node("Arm") as Node3D).basis * Vector3.LEFT).y, 0.5, "the arm goes up")
	assert_true((post.get_node("Lamp/Green") as Node3D).visible)
	var crane: Node3D = Props.loader()
	add_child_autofree(crane)
	var hook: Node3D = crane.get_node("Arm/Hook")
	var y: float = hook.position.y
	Props.set_hook(crane, 1.5)
	assert_almost_eq(hook.position.y, y - 1.5, 0.001)
	var hut: Node3D = Props.shed()
	add_child_autofree(hut)
	var leaf: Vector3 = Basis(Vector3.UP, Props.DOOR_RAD) * Vector3.RIGHT
	assert_lt(leaf.z, -0.5, "DoorL opens outwards")


func test_track_follows_its_points() -> void:
	for mended: float in [0.0, 1.0]:
		var pts := PackedVector3Array()
		var ups := PackedVector3Array()
		for k: int in 9:  # 32 m round a bend, on a slope
			var a: float = k * 4.0 / 60.0
			pts.append(Vector3(60.0 - cos(a) * 60.0, k * 0.1, -sin(a) * 60.0))
			ups.append(Vector3.UP)
		var p: MeshInstance3D = Props.piece(pts, ups, mended, 5)
		add_child_autofree(p)
		var m: Dictionary = _measure(p)
		gut.p("track at %.0f: %d triangles for 32 m" % [mended, m["tris"]])
		assert_lt(int(m["tris"]), TRACK_TRIS_8M * 4)
		var head: PackedVector3Array = []
		for s: int in p.mesh.get_surface_count():
			if (p.mesh as ArrayMesh).surface_get_name(s) == "head":
				head = p.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		assert_gt(head.size(), 0)
		var inner: float = INF
		var top: float = -INF
		for v: Vector3 in head:
			if v.length() < 1.5:  # the first point's own rows
				inner = minf(inner, v.length())
				top = maxf(top, v.y)
		assert_almost_eq(inner * 2.0, 1.44, 0.01, "gauge")
		assert_almost_eq(top, 0.0, 0.002, "the points are the rail tops")


func test_a_short_piece_builds() -> void:
	var p: MeshInstance3D = Props.piece(PackedVector3Array([Vector3.ZERO, Vector3(0, 0, -1.5)]), PackedVector3Array([Vector3.UP, Vector3.UP]), 0.5, 2)
	add_child_autofree(p)
	assert_gt(int(_measure(p)["tris"]), 50)
