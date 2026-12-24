extends RefCounted
## Thaw Springs' taps, gauges and pipe (baths.gd), built with the kit the base itself is made of. A stand's
## own space: Lumi stands on -z and looks along +z over the bath; his left hand (+x) has the hot tap.

const TideKit := preload("res://planet/planets/tidewell/tide_props.gd")
const WHEEL_X: float = 0.85
const WHEEL_Y: float = 1.18
const WHEEL_Z: float = -0.34  # the wheel's face, in front of its post
const SPOUT := Vector3(0.85, 1.0, 1.05)  # where the water leaves the hot tap (cold: -x)
const BOARD := Vector3(-2.75, 0.0, 0.1)
const BOARD_YAW: float = PI + 0.3  # its face looks back at Lumi and a little inward
const SLOT_X: float = 0.44
const SLOT_Y: float = 0.86  # mark 0
const MARK_M: float = 0.145
const BRASS := "paint:#8a6530"
const HOT := "paint:#b5382a"
const COLD := "paint:#2f6fa8"
const STEM_UP: float = 0.085  # the stem rises this much a click

static var _mats: Dictionary = {}


static func _new(seed_: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, TideKit.PALETTES["rime"], "restored")


static func _done(b: KitMesh.Builder, far: float = 120.0) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, "restored", true)
	mi.visibility_range_end = far
	return mi


## The two taps, the pipe that joins them, and the gauge board. from_ground: the hot tap has its own pipe
## in the ground; else its water comes along the pipe behind the board. words: hot, cold, heat, water.
static func stand(k: int, want_heat: int, want_water: int, from_ground: bool, words: PackedStringArray) -> Node3D:
	var root := Node3D.new()
	var b := _new(40 + k)
	var o := Vector3.ZERO
	var bs := Basis()
	for side: float in [1.0, -1.0]:
		var paint: String = HOT if side > 0.0 else COLD
		var x: float = side * WHEEL_X
		if side < 0.0 or from_ground:
			TideKit.pipe(b, o, bs, Vector3(x, -0.3, 0), Vector3(x, WHEEL_Y, 0), 0.1, paint, 14)
			TideKit.pipe(b, o, bs, Vector3(x, 0.02, 0), Vector3(x, 0.1, 0), 0.19, "steel", 14)
		else:
			TideKit.pipe(b, o, bs, Vector3(x, 0.42, 0), Vector3(x, WHEEL_Y, 0), 0.1, paint, 14)
			TideKit.pipe(b, o, bs, Vector3(x, -0.3, 0), Vector3(x, 0.42, 0), 0.06, "steel", 10)
		# The valve's body, its neck toward Lumi, and the bonnet the stem rises from.
		b.add(BRASS, KitMesh.lathe(PackedVector3Array([Vector3(0, -0.17, 0), Vector3(0.13, -0.16, 0.5), Vector3(0.19, -0.06, 0), Vector3(0.19, 0.06, 0), Vector3(0.13, 0.16, 0.5), Vector3(0.09, 0.2, 0), Vector3(0.09, 0.26, 0.5), Vector3(0, 0.26, 0)]), 18), Transform3D(bs, Vector3(x, WHEEL_Y, 0)))
		TideKit.pipe(b, o, bs, Vector3(x, WHEEL_Y, -0.1), Vector3(x, WHEEL_Y, -0.29), 0.075, BRASS, 12)
		# The spout, out over the rim.
		b.tube(BRASS, PackedVector3Array([Vector3(x, WHEEL_Y, 0.08), Vector3(x, WHEEL_Y, 0.5), Vector3(x, WHEEL_Y + 0.02, 0.9), Vector3(x, SPOUT.y + 0.05, SPOUT.z)]), 0.085, 14, 0.16)
		TideKit.pipe(b, o, bs, Vector3(x, SPOUT.y - 0.02, SPOUT.z), Vector3(x, SPOUT.y + 0.06, SPOUT.z), 0.115, BRASS, 14)
		# A name plate under the wheel.
		TideKit.box(b, o, bs, Vector3(x, 0.6, -0.13), Vector3(0.58, 0.24, 0.05), paint, Vector3.ZERO, 0.02)
		TideKit.box(b, o, bs, Vector3(x, 0.6, -0.115), Vector3(0.64, 0.3, 0.04), "steel", Vector3.ZERO, 0.02)
	# One low steel bar holds both posts and the board together.
	TideKit.pipe(b, o, bs, Vector3(WHEEL_X, 0.3, 0.0), Vector3(BOARD.x + 0.2, 0.3, 0.05), 0.045, "steel", 8)
	_board(b)
	root.add_child(_done(b))
	root.add_child(_face(want_heat, want_water))
	var plates: Array = [[words[0], WHEEL_X], [words[1], -WHEEL_X]]
	for p: Array in plates:
		root.add_child(_label(str(p[0]), 58, Transform3D(Basis(Vector3.UP, PI), Vector3(float(p[1]), 0.6, -0.16)), 0.54))
	var bf: Transform3D = board_xf()
	for p: Array in [[words[2], -SLOT_X], [words[3], SLOT_X]]:
		root.add_child(_label(str(p[0]), 58, bf * Transform3D(Basis(), Vector3(float(p[1]), 0.64, 0.085)), 0.8, Color(0.14, 0.18, 0.24)))
	return root


static func board_xf() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, BOARD_YAW), BOARD)


static func mark_y(mark: float) -> float:
	return SLOT_Y + clampf(mark, 0.0, 8.0) * MARK_M


## A white enamel board on two posts: heat on the left, water on the right, nine marks each (_face).
static func _board(b: KitMesh.Builder) -> void:
	var t: Transform3D = board_xf()
	var o: Vector3 = t.origin
	var bs: Basis = t.basis
	for x: float in [-0.78, 0.78]:
		TideKit.pipe(b, o, bs, Vector3(x, -0.3, -0.06), Vector3(x, 2.4, -0.06), 0.055, "wood:#664a33", 8)
	TideKit.box(b, o, bs, Vector3(0, 1.4, 0), Vector3(1.86, 1.92, 0.08), "paint:#33424f", Vector3.ZERO, 0.03)
	TideKit.box(b, o, bs, Vector3(0, 1.4, 0.03), Vector3(1.76, 1.82, 0.06), "paint:#c9d0d1", Vector3.ZERO, 0.02)
	# A little ridged roof keeps the snow off.
	TideKit.box(b, o, bs, Vector3(0, 2.44, 0.05), Vector3(2.0, 0.07, 0.42), "wood:#8f6a47", Vector3(8, 0, 0), 0.02)
	TideKit.box(b, o, bs, Vector3(0, 2.5, 0.04), Vector3(1.94, 0.09, 0.38), "snow", Vector3(8, 0, 0), 0.04)
	for x: float in [-SLOT_X, SLOT_X]:
		TideKit.pipe(b, o, bs, Vector3(x, 2.17, 0.05), Vector3(x, 2.17, 0.085), 0.085, "dark_steel", 16)


## The enamel itself: marks, slots and green bands, clean lines without the kit's wear.
static func _face(want_heat: int, want_water: int) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ink := Color(0.13, 0.17, 0.21)
	_quad(st, Vector3(0, 1.4, 0.064), Vector2(1.72, 1.78), Color(0.8, 0.83, 0.82))
	_quad(st, Vector3(0, 1.44, 0.066), Vector2(0.018, 1.5), Color(0.5, 0.56, 0.6))
	for c: Array in [[-SLOT_X, want_heat], [SLOT_X, want_water]]:
		var x: float = c[0]
		_quad(st, Vector3(x, mark_y(float(c[1])), 0.067), Vector2(0.72, MARK_M * 1.02), Color(0.13, 0.55, 0.26))
		for m: int in 9:
			for sd: float in [-1.0, 1.0]:
				_quad(st, Vector3(x + sd * (0.175 if m % 4 == 0 else 0.155), mark_y(m), 0.069), Vector2(0.13 if m % 4 == 0 else 0.09, 0.017), ink)
		_quad(st, Vector3(x, mark_y(4.0), 0.071), Vector2(0.17, MARK_M * 8.0 + 0.16), ink)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.45
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	mi.transform = board_xf()
	return mi


static func _quad(st: SurfaceTool, at: Vector3, size: Vector2, color: Color) -> void:
	var h: Vector2 = size * 0.5
	st.set_color(color)
	for v: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		st.add_vertex(at + Vector3(v.x * h.x, v.y * h.y, 0))


static func _label(text: String, size: int, at: Transform3D, wide: float, ink: Color = Color(0.95, 0.96, 0.96)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.outline_size = 0
	l.modulate = ink
	l.pixel_size = 0.0028
	l.pixel_size = minf(0.0028, wide / maxf(1.0, l.font_size * 0.62 * text.length()))
	l.transform = at
	l.shaded = true
	l.double_sided = false
	l.visibility_range_end = 45.0
	return l


## A brass wheel; it turns round its own z.
static func wheel(hot: bool) -> MeshInstance3D:
	var b := _new(51 if hot else 52)
	const R := 0.33
	var ring := PackedVector3Array()
	for i: int in 29:
		var a: float = TAU * i / 28.0
		ring.append(Vector3(cos(a), sin(a), 0) * R)
	b.tube(BRASS, ring, 0.036, 8)
	for i: int in 5:
		var a: float = TAU * i / 5.0 + 0.3
		b.rod(BRASS, Vector3.ZERO, Vector3(cos(a), sin(a), 0) * R, 0.022, 6)
	TideKit.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 0, -0.045), Vector3(0, 0, 0.05), 0.085, HOT if hot else COLD, 14)
	TideKit.pipe(b, Vector3.ZERO, Basis(), Vector3(0, R, -0.14), Vector3(0, R, 0.0), 0.04, HOT if hot else COLD, 10)  # the grip
	return _done(b, 90.0)


## The stem that rises out of a valve as it opens, a ring for each click.
static func stem(hot: bool, most: int) -> MeshInstance3D:
	var b := _new(53)
	var ln: float = STEM_UP * most
	TideKit.pipe(b, Vector3.ZERO, Basis(), Vector3(0, -ln, 0), Vector3(0, 0, 0), 0.05, HOT if hot else COLD, 12)
	for i: int in most:
		TideKit.pipe(b, Vector3.ZERO, Basis(), Vector3(0, -STEM_UP * i - 0.022, 0), Vector3(0, -STEM_UP * i + 0.006, 0), 0.058, "paint:#eef1f1", 12)
	return _done(b, 90.0)


static func plain(color: Color, glow: float = 0.0) -> StandardMaterial3D:
	var key: String = "%s_%.1f" % [color.to_html(), glow]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = 0.5
		if glow > 0.0:
			m.emission_enabled = true
			m.emission = color
			m.emission_energy_multiplier = glow
		_mats[key] = m
	return _mats[key]


## What moves on the board: a column that fills from below (its own y 0 to 1) and the marker on top.
static func column(color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.1, 1.0, 0.03)
	mi.mesh = box
	mi.material_override = plain(color, 0.25)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 70.0
	return mi


## heat: a needle across the marks. water: a red and white float.
static func marker(water: bool) -> MeshInstance3D:
	var b := _new(55)
	if water:
		b.add("paint:#eef1f1", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.1, 0), Vector3(0.075, -0.075, 0.2), Vector3(0.11, 0, 0.2), Vector3(0.11, 0.004, 0)]), 16), Transform3D())
		b.add("paint:#d8472e", KitMesh.lathe(PackedVector3Array([Vector3(0.11, 0.0, 0), Vector3(0.108, 0.02, 0.2), Vector3(0.075, 0.078, 0.2), Vector3(0, 0.1, 0)]), 16), Transform3D())
	else:
		TideKit.box(b, Vector3.ZERO, Basis(), Vector3(0, 0, 0.01), Vector3(0.52, 0.045, 0.03), "paint:#1d262e", Vector3.ZERO, 0.01)
		TideKit.pipe(b, Vector3.ZERO, Basis(), Vector3(0, 0, 0.0), Vector3(0, 0, 0.045), 0.07, "paint:#d8472e", 14)
	return _done(b, 90.0)


## The little lens over a gauge: green once its needle is in the band.
static func lens() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.062
	disc.bottom_radius = 0.062
	disc.height = 0.03
	disc.radial_segments = 16
	disc.rings = 1
	mi.mesh = disc
	mi.rotation.x = PI * 0.5
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 90.0
	return mi


static func stream(mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.075
	cyl.bottom_radius = 0.095
	cyl.height = 1.0
	cyl.radial_segments = 12
	cyl.rings = 3
	cyl.cap_top = false
	cyl.cap_bottom = false
	mi.mesh = cyl
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 60.0
	return mi


## The red pipe from one bath to the next stand's hot tap: up out of the water, over a robot's head, down
## behind the gauge board and along the rim. All points in the parent's own space. legs: where it is held up.
static func draw_pipe(root: Node3D, from: Vector3, over: Array[Vector3], to: Array[Vector3], legs: Array[Vector3]) -> void:
	var b := _new(61)
	var pts := PackedVector3Array([from - Vector3(0, 0.55, 0), over[0]])
	pts.append(over[1])
	for p: Vector3 in to:
		pts.append(p)
	KitProps.pipe_run(b, Transform3D(), pts, 0.1, HOT, false)
	b.add("steel", KitMesh.bevel_cylinder(0.17, 0.12, 0.02, 14), Transform3D(Basis(), from + Vector3(0, 0.35, 0)))
	for p: Vector3 in legs:  # a saddle and two splayed legs under each bend
		var side: Vector3 = (over[1] - over[0]).cross(Vector3.UP).normalized()
		for sd: float in [-1.0, 1.0]:
			b.rod("wood:#664a33", p + side * sd * 0.5 - Vector3(0, p.y + 0.5, 0), p - Vector3(0, 0.1, 0) + side * sd * 0.05, 0.05, 6)
	for s: float in [0.12, 0.5, 0.88]:  # straps
		var at: Vector3 = over[0].lerp(over[1], s)
		var along: Vector3 = (over[1] - over[0]).normalized()
		b.rod("steel", at - along * 0.05, at + along * 0.05, 0.125, 12)
	root.add_child(_done(b, 140.0))


## The steam over a bath: `n` quads in one mesh; baths_steam.gdshader moves them.
static func steam(n: int, reach: Vector2) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in n:
		st.set_color(Color((i + 0.5) / n, 0, 0))
		for uv: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(uv)
			st.add_vertex(Vector3(uv.x, 0, uv.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://planet/planets/rime/jobs/baths_steam.gdshader")
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-reach.x - 2.0, -0.5, -reach.y - 2.0), Vector3(reach.x * 2.0 + 4.0, 5.5, reach.y * 2.0 + 4.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 140.0
	mi.set_instance_shader_parameter("reach", reach)
	mi.visible = false
	return mi


## The duck, `size` metres long, on its own middle; its nose along +z or so.
static func duck(size: float) -> Node3D:
	var root := Node3D.new()
	var id: String = "rubber_duck_toy"
	if not AssetLib.has_model(id):
		return root
	var mi := MeshInstance3D.new()
	mi.mesh = AssetLib.model_mesh_lite(id, 4000)
	var box: AABB = AssetLib.model_aabb(id)
	var s: float = size / maxf(box.size.x, box.size.z)
	mi.scale = Vector3.ONE * s
	mi.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * s
	mi.visibility_range_end = 110.0
	root.add_child(mi)
	return root
