extends GutTest
## Old Haul Depot: Lumi stays in view and gets past. The second Mac's test player got wedged between the
## row of solar panels and the hangar, and under the haul truck the camera had no room at all.


func _depot(stage: int) -> Node3D:
	var site := Node3D.new()
	add_child_autofree(site)
	OchreSites._hub_base(site, stage, 1.0, RandomNumberGenerator.new(), "", true)
	return site


## A ball as wide as Lumi rolls from one spot to the other, both in the depot's own metres.
func _gets_there(site: Node3D, from: Vector3, to: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.42
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = PhysLayers.PROP | PhysLayers.WORLD
	q.transform = Transform3D(Basis(), from + Vector3.UP * 0.75)
	q.motion = to - from
	return site.get_world_3d().direct_space_state.cast_motion(q)[0] >= 1.0


func test_there_is_a_way_past_the_solar_panels() -> void:
	for stage: int in [4, 5]:
		var site := _depot(stage)
		SitePrefab.collision_for(site, site)
		await wait_physics_frames(3)
		assert_false(_gets_there(site, Vector3(20, 0, 0.6), Vector3(30, 0, 0.6)), "stage %d: the panels are solid" % stage)
		assert_true(_gets_there(site, Vector3(20, 0, 6.6), Vector3(30, 0, 6.6)), "stage %d: open ground between them and the hangar" % stage)
		assert_true(_gets_there(site, Vector3(25.6, 0, 6.6), Vector3(25.6, 0, -2.0)), "stage %d: and between the two rows" % stage)
		site.free()


## The truck stood with its cab in the office's wall. Now nothing touches it, and there is a way
## all round it at every stage of the base.
func test_there_is_a_way_all_round_the_haul_truck() -> void:
	var at := Transform3D(Basis(Vector3.UP, 0.2), Vector3(-18.0, 0.0, 5.0))
	for stage: int in [1, 2, 3, 4, 5]:
		var site := _depot(stage)
		SitePrefab.collision_for(site, site)
		await wait_physics_frames(3)
		assert_false(_gets_there(site, at * Vector3(0, 0, 6), at * Vector3(0, 0, -3)), "stage %d: the truck is there" % stage)
		var way: Array[Vector3] = [Vector3(-6.4, 0, -3.5), Vector3(6.4, 0, -3.5), Vector3(6.4, 0, 3.5), Vector3(-6.4, 0, 3.5)]
		for k: int in 4:
			assert_true(_gets_there(site, at * way[k], at * way[(k + 1) % 4]), "stage %d: side %d of it is open" % [stage, k])
		site.free()


## The drawings of the late works stand on the depot's pad: Lumi can walk along them and up to each, and
## none is inside something (the truck once parked on one).
func test_the_drawing_boards_stand_free() -> void:
	for stage: int in [4, 5]:
		var site := _depot(stage)
		SitePrefab.collision_for(site, site)
		await wait_physics_frames(3)
		for d: Dictionary in LateWorks.defs("ochre"):
			var at := Vector3(float(d["board"][0]), 0, float(d["board"][1]))
			var to_pad: Vector3 = -at.normalized()
			var side: Vector3 = Vector3.UP.cross(to_pad)
			for off: Array in [[at + to_pad * 5.0, at], [at - side * 1.7, at + side * 1.7], [at + to_pad * 1.6 - side * 2.2, at + to_pad * 1.6 + side * 2.2]]:
				assert_true(_gets_there(site, off[0], off[1]), "stage %d: room round %s" % [stage, d["id"]])
		site.free()


## A save made where the truck stands now: he is put beside it (SliceOrbit asks for this space).
func test_the_truck_says_what_space_it_fills() -> void:
	var site := Node3D.new()
	add_child_autofree(site)
	OchreHaulTruck.mount(site, Transform3D.IDENTITY, "Truck")
	var fills: Array[Node] = get_tree().get_nodes_in_group(&"fills_space")
	assert_eq(fills.size(), 1)
	var room: AABB = fills[0].get_meta("fills")
	assert_true(room.has_point(Vector3(0, 0.7, 0)))
	assert_false(room.grow(0.3).has_point(Vector3(0, 0.7, 4.0)), "beside it he stands free")


func test_nobody_gets_under_the_haul_truck() -> void:
	for look: String in ["Truck", "TruckFuture", "TruckRuin"]:
		var site := Node3D.new()
		add_child_autofree(site)
		OchreHaulTruck.mount(site, Transform3D.IDENTITY, look)
		SitePrefab.collision_for(site, site)
		await wait_physics_frames(3)
		for x: float in [-5.0, -1.2, 0.0, 1.2]:
			for side: float in [-1.0, 1.0]:
				assert_false(_gets_there(site, Vector3(x, 0, side * 6.0), Vector3(x, 0, side * 1.4)), "%s: in from the side at %.1f" % [look, x])
		assert_false(_gets_there(site, Vector3(-9, 0, 0), Vector3(-5, 0, 0)), "%s: in from behind" % look)
		site.free()


class Lumi:
	extends Node3D
	var model := Node3D.new()

	func _init() -> void:
		add_child(model)


## With no room behind him the view tilts until it looks down from above his head. He was still
## switched off then, as for a lens inside his head: a picture of bare ground.
func test_he_is_there_when_the_lens_is_well_off() -> void:
	var lumi := Lumi.new()
	add_child_autofree(lumi)
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(1840.0)
	cam.target = lumi
	add_child_autofree(cam)
	cam.set_process(false)
	cam.set_physics_process(false)
	cam._arm = 0.6
	cam._hide_target(true, 1.0)
	assert_false(lumi.model.visible, "in his head: he is off")
	cam._arm = 1.4
	cam._hide_target(true, 1.75)
	assert_false(lumi.model.visible, "close behind his neck: still off")
	cam._hide_target(true, 1.9)
	assert_true(lumi.model.visible, "the same arm from above: he is there")
	cam._hide_target(true, 1.75)
	assert_true(lumi.model.visible, "and does not flicker at the edge")
