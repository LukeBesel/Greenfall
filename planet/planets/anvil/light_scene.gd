extends Node
## The last scene of the home light (home_light.gd): dusk over the casting yard. The five rings warm
## up from the lowest to the highest, each in the colour of its metal, the lamp takes all five and
## turns white, and from far out over the red ground one light stands. Then it stays lit.
## About half a minute; Cine gives it the bars, the pause and the skip. Skipped, the light is lit all
## the same. Nothing here is of the finish moment at 100% (finish_scene.gd): no furnace, no last pour.

const Words := preload("res://planet/planets/anvil/light_words.gd")
const Home := preload("res://planet/planets/anvil/home_light.gd")
const Rings := preload("res://planet/planets/anvil/cast_ring_props.gd")
const LENS := Home.MAST + Vector3.UP * (Rings.LAMP_Y + Home.LENS_M)
const MARGIN_M := 1.8
const FADE_S: float = 0.7

var film: Cine
var _home: Node3D               # home_light.gd
var _yard: Transform3D
var _view: Tween
var _path: PackedVector3Array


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
	var dusk: float = float(home.get("cfg")["film"]["dusk"])
	if sky != null:
		film.cam.tree_exiting.connect(_restore_sky.bind(sky, sky.frozen, sky.film_sun, sky.night_dark), CONNECT_ONE_SHOT)
		sky.time_of_day = dusk
		sky.spin = sky.phase_for(dusk, _yard.origin)
		sky.frozen = true
		sky.film_sun = _dusk_offset(sky, _yard.basis.y)
		sky.night_dark = maxf(0.32, sky.night_dark)
	var sites := OrbitSites.of(world)
	var base: Node3D = sites.sm.prefab(Home.SITE) if sites and sites.sm else null
	var terrain: SphereTerrain = (home.get("trail") as Node).get("ctx")["terrain"]
	_path = _pullback(_yard, terrain, _obstacles(base, _yard))
	home.call("light_up", 0.0)
	await _shots()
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
	if _path.size() == 2:  # keep the close-up if even the short move has no view
		_move(_path[0], _path[1], _aim(_path[0]), _aim(_path[1]), 48.0, 14.0)
	if await film.hold(1.6):
		return
	film.wren(tr(str(Words.FILM["far"])))
	if await film.hold(6.2):
		return
	film.wren(tr(str(Words.FILM["end"])))
	await film.hold(5.0)


## The film can put the suns below the band of afterglow without advancing the
## campaign clock beyond its usual dusk. Keep some fill on the casting yard.
static func _dusk_offset(sky: SkyDirector, up: Vector3) -> float:
	var local_up := sky.sky_frame.transposed() * up
	var best := 0.0
	var lowest := INF
	for i: int in 17:
		var turn := float(i) * TAU / 64.0
		var sun := SkyDirector.sphere_sun_dir(sky.spin + turn)
		var height := maxf(sun.dot(local_up), sky.companion_dir(sun).dot(local_up))
		if height < lowest:
			lowest = height
			best = turn
		if lowest <= -0.26:  # SkyDirector's blue hour ends at -0.24
			break
	return best


## Cine removes its camera under black, including after a skip. Keep the sky
## still until then so it does not brighten behind WREN's last subtitle.
func _restore_sky(sky: SkyDirector, frozen: bool, sun: float, dark: float) -> void:
	if is_instance_valid(sky):
		sky.film_sun = sun
		sky.night_dark = dark
		sky.frozen = frozen


## Bound visible geometry once, including the pipes batched into Forge and the
## tanks whose collision does not describe every visible surface.
static func _obstacles(root: Node3D, yard: Transform3D) -> Array[AABB]:
	var boxes: Array[AABB] = []
	if not is_instance_valid(root):
		return boxes
	var to_yard := yard.affine_inverse()
	for node: Node in root.find_children("*", "GeometryInstance3D", true, false):
		if not (node is MeshInstance3D or node is MultiMeshInstance3D):
			continue
		var item := node as GeometryInstance3D
		if not item.is_visible_in_tree():
			continue
		var box := to_yard * item.global_transform * item.get_aabb()
		if box.end.y >= 4.0:
			boxes.append(box.grow(MARGIN_M))
	return boxes


## Frame the lamp just above centre, with sky for the beam and the yard below.
static func _aim(eye: Vector3) -> Vector3:
	var ahead := eye.direction_to(LENS)
	var right := ahead.cross(Vector3.UP).normalized()
	var up := right.cross(ahead)
	return LENS - (right * 0.06 + up * 0.07) * eye.distance_to(LENS)


## The four-degree sweep moves the sightline sideways by less than a
## metre per sample. The margin also leaves space for the halo.
static func _clear(yard: Transform3D, terrain: SphereTerrain, boxes: Array[AABB], a: Vector3, b: Vector3) -> bool:
	var target := yard * LENS
	for i: int in 10:
		var eye := a.lerp(b, float(i) / 9.0)
		for box: AABB in boxes:
			if box.intersects_segment(eye, LENS) != null:
				return false
		var at := yard * eye
		var samples := ceili(at.distance_to(target) / 4.0)
		for j: int in samples:
			var point := at.lerp(target, float(j) / samples)
			if point.length() < terrain.ground(point.normalized()).length() + MARGIN_M:
				return false
	return true


## +Z leads back through The Pour. Pull away on the mast's +X side with
## the crane behind the light. Try the next bearing if this save put a hill
## or a building there. Choose both ends before rolling, never steer mid-shot.
static func _pullback(yard: Transform3D, terrain: SphereTerrain, boxes: Array[AABB]) -> PackedVector3Array:
	for rise: float in [0.0, 6.0, 16.0]:
		for angle: float in [12.0, -16.0, -43.0, -72.0, 29.0]:
			var near_dir := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(-angle))
			var far_dir := near_dir.rotated(Vector3.UP, deg_to_rad(-4.0))
			var a := LENS + near_dir * 54.0 + Vector3.UP * (rise - 9.0)
			var b := LENS + far_dir * 104.0 + Vector3.UP * (rise - 6.0)
			if _clear(yard, terrain, boxes, a, b):
				return PackedVector3Array([a, b])
	# A steep rim on all sides: try a shorter move on the outside of the mast.
	var start := LENS + Vector3(12, -4, -3)
	var end := LENS + Vector3(25, 5, -8)
	if _clear(yard, terrain, boxes, start, end):
		return PackedVector3Array([start, end])
	return PackedVector3Array()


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
	_home.call("size_halo", from.distance_to(_yard * LENS))
