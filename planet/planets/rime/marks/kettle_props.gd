extends RefCounted
## What the things of the Kettle Cup are built from (kettle_mark.gd): the kettle in every base's own colors, its
## hat, painted rings, a strip of ice, chalk words. Y up; a kettle's foot at the origin, its spout along +X.

const Road := preload("res://planet/planets/rime/jobs/roadmen_props.gd")

const SIZE: float = 1.3  # a playing kettle: somewhat bigger than one for the stove
## Base (its site number) -> [the kettle, the tape round its handle].
const TEAMS: Dictionary = {
	0: ["#d9772e", "#f3ead6"], 1: ["#d98c98", "#f5f2ec"], 2: ["#f0b429", "#2a2f36"], 3: ["#2c4f7c", "#f4d27a"],
	4: ["#b8683c", "#2a2f36"], 5: ["#3a4048", "#d9772e"], 6: ["#5e8c4a", "#f3ead6"], 8: ["#2f8f8a", "#b5392f"],
	10: ["#e9dfc6", "#b5392f"], 13: ["#8fb5c9", "#22344d"], 14: ["#e6edf2", "#3f7fb0"], 15: ["#8b949c", "#f0b429"],
}
const CHALK := Color(0.95, 0.95, 0.9)
const TOP: float = 0.345          # the lid's knob, before SIZE
const NECK: float = 0.262         # where a hat sits

static var _ice: StandardMaterial3D


static func paint(site: int) -> String:
	return "paint:" + str(TEAMS[site][0])


static func tape(site: int) -> String:
	return "paint:" + str(TEAMS[site][1])


## A tube through points of t's own space.
static func tube(b: KitMesh.Builder, key: String, t: Transform3D, pts: Array[Vector3], r: float, sides: int = 8) -> void:
	var out := PackedVector3Array()
	for p: Vector3 in pts:
		out.append(t * p)
	b.tube(key, out, r * t.basis.get_scale().x, sides)


static func turned(b: KitMesh.Builder, key: String, t: Transform3D, profile: Array[Vector3], sides: int = 18) -> void:
	b.add(key, KitMesh.lathe(PackedVector3Array(profile), sides), t)


static func arch(from: float, to: float, steps: int, w: float = 0.165, h: float = 0.235, y: float = 0.25) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for k: int in steps + 1:
		var a: float = lerpf(from, to, float(k) / steps)
		out.append(Vector3(cos(a) * w, y + sin(a) * h, 0.0))
	return out


## One team's kettle. The handle stands over the lid, with tape round it for the grip.
static func kettle(b: KitMesh.Builder, site: int, t: Transform3D = Transform3D.IDENTITY, lid: bool = true) -> void:
	var color: String = paint(site)
	turned(b, color, t, [Vector3(0, 0.004, 0), Vector3(0.17, 0.004, 0), Vector3(0.2, 0.027, 0), Vector3(0.215, 0.09, 0),
		Vector3(0.195, 0.18, 0), Vector3(0.14, 0.25, 0), Vector3(0.108, 0.264, 0), Vector3(0.096, 0.25, 0), Vector3(0, 0.25, 0)])
	turned(b, tape(site), t, [Vector3(0.2145, 0.075, 0), Vector3(0.2185, 0.082, 0), Vector3(0.2185, 0.104, 0), Vector3(0.2125, 0.112, 0)])
	tube(b, color, t, [Vector3(0.15, 0.1, 0), Vector3(0.235, 0.14, 0), Vector3(0.275, 0.22, 0), Vector3(0.325, 0.265, 0)], 0.032)
	tube(b, "steel", t, arch(0.08, PI - 0.08, 12), 0.012, 6)
	tube(b, tape(site), t, arch(1.05, PI - 1.05, 5), 0.024, 8)
	if lid:
		kettle_lid(b, site, t)


static func kettle_lid(b: KitMesh.Builder, site: int, t: Transform3D = Transform3D.IDENTITY) -> void:
	turned(b, paint(site), t, [Vector3(0.112, 0.262, 0), Vector3(0.112, 0.274, 0), Vector3(0.06, 0.298, 0), Vector3(0, 0.302, 0)])
	turned(b, "paint:#2a2f36", t, [Vector3(0.012, 0.3, 0), Vector3(0.028, 0.322, 0), Vector3(0.016, 0.343, 0), Vector3(0, TOP, 0)], 10)


## A kettle of its own that can be moved: its node's origin is its foot.
static func loose(site: int, parent: Node3D, size: float = SIZE) -> Node3D:
	var n := Node3D.new()
	n.name = "Kettle"
	parent.add_child(n)
	var b: KitMesh.Builder = Road.kit(300 + site)
	kettle(b, site, Transform3D(Basis.from_scale(Vector3.ONE * size), Vector3.ZERO))
	Road.shown(b, n)
	return n


## A knitted hat for a kettle: bands of wool and a bobble. Its brim at the origin.
static func hat(b: KitMesh.Builder, site: int, t: Transform3D = Transform3D.IDENTITY) -> void:
	var main: String = paint(site)
	var other: String = tape(site)
	turned(b, other, t, [Vector3(0.15, -0.03, 0), Vector3(0.178, -0.02, 0), Vector3(0.182, 0.02, 0), Vector3(0.166, 0.045, 0)], 16)
	turned(b, main, t, [Vector3(0.166, 0.04, 0), Vector3(0.163, 0.085, 0)], 16)
	turned(b, other, t, [Vector3(0.163, 0.085, 0), Vector3(0.143, 0.13, 0)], 16)
	turned(b, main, t, [Vector3(0.143, 0.13, 0), Vector3(0.1, 0.172, 0), Vector3(0.03, 0.194, 0), Vector3(0, 0.196, 0)], 16)
	b.add(other, KitMesh.lathe(PackedVector3Array([Vector3(0, 0.18, 0), Vector3(0.04, 0.192, 0), Vector3(0.054, 0.226, 0), Vector3(0.036, 0.262, 0), Vector3(0, 0.272, 0)]), 9), t)


## The hat on a kettle's lid, under its handle's arch.
static func hat_on(kettle_node: Node3D, site: int) -> MeshInstance3D:
	var b: KitMesh.Builder = Road.kit(330 + site)
	hat(b, site, Transform3D(Basis.from_scale(Vector3(0.98, 0.72, 0.98) * SIZE), Vector3(0, NECK * SIZE, 0)))
	var mi: MeshInstance3D = Road.shown(b, kettle_node)
	mi.name = "Hat"
	return mi


## A flat painted ring on the ice, r0 to r1 metres (r0 0: a disc).
static func ring(b: KitMesh.Builder, key: String, t: Transform3D, r0: float, r1: float, sides: int = 32) -> void:
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r1, 0, 0), Vector3(r0, 0, 0)]), sides), t, 0.5, 0.0)


## Words painted or chalked on something, facing +Z: at most `high` metres a line and `wide` metres long.
static func words(text: String, high: float, wide: float, ink: Color = CHALK) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.face("bold", 1)
	l.font_size = 64
	l.outline_size = 0
	l.modulate = ink
	l.double_sided = false
	l.shaded = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.visibility_range_end = 60.0
	var long: float = 1.0
	for line: String in text.split("\n"):
		long = maxf(long, l.font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 64).x)
	l.pixel_size = minf(high / 64.0, wide / long)
	return l


## Ice polished by brooms.
static func ice() -> StandardMaterial3D:
	if _ice == null:
		_ice = StandardMaterial3D.new()
		_ice.albedo_color = Color(0.6, 0.78, 0.88)
		_ice.roughness = 0.14
		_ice.metallic_specular = 0.6
	return _ice


## A flat pool of melted water, r metres wide to each side.
static func pool(r: float) -> MeshInstance3D:
	var disc := CylinderMesh.new()
	disc.top_radius = r
	disc.bottom_radius = r
	disc.height = 0.02
	disc.radial_segments = 24
	disc.rings = 0
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.09, 0.24, 0.3)
	m.roughness = 0.06
	disc.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = disc
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A bank of swept snow round a place, r metres from its middle.
static func bank(b: KitMesh.Builder, r: float, size: float, n: int, k: int = 0) -> void:
	for i: int in n:
		var a: float = TAU * i / n
		Road._lay(b, "snow", i + k, Vector3(cos(a) * r, size * 0.1, sin(a) * r), Vector3(size, size * (0.34 + 0.12 * sin(i * 2.3 + k)), size * 0.6), -a + PI * 0.5)


## A team's flag on its pole, its foot at t's origin, blowing to t's +X.
static func flag(b: KitMesh.Builder, site: int, t: Transform3D, up: float = 2.4) -> void:
	b.rod(Road.m("timber2"), t * Vector3(0, -0.4, 0), t * Vector3(0, up, 0), 0.03, 6)
	for k: int in 4:  # four strips of cloth, each a little turned: it hangs in waves
		var wave: float = 0.05 * sin(k * 1.9 + site)
		b.box(paint(site), Vector3(0.2, 0.46, 0.014), t * KitMesh.xf(Vector3(0.13 + k * 0.19, up - 0.28 - k * 0.012, wave), Vector3(0, 18.0 * cos(k * 1.9 + site), -2.0 * k)), 0.003)
	b.box(tape(site), Vector3(0.24, 0.24, 0.05), t * KitMesh.xf(Vector3(0.36, up - 0.29, 0), Vector3(0, 0, 45)), 0.004)


## A strip of ice over these rows (kettle_mark.gd strip(): the middle of the strip, a metre apart), w metres to each
## side, its edges let into the snow. In the rows' own space.
static func strip(rows: Array[Transform3D], w: float) -> MeshInstance3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var idx := PackedInt32Array()
	for j: int in rows.size():
		var r: Transform3D = rows[j]
		var end: float = -0.25 if j == 0 or j == rows.size() - 1 else 0.0
		for i: int in 4:
			v.append(r * Vector3([-w - 0.1, -w, w, w + 0.1][i], -0.25 if i == 0 or i == 3 else end, 0.0))
			n.append(r.basis.y)
			if i < 3 and j < rows.size() - 1:
				var q: int = j * 4 + i
				idx.append_array([q, q + 1, q + 4, q + 1, q + 5, q + 4])
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Ice"
	mi.mesh = mesh
	mi.material_override = ice()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## A birch broom, its handle's end at `from`, its brush at `to`.
static func broom(b: KitMesh.Builder, from: Vector3, to: Vector3) -> void:
	var neck: Vector3 = from.lerp(to, 0.72)
	b.rod(Road.m("timber"), from, neck, 0.018, 6)
	b.rod("paint:#a3301f", from.lerp(to, 0.7), from.lerp(to, 0.75), 0.036, 7)
	var t: Transform3D = KitMesh.look_y(neck, to - neck)
	var long: float = neck.distance_to(to)
	turned(b, "paint:#a5814c", t, [Vector3(0.03, 0, 0), Vector3(0.06, long * 0.4, 0), Vector3(0.095, long, 0), Vector3(0, long, 0)], 9)


## A soft puff of steam that is blown once each time (restart()).
static func puff(size: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.emitting = false
	p.one_shot = true
	p.amount = 12
	p.lifetime = 1.6
	p.explosiveness = 0.55
	p.direction = Vector3.UP
	p.spread = 22.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.7 * size
	p.initial_velocity_max = 1.5 * size
	p.scale_amount_min = 0.7 * size
	p.scale_amount_max = 1.3 * size
	p.local_coords = true
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.3))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.5))
	fade.set_color(1, Color(1, 1, 1, 0.0))
	p.color_ramp = fade
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * 0.5
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _soft()
	quad.material = m
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func _soft() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0.8))
	g.set_color(1, Color(1, 1, 1, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.width = 32
	t.height = 32
	return t
