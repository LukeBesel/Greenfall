extends RefCounted
## [rime-tracks] Everything that lies and stands on the snowfields of "The last tracks": prints that the wind
## has left standing, loose powder over them, and the things people left behind. Static functions; each gives
## a node with its foot on y = 0 (the packed snow), +Z forward, in metres. Meshes and materials are shared.
##   prints(list) set_glow(node, from, to, k) set_over(node, i, k)   runners(points) stick_holes(points)
##   powder(radius) set_powder(node, mask) puff()   snow()
##   boots(kind) boot_rack() rack_slots() set_tag(node, i, text)   flag_pole(up) set_flag(node, k)
##   finds(kind) hut() shelter(open) set_shelter_light(node, k) fiddle_case(open) set_case(node, k)
##   dress(radius, seed) triangles(node)
## A print points along its angle a: forward is (sin a, cos a) in x, z, as rotation.y turns +Z.
## What stands in the way has meta "solid": Array of [Transform3D, Vector3 size], in the node's frame.

const Ice := preload("res://planet/planets/rime/tales/ice.gd")
const Hall := preload("res://planet/planets/rime/tales/hall_props.gd")
const Lake := preload("res://planet/planets/rime/tales/lake_props.gd")
const ICE := preload("res://planet/planets/rime/tales/tracks_ice.gdshader")
const SNOW := preload("res://planet/planets/rime/tales/tracks_snow.gdshader")
const POWDER := preload("res://planet/planets/rime/tales/tracks_powder.gdshader")
const BLOCK := preload("res://planet/planets/rime/tales/tracks_block.gdshader")

const SOLES: Array[String] = ["bars", "nails", "crescent", "paw"]
const H: float = 0.1            # a print's height in its mesh; an instance stretches it
const LOW: float = 0.06         # a light print stands so high, a heavy one HIGH
const HIGH: float = 0.135
const OVER: float = 0.085       # set_over: how far a print is lifted at k = 1
const LEE := Vector2(0.94, 0.34)  # where the wind blows to (tracks_snow.gdshaderinc WIND)
const OLD := "wood:#7d6650"
const DARK := "wood:#54402f"
const PALE := "wood:#a58b69"
const ROPE := "paint:#8d7a58"
const IRON := "dark_steel"
const RUST_RED := Color(0.5, 0.15, 0.11)

static var _made: Dictionary = {}


static func _once(key: String, make: Callable) -> Variant:
	if not _made.has(key):
		_made[key] = make.call()
	return _made[key]


# --- Shapes ---------------------------------------------------------------------------------------------

## Gathers triangles for tracks_ice.gdshader. x of every point is turned over for a left sole.
class Geo:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()
	var side: float = 1.0

	func vert(p: Vector3, nn: Vector3, col: Color) -> int:
		v.append(Vector3(p.x * side, p.y, p.z))
		n.append(Vector3(nn.x * side, nn.y, nn.z).normalized())
		c.append(col)
		uv.append(Vector2(p.x, p.z))
		uv2.append(Vector2(side, 0))
		return v.size() - 1

	func tri(a: int, b: int, d: int) -> void:
		KitMesh._emit_tri(idx, a, b, d, v[a], v[b], v[d], n[a] + n[b] + n[d])

	## A wall between two closed outlines of as many points.
	func wall(a: PackedVector3Array, b: PackedVector3Array, ca: Color, cb: Color, up: float = 0.3, closed: bool = true) -> void:
		var m: int = a.size()
		var mid := Vector3.ZERO
		for p: Vector3 in a:
			mid += p / m
		var at: int = v.size()
		for i: int in m:
			var t: Vector3 = a[(i + 1) % m] - a[(i + m - 1) % m]
			var o := Vector3(t.z, 0, -t.x).normalized()
			if o.dot(a[i] - mid) < 0.0:
				o = -o
			vert(a[i], o + Vector3(0, up, 0), ca)
			vert(b[i], o + Vector3(0, up, 0), cb)
		for i: int in (m if closed else m - 1):
			var j: int = (i + 1) % m
			tri(at + i * 2, at + j * 2, at + j * 2 + 1)
			tri(at + i * 2, at + j * 2 + 1, at + i * 2 + 1)

	func lid(a: PackedVector3Array, col: Color) -> void:
		var flat := PackedVector2Array()
		var at: int = v.size()
		for p: Vector3 in a:
			flat.append(Vector2(p.x, p.z))
			vert(p, Vector3.UP, col)
		var t: PackedInt32Array = Geometry2D.triangulate_polygon(flat)
		for i: int in range(0, t.size(), 3):
			tri(at + t[i], at + t[i + 1], at + t[i + 2])

	func commit() -> ArrayMesh:
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return m


## The outline of a right sole, metres, toe at +z, the inner side at +x: m points.
static func _sole(kind: String, m: int) -> PackedVector2Array:
	# z, inner x, outer x
	var rows: Array[Vector3]
	match kind:
		"nails":  # a broad, round toe, a waist, a round heel
			rows = [Vector3(-0.31, 0.03, -0.03), Vector3(-0.285, 0.075, -0.075), Vector3(-0.21, 0.098, -0.098), Vector3(-0.12, 0.078, -0.082), Vector3(-0.06, 0.062, -0.078), Vector3(0.02, 0.092, -0.112),
				Vector3(0.12, 0.13, -0.135), Vector3(0.21, 0.12, -0.118), Vector3(0.275, 0.08, -0.075), Vector3(0.31, 0.03, -0.03)]
		"crescent":  # slim, a long pointed toe
			rows = [Vector3(-0.31, 0.03, -0.03), Vector3(-0.28, 0.066, -0.066), Vector3(-0.2, 0.082, -0.082), Vector3(-0.1, 0.056, -0.066), Vector3(-0.02, 0.05, -0.07), Vector3(0.09, 0.082, -0.092),
				Vector3(0.17, 0.082, -0.086), Vector3(0.25, 0.056, -0.05), Vector3(0.31, 0.018, -0.012)]
		_:  # "bars": straight sides, blunt ends
			rows = [Vector3(-0.31, 0.07, -0.07), Vector3(-0.27, 0.102, -0.102), Vector3(-0.08, 0.092, -0.1), Vector3(0.05, 0.115, -0.13), Vector3(0.2, 0.122, -0.13), Vector3(0.28, 0.1, -0.098), Vector3(0.31, 0.06, -0.055)]
	var curve := Curve2D.new()
	var ring: Array[Vector2] = []
	for r: Vector3 in rows:
		ring.append(Vector2(r.y, r.x))
	for i: int in range(rows.size() - 1, -1, -1):
		ring.append(Vector2(rows[i].z, rows[i].x))
	var k: int = ring.size()
	for i: int in k + 1:
		var t: Vector2 = (ring[(i + 1) % k] - ring[(i + k - 1) % k]) * 0.17
		curve.add_point(ring[i % k], -t, t)
	var out := PackedVector2Array()
	var ln: float = curve.get_baked_length()
	for i: int in m:
		out.append(curve.sample_baked(ln * i / m, true))
	return out


static func _at_y(o: PackedVector2Array, y: float, grow: float = 0.0, rough: float = 0.0, sd: int = 0) -> PackedVector3Array:
	var out := PackedVector3Array()
	var m: int = o.size()
	for i: int in m:
		var t: Vector2 = (o[(i + 1) % m] - o[(i + m - 1) % m]).normalized()
		var g: float = grow + rough * sin(i * 2.4 + sd) * cos(i * 1.1 + sd * 2.0)
		var q: Vector2 = o[i] + Vector2(t.y, -t.x) * g
		out.append(Vector3(q.x, y, q.y))
	return out


## Turned so that _at_y's `grow` goes outwards.
static func _ccw(o: PackedVector2Array) -> PackedVector2Array:
	var a: float = 0.0
	for i: int in o.size():
		a += o[i].cross(o[(i + 1) % o.size()])
	if a < 0.0:
		o.reverse()
	return o


static func _pedestal(g: Geo, o: PackedVector2Array, top: float, ao: float, sd: int) -> void:
	const FOOT := Color(1, 0, 0.8, 0)
	var waist: PackedVector3Array = _at_y(o, top * 0.32, 0.012, 0.007, sd)
	g.wall(_at_y(o, -0.03, 0.05, 0.012, sd), waist, FOOT, Color(0.35, 0.35, 0.62, 0), 1.0)
	g.wall(waist, _at_y(o, top), Color(0, 0.35, 0.6, 0), Color(0, 1, 1, 0.25), 0.15)
	g.lid(_at_y(o, top), Color(0, 1, ao, 1))


static func _print_mesh(kind: String, left: bool) -> ArrayMesh:
	return _once("print:%s:%s" % [kind, left], func() -> ArrayMesh:
		var g := Geo.new()
		g.side = -1.0 if left else 1.0
		match kind:
			"bars":
				var o: PackedVector2Array = _ccw(_sole(kind, 14))
				_pedestal(g, o, H * 0.5, 0.42, 1)
				for k: int in 5:
					var z: float = -0.245 + k * 0.1225
					var w := Vector2(0.098, 0.1) if k < 2 else Vector2(0.118, 0.124)
					var q: PackedVector2Array = _ccw(PackedVector2Array([Vector2(w.x, z - 0.034), Vector2(w.x, z + 0.034), Vector2(-w.y, z + 0.034), Vector2(-w.y, z - 0.034)]))
					g.wall(_at_y(q, H * 0.45, 0.012), _at_y(q, H), Color(0, 0.9, 0.5, 0), Color(0, 1, 0.95, 0.2), 0.2)
					g.lid(_at_y(q, H), Color(0, 1, 1, 1))
			"paw":
				var o := PackedVector2Array()
				for k: int in 10:
					var a: float = TAU * k / 10.0
					o.append(Vector2(cos(a) * 0.145, 0.015 + sin(a) * 0.17))
				o = _ccw(o)
				g.wall(_at_y(o, -0.03, 0.04, 0.01, 3), _at_y(o, H * 0.36), Color(1, 0, 0.8, 0), Color(0.3, 0.6, 0.6, 0), 1.0)
				g.lid(_at_y(o, H * 0.36), Color(0.1, 0.6, 0.42, 1))
				var pads: Array[Array] = [[Vector2(0, -0.065), Vector2(0.092, 0.075), 8]]
				for t: Vector2 in [Vector2(-0.108, 0.045), Vector2(-0.042, 0.125), Vector2(0.042, 0.125), Vector2(0.108, 0.045)]:
					pads.append([t, Vector2(0.034, 0.048), 5])
				for p: Array in pads:
					var q := PackedVector2Array()
					for k: int in int(p[2]):
						var a: float = TAU * k / int(p[2]) + PI * 0.5
						q.append((p[0] as Vector2) + Vector2(cos(a), sin(a)) * (p[1] as Vector2))
					q = _ccw(q)
					g.wall(_at_y(q, H * 0.3, 0.012), _at_y(q, H), Color(0, 0.6, 0.5, 0), Color(0, 1, 0.95, 0.2), 0.2)
					g.lid(_at_y(q, H), Color(0, 1, 1, 1))
			"drag":  # the furrow of a toe that did not lift: a low ridge from behind up to the heel
				var spine: Array[Vector3] = [Vector3(0.04, 0.012, -0.72), Vector3(0.034, 0.032, -0.6), Vector3(0.018, 0.045, -0.47), Vector3(0.012, 0.03, -0.375)]
				var o := PackedVector2Array()
				for p: Vector3 in spine:
					o.append(Vector2(p.x + p.y, p.z))
				for i: int in range(spine.size() - 1, -1, -1):
					o.append(Vector2(spine[i].x - spine[i].y, spine[i].z))
				_pedestal(g, _ccw(o), H * 0.3, 0.72, 5)
			_:
				_pedestal(g, _ccw(_sole(kind, 22)), H, 1.0, 2)
		return g.commit())


static func _ice_mat(kind: String, lined: bool = true) -> ShaderMaterial:
	return _once("ice:%s:%s" % [kind, lined], func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = ICE
		m.set_shader_parameter("sole", {"nails": 1, "crescent": 2}.get(kind, 0))
		m.set_shader_parameter("lined", lined)
		return m)


# --- Prints ---------------------------------------------------------------------------------------------

## One line of prints; an entry is [Vector3(x, z, angle), left, sole, depth 0..1, size]. A sole is one of
## SOLES, with "_drag" behind it when the toe was dragged.
static func prints(list: Array) -> Node3D:
	var n := Node3D.new()
	n.name = "Prints"
	var groups: Dictionary = {}  # "sole:left" -> indices into list
	for i: int in list.size():
		var sole: String = str(list[i][2])
		var plain: String = sole.trim_suffix("_drag")
		if plain not in SOLES:
			push_warning("[rime-tracks] no such sole: %s" % sole)
			plain = "bars"
		var key: String = "%s:%s" % [plain, bool(list[i][1])]
		(groups.get_or_add(key, []) as Array).append(i)
		if sole.ends_with("_drag"):
			(groups.get_or_add("drag:%s" % bool(list[i][1]), []) as Array).append(i)
	var where: Array = []  # of each print: [[MultiMesh, instance], ...]
	where.resize(list.size())
	for i: int in list.size():
		where[i] = []
	for key: String in groups:
		var kind: String = key.get_slice(":", 0)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true  # (without them Compatibility reads the mesh's own colours as black)
		mm.use_custom_data = true
		mm.mesh = _print_mesh(kind, key.ends_with("true"))
		var of: Array = groups[key]
		mm.instance_count = of.size()
		for j: int in of.size():
			var e: Array = list[of[j]]
			var p: Vector3 = e[0]
			var depth: float = clampf(e[3], 0.0, 1.0)
			var size: float = e[4]
			var bs: Basis = Basis(Vector3.UP, p.z) * Basis.from_scale(Vector3(size * lerpf(0.94, 1.2, depth), lerpf(LOW, HIGH, depth) / H, size))
			mm.set_instance_color(j, Color.WHITE)
			mm.set_instance_transform(j, Transform3D(bs, Vector3(p.x, 0, p.y)))
			var lee: Vector3 = Basis(Vector3.UP, -p.z) * Vector3(LEE.x, 0, LEE.y)
			mm.set_instance_custom_data(j, Color(0, depth, 0, atan2(lee.z, lee.x)))
			(where[of[j]] as Array).append([mm, j])
		var mi := MultiMeshInstance3D.new()
		mi.name = key.replace(":", "_")
		mi.multimesh = mm
		mi.material_override = _ice_mat(kind)
		n.add_child(mi)
	n.set_meta("where", where)
	return n


static func _custom(node: Node3D, i: int, channel: int, value: float) -> void:
	var where: Array = node.get_meta("where", [])
	if i < 0 or i >= where.size():
		return
	for w: Array in where[i]:
		var mm: MultiMesh = w[0]
		var c: Color = mm.get_instance_custom_data(w[1])
		c[channel] = value
		mm.set_instance_custom_data(w[1], c)


## A soft light inside the prints from..to of the list, both included; k 0..1.
static func set_glow(node: Node3D, from: int, to: int, k: float) -> void:
	for i: int in range(from, to + 1):
		_custom(node, i, 0, clampf(k, 0.0, 1.0))


## Lifts print i, so that it lies on top of one it crosses; k 0..1. It grows from the ground, never floats.
static func set_over(node: Node3D, i: int, k: float) -> void:
	_custom(node, i, 2, clampf(k, 0.0, 1.0) * OVER)


## A line of points as one low ridge of ice, `wide` at its top.
static func _ridge_line(g: Geo, points: PackedVector2Array, off: float, wide: float, high: float) -> void:
	var curve := Curve2D.new()
	for i: int in points.size():
		var t: Vector2 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) * 0.17
		curve.add_point(points[i], -t, t)
	var ln: float = curve.get_baked_length()
	var m: int = maxi(3, ceili(ln / 0.4))
	var rows: Array[Array] = [[], [], [], []]
	var sides: Array[Vector2] = []
	for i: int in m + 1:
		var s: float = ln * i / m
		var a: Vector2 = curve.sample_baked(maxf(s - 0.25, 0.0))
		var b: Vector2 = curve.sample_baked(minf(s + 0.25, ln))
		var d: Vector2 = (b - a).normalized()
		var out := Vector2(-d.y, d.x)
		var p: Vector2 = curve.sample_baked(s) + out * off
		var worn: float = 0.86 + 0.14 * sin(s * 2.3 + off * 9.0) * cos(s * 0.9)
		var h: float = high * worn * smoothstep(-0.02, 0.5, minf(s, ln - s))
		sides.append(out)
		for r: int in 4:
			var across: float = [-wide * 0.5 - 0.075, -wide * 0.5, wide * 0.5, wide * 0.5 + 0.1][r]
			var q: Vector2 = p + out * across
			rows[r].append(Vector3(q.x, -0.03 if r in [0, 3] else h, q.y))
	for r: int in 3:
		var at: int = g.v.size()
		for i: int in m + 1:
			var o := Vector3(sides[i].x, 0, sides[i].y) * (r - 1.0) + Vector3(0, 1.0 if r == 1 else 0.45, 0)
			for e: int in 2:
				var foot: bool = r + e in [0, 3]
				g.vert(rows[r + e][i], o, Color(0.9 if foot else 0.0, 1, 0.8 if foot else 1.0, 1.0 if r == 1 else 0.2))
		for i: int in m:
			g.tri(at + i * 2, at + i * 2 + 2, at + i * 2 + 3)
			g.tri(at + i * 2, at + i * 2 + 3, at + i * 2 + 1)


## The two runners of a sledge, standing up as ridges, along points (x, z).
static func runners(points: PackedVector2Array) -> Node3D:
	var n := Node3D.new()
	n.name = "Runners"
	if points.size() < 2:
		return n
	var g := Geo.new()
	_ridge_line(g, points, -0.33, 0.065, 0.075)
	_ridge_line(g, points, 0.33, 0.065, 0.075)
	var mi := MeshInstance3D.new()
	mi.mesh = g.commit()
	mi.material_override = _ice_mat("line", false)
	n.add_child(mi)
	return n


## Where a stick was set down: small rings of ice round a dark hole.
static func stick_holes(points: PackedVector2Array) -> Node3D:
	var mesh: ArrayMesh = _once("stickhole", func() -> ArrayMesh:
		var g := Geo.new()
		var ring := func(r: float, y: float) -> PackedVector3Array:
			var out := PackedVector3Array()
			for k: int in 9:
				out.append(Vector3(cos(TAU * k / 9.0) * r, y, sin(TAU * k / 9.0) * r))
			return out
		g.wall(ring.call(0.15, -0.03), ring.call(0.105, 0.075), Color(1, 0, 0.8, 0), Color(0, 1, 0.8, 0.3), 0.6)
		g.wall(ring.call(0.105, 0.075), ring.call(0.058, 0.07), Color(0, 1, 1, 1), Color(0, 1, 1, 1), 9.0)
		g.lid(ring.call(0.06, 0.055), Color(0, 1, 0.07, 1))
		return g.commit())
	var n := Node3D.new()
	n.name = "StickHoles"
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = points.size()
	for i: int in points.size():
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.7), Vector3(points[i].x, 0, points[i].y)))
		mm.set_instance_custom_data(i, Color(0, 0.4, 0, atan2(LEE.y, LEE.x) + i * 1.7))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _ice_mat("hole")
	n.add_child(mi)
	return n


# --- Snow -----------------------------------------------------------------------------------------------

## The packed snow of a field, for a flat disc of any scale.
static func snow() -> Material:
	return _once("snow", func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = SNOW
		m.set_shader_parameter("grain", AssetLib.tex("snow_02", "diff"))
		m.set_shader_parameter("grain_n", AssetLib.tex("snow_02", "nor_gl"))
		return m)


## Loose snow over a whole field, 16 to 25 cm deep: it hides every print. set_powder() blows it away.
static func powder(radius: float) -> Node3D:
	var mesh: ArrayMesh = _once("powder:%.1f" % radius, func() -> ArrayMesh:
		var m: int = clampi(roundi(radius * 2.0 / 0.36), 40, 150)
		var step: float = radius * 2.0 / m
		var v := PackedVector3Array()
		var idx := PackedInt32Array()
		for j: int in m + 1:
			for i: int in m + 1:
				v.append(Vector3(i * step - radius, 0, j * step - radius))
		for j: int in m:
			for i: int in m:
				if Vector2((i + 0.5) * step - radius, (j + 0.5) * step - radius).length() > radius + step:
					continue
				var q: int = j * (m + 1) + i
				idx.append_array([q, q + 1, q + m + 2, q, q + m + 2, q + m + 1])
		var arr: Array = []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_INDEX] = idx
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.custom_aabb = AABB(Vector3(-radius, -0.1, -radius), Vector3(radius * 2.0, 0.6, radius * 2.0))
		return out)
	var n := Node3D.new()
	n.name = "Powder"
	var mat := ShaderMaterial.new()
	mat.shader = POWDER
	mat.set_shader_parameter("radius", radius)
	mat.set_shader_parameter("grain", AssetLib.tex("snow_02", "diff"))
	var mi := MeshInstance3D.new()
	mi.name = "Loose"
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(mi)
	return n


## mask: red 1 = it lies there, 0 = blown away; u along x, v along z over the field's square (-radius..radius).
static func set_powder(node: Node3D, mask: Texture2D) -> void:
	((node.get_node("Loose") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("mask", mask)


## A breath of blown snow, once; it goes by itself. Blows outwards from its origin.
static func puff() -> Node3D:
	var p := CPUParticles3D.new()
	p.name = "Puff"
	p.one_shot = true
	p.amount = 40
	p.lifetime = 1.5
	p.explosiveness = 0.72
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.75
	p.emission_ring_inner_radius = 0.2
	p.emission_ring_height = 0.25
	p.direction = Vector3.UP
	p.spread = 80.0
	p.initial_velocity_min = 0.35
	p.initial_velocity_max = 1.1
	p.radial_accel_min = 0.5
	p.radial_accel_max = 1.3
	p.damping_min = 0.7
	p.damping_max = 1.2
	p.gravity = Vector3(0, -0.3, 0)
	p.angle_max = 360.0
	p.scale_amount_min = 0.2
	p.scale_amount_max = 0.62
	p.scale_amount_curve = _once("puffcurve", func() -> Curve:
		var c := Curve.new()
		c.add_point(Vector2(0, 0.35))
		c.add_point(Vector2(0.4, 0.8))
		c.add_point(Vector2(1, 1))
		return c)
	p.color_ramp = _once("pufframp", func() -> Gradient:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.34), Color(1, 1, 1, 0)])
		return g)
	p.mesh = _once("puffmesh", func() -> Mesh:
		var fade := GradientTexture2D.new()
		fade.gradient = Gradient.new()
		fade.gradient.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		fade.gradient.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
		fade.fill = GradientTexture2D.FILL_RADIAL
		fade.fill_from = Vector2(0.5, 0.5)
		fade.fill_to = Vector2(0.5, 0.0)
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_color = Color(0.86, 0.91, 0.97)
		m.albedo_texture = fade
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.proximity_fade_enabled = true  # no hard line where it meets the snow
		m.proximity_fade_distance = 0.4
		var q := QuadMesh.new()
		q.size = Vector2(0.8, 0.8)
		q.material = m
		return q)
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.finished.connect(p.queue_free)
	p.emitting = true
	return p


# --- Building parts -------------------------------------------------------------------------------------

static func _b(sd: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(sd, {}, "repaired")


## soften: how far its faces are lit like the flat snow round it; 0 shows every one.
static func _snow_prop(soften: float = 0.36) -> Material:
	return _once("snowprop:%.2f" % soften, func() -> Material:
		var m: ShaderMaterial = snow().duplicate()
		m.set_shader_parameter("heaped", true)
		m.set_shader_parameter("soften", soften)
		return m)


## One mesh of the kit's parts, made once. fill(b) adds them.
static func _kit(key: String, fill: Callable) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Kit"
	mi.mesh = _once("kit:" + key, func() -> ArrayMesh:
		var b: KitMesh.Builder = _b(absi(hash(key)))
		fill.call(b)
		var m: ArrayMesh = b.commit()
		for s: int in m.get_surface_count():
			m.surface_set_material(s, _snow_prop(0.05 if key == "find:fort" else 0.36) if m.surface_get_name(s) == "snow" else KitMat.for_key(m.surface_get_name(s), "repaired"))
		return m)
	return mi


static func _node(nm: String, solid: Array = []) -> Node3D:
	var n := Node3D.new()
	n.name = nm
	n.set_meta("solid", solid)
	return n


static func _sbox(at: Vector3, size: Vector3, turn := Basis()) -> Array:
	return [Transform3D(turn, at), size]


## A skin over rings of as many points each, closed at an end where cap says so. For the kit's builder.
static func _loft(rings: Array, cap0: bool = true, cap1: bool = true) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var m: int = (rings[0] as PackedVector3Array).size()
	var mids := PackedVector3Array()
	for r: PackedVector3Array in rings:
		var mid := Vector3.ZERO
		for p: Vector3 in r:
			mid += p / m
		mids.append(mid)
	for i: int in rings.size():
		for k: int in m:
			var p: Vector3 = rings[i][k]
			var du: Vector3 = rings[i][(k + 1) % m] - rings[i][(k + m - 1) % m]
			var dv: Vector3 = rings[mini(i + 1, rings.size() - 1)][k] - rings[maxi(i - 1, 0)][k]
			var nn: Vector3 = du.cross(dv).normalized()
			if nn.dot(p - mids[i]) < 0.0:
				nn = -nn
			v.append(p)
			n.append(nn if nn != Vector3.ZERO else (p - mids[i]).normalized())
			c.append(Color(0.05, 0.92, 0.5))
			uv.append(Vector2(float(k) / m, float(i) * 0.2))
	for i: int in rings.size() - 1:
		for k: int in m:
			var q: Array[int] = [i * m + k, i * m + (k + 1) % m, (i + 1) * m + (k + 1) % m, (i + 1) * m + k]
			for t: Array in [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]:
				KitMesh._emit_tri(idx, t[0], t[1], t[2], v[t[0]], v[t[1]], v[t[2]], n[t[0]] + n[t[1]] + n[t[2]])
	for e: int in 2:
		if not (cap0 if e == 0 else cap1):
			continue
		var r: PackedVector3Array = rings[0] if e == 0 else rings[-1]
		var out: Vector3 = (mids[0] - mids[1] if e == 0 else mids[-1] - mids[-2]).normalized()
		var at: int = v.size()
		v.append(mids[0] if e == 0 else mids[-1])
		for p: Vector3 in r:
			v.append(p)
		for k: int in m + 1:
			n.append(out)
			c.append(Color(0.2, 0.9, 0.5))
			uv.append(Vector2.ZERO)
		for k: int in m:
			KitMesh._emit_tri(idx, at, at + 1 + k, at + 1 + (k + 1) % m, v[at], v[at + 1 + k], v[at + 1 + (k + 1) % m], out)
	return [v, n, c, uv, idx]


static func _oval(at: Vector3, u: Vector3, w: Vector3, m: int = 10) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in m:
		out.append(at + u * cos(TAU * k / m) + w * sin(TAU * k / m))
	return out


## An outline in x, z as a plate from y0 to y1, its upper edge drawn in by cham. For the kit's builder.
static func _plate(o: PackedVector2Array, y0: float, y1: float, cham: float = 0.004) -> Array:
	var g := Geo.new()
	o = _ccw(o.duplicate())
	var up: PackedVector3Array = _at_y(o, y1, -cham)
	var side: PackedVector3Array = _at_y(o, y1 - cham)
	g.wall(_at_y(o, y0), side, Color(0, 0.8, 0.5), Color(0.4, 1, 0.5), 0.0)
	g.wall(side, up, Color(1, 1, 0.5), Color(1, 1, 0.5), 1.0)
	g.lid(up, Color(0, 1, 0.5))
	var at: int = g.v.size()
	g.lid(_at_y(o, y0), Color(0, 0.8, 0.5))
	for i: int in range(at, g.v.size()):  # the underside: the same, turned over
		g.n[i] = Vector3.DOWN
	for i: int in range(0, g.idx.size(), 3):
		if g.idx[i] >= at:
			var t: int = g.idx[i]
			g.idx[i] = g.idx[i + 1]
			g.idx[i + 1] = t
	return [g.v, g.n, g.c, g.uv, g.idx]


## Snow lying on something: a flat cushion, size = its half width, height and half depth.
static func _cap(b: KitMesh.Builder, size: Vector3, t: Transform3D, sd: int = 4) -> void:
	b.add("snow", Lake._dome(sd, 13, 4), t * Transform3D(Basis.from_scale(size), Vector3.ZERO))


static func _warm(at: Vector3, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.name = "Light"
	l.position = at
	l.light_color = Color(1.0, 0.68, 0.36)
	l.light_energy = energy
	l.omni_range = reach
	l.omni_attenuation = 1.3
	return l


# --- Boots and the rack ---------------------------------------------------------------------------------

## One old boot, sole at y = 0, toe at +z, as long as a print; t places it.
static func _boot(b: KitMesh.Builder, kind: String, left: bool, t: Transform3D) -> void:
	var hide: String = {"bars": "paint:#4b3628", "nails": "paint:#5c3f27", "crescent": "paint:#3d3230"}.get(kind, "paint:#4b3628")
	var sole: String = {"bars": "paint:#23262a", "nails": "paint:#8a6c48", "crescent": "paint:#a08258"}.get(kind, "paint:#23262a")
	if left:
		t = t * Transform3D(Basis.from_scale(Vector3(-1, 1, 1)), Vector3.ZERO)
	var add := func(key: String, prim: Array) -> void:
		if left:  # mirrored: turn the triangles back
			prim = prim.duplicate()
			var ix: PackedInt32Array = (prim[4] as PackedInt32Array).duplicate()
			ix.reverse()
			prim[4] = ix
		b.add(key, prim, t, -1.0, 0.4)
	var o: PackedVector2Array = _ccw(_sole(kind, 18))
	add.call(sole, _once("bootsole:" + kind, func() -> Array: return _plate(o, 0.0, 0.035, 0.006)))
	# what is under it, the print the other way round
	match kind:
		"bars":
			for k: int in 5:
				var w: float = 0.2 if k < 2 else 0.24
				b.add("paint:#5a626a", Lake._beam(Vector3(w, 0.034, 0.066), 0.006), t * KitMesh.xf(Vector3(-0.002, -0.014, -0.245 + k * 0.1225)))
		"nails":
			for p: Vector2 in [Vector2(0.055, 0.225), Vector2(-0.05, 0.215), Vector2(0.0, 0.135), Vector2(0.082, 0.115), Vector2(-0.084, 0.105), Vector2(0.042, 0.035), Vector2(-0.045, 0.03), Vector2(0.0, -0.165), Vector2(0.0, -0.25)]:
				b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.028, 0, 0.6), Vector3(0.02, 0.014, 1), Vector3(0, 0.018, 1)]), 6), t * KitMesh.xf(Vector3(p.x, 0.001, p.y), Vector3(180, 0, 0)))
		"crescent":
			var horn := PackedVector2Array()
			for k: int in 9:
				var a: float = lerpf(PI * 0.98, PI * 2.02, k / 8.0)
				horn.append(Vector2(cos(a) * 0.076, -0.2 + sin(a) * 0.09))
			for k: int in 7:
				var a: float = lerpf(PI * 1.95, PI * 1.05, k / 6.0)
				horn.append(Vector2(cos(a) * 0.05, -0.185 + sin(a) * 0.058))
			b.add("paint:#2b2622", _once("horn", func() -> Array: return _plate(horn, -0.02, 0.004, 0.003)), t)
	# the upper: from the toe back to the heel, then up the leg
	var wide: float = 1.0 if kind != "crescent" else 0.74
	var foot: Array = []
	for s: Array in [[0.292, 0.045, 0.045], [0.265, 0.082, 0.085], [0.2, 0.108, 0.115], [0.1, 0.112, 0.14], [0.02, 0.1, 0.185], [-0.06, 0.092, 0.24]]:
		var ring := PackedVector3Array()
		for k: int in 10:
			var a: float = TAU * k / 10.0
			var y: float = sin(a)
			ring.append(Vector3(cos(a) * float(s[1]) * wide * (1.0 if y < 0.0 else 1.0 - 0.18 * y), 0.03 + float(s[2]) * maxf(y, 0.0) - 0.004, float(s[0])))
		foot.append(ring)
	add.call(hide, _once("bootfoot:" + kind, func() -> Array: return _loft(foot)))
	var leg: Array = []
	for s: Array in [[0.03, -0.17, 0.09, 0.115], [0.1, -0.17, 0.094, 0.125], [0.2, -0.155, 0.09, 0.115], [0.3, -0.165, 0.092, 0.105], [0.42, -0.18, 0.104, 0.115], [0.46, -0.182, 0.106, 0.117], [0.44, -0.182, 0.09, 0.1], [0.36, -0.18, 0.08, 0.09]]:
		leg.append(_oval(Vector3(0, s[0], s[1]), Vector3(float(s[2]) * lerpf(1.0, wide, 0.7), 0, 0), Vector3(0, 0, s[3])))
	add.call(hide, _once("bootleg:" + kind, func() -> Array: return _loft(leg)))
	for k: int in 4:  # laces
		var y: float = 0.17 + k * 0.05
		var z: float = 0.045 - k * 0.026
		Lake._stick(b, ROPE, t * Vector3(-0.055, y, z), t * Vector3(0.055, y + 0.016, z - 0.004), 0.008)
	b.add("dark_steel" if kind == "bars" else ROPE, KitMesh.lathe(PackedVector3Array([Vector3(0.112, 0, 0), Vector3(0.118, 0.012, 1), Vector3(0.112, 0.024, 0)]), 9), t * Transform3D(Basis.from_scale(Vector3(0.93 * lerpf(1.0, wide, 0.7), 1, 1.06)), Vector3(0, 0.39, -0.178)))


## A pair of old boots tipped on their backs, soles to +z and a little up. "paw": a dog's two snow boots.
## drift: a little snow blown against them; not in the rack.
static func boots(kind: String, drift: bool = true) -> Node3D:
	var n: Node3D = _node("Boots")
	n.add_child(_kit("boots:" + kind, func(b: KitMesh.Builder) -> void:
		if kind == "paw":
			for s: float in [-1.0, 1.0]:
				var t := KitMesh.xf(Vector3(s * 0.2, 0.17, 0), Vector3(-62, s * -8.0, 0))
				b.add("paint:#7a3a2c", _once("dogboot", func() -> Array: return _loft([_oval(Vector3(0, 0, 0.01), Vector3(0.13, 0, 0), Vector3(0, 0, 0.15)), _oval(Vector3(0, 0.07, 0), Vector3(0.135, 0, 0), Vector3(0, 0, 0.15)),
					_oval(Vector3(0, 0.15, -0.03), Vector3(0.09, 0, 0), Vector3(0, 0, 0.09)), _oval(Vector3(0, 0.3, -0.04), Vector3(0.1, 0, 0), Vector3(0, 0, 0.1))])), t)
				for p: Vector3 in [Vector3(0, -0.055, 0.075), Vector3(-0.088, 0.04, 0.033), Vector3(-0.034, 0.105, 0.033), Vector3(0.034, 0.105, 0.033), Vector3(0.088, 0.04, 0.033)]:
					b.add("paint:#2a2422", KitMesh.lathe(PackedVector3Array([Vector3(p.z, 0, 0.4), Vector3(p.z * 0.8, 0.014, 1), Vector3(0, 0.018, 0)]), 8), t * KitMesh.xf(Vector3(p.x, 0.002, p.y), Vector3(180, 0, 0)))
			return
		# standing on the heel, the leg behind: the sole looks at +z
		_boot(b, kind, false, KitMesh.xf(Vector3(-0.19, 0.32, 0.03), Vector3(-66, 7, 3)))
		_boot(b, kind, true, KitMesh.xf(Vector3(0.19, 0.32, 0.0), Vector3(-62, -9, -4)))))
	if drift:
		n.add_child(_kit("bootdrift", func(b: KitMesh.Builder) -> void: Lake._mound(b, Vector3(0, -0.01, -0.22), 0.62, 0.13, 4)))
	return n


const SLOT_X: float = 0.98

## The rack by the hut: a sloping shelf with room for three pairs, a tag over each. Tags: set_tag().
static func boot_rack() -> Node3D:
	var n: Node3D = _node("BootRack", [_sbox(Vector3(0, 0.85, -0.05), Vector3(3.2, 1.7, 0.75))])
	n.add_child(_kit("rack", func(b: KitMesh.Builder) -> void:
		for x: float in [-1.5, 1.5]:
			Lake._box(b, DARK, Vector3(0.11, 1.72, 0.11), Vector3(x, 0.86, -0.3))
			Lake._box(b, DARK, Vector3(0.1, 0.52, 0.1), Vector3(x, 0.26, 0.24))
			Lake._box(b, OLD, Vector3(0.07, 0.1, 0.7), Vector3(x, 0.52, -0.04), Vector3(12, 0, 0))
			Lake._mound(b, Vector3(x, -0.01, -0.04), 0.5, 0.15, 8 + int(x))
		for k: int in 3:  # the shelf's boards
			Lake._box(b, [OLD, PALE, OLD][k], Vector3(3.1 - 0.04 * k, 0.035, 0.2), Vector3(0.01 * k, 0.6 - k * 0.045, -0.25 + k * 0.213), Vector3(12, 0, 0))
		Lake._box(b, DARK, Vector3(3.12, 0.07, 0.04), Vector3(0, 0.51, 0.3))
		for k: int in 4:  # the back
			Lake._box(b, [OLD, DARK, OLD, PALE][k], Vector3(3.06 - 0.05 * (k % 2), 0.165, 0.028), Vector3(0.015 * (k - 1), 0.73 + k * 0.178, -0.35), Vector3(0, 0, 0.3 * (k - 1.5)))
		for x: float in [-0.49, 0.49]:
			Lake._box(b, DARK, Vector3(0.05, 0.56, 0.5), Vector3(x, 0.82, -0.1), Vector3(12, 0, 0))
		Lake._box(b, OLD, Vector3(3.5, 0.045, 0.66), Vector3(0, 1.77, -0.1), Vector3(9, 0, 0))
		_cap(b, Vector3(1.05, 0.12, 0.3), KitMesh.xf(Vector3(-0.62, 1.785, -0.1), Vector3(9, 0, 0)), 21)
		_cap(b, Vector3(0.75, 0.09, 0.27), KitMesh.xf(Vector3(0.8, 1.785, -0.12), Vector3(9, 0, 0)), 22)
		b.tube(IRON, PackedVector3Array([Vector3(1.55, 1.62, -0.25), Vector3(1.62, 1.68, 0.1), Vector3(1.6, 1.6, 0.3)]), 0.012, 5)
		Lake._lantern(b, Vector3(1.6, 1.31, 0.3), true, 1.25)
		for k: int in 3:
			var x: float = (k - 1) * SLOT_X
			Lake._box(b, PALE, Vector3(0.62, 0.2, 0.024), Vector3(x, 1.5, -0.2), Vector3(-8, 0, 1.5 * (k - 1)))
			for s: float in [-1.0, 1.0]:
				Lake._stick(b, ROPE, Vector3(x + s * 0.25, 1.58, -0.2), Vector3(x + s * 0.25, 1.76, -0.17), 0.009)
				b.add("steel", KitMesh.bolt(0.012, 0.01), KitMesh.xf(Vector3(x + s * 0.25, 1.56, -0.185), Vector3(82, 0, 0)))))
	Lake._lamp_glow(n, Vector3(1.6, 1.42, 0.32), 0.95, 1.9)
	n.add_child(_warm(Vector3(0.9, 1.5, 1.0), 1.1, 3.6))
	for k: int in 3:
		var tag := Label3D.new()
		tag.name = "Tag%d" % k
		tag.position = Vector3((k - 1) * SLOT_X, 1.5, -0.18)
		tag.rotation_degrees = Vector3(-8, 0, 1.5 * (k - 1))
		tag.pixel_size = 0.0022
		tag.font_size = 56
		tag.outline_size = 0
		tag.modulate = Color(0.1, 0.065, 0.04)
		tag.shaded = true
		tag.width = 270.0
		n.add_child(tag)
	return n


## Where a pair of boots() stands in the rack: three places, left to right as seen from the front.
static func rack_slots() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for k: int in 3:
		out.append(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(12.0)), Vector3((k - 1) * SLOT_X, 0.575, 0.02)))
	return out


static func set_tag(node: Node3D, i: int, text: String) -> void:
	(node.get_node("Tag%d" % i) as Label3D).text = text


# --- The flag -------------------------------------------------------------------------------------------

## A thin pole with a pennant: hanging down against it, or up in the wind.
static func flag_pole(up: bool) -> Node3D:
	var n: Node3D = _node("FlagPole", [_sbox(Vector3(0, 1.2, 0), Vector3(0.2, 2.4, 0.2))])
	n.add_child(_kit("flagpole", func(b: KitMesh.Builder) -> void:
		Lake._pole(b, PALE, Vector3(0, -0.3, 0), Vector3(0.03, 2.62, 0), 0.032, 0.02)
		Lake._coil(b, Vector3(0.012, 0.72, 0), 0.028, 4)
		b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.03, 0, 0), Vector3(0.036, 0.02, 1), Vector3(0.0, 0.07, 1)]), 7), KitMesh.xf(Vector3(0.03, 2.6, 0)))
		Lake._stick(b, ROPE, Vector3(0.045, 0.78, 0.03), Vector3(0.06, 2.55, 0.02), 0.006)
		Lake._mound(b, Vector3(0, -0.01, 0), 0.42, 0.17, 12)))
	var mi := MeshInstance3D.new()
	mi.name = "Flag"
	mi.mesh = _once("pennant", _pennant)
	mi.material_override = _once("cloth", func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = Lake.CLOTH
		return m)
	n.add_child(mi)
	set_flag(n, 1.0 if up else 0.0)
	return n


static func _pennant() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	const L := 10
	for i: int in L:
		for j: int in 3:
			for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
				var t: float = float(i + o.x) / L
				var w: float = float(j + o.y) / 3.0 - 0.5
				st.set_color(Color(0.62, 0.2, 0.1) if t < 0.66 or t > 0.82 else Color(0.7, 0.66, 0.56))
				st.set_uv(Vector2(t * 0.8, w * 0.36))
				st.add_vertex(Vector3(t * 0.95, w * lerpf(0.42, 0.06, t), 0.02 * sin(t * 6.0)))
	st.index()
	st.generate_normals()
	return st.commit()


## 0 = down, folded against the pole, 1 = up in the wind; between: it is hoisted.
static func set_flag(node: Node3D, k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	var flag := node.get_node("Flag") as Node3D
	var open: float = smoothstep(0.35, 1.0, k)
	flag.position = Vector3(0.06, lerpf(1.42, 2.34, smoothstep(0.0, 0.75, k)), 0.02)
	flag.basis = Basis(Vector3.UP, lerpf(0.0, -0.36, open)) * Basis(Vector3.BACK, lerpf(-1.5, -0.06, open)) * Basis.from_scale(Vector3(lerpf(0.86, 1.0, open), lerpf(0.42, 1.0, open), lerpf(0.4, 1.0, open)))


# --- Finds ----------------------------------------------------------------------------------------------

static func _ball(r: float) -> Array:
	return _once("ball:%.3f" % r, func() -> Array:
		var a: Array = KitMesh.lathe(PackedVector3Array([Vector3(0, -r, 0), Vector3(r * 0.72, -r * 0.7, 0), Vector3(r, 0, 0), Vector3(r * 0.72, r * 0.7, 0), Vector3(0, r, 0)]), 7).duplicate()
		var c: PackedColorArray = (a[2] as PackedColorArray).duplicate()
		for i: int in c.size():  # dark where it sits on the next
			c[i].g = smoothstep(-0.9, 0.75, (a[0] as PackedVector3Array)[i].y / r)
		a[2] = c
		return a)


## What someone lost or left: "mitten", "lid", "fort", "scarf", "mug", "sled".
static func finds(kind: String) -> Node3D:
	var n: Node3D = _node("Find" + kind.to_pascal_case())
	if kind == "fort":
		n.set_meta("solid", [_sbox(Vector3(0, 0.3, 0.3), Vector3(2.0, 0.6, 0.5))])
	elif kind == "sled":
		n.set_meta("solid", [_sbox(Vector3(0, 0.2, 0), Vector3(0.7, 0.5, 1.3))])
	n.add_child(_kit("find:" + kind, func(b: KitMesh.Builder) -> void:
		match kind:
			"mitten":
				var t := KitMesh.xf(Vector3(0, 0.075, 0), Vector3(8, 25, 6))
				const WOOL := "paint:#9c3b2c"
				b.add("paint:#cfc6b0", _loft([_oval(Vector3(0, 0, -0.27), Vector3(0.088, 0, 0), Vector3(0, 0.05, 0)), _oval(Vector3(0, 0, -0.2), Vector3(0.094, 0, 0), Vector3(0, 0.056, 0)), _oval(Vector3(0, 0, -0.12), Vector3(0.082, 0, 0), Vector3(0, 0.05, 0))]), t)
				b.add(WOOL, _loft([_oval(Vector3(0, 0, -0.13), Vector3(0.084, 0, 0), Vector3(0, 0.05, 0)), _oval(Vector3(0, 0, -0.03), Vector3(0.112, 0, 0), Vector3(0, 0.055, 0)), _oval(Vector3(0, 0, 0.1), Vector3(0.115, 0, 0), Vector3(0, 0.05, 0)),
					_oval(Vector3(0, -0.005, 0.2), Vector3(0.085, 0, 0), Vector3(0, 0.038, 0)), _oval(Vector3(0, -0.01, 0.24), Vector3(0.035, 0, 0), Vector3(0, 0.018, 0))]), t)
				b.add(WOOL, _loft([_oval(Vector3(0.07, 0, -0.06), Vector3(0.03, 0, -0.03), Vector3(0, 0.035, 0), 7), _oval(Vector3(0.14, 0, 0.0), Vector3(0.03, 0, -0.03), Vector3(0, 0.036, 0), 7), _oval(Vector3(0.18, 0, 0.07), Vector3(0.026, 0, -0.012), Vector3(0, 0.026, 0), 7), _oval(Vector3(0.186, -0.004, 0.1), Vector3(0.01, 0, -0.004), Vector3(0, 0.01, 0), 7)]), t)
				for k: int in 5:  # a knitted band
					Lake._slat(b, "paint:#e0d8c4", Vector3(0.024, 0.006, 0.024), Vector3(-0.08 + k * 0.04, 0.054 - 0.012 * absf(k - 2.0), 0.02), Vector3(0, 45, -14.0 * (k - 2)), t)
				Lake._mound(b, Vector3(-0.05, -0.015, -0.1), 0.34, 0.08, 3)
			"lid":
				var t := KitMesh.xf(Vector3(0, 0.1, 0.0), Vector3(62, 30, 0))
				b.add("paint:#a5452e", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.1, 0, 1), Vector3(0.112, 0.02, 0.4), Vector3(0.118, 0.13, 0.1)]), 14), t)
				b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.118, 0.13, 1), Vector3(0.121, 0.16, 1), Vector3(0.108, 0.16, 1), Vector3(0.1, 0.03, 0), Vector3(0, 0.026, 0)]), 14), t)
				b.tube("paint:#a5452e", PackedVector3Array([t * Vector3(0.11, 0.125, 0), t * Vector3(0.165, 0.115, 0), t * Vector3(0.165, 0.05, 0), t * Vector3(0.11, 0.035, 0)]), 0.013, 5)
				Lake._mound(b, Vector3(-0.06, -0.015, -0.14), 0.34, 0.08, 5)
			"mug":
				const TIN := "paint:#d9dcd6"
				var t := KitMesh.xf(Vector3(0, 0.03, 0), Vector3(7, 20, 9))
				b.add(TIN, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.105, 0, 1), Vector3(0.116, 0.015, 0.2), Vector3(0.118, 0.19, 0)]), 14), t)
				b.add("paint:#27486b", KitMesh.lathe(PackedVector3Array([Vector3(0.118, 0.188, 1), Vector3(0.125, 0.2, 1), Vector3(0.112, 0.205, 1), Vector3(0.108, 0.17, 0)]), 14), t)
				b.add("paint:#5a3b22", KitMesh.lathe(PackedVector3Array([Vector3(0.109, 0.168, 0), Vector3(0, 0.172, 0)]), 14), t)
				b.tube(TIN, PackedVector3Array([t * Vector3(0.112, 0.165, 0), t * Vector3(0.185, 0.155, 0), t * Vector3(0.19, 0.07, 0), t * Vector3(0.114, 0.045, 0)]), 0.014, 5)
				Lake._mound(b, Vector3(0.02, -0.01, -0.06), 0.33, 0.1, 7)
			"scarf":
				var way := PackedVector3Array()
				for k: int in 19:
					var s: float = k / 18.0
					way.append(Vector3(lerpf(-0.75, 0.75, s), 0.03 + 0.035 * absf(sin(s * 9.0)), 0.24 * sin(s * 6.4) + 0.1 * sin(s * 13.0)))
				for k: int in 18:
					var ring: Array = []
					for e: int in 2:
						var i: int = k + e
						var d: Vector3 = way[mini(i + 1, 18)] - way[maxi(i - 1, 0)]
						var o := Vector3(-d.z, 0, d.x).normalized() * 0.11
						var tilt := Vector3(0, 0.03 * sin(i * 1.3), 0)
						ring.append(PackedVector3Array([way[i] - o - tilt, way[i] + o + tilt, way[i] + o + tilt + Vector3(0, 0.022, 0), way[i] + Vector3(0, 0.03, 0), way[i] - o - tilt + Vector3(0, 0.022, 0)]))
					b.add(["paint:#b08a36", "paint:#b08a36", "paint:#5d2f34"][k % 3], _loft(ring, k == 0, k == 17), Transform3D.IDENTITY, 0.5)
				for e: int in 2:
					for k: int in 5:
						var p: Vector3 = way[0 if e == 0 else 18]
						var s: float = -1.0 if e == 0 else 1.0
						var d: Vector3 = (p - way[1 if e == 0 else 17]).normalized()
						var o := Vector3(-d.z, 0, d.x) * (k - 2) * 0.046
						Lake._stick(b, "paint:#b08a36", p + o + Vector3(0, 0.012, 0), p + o * 1.15 + d * (0.08 + 0.012 * sin(k * 4.0 + s)) - Vector3(0, 0.012, 0), 0.007)
				Lake._mound(b, Vector3(-0.35, -0.02, 0.1), 0.34, 0.075, 9)
			"fort":
				for row: int in 3:
					var m: int = [9, 8, 4][row]
					for k: int in m:
						var a: float = deg_to_rad(lerpf(-62.0, 62.0, (k + 0.5) / m)) if row < 2 else deg_to_rad([-52.0, -22.0, 22.0, 52.0][k])
						var r: float = 0.155 + b.rng.randf_range(-0.012, 0.018)
						b.add("snow", _ball(1.0), Transform3D(Basis(Vector3.UP, k * 1.9) * Basis.from_scale(Vector3(r * 1.12, r, r)), Vector3(sin(a) * 1.05, 0.11 + row * 0.22, cos(a) * 1.05 - 0.55)))
				for k: int in 6:  # what was not thrown any more
					b.add("snow", _ball(0.075), KitMesh.xf([Vector3(-0.1, 0.06, -0.4), Vector3(0.06, 0.06, -0.42), Vector3(-0.02, 0.06, -0.28), Vector3(-0.02, 0.17, -0.37), Vector3(0.35, 0.05, -0.55), Vector3(-0.4, 0.05, -0.15)][k], Vector3(k * 30, k * 50, 0)))
				Lake._stick(b, PALE, Vector3(0.55, 0.3, 0.35), Vector3(0.6, 1.05, 0.33), 0.012)
				b.add("paint:#7d3b30", Lake._beam(Vector3(0.26, 0.17, 0.008), 0.003), KitMesh.xf(Vector3(0.735, 0.94, 0.33), Vector3(0, 12, -8)))
				Lake._mound(b, Vector3(0, -0.03, 0.4), 0.75, 0.12, 31, Vector3(1.5, 1, 0.6))
			"sled":
				var t := KitMesh.xf(Vector3(0, 0.0, 0), Vector3(0, 0, -9))
				for s: float in [-1.0, 1.0]:
					var bow := PackedVector3Array([Vector3(s * 0.22, 0.05, -0.55), Vector3(s * 0.22, 0.03, 0.36), Vector3(s * 0.22, 0.08, 0.52), Vector3(s * 0.22, 0.2, 0.62), Vector3(s * 0.22, 0.28, 0.58)])
					if s > 0.0:  # this one broke off
						bow = PackedVector3Array([Vector3(0.22, 0.05, -0.55), Vector3(0.22, 0.03, 0.12)])
						b.tube(IRON, PackedVector3Array([Vector3(0.42, 0.02, 0.25), Vector3(0.52, 0.025, 0.58), Vector3(0.55, 0.07, 0.7), Vector3(0.58, 0.18, 0.78)]), 0.018, 5)
					var on := PackedVector3Array()
					for p: Vector3 in bow:
						on.append(t * p)
					b.tube(IRON, on, 0.018, 5)
					for z: float in ([-0.38, 0.0, 0.32] if s < 0.0 else [-0.38, 0.0]):
						Lake._stick(b, DARK, t * Vector3(s * 0.22, 0.04, z), t * Vector3(s * 0.2, 0.22, z), 0.018)
				for k: int in 4:
					var ln: float = [1.05, 1.0, 1.06, 0.62][k]
					Lake._box(b, ["wood:#8a4a34", OLD, "wood:#8a4a34", OLD][k], Vector3(0.115, 0.022, ln), t * Vector3((k - 1.5) * 0.125, 0.24, -0.03 - (1.05 - ln) * 0.5), Vector3(0, 0, -9))
				for z: float in [-0.38, 0.3]:
					Lake._box(b, DARK, Vector3(0.5, 0.03, 0.06), t * Vector3(0, 0.215, z), Vector3(0, 0, -9))
				var cord := Curve3D.new()
				for q: Array in [[t * Vector3(-0.2, 0.25, 0.5), Vector3(0, -0.08, 0.08)], [Vector3(-0.2, 0.015, 0.86), Vector3(0.02, 0, 0.12)], [Vector3(0.12, 0.015, 1.08), Vector3(0.14, 0, -0.06)], [Vector3(0.38, 0.015, 0.92), Vector3(0.1, 0, 0.02)]]:
					cord.add_point(q[0], -(q[1] as Vector3), q[1])
				var line := PackedVector3Array()
				for k: int in 15:
					line.append(cord.sample_baked(cord.get_baked_length() * k / 14.0))
				b.tube(ROPE, line, 0.011, 4)
				Lake._mound(b, Vector3(0.1, -0.02, -0.35), 0.55, 0.17, 13)
		return))
	return n


# --- The fishing hut ------------------------------------------------------------------------------------

const HUT_W: float = 3.0
const HUT_D: float = 2.4

## The fishing hut: door and window to +z, a lamp beside the door. It stands from z = -2.4 to 0.
static func hut() -> Node3D:
	var n: Node3D = _node("Hut", [_sbox(Vector3(0, 1.3, -HUT_D * 0.5), Vector3(HUT_W + 0.1, 2.6, HUT_D + 0.1))])
	n.add_child(_kit("hut", func(b: KitMesh.Builder) -> void:
		const EAVE: float = 1.95
		const RIDGE: float = 2.85
		var half: float = HUT_W * 0.5
		var tones: Array[String] = [OLD, "wood:#6b5542", OLD, "wood:#8b745b", DARK]
		for z: float in [0.0, -HUT_D]:
			for k: int in 15:  # upright planks up to the gable
				var w: float = HUT_W / 15.0
				var x: float = -half + (k + 0.5) * w
				var top: float = lerpf(RIDGE, EAVE, absf(x) / half) - 0.05
				var foot: float = 0.1
				if z == 0.0 and x > -0.98 and x < -0.1:
					foot = 1.86
				if z == 0.0 and x > 0.35 and x < 1.1:  # under and over the window
					Lake._slat(b, tones[k % 5], Vector3(w * 0.95, 0.9, 0.04), Vector3(x, 0.55, z))
					foot = 1.62
				Lake._slat(b, tones[(k * 3) % 5], Vector3(w * 0.95, top - foot, 0.04), Vector3(x, (top + foot) * 0.5, z + 0.004 * (k % 2)))
		for s: float in [-1.0, 1.0]:
			for k: int in 8:
				Lake._slat(b, tones[(k * 2 + int(s)) % 5], Vector3(0.04, 0.225, HUT_D - 0.04), Vector3(s * half, 0.2 + k * 0.232, -HUT_D * 0.5))
			for z: float in [0.02, -HUT_D - 0.02]:
				Lake._box(b, DARK, Vector3(0.12, EAVE, 0.12), Vector3(s * half, EAVE * 0.5, z))
			# the roof: boards and what lies on them
			var lean: float = rad_to_deg(atan2(RIDGE - EAVE, half))
			var run: float = Vector2(half, RIDGE - EAVE).length() + 0.32
			var mid := Vector3(s * (half * 0.5 + 0.12), (RIDGE + EAVE) * 0.5 - 0.02, -HUT_D * 0.5 + 0.1)
			Lake._box(b, DARK, Vector3(run, 0.06, HUT_D + 0.75), mid, Vector3(0, 0, -s * lean))
			b.add("snow", _once("roofsnow", func() -> Array:
				var rings: Array = []
				for i: int in 9:
					var z2: float = lerpf(-1.0, 1.0, i / 8.0)
					var h: float = (0.15 + 0.035 * sin(i * 2.1)) * (0.55 if i in [0, 8] else 1.0)
					var e: float = 0.03 * sin(i * 1.7)
					rings.append(PackedVector3Array([Vector3(-0.92, 0, z2 * 1.5), Vector3(-0.9, h, z2 * 1.48), Vector3(-0.3, h * 1.1, z2 * 1.5), Vector3(0.4, h * 1.15, z2 * 1.5), Vector3(0.86 + e, h * 0.9, z2 * 1.5), Vector3(0.95 + e, h * 0.3, z2 * 1.5), Vector3(0.9, 0, z2 * 1.5)]))
				return _loft(rings)), Transform3D(Basis(Vector3.BACK, -s * deg_to_rad(lean)) * Basis.from_scale(Vector3(s, 1, 1)) if s > 0.0 else Basis(Vector3.UP, PI) * Basis(Vector3.BACK, -deg_to_rad(lean)), mid + Vector3(0, 0.035, 0)))
			Lake._mound(b, Vector3(s * (half + 0.05), -0.02, -0.9), 0.75, 0.42, 14 + int(s), Vector3(0.75, 1, 1.9))
		# the door: ledged, an iron latch
		for k: int in 4:
			Lake._slat(b, ["wood:#5a4a3c", "wood:#4f4236"][k % 2], Vector3(0.198, 1.7, 0.035), Vector3(-0.84 + k * 0.202, 0.98, -0.03))
		for y: float in [0.45, 1.5]:
			Lake._box(b, DARK, Vector3(0.76, 0.12, 0.03), Vector3(-0.54, y, 0.0))
			b.add(IRON, Lake._beam(Vector3(0.34, 0.045, 0.012), 0.004), KitMesh.xf(Vector3(-0.76, y, 0.022)))
		Lake._box(b, DARK, Vector3(0.075, 0.13, 0.03), Vector3(-0.54, 0.98, 0.0), Vector3(0, 0, 40))
		b.add(IRON, Lake._beam(Vector3(0.03, 0.17, 0.04), 0.006), KitMesh.xf(Vector3(-0.22, 1.0, 0.02)))
		for x: float in [-1.0, -0.08]:
			Lake._box(b, PALE, Vector3(0.09, 1.86, 0.07), Vector3(x, 0.98, 0.03))
		Lake._box(b, PALE, Vector3(1.08, 0.11, 0.08), Vector3(-0.54, 1.9, 0.035))
		Lake._box(b, OLD, Vector3(1.05, 0.09, 0.42), Vector3(-0.54, 0.05, 0.2))
		# the window, a light behind it
		b.add("trim:warm", KitMesh.quad(Vector2(0.74, 0.64)), KitMesh.xf(Vector3(0.7, 1.3, -0.02)))
		for x: float in [0.32, 0.7, 1.08]:
			Lake._box(b, PALE, Vector3(0.075 if x != 0.7 else 0.03, 0.72, 0.06), Vector3(x, 1.3, 0.025))
		for y: float in [0.96, 1.3, 1.65]:
			Lake._box(b, PALE, Vector3(0.86, 0.075 if y != 1.3 else 0.03, 0.07 if y != 0.96 else 0.13), Vector3(0.7, y, 0.03))
		_cap(b, Vector3(0.38, 0.06, 0.07), KitMesh.xf(Vector3(0.7, 0.985, 0.06)))
		# the stovepipe, the lamp on its iron, two rods and a creel
		b.rod(IRON, Vector3(0.75, 2.2, -1.5), Vector3(0.75, 3.35, -1.5), 0.065, 8)
		b.add(IRON, KitMesh.lathe(PackedVector3Array([Vector3(0.13, 0, 1), Vector3(0.0, 0.1, 1)]), 8), KitMesh.xf(Vector3(0.75, 3.42, -1.5)))
		b.tube(IRON, PackedVector3Array([Vector3(0.12, 1.98, 0.03), Vector3(0.12, 2.05, 0.2), Vector3(0.12, 2.0, 0.34)]), 0.012, 5)
		Lake._lantern(b, Vector3(0.12, 1.72, 0.34), true, 1.25)
		for k: int in 2:
			Lake._stick(b, PALE, Vector3(1.36 + k * 0.13, 0, 0.28), Vector3(1.28 + k * 0.1, 2.0 + 0.2 * k, 0.07), 0.013)
		b.add("wood:#a58b69", _loft([_oval(Vector3(1.25, 0, 0.5), Vector3(0.18, 0, 0), Vector3(0, 0, 0.13)), _oval(Vector3(1.25, 0.2, 0.5), Vector3(0.21, 0, 0), Vector3(0, 0, 0.15)), _oval(Vector3(1.25, 0.3, 0.5), Vector3(0.17, 0, 0), Vector3(0, 0, 0.12))]))))
	Lake._lamp_glow(n, Vector3(0.12, 1.83, 0.36), 1.0, 2.1)
	n.add_child(_warm(Vector3(0.12, 1.8, 0.6), 1.3, 5.0))
	return n


# --- The shelter ----------------------------------------------------------------------------------------

const DOME_OUT: float = 2.25
const DOME_IN: float = 1.93
const DOME_Y: float = 0.96          # a little flatter than half a ball
const WAY_W: float = 0.62           # the entrance: half its width; it is 1.17 m high
const WAY_H: float = 0.55
const WAY_Z: float = 3.05
const LAMP_AT := Vector3(-0.75, 0.62, -1.0)

## The snow shelter: a dome of sawn blocks, 4.5 m across, 2.2 m high, its low entrance to +z. Inside there
## are 1.9 m of room round the middle, a bench of snow at the back and a lamp. Child "Door": the blocks
## that close it, seen unless open.
static func shelter(open: bool) -> Node3D:
	var solid: Array = []
	for k: int in 12:
		var a: float = TAU * k / 12.0
		if absf(wrapf(a, -PI, PI)) < 0.3:
			continue
		solid.append(_sbox(Vector3(sin(a) * 2.05, 0.8, cos(a) * 2.05), Vector3(1.12, 1.6, 0.36), Basis(Vector3.UP, a)))
	for s: float in [-1.0, 1.0]:
		solid.append(_sbox(Vector3(s * 0.8, 0.6, 2.55), Vector3(0.32, 1.2, 1.1)))
	if not open:
		solid.append(_sbox(Vector3(0, 0.6, 2.85), Vector3(1.3, 1.2, 0.3)))
	var n: Node3D = _node("Shelter", solid)
	var mat: ShaderMaterial = _once("block", func() -> ShaderMaterial:
		var m := ShaderMaterial.new()
		m.shader = BLOCK
		m.set_shader_parameter("lamp_at", LAMP_AT)
		return m)
	for part: Array in [["Dome", _dome_mesh], ["Door", _door_mesh]]:
		var mi := MeshInstance3D.new()
		mi.name = part[0]
		mi.mesh = _once("shelter:" + str(part[0]), part[1])
		mi.material_override = mat
		mi.visible = part[0] == "Dome" or not open
		n.add_child(mi)
	n.add_child(_kit("shelterkit", func(b: KitMesh.Builder) -> void:
		for k: int in 7:  # drifts against its foot
			var a: float = 0.75 + k * 0.8
			Lake._mound(b, Vector3(sin(a) * 2.3, -0.03, cos(a) * 2.3), 1.05, 0.26 + 0.07 * sin(k * 2.0), 50 + k)
		for s: float in [-1.0, 1.0]:
			Lake._mound(b, Vector3(s * 1.15, -0.02, 2.6), 0.72, 0.24, 60 + int(s))
		# the bench at the back, a hide and a folded blanket on it
		b.add("snow", Lake._beam(Vector3(2.5, 0.34, 0.75), 0.05), KitMesh.xf(Vector3(0.1, 0.17, -1.22)))
		Lake._box(b, "paint:#6b5540", Vector3(1.5, 0.035, 0.66), Vector3(0.35, 0.36, -1.17), Vector3(0, 2, 0), 0.012)
		Lake._box(b, "paint:#7d3b30", Vector3(0.46, 0.09, 0.4), Vector3(0.88, 0.42, -1.2), Vector3(0, 14, 0), 0.03)
		Lake._box(b, "paint:#93513f", Vector3(0.44, 0.05, 0.38), Vector3(0.875, 0.49, -1.2), Vector3(0, 10, 0), 0.02)
		Lake._lantern(b, Vector3(LAMP_AT.x, 0.34, LAMP_AT.z), true, 1.3)))
	var glow := MeshInstance3D.new()  # what falls out of the entrance on the snow
	glow.name = "Spill"
	glow.mesh = Lake._mesh("card_flat", Lake._card.bind(true))
	glow.material_override = (Lake._glow_mat(true, Color(1.0, 0.61, 0.28), 0.42) as Material).duplicate()
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.position = Vector3(0, 0.02, 3.3)
	glow.scale = Vector3(1.15, 1, 1.7)
	n.add_child(glow)
	var l := OmniLight3D.new()
	l.name = "Light"
	l.position = Vector3(-0.4, 0.95, -0.6)
	l.light_color = Color(1.0, 0.66, 0.35)
	l.omni_range = 3.4
	l.omni_attenuation = 1.0
	n.add_child(l)
	set_shelter_light(n, 1.0)
	return n


static func _on_dome(r: float, a: float, up: float) -> Vector3:
	return Vector3(sin(a) * cos(up) * r, sin(up) * r * DOME_Y, cos(a) * cos(up) * r)


static func _dome_mesh() -> ArrayMesh:
	var ice := Hall.IceMesh.new(77)
	const RISE: Array[float] = [0.0, 0.225, 0.44, 0.65, 0.855, 1.055, 1.245, 1.41]
	const COUNT: Array[int] = [17, 17, 16, 14, 11, 9, 5]
	const GAP: float = 0.006
	for c: int in 7:
		var m: int = COUNT[c]
		for k: int in m:
			var a0: float = TAU * (k + 0.5 * (c % 2)) / m + 0.06 * c
			var a1: float = a0 + TAU / m
			var up0: float = RISE[c]
			var up1: float = RISE[c + 1]
			# the entrance is cut out: blocks beside it are shortened, those in it left out
			var door: float = asin(clampf((WAY_W + 0.13 if c < 2 else 0.5) / (DOME_OUT * cos(up0)), 0.0, 1.0)) if up0 < 0.6 else 0.0
			var w0: float = wrapf(a0, -PI, PI)
			var w1: float = w0 + TAU / m
			if door > 0.0 and w1 > -door and w0 < door:
				if w0 < -door - 0.09:
					w1 = -door
				elif w1 > door + 0.09:
					w0 = door
				else:
					continue
			ice.like(ice.rng.randf_range(0.6, 1.0))
			var g: float = GAP / cos(up0)
			var jut: float = ice.rng.randf_range(-0.018, 0.022)
			var tilt: float = ice.rng.randf_range(-0.008, 0.008)
			var face := func(r: float) -> PackedVector3Array:
				return PackedVector3Array([_on_dome(r, w0 + g, up0 + tilt + 0.002), _on_dome(r, w1 - g, up0 - tilt + 0.002), _on_dome(r, w1 - g, up1 - tilt - 0.002), _on_dome(r, w0 + g, up1 + tilt - 0.002)])
			ice.loft(face.call(DOME_OUT + jut), face.call(DOME_IN), 0.02)
	# the last block, set from inside
	ice.like(1.0)
	var cap := func(r: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for k: int in 6:
			out.append(_on_dome(r, TAU * k / 6.0, 1.405))
		return out
	ice.loft(cap.call(DOME_OUT + 0.035), cap.call(DOME_IN), 0.02)
	# the entrance: two rows of arch stones on short posts
	for row: int in 3:
		var z0: float = lerpf(1.58, WAY_Z, row / 3.0) + 0.005
		var z1: float = lerpf(1.58, WAY_Z, (row + 1) / 3.0) - 0.005
		var big: float = 0.03 if row == 2 else 0.0
		for s: float in [-1.0, 1.0]:
			ice.like(ice.rng.randf_range(0.5, 0.9))
			var post := func(z: float) -> PackedVector3Array:
				return PackedVector3Array([Vector3(s * WAY_W, 0, z), Vector3(s * (WAY_W + 0.27 + big), 0, z), Vector3(s * (WAY_W + 0.25 + big), WAY_H - 0.004, z), Vector3(s * WAY_W, WAY_H - 0.004, z)])
			ice.loft(post.call(z1), post.call(z0), 0.02)
		for k: int in 5:
			ice.like(ice.rng.randf_range(0.5, 0.9))
			var a0: float = PI * k / 5.0 + 0.012
			var a1: float = PI * (k + 1) / 5.0 - 0.012
			var out: float = WAY_W + 0.25 + big + (0.05 if k == 2 else 0.0)
			var stone := func(z: float) -> PackedVector3Array:
				return PackedVector3Array([Vector3(cos(a0) * WAY_W, WAY_H + sin(a0) * WAY_W, z), Vector3(cos(a0) * out, WAY_H + sin(a0) * out, z), Vector3(cos(a1) * out, WAY_H + sin(a1) * out, z), Vector3(cos(a1) * WAY_W, WAY_H + sin(a1) * WAY_W, z)])
			ice.loft(stone.call(z1), stone.call(z0), 0.02)
	return ice.commit()


static func _door_mesh() -> ArrayMesh:
	var ice := Hall.IceMesh.new(5)
	ice.like(1.0)
	ice.upright(Vector3(0.6, 0.52, 0.26), Vector3(-0.31, 0.0, 2.8), 0.99, 0.035)
	ice.upright(Vector3(0.6, 0.5, 0.26), Vector3(0.31, 0.0, 2.82), 0.99, 0.035)
	ice.upright(Vector3(0.98, 0.42, 0.26), Vector3(0.02, 0.53, 2.8), 0.86, 0.035)
	ice.upright(Vector3(0.5, 0.17, 0.24), Vector3(-0.02, 0.96, 2.81), 0.6, 0.03)
	return ice.commit()


## The lamp inside: 0 dark .. 1; it shows in the joints of the blocks and on the snow before the entrance.
static func set_shelter_light(node: Node3D, k: float) -> void:
	k = clampf(k, 0.0, 1.0)
	for nm: String in ["Dome", "Door"]:
		(node.get_node(nm) as MeshInstance3D).set_instance_shader_parameter("lamp", k)
	var shut: bool = (node.get_node("Door") as Node3D).visible
	var l := node.get_node("Light") as OmniLight3D
	l.light_energy = 1.5 * k
	l.visible = k > 0.01
	var spill := node.get_node("Spill") as MeshInstance3D
	spill.visible = k > 0.01 and not shut
	(spill.material_override as ShaderMaterial).set_shader_parameter("power", 0.42 * k)


# --- The fiddle -----------------------------------------------------------------------------------------

static func _case_outline(grow: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	# along x: the neck's end at -x, the body at +x
	for p: Vector2 in [Vector2(-0.5, 0.075), Vector2(-0.47, 0.105), Vector2(-0.12, 0.13), Vector2(0.0, 0.17), Vector2(0.3, 0.19), Vector2(0.43, 0.17), Vector2(0.48, 0.1)]:
		out.append(p + Vector2(signf(p.x) * grow, grow))
	for i: int in range(6, -1, -1):
		out.append(Vector2(out[i].x, -out[i].y))
	return out


## The old case, a metre long, its front to +z; open: the fiddle in it, with three strings, bow and rosin.
## Child "Lid" turns about x at the hinge: set_case(node, 0..1).
static func fiddle_case(open: bool) -> Node3D:
	var n: Node3D = _node("FiddleCase", [_sbox(Vector3(0, 0.1, 0), Vector3(1.0, 0.2, 0.42))])
	n.add_child(_kit("case", func(b: KitMesh.Builder) -> void:
		const HIDE := "paint:#4a3b32"
		const FELT := "paint:#7a3a48"
		var o: PackedVector2Array = _ccw(_case_outline(0.0))
		var inner: PackedVector2Array = _ccw(_case_outline(-0.018))
		var g := Geo.new()
		g.wall(_at_y(o, 0.0), _at_y(o, 0.125), Color(0.3, 0.7, 0.5), Color(0.6, 1, 0.5), 0.0)
		g.wall(_at_y(o, 0.125), _at_y(inner, 0.125), Color(1, 1, 0.5), Color(1, 1, 0.5), 30.0)
		b.add(HIDE, [g.v, g.n, g.c, g.uv, g.idx])
		var f := Geo.new()
		f.wall(_at_y(inner, 0.125), _at_y(inner, 0.03), Color(0, 0.9, 0.5), Color(0, 0.5, 0.5), 0.0)
		for i: int in f.n.size():
			f.n[i] = -f.n[i]
		f.idx.reverse()
		f.lid(_at_y(inner, 0.03), Color(0, 0.75, 0.5))
		b.add(FELT, [f.v, f.n, f.c, f.uv, f.idx])
		for x: float in [-0.25, 0.25]:
			Lake._box(b, "steel", Vector3(0.05, 0.05, 0.012), Vector3(x, 0.1, 0.187 if x > 0.0 else 0.124), Vector3(0, 6.0 if x < 0.0 else -4.0, 0), 0.003)
		b.tube("paint:#4a3325", PackedVector3Array([Vector3(-0.08, 0.06, 0.14), Vector3(-0.07, 0.065, 0.19), Vector3(0.06, 0.065, 0.2), Vector3(0.075, 0.06, 0.165)]), 0.011, 5)
		_fiddle(b, KitMesh.xf(Vector3(0.03, 0.05, 0)))
		# the bow along the back, the rosin in its paper
		b.rod("paint:#5b2f1c", Vector3(-0.38, 0.1, -0.09), Vector3(0.12, 0.1, -0.125), 0.006, 5)
		Lake._slat(b, "paint:#d8d2c0", Vector3(0.48, 0.003, 0.008), Vector3(-0.13, 0.092, -0.096), Vector3(0, 4, 0))
		Lake._box(b, "paint:#c9b78e", Vector3(0.075, 0.02, 0.055), Vector3(-0.28, 0.045, 0.075), Vector3(0, 12, 0), 0.003)
		Lake._box(b, "paint:#a4571a", Vector3(0.05, 0.026, 0.036), Vector3(-0.28, 0.064, 0.075), Vector3(0, 12, 0), 0.006)))
	var lid := Node3D.new()
	lid.name = "Lid"
	lid.position = Vector3(0, 0.125, -0.15)
	lid.add_child(_kit("caselid", func(b: KitMesh.Builder) -> void:
		var o: PackedVector2Array = _ccw(_case_outline(0.004))
		var g := Geo.new()
		g.wall(_at_y(_ccw(_case_outline(-0.013)), 0.004), _at_y(o, 0.002), Color(0.8, 0.9, 0.5), Color(1, 1, 0.5), -40.0)
		g.wall(_at_y(o, 0.002), _at_y(o, 0.05), Color(0.8, 0.9, 0.5), Color(0.2, 1, 0.5), 0.0)
		g.wall(_at_y(o, 0.05), _at_y(o, 0.075, -0.035), Color(1, 1, 0.5), Color(0.6, 1, 0.5), 1.2)
		g.lid(_at_y(o, 0.075, -0.035), Color(0, 1, 0.5))
		b.add("paint:#4a3b32", [g.v, g.n, g.c, g.uv, g.idx], KitMesh.xf(Vector3(0, 0, 0.15)))
		var f: Array = _plate(_case_outline(-0.012), 0.004, 0.02, 0.002)
		b.add("paint:#7a3a48", f, KitMesh.xf(Vector3(0, 0, 0.15)))
		for x: float in [-0.2, 0.3]:
			Lake._box(b, "steel", Vector3(0.05, 0.02, 0.012), Vector3(x, 0.012, 0.277 if x < 0.0 else 0.342), Vector3.ZERO, 0.003)))
	n.add_child(lid)
	set_case(n, 1.0 if open else 0.0)
	return n


static func set_case(node: Node3D, k: float) -> void:
	(node.get_node("Lid") as Node3D).rotation.x = -deg_to_rad(108.0) * smoothstep(0.0, 1.0, k)


## The fiddle on its back, scroll at -x.
static func _fiddle(b: KitMesh.Builder, t: Transform3D) -> void:
	const WOOD := "paint:#93481c"
	const EBONY := "paint:#17130f"
	var o := PackedVector2Array()
	for p: Vector2 in [Vector2(0.0, 0.03), Vector2(0.012, 0.075), Vector2(0.055, 0.1), Vector2(0.105, 0.092), Vector2(0.135, 0.07), Vector2(0.17, 0.062), Vector2(0.205, 0.075), Vector2(0.235, 0.112), Vector2(0.3, 0.128), Vector2(0.355, 0.105), Vector2(0.38, 0.05)]:
		o.append(p)
	for i: int in range(10, -1, -1):
		o.append(Vector2(o[i].x, -o[i].y))
	b.add("paint:#6d3314", _plate(o, 0.0, 0.034, 0.002), t)
	var small := PackedVector2Array()
	for p: Vector2 in o:
		small.append((p - Vector2(0.19, 0)) * 1.03 + Vector2(0.19, 0))
	b.add(WOOD, _plate(small, 0.034, 0.05, 0.011), t)
	Lake._box(b, WOOD, Vector3(0.24, 0.024, 0.026), t * Vector3(-0.1, 0.042, 0))
	Lake._box(b, EBONY, Vector3(0.36, 0.01, 0.03), t * Vector3(-0.03, 0.062, 0), Vector3(0, 0, 1.5), 0.003)
	Lake._box(b, WOOD, Vector3(0.09, 0.03, 0.028), t * Vector3(-0.25, 0.038, 0), Vector3(0, 0, 8))
	b.add(WOOD, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.024, 0, 1), Vector3(0.026, 0.02, 0), Vector3(0.024, 0.04, 1), Vector3(0, 0.04, 0)]), 10), t * KitMesh.xf(Vector3(-0.305, 0.035, -0.02), Vector3(90, 0, 0)))
	for k: int in 4:
		var s: float = 1.0 if k % 2 == 0 else -1.0
		var x: float = -0.22 - k * 0.017
		b.rod(EBONY, t * Vector3(x, 0.042, 0), t * Vector3(x, 0.046, s * 0.052), 0.005, 5)
	for s: float in [-1.0, 1.0]:  # the sound holes
		b.tube(EBONY, PackedVector3Array([t * Vector3(0.135, 0.051, s * 0.032), t * Vector3(0.15, 0.0515, s * 0.04), t * Vector3(0.19, 0.0515, s * 0.048), t * Vector3(0.205, 0.051, s * 0.058)]), 0.0035, 4)
	Lake._box(b, "paint:#c39a63", Vector3(0.006, 0.034, 0.046), t * Vector3(0.18, 0.066, 0), Vector3.ZERO, 0.002)
	Lake._box(b, EBONY, Vector3(0.1, 0.012, 0.036), t * Vector3(0.315, 0.062, 0), Vector3(0, 0, -6), 0.004)
	for k: int in 3:  # three of its four strings
		var z: float = -0.015 + k * 0.01
		b.rod("steel", t * Vector3(-0.21, 0.066, z * 0.7), t * Vector3(0.18, 0.084, z), 0.0016, 4)
		b.rod("steel", t * Vector3(0.18, 0.084, z), t * Vector3(0.28, 0.069, z * 0.8), 0.0016, 4)
	b.tube("steel", PackedVector3Array([t * Vector3(-0.27, 0.05, 0.01), t * Vector3(-0.2, 0.085, 0.045), t * Vector3(-0.14, 0.06, 0.07), t * Vector3(-0.16, 0.05, 0.03)]), 0.0016, 4)  # the fourth


# --- Round the edge -------------------------------------------------------------------------------------

## Drift ridges, ice shards and leaning posts round a field, never nearer its middle than radius - 2.5.
static func dress(radius: float, seed: int) -> Node3D:
	var n: Node3D = _node("Edge")
	var solid: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var ridges := Geo.new()
	var count: int = roundi(radius * 1.7)
	var turn: float = rng.randf() * TAU
	for i: int in count:
		var a: float = turn + TAU * (i + rng.randf_range(-0.3, 0.3)) / count
		_sastruga(ridges, a, radius, rng)
	var mi := MeshInstance3D.new()
	mi.name = "Ridges"
	mi.mesh = ridges.commit()
	mi.material_override = _snow_prop(0.12)
	n.add_child(mi)
	for i: int in 5:
		var a: float = turn + 0.4 + TAU * (i + rng.randf_range(-0.25, 0.25)) / 5.0
		var s := MeshInstance3D.new()
		s.name = "Shards%d" % i
		s.mesh = Lake._mesh("shards%d" % (i % 3), Lake._build_shards.bind(i % 3))
		var big: float = rng.randf_range(0.7, 1.05)
		s.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * big), Vector3(cos(a), 0, sin(a)) * (radius - 0.5))
		n.add_child(s)
		solid.append(_sbox(s.position + Vector3(0, 0.35, 0), Vector3(1.1, 0.7, 1.1) * big))
	for i: int in 7:
		var a: float = turn + 0.1 + TAU * (i + rng.randf_range(-0.2, 0.2)) / 7.0
		var p := MeshInstance3D.new()
		p.name = "Post%d" % i
		p.mesh = _once("post", func() -> Mesh: return Lake._build_marker())
		p.transform = Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf() * TAU, rng.randf_range(-0.22, 0.22))), Vector3(cos(a), 0, sin(a)) * (radius - 0.4))
		n.add_child(p)
		solid.append(_sbox(p.position + Vector3(0, 1.0, 0), Vector3(0.24, 2.0, 0.24)))
	n.set_meta("solid", solid)
	return n


## One ridge the wind has cut: long and low to windward, steep and undercut in the lee.
static func _sastruga(g: Geo, a: float, radius: float, rng: RandomNumberGenerator) -> void:
	const L := 7
	const W := 4
	var ln: float = rng.randf_range(1.8, 4.4)
	var wd: float = rng.randf_range(0.7, 1.6)
	var hi: float = rng.randf_range(0.16, 0.42)
	var yaw: float = atan2(LEE.y, LEE.x) + rng.randf_range(-0.3, 0.3)
	var along := Vector2(cos(yaw), sin(yaw))
	var across := Vector2(-along.y, along.x)
	var at: Vector2 = Vector2(cos(a), sin(a)) * (radius + rng.randf_range(-0.9, 0.9))
	var pts := PackedVector3Array()
	for turn: int in 2:
		pts.clear()
		var near: float = INF
		for i: int in L + 1:
			var u: float = float(i) / L
			for j: int in W + 1:
				var w: float = float(j) / W * 2.0 - 1.0
				var body: float = sin(PI * pow(u, 1.7)) * pow(maxf(1.0 - w * w, 0.0), 0.8)
				var bend: float = 0.2 * sin(u * 4.0 + a * 9.0)
				var q: Vector2 = at + along * (u - 0.5 + 0.12 * body) * ln + across * (w * wd * 0.5 * (0.5 + 0.7 * sin(PI * clampf(u, 0.08, 0.92))) + bend)
				pts.append(Vector3(q.x, hi * body * (1.0 + 0.25 * sin(j * 2.3 + i * 1.1 + a)) - 0.03, q.y))
				near = minf(near, q.length())
		if near >= radius - 2.4:
			break
		at += at.normalized() * (radius - 2.4 - near + 0.05)
	var base: int = g.v.size()
	for i: int in L + 1:
		for j: int in W + 1:
			var p := func(x: int, y: int) -> Vector3: return pts[clampi(x, 0, L) * (W + 1) + clampi(y, 0, W)]
			var nn: Vector3 = (p.call(i + 1, j) - p.call(i - 1, j)).cross(p.call(i, j + 1) - p.call(i, j - 1))
			g.vert(pts[i * (W + 1) + j], nn if nn.y > 0.0 else -nn, Color(1, smoothstep(-0.12, 0.2, pts[i * (W + 1) + j].y), 1))
	for i: int in L:
		for j: int in W:
			var q: int = base + i * (W + 1) + j
			g.tri(q, q + 1, q + W + 2)
			g.tri(q, q + W + 2, q + W + 1)


## Triangles in a thing, its children too; a MultiMesh counts one of its instances.
static func triangles(n: Node) -> int:
	var sum: int = 0
	var m: Mesh = null
	if n is MeshInstance3D:
		m = (n as MeshInstance3D).mesh
	elif n is MultiMeshInstance3D:
		m = (n as MultiMeshInstance3D).multimesh.mesh
	if m != null:
		@warning_ignore("integer_division")
		sum = m.get_faces().size() / 3
	for c: Node in n.get_children():
		sum += triangles(c)
	return sum
