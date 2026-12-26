extends GutTest
## Start each real scene at speed. Only the planet's scenery, chapter gates and the
## wait for the set to be built are left out. Keep the actual input handover and motor.

const Bell := preload("res://planet/planets/tidewell/lost_bell.gd")
const Wind := preload("res://planet/planets/tidewell/wind_watch.gd")
const Hall := preload("res://planet/planets/rime/tales/hall.gd")
const Lake := preload("res://planet/planets/rime/tales/lake.gd")
const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const Tracks := preload("res://planet/planets/rime/tales/tracks.gd")
const EngineNine := preload("res://planet/planets/anvil/engine_nine.gd")
const Shift := preload("res://planet/planets/anvil/night_shift.gd")
const Lamp := preload("res://planet/planets/anvil/light_scene.gd")

const TRAVEL: Array[String] = ["foot boost", "sled cruise", "sled boost"]


class FilmHeldStick extends PlayerInput:
	func get_world_move(_yaw: float) -> Vector3:
		return Vector3.RIGHT if enabled else Vector3.ZERO


class FilmRider extends CharacterBody3D:
	var input := FilmHeldStick.new()
	var sphere_motor := SphereMotor.new(SphereSurface.new(600.0))
	var cine_hold := false

	func approach(travel: String) -> void:
		var shape := CollisionShape3D.new()
		shape.shape = SphereShape3D.new()
		add_child(shape)
		var m := sphere_motor
		m.use_ray = false
		m.flat_slide = true
		if travel != "foot boost":
			var k := HoverSled.tune(HoverSled.TIERS.size())
			m.speed_mult = float(k["speed_mult"])
			m.boost_mult = float(k["boost_mult"])
			m.accel = float(k["accel"])
			m.decel = float(k["decel"])
			m.turn_rate = float(k["turn"])
			m.ride_height += HoverSled.RIDE_LIFT
		m.place(self, Vector3.UP * 600.0, Vector3.RIGHT)
		m.boost_t = 0.0 if travel == "sled cruise" else 1.0
		m.hv = Vector3.RIGHT * m.speed * m.speed_mult * lerpf(1.0, m.boost_mult, m.boost_t)
		velocity = m.hv

	func advance() -> void:
		sphere_motor.step(self, input.get_world_move(0.0), 1.0 / Engine.physics_ticks_per_second, input.enabled and not cine_hold)


class FilmCam extends Camera3D:
	var input_enabled := true
	var yaw := 0.0
	var pitch := 0.0
	var distance := 6.0


class FilmVoice extends RefCounted:
	signal line_started(line: String, stage: int)


class FilmWorld extends Node3D:
	var patch := FilmRider.new()
	var cam := FilmCam.new()
	var hud := CanvasLayer.new()
	var wren := FilmVoice.new()

	func _ready() -> void:
		add_child(patch)
		add_child(cam)
		cam.current = true
		add_child(hud)

	func stage_free(_guest: Node, _delay: float) -> bool:
		return true


class FilmLighthouse extends Node3D:
	var sky: Node

	func light() -> Dictionary:
		return {"lit": true}

	func world() -> Node:
		return get_parent()

	func lumi() -> Node:
		return get_parent().get("patch")


class FilmYard extends Node3D:
	var yard: Node3D
	var trail: Node
	var world: Node


class FilmMast extends SignalTower:
	func _ready() -> void:
		pass


class FilmHarbour extends "res://planet/planets/tidewell/harbour_answer.gd":
	func open() -> bool:
		return true


class FilmLastNight extends "res://planet/planets/rime/tales/long_night.gd":
	func _by_the_house() -> bool:
		return true


class FilmSeed extends FirstSeed:
	func _slot(_line: Array) -> float:
		return 0.001


class FilmWend extends "res://story/finish/verdance_finish.gd":
	func _ready() -> void:
		pass


class FilmSpring extends "res://story/finish/ochre_finish.gd":
	func _make_beds() -> void:
		pass


class FilmCoast extends "res://planet/planets/tidewell/finish_film.gd":
	func _ready() -> void:
		_d = data()


class FilmAurora extends "res://planet/planets/rime/rime_finish.gd":
	func _ready() -> void:
		pass

	func _place() -> void:
		pass

	func _build_all() -> void:
		pass

	func _open_set() -> void:
		pass


class FilmAnvilShow extends "res://planet/planets/anvil/finish_show.gd":
	func _ready() -> void:
		pass


func _approach(travel: String) -> FilmWorld:
	var w := FilmWorld.new()
	add_child(w)
	w.patch.approach(travel)
	assert_gt(w.patch.sphere_motor.hv.length(), 12.0, travel)
	return w


## Don't advance the scenery. Run 120 motor ticks with right held.
## His height is free to settle from the boost, his place on the globe must stay put.
func _held(w: FilmWorld, label: String) -> void:
	var lumi := w.patch
	assert_false(lumi.input.enabled, label)
	assert_false(w.cam.input_enabled, label)
	assert_eq(lumi.sphere_motor.hv, Vector3.ZERO, label + " stopped on the first frame")
	var most := 0.0
	var farthest := 0.0
	for tick: int in 120:
		lumi.advance()
		most = maxf(most, lumi.sphere_motor.hv.length())
		most = maxf(most, lumi.velocity.slide(Vector3.UP).length())
		farthest = maxf(farthest, lumi.global_position.slide(Vector3.UP).length())
	assert_eq(most, 0.0, label + " no speed while the film has the keys")
	assert_lt(farthest, 0.001, label + " still over his mark")


func _back(w: FilmWorld, label: String) -> void:
	assert_true(w.patch.input.enabled, label + " controls")
	assert_true(w.cam.input_enabled, label + " view")
	assert_false(w.patch.cine_hold, label + " free to boost")
	w.patch.advance()
	assert_gt(w.patch.sphere_motor.hv.length(), 0.0, label + " can start again")
	w.free()


func _start(w: FilmWorld, where: String) -> Node:
	var scene: Node
	var start := "_run"
	match where:
		"Wend":
			scene = FilmWend.new()
		"Spring":
			scene = FilmSpring.new()
		"Coast":
			scene = FilmCoast.new()
		"Aurora":
			scene = FilmAurora.new()
			start = "_begin"
		"Garden":
			scene = FilmAnvilShow.new()
		"Harbour":
			var harbour := FilmHarbour.new()
			var mast := FilmMast.new()
			w.add_child(mast)
			mast.position = w.patch.position
			harbour._tower = mast
			scene = harbour
			start = "answer"
		"Wind":
			var wind := Wind.new()
			var tower := FilmLighthouse.new()
			w.add_child(tower)
			wind.run = tower
			scene = wind
			start = "play"
		"Hall":
			scene = Hall.new()
			start = "_feast"
		"Lake":
			var lake := Lake.new()
			var ice := Ice.new()
			w.add_child(ice)
			lake._ices["big"] = ice
			lake._nodes["big"] = {"bench": ice}
			scene = lake
			start = "_voice"
		"Tracks":
			var tracks := Tracks.new()
			var field := Tracks.Field.new()
			w.add_child(field)
			tracks._yards[Tracks.END] = {"field": field}
			scene = tracks
			start = "_look_inside"
		"Glasshouse":
			var night := FilmLastNight.new()
			var last := Ice.new()
			w.add_child(last)
			night._ices["last"] = last
			night.boards.append({"ice": "last"})
			scene = night
			start = "_farewell"
		"Engine Nine":
			var train := EngineNine.new()
			train.trail = w
			scene = train
			start = "_evening"
		"Night Shift":
			scene = Shift.new()
			start = "_evening"
		"Home Light":
			var home := FilmYard.new()
			w.add_child(home)
			home.yard = home
			home.trail = home
			home.world = w
			var lamp := Lamp.new()
			w.add_child(lamp)
			lamp.play(home)
			return lamp
	if "world" in scene:
		scene.set("world", w)
	w.add_child(scene)
	scene.set_process(false)
	scene.set_physics_process(false)
	scene.call(start)
	return scene


## The full shot sequences and skip controls are covered by the respective film
## suites. Exercise the same Cine handback here and the exit-tree path if he leaves.
func _check_cine(where: String) -> void:
	for travel: String in TRAVEL:
		var label := where + " / " + travel
		var w := _approach(travel)
		var scene := _start(w, where)
		if where == "Glasshouse":  # the lenses have a 1.8 s wait before the film
			var until := Time.get_ticks_msec() + 5000
			while w.patch.input.enabled and Time.get_ticks_msec() < until:
				await get_tree().process_frame
		var cine: Cine
		for child: Node in scene.get_children():
			if child is Cine:
				cine = child
		assert_not_null(cine, label + " started")
		if cine != null:
			assert_true(cine.running, label)
			_held(w, label)
			if travel != "sled boost":
				cine._restore()
				assert_true(w.patch.input.enabled, label + " restored before leaving")
		scene.free()
		_back(w, label)


func test_restoration_films() -> void:
	for place: String in ["Wend", "Spring", "Coast", "Aurora", "Garden"]:
		await _check_cine(place)


func test_tidewell() -> void:
	await _check_cine("Harbour")
	await _check_cine("Wind")
	for travel: String in TRAVEL:
		var w := _approach(travel)
		var frame := Node3D.new()
		w.add_child(frame)
		var look: Node = Bell.open(w, frame)
		_held(w, "Marigold / " + travel)
		look.call("_end")
		_back(w, "Marigold / " + travel)


func test_the_bell_is_a_cut_there_and_back_with_reduced_motion() -> void:
	var before := Settings.reduced_motion
	for calm: bool in [true, false]:
		Settings.reduced_motion = calm
		var w := _approach("foot boost")
		var frame := Node3D.new()
		w.add_child(frame)
		frame.global_position = w.cam.global_position + Vector3(12, 0, 0)
		var look: Node = Bell.open(w, frame)
		var lens: Camera3D = look.get("_cam")
		look.set_process(false)
		look.call("_process", 0.016)
		var there := frame.to_global(Bell.FROM)
		assert_eq(lens.global_position.distance_to(there) < 0.001, calm, "at the bell in the first picture: %s" % calm)
		look.set("_home", true)
		look.call("_process", 0.016)
		assert_eq(bool(look.get("_done")), true, "and back in one")
		if not look.is_queued_for_deletion():
			look.call("_end")
	Settings.reduced_motion = before


func test_rime() -> void:
	for place: String in ["Tracks", "Lake", "Hall", "Glasshouse"]:
		await _check_cine(place)


func test_anvil() -> void:
	for place: String in ["Engine Nine", "Night Shift", "Home Light"]:
		await _check_cine(place)


func test_verdance_seed_gives_back_the_keys_for_planting() -> void:
	for travel: String in TRAVEL:
		var w := _approach(travel)
		var seed := FilmSeed.new()
		seed.world = w
		w.add_child(seed)
		seed.set_process(false)
		seed._cinematic()
		_held(w, "Seed / " + travel)
		var until := Time.get_ticks_msec() + 3000
		while not w.patch.input.enabled and Time.get_ticks_msec() < until:
			await get_tree().process_frame
		_back(w, "Seed / " + travel)
