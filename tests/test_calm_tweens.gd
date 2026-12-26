extends GutTest
## Compare the moving and still versions of the same interactions, including the hand-back.
## Step only the tweens made by the action under test.

const Seat := preload("res://planet/planets/anvil/machine_seat.gd")
const Baths := preload("res://planet/planets/rime/jobs/baths.gd")
const Kettle := preload("res://planet/planets/rime/marks/kettle_mark.gd")
const Grade := preload("res://art/shaders/photo_grade.gdshader")


class Yard extends Node3D:
	var orbit: SliceOrbit
	var patch: Patch
	var field: bool = true


class Train extends "res://planet/planets/anvil/engine_nine.gd":
	func stage() -> String:
		return "shunt"

	func _tail() -> String:
		return ENGINE

	func _run_sound(_throttle_in: float, _manned: bool) -> void:
		pass


class Taps extends "res://planet/planets/rime/jobs/baths.gd":
	func sound(_id: String, _fallback: String, _pitch: float = 1.0, _db: float = -4.0) -> void:
		pass


class Relay extends "res://planet/planets/rime/jobs/memos.gd":
	var cues: Array[String] = []

	func _dress_desk() -> void:
		pass

	func sound(id: String, _fallback: String, _pitch: float = 1.0, _db: float = -4.0) -> void:
		cues.append(id)


class Shutter extends PhotoPanel:
	func _ready() -> void:
		_capture = Button.new()
		add_child(_capture)


var _old: Dictionary = {}


func before_each() -> void:
	for key: String in ["reduced_motion", "reduce_flashing", "shake_intensity", "camera_follow"]:
		_old[key] = Settings.get(key)
	Settings.reduced_motion = false
	Settings.reduce_flashing = false
	Settings.shake_intensity = 1.0
	Settings.camera_follow = 1.0


func after_each() -> void:
	for key: String in _old:
		Settings.set(key, _old[key])


func _issued(before: Array) -> Array[Tween]:
	var out: Array[Tween] = []
	for tw: Tween in get_tree().get_processed_tweens():
		if not before.has(tw):
			out.append(tw)
	return out


func _point(parent: Node, at: Vector3) -> Node3D:
	var n := Node3D.new()
	parent.add_child(n)
	n.global_position = at
	return n


func _yard() -> Yard:
	var yard: Yard = add_child_autofree(Yard.new())
	yard.orbit = autofree(SliceOrbit.new())
	var cam := SphereCam.new()
	cam.surface = SphereSurface.new(100.0)
	yard.add_child(cam)
	yard.orbit.cam = cam
	cam.process_mode = Node.PROCESS_MODE_DISABLED
	cam.input_enabled = false
	cam.collide_mask = 0
	cam.prop_mask = 0
	yard.patch = Patch.new()
	yard.patch.input = PlayerInput.new()
	yard.patch.enable_sphere(cam.surface, cam)
	yard.add_child(yard.patch)
	yard.patch.process_mode = Node.PROCESS_MODE_DISABLED
	yard.patch.global_position = Vector3.UP * 100.0
	cam.target = yard.patch
	cam.reset_frame(Vector3.FORWARD)
	return yard


func _check_cut(cam: SphereCam) -> void:
	var at: Vector3 = cam.target.global_position
	assert_true(cam._focus.is_equal_approx(at + at.normalized() * 1.1), "no glide left in the follow rig")


func test_switching_on_motion_reduction_clears_an_existing_shake_and_follow_turn() -> void:
	var cam: SphereCam = _yard().orbit.cam
	Settings.reduce_flashing = true
	cam.add_trauma(1.0)
	cam.update_camera(0.02)
	assert_gt(absf(cam.camera.h_offset), 0.01)
	var facing: Basis = cam.view_frame()
	cam._auto_rate = 0.8
	Settings.reduced_motion = true
	cam.update_camera(0.01)
	assert_true(cam.view_frame().is_equal_approx(facing))
	assert_eq(cam.camera.h_offset, 0.0)
	assert_eq(cam.camera.v_offset, 0.0)
	cam.add_trauma(1.0)
	Settings.reduced_motion = false
	cam.update_camera(0.0)
	assert_eq(cam._trauma, 0.0)
	assert_eq(cam.camera.v_offset, 0.0)


func test_train_shows_the_same_wagon_and_respects_the_lens_limit() -> void:
	for still: bool in [false, true]:
		Settings.reduced_motion = still
		var yard := _yard()
		var cam: SphereCam = yard.orbit.cam
		var train := Train.new()
		yard.add_child(train)
		train.world = yard
		train.seat = autofree(Seat.new())
		train.seat.world = yard
		train.cfg = {"camera": {"yard": [45.0, -0.7]}}
		train.engine = _point(train, Vector3.UP * 100.0)
		var nose := _point(train.engine, Vector3(0, 102, -4))
		nose.name = "Look"
		train.nodes[Train.ENGINE] = train.engine
		train._eye = _point(train, nose.global_position)
		train._moves = [{"dir": -1}]
		cam.target = train._eye
		cam.max_distance = 22.0
		train._view_tick(0.01)
		assert_eq(train._view_tw == null, still)
		if still:
			_check_cut(cam)
			assert_eq(train._eye_k, 1.0)
		else:
			train._view_tw.custom_step(0.3)
			assert_lt(cam.distance, 22.0)
			train._view_tw.custom_step(1.0)
			train._view_tick(1.5)
		assert_almost_eq(cam.distance, 22.0, 0.0001)
		assert_almost_eq(cam.pitch, -0.7, 0.0001)
		assert_true(train._eye.global_position.is_equal_approx(Vector3(0, 101.6, Train.EYE_BACK_M)))
		train._moves[0]["dir"] = 1
		train._view_tick(0.01 if still else 1.5)
		assert_eq(train._eye.global_position, nose.global_position)
		# A change of setting while the lens is travelling must also end that tween.
		if not still:
			train._view = "drive"
			cam.distance = 6.0
			train._view_tick(0.01)
			var old: Tween = train._view_tw
			old.custom_step(0.1)
			Settings.reduced_motion = true
			train._view_tick(0.01)
			assert_false(old.is_running())
			assert_eq(cam.distance, 22.0)


func test_baths_frame_the_taps_then_the_duck_and_release_lumi() -> void:
	var normal := Basis.IDENTITY
	for still: bool in [false, true]:
		Settings.reduced_motion = still
		var yard := _yard()
		var cam: SphereCam = yard.orbit.cam
		var bath := Taps.new()
		yard.add_child(bath)
		bath.world = yard
		bath._eye = _point(bath, Vector3.UP * 100.0)
		var tub := Baths.Bath.new()
		tub.stand = _point(bath, Vector3(3, 100, 0))
		bath._baths.append(tub)
		cam.pitch = -0.17
		cam.distance = 13.0
		yard.patch.sphere_motor.speed_mult = 1.3
		bath._take(0)
		assert_false(yard.patch.sphere_motor.can_jump)
		bath._off = 5.0  # hold the taps without steering or awarding anything
		bath._hold(0.1)
		assert_eq(bath._turned == 1.0, still)
		if still:
			_check_cut(cam)
			assert_true(cam.frame.is_equal_approx(normal))
		else:
			bath._hold(1.0)
			normal = cam.frame
		assert_almost_eq(cam.pitch, Baths.VIEW_PITCH, 0.0001)
		var duck := Vector3(-3, 100, -4)
		var before := get_tree().get_processed_tweens()
		bath._show_duck(duck)
		assert_eq(bath._eye.global_position == duck, still)
		for tw: Tween in _issued(before):
			tw.custom_step(2.0)
		assert_true(bath._eye.global_position.is_equal_approx(duck))
		before = get_tree().get_processed_tweens()
		bath._let_go()
		assert_eq(is_equal_approx(cam.pitch, -0.17), still)
		for tw: Tween in _issued(before):
			tw.custom_step(1.0)
		assert_almost_eq(cam.pitch, -0.17, 0.0001)
		assert_eq(cam.distance, 13.0)
		assert_same(cam.target, yard.patch)
		assert_eq(yard.patch.sphere_motor.speed_mult, 1.3)
		assert_true(yard.patch.sphere_motor.can_jump)
		assert_false(yard.patch.has_meta("aboard"))
		if still:
			_check_cut(cam)


func test_a_second_knock_on_the_kettle_comes_to_the_same_rest() -> void:
	var mark: Kettle = add_child_autofree(Kettle.new())
	var pot := _point(mark, Vector3.UP)
	Settings.reduce_flashing = true
	mark.wobble(pot)
	mark._wobble_tw.custom_step(0.09)
	assert_gt(absf(pot.rotation.x), 0.1)
	mark._wobble_tw.custom_step(0.5)
	assert_almost_eq(pot.rotation.x, 0.0, 0.001)
	mark.wobble(pot)
	mark._wobble_tw.custom_step(0.09)
	var moving: Tween = mark._wobble_tw
	Settings.reduced_motion = true
	var before := get_tree().get_processed_tweens()
	mark.wobble(pot)
	assert_false(moving.is_running())
	assert_eq(_issued(before).size(), 0)
	assert_almost_eq(pot.rotation.x, 0.0, 0.001)


func test_relay_shows_the_dish_and_waits_for_its_lamp_before_leaving() -> void:
	for still: bool in [false, true]:
		Settings.reduced_motion = still
		var yard := _yard()
		var cam: SphereCam = yard.orbit.cam
		var relay := Relay.new()
		yard.add_child(relay)
		relay.world = yard
		relay.step = {"sky_s": 2.0, "sky_from": [0.0, 0.0], "sky_to": [45.0, 30.0]}
		relay._desk = {"root": _point(relay, Vector3.UP * 100.0)}
		var head := _point(relay, Vector3.UP * 100.0)
		var bowl := _point(relay, Vector3.UP * 100.0)
		var lamp := StandardMaterial3D.new()
		relay._sky = {"head": head, "bowl": bowl, "lamp": lamp}
		relay._eye = _point(relay, Vector3.UP * 100.0)
		relay._was = {"speed_mult": 1.3, "can_jump": true, "distance": 7.0, "pitch": -0.42,
			"collide_mask": 0, "prop_mask": 0}
		cam.target = relay._eye
		yard.patch.set_meta("aboard", true)
		yard.patch.sphere_motor.can_jump = false
		var before := get_tree().get_processed_tweens()
		relay._turn_to_sky()
		var moves := _issued(before)
		assert_eq(moves.size(), 1)
		assert_eq(cam.distance == 11.0, still)
		var up := Vector3(0.0, 103.4, -3.0)
		assert_eq(relay._eye.global_position.is_equal_approx(up), still)
		if still:
			_check_cut(cam)
		var go: Tween = moves[0]
		go.custom_step(2.5)
		assert_true(relay._eye.global_position.is_equal_approx(up))
		assert_almost_eq(cam.distance, 11.0, 0.001)
		assert_eq(relay.cues.size(), 1)
		go.custom_step(0.5)
		assert_eq(relay.cues, ["ri_memos_sky", "ri_memos_lamp"] as Array[String])
		assert_same(cam.target, relay._eye)
		assert_almost_eq(head.rotation.y, deg_to_rad(45.0), 0.001)
		assert_almost_eq(bowl.rotation.x, deg_to_rad(60.0), 0.001)
		assert_true(lamp.emission.is_equal_approx(Color(1.0, 0.96, 0.88)))
		go.custom_step(1.1)
		assert_same(cam.target, yard.patch)
		assert_eq(cam.pitch, -0.42)
		assert_eq(cam.distance, 7.0)
		assert_true(yard.patch.sphere_motor.can_jump)
		assert_false(yard.patch.has_meta("aboard"))
		assert_true(relay._was.is_empty())
		if still:
			_check_cut(cam)


func test_constellation_is_visible_for_both_choices_and_a_second_press_keeps_the_return_pose() -> void:
	var eggs: EasterEggs = add_child_autofree(EasterEggs.new())
	var yard := _yard()
	eggs.world = yard
	var cam: SphereCam = yard.orbit.cam
	for still: bool in [false, true]:
		Settings.reduced_motion = still
		Settings.reduce_flashing = not still
		for lens: bool in [false, true]:
			cam.pitch = -0.27
			cam.lens_view = lens
			eggs._look_up()
			var look: Tween = eggs._look_tw
			look.custom_step(0.4)
			assert_eq(is_equal_approx(cam.pitch, 0.5), still)
			eggs._look_up()
			assert_same(eggs._look_tw, look)
			look.custom_step(2.0)
			assert_true(cam.lens_view)
			assert_almost_eq(cam.pitch, 0.5, 0.001)
			look.custom_step(3.0)
			assert_true(cam.lens_view)
			look.custom_step(0.4)
			assert_eq(cam.lens_view, lens)
			assert_almost_eq(cam.pitch, -0.27, 0.001)
			# A manually stepped tween stays registered until the next frame.
			look.kill()


func test_replaying_a_curiosity_clears_its_old_flash_and_wobble() -> void:
	var eggs: EasterEggs = autofree(EasterEggs.new())
	var panel: MeshInstance3D = add_child_autofree(MeshInstance3D.new())
	var glass := StandardMaterial3D.new()
	glass.emission = Color.BLUE
	glass.emission_energy_multiplier = 0.5
	panel.material_override = glass
	var sign: Node3D = add_child_autofree(Node3D.new())
	var prop: Node3D = add_child_autofree(Node3D.new())
	prop.global_position = Vector3.UP * 100.0
	var anim := _point(prop, prop.global_position)
	anim.name = "Anim"
	var led := _point(anim, prop.global_position)
	led.name = "Led"
	var camera := {"kind": "camera", "node": prop}
	for still: bool in [false, true]:
		Settings.reduced_motion = false
		Settings.reduce_flashing = false
		eggs._flash(panel, Color.RED, 4.0)
		eggs._wobble(sign, 0.1)
		eggs._effect(camera)
		(panel.get_meta(&"egg_move") as Tween).custom_step(0.2)
		(sign.get_meta(&"egg_move") as Tween).custom_step(0.06)
		(led.get_meta(&"egg_move") as Tween).custom_step(0.2)
		assert_gt((panel.material_override as StandardMaterial3D).emission_energy_multiplier, 3.0)
		assert_gt(absf(sign.rotation.z), 0.08)
		assert_true((led.get_meta(&"egg_move") as Tween).is_running())
		led.visible = false  # repeat on the dark half, independent of bool interpolation
		Settings.reduced_motion = still
		Settings.reduce_flashing = not still
		eggs._flash(panel, Color.RED, 4.0)
		eggs._effect(camera)
		eggs._wobble(sign, 0.1)
		assert_false(panel.has_meta(&"egg_move"))
		assert_false(led.has_meta(&"egg_move"))
		assert_true(led.visible)
		var restored := panel.material_override as StandardMaterial3D
		assert_eq(restored.emission, Color.BLUE)
		assert_almost_eq(restored.emission_energy_multiplier, 0.5, 0.001)
		assert_eq(sign.has_meta(&"egg_move"), not still)
		if not still:
			(sign.get_meta(&"egg_move") as Tween).custom_step(0.5)
		assert_almost_eq(sign.rotation.z, 0.0, 0.001)


func test_both_light_options_remove_the_shutter_and_button_flash() -> void:
	var mode: PhotoMode = add_child_autofree(PhotoMode.new())
	mode._flash = ColorRect.new()
	mode._flash.color = Color(1.0, 1.0, 1.0, 0.0)
	mode.add_child(mode._flash)
	mode._panel = Shutter.new()
	mode.add_child(mode._panel)
	for options: int in 4:
		Settings.reduced_motion = (options & 1) != 0
		Settings.reduce_flashing = (options & 2) != 0
		var before := get_tree().get_processed_tweens()
		mode._shutter_flash()
		assert_eq(mode._flash.color.a > 0.1, options == 0)
		assert_eq(mode._panel._capture.modulate.r > 1.0, options == 0)
		var flashes := _issued(before)
		assert_eq(flashes.size(), 2 if options == 0 else 0)
		for tw: Tween in flashes:
			tw.custom_step(0.5)
		assert_almost_eq(mode._flash.color.a, 0.0, 0.001)
		assert_eq(mode._panel._capture.modulate, Color.WHITE)


func test_photo_grain_keeps_the_same_pixel_hash_and_holds_the_first_pattern() -> void:
	assert_true(ProjectSettings.has_setting("shader_globals/calm_light"))
	assert_string_contains(Grade.code, "global uniform float calm_light")
	assert_string_contains(Grade.code, "calm_light > 0.5 ? 0.0 : floor(TIME * 24.0)")
	assert_string_contains(Grade.code, "hash(floor(uv / SCREEN_PIXEL_SIZE) + grain_frame * 17.0)")
	assert_string_contains(Grade.code, "n * grain *")
