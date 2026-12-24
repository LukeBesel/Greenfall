class_name OchreLandmarks
extends RefCounted
## [planet-ochre] The big things each of Ochre's bases is known by, built to be read from across
## the plain and from the air (OchreSites / OchreHubs place them; docs/planets/OCHRE.md "Bases and
## landmarks"). Each returns what HubPurpose needs: {pos: the wake console on the ground, top}.
##   wind_pump      Bench Cut: a lattice wind pump on the top bench, a pipe down the steps to a tank
##   smelter_stack  Slag Dunes: a banded brick stack with its furnace flue and slag pots
##   survey_mast    Sun-Glass Flats: a guyed red-and-cream lattice mast with instruments
##   sign_pylon     Truck Stop OH-7: the roadside sign that names the stop
##   flume          Spring Terraces: the spring's water running from the dome to the pool
## Ruined (stage 1): rusted, leaning, broken tops, sand banked at the feet, nothing lit or moving.
## Woken (2+): whole, lit, and the one moving part of each turns or blinks slowly (OchreMotion).

const SAND := Color(1.0, 0.78, 0.55)


## Commits a kit builder as one mesh under `parent`; `own` gives materials for surfaces the kit
## does not know (by surface name). Returns the mesh instance.
static func commit(parent: Node3D, b: KitMesh.Builder, stage: int, name_: String, own: Dictionary = {}, collide: bool = true) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, OchreSites.kit_state(stage), stage >= 2)
	mi.name = name_
	var am: ArrayMesh = mi.mesh as ArrayMesh
	for s: int in am.get_surface_count():
		var key: String = am.surface_get_name(s)
		if own.has(key):
			mi.set_surface_override_material(s, own[key])
	if not collide:
		mi.set_meta("no_collide", true)
	mi.visibility_range_end = 1400.0
	parent.add_child(mi)
	if stage >= 2:
		for l: Dictionary in b.lights:
			var o := OmniLight3D.new()
			o.position = l["pos"]
			o.light_color = l["color"]
			o.omni_range = float(l["range"])
			o.light_energy = float(l["energy"])
			o.shadow_enabled = false
			o.distance_fade_enabled = true
			o.distance_fade_begin = 70.0
			o.distance_fade_length = 20.0
			parent.add_child(o)
	return mi


## A square lattice tower in `b`: four tube legs tapering from half-width w0 to w1 over height h,
## a ring and a cross on each face per bay. `t` puts its foot centre.
static func lattice(b: KitMesh.Builder, t: Transform3D, h: float, w0: float, w1: float, bays: int, leg_key: String, brace_key: String, leg_r: float = 0.14, skip: int = -1) -> void:
	var cn: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
	var at := func(i: int, y: float) -> Vector3:
		var w: float = lerpf(w0, w1, y / h)
		return t * Vector3(cn[i % 4].x * w, y, cn[i % 4].y * w)
	for i: int in 4:
		b.rod(leg_key, at.call(i, 0.0), at.call(i, h), leg_r, 8)
	for k: int in bays:
		var y0: float = h * k / bays
		var y1: float = h * (k + 1) / bays
		for i: int in 4:
			if k == skip and i % 2 == 0:
				continue
			b.rod(brace_key, at.call(i, y1), at.call(i + 1, y1), leg_r * 0.5, 6)
			if (i + k) % 2 == 0:
				b.rod(brace_key, at.call(i, y0), at.call(i + 1, y1), leg_r * 0.4, 6)
			else:
				b.rod(brace_key, at.call(i + 1, y0), at.call(i, y1), leg_r * 0.4, 6)


## Sand banked against something's foot while a base is ruined (squashed boulders in sand colour).
static func drifts(site: Node3D, at: Vector3, radius: float, n: int, seed_v: int, size: float = 2.4) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_v
	var bt := OchreProps.Batch.new()
	var rock: Material = OchreHubs.rock_mat()
	for k: int in n:
		var a: float = TAU * (k + rng.randf() * 0.6) / n
		var d: float = radius * rng.randf_range(0.75, 1.1)
		var s: float = size * rng.randf_range(0.7, 1.3)
		bt.add(OchreProps.boulder(8 + k % 3), Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(s * 1.5, s * 0.34, s)), at + Vector3(cos(a) * d, -0.25, sin(a) * d)), rock, SAND)
	for mi: MeshInstance3D in bt.flush(site, false, 500.0):
		mi.set_meta("no_collide", true)


## Stencilled mine marking ("OH-7") facing +Z of xf, `height` metres tall.
static func marking(parent: Node3D, text: String, xf: Transform3D, height: float, col: Color, vis: float = 260.0) -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UITheme.face("bold", 2)
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = height / 96.0
	l.modulate = col
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_OPAQUE_PREPASS
	l.transform = xf
	l.visibility_range_end = vis
	parent.add_child(l)


# --- Bench Cut: the wind pump ---------------------------------------------------------------------

## A farm-style wind pump, 16 m of lattice tower with an eighteen-blade wheel 8.4 m across and a
## tail vane, standing at `foot` (on the top bench) and facing `face` (a yaw). A riser runs from
## its pump down `pipe` (points to the tank at the wall foot). Ruined: a third of the blades gone,
## the tail hanging, the tower leaning, the tank dry. Woken: the wheel turns, the tank is full.
static func wind_pump(site: Node3D, foot: Vector3, face: float, pipe: PackedVector3Array, stage: int) -> Dictionary:
	var ruined: bool = stage <= 1
	var st: String = OchreSites.kit_state(stage)
	var b := KitMesh.Builder.new(5300 + stage, OchreSites.KIT_PALETTE, st)
	var lean: Basis = Basis(Vector3(1, 0, 0.4).normalized(), deg_to_rad(4.0)) if ruined else Basis()
	var t := Transform3D(Basis(Vector3.UP, face) * lean, foot)
	var h: float = 16.0
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("concrete", Vector3(1.0, 0.7, 1.0), Transform3D(Basis(Vector3.UP, face), foot) * KitMesh.xf(Vector3(sx * 2.3, 0.2, sz * 2.3)), 0.08)
	lattice(b, t, h, 2.3, 0.45, 6, "paint:main", "paint:pole", 0.15, 3 if ruined else -1)
	# Service deck under the head, with rails and the ladder up the back face.
	var dy: float = h - 2.4
	b.box("dark_steel", Vector3(2.6, 0.12, 2.6), t * KitMesh.xf(Vector3(0, dy, 0)), 0.03)
	for k: int in 4:
		var a: float = PI * 0.5 * k
		var c0 := Vector3(cos(a + PI * 0.25), 0, sin(a + PI * 0.25)) * 1.75
		var c1 := Vector3(cos(a + PI * 0.75), 0, sin(a + PI * 0.75)) * 1.75
		KitProps.railing(b, t, c0 + Vector3(0, dy + 0.06, 0), c1 + Vector3(0, dy + 0.06, 0), 1.0, "paint:rail", st)
	KitProps.ladder(b, t * KitMesh.xf(Vector3(0, 0.4, -2.25), Vector3(-6.6, 180, 0)), dy - 0.6)
	# Head: gearbox, the tail boom and vane, the pump rod down the middle.
	var head := Vector3(0, h + 0.35, 0)
	b.cyl("paint:accent", 0.55, 0.5, t * KitMesh.xf(Vector3(0, h - 0.15, 0)), 0.06, 14)
	b.box("paint:accent", Vector3(0.9, 0.8, 1.9), t * KitMesh.xf(head + Vector3(0, 0.1, 0.2)), 0.12)
	var tail_rot := Vector3(-34, 14, 20) if ruined else Vector3.ZERO
	var tail: Transform3D = t * KitMesh.xf(head + Vector3(0, 0.1, -0.7), tail_rot)
	b.rod("paint:pole", tail * Vector3(0, 0, 0), tail * Vector3(0, 0.2, -4.6), 0.08, 8)
	b.rod("paint:pole", tail * Vector3(0, -0.5, -0.3), tail * Vector3(0, 0.1, -3.4), 0.05, 6)
	b.box("paint:main", Vector3(0.08, 2.2, 2.6), tail * KitMesh.xf(Vector3(0, 0.3, -5.4)), 0.03)
	b.box("paint:accent", Vector3(0.1, 0.5, 2.62), tail * KitMesh.xf(Vector3(0, 0.3, -5.4)), 0.03)
	b.rod("steel", t * Vector3(0, 0.9, 0), t * Vector3(0, h - 0.2, 0), 0.06, 6)
	# Pump at the foot and the riser down to the tank.
	b.cyl("paint:accent", 0.45, 1.3, Transform3D(Basis(Vector3.UP, face), foot) * KitMesh.xf(Vector3(0, 0.1, 0)), 0.08, 14)
	b.cyl("dark_steel", 0.6, 0.16, Transform3D(Basis(Vector3.UP, face), foot) * KitMesh.xf(Vector3(0, 1.4, 0)), 0.03, 14)
	if pipe.size() >= 2:
		KitProps.pipe_run(b, Transform3D.IDENTITY, pipe, 0.2, "paint:pipe")
		var tank: Vector3 = pipe[pipe.size() - 1]
		var tt := Transform3D(Basis(), Vector3(tank.x, 0, tank.z) + Vector3(tank.x, 0, tank.z).normalized() * -2.6)
		# A round stock tank on a ring beam: staves, hoops, a float gauge.
		b.add("concrete", KitMesh.bevel_cylinder(3.3, 0.35, 0.06, 20), tt)
		b.add("paint:main", KitMesh.lathe(PackedVector3Array([Vector3(3.0, 0, 1), Vector3(3.0, 2.2, 1), Vector3(2.8, 2.2, 1), Vector3(2.8, 0.3, 1), Vector3(0, 0.3, 0)]), 24), tt * KitMesh.xf(Vector3(0, 0.35, 0)))
		for k: int in 3:
			b.add("dark_steel", KitMesh.bevel_cylinder(3.06, 0.14, 0.03, 24), tt * KitMesh.xf(Vector3(0, 0.6 + k * 0.75, 0)))
		for k: int in 12:
			var a: float = TAU * k / 12.0
			b.add("dark_steel", KitMesh.bolt(0.06, 0.05), tt * KitMesh.xf(Vector3(cos(a) * 3.07, 1.72, sin(a) * 3.07), Vector3(0, -rad_to_deg(a), -90)))
		b.decal("label_water", Vector2(1.3, 0.33), tt * KitMesh.xf(Vector3(0, 1.3, 0), Vector3(0, rad_to_deg(atan2(-tank.x, -tank.z)), 0)) * KitMesh.xf(Vector3(0, 0, 3.03)))
		if not ruined:
			var w := MeshInstance3D.new()
			w.name = "TankWater"
			var disc := CylinderMesh.new()
			disc.top_radius = 2.8
			disc.bottom_radius = 2.8
			disc.height = 0.05
			disc.radial_segments = 24
			w.mesh = disc
			w.position = tt.origin + Vector3(0, 2.25, 0)
			var wm: ShaderMaterial = (OchreSites.mat("water") as ShaderMaterial).duplicate()
			wm.set_shader_parameter("clean", 1.0)
			w.material_override = wm
			w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			site.add_child(w)
		OchreSites._avoid.append([Vector2(tt.origin.x, tt.origin.z), 5.5])
	commit(site, b, stage, "WindPump")
	if ruined:
		drifts(site, foot, 3.4, 5, 531, 1.6)
	# The wheel: its own mesh so it can turn.
	var rb := KitMesh.Builder.new(5350 + stage, OchreSites.KIT_PALETTE, st)
	var blades: int = 18
	var R: float = 4.2
	var rr := RandomNumberGenerator.new()
	rr.seed = 5351
	for k: int in blades:
		if ruined and rr.randf() < 0.34:
			continue
		var a: float = TAU * k / blades
		var bt: Transform3D = Transform3D(Basis(Vector3.BACK, a), Vector3.ZERO) * KitMesh.xf(Vector3(0, (1.1 + R) * 0.5, 0), Vector3(0, 28, 0))
		rb.box("paint:main" if k % 6 != 0 else "paint:accent", Vector3(0.95, R - 1.1, 0.04), bt, 0.015)
	for ring: float in [1.25, R - 0.35]:
		var pts := PackedVector3Array()
		for k: int in 37:
			var a: float = TAU * k / 36.0
			pts.append(Vector3(cos(a) * ring, sin(a) * ring, 0.0))
		rb.tube("paint:pole", pts, 0.05, 6)
	for k: int in 6:
		var a: float = TAU * k / 6.0
		rb.rod("paint:pole", Vector3(0, 0, -0.1), Vector3(cos(a) * (R - 0.35), sin(a) * (R - 0.35), 0), 0.04, 6)
	rb.add("paint:accent", KitMesh.bevel_cylinder(0.42, 0.7, 0.08, 14), KitMesh.xf(Vector3(0, 0, -0.35), Vector3(90, 0, 0)))
	var rotor: OchreMotion = OchreMotion.spinner(Vector3.BACK, 0.32)
	rotor.name = "PumpWheel"
	rotor.transform = t * Transform3D(Basis(Vector3.BACK, 0.4 if ruined else 0.0), head + Vector3(0, 0.1, 1.55))
	rotor.set_process(not ruined)
	site.add_child(rotor)
	commit(rotor, rb, stage, "Blades", {}, false)
	var console: Vector3 = foot + Basis(Vector3.UP, face) * Vector3(0, 0, 5.0)
	if pipe.size() >= 2:
		var last: Vector3 = pipe[pipe.size() - 1]
		console = Vector3(last.x, 0, last.z) - Vector3(last.x, 0, last.z).normalized() * 8.2
	return {"pos": Vector3(console.x, 0, console.z), "top": foot + Vector3(0, h + 5.0, 0)}


# --- Slag Dunes: the smelter stack ----------------------------------------------------------------

## A 36 m brick stack on an octagonal plinth: steel bands, two railed galleries and a caged ladder,
## cream and oxide warning bands under the lip, a flue duct in from the furnace side, three slag
## pots on a short rail. Ruined: the top third has come down and lies at the foot, bands hang
## loose, nothing glows. Woken: whole, a slow red lamp on the top gallery, and a calm column of
## heat above the mouth (no smoke).
static func smelter_stack(site: Node3D, pos: Vector3, face: float, stage: int) -> Dictionary:
	var ruined: bool = stage <= 1
	var st: String = OchreSites.kit_state(stage)
	var t := Transform3D(Basis(Vector3.UP, face), pos)
	var h: float = 36.0 if not ruined else 24.5
	var full: float = 36.0
	var r0: float = 2.7
	var r1: float = 1.55
	var rad := func(y: float) -> float: return lerpf(r0, r1, clampf((y - 4.0) / (full - 4.0), 0.0, 1.0))
	# The shaft, in brick (its own surface), tapering above the plinth.
	var b := KitMesh.Builder.new(6600 + stage, OchreSites.KIT_PALETTE, st)
	var prof := PackedVector3Array()
	var steps: int = 8
	for k: int in steps + 1:
		var y: float = lerpf(4.0, h, float(k) / steps)
		prof.append(Vector3(rad.call(y), y, 0))
	if ruined:
		prof.append(Vector3(rad.call(h) - 0.45, h + 0.1, 1))
		prof.append(Vector3(rad.call(h) - 0.45, h - 3.0, 1))
		prof.append(Vector3(0, h - 3.0, 0))
	else:
		prof.append(Vector3(rad.call(h) + 0.18, h + 0.1, 1))
		prof.append(Vector3(rad.call(h) + 0.18, h + 0.7, 1))
		prof.append(Vector3(rad.call(h) - 0.4, h + 0.7, 1))
		prof.append(Vector3(rad.call(h) - 0.4, h - 3.0, 1))
		prof.append(Vector3(0, h - 3.0, 0))
	b.add("brick", KitMesh.lathe(prof, 20), t)
	if ruined:
		# The broken lip: a ragged ring of brick teeth, and the fallen top lying beside the plinth.
		var rr := RandomNumberGenerator.new()
		rr.seed = 6611
		for k: int in 14:
			var a: float = TAU * k / 14.0
			var th: float = rr.randf_range(0.3, 2.4) * (1.6 if k < 5 else 0.7)
			b.box("brick", Vector3(0.75, th, 0.45), t * KitMesh.xf(Vector3(cos(a) * (rad.call(h) - 0.2), h + th * 0.5 - 0.1, sin(a) * (rad.call(h) - 0.2)), Vector3(0, -rad_to_deg(a) + 90.0, 0)), 0.03)
		var fallen: Transform3D = t * KitMesh.xf(Vector3(-7.5, 1.0, 5.0), Vector3(0, 35, 84))
		b.add("brick", KitMesh.lathe(PackedVector3Array([Vector3(1.95, 0, 1), Vector3(1.6, 8.5, 1), Vector3(1.25, 8.5, 1), Vector3(1.55, 0, 1), Vector3(1.95, 0, 1)]), 16), fallen)
		b.add("paint:main", KitMesh.bevel_cylinder(1.9, 0.9, 0.05, 16), fallen * KitMesh.xf(Vector3(0, 6.2, 0)))
		b.add("paint:accent", KitMesh.bevel_cylinder(1.98, 0.9, 0.05, 16), fallen * KitMesh.xf(Vector3(0, 4.6, 0)))
		KitProps.debris(b, t * KitMesh.xf(Vector3(-5.0, 0, 4.0)), 6.0, 26)
	# Plinth: an octagonal concrete base with a cleanout door and a hazard kerb.
	b.add("concrete", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(3.9, 0, 1), Vector3(3.9, 0.5, 1), Vector3(3.4, 0.5, 0.5), Vector3(3.38, 0.8, 0), Vector3(3.22, 3.4, 0), Vector3(3.2, 3.6, 1), Vector3(2.9, 4.1, 0), Vector3(0, 4.1, 0)]), 8), t * KitMesh.xf(Vector3.ZERO, Vector3(0, 22.5, 0)))
	KitProps.hatch(b, t * KitMesh.xf(Vector3(0, 0.5, 3.18)), Vector2(1.3, 2.0), st)
	b.decal("warn", Vector2(0.9, 0.8), t * KitMesh.xf(Vector3(1.5, 2.6, 3.0), Vector3(0, 0, 0)))
	# Steel bands up the shaft; cream and oxide bands under the lip when whole.
	var y_b: float = 7.0
	var kb: int = 0
	while y_b < h - 1.0:
		var tilt := Vector3(8.0, 0, 5.0) if ruined and kb % 3 == 1 else Vector3.ZERO
		b.add("dark_steel", KitMesh.bevel_cylinder(rad.call(y_b) + 0.07, 0.22, 0.04, 20), t * KitMesh.xf(Vector3(0, y_b, 0), tilt))
		y_b += 3.4
		kb += 1
	if not ruined:
		for k: int in 4:
			var yy: float = full - 1.4 - k * 1.5
			b.add("paint:main" if k % 2 == 0 else "paint:accent", KitMesh.bevel_cylinder(rad.call(yy) + 0.05, 1.5, 0.03, 20), t * KitMesh.xf(Vector3(0, yy - 0.75, 0)))
	# Galleries with rails, and the caged ladder between them.
	var decks: Array[float] = [13.0]
	if not ruined:
		decks.append(27.0)
	for dy: float in decks:
		var rd: float = rad.call(dy) + 1.25
		b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(rad.call(dy), 0, 1), Vector3(rd, 0, 1), Vector3(rd, 0.12, 1), Vector3(rad.call(dy), 0.12, 1)]), 16), t * KitMesh.xf(Vector3(0, dy, 0)))
		for k: int in 8:
			var a0: float = TAU * k / 8.0
			var a1: float = TAU * (k + 1) / 8.0
			b.rod("dark_steel", t * Vector3(cos(a0) * rad.call(dy - 1.2), dy - 1.2, sin(a0) * rad.call(dy - 1.2)), t * Vector3(cos(a0) * rd, dy, sin(a0) * rd), 0.05, 6)
			KitProps.railing(b, t, Vector3(cos(a0) * rd, dy + 0.12, sin(a0) * rd), Vector3(cos(a1) * rd, dy + 0.12, sin(a1) * rd), 1.0, "paint:rail", st)
	var top_deck: float = decks[decks.size() - 1]
	KitProps.ladder(b, t * KitMesh.xf(Vector3(0, 4.1, -(r0 + 0.1)), Vector3(0, 180, 0)) * KitMesh.xf(Vector3.ZERO, Vector3(-2.0, 0, 0)), top_deck - 4.3)
	# The flue: a square duct from the furnace side, up and into the shaft, on two trestles.
	var duct_key: String = "rusty" if ruined else "paint:pole"
	b.box(duct_key, Vector3(7.0, 1.7, 1.7), t * KitMesh.xf(Vector3(5.6, 6.4, 0)), 0.08)
	b.box(duct_key, Vector3(1.9, 4.4, 1.9), t * KitMesh.xf(Vector3(9.2, 4.4, 0)), 0.08)
	b.box("dark_steel", Vector3(0.18, 1.9, 1.9), t * KitMesh.xf(Vector3(4.0, 6.4, 0)), 0.03)
	b.box("dark_steel", Vector3(0.18, 1.9, 1.9), t * KitMesh.xf(Vector3(7.2, 6.4, 0)), 0.03)
	for x: float in [5.0, 7.6]:
		for z: float in [-0.7, 0.7]:
			b.rod("dark_steel", t * Vector3(x, 0, z * 1.6), t * Vector3(x, 5.6, z), 0.09, 8)
	b.box("concrete", Vector3(3.2, 2.4, 3.2), t * KitMesh.xf(Vector3(9.2, 1.2, 0)), 0.1)
	b.decal("chevrons", Vector2(2.6, 0.6), t * KitMesh.xf(Vector3(9.2, 1.5, 1.61)))
	# Slag pots on a short rail: cast iron bowls on trunnion carts.
	for k: int in 3:
		var pt: Transform3D = t * KitMesh.xf(Vector3(-6.0 + k * 3.4, 0, -7.5), Vector3(0, 0, -28.0 if ruined and k == 2 else 0.0))
		b.box("dark_steel", Vector3(2.4, 0.4, 1.8), pt * KitMesh.xf(Vector3(0, 0.75, 0)), 0.05)
		for sx: float in [-0.8, 0.8]:
			for sz: float in [-0.85, 0.85]:
				b.add("steel", KitMesh.bevel_cylinder(0.4, 0.16, 0.03, 12), pt * KitMesh.xf(Vector3(sx, 0.42, sz - 0.08 * signf(sz)), Vector3(90, 0, 0)))
		b.add("rusty", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.7, 0, 1), Vector3(1.25, 1.5, 1), Vector3(1.32, 1.5, 1), Vector3(1.32, 1.7, 1), Vector3(1.1, 1.7, 1), Vector3(0.6, 0.25, 1), Vector3(0, 0.25, 0)]), 14), pt * KitMesh.xf(Vector3(0, 0.95, 0)))
		if not ruined and k == 0:
			b.add("trim:warm", KitMesh.bevel_cylinder(0.98, 0.06, 0.01, 14), pt * KitMesh.xf(Vector3(0, 2.2, 0)))
	for z: float in [-8.2, -6.8]:
		b.rod("steel", t * Vector3(-9.0, 0.12, z), t * Vector3(3.6, 0.12, z), 0.07, 6)
	for k: int in 9:
		b.box("dark_steel", Vector3(0.25, 0.12, 2.2), t * KitMesh.xf(Vector3(-8.6 + k * 1.5, 0.06, -7.5)), 0.02)
	# Lamps: a warm glow in the mouth and a slow red lamp on the top gallery once woken.
	var lamp_mat: StandardMaterial3D = null
	if not ruined:
		b.add("trim:warm", KitMesh.bevel_cylinder(rad.call(full) - 0.45, 0.1, 0.02, 16), t * KitMesh.xf(Vector3(0, full - 2.2, 0)))
	commit(site, b, stage, "SmelterStack", {"brick": OchreSites.mat("stack_brick")})
	if ruined:
		drifts(site, pos, 4.6, 6, 661, 2.6)
	else:
		lamp_mat = StandardMaterial3D.new()
		lamp_mat.albedo_color = Color(0.5, 0.08, 0.05)
		lamp_mat.emission_enabled = true
		lamp_mat.emission = Color(1.0, 0.22, 0.12)
		var blink: OchreMotion = OchreMotion.blinker(lamp_mat, null, 6.0, 3.0)
		blink.name = "StackLamp"
		site.add_child(blink)
		for k: int in 2:
			var lm := MeshInstance3D.new()
			lm.mesh = ProcMesh.sphere(0.22, 8, 4)
			lm.material_override = lamp_mat
			lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			lm.set_meta("no_collide", true)
			lm.position = t * Vector3((rad.call(27.0) + 1.2) * (1.0 if k == 0 else -1.0), 28.35, 0)
			blink.add_child(lm)
		# The heat: one camera-facing card of wobbling air above the mouth.
		var heat := MeshInstance3D.new()
		heat.name = "StackHeat"
		var q := QuadMesh.new()
		q.size = Vector2(9.0, 15.0)
		heat.mesh = q
		heat.position = pos + Vector3(0, full + 0.2 + 7.5, 0)
		var hm := ShaderMaterial.new()
		hm.shader = preload("res://planet/planets/ochre/ochre_heat.gdshader")
		heat.material_override = hm
		heat.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		heat.extra_cull_margin = 10.0
		heat.visibility_range_end = 260.0
		heat.set_meta("no_collide", true)
		site.add_child(heat)
	return {"pos": t * Vector3(0, 0, 6.5), "top": pos + Vector3(0, h + 2.0, 0)}


# --- Sun-Glass Flats: the survey mast -------------------------------------------------------------

## A guyed triangular lattice mast, 34 m, banded oxide and cream, with a railed crow's nest, two
## drum antennas, a solar panel, a cup wheel and a lamp on top, and an instrument cabin at the
## foot. Ruined: folded over at two thirds, guys slack on the ground, dark. Woken: straight, the
## cups turning, the lamp swelling and fading every few seconds.
static func survey_mast(site: Node3D, pos: Vector3, face: float, stage: int) -> Dictionary:
	var ruined: bool = stage <= 1
	var st: String = OchreSites.kit_state(stage)
	var t := Transform3D(Basis(Vector3.UP, face), pos)
	var h: float = 34.0
	var w: float = 1.25
	var b := KitMesh.Builder.new(7700 + stage, OchreSites.KIT_PALETTE, st)
	var g := KitMesh.Builder.new(7750 + stage, OchreSites.KIT_PALETTE, st)  # guys: no collider
	var corner := func(i: int, y: float, tt: Transform3D) -> Vector3:
		var a: float = TAU * (i % 3) / 3.0 + PI / 6.0
		return tt * Vector3(cos(a) * w, y, sin(a) * w)
	var brk: float = 21.0
	var hinge: Transform3D = t * Transform3D(Basis(Vector3(1, 0, 0.3).normalized(), deg_to_rad(152.0)), Vector3(0, brk, 0)) * Transform3D(Basis(), Vector3(0, -brk, 0))
	var bays: int = 17
	for k: int in bays:
		var y0: float = h * k / bays
		var y1: float = h * (k + 1) / bays
		var tt: Transform3D = hinge if ruined and y0 >= brk - 0.01 else t
		var key: String = "paint:accent" if floori(k / 3.0) % 2 == 0 else "paint:main"
		for i: int in 3:
			b.rod(key, corner.call(i, y0, tt), corner.call(i, y1, tt), 0.11, 6)
			b.rod(key, corner.call(i, y1, tt), corner.call(i + 1, y1, tt), 0.06, 5)
			b.rod(key, corner.call(i + (k % 2), y0, tt), corner.call(i + 1 - (k % 2), y1, tt), 0.06, 5)
	b.add("concrete", KitMesh.bevel_cylinder(2.3, 0.6, 0.1, 12), t)
	b.box("dark_steel", Vector3(2.6, 0.14, 2.6), t * KitMesh.xf(Vector3(0, 0.66, 0)), 0.03)
	# Guys: three anchors, two heights (slack on the ground while ruined).
	for i: int in 3:
		var a: float = TAU * i / 3.0 + PI / 6.0 + face
		var anchor: Vector3 = pos + Vector3(cos(a), 0, sin(a)) * 12.5
		b.box("concrete", Vector3(1.3, 0.8, 1.3), KitMesh.xf(anchor + Vector3(0, 0.3, 0), Vector3(0, -rad_to_deg(a), 0)), 0.08)
		b.rod("dark_steel", anchor + Vector3(0, 0.7, 0), anchor + Vector3(0, 1.15, 0) - Vector3(cos(a), 0, sin(a)) * 0.3, 0.06, 6)
		var a0: Vector3 = anchor + Vector3(0, 1.1, 0) - Vector3(cos(a), 0, sin(a)) * 0.3
		if ruined:
			g.tube("dark_steel", PackedVector3Array([a0, a0 + Vector3(-cos(a) * 3.0, -0.95, -sin(a) * 3.0 + 1.0), a0 + Vector3(-cos(a) * 7.0 + 1.5, -1.0, -sin(a) * 7.0)]), 0.03, 5)
			g.rod("dark_steel", a0, corner.call(i, 12.0, t), 0.025, 5)
		else:
			g.rod("dark_steel", a0, corner.call(i, 16.0, t), 0.025, 5)
			g.rod("dark_steel", a0, corner.call(i, 29.0, t), 0.025, 5)
	# Up the mast: the crow's nest, drums, panel and vane (they go over with the top while ruined).
	var up: Transform3D = hinge if ruined else t
	var ny: float = 29.0
	b.add("dark_steel", KitMesh.bevel_cylinder(2.3, 0.1, 0.02, 12), up * KitMesh.xf(Vector3(0, ny, 0)))
	for k: int in 6:
		var a0: float = TAU * k / 6.0
		var a1: float = TAU * (k + 1) / 6.0
		KitProps.railing(b, up, Vector3(cos(a0) * 2.2, ny + 0.1, sin(a0) * 2.2), Vector3(cos(a1) * 2.2, ny + 0.1, sin(a1) * 2.2), 1.0, "paint:rail", st)
	for dd: Array in [[24.5, 0.0, 0.85], [18.0, 2.2, 0.65]]:
		var tt2: Transform3D = (up if float(dd[0]) > brk else t) * Transform3D(Basis(Vector3.UP, float(dd[1])), Vector3(0, float(dd[0]), 0))
		b.rod("dark_steel", tt2 * Vector3(0, 0, 0.6), tt2 * Vector3(0, 0, 1.9), 0.07, 6)
		b.add("paint:main", KitMesh.bevel_cylinder(float(dd[2]) * 1.5, 0.6, 0.08, 16), tt2 * KitMesh.xf(Vector3(0, 0, 1.8), Vector3(90, 0, 0)))
		b.add("paint:accent", KitMesh.bevel_cylinder(float(dd[2]) * 1.5 + 0.04, 0.12, 0.02, 16), tt2 * KitMesh.xf(Vector3(0, 0, 1.9), Vector3(90, 0, 0)))
	KitProps.solar_panel(b, t * KitMesh.xf(Vector3(0, 6.0, 1.4), Vector3(0, 0, 0)), Vector2(2.2, 1.3), st, 0.0)
	KitProps.ladder(b, t * KitMesh.xf(Vector3(0, 0.7, -0.68), Vector3(0, 180, 0)), (brk if ruined else ny) - 1.2)
	b.rod("paint:pole", up * Vector3(0, h, 0), up * Vector3(0, h + 2.6, 0), 0.05, 6)
	b.rod("paint:pole", up * Vector3(-0.9, h + 1.3, 0), up * Vector3(0.9, h + 1.3, 0), 0.03, 5)
	b.box("paint:accent", Vector3(0.04, 0.4, 0.7), up * KitMesh.xf(Vector3(-0.9, h + 1.6, -0.2)), 0.01)
	# The instrument cabin at the foot: a small shed on skids, door, vent, cable tray to the mast.
	var cab: Transform3D = t * KitMesh.xf(Vector3(4.6, 0, 1.0), Vector3(0, -90, 0))
	b.box("dark_steel", Vector3(3.4, 0.25, 2.6), cab * KitMesh.xf(Vector3(0, 0.2, 0)), 0.05)
	b.box("paint:main", Vector3(3.2, 2.5, 2.4), cab * KitMesh.xf(Vector3(0, 1.55, 0)), 0.1)
	b.box("paint:accent", Vector3(3.4, 0.16, 2.6), cab * KitMesh.xf(Vector3(0, 2.86, 0)), 0.04)
	KitProps.hatch(b, cab * KitMesh.xf(Vector3(-0.6, 0.32, 1.21)), Vector2(1.0, 2.0), st)
	KitProps.vent(b, cab * KitMesh.xf(Vector3(1.0, 1.9, 1.21)), Vector2(0.8, 0.5))
	b.decal("label_power", Vector2(1.4, 0.35), cab * KitMesh.xf(Vector3(1.0, 1.2, 1.21)))
	b.decal("num_0%d" % 5, Vector2(0.9, 0.9), cab * KitMesh.xf(Vector3(1.61, 1.6, 0), Vector3(0, 90, 0)))
	b.box("dark_steel", Vector3(0.3, 0.08, 3.4), t * KitMesh.xf(Vector3(2.3, 0.95, 0.5), Vector3(0, 60, 0)), 0.02)
	if ruined:
		KitProps.debris(b, t * KitMesh.xf(Vector3(-3.0, 0, 3.0)), 5.0, 18)
	commit(site, b, stage, "SurveyMast")
	commit(site, g, stage, "MastGuys", {}, false)
	if ruined:
		drifts(site, pos, 2.6, 4, 771, 1.5)
		return {"pos": t * Vector3(1.5, 0, 6.5), "top": pos + Vector3(0, brk + 2.0, 0)}
	# Cups and lamp.
	var cb := KitMesh.Builder.new(7790, OchreSites.KIT_PALETTE, st)
	for k: int in 3:
		var a: float = TAU * k / 3.0
		cb.rod("paint:pole", Vector3.ZERO, Vector3(cos(a) * 0.75, 0, sin(a) * 0.75), 0.025, 5)
		cb.add("paint:main", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.2, 0.06, 0), Vector3(0.26, 0.3, 1), Vector3(0.22, 0.3, 1), Vector3(0, 0.1, 0)]), 8), KitMesh.xf(Vector3(cos(a) * 0.75, 0, sin(a) * 0.75), Vector3(90, -rad_to_deg(a), 0)))
	var cups: OchreMotion = OchreMotion.spinner(Vector3.UP, 1.1)
	cups.name = "MastCups"
	cups.position = t * Vector3(0.9, h + 1.55, 0)
	site.add_child(cups)
	commit(cups, cb, stage, "Cups", {}, false)
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.albedo_color = Color(0.5, 0.08, 0.05)
	lamp_mat.emission_enabled = true
	lamp_mat.emission = Color(1.0, 0.25, 0.14)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.35, 0.22)
	light.omni_range = 16.0
	light.shadow_enabled = false
	light.distance_fade_enabled = true
	light.distance_fade_begin = 90.0
	light.distance_fade_length = 30.0
	var blink: OchreMotion = OchreMotion.blinker(lamp_mat, light, 5.0, 3.2)
	blink.name = "MastLamp"
	blink.position = t * Vector3(0, h + 2.8, 0)
	site.add_child(blink)
	blink.add_child(light)
	var lm := MeshInstance3D.new()
	lm.mesh = ProcMesh.sphere(0.3, 10, 5)
	lm.material_override = lamp_mat
	lm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lm.set_meta("no_collide", true)
	blink.add_child(lm)
	return {"pos": t * Vector3(1.5, 0, 6.5), "top": pos + Vector3(0, h + 3.0, 0)}


# --- Truck Stop OH-7: the sign --------------------------------------------------------------------

## The stop's roadside sign: two posts, a board 6 m wide with "OH-7" on both faces, an arrow board
## under it, a row of lamps along the top. Ruined: leaning, the board hanging by one corner.
static func sign_pylon(site: Node3D, b: KitMesh.Builder, pos: Vector3, face: float, stage: int) -> void:
	var ruined: bool = stage <= 1
	var lean: Basis = Basis(Vector3(1, 0, 0.5).normalized(), deg_to_rad(5.0)) if ruined else Basis()
	var t := Transform3D(Basis(Vector3.UP, face) * lean, pos)
	var h: float = 13.0
	for sx: float in [-2.2, 2.2]:
		b.box("concrete", Vector3(1.2, 0.9, 1.2), Transform3D(Basis(Vector3.UP, face), pos) * KitMesh.xf(Vector3(sx, 0.3, 0)), 0.1)
		b.rod("paint:pole", t * Vector3(sx, 0.6, 0), t * Vector3(sx, h, 0), 0.2, 10)
	for k: int in 4:
		var y: float = 1.6 + k * 2.2
		var sgn: float = 1.0 if k % 2 == 0 else -1.0
		b.rod("paint:pole", t * Vector3(-2.2 * sgn, y, 0), t * Vector3(2.2 * sgn, y + 2.2, 0), 0.06, 6)
	var board: Transform3D = t * KitMesh.xf(Vector3(0, h - 1.2, 0), Vector3(0, 0, -24.0 if ruined else 0.0))
	if ruined:
		board = t * KitMesh.xf(Vector3(1.1, h - 2.4, 0.1), Vector3(4, 0, -27))
	b.box("paint:accent", Vector3(6.4, 3.2, 0.3), board, 0.08)
	b.box("paint:main", Vector3(6.0, 2.8, 0.34), board, 0.04)
	for sx: float in [-2.8, 2.8]:
		for sy: float in [-1.2, 1.2]:
			b.add("dark_steel", KitMesh.bolt(0.07, 0.05), board * KitMesh.xf(Vector3(sx, sy, 0.17), Vector3(90, 0, 0)))
	var ink := Color(0.33, 0.1, 0.07) if not ruined else Color(0.3, 0.2, 0.16)
	marking(site, "OH-7", board * Transform3D(Basis(), Vector3(0, -0.05, 0.18)), 2.3, ink, 420.0)
	marking(site, "OH-7", board * Transform3D(Basis(Vector3.UP, PI), Vector3(0, -0.05, -0.18)), 2.3, ink, 420.0)
	if not ruined:
		b.box("paint:main", Vector3(3.4, 1.2, 0.2), t * KitMesh.xf(Vector3(0, h - 4.1, 0)), 0.05)
		b.decal("arrow", Vector2(1.0, 1.0), t * KitMesh.xf(Vector3(-0.9, h - 4.1, 0.11), Vector3(0, 0, -90)))
		b.decal("label_power", Vector2(1.6, 0.4), t * KitMesh.xf(Vector3(0.6, h - 4.1, 0.11)))
		for k: int in 5:
			b.box("dark_steel", Vector3(0.3, 0.18, 0.5), t * KitMesh.xf(Vector3(-2.6 + k * 1.3, h + 0.55, 0.3)), 0.04)
			b.box("trim:warm", Vector3(0.22, 0.04, 0.3), t * KitMesh.xf(Vector3(-2.6 + k * 1.3, h + 0.45, 0.36)), 0.01)
		b.lights.append({"pos": t * Vector3(0, h - 1.0, 2.0), "color": KitMat.GLOW["warm"], "range": 12.0, "energy": 1.6})
	OchreSites._avoid.append([Vector2(pos.x, pos.z), 5.0])


# --- Spring Terraces: running water ---------------------------------------------------------------

## The spring's water leaving the dome: a stone flume on low piers from `from` (at height y0) to
## the pool's edge at `to`, where it falls into the water. Only once the spring is open.
static func flume(site: Node3D, b: KitMesh.Builder, from: Vector3, to: Vector3, y0: float, y1: float) -> void:
	var d: Vector3 = Vector3(to.x - from.x, 0, to.z - from.z)
	var l: float = d.length()
	var dir: Vector3 = d / l
	var yaw: float = atan2(dir.x, dir.z)
	var segs: int = 4
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var side: Vector3 = dir.cross(Vector3.UP).normalized()
	for k: int in segs:
		var f0: float = float(k) / segs
		var f1: float = float(k + 1) / segs
		var ya: float = lerpf(y0, y1, f0)
		var p0: Vector3 = from + d * f0 + Vector3(0, ya, 0)
		var p1: Vector3 = from + d * f1 + Vector3(0, ya, 0)
		var mid: Vector3 = (p0 + p1) * 0.5
		var seg_l: float = l / segs
		b.box("concrete", Vector3(1.5, 0.22, seg_l + 0.1), KitMesh.xf(mid + Vector3(0, -0.2, 0), Vector3(0, rad_to_deg(yaw), 0)), 0.04)
		for s: float in [-1.0, 1.0]:
			b.box("concrete", Vector3(0.2, 0.5, seg_l + 0.1), KitMesh.xf(mid + side * s * 0.65 + Vector3(0, 0.05, 0), Vector3(0, rad_to_deg(yaw), 0)), 0.04)
		b.box("concrete", Vector3(1.1, ya - 0.2, 0.7), KitMesh.xf(Vector3(mid.x, (ya - 0.3) * 0.5, mid.z), Vector3(0, rad_to_deg(yaw), 0)), 0.06)
		_flow_quad(st, p0 + Vector3(0, 0.12, 0), p1 + Vector3(0, 0.12, 0), side, 0.55, f0 * l, f1 * l, 0.0)
		# The step down to the next trough.
		var yb: float = lerpf(y0, y1, f1) if k < segs - 1 else 0.12
		_flow_quad(st, p1 + Vector3(0, 0.12, 0), p1 + dir * 0.18 + Vector3(0, yb - ya + 0.12, 0), side, 0.5, f1 * l, f1 * l + (ya - yb), 1.0)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "SpringWater"
	mi.mesh = st.commit()
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://planet/planets/ochre/ochre_flow.gdshader")
	var oa: Color = OchreSites._pal("oasis", Color(0.1, 0.55, 0.54))
	fm.set_shader_parameter("deep", Vector3(oa.r, oa.g, oa.b) * 0.7)
	fm.set_shader_parameter("shallow", Vector3(oa.r, oa.g, oa.b) * 1.25 + Vector3(0.12, 0.12, 0.12))
	mi.material_override = fm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_collide", true)
	site.add_child(mi)


static func _flow_quad(st: SurfaceTool, a: Vector3, c: Vector3, side: Vector3, half: float, v0: float, v1: float, fall: float) -> void:
	var pts: Array = [[a - side * half, Vector2(0, v0)], [a + side * half, Vector2(1, v0)], [c + side * half, Vector2(1, v1)], [c - side * half, Vector2(0, v1)]]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(fall, 0, 0))
		st.set_uv(pts[i][1])
		st.add_vertex(pts[i][0])
