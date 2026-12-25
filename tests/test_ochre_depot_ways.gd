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
