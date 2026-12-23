extends RefCounted
## What act_wagon.gd lays over an old vehicle while it starts: a shell of the same body, a little
## larger, that can rock on its springs, with lamps, wipers and a door that folds. y = 0 is what the
## vehicle stands on.
##
## car(): {"root": Node3D, "body": Node3D (rocks), "roll": its long axis, "leaves": [Node3D, Node3D],
##   "door": Transform3D (the sill's middle, +Z out), "wipers": [Node3D] (turn about their Z),
##   "lamps": [Transform3D] (+Z ahead), "exhaust": Vector3, "glow": StandardMaterial3D}

const WARM := Color(1.0, 0.8, 0.52)


static func _x(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


static func car(kind: String, paint: String, side: float, state: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "Overlay"
	var body := Node3D.new()
	body.name = "Body"
	root.add_child(body)
	var glow := StandardMaterial3D.new()
	glow.albedo_color = Color(0.9, 0.84, 0.7)
	glow.roughness = 0.3
	glow.emission_enabled = true
	glow.emission = WARM
	glow.emission_energy_multiplier = 0.0
	var out: Dictionary = {"root": root, "body": body, "glow": glow, "leaves": [], "wipers": [], "lamps": []}
	if kind == "bus":
		_bus(out, paint, state)
	else:
		_cat(out, paint, side, state)
	return out


static func _mesh(parent: Node3D, b: KitMesh.Builder) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, b.state, true)
	parent.add_child(mi)
	return mi


## A door of two leaves that fold against each other to the hinge side, over a dark way in.
static func _door(out: Dictionary, b: KitMesh.Builder, at: Transform3D, size: Vector2, pal: Dictionary, state: String) -> void:
	out["door"] = at
	b.box("paint:frame", Vector3(size.x + 0.16, size.y + 0.12, 0.08), at * _x(Vector3(0, size.y * 0.5, 0)), 0.025)
	b.box("pad:#15191b", Vector3(size.x, size.y, 0.08), at * _x(Vector3(0, size.y * 0.5, 0.008)), 0.01)
	b.box("paint:#5a4a38", Vector3(size.x - 0.16, 0.05, 0.03), at * _x(Vector3(0, 0.1, 0.045)), 0.008)
	b.rod("paint:hazard", at * Vector3(-size.x * 0.32, 0.35, 0.075), at * Vector3(-size.x * 0.32, size.y - 0.25, 0.075), 0.022, 8)
	b.box("trim:warm", Vector3(size.x - 0.3, 0.035, 0.02), at * _x(Vector3(0, size.y - 0.08, 0.05)), 0.006)
	var w: float = size.x * 0.5
	var first := Node3D.new()
	first.transform = at * _x(Vector3(w, 0, 0.075))
	(out["body"] as Node3D).add_child(first)
	var second := Node3D.new()
	second.position = Vector3(-w, 0, 0)
	first.add_child(second)
	for leaf: Node3D in [first, second]:
		var l := KitMesh.Builder.new(21, pal, state)
		l.box("paint:main", Vector3(w - 0.015, size.y, 0.05), _x(Vector3(-w * 0.5, size.y * 0.5, 0)), 0.018)
		l.box("pad:#193748", Vector3(w - 0.16, size.y * 0.46, 0.056), _x(Vector3(-w * 0.5, size.y * 0.68, 0)), 0.014)
		l.box("paint:accent", Vector3(w - 0.02, 0.12, 0.056), _x(Vector3(-w * 0.5, size.y * 0.32, 0)), 0.008)
		l.rod("rubber", Vector3(-w + 0.012, 0.03, 0), Vector3(-w + 0.012, size.y - 0.03, 0), 0.016, 5)
		_mesh(leaf, l)
	out["leaves"] = [first, second]


static func fold(out: Dictionary, k: float) -> void:
	var a: float = smoothstep(0.0, 1.0, k) * deg_to_rad(82.0)
	(out["leaves"][0] as Node3D).basis = (out["door"] as Transform3D).basis * Basis(Vector3.UP, a)
	(out["leaves"][1] as Node3D).basis = Basis(Vector3.UP, -2.0 * a)


## at: its pivot on the pane, +Z out of the glass. It turns about Z.
static func _wiper(out: Dictionary, at: Transform3D, reach: float) -> void:
	var n := Node3D.new()
	n.transform = at
	n.set_meta("home", at.basis)
	(out["body"] as Node3D).add_child(n)
	var b := KitMesh.Builder.new(22, {}, "repaired")
	b.cyl("dark_steel", 0.035, 0.04, _x(Vector3.ZERO, Vector3(90, 0, 0)), 0.01, 10)
	b.rod("dark_steel", Vector3(0, 0, 0.03), Vector3(0, reach * 0.62, 0.05), 0.014, 5)
	b.box("rubber", Vector3(0.03, reach * 0.72, 0.03), _x(Vector3(0, reach * 0.62, 0.03)), 0.006)
	_mesh(n, b)
	(out["wipers"] as Array).append(n)


## A round lamp in a rim; its glass is the car's own glow. +Z is ahead.
static func _lamp(out: Dictionary, b: KitMesh.Builder, at: Transform3D, r: float) -> void:
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.1, 0), Vector3(r * 0.7, -0.08, 0), Vector3(r * 1.22, 0.0, 0.5), Vector3(r * 1.22, 0.05, 0.5), Vector3(r, 0.05, 0), Vector3(r, 0.03, 0), Vector3(0, 0.03, 0)]), 18), at * _x(Vector3.ZERO, Vector3(90, 0, 0)))
	var g := KitMesh.Builder.new(23)
	g.add("lens", KitMesh.lathe(PackedVector3Array([Vector3(r * 0.98, 0.032, 0), Vector3(r * 0.8, 0.055, 0), Vector3(r * 0.4, 0.075, 0), Vector3(0, 0.08, 0)]), 18), at * _x(Vector3.ZERO, Vector3(90, 0, 0)))
	var mi := MeshInstance3D.new()
	mi.mesh = g.commit()
	mi.material_override = out["glow"]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(out["body"] as Node3D).add_child(mi)
	(out["lamps"] as Array).append(at)


# --- The bus: hub_landmarks.gd's transit pod, 6 cm fuller all round ---------------------------------

static func _bus(out: Dictionary, _paint: String, state: String) -> void:
	var c: Dictionary = HubLandmarks.kind_cfg("old_bus", "")
	var pal: Dictionary = HubLandmarks.language()
	pal["accent"] = str(c.get("accent", "#c98a2b"))
	var b := KitMesh.Builder.new(131 + 7, pal, state)
	out["roll"] = Vector3.RIGHT
	var rad: float = 1.335
	var rb: float = 0.48
	var y0: float = 0.73
	var y1: float = 3.17
	var xs: float = (float(c.get("length", 9.0)) - 0.6) * 0.5 - 1.25
	var prof := PackedVector3Array([Vector3(0, y0, 0)])
	prof.append_array(KitMesh.arc(Vector2(rad - rb, y0 + rb), rb, -90, 0, 5, 0.0))
	prof.append_array(KitMesh.arc(Vector2(rad - rb, y1 - rb), rb, 0, 90, 5, 0.0))
	prof.append(Vector3(0, y1, 0))
	var mid: Array = KitMesh.bevel_box(Vector3(xs * 2.0 + rb * 2.0, y1 - y0, rad * 2.0), rb, 5).duplicate()
	var wear: PackedColorArray = (mid[2] as PackedColorArray).duplicate()
	for i: int in wear.size():
		wear[i].r = 0.0
	mid[2] = wear
	b.add("paint:main", mid, _x(Vector3(0, (y0 + y1) * 0.5, 0)))
	var bands: Array = [["dark_steel", 1.76, 2.56, 0.012], ["pad:#193748", 1.82, 2.5, 0.024], ["pad:#396074", 2.35, 2.5, 0.03], ["paint:accent", 1.46, 1.62, 0.014]]
	for sx: float in [-1.0, 1.0]:
		var et: Transform3D = _x(Vector3(sx * xs, 0, 0), Vector3(0, sx * 90.0, 0))
		b.add("paint:main", KitMesh.lathe(prof, 16, 180.0), et)
		for bd: Array in bands:
			var rr: float = rad + float(bd[3])
			b.add(str(bd[0]), KitMesh.lathe(PackedVector3Array([Vector3(rr, bd[1], 0), Vector3(rr, bd[2], 0)]), 16, 180.0), et)
	for bd: Array in bands:
		b.box(str(bd[0]), Vector3(xs * 2.0, float(bd[2]) - float(bd[1]), (rad + float(bd[3])) * 2.0), _x(Vector3(0, (float(bd[1]) + float(bd[2])) * 0.5, 0)), 0.006)
	for k: int in 4:
		b.box("paint:main", Vector3(0.14, 0.86, rad * 2.0 + 0.08), _x(Vector3(-xs + 0.1 + k * 1.3, 2.16, 0)), 0.02)
	b.box("paint:main", Vector3(2.7, 0.3, 1.3), _x(Vector3(-0.8, y1 + 0.06, 0)), 0.09, 2)
	b.box("paint:frame", Vector3(1.7, 0.12, 1.34), _x(Vector3(-0.8, y1 + 0.06, 0)), 0.02)
	# The end that is the front today: two real headlamps, bumper, a horn on the roof's edge.
	for sz: float in [-0.62, 0.62]:
		_lamp(out, b, _x(Vector3(xs + sqrt(rad * rad - sz * sz) + 0.03, 1.2, sz), Vector3(0, 90.0 - rad_to_deg(asin(sz / rad)) * 0.5, 0)), 0.17)
	for k: int in 2:
		var hz: float = 0.16 - 0.2 * k
		b.add("paint:hazard", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.035, 0, 0), Vector3(0.04, 0.22 + 0.08 * k, 0), Vector3(0.07, 0.34 + 0.08 * k, 0), Vector3(0.12, 0.42 + 0.08 * k, 0.6), Vector3(0.05, 0.38 + 0.08 * k, 0), Vector3(0, 0.36 + 0.08 * k, 0)]), 16), _x(Vector3(xs - 0.1, y1 + 0.1, 0.5 + hz), Vector3(0, 0, -90)))
	for sz: float in [-0.35, 0.35]:
		var a: float = asin(sz / rad)
		_wiper(out, _x(Vector3(xs + cos(a) * (rad + 0.035), 1.84, sz), Vector3(0, 90.0 - rad_to_deg(a), 0)), 0.56)
	for px: float in [-0.35, -1.65]:  # and, because somebody was thorough, two on the side windows
		_wiper(out, _x(Vector3(px, 1.84, rad + 0.035)), 0.56)
	_door(out, b, _x(Vector3(1.75, 0.9, rad + 0.01)), Vector2(1.3, 1.72), pal, state)
	b.rod("dark_steel", Vector3(-xs - 0.7, 0.72, 0.75), Vector3(-xs - 1.45, 0.62, 0.95), 0.07, 10)
	out["exhaust"] = Vector3(-xs - 1.5, 0.62, 0.97)
	_mesh(out["body"], b)


# --- The snowcat: the ice camps' little one (RimeHubSite._snowcat), front +Z ------------------------

static func _cat(out: Dictionary, paint: String, side: float, state: String) -> void:
	var pal: Dictionary = {"main": paint, "accent": "cream", "frame": "#3a3f44", "hazard": "#c98a2b"}
	var b := KitMesh.Builder.new(171, pal, state)
	out["roll"] = Vector3.BACK
	b.box("paint:main", Vector3(2.36, 0.74, 3.8), _x(Vector3(0, 1.19, -0.14)), 0.17, 2)
	b.box("rubber", Vector3(2.2, 1.16, 2.16), _x(Vector3(0, 1.99, -0.6)), 0.14, 2)
	b.box("paint:main", Vector3(2.38, 0.2, 2.4), _x(Vector3(0, 2.58, -0.6)), 0.07, 2)
	b.box("dark_steel", Vector3(1.84, 0.17, 0.22), _x(Vector3(0, 2.75, 0.17)), 0.04)
	for k: int in 4:
		b.add("paint:hazard", KitMesh.bevel_cylinder(0.065, 0.05, 0.012, 12), _x(Vector3(-0.66 + k * 0.44, 2.75, 0.27), Vector3(90, 0, 0)))
	b.box("dark_steel", Vector3(1.12, 0.12, 0.92), _x(Vector3(0, 1.55, 1.04)), 0.03)
	for k: int in 6:
		b.box("rubber", Vector3(0.96, 0.03, 0.065), _x(Vector3(0, 1.62, 0.76 + k * 0.11)), 0.01)
	for sd: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			b.box("glass", Vector3(0.86, 0.78, 0.04), _x(Vector3(sd * 0.46, 2.06, -0.6 + end * 1.09)), 0.02)
			if sd != side or end < 0.0:
				b.box("glass", Vector3(0.045, 0.74, 0.84), _x(Vector3(sd * 1.11, 2.06, -0.6 + end * 0.46)), 0.02)
		b.box("paint:main", Vector3(0.1, 0.32, 1.9), _x(Vector3(sd * 1.1, 1.52, -0.6)), 0.03)
		_lamp(out, b, _x(Vector3(sd * 0.79, 1.26, 1.86)), 0.17)
		_wiper(out, _x(Vector3(sd * 0.3, 1.72, 0.515)), 0.62)
	b.add("paint:hazard", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.035, 0, 0), Vector3(0.04, 0.24, 0), Vector3(0.07, 0.36, 0), Vector3(0.12, 0.44, 0.6), Vector3(0.05, 0.4, 0), Vector3(0, 0.38, 0)]), 16), _x(Vector3(-0.6, 2.8, -0.1), Vector3(90, 0, 0)))
	_door(out, b, _x(Vector3(side * 1.14, 1.3, -0.16), Vector3(0, side * 90.0, 0)), Vector2(0.86, 1.2), pal, state)
	b.rod("dark_steel", Vector3(-side * 0.8, 1.4, -1.9), Vector3(-side * 0.8, 2.9, -1.95), 0.07, 10)
	out["exhaust"] = Vector3(-side * 0.8, 2.95, -1.95)
	_mesh(out["body"], b)


# --- The gangway -------------------------------------------------------------------------------------

## A tin slide with raised edges, hinged at the sill: the origin is its hinge, it runs along +Z.
static func slide(length: float, wide: float) -> MeshInstance3D:
	var b := KitMesh.Builder.new(181, {"accent": "#c98a2b"}, "repaired")
	b.box("steel", Vector3(wide, 0.03, length), _x(Vector3(0, 0, length * 0.5)), 0.008)
	for sx: float in [-1.0, 1.0]:
		b.box("paint:accent", Vector3(0.04, 0.13, length), _x(Vector3(sx * wide * 0.5, 0.045, length * 0.5)), 0.012)
	var n: int = maxi(2, roundi(length / 0.6))
	for k: int in n:
		b.box("dark_steel", Vector3(wide - 0.02, 0.05, 0.05), _x(Vector3(0, -0.035, (k + 0.5) * length / n)), 0.01)
	b.rod("dark_steel", Vector3(-wide * 0.5, 0, 0), Vector3(wide * 0.5, 0, 0), 0.03, 8)
	return KitMesh.instance(b)


## Soft grey breath from the exhaust.
static func smoke() -> CPUParticles3D:
	var s := CPUParticles3D.new()
	s.emitting = false
	s.amount = 14
	s.lifetime = 1.7
	s.direction = Vector3(-0.6, 0.5, 0.2)
	s.spread = 16.0
	s.gravity = Vector3.ZERO
	s.initial_velocity_min = 0.7
	s.initial_velocity_max = 1.3
	s.damping_min = 0.5
	s.damping_max = 0.8
	s.scale_amount_min = 0.7
	s.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.25))
	grow.add_point(Vector2(1, 1.0))
	s.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.42), Color(1, 1, 1, 0)])
	s.color_ramp = fade
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0.9), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 64
	tex.height = 64
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(0.5, 0.0)
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.46, 0.45, 0.44)
	m.albedo_texture = tex
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	var q := QuadMesh.new()
	q.size = Vector2(0.95, 0.95)
	q.material = m
	s.mesh = q
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return s
