extends Node
## The last scene of the home light (home_light.gd): dusk over the casting yard. The five rings warm
## up from the lowest to the highest, each in the colour of its metal, the lamp takes all five and
## turns white, and from far out over the red ground one light stands. Then it stays lit.
## About half a minute; Cine gives it the bars, the pause and the skip. Skipped, the light is lit all
## the same. Nothing here is of the finish moment at 100% (finish_scene.gd): no furnace, no last pour.

const Words := preload("res://planet/planets/anvil/light_words.gd")
const FADE_S: float = 0.7

var film: Cine
var _home: Node3D               # home_light.gd
var _yard: Transform3D
var _view: Tween


func play(home: Node3D) -> void:
	_home = home
	_yard = (home.get("yard") as Node3D).global_transform
	var world: Node = (home.get("trail") as Node).get("world")
	film = Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	StoryScene.stand_still(world)
	film.cam.far = 7000.0
	film.fade_to(1.0, FADE_S)
	await film.hold(FADE_S + 0.1)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var frozen: bool = sky.frozen if sky != null else false
	var dusk: float = float(home.get("cfg")["film"]["dusk"])
	if sky != null:
		sky.time_of_day = dusk
		sky.spin = sky.phase_for(dusk, _yard.origin)
		sky.frozen = true
	home.call("light_up", 0.0)
	await _shots()
	if sky != null:
		sky.frozen = frozen
	home.call("light_up", 1.0)
	await film.end()


func _shots() -> void:
	var step: float = float(_home.get("cfg")["film"]["ring_s"])
	# 1. From the foot of the mast: ring after ring.
	_move(Vector3(9.5, 1.5, 9.5), Vector3(8.2, 4.6, 11.0), Vector3(17.0, 5.2, 0.0), Vector3(17.0, 9.6, 0.0), 58.0, step * 5.0 + 3.5)
	film.fade_to(0.0, 1.2)
	if await film.hold(2.0):
		return
	for i: int in 5:
		_home.call("glow_ring", 4 - i, 1.0, step * 0.95)  # the widest hangs lowest
		Audio.film_cue("an_light_ring_%d" % (i + 1), 1.0, 0.0)
		if i == 2:
			film.wren(tr(str(Words.FILM["rings"])))
		if await film.hold(step):
			return
	# 2. Close under the lamp: it takes the rings' colours, then they are one.
	_move(Vector3(11.2, 13.0, 6.6), Vector3(10.4, 13.9, 7.4), Vector3(17.0, 15.4, 0.0), Vector3(17.0, 16.2, 0.0), 52.0, 9.0)
	var lamp: Tween = create_tween()
	lamp.tween_method(func(k: float) -> void: _home.call("set_lamp", k * 0.55, 0.0), 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE)
	lamp.tween_method(func(k: float) -> void: _home.call("set_lamp", lerpf(0.55, 1.0, k), k), 0.0, 1.0, 3.6).set_trans(Tween.TRANS_SINE)
	if await film.hold(2.8):
		lamp.kill()
		return
	Audio.film_cue("an_light_lamp_wake", 1.0, 0.0)
	film.wren(tr(str(Words.FILM["white"])))
	if await film.hold(5.4):
		lamp.kill()
		return
	# 3. Far out over the red ground.
	_move(Vector3(-22.0, 8.0, 46.0), Vector3(-52.0, 17.0, 84.0), Vector3(12.0, 13.0, 0.0), Vector3(12.0, 20.0, 0.0), 52.0, 14.0)
	if await film.hold(1.6):
		return
	film.wren(tr(str(Words.FILM["far"])))
	if await film.hold(6.2):
		return
	film.wren(tr(str(Words.FILM["end"])))
	await film.hold(5.0)


## The camera from a to b while it looks from p to q, in the yard's frame, slowly in and out.
func _move(a: Vector3, b: Vector3, p: Vector3, q: Vector3, fov: float, s: float) -> void:
	if _view != null:
		_view.kill()
	film.cam.fov = fov
	_view = film.cam.create_tween()
	_view.tween_method(_look.bind(a, b, p, q), 0.0, 1.0, s).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_look(0.0, a, b, p, q)


func _look(k: float, a: Vector3, b: Vector3, p: Vector3, q: Vector3) -> void:
	if not is_instance_valid(film) or film.cam == null:
		return
	var from: Vector3 = _yard * a.lerp(b, k)
	var terrain: SphereTerrain = (_home.get("trail") as Node).get("ctx")["terrain"]
	var ground: Vector3 = terrain.ground(from.normalized())
	if from.length() < ground.length() + 1.2:  # never in a hill
		from = ground + ground.normalized() * 1.2
	film.cam.look_at_from_position(from, _yard * p.lerp(q, k), from.normalized())
	_home.call("size_halo", from.distance_to(_yard * Vector3(17.0, 15.0, 0.0)))
