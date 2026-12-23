extends "res://planet/planets/ochre/fun/ochre_fun_events_base.gd"
## A sheet of plastic with two suns painted on it comes sailing over, looks Lumi up and down, and lies
## down in front of him. He can help it up again. Then it circles over him once and goes on.

const CLOTH: Shader = preload("res://planet/planets/ochre/fun/ochre_fun_events_kite.gdshader")
const SIZE := Vector2(2.7, 2.1)
const COME_S: float = 10.0
const LIE_S: float = 20.0
const UP_S: float = 13.0

var _sheet: MeshInstance3D
var _tail: MeshInstance3D
var _mats: Array[ShaderMaterial] = []
var _pos: Vector3
var _way: Vector3 = Vector3.FORWARD
var _roll: float = 0.0
var _air: float = 1.0
var _up_t: float = -1.0
var _from: Vector3
var _shade: MeshInstance3D


static func about() -> Dictionary:
	return {"secs": 48.0, "near": Vector2(3.8, 7.0), "clear": 1.5, "day": true, "robots": 0}


func play() -> void:
	_from = at.origin + up() * 17.0 + at.basis.x * (34.0 if turn % 2 == 0 else -34.0) - at.basis.z * 30.0
	_pos = _from
	_sheet = _cloth(SIZE, Vector2i(14, 11), 0)
	_tail = _cloth(Vector2(0.24, 3.6), Vector2i(1, 26), 1)
	# Its shadow comes first.
	_shade = MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = Vector2(3.0, 2.4)
	_shade.mesh = q
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.colors = PackedColorArray([Color(0.13, 0.07, 0.1, 0.42), Color(0.13, 0.07, 0.1, 0.0)])
	m.albedo_texture = g
	_shade.material_override = m
	_shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shade.top_level = true
	add_child(_shade)
	sound(_pos, "kite_flap", "whoosh", 0.6, -14.0)


func step(dt: float) -> void:
	var before: Vector3 = _pos
	if _up_t >= 0.0:
		_up_t += dt
		_pos = _leave(_up_t)
		_air = move_toward(_air, 1.0, dt * 1.6)
		if _up_t > UP_S:
			finish()
	elif t < COME_S:
		_pos = _come(t / COME_S)
		_air = 1.0 - ease_io((t - COME_S + 1.3) / 1.3)
	else:
		_pos = at.origin + up() * 0.04
		_air = 0.0
		if once("down", COME_S):
			sound(_pos, "kite_land", "whoosh", 0.5, -14.0)
			offer(at, tr("%s   Help it up"), _help, 3.2)
		if once("line", COME_S + 1.5):
			say_new(_lines())
		if t > COME_S + LIE_S:
			no_use()
			_up_t = 0.0
			sound(_pos, "kite_flap", "whoosh", 0.7, -14.0)
	_draw(before, dt)


## Down in a slow curl, over Lumi's head on the way.
func _come(k: float) -> Vector3:
	var h: float = 17.0 * pow(1.0 - k, 1.6)
	var r: float = 9.0 * (1.0 - k)
	var a: float = k * TAU * 1.15
	var round_it: Vector3 = (at.basis.x * cos(a) + at.basis.z * sin(a)) * r * smoothstep(0.0, 0.25, k)
	return _from.lerp(at.origin, ease_io(minf(k * 1.45, 1.0))) * 1.0 + round_it + up() * (h * smoothstep(0.35, 0.7, k) + 0.04 + 0.5 * sin(k * 21.0) * (1.0 - k))


## Up, once round over Lumi when he helped, and away with the wind.
func _leave(s: float) -> Vector3:
	var k: float = clampf(s / UP_S, 0.0, 1.0)
	var away: Vector3 = (at.basis.x * (-1.0 if turn % 2 == 0 else 1.0) - at.basis.z * 0.6).normalized()
	var top: float = 5.0 * ease_io(s / 3.0) + 26.0 * pow(maxf(0.0, k - 0.45) / 0.55, 1.5)
	var c: Vector3 = at.origin
	var r: float = 3.6 * ease_io(s / 2.5)
	if joined:
		c = at.origin.lerp(lumi(), ease_io(s / 3.0) * (1.0 - ease_io((s - 7.0) / 3.0)))
	var a: float = s * 0.95
	return c + (at.basis.x * sin(a) + at.basis.z * (1.0 - cos(a))) * r * (1.0 - ease_io((k - 0.55) / 0.3)) + up() * (top + 0.04) + away * 60.0 * pow(maxf(0.0, k - 0.5) / 0.5, 1.8)


func _draw(before: Vector3, dt: float) -> void:
	var n: Vector3 = _pos.normalized()
	var move: Vector3 = _pos - before
	if move.length() > 0.004:
		_way = SphereMath.slerp_safe(_way, move.slide(n).normalized(), 1.0 - exp(-dt * 3.0)) if t > 0.1 else move.slide(n).normalized()
	_way = _way.slide(n).normalized()
	_roll = 0.35 * sin(t * 1.3) * _air
	var pitch: float = (0.55 + 0.12 * sin(t * 1.9)) * _air
	var x: Vector3 = n.cross(_way).normalized()
	var b: Basis = Basis(x, n, x.cross(n)) * Basis(Vector3.BACK, _roll) * Basis(Vector3.RIGHT, pitch)
	if _air < 0.5:
		b = b.orthonormalized()
	_sheet.global_transform = Transform3D(b, _pos)
	# The tail hangs from the trailing edge, a little lower than the sheet.
	var back: Vector3 = b * Vector3(0, 0, SIZE.y * 0.5)
	var hang: Vector3 = (back.normalized() - n * 0.55 * _air).normalized()
	var tx: Vector3 = n.cross(hang).normalized()
	_tail.global_transform = Transform3D(Basis(tx, hang.cross(tx), hang), _pos + back + hang * 1.8)
	for m: ShaderMaterial in _mats:
		m.set_shader_parameter("air", _air)
		m.set_shader_parameter("breath", 0.5 + 0.5 * sin(t * 1.6))
	var g: Vector3 = host.all.land.mesh_ground(n)
	var high: float = _pos.distance_to(g)
	_shade.visible = high > 0.3 and high < 22.0
	_shade.global_transform = Transform3D(Basis(x, n, x.cross(n)), g + n * 0.07)
	_shade.transparency = clampf(high / 22.0, 0.0, 1.0)


func _help() -> void:
	no_use()
	join()
	_up_t = 0.0
	sound(_pos, "kite_flap", "whoosh", 0.8, -10.0)
	say_new(_lines_up())


func _cloth(size: Vector2, cuts: Vector2i, part: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	q.subdivide_width = cuts.x - 1
	q.subdivide_depth = cuts.y - 1
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = CLOTH
	m.set_shader_parameter("part", part)
	mi.material_override = m
	mi.top_level = true
	mi.extra_cull_margin = 1.0
	add_child(mi)
	_mats.append(m)
	return mi


func _lines() -> Array[Array]:
	return [
		[{"juno": tr("Somebody painted both suns on it.")}, {"lumi": tr("It wants to go back up.")}],
		[{"lumi": tr("You again.")}],
	]


func _lines_up() -> Array[Array]:
	return [
		[{"juno": tr("Look at it go.")}],
		[{"lumi": tr("Say hello up there.")}],
	]
