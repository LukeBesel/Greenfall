extends GutTest
## Story shots hold their subjects in view under Reduced motion.
## The original moves and the separate Less flashing choice stay independent.

const Hall := preload("res://planet/planets/rime/tales/hall.gd")
const Tracks := preload("res://planet/planets/rime/tales/tracks.gd")
const Lake := preload("res://planet/planets/rime/tales/lake.gd")
const Night := preload("res://planet/planets/rime/tales/long_night.gd")
const EngineNine := preload("res://planet/planets/anvil/engine_nine.gd")
const LightScene := preload("res://planet/planets/anvil/light_scene.gd")
const Shift := preload("res://planet/planets/anvil/night_shift.gd")
const Harbour := preload("res://planet/planets/tidewell/harbour_answer.gd")
const Watch := preload("res://planet/planets/tidewell/wind_watch.gd")
const Lens := preload("res://story/parcels/tidewell_lens.gd")
const Photos := preload("res://planet/planets/ochre/moments/ochre_moment_photos_view.gd")


class Gardens extends "res://planet/planets/anvil/rail_land.gd":
	func mark_frame(_nm: String) -> Transform3D:
		return Transform3D(Basis.IDENTITY, Vector3(0, 1000, -46))


class Yard extends Node3D:
	var orbit: SliceOrbit
	var trail: Node
	var ctx: Dictionary
	var halo_m := 0.0

	func size_halo(distance: float) -> void:
		halo_m = distance


var _motion: bool
var _flashing: bool
var _cam: Camera3D


func before_each() -> void:
	_motion = Settings.reduced_motion
	_flashing = Settings.reduce_flashing
	Settings.reduced_motion = true
	Settings.reduce_flashing = false
	_cam = Camera3D.new()
	add_child_autofree(_cam)


func after_each() -> void:
	Settings.reduced_motion = _motion
	Settings.reduce_flashing = _flashing


func _terrain() -> SphereTerrain:
	var grid := SphereGrid.new()
	grid.radius_m = 1000.0
	var land := SphereTerrain.new(grid)
	land.set_noise(0.0, 0.01, 0.0, 0.02)
	return land


func test_fixed_pose_is_set_at_once_and_a_regular_move_still_runs() -> void:
	var pose := func(k: float) -> void: _cam.position.x = k
	assert_null(Cine.camera_move(_cam, pose, 4.0))
	assert_eq(_cam.position.x, 1.0)
	Settings.reduced_motion = false
	Settings.reduce_flashing = true
	var move := Cine.camera_move(_cam, pose, 4.0)
	assert_eq(_cam.position.x, 0.0)
	assert_not_null(move)
	if move != null:
		move.custom_step(2.0)
		assert_almost_eq(_cam.position.x, 0.5, 0.001)
		move.kill()


func test_letterbox_fades_at_its_final_size() -> void:
	for top: bool in [true, false]:
		var bar := ColorRect.new()
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if top else Control.PRESET_BOTTOM_WIDE)
		add_child_autofree(bar)
		Cine._bring_in(bar, top)
		assert_eq(bar.modulate.a, 0.0)
		assert_eq(bar.offset_bottom if top else bar.offset_top, 70.0 if top else -70.0)


func test_the_four_rime_chapters_hold_the_last_framing() -> void:
	var field := Tracks.Field.new()
	add_child_autofree(field)
	field.yard = Node3D.new()
	field.add_child(field.yard)
	var tracks: Tracks = autofree(Tracks.new())
	tracks._shot(_cam, field, Tracks.INTO[0], Tracks.INTO[1], 9.0, 52.0)
	assert_true(_cam.position.is_equal_approx(Tracks.INTO[0][1]))
	var hall: Hall = autofree(Hall.new())
	hall._ice = field
	hall._shot(_cam, [Vector3(1, 2, 3), Vector3(1, 2, 7)], [Vector3.ZERO, Vector3.UP], 13.0, 58.0)
	assert_true(_cam.position.is_equal_approx(hall._hall_at(Vector3(1, 2, 7))))
	var lake: Lake = autofree(Lake.new())
	lake._ices["big"] = field
	lake._frame(_cam, field.yard, 2)
	assert_true(_cam.position.is_equal_approx(Vector3(-3, 17, -16)))
	Cine.camera_move(_cam, func(k: float) -> void: Night.look_up(_cam, field, k), 19.0)
	assert_eq(_cam.fov, 62.0)


func test_anvil_keeps_the_gardens_window_and_lamp_in_view() -> void:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.position = Vector3.UP * 1000.0
	yard.ctx = {"terrain": _terrain()}
	yard.trail = yard
	var nine: EngineNine = autofree(EngineNine.new())
	nine.land = autofree(Gardens.new())
	nine._frame_gardens(_cam, yard.global_transform)
	assert_true(_cam.position.is_equal_approx(Vector3(0, 1015, 38)))
	var film: Cine = autofree(Cine.new())
	film.cam = _cam
	var shift: Shift = autofree(Shift.new())
	var at := yard.position
	var eye := at + Vector3(0, 8, 20)
	shift._shot(film, eye * 0.99, eye, at, at, 11.0, 6.0)
	assert_true(_cam.position.is_equal_approx(eye))
	assert_false(_cam.has_meta("move"))
	var light: LightScene = autofree(LightScene.new())
	light.film = film
	light._home = yard
	light._yard = yard.global_transform
	var lamp: Vector3 = LightScene.LENS
	light._move(lamp + Vector3.RIGHT * 50.0, lamp + Vector3.RIGHT * 90.0, lamp, lamp, 48.0, 14.0)
	assert_null(light._view)
	assert_almost_eq(yard.halo_m, 90.0, 0.01)


func test_the_mine_and_late_works_stay_still_as_the_shot_advances() -> void:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.position = Vector3.UP * 1000.0
	var land := _terrain()
	var lamps: OchreLampSwitch = autofree(OchreLampSwitch.new())
	lamps.line = autofree(OchreLampLine.new())
	lamps.line.land = autofree(OchreHinter.new())
	lamps.line.land.terrain = land
	var mid := Vector3(0.25, 1.0, 0).normalized()
	lamps._frame_mine(_cam, Vector3.UP, mid, 0.0)
	var first := _cam.global_transform
	lamps._frame_mine(_cam, Vector3.UP, mid, 1.0)
	assert_true(_cam.global_transform.is_equal_approx(first))
	assert_almost_eq(first.origin.length(), land.R + OchreLampSwitch.HIGH_M, 0.01)
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.globe = autofree(OrbitPlanet.new())
	yard.orbit.globe.terrain = land
	var works: LateWorks = autofree(LateWorks.new())
	works.world = yard
	var shot := [Vector3(5, 10, 22), Vector3(0, 3, 0), 7.0]
	works._aim(_cam, yard, shot, 0.0)
	first = _cam.global_transform
	works._aim(_cam, yard, shot, 1.0)
	assert_true(_cam.global_transform.is_equal_approx(first))
	Settings.reduced_motion = false
	works._aim(_cam, yard, shot, 1.0)
	assert_false(_cam.global_transform.is_equal_approx(first))


func test_the_harbour_camera_stays_put_and_the_photo_fades_in_place() -> void:
	var harbour: Harbour = autofree(Harbour.new())
	var tween_count := get_tree().get_processed_tweens().size()
	harbour._frame(_cam, Vector3.UP * 1000.0, Vector3.UP, Vector3.FORWARD)
	assert_eq(get_tree().get_processed_tweens().size(), tween_count)
	var photo: Photos = autofree(Photos.new())
	photo.rect = ColorRect.new()
	add_child_autofree(photo.rect)
	photo.words = Label.new()
	photo.rect.add_child(photo.words)
	photo._mat = ShaderMaterial.new()
	photo._mat.shader = Photos.SHADER
	photo._slide(1.0)
	var start := photo.words.position
	assert_eq(photo.words.modulate.a, 0.0)
	photo._slide(0.0)
	assert_eq(photo.words.modulate.a, 1.0)
	assert_eq(photo.words.position, start)
	Settings.reduced_motion = false
	photo._slide(1.0)
	assert_gt(photo.words.position.y, start.y)


func test_the_window_and_rescue_lights_are_steady_under_either_setting() -> void:
	var watch: Watch = autofree(Watch.new())
	var lost := Watch.Lost.new()
	var pane: MeshInstance3D = autofree(MeshInstance3D.new())
	var glass := StandardMaterial3D.new()
	pane.material_override = glass
	for motion: bool in [true, false]:
		Settings.reduced_motion = motion
		Settings.reduce_flashing = not motion
		lost.age = 10.0
		var beacon := watch._glimmer(lost)
		var lamp := watch._answer(lost)
		assert_gt(lamp, 0.0)
		lost.age = 11.0
		assert_eq(watch._glimmer(lost), beacon)
		assert_eq(watch._answer(lost), lamp)
		lost.glow = 1.0
		lost.lit_s = 0.0
		lamp = watch._answer(lost)
		lost.lit_s = 0.55
		assert_eq(watch._answer(lost), lamp)
		lost.glow = 0.0
		Shift._far_glow(0.0, pane)
		assert_eq(glass.albedo_color.a, 1.0)
	Settings.reduce_flashing = false
	Shift._far_glow(0.0, pane)
	assert_eq(glass.albedo_color.a, 0.0)
	lost.glow = 1.0
	var peak := watch._answer(lost)
	lost.lit_s = 0.0
	assert_lt(watch._answer(lost), peak)


func test_lighthouse_glass_fits_from_the_pad_to_the_upper_rings() -> void:
	var x := Transform3D(Basis(Vector3.RIGHT, 1.1), Vector3(12, 416, 893))
	var tweens := get_tree().get_processed_tweens().size()
	Lens._fit_view(_cam, x)
	assert_eq(get_tree().get_processed_tweens().size(), tweens)
	var low := Vector3(-0.4, 1.4, 4.0)
	# Pan Light is 16 m tall. Its turning part is 1.2 m below the top.
	for side: float in [0.0, PI]:
		var high := Vector3.UP * 14.8 + Basis(Vector3.UP, 0.55 + side) * Lens.RING_AT
		for step: int in 11:
			var t := step / 10.0
			_inside(x * (low.lerp(high, t) + Vector3.BACK * sin(t * PI) * 2.2), 1.0)


func test_the_cradle_and_each_distant_world_fit_the_same_view() -> void:
	var stage: SpaceStage = autofree(SpaceStage.new())
	stage.cam = _cam
	var space: Node3D = autofree(Node3D.new())
	stage._sets["space"] = space
	var planets := SystemProps.add_planets(stage, Vector3.ZERO)
	CradleAnswers._wide_view(stage)
	assert_false(planets.is_empty())
	for planet: MeshInstance3D in planets:
		_inside(planet.position, planet.scale.x)
	_inside(Vector3(0, 2, 0), 10.0)
	_inside(Vector3(-26, 2, 0), 0.0)
	_inside(Vector3(26, 2, 0), 0.0)


func _inside(at: Vector3, radius: float) -> void:
	var p := _cam.to_local(at)
	var half_height := (-p.z - radius) * tan(deg_to_rad(_cam.fov) * 0.5)
	assert_lt(absf(p.x) + radius, half_height * 4.0 / 3.0)
	assert_lt(absf(p.y) + radius, half_height * 0.75)  # allow for the letterbox
