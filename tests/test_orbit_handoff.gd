extends GutTest
## Keep the last chase frame and the first playable frame in the same shot.

class Town extends Node3D:
	var character: BaseCharacter

var _profile: Dictionary
var _motion: bool
var _defaults: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	Homeward.state()["drive"] = 5
	_motion = Settings.reduced_motion
	_defaults = HubPlan._data
	# Preserve the approach, turn and descent in that order in a short run.
	HubPlan._data = {"_default": {"hub_defaults": {"hop": {"spool_s": 0.0, "leg_s": 1.0, "land_s": 0.4, "fade_s": 0.2}}}}


func after_each() -> void:
	HubPlan._data = _defaults
	CradleMode.profile = _profile
	Settings.reduced_motion = _motion
	Input.action_release("move_forward")
	Input.action_release("interact")


func _load_bale(lumi: Patch) -> JunkCube:
	var bale := JunkCube.create(BigNum.from_float(64.0), {"dominant": "metal"})
	add_child(bale)
	bale.global_position = lumi.global_position
	lumi.pick_up(bale)
	return bale


func _land(planet: String, walk: String = "", reduced: bool = false, local: bool = false, skip: bool = false) -> void:
	Settings.reduced_motion = reduced
	var hop: HubHop = add_child_autofree(HubHop.new())
	var cam: SphereCam = add_child_autofree(SphereCam.new())
	var lumi: Patch = add_child_autofree(Patch.new())
	lumi.set_physics_process(false)
	lumi.input = SphereInput.new()
	lumi.enable_sphere(cam.surface, cam)
	var grid := SphereGrid.new()
	grid.radius_m = cam.surface.radius
	var terrain := SphereTerrain.new(grid)
	terrain.macro_amp = 0.0
	terrain.detail_amp = 0.0
	var sm: SiteManager = add_child_autofree(SiteManager.new())
	sm.set_process(false)  # the whole return fits between two half-second stream polls
	sm.planet_id = planet
	var yard: SitePrefab = add_child_autofree(SitePrefab.new())
	var up := Vector3(0.38, 0.44, -0.81).normalized()
	yard.global_transform = Transform3D(SphereGrid.frame(up), terrain.ground(up))
	yard.is_built = true
	sm.prefabs.append(yard)
	sm.sites.append({"transform": yard.global_transform})
	if planet == "verdance":
		# A return turns toward the local landmark. Ochre faces north.
		yard.content = Node3D.new()
		yard.add_child(yard.content)
		var town := Town.new()
		yard.content.add_child(town)
		town.character = BaseCharacter.new()
		town.add_child(town.character)
		town.character.showpiece = Vector3(-59, 8, 0)
		cam.distance = 17.0
	var cargo: JunkCube
	if local:
		# A late return in the widest ship, coming from the landmark's side.
		Homeward.state()["drive"] = ShipTiers.MAX_LOOK
		var from_up := up.rotated(yard.basis.z, 1.35)
		sm.sites.append({"transform": Transform3D(SphereGrid.frame(from_up), terrain.ground(from_up))})
		if skip or reduced:
			var away := SitePrefab.new()
			sm.add_child(away)
			away.global_transform = sm.sites[1].transform
			away.is_built = true
			sm.prefabs.append(away)
			sm.focus_node = lumi
			lumi.global_position = away.global_position
			sm.tick(0.0)
			assert_false(yard.visible)
			assert_eq(sm.nearest, 1)
			cargo = _load_bale(lumi)
			hop.approaching.connect(func() -> void:
				assert_true(yard.visible and sm.nearest == 0, "the retained yard is ready before the veil opens")
			, CONNECT_ONE_SHOT)
	if walk in ["held", "release"]:
		Input.action_press("move_forward")
	if walk == "start":
		cam.distance = 4.0
	var zoom := cam.distance
	var last := {}
	var watch := func() -> void:
		if skip and hop._skip_hint and hop._skip_in <= 0.0 and not last.has("pressed"):
			last.pressed = hop.progress
			Input.action_press("interact")
		if local and hop.flying and hop.progress > 0.55:
			if last.has("frame"):
				# Remove the natural rotation of the horizon along the route.
				var prior: Basis = last.frame
				var carry := SphereMath.transport(prior, prior.y, cam.frame.y)
				var turn := SphereMath.tangent_dir(carry.z, cam.frame.y).angle_to(cam.frame.z)
				last.sweep += turn
				last.peak = maxf(last.peak, turn / maxf(0.002, hop.progress - last.k))
			else:
				last.opening = cam.distance
				last.sweep = 0.0
				last.peak = 0.0
			last.frame = cam.frame
			last.k = hop.progress
		if hop.flying and hop.progress == 1.0:
			# A final approach sample can precede the pilot's change of mind
			# without another physics tick before control is returned.
			if walk in ["start", "release"]:
				lumi.input.get_world_move(0.0)
			if walk == "start":
				Input.action_press("move_forward")
			elif walk == "release":
				Input.action_release("move_forward")
			last.heading = -cam.frame.z
			last.pitch = cam.pitch
			last.distance = cam.distance
			last.focus = cam.target.global_position
			last.spring = cam._focus
	get_tree().process_frame.connect(watch)
	var landed: bool
	if local:
		landed = await hop.hop_with(sm, lumi, cam, terrain, 1, 0)
	else:
		landed = await hop.arrive_with(sm, lumi, cam, terrain, 0)
	get_tree().process_frame.disconnect(watch)
	assert_true(landed and cam.target == lumi and lumi.can_process())
	if cargo:
		assert_eq(sm.nearest, 0, "a quick second flight leaves the pad we landed on")
		assert_true(yard.visible)
		assert_eq(lumi.carried, [cargo])
		assert_true(cargo.is_visible_in_tree())
	if skip:
		assert_true(hop._skipped and last.get("pressed", 1.0) < 1.0, "the press cuts the approach short")
		assert_not_null(hop.parked())
		assert_null(hop._skip_hint)
		assert_null(hop._out_tw)
		var controls := lumi.input as SphereInput
		assert_false(controls._fresh(), "the flight consumed the last press")
		controls.update(1.0 / 60.0)
		assert_false(controls.interact_pressed(), "the skip cannot immediately board again")
		assert_lt(controls.get_world_move(0.0).z, 0.0, "held movement reaches the pilot at once")
		Input.action_release("interact")
		await get_tree().physics_frame
		await get_tree().physics_frame
		Input.action_press("interact")
		# The action reaches PlayerInput on the next physics tick.
		await get_tree().physics_frame
		assert_true(Input.is_action_just_pressed("interact"))
		controls.update(1.0 / 60.0)
		assert_true(controls.interact_pressed(), "the next distinct press can board for home")
		return
	assert_false(last.is_empty())
	if last.is_empty():
		return
	if local:
		assert_lt(float(last.opening), 13.0, "a longer broadside arm reaches the Signal Heights towers")
		if reduced:
			assert_lt(float(last.sweep), 0.01, "fixed relative bearing under reduced motion")
		else:
			assert_gt(float(last.sweep), 1.0, "the exit is approached over the visible descent")
			assert_lt(float(last.peak), 8.0, "no angular spike as the ship passes below")
	assert_gt(lumi.forward().dot(-yard.basis.x if planet == "verdance" else -yard.basis.z), 0.9)
	assert_gt(lumi.forward().dot(last.heading), 0.9999, "no camera reversal at touchdown")
	assert_almost_eq(cam.pitch, float(last.pitch), 0.001)
	assert_almost_eq(cam.distance, float(last.distance), 0.001)
	assert_lt((lumi.global_position + cam.follow_focus_offset).distance_to(last.focus), 0.02)
	assert_lt(cam._focus.distance_to(last.spring), 0.02, "the follow spring has settled before the reset")
	assert_eq(hop._out_tw == null, not walk.is_empty() or reduced)
	if walk == "start":
		assert_true(lumi.model.transform.is_equal_approx(Transform3D.IDENTITY), "the pilot moved immediately")
		assert_not_null(hop._walk_pan)
		if hop._walk_pan:
			hop._walk_pan.custom_step(0.25)
			assert_between(cam.distance, zoom + 0.1, float(last.distance) - 0.1)
			cam.zoom_by(0.88)
			zoom = cam.distance
			hop._walk_pan.custom_step(0.016)
			assert_gt(cam.follow_focus_offset.length(), 0.2, "a manual zoom does not snap the aim")
			hop._walk_pan.custom_step(0.35)
		assert_eq(cam.distance, zoom)
		assert_eq(cam.follow_focus_offset, Vector3.ZERO)
	elif walk == "release":
		assert_null(hop._walk_pan, "already framed on the pad")
	hop._end_climb_out()


func test_first_orbit_hands_the_cockpit_shot_to_the_pilot() -> void:
	await _land("ochre")


func test_skipping_boarding_keeps_lumi_and_the_open_hatch_until_cover() -> void:
	HubPlan._data = _defaults  # the real climb and fade times
	Settings.reduced_motion = false
	var hop: HubHop = add_child_autofree(HubHop.new())
	var cam: SphereCam = add_child_autofree(SphereCam.new())
	var lumi: Patch = add_child_autofree(Patch.new())
	lumi.set_physics_process(false)
	lumi.enable_sphere(cam.surface, cam)
	var grid := SphereGrid.new()
	grid.radius_m = cam.surface.radius
	var terrain := SphereTerrain.new(grid)
	terrain.macro_amp = 0.0
	terrain.detail_amp = 0.0
	var sm: SiteManager = add_child_autofree(SiteManager.new())
	sm.set_process(false)
	sm.planet_id = "verdance"
	sm.sites.append({"transform": Transform3D(Basis.IDENTITY, Vector3.UP * terrain.R)})
	var pad := sm.pad_xf(0)
	var step := terrain.ground((pad * HubHop.STEP_OFF).normalized())
	lumi.place_on_sphere(step, pad.origin - step)
	cam.target = lumi
	cam.reset_frame(lumi.forward())
	hop.park(pad, 5)
	var bale := _load_bale(lumi)
	var cut := {"pressed": false, "moving": false, "visible": true, "elapsed": 0.0, "dt": 0.0}
	var watch := func() -> void:
		if not cut.pressed and hop._skip_in <= 0.0 and hop._board_u > 0.25:
			cut.pressed = true
			cut.start = lumi.model.position
			Input.action_press("interact")
		if not hop._skipped:
			return
		cut.elapsed += hop.get_process_delta_time()
		cut.dt = maxf(cut.dt, hop.get_process_delta_time())
		if hop._veil and hop._veil.color.a < 1.0:
			cut.visible = cut.visible and lumi.is_visible_in_tree() and hop.ship._canopy_k > 0.0
			if lumi.model.position.distance_to(cut.start) > 0.1:
				cut.moving = true
	get_tree().process_frame.connect(watch)
	assert_true(await hop.depart_with(sm, lumi, cam, terrain, 0))
	get_tree().process_frame.disconnect(watch)
	assert_true(cut.pressed and cut.visible and cut.moving, "the climb continues as the picture fades")
	assert_almost_eq(float(cut.elapsed), HubHop.fade_s(), float(cut.dt) + 0.001, "one fade")
	assert_false(hop._cues.has("whine"), "skip never starts the charge")
	assert_eq(hop._veil.color.a, 1.0)
	assert_eq(hop.ship._canopy_k, 0.0)
	assert_false(lumi.visible)
	assert_true(lumi.model.transform.is_equal_approx(Transform3D.IDENTITY))
	hop.cancel_departure(sm, lumi, cam, terrain, 0)
	assert_true(lumi.is_visible_in_tree() and lumi._stack_root.is_visible_in_tree())
	assert_eq(lumi.carried, [bale], "a failed handoff still restores the load")


func test_skip_lands_on_ochre_and_returns_control_without_reboarding() -> void:
	await _land("ochre", "held", false, false, true)


func test_return_frames_the_landmark_and_keeps_wide_zoom() -> void:
	await _land("verdance")


func test_held_input_follows_the_ground_pose() -> void:
	await _land("ochre", "held")


func test_a_close_zoom_and_a_first_step_at_touchdown_keep_ochre_in_view() -> void:
	await _land("ochre", "start")


func test_stopping_at_touchdown_on_verdance_keeps_the_ground_in_view() -> void:
	await _land("verdance", "release")


func test_reduced_motion_is_already_at_the_walk_out_view() -> void:
	await _land("ochre", "", true)


func test_local_flight_turns_on_approach_before_stepping_out() -> void:
	await _land("verdance", "", false, true)


func test_skipped_local_return_reveals_the_home_yard_with_the_same_bale() -> void:
	await _land("verdance", "held", false, true, true)


func test_the_carried_stack_follows_the_pilot_then_stows_before_the_hop() -> void:
	Settings.reduced_motion = false
	var hop: HubHop = add_child_autofree(HubHop.new())
	var lumi: Patch = add_child_autofree(Patch.new())
	lumi.set_physics_process(false)
	var ship := hop.park(Transform3D.IDENTITY, 5)
	lumi.position = HubHop.STEP_OFF
	var one := _load_bale(lumi)
	var two := _load_bale(lumi)
	var rack := lumi._stack_root
	var seat := lumi.to_local(ship.to_global(ShipModel.seat(5)))
	hop._board_pose(lumi, seat, 0.24)
	assert_gt(lumi.model.position.length(), 0.5)
	assert_true(rack.position.is_equal_approx(CarryPoint.frame(lumi.model, lumi) * CarryPoint.of(lumi.model, lumi)))
	hop._board_pose(lumi, seat, 0.5)
	assert_almost_eq(rack.position.x, seat.x, 0.01)
	assert_gt(rack.position.y, seat.y)
	hop._board_pose(lumi, seat, 0.8)
	assert_false(rack.visible)
	hop._aboard(lumi, lumi.model, true)
	assert_true(rack.visible and not lumi.visible, "a skip during boarding leaves no hidden rack on the next pad")
	lumi.visible = true
	hop._climb_out(lumi, ship)
	assert_false(rack.visible)
	hop._end_climb_out()
	assert_true(rack.is_visible_in_tree(), "early input puts the load back over Lumi immediately")
	assert_true(rack.position.is_equal_approx(CarryPoint.frame(lumi.model, lumi) * CarryPoint.of(lumi.model, lumi)))
	assert_eq(lumi.carried, [one, two])
	assert_eq(two.value.to_float(), 64.0)


func test_reduced_local_flight_sets_the_exit_bearing_under_cover() -> void:
	await _land("verdance", "", true, true)
