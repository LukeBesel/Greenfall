extends Node3D
## What the big wind carries (wind_sky.gd drives it): driving rain round the camera, and spray, sand
## and a few leaves along the ground near Lumi. Two meshes, moved by their shaders alone
## (wind_rain.gdshader, wind_drift.gdshader); nothing is drawn while the air is still and dry.

const DIR: String = "res://planet/planets/tidewell/"

var cfg: Dictionary
var _rain: MeshInstance3D
var _low: MeshInstance3D
var _rain_mat: ShaderMaterial
var _low_mat: ShaderMaterial
var _rain_box: Vector3
var _low_box: Vector3
var _rain_gone := Vector3.ZERO
var _low_gone := Vector3.ZERO
var _eye := Vector3.ZERO
var _feet := Vector3.ZERO


func setup(p_cfg: Dictionary) -> void:
	name = "WindStreaks"
	cfg = p_cfg
	_rain_box = _vec(cfg["rain_box_m"])
	_low_box = _vec(cfg["low_box_m"])
	var share: float = 0.6 if Settings.quality <= 0 else 1.0
	_rain_mat = _material("wind_rain.gdshader", _rain_box)
	_low_mat = _material("wind_drift.gdshader", _low_box)
	_rain = _instance(_cards([[int(float(cfg["drops"]) * share), -1.0, 1]]), _rain_mat, _rain_box)
	_low = _instance(_cards([[int(cfg["veils"]), 0.0, 7], [int(float(cfg["grains"]) * share), 1.0, 1], [int(cfg["leaves"]), 2.0, 1]]), _low_mat, _low_box)


static func _vec(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _material(file: String, box: Vector3) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(DIR + file)
	m.render_priority = 1  # after the water, which would paint over what blows above it
	m.set_shader_parameter("box", box)
	return m


func _instance(mesh: Mesh, mat: Material, box: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.custom_aabb = AABB(-box, box * 2.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi


## Cards in one mesh: UV -1..1 across and along, CUSTOM0 three random numbers and the kind (for
## kind -1 a fourth one: how much rain it takes for this drop to fall). sets: [count, kind, segments].
static func _cards(sets: Array) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4711
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var own := PackedFloat32Array()
	var idx := PackedInt32Array()
	for s: Array in sets:
		for i: int in int(s[0]):
			var seeds: Array[float] = [rng.randf(), rng.randf(), rng.randf(), rng.randf() if float(s[1]) < 0.0 else float(s[1])]
			var parts: int = s[2]
			for k: int in parts + 1:
				for x: float in [-1.0, 1.0]:
					at.append(Vector3.ZERO)
					uv.append(Vector2(x, 2.0 * k / parts - 1.0))
					own.append_array(seeds)
				if k > 0:
					var b: int = at.size() - 4
					idx.append_array([b, b + 1, b + 2, b + 1, b + 3, b + 2])
	var a: Array = []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = at
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = own
	a[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


## One frame. rain, blow: 0..1; day: SkyDirector.daylight; wind: the way it blows at Lumi.
func drive(delta: float, eye: Vector3, feet: Vector3, wind: Vector3, rain: float, blow: float, gust: float, day: float) -> void:
	_rain.visible = rain > 0.02
	_low.visible = blow > 0.02
	var up: Vector3 = eye.normalized()
	var on: Vector3 = wind.slide(up).normalized()
	var frame := Basis(on, up, on.cross(up))
	var calm: float = float(cfg["calm_alpha"]) if Settings.reduced_motion else 1.0
	if _rain.visible:
		var fall := Vector3(lerpf(float(cfg["slant_mps"][0]), float(cfg["slant_mps"][1]), rain) * (1.0 + 0.35 * gust), -float(cfg["fall_mps"]), 0.0)
		_rain_gone = _wrap(_rain_gone + fall * delta - _step(eye - _eye, frame), _rain_box)
		_rain.global_transform = Transform3D(frame, eye)
		_rain_mat.set_shader_parameter("gone", _rain_gone)
		_rain_mat.set_shader_parameter("fall", fall)
		_rain_mat.set_shader_parameter("amount", lerpf(0.25, 1.0, rain))
		var c: Color = Color(0.42, 0.54, 0.6).lerp(Color(0.8, 0.88, 0.9), day)
		_rain_mat.set_shader_parameter("tint", Vector4(c.r, c.g, c.b, float(cfg["rain_alpha"]) * lerpf(0.55, 1.0, rain) * lerpf(0.75, 1.0, day) * calm))
	if _low.visible:
		up = feet.normalized()
		on = wind.slide(up).normalized()
		frame = Basis(on, up, on.cross(up))
		var pace: float = lerpf(float(cfg["blow_mps"][0]), float(cfg["blow_mps"][1]), blow) * (0.6 if Settings.reduced_motion else 1.0)
		_low_gone = _wrap(_low_gone + Vector3(pace * delta, 0.0, 0.0) - _step(feet - _feet, frame), _low_box * 5.0)  # x5: the veils go at 0.8 of the pace
		_low.global_transform = Transform3D(frame, feet)
		_low_mat.set_shader_parameter("gone", _low_gone)
		_low_mat.set_shader_parameter("blow", blow * calm)
		var l: Color = Color(0.2, 0.27, 0.3).lerp(Color(0.86, 0.9, 0.9), day)
		_low_mat.set_shader_parameter("light", Vector3(l.r, l.g, l.b))
	_eye = eye
	_feet = feet


## The camera's own way since the last frame, in the box's frame; none after a jump (a flight, a cut).
static func _step(way: Vector3, frame: Basis) -> Vector3:
	return frame.transposed() * way if way.length_squared() < 100.0 else Vector3.ZERO


static func _wrap(v: Vector3, box: Vector3) -> Vector3:
	return Vector3(fposmod(v.x, box.x), fposmod(v.y, box.y), fposmod(v.z, box.z))
