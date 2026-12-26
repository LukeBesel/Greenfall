extends RefCounted
## Three work places around each town. Everything is joined into one
## KitMesh per place. These are the game's existing material keys and
## builder primitives. No new textures, shaders or per-frame mesh work.

const Signs := preload("res://planet/planets/ochre/ochre_signs_props.gd")
const OAK := "wood:#9a704b"
const DARK := "wood:#5c4231"
const RED := "paint:#ab4736"
const GREEN := "paint:#376e67"
const PAPER := "paint:#e9dcb6"
const BRASS := "paint:#cda364"
const INK := "dark_steel"
const TOP := 0.91


static func _block(b: KitMesh.Builder, mat: String, size: Vector3, pos: Vector3, angle := 0.0) -> void:
	b.box(mat, size, KitMesh.xf(pos, Vector3(0, angle, 0)), minf(0.012, size[size.min_axis_index()] * 0.13))


static func _puck(b: KitMesh.Builder, mat: String, r: float, h: float, p: Vector3) -> void:
	b.cyl(mat, r, h, KitMesh.xf(p), minf(h * 0.13, 0.009), 12)


static func _table(b: KitMesh.Builder) -> void:
	for x: float in [-0.56, 0.56]:
		for z: float in [-0.25, 0.25]:
			_block(b, DARK, Vector3(0.095, 1.09, 0.095), Vector3(x, 0.315, z))
			_block(b, INK, Vector3(0.11, 0.125, 0.11), Vector3(x, 0.06, z))
			_block(b, GREEN, Vector3(0.103, 0.12, 0.103), Vector3(x, 0.76, z))
		_block(b, DARK, Vector3(0.075, 0.08, 0.58), Vector3(x, 0.27, 0))
	_block(b, DARK, Vector3(1.18, 0.13, 0.065), Vector3(0, 0.3, 0))
	for z: float in [-0.255, 0.0, 0.255]:
		_block(b, OAK, Vector3(1.39, 0.064, 0.25), Vector3(0, TOP - 0.032, z))
		for x: float in [-0.56, 0.56]:
			_puck(b, INK, 0.017, 0.006, Vector3(x, TOP, z))


static func _spool(b: KitMesh.Builder, p: Vector3, thread: String) -> void:
	for y: float in [0.015, 0.255]:
		_puck(b, DARK, 0.156, 0.03, p + Vector3.UP * y)
	for i: int in 9:
		_puck(b, thread, 0.105 + (i % 3) * 0.004, 0.025, p + Vector3.UP * (0.042 + i * 0.024))
	_puck(b, INK, 0.036, 0.016, p + Vector3.UP * 0.272)


static func _case(b: KitMesh.Builder, p: Vector3, color: String) -> void:
	_block(b, color, Vector3(0.78, 0.23, 0.49), p + Vector3.UP * 0.115)
	_block(b, DARK, Vector3(0.79, 0.018, 0.5), p + Vector3.UP * 0.18)
	for side: float in [-1.0, 1.0]:
		_block(b, BRASS, Vector3(0.084, 0.085, 0.033), p + Vector3(side * 0.245, 0.18, 0.255))
		_block(b, DARK, Vector3(0.062, 0.017, 0.505), p + Vector3(side * 0.245, 0.23, 0))
		b.rod(BRASS, p + Vector3(side * 0.11, 0.13, 0.24), p + Vector3(side * 0.11, 0.13, 0.34), 0.013)
	b.rod(INK, p + Vector3(-0.115, 0.13, 0.34), p + Vector3(0.115, 0.13, 0.34), 0.022)


static func _vise(b: KitMesh.Builder, p: Vector3) -> void:
	_puck(b, INK, 0.19, 0.06, p + Vector3.UP * 0.03)
	_block(b, GREEN, Vector3(0.38, 0.13, 0.18), p + Vector3.UP * 0.105)
	for side: float in [-1.0, 1.0]:
		_block(b, GREEN, Vector3(0.08, 0.19, 0.23), p + Vector3(0.087 * side, 0.21, 0))
		_block(b, "steel", Vector3(0.084, 0.04, 0.265), p + Vector3(0.087 * side, 0.294, 0))
	b.rod("steel", p + Vector3(0.16, 0.1, 0), p + Vector3(0.26, 0.1, 0), 0.035)
	b.rod(INK, p + Vector3(0.25, 0.17, -0.09), p + Vector3(0.25, 0.02, 0.12), 0.015)


static func _tin(b: KitMesh.Builder, p: Vector3, r: float, mat: String) -> void:
	_puck(b, mat, r, 1.7 * r, p + Vector3.UP * 0.85 * r)
	for s: float in [0.06, 1.65]:
		_puck(b, "steel", r + 0.006, 0.022, p + Vector3.UP * s * r)
	b.tube(INK, PackedVector3Array([p + Vector3(-r, r, 0), p + Vector3(-r, 2.3 * r, 0),
			p + Vector3(r, 2.3 * r, 0), p + Vector3(r, r, 0)]), 0.013, 6, 0.05)
	b.rod(mat, p + Vector3(0, r, 0.04), p + Vector3(1.6, 1.9, 0.9) * r, 0.18 * r)


static func _wind(b: KitMesh.Builder, whistle: bool) -> void:
	_block(b, "concrete", Vector3(0.68, 0.35, 0.68), Vector3.ZERO)
	b.rod(INK, Vector3.ZERO, Vector3.UP * 2.4, 0.06)
	for y: float in [0.25, 1.1, 2.03]:
		_puck(b, BRASS, 0.11, 0.085, Vector3.UP * y)
	if whistle:
		for i: int in 3:
			var h := 0.52 + 0.18 * i
			_puck(b, BRASS, 0.097, h, Vector3((i - 1) * 0.205, 1.84 + 0.5 * h, 0))
			_puck(b, INK, 0.08, 0.012, Vector3((i - 1) * 0.205, 1.845 + h, 0))
		_block(b, GREEN, Vector3(0.685, 0.2, 0.29), Vector3(0, 1.78, 0))
		b.cyl(PAPER, 0.205, 0.14, KitMesh.xf(Vector3(0, 1.35, 0), Vector3(90, 0, 0)), 0.025, 24)
		b.rod(INK, Vector3(0, 1.35, 0.08), Vector3(0.08, 1.49, 0.08), 0.012)
	else:
		b.rod(BRASS, Vector3(-0.63, 2.22, 0), Vector3(0.57, 2.22, 0), 0.022)
		_block(b, GREEN, Vector3(0.34, 0.29, 0.035), Vector3(-0.43, 2.22, 0))
		for side: float in [-1.0, 1.0]:
			b.rod(RED, Vector3(0.57, 2.22, 0), Vector3(0.3, 2.22 + 0.15 * side, 0), 0.029)


static func build(kind: String, watered: bool = false) -> Node3D:
	var b := KitMesh.Builder.new(731)
	var p := Vector3.UP * TOP
	if kind in ["compass", "whistle"]:
		_wind(b, kind == "whistle")
		return KitMesh.instance(b)
	if kind == "valve":
		_block(b, "concrete", Vector3(0.91, 0.38, 0.7), Vector3.ZERO)
		b.tube(GREEN, PackedVector3Array([Vector3(-0.3, 0, 0), Vector3(-0.3, 0.94, 0),
				Vector3(0.3, 0.94, 0), Vector3(0.3, 0, 0)]), 0.092, 12, 0.15)
		_puck(b, BRASS, 0.146, 0.2, Vector3.UP * 0.94)
		var valve := KitMesh.Builder.new(734)
		Signs.wheel(valve)
		var wheel := KitMesh.instance(valve)
		wheel.position.y = 1.2
		var base := KitMesh.instance(b)
		base.add_child(wheel)
		return base
	_table(b)
	match kind:
		"tools", "case":
			_case(b, p + Vector3(-0.19, 0, -0.025), RED if kind == "tools" else DARK)
			for k: int in 3:
				var at := p + Vector3(0.39, 0.015 + k * 0.027, 0.06)
				_block(b, PAPER if kind == "case" else BRASS, Vector3(0.27, 0.026, 0.17), at, k * 12.0)
		"bench", "boards", "pole":
			_vise(b, p + Vector3(-0.32, 0, 0))
			if kind == "pole":
				var fork := p + Vector3(0.31, 1.15, 0)
				b.rod(OAK, p + Vector3(0.31, -1.0, 0), fork, 0.031)
				for side: float in [-1.0, 1.0]:
					b.rod(BRASS, fork, fork + Vector3(side * 0.11, 0.21, 0), 0.024)
			else:
				for k: int in 3:
					_block(b, OAK if k % 2 else DARK, Vector3(0.21, 0.05, 0.64), p + Vector3(0.27, 0.026 + 0.05 * k, 0), k * 8.0)
		"felt", "reel":
			_spool(b, p + Vector3(-0.34, 0, -0.1), PAPER)
			_spool(b, p + Vector3(0, 0, -0.1), RED)
			_spool(b, p + Vector3(0.34, 0, -0.1), GREEN)
			_block(b, GREEN, Vector3(0.82, 0.023, 0.21), p + Vector3(0, 0.012, 0.22), 5.0)
		"drawer":
			_block(b, DARK, Vector3(0.97, 0.56, 0.42), p + Vector3.UP * 0.28)
			for i: int in 6:
				var v := p + Vector3((i % 3 - 1) * 0.31, 0.15 + floorf(i / 3.0) * 0.25, 0.22)
				_block(b, OAK, Vector3(0.294, 0.225, 0.035), v)
				_block(b, BRASS, Vector3(0.113, 0.06, 0.032), v + Vector3(0, 0, 0.027))
		"press":
			_block(b, PAPER, Vector3(0.42, 0.063, 0.45), p + Vector3(-0.31, 0.032, 0))
			_block(b, INK, Vector3(0.38, 0.047, 0.26), p + Vector3(0.31, 0.024, 0))
			_block(b, RED, Vector3(0.33, 0.044, 0.19), p + Vector3(0.31, 0.06, 0))
			_puck(b, DARK, 0.051, 0.19, p + Vector3(0.31, 0.177, 0))
			_puck(b, BRASS, 0.081, 0.046, p + Vector3(0.31, 0.269, 0))
		"oil", "plants":
			_tin(b, p + Vector3(-0.32, 0, 0), 0.195, GREEN if kind == "plants" else RED)
			if kind == "plants":
				_block(b, DARK, Vector3(0.53, 0.22, 0.43), p + Vector3(0.35, 0.11, 0))
				if watered:
					_block(b, "wood:#362719", Vector3(0.49, 0.025, 0.39), p + Vector3(0.35, 0.225, 0))
				for i: int in 7:
					var v := p + Vector3(0.35 + sin(i * 2.4) * 0.17, 0.18, cos(i * 2.4) * 0.13)
					var tip := v + Vector3(0.03 * (i - 3), 0.24 + (i % 3) * 0.05, 0)
					if watered:
						tip.y += 0.13
						var leaf := v.lerp(tip, 0.46)
						for side: float in [-1.0, 1.0]:
							var end := leaf + Vector3(side * 0.11, 0.07, side * sin(i * 2.4) * 0.07)
							var pose := KitMesh.look_y(leaf.lerp(end, 0.5), end - leaf)
							b.box("paint:#799649", Vector3(0.065, end.distance_to(leaf), 0.021), pose, 0.009)
					b.rod(GREEN, v, tip, 0.011, 5)
					_puck(b, PAPER if i % 2 else RED, 0.06, 0.047, tip)
			else:
				_tin(b, p + Vector3(0.27, 0, -0.08), 0.15, BRASS)
	return KitMesh.instance(b)
