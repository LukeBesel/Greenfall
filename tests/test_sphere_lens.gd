extends GutTest
## [orbE] The lens view on the globe: SphereCam puts the eye at the model's lens point, looks level
## along the frame on the local up (no roll on the curve), and gives the near plane back after.


func _target(surface: SphereSurface, dir: Vector3) -> Node3D:
	var sc := GDScript.new()
	sc.source_code = "extends Node3D\nvar model: Node3D\nvar sphere_motor: SphereMotor\n"
	sc.reload()
	var t := Node3D.new()
	t.set_script(sc)
	var model := Node3D.new()
	t.add_child(model)
	t.set("model", model)
	add_child_autofree(t)
	t.global_transform = Transform3D(SphereMath.basis_from_up_fwd(dir, SphereGrid.frame(dir).x), surface.ground(dir))
	return t


func test_lens_pose_on_the_curve() -> void:
	var surface := SphereSurface.new(1840.0)
	var dir := Vector3(0.4, 0.6, -0.69).normalized()
	var t: Node3D = _target(surface, dir)
	var cam := SphereCam.new()
	cam.surface = surface
	cam.target = t
	add_child_autofree(cam)
	cam.reset_frame(SphereGrid.frame(dir).x)
	cam.pitch = 0.0
	var near0: float = cam.camera.near
	cam.lens_view = true
	cam.update_camera(0.0)
	assert_false(t.model.visible, "the shell cannot cover the first-person view")
	var lens_p: Vector3 = (t.get("model") as Node3D).to_global(Vector3(0, 0.78, -0.3))
	assert_almost_eq(cam.camera.global_position.distance_to(lens_p), 0.0, 0.01, "the eye sits at the lens")
	var u: Vector3 = surface.up_at(t.global_position)
	assert_almost_eq(cam.camera.global_basis.x.dot(u), 0.0, 0.01, "no roll against the local horizon")
	assert_almost_eq((-cam.camera.global_basis.z).dot(u), 0.0, 0.01, "pitch 0 looks level")
	assert_almost_eq(cam.camera.near, 0.32, 0.001)
	cam.lens_view = false
	cam.update_camera(0.0)
	assert_true(t.model.visible, "leaving the lens restores the shell")
	assert_almost_eq(cam.camera.near, near0, 0.001, "near plane given back")


func _sight_height(cam: SphereCam, board: Node3D) -> float:
	var from := board.to_local(cam.target.global_position + cam.frame.y * 0.78)
	var eye := board.to_local(cam.camera.global_position)
	return from.lerp(eye, (-0.32 - from.z) / (eye.z - from.z)).y


func test_bin_lamp_clears_the_working_hand_without_pumping_the_camera() -> void:
	var surface := SphereSurface.new(1840.0)
	var t := _target(surface, Vector3(0.45, 0.52, -0.73).normalized())
	var model := PatchModel.new()
	t.add_child(model)
	t.set("model", model)
	var cam := SphereCam.new()
	cam.surface = surface
	cam.target = t
	cam.distance = 7.25
	cam.pitch = -0.27
	add_child_autofree(cam)
	cam.reset_frame(-t.global_basis.z)
	var framing := cam.camera.global_transform
	var bay := YardSite.bin_bay(Vector3.ZERO, Vector3.FORWARD * 3.0)
	add_child_autofree(bay)
	var lamp: MeshInstance3D = bay.get_node("BayLamp/Post")
	var light: SpotLight3D = bay.get_node("BayLamp/BayLight")
	var solid: StaticBody3D = bay.get_node("BayLamp/PostBody")
	bay.global_transform = t.global_transform
	bay.global_position += t.to_global(Vector3(0.58, 0, 3.5)) - lamp.global_position
	var layers := lamp.layers
	var step := 1.0 / 60.0
	cam.update_camera(step)
	assert_eq(lamp.layers, layers, "off Lumi's shoulder, no pickup yet")
	model.beam_at(t.to_global(Vector3(1.4, 0.22, -0.6)))
	cam.update_camera(step)
	assert_eq(cam.camera.cull_mask & lamp.layers, 0, "the post covers the active pull")
	assert_true(framing.is_equal_approx(cam.camera.global_transform))
	assert_true(solid.collision_layer == PhysLayers.PROP and not solid.get_child(0).disabled)
	YardSite.bay_power(bay, true)
	assert_true(light.visible and lamp.get_meta("kit_powered"))
	model.beam_at(null)
	cam.update_camera(0.1)
	assert_eq(cam.camera.cull_mask & lamp.layers, 0, "no blink between scoops")
	cam.update_camera(0.15)
	assert_eq(lamp.layers, layers, "powered lamp visible again")
	bay.global_position -= t.global_basis.x * 0.58
	cam.update_camera(step)
	assert_eq(cam.camera.cull_mask & lamp.layers, 0, "Lumi alone stays legible")
	cam.lens_view = true
	cam.update_camera(step)
	assert_eq(lamp.layers, layers, "never mask the first-person view")
	cam.lens_view = false
	cam.view = "command"
	cam.snap()
	assert_eq(lamp.layers, layers, "the overhead view retains the landmarks")
	cam.view = "follow"
	cam.snap()
	assert_eq(cam.camera.cull_mask & lamp.layers, 0)
	cam.get_parent().remove_child(cam)
	assert_eq(lamp.layers, layers, "restored if the view closes over a post")


func test_moving_past_a_sign_clears_only_the_foreground_once() -> void:
	var surface := SphereSurface.new(1840.0)
	var t := _target(surface, Vector3(-0.55, -0.6, 0.4).normalized())
	var model := PatchModel.new()
	t.add_child(model)
	t.set("model", model)
	var start := t.global_transform
	var sign := MachineArt.sign_post("workbench", 2.1).mi()
	var distant := YardArt.street_lamp().mi()
	add_child_autofree(sign)
	add_child_autofree(distant)
	sign.global_transform = start.translated_local(Vector3(0, 0, 3.5))
	distant.global_transform = start.translated_local(Vector3(0, 0, -1.5))
	# A diagonal bay post clips both the centre and a side sweep on
	# the way past. A test centred on a stationary post misses it.
	var bay := YardSite.bin_bay(Vector3.ZERO, Vector3.FORWARD * 3.0)
	add_child_autofree(bay)
	var post: MeshInstance3D = bay.get_node("BayLamp/Post")
	bay.global_transform = start.rotated_local(Vector3.UP, 1.0)
	bay.global_position += start * Vector3(0.49, 0, 3.5) - post.global_position
	var cam := SphereCam.new()
	cam.surface = surface
	cam.target = t
	cam.distance = 7.25
	cam.pitch = -0.27
	add_child_autofree(cam)
	cam.set_process(false)
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.global_position = start * Vector3(-1.6, 0, 0)
	cam.reset_frame(-start.basis.z)
	var hidden := false
	var changes := 0
	var crossed := 0
	var max_cut := 0.0
	for i: int in 81:
		t.global_position = start * Vector3(-1.6 + i * 0.04, 0, 0)
		cam.update_camera(1.0 / 60.0)
		max_cut = maxf(max_cut, cam.distance - cam._arm)
		var from := sign.to_local(cam.camera.global_position)
		var to := sign.to_local(t.global_position + cam.frame.y * 0.78)
		var at := from.lerp(to, from.z / (from.z - to.z))
		var clear := (cam.camera.cull_mask & sign.layers) == 0
		if absf(at.x) < 0.3:
			crossed += 1
			assert_true(clear)
		if clear != hidden:
			changes += 1
			hidden = clear
		assert_ne(cam.camera.cull_mask & distant.layers, 0, "never hide the lamp beyond Lumi")
	assert_gt(crossed, 10)
	assert_lt(max_cut, 0.01, "no zoom during a diagonal crossing")
	assert_eq(changes, 2, "one pass without flicker")
	assert_false(hidden)
	cam.pitch = -1.0
	t.global_transform = start
	cam.snap()
	assert_ne(cam.camera.cull_mask & sign.layers, 0, "a high camera sees over a short sign")
	var shelter := YardArt.solid(bay, Vector3(3, 4, 1), Vector3(0, 2, 0))
	shelter.global_transform = start.translated_local(Vector3(0, 0, 5))
	await get_tree().physics_frame
	await get_tree().physics_frame
	cam.pitch = -0.27
	cam.snap()
	assert_lt(cam._arm, 5.0, "still pull in before a broad prop beyond the post")


func test_follow_looks_over_the_workbench_and_eases_back_past_its_corner() -> void:
	var surface := SphereSurface.new(1840.0)
	var up := Vector3(0.45, 0.52, -0.73).normalized()
	var target := _target(surface, up)
	var board := Node3D.new()
	add_child_autofree(board)
	board.global_transform = target.global_transform
	target.global_position = board.to_global(Vector3(0.08, 0, -1.58))
	var cam := SphereCam.new()
	cam.surface = surface
	cam.target = target
	cam.distance = 7.25
	cam.pitch = -0.27
	cam.input_enabled = false
	add_child_autofree(cam)
	cam.reset_frame(-board.global_basis.z)
	assert_lt(_sight_height(cam, board), 1.84, "ordinary follow looks into the pegboard")
	cam.bench_board = board
	var step := 1.0 / 60.0
	var start_eye := cam.camera.global_position
	cam.update_camera(step)
	assert_between(cam._tilt, 0.001, SphereCam.TILT_IN_RATE * step + 0.0001)
	assert_lt(cam.camera.global_position.distance_to(start_eye), 0.02, "no 17 cm lurch on the first frame")
	for i: int in 60:
		cam.update_camera(step)
	assert_gt(_sight_height(cam, board), 1.94, "clear line to Lumi over the shelf and jars")
	assert_almost_eq(cam._arm, 7.25, 0.005, "no zoom into the back of his head")
	assert_lt(cam.horizon_roll(), 0.001)
	# Small alternating movements at the end of the board should not pump the view.
	target.global_position = board.to_global(Vector3(1.4, 0, -1.58))
	for i: int in 150:
		cam.update_camera(step)
	var edge := cam._tilt
	var drift := 0.0
	for i: int in 48:
		target.global_position = board.to_global(Vector3(1.38 if i % 2 else 1.42, 0, -1.58))
		cam.update_camera(step)
		drift = maxf(drift, absf(cam._tilt - edge))
	assert_gt(edge, 0.1)
	assert_lt(drift, 0.035)
	target.global_position = board.to_global(Vector3(2.8, 0, -1.58))
	var before := cam._tilt
	cam.update_camera(step)
	assert_gte(cam._tilt, before - SphereCam.TILT_OUT_RATE * step - 0.0001)
	for i: int in 210:
		cam.update_camera(step)
	assert_lt(cam._tilt, 0.005)
	assert_almost_eq(cam.pitch, -0.27, 0.0001, "the player's pitch stays intact")
	target.global_position = board.to_global(Vector3(0, 0, 1.25))
	cam.snap()
	cam.update_camera(step)
	assert_eq(cam._tilt, 0.0, "facing the bench from the working side")


func test_return_from_juno_repair_clears_the_post_while_moving(side: float = use_parameters([1.0, -1.0])) -> void:
	var surface := SphereSurface.new(1840.0)
	var target := _target(surface, Vector3(0.45, 0.52, -0.73).normalized())
	var motor := SphereMotor.new(surface)
	target.set("sphere_motor", motor)
	var board := Node3D.new()
	add_child_autofree(board)
	board.global_transform = target.global_transform
	# Follow the turn out of the menu and round the right post on the
	# gamepad route. Bench-local X/Z samples four frames apart at 30 Hz.
	var path := PackedVector2Array([
		Vector2(2.48, -0.62), Vector2(2.29, -0.60), Vector2(1.85, -0.55),
		Vector2(1.49, -0.69), Vector2(1.18, -0.89), Vector2(0.67, -0.92),
		Vector2(0.12, -0.96), Vector2(-0.39, -1.22), Vector2(-0.91, -1.45),
		Vector2(-1.30, -1.50)
	])
	target.global_position = board.to_global(Vector3(side * path[0].x, 0, path[0].y))
	var cam := SphereCam.new()
	cam.surface = surface
	cam.target = target
	cam.distance = 7.25
	cam.pitch = -0.27
	cam.input_enabled = false
	cam.bench_board = board
	add_child_autofree(cam)
	cam.reset_frame(-(board.global_basis * Basis(Vector3.UP, side * 0.91)).z)
	var lowest := INF
	var step := 1.0 / 30.0
	var speed := 0.0
	var peak_accel := 0.0
	for segment in range(1, path.size()):
		for frame in range(1, 5):
			var at := path[segment - 1].lerp(path[segment], float(frame) / 4.0)
			var before := target.global_position
			target.global_position = board.to_global(Vector3(side * at.x, 0, at.y))
			motor.hv = (target.global_position - before) / step
			var tilt := cam._tilt
			cam.update_camera(step)
			assert_lte(cam._tilt - tilt, SphereCam.TILT_IN_RATE * step + 0.0001)
			var next_speed := (cam._tilt - tilt) / step
			peak_accel = maxf(peak_accel, absf(next_speed - speed) / step)
			speed = next_speed
			var pilot := board.to_local(target.global_position + cam.frame.y * 0.78)
			var eye := board.to_local(cam.camera.global_position)
			var hit := pilot.lerp(eye, (-0.32 - pilot.z) / (eye.z - pilot.z))
			if absf(hit.x) < 1.09:
				lowest = minf(lowest, hit.y)
	assert_true(is_finite(lowest), "the route crosses behind the shelf")
	assert_gt(lowest, 1.94, "the shelf no longer covers Lumi while the arm follows")
	assert_lte(peak_accel, 6.01, "ease into the climb and out again on both corners")
	assert_almost_eq(cam.pitch, -0.27, 0.0001)
	target.global_position = board.to_global(Vector3(side * 1.48, 0, 0.86))
	motor.hv = board.global_basis.x * (-side * 4.2)
	cam.reset_frame(-board.global_basis.z)
	for i: int in 15:
		cam.update_camera(step)
	assert_eq(cam._tilt, 0.0, "walking across the front keeps the ordinary framing")


func test_lens_shows_the_block_under_lumi() -> void:
	var layers: OrbitLayers = autofree(OrbitLayers.new())
	layers.so = autofree(SliceOrbit.new())
	layers.so.globe = autofree(OrbitPlanet.new())
	layers.so.cam = autofree(SphereCam.new())
	var sm: SiteManager = autofree(SiteManager.new())
	layers.so.globe.site_manager = sm
	var prefab: SitePrefab = add_child_autofree(SitePrefab.new())
	sm.prefabs.append(prefab)
	sm.nearest = 0
	prefab.content = Node3D.new()
	prefab.add_child(prefab.content)
	prefab.is_built = true
	var site := VerdanceSite.new()
	prefab.content.add_child(site)
	var up := Vector3(0.4, 0.6, -0.69).normalized()
	var grid := SphereGrid.for_freq(8)
	site.transform = Transform3D(SphereGrid.frame(up), up * grid.radius_m)
	site.layout = CityLayout.new(4471, CityLayout.PITCH)
	var life := TownLife.attach(site, grid, SphereCells.new(grid.cell_count()), 0)
	life.set_process(false)
	life._progress[Vector2i.ZERO] = Vector2i(2, 4)
	life._progress[Vector2i.RIGHT] = Vector2i(5, 6)
	var patch := Patch.new()
	patch.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(patch)
	patch.global_position = site.global_position
	var hud := HUD.new()
	hud.patch = patch
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	add_child_autofree(hud)
	var lens := LensOverlay.new()
	lens.patch = patch
	lens.hud = hud
	lens.cam = layers.so.cam
	lens.block_reading_fn = layers._lens_block_reading
	add_child_autofree(lens)
	await get_tree().process_frame
	await get_tree().process_frame
	assert_false(lens._readout.is_visible_in_tree())
	var toggle := InputEventAction.new()
	toggle.action = "lens_view"
	toggle.pressed = true
	layers.so.cam._unhandled_input(toggle)
	lens._process(0.01)
	assert_true(lens._readout.is_visible_in_tree())
	assert_gt(hud.top_left_rect().end.y, 0.0)
	assert_gt(lens._readout.position.y, hud.top_left_rect().end.y)
	assert_true(lens._readout.text.ends_with(tr("Block repair · %d hexes left") % 2))
	patch.global_position = site.to_global(Vector3.RIGHT * CityLayout.PITCH)
	lens._process(0.01)
	assert_true(lens._readout.text.ends_with(tr("Block repair · 1 hex left")))
	# Put the final dirty street on a neighbouring cell of this curved
	# surface. Only the camera turns. The wallet stays put.
	var camera := Camera3D.new()
	add_child_autofree(camera)
	layers.so.cam.camera = camera
	var at := patch.global_position
	var here := grid.cell_at_exact(at)
	var other := grid.neighbors(here)[0]
	var key := Vector2i.RIGHT
	life._progress[key] = Vector2i(0, 1)
	life._cells_of[key] = PackedInt32Array([other])
	life._owner[other] = key
	life.cells.set_junk(other, 1.0)
	var normal := at.normalized()
	var front := grid.centers[other].slide(normal).normalized()
	var side := front.cross(normal)
	var distance := roundi(grid.centers[other].slide(normal).length() * at.length())
	for pair: Array in [[front, "Last hex · %d m ahead"], [-front, "Last hex · %d m behind"],
			[side, "Last hex · %d m left"], [-side, "Last hex · %d m right"]]:
		camera.global_basis = Basis(pair[0].cross(normal), normal, -pair[0]).rotated(pair[0].cross(normal), -0.74)
		assert_eq(lens._block_line(), tr(pair[1]) % distance)
	life._cells_of[key] = PackedInt32Array([here])
	life._owner[here] = key
	life.cells.set_junk(here, 1.0)
	assert_eq(lens._block_line(), tr("Last hex · Here"))
	life.cells.set_junk(here, 0.0)
	assert_eq(lens._block_line(), tr("Block repair · 1 hex left"), "no stale bearing before the next town poll")
	var upgrades := GameState.upgrades.duplicate()
	GameState.upgrades["baler"] = 1
	patch.compartment.reserve(patch.capacity())
	lens._process(0.01)
	assert_true(lens._readout.text.ends_with(tr("BALE READY")))
	GameState.upgrades = upgrades
	life._progress[Vector2i.RIGHT] = Vector2i(6, 6)
	patch.compartment.pending = 0.0
	lens._process(0.01)
	assert_true(lens._readout.text.ends_with(tr("Block repaired")))
	prefab.hide()
	lens._process(0.01)
	assert_true(lens._readout.text.ends_with("\n"))
	prefab.show()
	layers.so.cam.view = "command"
	assert_eq(lens._block_line(), "")
	layers.so.cam.view = "follow"
	sm.planet_id = "ochre"
	assert_eq(lens._block_line(), "")
	sm.planet_id = "verdance"
	patch.global_position = site.to_global(Vector3.LEFT * CityLayout.PITCH)
	assert_eq(lens._block_line(), "", "unmapped land cannot claim a repair")
	layers.so.cam._unhandled_input(toggle)
	lens._process(0.01)
	assert_false(lens._readout.is_visible_in_tree())


func test_lens_readout_yields_to_the_raised_radio_and_event_banner() -> void:
	var view := Vector2(853, 480)
	var text := Vector2(220, 58)
	var wallet := Rect2(20, 20, 195, 72)
	var objective := Rect2(506, 20, 330, 146)
	var radio := Rect2(24, 112, 335, 112)
	var banner := Rect2(242, 16, 260, 70)
	var panels: Array[Rect2] = [wallet, objective]
	assert_eq(LensOverlay.readout_origin(view, text, panels), Vector2(60, 100))
	panels.append(radio)
	var origin := LensOverlay.readout_origin(view, text, panels)
	assert_true(origin.is_finite())
	for rect: Rect2 in panels:
		assert_false(rect.grow(8.0).intersects(Rect2(origin, text)))
	panels.append(banner)
	assert_false(LensOverlay.readout_origin(view, text, panels).is_finite())
	panels.erase(radio)
	assert_eq(LensOverlay.readout_origin(view, text, panels), Vector2(60, 100))


# [h4] A post right by the lens filled the edge of the screen without hiding Lumi.
func test_a_post_beside_the_lens_steps_out_with_what_hangs_on_it() -> void:
	var surface := SphereSurface.new(1840.0)
	var t := _target(surface, Vector3(0.45, 0.52, -0.73).normalized())
	var model := PatchModel.new()
	t.add_child(model)
	t.set("model", model)
	var cam := SphereCam.new()
	cam.surface = surface
	cam.target = t
	cam.distance = 8.6
	add_child_autofree(cam)
	cam.set_process(false)
	cam.reset_frame(-t.global_basis.z)
	var depot := Depot.new()
	add_child_autofree(depot)
	var post := depot._scale_post as MeshInstance3D
	depot.global_transform = t.global_transform
	depot.global_position += t.to_global(Vector3(1.6, 0, 6.6)) - post.global_position
	cam.update_camera(1.0 / 60.0)
	assert_eq(cam.camera.cull_mask & post.layers, 0, "beside the lens")
	assert_eq(cam.camera.cull_mask & depot._needle.layers, 0, "its hand goes with it")
	depot.global_position += t.global_basis.z * -3.0
	cam.update_camera(1.0 / 60.0)
	assert_eq(post.layers, 1, "back a few steps on")
	assert_eq(depot._needle.layers, 1)
	depot.global_position += t.global_basis.x * 3.4
	cam.update_camera(1.0 / 60.0)
	var foot := cam.camera.global_transform.affine_inverse() * post.global_position
	assert_eq(post.layers == 1, not (absf(foot.x) > -foot.z * 0.7 and foot.length() < 4.8), "large at the picture's edge")
