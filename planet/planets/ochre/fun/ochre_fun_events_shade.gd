extends "res://planet/planets/ochre/fun/ochre_fun_events_base.gd"
## The second sun comes clear of the haze and everybody has two shadows. Lumi's second one is new at
## this: it is late, it waves, it goes for a walk, and it hurries back when he leaves without it.

const SHADE: Shader = preload("res://planet/planets/ochre/fun/ochre_fun_events_shade.gdshader")
const GROW_S: float = 3.0
const DARK: float = 0.64
const ROBOTS: int = 4

enum Do { FOLLOW, LATE, WAVE, WANDER, BACK, GO }

var _mine: MeshInstance3D
var _mat: ShaderMaterial
var _pos: Vector3            # its feet
var _do: Do = Do.FOLLOW
var _do_t: float = 0.0
var _goal: Vector3
var _stops: int = 0
var _speed: float = 0.0
var _waved: bool = false
var _others: Array[Dictionary] = []


static func about() -> Dictionary:
	return {"secs": 44.0, "near": Vector2(0.0, 0.5), "clear": 0.0, "day": true, "robots": 0}


func play() -> void:
	_pos = _feet()
	_mine = _shade(1.1)
	_mat = _mine.material_override
	for u: Dictionary in host.bots_near(lumi(), 30.0).slice(0, ROBOTS):
		var s: MeshInstance3D = _shade(1.6)
		(s.material_override as ShaderMaterial).set_shader_parameter("robot", 1.0)
		_others.append({"bot": u["bot"], "node": s})
	sound(_pos, "second_sun", "chime", 0.6, -14.0)


func step(dt: float) -> void:
	_do_t += dt
	var sun: Vector3 = second_sun()
	var show_k: float = ease_io(t / GROW_S) * (1.0 - ease_io((t - 40.0) / GROW_S))
	var feet: Vector3 = _feet()
	var away: float = _pos.distance_to(feet)
	match _do:
		Do.FOLLOW:
			_pos = feet
			if t > 7.0:
				_next(Do.LATE)
		Do.LATE:  # it follows, half a second behind
			_pos = _pos.lerp(feet, 1.0 - exp(-dt * 2.2))
			if _do_t > 5.0 and away < 0.6:
				_next(Do.WAVE)
			elif _do_t > 11.0:
				_next(Do.WANDER)
		Do.WAVE:
			if not _waved:
				_waved = true
				say_new(_lines())
			if away > 3.0:
				_next(Do.BACK)
			elif _do_t > 3.2:
				_next(Do.WANDER)
		Do.WANDER:
			_walk(_goal, 1.7, dt)
			if away > 9.0 or t > 33.0:
				_next(Do.BACK)
				if away > 9.0:
					sound(_pos, "shade_trot", "", 1.0, -10.0)
			elif _pos.distance_to(_goal) < 0.25 and _do_t > 2.6:
				_next(Do.WANDER)
		Do.BACK:
			_walk(feet, maxf(5.5, away * 1.6), dt)
			if away < 0.35:
				_next(Do.GO if t > 30.0 or _stops > 4 else Do.LATE)
		Do.GO:
			_pos = feet
	var pace: float = clampf(_speed / 3.0, 0.0, 1.0) if _do in [Do.WANDER, Do.BACK] else 0.0
	_mat.set_shader_parameter("bob", sin(t * 11.0) * pace)
	_mat.set_shader_parameter("arm", _arm())
	_mat.set_shader_parameter("dark", DARK * show_k)
	lay(_mine, _pos, sun, 1.0, show_k)
	for o: Dictionary in _others:
		var s: MeshInstance3D = o["node"]
		s.visible = is_instance_valid(o["bot"])
		if s.visible:
			(s.material_override as ShaderMaterial).set_shader_parameter("dark", DARK * 0.8 * show_k)
			lay(s, host.all.land.terrain.ground((o["bot"] as Node3D).global_position.normalized()), sun, 1.2, show_k)
	if t > 43.5:
		finish()


func _arm() -> float:
	if _do == Do.WAVE:
		return ease_io(minf(_do_t / 0.5, (3.2 - _do_t) / 0.5)) * (0.85 + 0.15 * sin(_do_t * 9.0))
	# On its walk it stops and scratches its head.
	if _do == Do.WANDER and _pos.distance_to(_goal) < 0.3:
		return 0.62 + 0.05 * sin(t * 12.0)
	return 0.0


func _next(what: Do) -> void:
	_do = what
	_do_t = 0.0
	if what == Do.WANDER:
		_stops += 1
		var a: float = TAU * OchreFunPart.pick01(_stops + turn * 7, 31)
		var side: Vector3 = up().cross(Vector3.RIGHT).normalized().rotated(up(), a)
		_goal = _on_sand(_feet() + side * (2.6 + 0.5 * _stops))


func _walk(to: Vector3, pace: float, dt: float) -> void:
	var left: float = _pos.distance_to(to)
	_speed = move_toward(_speed, minf(pace, left * 3.0), dt * 14.0)
	_pos = _on_sand(_pos.move_toward(to, _speed * dt))


func _on_sand(p: Vector3) -> Vector3:
	return host.all.land.mesh_ground(p.normalized())


func _feet() -> Vector3:
	return _ground_at(lumi())


## Under a base's floor the land lies lower than what Lumi stands on.
func _ground_at(p: Vector3) -> Vector3:
	var g: Vector3 = _on_sand(p)
	var patch: Variant = host.patch_ground(p.normalized())
	return patch if patch is Vector3 and (patch as Vector3).length() > g.length() else g


## Towards the smaller sun.
func second_sun() -> Vector3:
	var sky: SkyDirector = host.all.world.get("sky_director") as SkyDirector
	if sky == null or sky.companion == null:
		return (up() + at.basis.x).normalized()
	return sky.companion.global_basis.z.normalized()


func _shade(wide: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(1.5 * wide, 1.0)
	q.center_offset = Vector3(0, 0, 0.5)
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = SHADE
	m.set_shader_parameter("dark", 0.0)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	return mi


## Lays a shadow on the ground from `feet`, away from the sun, as long as the sun is low.
func lay(mi: MeshInstance3D, feet: Vector3, sun: Vector3, tall: float, grown: float) -> void:
	var n: Vector3 = feet.normalized()
	var high: float = clampf(sun.dot(n), 0.2, 0.95)
	var long: float = clampf(tall * 1.45 * sqrt(1.0 - high * high) / high, 1.75, 3.4) * lerpf(0.4, 1.0, grown)
	var way: Vector3 = (-sun).slide(n).normalized()
	var end: Vector3 = host.all.land.mesh_ground((feet + way * long).normalized())
	if end.length() < feet.length() - 0.5:
		end = feet + way * long
	var z: Vector3 = end - feet
	var x: Vector3 = n.cross(z).normalized()
	mi.global_transform = Transform3D(Basis(x, z.cross(x).normalized(), z), feet + n * 0.06)


func _lines() -> Array[Array]:
	return [
		[{"juno": tr("Lumi. Your other shadow is waving at you.")}, {"lumi": tr("Do I wave back?")}],
		[{"juno": tr("Two suns, two shadows. One of them is always late.")}],
		[{"lumi": tr("The second one has better manners than me.")}],
	]
