extends GutTest
## Every model of Anvil's night shift (planet/planets/anvil/night_props.gd): it builds, has the parts the
## chapter moves by name, the size and origin of the contract, answers its set_ functions and stays light.

const Props := preload("res://planet/planets/anvil/night_props.gd")

const HUT_TRIS: int = 30000   # with its board
const PYLON_TRIS: int = 4000
const DRUM_TRIS: int = 6000
const LAMP_TRIS: int = 2500
const SMALL_TRIS: int = 8000


## The box round every mesh under root, in root's space, and its triangles.
func _measure(root: Node3D) -> Dictionary:
	var box := AABB()
	var tris: int = 0
	var first: bool = true
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var xf := Transform3D.IDENTITY
		var up: Node = n
		while up != root:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		var mesh: Mesh = (n as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			tris += AutoLod.triangles(mesh.surface_get_arrays(s))
			assert_not_null((n as MeshInstance3D).get_active_material(s), "%s has a material on surface %d" % [n.name, s])
		var own: AABB = xf * mesh.get_aabb()
		box = own if first else box.merge(own)
		first = false
	gut.p("%s: %d triangles, %s" % [root.name, tris, box])
	return {"box": box, "tris": tris}


func _has(root: Node3D, names: Array[String]) -> void:
	for n: String in names:
		assert_true(root.get_node_or_null(n) is Node3D, "%s has %s" % [root.name, n])


func _front(n: Node3D) -> Vector3:
	return -n.global_basis.z


func _lights(n: Node3D) -> Array[Node]:
	return n.find_children("*", "Light3D", true, false)


func test_substation() -> void:
	var hut: Node3D = Props.substation()
	add_child_autofree(hut)
	_has(hut, ["Seat", "Look", "BoardAt", "Line", "MainLever", "Lamp"])
	var board: Node3D = Props.board(5)
	hut.get_node("BoardAt").add_child(board)
	var m: Dictionary = _measure(hut)
	assert_lt(int(m["tris"]), HUT_TRIS)
	var box: AABB = m["box"]
	assert_between(box.size.x, 5.8, 7.2, "about 6 m wide")
	assert_between(box.size.z, 4.8, 6.8, "about 5 m deep")
	assert_between(box.end.y, 4.2, 5.4, "about 4.5 m tall")
	assert_lt(box.position.y, 0.0, "its footing goes into the ground")
	var seat: Node3D = hut.get_node("Seat")
	var look: Node3D = hut.get_node("Look")
	assert_gt(_front(seat).z, 0.99, "he faces the board")
	assert_lt(seat.position.z, look.position.z, "from the open front")
	assert_almost_eq(seat.position.x, look.position.x, 0.01)
	for i: int in 3:
		var fuse_box: Node3D = hut.get_node("FuseBox%d" % i)
		_has(fuse_box, ["Fuse", "Door"])
		assert_gt(_front(fuse_box).dot(fuse_box.position * Vector3(1, 0, 1)), 1.0, "box %d looks out of its wall" % i)
		assert_between(fuse_box.position.y, 0.9, 1.7, "in reach")
		assert_false((fuse_box.get_node("Fuse") as Node3D).visible, "its fuse is out")
		Props.set_fuse(fuse_box, 1.0, true)
		assert_true((fuse_box.get_node("Fuse") as Node3D).visible)
		var leaf: Node3D = fuse_box.get_node("Door/Leaf")
		var middle: Vector3 = fuse_box.global_transform.affine_inverse() * (leaf.global_transform * leaf.get_aabb().get_center())
		assert_lt(middle.z, -0.35, "the door opens outwards")


func test_main_lever() -> void:
	var hut: Node3D = Props.substation()
	add_child_autofree(hut)
	var lever: Node3D = hut.get_node("MainLever")
	Props.set_main(hut, 0.0)
	assert_lt((lever.basis * Vector3.UP).y, -0.3, "off is down")
	Props.set_main(hut, 1.0)
	assert_gt((lever.basis * Vector3.UP).y, 0.3, "on is up")
	assert_lt((lever.basis * Vector3.UP).z, 0.0, "and never through the wall")


func test_boards() -> void:
	for n: int in [3, 4, 5]:
		var board: Node3D = Props.board(n)
		add_child_autofree(board)
		_has(board, ["Needle", "Band", "Breaker"])
		var last: float = INF
		for i: int in n:
			_has(board, ["Switch%d" % i, "Switch%d/Blade" % i, "Sign%d" % i, "Lamp%d" % i])
			var px: float = (board.get_node("Switch%d" % i) as Node3D).position.x
			assert_lt(px, last, "left to right for him who faces it")
			assert_almost_eq((board.get_node("Sign%d" % i) as Node3D).position.x, px, 0.001)
			assert_almost_eq((board.get_node("Lamp%d" % i) as Node3D).position.x, px, 0.001)
			last = px
		assert_null(board.get_node_or_null("Switch%d" % n))
		var box: AABB = _measure(board)["box"]
		assert_between(box.position.y, -0.05, 0.05, "stands on the floor")
		assert_between(box.size.x, 3.2, 3.8)
		assert_lt(box.end.y, 2.9)


func test_board_moves() -> void:
	var board: Node3D = Props.board(3, ["lamp", "pump", "lamp"] as Array[String])
	add_child_autofree(board)
	var blade: Node3D = board.get_node("Switch1/Blade")
	Props.set_switch(board, 1, 1.0)
	assert_almost_eq((blade.basis * Vector3.UP).y, 1.0, 0.001, "closed stands upright")
	Props.set_switch(board, 1, 0.0)
	assert_lt((blade.basis * Vector3.UP).z, -0.5, "open leans out")
	var needle: Node3D = board.get_node("Needle")
	Props.set_needle(board, 0.0, 0.6)
	assert_gt((needle.basis * Vector3.UP).x, 0.5, "nothing drawn: far left, seen from the front")
	Props.set_needle(board, 0.5, 0.6)
	assert_almost_eq((needle.basis * Vector3.UP).y, 1.0, 0.001)
	Props.set_needle(board, 1.0, 0.6)
	assert_lt((needle.basis * Vector3.UP).x, -0.5)
	var band: MeshInstance3D = board.get_node("Band")
	var wide: AABB = band.mesh.get_aabb()
	Props.set_needle(board, 1.0, 0.9)
	assert_lt(band.mesh.get_aabb().size.length(), wide.size.length(), "a higher limit leaves less red")
	Props.set_breaker(board, 0.0)
	assert_lt(((board.get_node("Breaker") as Node3D).basis * Vector3.UP).y, 0.2, "the breaker falls")


func test_pylons() -> void:
	var last: float = 0.0
	for kind: int in 3:
		var p: Node3D = Props.pylon(kind)
		add_child_autofree(p)
		_has(p, ["Hook", "Foot"])
		var m: Dictionary = _measure(p)
		assert_lt(int(m["tris"]), PYLON_TRIS)
		var hook: Vector3 = (p.get_node("Hook") as Node3D).position
		assert_between(hook.y, 6.0, 9.2)
		assert_gt(hook.y, last, "each kind is taller")
		last = hook.y
		var foot: Node3D = p.get_node("Foot")
		assert_almost_eq(foot.position.y, 0.0, 0.001)
		assert_gt(Vector2(foot.position.x, foot.position.z).length(), 0.7, "he stands clear of it")
		assert_lt(_front(foot).dot(foot.position), 0.0, "and looks at it")
		assert_lt((m["box"] as AABB).position.y, -0.1, "set into the ground")
		assert_eq(p.has_node("Box"), kind == 2)


func test_drum() -> void:
	for metres: float in [30.0, 60.0, 110.0]:
		var d: Node3D = Props.drum(metres)
		add_child_autofree(d)
		_has(d, ["Roll", "End"])
		var m: Dictionary = _measure(d)
		assert_lt(int(m["tris"]), DRUM_TRIS)
		assert_between((m["box"] as AABB).position.y, -0.05, 0.01, "stands on the ground")
		var end: Node3D = d.get_node("End")
		var full: float = end.position.y
		var roll: Node3D = d.get_node("Roll")
		Props.set_drum(d, 0.99)
		var top: Vector3 = roll.basis * Vector3.UP
		assert_between(absf(top.angle_to(Vector3.UP)), 0.0, PI)
		Props.set_drum(d, 0.5)
		assert_lt(end.position.y, full, "the roll is thinner")
		Props.set_drum(d, 0.0)
		assert_false((roll.get_node("Wound") as Node3D).visible, "and gone at the end")
		Props.set_drum(d, 1.0)
		assert_almost_eq(end.position.y, full, 0.0001, "everything comes back")
		assert_almost_eq(roll.basis.get_euler().x, 0.0, 0.001)


func test_drum_turns_with_what_is_drawn() -> void:
	var d: Node3D = Props.drum(60.0)
	add_child_autofree(d)
	var r: float = d.get_meta("r")
	Props.set_drum(d, 1.0 - 0.1 / 60.0)  # 10 cm
	assert_almost_eq((d.get_node("Roll") as Node3D).rotation.x, -0.1 / r, 0.002, "the top comes forward, to -Z")


func test_cable() -> void:
	var pts := PackedVector3Array()
	for k: int in 200:
		pts.append(Vector3(k * 0.4, sin(k * 0.2), cos(k * 0.1) * 3.0))
	var from: int = Time.get_ticks_usec()
	var mesh: ArrayMesh = Props.cable_mesh(pts)
	gut.p("200 points: %.2f ms" % ((Time.get_ticks_usec() - from) / 1000.0))
	assert_eq(AutoLod.triangles(mesh.surface_get_arrays(0)), 199 * 12)
	assert_not_null(mesh.surface_get_material(0))
	var v: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for k: int in [0, 6 * 57 + 2, v.size() - 1]:
		@warning_ignore("integer_division")
		assert_almost_eq(v[k].distance_to(pts[k / 6]), 0.03, 0.0005, "6 cm thick")
	var i: PackedInt32Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var n: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_NORMAL]
	assert_lt((v[i[1]] - v[i[0]]).cross(v[i[2]] - v[i[0]]).dot(n[i[0]]), 0.0, "its faces look outwards")
	assert_eq(Props.cable_mesh(PackedVector3Array([Vector3.ZERO])).get_surface_count(), 0, "one point is no cable")
	assert_eq(Props.cable_mesh(PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.UP * 3.0])).get_surface_count(), 1, "nor does a doubled one break it")


func test_what_is_lit() -> void:
	var made: Array[Node3D] = [Props.street_lamp(), Props.lamp_string(9.0, 7), Props.window_glow(1.0, 1.4), Props.pump(), Props.dance_hall_sign()]
	var most: Array[Vector3] = [Vector3(0.8, 5.5, 1.7), Vector3(9.3, 1.2, 0.4), Vector3(1.3, 1.7, 0.4), Vector3(1.8, 3.0, 2.8), Vector3(3.8, 2.1, 0.4)]
	for i: int in made.size():
		var n: Node3D = made[i]
		add_child_autofree(n)
		var m: Dictionary = _measure(n)
		assert_lt(int(m["tris"]), LAMP_TRIS if i == 0 else SMALL_TRIS)
		var size: Vector3 = (m["box"] as AABB).size
		assert_true(size.x < most[i].x and size.y < most[i].y and size.z < most[i].z, "%s keeps to its size: %s" % [n.name, size])
		for l: Node in _lights(n):
			assert_false((l as Light3D).is_visible_in_tree(), "%s starts dark" % n.name)
		Props.light_up(n, 1.0)
		for l: Node in _lights(n):
			assert_true((l as Light3D).is_visible_in_tree())
			assert_gt((l as Light3D).light_energy, 0.5)
		Props.light_up(n, 0.0)
		for l: Node in _lights(n):
			assert_false((l as Light3D).is_visible_in_tree(), "%s goes dark again" % n.name)
	_has(made[3], ["Wheel", "Stream", "Lamp"])
	_has(made[4], ["On", "Off"])
	Props.light_up(made[4], 0.5)
	assert_true((made[4].get_node("On") as Node3D).visible)
	assert_false((made[4].get_node("Off") as Node3D).visible)
	Props.run_pump(made[3], 1.0, true)
	assert_true((made[3].get_node("Stream") as Node3D).visible)


## A duplicated lamp, as a street of them is made, lights by itself.
func test_a_copy_lights_alone() -> void:
	var a: Node3D = Props.street_lamp()
	var c: Node3D = a.duplicate()
	add_child_autofree(a)
	add_child_autofree(c)
	Props.light_up(c, 1.0)
	assert_false((_lights(a)[0] as Light3D).visible)
	assert_true((_lights(c)[0] as Light3D).visible)


func test_the_hut_lights_only_its_own_lamp() -> void:
	var hut: Node3D = Props.substation()
	add_child_autofree(hut)
	var board: Node3D = Props.board(3)
	hut.get_node("BoardAt").add_child(board)
	var jewel: MeshInstance3D = board.get_node("Lamp0/Jewel")
	var dark: Array[Material] = [jewel.get_active_material(0), jewel.get_active_material(1)]
	Props.light_up(hut, 1.0)
	assert_eq([jewel.get_active_material(0), jewel.get_active_material(1)] as Array[Material], dark, "the board's lamps are the board's")
	Props.set_lamp(board.get_node("Lamp0") as Node3D, 1.0)
	assert_ne([jewel.get_active_material(0), jewel.get_active_material(1)] as Array[Material], dark)
