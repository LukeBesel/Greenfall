extends GutTest
## Playtest 4 (Windows laptop): walking past behind the start yard's "OLD TOWN" sign with the camera
## facing the street, the camera stayed behind the board, which filled the view and hid Lumi. The
## board has nothing to bump into, so no sweep of the arm saw it. The follow camera now comes in
## front of it, as it does for a bus stop's panels; the same for the holo sign of the later yard.

const R: float = 1840.0


class CamTarget:
	extends Node3D
	var model := Node3D.new()

	func _init() -> void:
		add_child(model)


func _yard(level: int) -> StreetDressing:
	var layout := CityLayout.new(4471, 150.0, false)
	var d := StreetDressing.new()
	add_child_autofree(d)
	d.position = Vector3(0, R, 0)  # the top of the globe: the yard's own frame is the world's
	await d.build(layout, null, 0, "Old Town", "", level)
	return d


## The board's face in the yard's frame (planet/street_dressing.gd: _build_name_sign, _build_holo_sign).
func _board(d: StreetDressing, level: int) -> AABB:
	var z: float = d._sign_z + 0.1
	if level >= 3:
		return AABB(Vector3(d._sign_x - 2.5, 3.7 - 0.675, z - 0.03), Vector3(5.0, 1.35, 0.06))
	return AABB(Vector3(d._sign_x - 2.4, 2.85 - 0.65, z - 0.04), Vector3(4.8, 1.3, 0.08))


func _panels(d: StreetDressing) -> Array:
	return get_tree().get_nodes_in_group(&"shelter_panel").filter(func(n: Node) -> bool:
		return d.is_ancestor_of(n) and not n.get_parent() is CollisionObject3D)


## The panels of the yard's own sign: the shops' awnings and neon signs over the pavement have theirs too.
func _boards(d: StreetDressing) -> Array:
	var at := Vector2(d._sign_x, d._sign_z)
	return _panels(d).filter(func(n: Node) -> bool:
		var p := d.to_local((n as Node3D).global_position)
		return Vector2(p.x, p.z).distance_to(at) < 1.0)


func test_the_camera_never_sits_behind_the_yard_sign(level: int = use_parameters([1, 3])) -> void:
	var d: StreetDressing = await _yard(level)
	var board: AABB = _board(d, level)
	var panels: Array = _boards(d).filter(func(n: Node) -> bool: return (n as Node3D).is_visible_in_tree())
	assert_eq(panels.size(), 1, "the sign that shows has a panel for the camera")
	if panels.size() == 1:
		var cs: CollisionShape3D = panels[0]
		assert_null(cs.get_parent() as CollisionObject3D, "and it is nothing to bump into")
		assert_almost_eq(d.to_local(cs.global_position), board.get_center(), Vector3.ONE * 0.05)
	var t := CamTarget.new()
	add_child_autofree(t)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	await wait_physics_frames(3)
	var behind: Array[String] = []
	var checked: int = 0
	# He walks along the street side of the sign, past it and on; the camera looks out of the yard.
	for back: float in [2.5, 3.5, 4.5, 5.5, 6.5, 7.5]:
		for along: float in [-3.5, -2.0, 0.0, 2.0, 3.5]:
			t.global_position = Vector3(d._sign_x + along, R, board.get_center().z - back)
			cam.reset_frame(Vector3(0, 0, -1))  # looking at the street: the camera is on the yard's side of him
			for k: int in 90:
				cam.update_camera(1.0 / 60.0)
			var chest: Vector3 = d.to_local(t.global_position + Vector3.UP * 0.6)
			var eye: Vector3 = d.to_local(cam.camera.global_position)
			checked += 1
			if board.intersects_segment(chest, eye) != null:
				behind.append("%.1f m behind, %.1f m along: eye %s" % [back, along, eye])
	assert_eq(behind, [] as Array[String], "the board is between the camera and Lumi at %d of %d spots" % [behind.size(), checked])


func test_a_hidden_layers_sign_does_not_hold_the_camera() -> void:
	var d: StreetDressing = await _yard(1)
	var shown: int = 0
	for n: Node in _boards(d):
		assert_true(n.is_in_group(&"shelter_panel"))
		shown += 1 if (n as Node3D).is_visible_in_tree() else 0
	assert_eq(shown, 1, "level 1: the painted board alone (the holo sign comes with level 3)")
	var t := CamTarget.new()
	add_child_autofree(t)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	await wait_physics_frames(3)
	# Well clear of the yard nothing shortens the arm.
	t.global_position = Vector3(d._sign_x, R, -40.0)
	cam.reset_frame(Vector3(0, 0, -1))
	for k: int in 60:
		cam.update_camera(1.0 / 60.0)
	assert_false(is_finite(cam._shelter_reach), "no panel in reach")


## The ship runs up on the pad and leaves over the street: the sign stood between it and the camera.
func test_the_departing_ship_is_not_behind_the_yard_sign() -> void:
	var d: StreetDressing = await _yard(1)
	var board: AABB = _board(d, 1)
	var ship := SphereCam.ChaseFocus.new()
	add_child_autofree(ship)
	ship.global_position = Vector3(d._sign_x, R + 2.0, 0)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = ship
	cam.max_distance = 40.0
	add_child_autofree(cam)
	cam.set_process(false)
	cam.distance = 16.0
	cam.pitch = -0.13
	await wait_physics_frames(3)
	for on: bool in [false, true]:
		ship.boards = on
		cam.reset_frame(Vector3(0, 0, 1))
		for k: int in 60:
			cam.update_camera(1.0 / 60.0)
		var eye: Vector3 = d.to_local(cam.camera.global_position)
		if on:
			assert_gt(eye.z, board.get_center().z, "in front of the board")
		else:
			assert_lt(eye.z, board.get_center().z, "the case: 16 m back is behind it")


## With a wall close behind Lumi the view tilts up over him: a shop's awning, or its neon sign, then
## covered half the picture (Stack Works). Both have a panel, and jumping up through an awning is no reason to come in.
func test_an_awning_and_a_neon_sign_have_a_panel_for_the_camera() -> void:
	var d: StreetDressing = await _yard(1)
	assert_gt(d.canopies.size(), 0, "the street has awnings")
	var panels: Array = _panels(d)
	for c: Dictionary in d.canopies:
		var near: Array = panels.filter(func(n: Node) -> bool:
			var p := d.to_local((n as Node3D).global_position)
			return Vector2(p.x - c.at.x, p.z - c.at.z).length() < 1.2 and p.y > 2.2 and p.y < 3.0 \
				and absf(((n as CollisionShape3D).shape as BoxShape3D).size.x - c.width) < 0.01)
		assert_eq(near.size(), 1, "one panel along the awning at %s" % c.at)
	for n: Node in d.find_children("NeonSign*", "Node3D", true, false):
		assert_not_null(n.get_node_or_null("ViewPanel"), "%s has a panel" % n.name)
	var t := CamTarget.new()
	add_child_autofree(t)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.target = t
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	var first: Vector3 = d.canopies[0].at
	var awning: CollisionShape3D = panels.filter(func(n: Node) -> bool:
		var p := d.to_local((n as Node3D).global_position)
		return Vector2(p.x - first.x, p.z - first.z).length() < 1.2 and p.y < 3.0)[0]
	var mid := awning.global_position
	var out := awning.global_basis.z.normalized()
	assert_true(is_finite(cam._shelter_limit(mid + Vector3.DOWN * 1.5 + out * 0.2, mid + Vector3.UP * 2.0, 0.0)), "from above: it is in the way")
	assert_false(is_finite(cam._shelter_limit(mid, mid + Vector3.UP * 2.0, 0.0)), "he is in it: it is not")


## The kit fronts carry a row of metal sun hoods (or a small balcony) over the first storey. Backed
## against such a wall the view climbed over them, and a hood filled the picture (Stack Works).
func test_the_hoods_and_balconies_on_a_wall_have_a_panel(seed_v: int = use_parameters([4539, 4539 | 8, 4539 & ~8])) -> void:
	var city := CityView.new()
	add_child_autofree(city)
	city.position = Vector3(0, R, 0)
	await city._load_kit(CityView.APT)
	await city._load_kit(CityView.FAC)
	city._body = BuildingDetail.Geo.new()
	city._det = BuildingDetail.Geo.new()
	city._mended = BuildingDetail.Geo.new()
	city._detail.roof_damage = BuildingDetail.Geo.new()
	var r := Rect2(-6, -6, 12, 12)
	city._build_building(Vector2i.RIGHT, {"rect": r, "face": Vector2.UP, "bays": 4, "floors": 5,
		"style": "apartments", "seed": seed_v})
	city._flush_block(Vector2i.RIGHT, false)
	var panels: Array = get_tree().get_nodes_in_group(&"shelter_panel").filter(func(n: Node) -> bool: return city.is_ancestor_of(n))
	assert_eq(panels.size(), 1, "one panel for the whole row")
	assert_true(city._detail.ledges.is_empty(), "and none left over for the next block")
	if panels.size() != 1:
		return
	var panel: CollisionShape3D = panels[0]
	assert_null(panel.get_parent() as CollisionObject3D, "nothing to bump into")
	var at := city.to_local(panel.global_position)
	assert_between(at.z, -6.8, -6.0, "it stands out over the pavement")
	assert_between(at.y, 5.0, 6.5, "over the first storey")
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(R)
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.set_process(false)
	var chest := city.to_global(Vector3(at.x, 0.6, -8.0))
	var over := city.to_global(Vector3(at.x, at.y + 1.0, -6.15))
	var limit: float = cam._shelter_limit(chest, over, 0.0)
	assert_true(is_finite(limit), "the camera above it comes down")
	assert_lt(city.to_local(chest.move_toward(over, limit)).y, at.y, "to under the hood")
	# The list of near panels is made again when one goes or he is somewhere else.
	assert_false(is_finite(cam._shelter_limit(chest + Vector3.LEFT * 60.0, over + Vector3.LEFT * 60.0, 0.0)), "60 m on there is none")
	assert_true(is_finite(cam._shelter_limit(chest, over, 0.0)), "back again: it counts")
	panel.free()
	assert_false(is_finite(cam._shelter_limit(chest, over, 0.0)), "gone: it does not")
