extends "res://planet/planets/ochre/fun/ochre_fun_events_base.gd"
## Somewhere a sun mirror has come loose on its post, and the patch of sunlight it throws finds Lumi.
## It keeps just out of reach, as cats' toys do; stand still and it comes over and lies on him.

const GLOW: Shader = preload("res://planet/planets/ochre/fun/ochre_fun_events_light.gdshader")
const SHY_M: float = 2.6      # nearer than this it slips away
const KEEP_M: float = 4.4
const REST_S: float = 2.6     # Lumi has to stand still this long
const LEAVE_AT_S: float = 38.0

var _patch: MeshInstance3D
var _shaft: MeshInstance3D
var _lamp: SpotLight3D
var _pos: Vector3
var _vel: Vector3 = Vector3.ZERO
var _angle: float = 0.0       # where round Lumi it waits
var _still: float = 0.0
var _last: Vector3
var _on_him: float = 0.0
var _slips: int = 0
var _from: Vector3
var _leave: float = -1.0


static func about() -> Dictionary:
	return {"secs": 48.0, "near": Vector2(4.0, 8.0), "clear": 0.0, "day": true, "robots": 0}


func play() -> void:
	_from = _sand(at * Vector3(-7.0, 0.0, -38.0))
	_pos = _from
	_last = lumi()
	_patch = _glow(0)
	var q := PlaneMesh.new()
	q.size = Vector2(3.0, 3.0)
	_patch.mesh = q
	_shaft = _glow(1)
	var c := CylinderMesh.new()
	c.top_radius = 0.7
	c.bottom_radius = 0.95
	c.height = 34.0
	c.cap_top = false
	c.cap_bottom = false
	c.radial_segments = 20
	c.rings = 1
	_shaft.mesh = c
	# It lights what it falls on: the trash, the robots, Lumi himself.
	_lamp = SpotLight3D.new()
	_lamp.light_color = Color(1.0, 0.84, 0.55)
	_lamp.spot_range = 9.0
	_lamp.spot_angle = 13.0
	_lamp.spot_angle_attenuation = 0.4
	_lamp.spot_attenuation = 0.2
	_lamp.light_energy = 0.0
	_lamp.top_level = true
	add_child(_lamp)


func step(dt: float) -> void:
	var him: Vector3 = _sand(lumi())
	_still = _still + dt if lumi().distance_to(_last) < 0.25 * dt + 0.01 else 0.0
	_last = lumi()
	var d: float = _pos.distance_to(him)
	var goal: Vector3 = _wait_at(him)
	var pace: float = 5.0
	if _leave >= 0.0:
		_leave += dt
		goal = _from
		pace = 22.0
	elif t < 4.0:
		pace = 26.0
	elif _still > REST_S and t > 9.0:
		goal = him  # it dares
		pace = 1.5
	elif d < SHY_M and _on_him < 0.5:
		_angle += deg_to_rad(74.0) * (1.0 if _slips % 2 == 0 else -1.0)
		_slips += 1
		goal = _wait_at(him)
		sound(_pos, "light_slip", "", 1.0, -12.0)
	if d < 0.5 and _leave < 0.0:
		_on_him += dt
		if once("rest", 0.0):
			say_new(_lines())
			join()
	var want: Vector3 = (goal - _pos) * 3.0
	_vel = _vel.lerp(want.limit_length(pace), 1.0 - exp(-dt * 5.0))
	_pos = _sand(_pos + _vel * dt)
	if _leave < 0.0 and (t > LEAVE_AT_S or _on_him > 7.0):
		_leave = 0.0
	_draw(ease_io(t / 1.5) * (1.0 - ease_io((_leave - 1.6) / 1.2)))
	if _leave > 3.0:
		finish()


## Beside him where he can see it, a little restless.
func _wait_at(him: Vector3) -> Vector3:
	var n: Vector3 = him.normalized()
	var ahead: Vector3 = (at.origin - him).slide(n)
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		ahead = (-cam.global_basis.z).slide(n)
	ahead = ahead.normalized().rotated(n, _angle * 0.35 + sin(t * 0.9) * 0.22)
	return him + ahead * (KEEP_M + 0.4 * sin(t * 1.7))


func _draw(k: float) -> void:
	var n: Vector3 = _pos.normalized()
	var beam: Vector3 = ((_from - _pos).slide(n).normalized() * 0.75 + n).normalized()
	var x: Vector3 = n.cross(beam).normalized()
	_patch.global_transform = Transform3D(Basis(x, n, x.cross(n)), _pos + n * 0.09)
	_shaft.global_transform = Transform3D(Basis(x, beam, x.cross(beam)), _pos + beam * 17.0)
	_lamp.global_transform = Transform3D(Basis(x, x.cross(-beam), beam).orthonormalized(), _pos + beam * 7.0)
	_lamp.light_energy = 5.0 * k
	for mi: MeshInstance3D in [_patch, _shaft]:
		(mi.material_override as ShaderMaterial).set_shader_parameter("on", k)


func _sand(p: Vector3) -> Vector3:
	return host.all.land.mesh_ground(p.normalized())


func _glow(part: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var m := ShaderMaterial.new()
	m.shader = GLOW
	m.set_shader_parameter("part", part)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.top_level = true
	add_child(mi)
	return mi


func _lines() -> Array[Array]:
	return [
		[{"lumi": tr("Warm.")}, {"juno": tr("It crossed half a desert to sit on you.")}],
		[{"juno": tr("Hold still. I think it likes you.")}],
		[{"lumi": tr("Somewhere a mirror needs a new bolt."), }, {"juno": tr("No hurry.")}],
	]
