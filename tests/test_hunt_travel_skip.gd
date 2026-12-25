extends GutTest
## Bug hunt, travel: whoever rides up to the rocket parks the hover-sled beside it. The E that skips the
## flight got Lumi onto that sled while he was in the rocket, and he landed at the far base riding it.


func test_the_e_that_skips_a_flight_leaves_the_parked_sled_alone() -> void:
	HoverSled.register_upgrade()
	var had: Dictionary = GameState.upgrades
	GameState.upgrades = {HoverSled.UPGRADE_ID: 1}
	var hop := HubHop.new()
	var lumi := Patch.new()
	var cam := SphereCam.new()
	var sm: SiteManager = autofree(SiteManager.new())
	add_child_autofree(hop)
	add_child_autofree(lumi)
	add_child_autofree(cam)
	lumi.set_physics_process(false)
	lumi.enable_sphere(cam.surface, cam)
	var grid := SphereGrid.new()
	grid.radius_m = cam.surface.radius
	var terrain := SphereTerrain.new(grid)
	sm.sites.append({"transform": Transform3D(Basis(), Vector3.UP * grid.radius_m)})
	var pad := sm.pad_xf(0)
	hop.park(pad)
	lumi.global_position = pad * Vector3(4.5, 0, 3)
	var sled := HoverSled.new()
	sled.name = "HoverSled"
	sled.lumi = lumi
	add_child(sled)
	sled.set_process(false)
	sled.global_position = pad * Vector3(6.0, 0, 3)
	assert_true(sled.takes_e(), "on foot beside it E is the sled's")
	hop.flying = true
	hop._board(pad, lumi, cam)
	assert_eq(sled.prompt(), "", "aboard the rocket nothing offers the sled")
	assert_false(sled.use(), "and E is the flight's")
	assert_false(sled.mounted, "the sled stays where it is parked")
	hop.cancel_departure(sm, lumi, cam, terrain, 0)
	lumi.global_position = pad * Vector3(4.5, 0, 3)
	assert_true(sled.takes_e(), "back on the pad he rides it again")
	sled.free()
	GameState.upgrades = had
