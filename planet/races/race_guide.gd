extends Node3D
## Shows the way to a race's next gate (Lucas, 25 Dec 2026: "beacons in sky or arrows on the ground"):
## a tall light column with an arrow under it over the gate, seen through houses, arches and sand, and
## arrows on the ground along the course. All in one green that nothing else in a race has: the boost
## mats and the screens are cyan. Numbers: "guide" in data/races.json.

const BEAM := preload("res://art/shaders/race_beam.gdshader")
const ARROWS := preload("res://art/shaders/race_arrows.gdshader")
const TINT := Color(0.12, 1.0, 0.42)

var _cfg: Dictionary = {}
var _frame: Callable              # (unit direction, forward) -> Transform3D on the ground or the water
var _trail: MultiMeshInstance3D
var _beam: Node3D
var _slots: Array[int] = []       # which arrow of the course each instance shows now


## `cfg`: the numbers for this ride. `frame`: Races._frame for this ride.
func setup(cfg: Dictionary, frame: Callable) -> void:
	_cfg = cfg
	_frame = frame
	_beam = beam(cfg)
	add_child(_beam)
	_trail = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _chevron(float(cfg["arrow_m"]))
	mm.instance_count = int(float(cfg["ahead_m"]) / float(cfg["every_m"])) + 1
	_slots.resize(mm.instance_count)
	_slots.fill(-1)
	_trail.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = ARROWS
	mat.set_shader_parameter("tint", TINT)
	mat.set_shader_parameter("flow", 0.0 if Settings.reduced_motion else 1.0)
	mat.render_priority = 18  # after the sea, which is see-through too and would lie over them
	_trail.material_override = mat
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_trail.custom_aabb = AABB(-Vector3.ONE * 5000.0, Vector3.ONE * 10000.0)  # it follows Lumi round the globe
	_trail.set_meta("no_collide", true)
	_trail.top_level = true
	add_child(_trail)
	clear_trail()


## A light column. `k` < 1: a slimmer, paler one, for the flags that are not the nearest.
static func beam(cfg: Dictionary, k: float = 1.0) -> Node3D:
	var root := Node3D.new()
	for tip: bool in [false, true]:
		if tip and k < 1.0:
			continue
		var m := MeshInstance3D.new()
		m.mesh = QuadMesh.new()
		var mat := ShaderMaterial.new()
		mat.shader = BEAM
		mat.render_priority = 20 if tip else 19  # over the sand in the air
		mat.set_shader_parameter("tint", TINT)
		mat.set_shader_parameter("tip", tip)
		mat.set_shader_parameter("strength", 1.0 if k >= 1.0 else 0.5)
		mat.set_shader_parameter("flow", 0.0 if Settings.reduced_motion else 1.0)
		mat.set_shader_parameter("wide", float(cfg["tip_m" if tip else "beam_m"]) * k)
		mat.set_shader_parameter("tall", float(cfg["tall_m"]) * k)
		mat.set_shader_parameter("low", float(cfg["low_m"]) + (0.0 if tip else float(cfg["tip_m"]) * 0.9))
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.custom_aabb = AABB(Vector3(-20, 0, -20), Vector3(40, 140, 40))
		m.set_meta("no_collide", true)
		root.add_child(m)
	return root


## The gate to take now.
func aim(at: Transform3D) -> void:
	_beam.global_transform = at


## Arrows along `way` from Lumi's place `m` on. `to_m`: where the goal lies; past it they are paler, and
## before him (a flag he has passed) they point back.
func trail(way: RefCounted, m: float, to_m: float) -> void:
	var every: float = _cfg["every_m"]
	var ahead: float = _cfg["ahead_m"]
	var clear: float = _cfg["clear_m"]
	var back: bool = to_m < m
	var s: float = -1.0 if back else 1.0
	var n: int = _slots.size()
	var mm: MultiMesh = _trail.multimesh
	var from: int = floori((m - ahead) / every) + 1 if back else ceili(m / every)
	for i: int in range(from, from + n):
		var k: int = posmod(i, n)
		var at_m: float = i * every
		var off: float = (at_m - m) * s
		var show: float = smoothstep(clear, clear * 2.0, off) * (1.0 - smoothstep(ahead * 0.6, ahead, off))
		if at_m < 2.0 or at_m > float(way.call("length_m")) - 2.0 or (back and at_m < to_m):
			show = 0.0
		elif not back and at_m > to_m:
			show *= 0.4
		var key: int = -i - 2 if back else i
		if _slots[k] != key and show > 0.0:  # the ground is asked only once for each arrow
			_slots[k] = key
			var on: Vector3 = way.call("ahead", at_m)
			var t: Transform3D = _frame.call(way.call("at", at_m), on * s)
			t.origin += t.basis.y * float(_cfg["lift_m"])
			t.basis = t.basis * Basis(Vector3.RIGHT, float(_cfg.get("tilt", 0.0)))  # its tip up: from low over the water a flat one is a line
			mm.set_instance_transform(k, _trail.global_transform.affine_inverse() * t)
		mm.set_instance_custom_data(k, Color(show, at_m * s, 0.0))
	_trail.visible = true


func clear_trail() -> void:
	_trail.visible = false


## One broad chevron, long because it is seen flat over the ground, pointing along -Z, on a darker one that shows as its rim.
static func _chevron(w: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part: Array in [[1.0, 0.0, 0.0], [0.78, 1.0, 0.02]]:
		var x: float = w * 0.5 * (1.0 if part[1] < 0.5 else 0.9)
		var thick: float = w * 0.5 * float(part[0])
		var mid: float = w * 0.17
		for side: float in [-1.0, 1.0]:
			var tip_a := Vector3(0, part[2], -w * 0.5 + mid - thick * 0.5)
			var tip_b := Vector3(0, part[2], -w * 0.5 + mid + thick * 0.5)
			var out_a := Vector3(side * x, part[2], w * 0.25 + mid - thick * 0.5)
			var out_b := Vector3(side * x, part[2], w * 0.25 + mid + thick * 0.5)
			for v: Vector3 in [tip_a, out_a, out_b, tip_a, out_b, tip_b]:
				tool.set_uv(Vector2(part[1], 0.0))
				tool.add_vertex(v)
	return tool.commit()
