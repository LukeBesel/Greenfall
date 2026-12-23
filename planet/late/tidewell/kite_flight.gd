extends RefCounted
## [late] The Kite Flight: a launch mast built like a dredger's gantry and rigged like a boat, and a glider of spars
## and sailcloth that Lumi flies out over Tidewell's sea and down to a landing deck by the yard
## (systems/late/late_ride.gd). +Z towards the yard, the ground at y = 0.
##   stage 1  The Launch Mast: pontoon, mast, lift, launch deck and rail, streamers, the glider, the landing deck
##   stage 2  The Night Rigging: two tall side sails, rows of signal flags, a second glider in another pattern,
##            lit wing edges, landing lights, floating lanterns under the route
## The line is kite_flight_path.gd, the solid parts kite_flight_mast.gd, the glider kite_flight_glider.gd, cloth
## kite_flight_cloth.gd, what the ride asks for kite_flight_root.gd.

const Path := preload("kite_flight_path.gd")
const Mast := preload("kite_flight_mast.gd")
const Glider := preload("kite_flight_glider.gd")
const Cloth := preload("kite_flight_cloth.gd")
const Root := preload("kite_flight_root.gd")
const CLOTH := preload("kite_flight_cloth.gdshader")

const GLOBE_R: float = 1300.0
const WIND := Vector3(0.93, -0.1, -0.36)


static func build(stage: int, opts: Dictionary) -> Node3D:
	stage = clampi(stage, 1, 2)
	var low: bool = opts.get("low", false)
	var root: Root = Root.new()
	root.name = "KiteFlight"
	root.stage = stage
	root.glow = ShaderMaterial.new()
	root.glow.shader = KitMat.TRIM_SHADER
	root.glow.set_shader_parameter("powered", 1.0)
	var fresh := Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	var old: Node3D = fresh if stage == 1 else root
	var cloth_mat: ShaderMaterial = _cloth_mat(root, 0.45, 0.16)
	var sail_mat: ShaderMaterial = _cloth_mat(root, 0.3, 0.3)
	var tall_mat: ShaderMaterial = _cloth_mat(root, 0.3, 0.42)
	tall_mat.set_shader_parameter("lamp_h", 9.0)

	var b := _builder(opts)
	Mast.pontoon(b, low)
	Mast.lattice(b, low)
	_mesh(old, root, b, "Mast")
	b = _builder(opts)
	Mast.launch(b, low)
	Mast.lift_guides(b, low)
	Mast.landing(b)
	_mesh(old, root, b, "Decks")
	b = _builder(opts)
	Mast.lift_car(b)
	root.lift_car = _mesh(old, root, b, "LiftCar")
	root.lift_car.position = Vector3(0, Mast.FLOOR + 0.12, Mast.LIFT_Z)
	_streamers(old, cloth_mat)

	# The gliders: one on the rail, one that shows on the landing deck after a flight, in stage 2 one hung up.
	b = _builder(opts)
	Glider.frame(b, low)
	if stage == 2:
		Glider.edges(b)
	var frame: ArrayMesh = b.commit()
	root.sails.append(Glider.sails(0, low))
	if stage == 2:
		root.sails.append(Glider.sails(1, low))
	root.car = _glider(old, root, frame, sail_mat, "Glider")
	root.car.transform = Path.frame(0.0)
	root.car.set_meta("seat", Vector3.ZERO)
	root.landed = _glider(root, root, frame, sail_mat, "Landed")
	root.landed.visible = false
	if stage == 2:
		root.spare = _glider(fresh, root, frame, sail_mat, "Spare")
		root.spare.transform = Transform3D(Basis(Vector3.LEFT, Vector3.FORWARD, Vector3.DOWN), Vector3(0, 14.6, -4.7))  # nose up, its sails to the sea
		_dressing(fresh, root, opts, cloth_mat, tall_mat)
	root.wear(stage - 1)
	_lights(old, fresh, root, stage, low)
	_solid(old)
	root.set_meta("console", Vector3(-5.0, 0.0, 12.0))
	root.set_meta("top", Vector3(0.0, Mast.TOP + 0.45, 2.2))
	return root


static func _builder(opts: Dictionary) -> KitMesh.Builder:
	return KitMesh.Builder.new(int(opts.get("seed", 1)), {}, "restored")


static func _cloth_mat(root: Root, sway: float, lit: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = CLOTH
	m.set_shader_parameter("sway", sway)
	m.set_shader_parameter("lit", lit)
	root.cloth.append(m)
	return m


static func _paint(mi: MeshInstance3D, root: Root) -> void:
	KitMat.apply(mi, "restored")
	var am: ArrayMesh = mi.mesh
	for i: int in am.get_surface_count():
		if am.surface_get_name(i) == "trim":
			mi.set_surface_override_material(i, root.glow)
	mi.set_meta("no_collide", true)


static func _mesh(parent: Node3D, root: Root, b: KitMesh.Builder, name_: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = b.commit()
	_paint(mi, root)
	parent.add_child(mi)
	return mi


static func _cloth_mesh(parent: Node3D, c: Cloth, m: Material, name_: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = c.commit()
	mi.material_override = m
	mi.set_meta("no_collide", true)
	parent.add_child(mi)
	return mi


static func _glider(parent: Node3D, root: Root, frame: ArrayMesh, m: Material, name_: String) -> Node3D:
	var g := MeshInstance3D.new()
	g.name = name_
	g.mesh = frame
	_paint(g, root)
	parent.add_child(g)
	var s := MeshInstance3D.new()
	s.name = "Sails"
	s.mesh = root.sails[0]
	s.material_override = m
	s.set_meta("no_collide", true)
	g.add_child(s)
	return g


static func _streamers(parent: Node3D, m: Material) -> void:
	var c := Cloth.new()
	for sx: float in [-1.0, 1.0]:
		c.streamer(Vector3(sx * Mast.YARD_X, Mast.YARD_Y - 0.1, 2.2), WIND * 7.0, 1.3, Cloth.CORAL, Cloth.CREAM, sx)
	c.streamer(Vector3(0, Mast.TOP - 0.5, 2.2), WIND * 9.5, 1.7, Cloth.CORAL, Cloth.CREAM, 0.4)
	# A screen of cloth hangs from the launch deck's edges: it takes the wind off whoever is getting ready.
	var x0: float = Mast.DECK_X + 0.06
	var z0: float = Mast.DECK_Z.x - 0.05
	var z1: float = Mast.DECK_Z.y + 0.05
	var y1: float = Mast.DECK - 0.36
	for side: Array in [[Vector3(-x0, y1, z1), Vector3(-x0, y1, z0), 8], [Vector3(x0, y1, z0), Vector3(x0, y1, z1), 8], [Vector3(-x0, y1, z0), Vector3(-0.8, y1, z0), 4], [Vector3(0.8, y1, z0), Vector3(x0, y1, z0), 4],
			[Vector3(-1.5, y1, z1), Vector3(-x0, y1, z1), 3], [Vector3(x0, y1, z1), Vector3(1.5, y1, z1), 3]]:
		var pieces: int = side[2]
		for i: int in pieces:
			var p: Vector3 = (side[0] as Vector3).lerp(side[1], float(i) / pieces)
			var q: Vector3 = (side[0] as Vector3).lerp(side[1], float(i + 1) / pieces)
			c.sheet(func(u: float, w: float) -> Vector3: return p.lerp(q, u) - Vector3(0, w * (1.25 + 0.55 * sin(u * PI)), 0), 6, 2, Cloth.CORAL if i % 2 == 0 else Cloth.CREAM, 0.1, i * 0.9)
	# The wind-sock on the landing deck: a striped cone.
	var at: Vector3 = Mast.sock_at()
	var x: Vector3 = WIND.normalized()
	var y: Vector3 = Vector3.UP
	var z: Vector3 = x.cross(y).normalized()
	for i: int in 4:
		c.sheet(func(u: float, w: float) -> Vector3:
			var l: float = (i + w) / 4.0
			var r: float = lerpf(0.36, 0.16, l)
			return at + x * (0.1 + l * 2.1) + (y * cos(u * TAU) + z * sin(u * TAU)) * r - y * l * l * 0.35, 10, 1, Cloth.CORAL if i % 2 == 0 else Cloth.CREAM, 0.0, 0.0)
	_cloth_mesh(parent, c, m, "Streamers")


# --- stage 2 ------------------------------------------------------------------------------------------

static func _dressing(parent: Node3D, root: Root, opts: Dictionary, flags_mat: Material, sail_mat: Material) -> void:
	var low: bool = opts.get("low", false)
	var b := _builder(opts)
	var c := Cloth.new()
	var s := Cloth.new()
	# Two tall sails between the yard and booms at the sides, cream with broad coloured bands.
	for sx: float in [-1.0, 1.0]:
		var top_in := Vector3(sx * 5.2, Mast.YARD_Y - 1.0, 2.3)
		var top_out := Vector3(sx * 7.9, Mast.YARD_Y - 0.5, -1.9)
		var foot_in := Vector3(sx * 6.0, 4.5, 3.4)
		var foot_out := Vector3(sx * 8.7, 4.1, -2.6)
		var belly := Vector3(sx * 0.15, 0, -0.75)
		var bands: Array = [[0.0, 0.1, Cloth.TEAL], [0.1, 0.24, Cloth.CREAM], [0.24, 0.42, Cloth.CORAL], [0.42, 0.58, Cloth.CREAM], [0.58, 0.76, Cloth.CORAL], [0.76, 0.92, Cloth.CREAM], [0.92, 1.0, Cloth.TEAL]]
		for q: Array in bands:
			for half: int in 2:
				s.sheet(func(u: float, w: float) -> Vector3:
					var h: float = lerpf(q[0], q[1], u)
					var x: float = (half + w) * 0.5
					return foot_in.lerp(foot_out, x).lerp(top_in.lerp(top_out, x), h) + belly * 4.0 * x * (1.0 - x) * sin(PI * h), 3, 3 if low else 5, q[2], 0.0, sx)
		b.tube(Mast.PLANK, PackedVector3Array([foot_in + Vector3(sx * -0.35, -0.3, 0.75), foot_out + Vector3(sx * 0.05, -0.35, -0.12)]), 0.15, 8)
		b.tube(Mast.CORAL, PackedVector3Array([foot_out + Vector3(sx * -0.42, -0.34, 0.9), foot_out + Vector3(sx * 0.07, -0.35, -0.17)]), 0.19, 8)
		b.tube(Mast.WHITE, PackedVector3Array([Vector3(sx * 6.15, Mast.FLOOR, 2.9), Vector3(sx * 6.25, 4.2, 2.9)]), 0.13, 8)
		b.tube(Mast.WHITE, PackedVector3Array([Vector3(sx * 5.9, Mast.FLOOR, 2.4), foot_in.lerp(foot_out, 0.72) + Vector3(0, -0.4, 0)]), 0.11, 8)
		b.tube(Mast.PLANK, PackedVector3Array([top_in + Vector3(sx * -0.2, 0.15, 0.3), top_out + Vector3(sx * 0.1, 0.15, -0.2)]), 0.13, 8)
		b.tube(Mast.ROPE, PackedVector3Array([foot_out, top_out]), 0.05, 5)
		b.tube(Mast.ROPE, PackedVector3Array([foot_in, top_in]), 0.05, 5)
		# Rows of signal flags: down in front from the deck to the pontoon, down at the back from the yard's end,
		# and dressed over the top from the masthead to the yard and on to the deck.
		var deck := Vector3(sx * 4.75, Mast.DECK - 0.4, 4.7)
		var corner := Vector3(sx * 6.0, 1.7, 6.15)
		b.tube(Mast.ROPE, PackedVector3Array([deck, corner]), 0.04, 5)
		c.flags(deck, corner, 11 if low else 13, Vector2(1.3, 1.45), 0.0, 0 if sx < 0 else 3)
		var after := Vector3(sx * 6.0, 1.7, -6.15)
		var bow := Vector3(sx * 0.7, 30.6, -8.3)
		b.tube(Mast.ROPE, PackedVector3Array([bow, after]), 0.04, 5)
		c.flags(bow, after, 11 if low else 13, Vector2(1.3, 1.45), 0.0, 1 if sx < 0 else 4)
		var head := Vector3(sx * 0.3, Mast.TOP - 0.7, 2.2)
		var end := Vector3(sx * (Mast.YARD_X - 0.1), Mast.YARD_Y + 0.35, 2.2)
		c.flags(head, end, 6, Vector2(1.05, 1.0), 0.3, 4 if sx < 0 else 1)
		# On from the yard's end to a post at the deck's fore corner, clear of the wings.
		var post := Vector3(sx * (Mast.DECK_X + 0.05), Mast.DECK + 2.6, Mast.DECK_Z.x)
		b.tube(Mast.WHITE, PackedVector3Array([post - Vector3(0, 2.7, 0), post + Vector3(0, 0.15, 0)]), 0.09, 8)
		b.tube(Mast.ROPE, _sag(end, post, 0.2), 0.035, 5)
		c.flags(end, post, 5, Vector2(1.0, 0.95), 0.2, 2 if sx < 0 else 5)
	_cloth_mesh(parent, s, sail_mat, "SideSails")
	_cloth_mesh(parent, c, flags_mat, "Flags")
	# Landing lights: lamps let into the deck's edges, a bar across the near end; lights along the rail.
	var L: Vector3 = Mast.LAND
	var hx: float = Mast.LAND_SIZE.x * 0.5
	var hz: float = Mast.LAND_SIZE.y * 0.5
	for i: int in 8:
		for sx: float in [-1.0, 1.0]:
			b.cyl("trim:#ffa347", 0.11, 0.09, KitMesh.xf(L + Vector3(sx * (hx - 0.14), 0.14, lerpf(-hz + 0.9, hz - 0.9, i / 7.0))), 0.03, 8)
	b.box("trim:#8fe6ee", Vector3(Mast.LAND_SIZE.x - 1.2, 0.08, 0.1), KitMesh.xf(L + Vector3(0, -0.12, -hz - 0.03)), 0.02)
	for i: int in 9:
		var f: Transform3D = Path.frame(0.4 + i * 0.8)
		for sx: float in [-1.0, 1.0]:
			b.box("trim:#ffa347", Vector3(0.05, 0.08, 0.3), f * KitMesh.xf(Vector3(sx * (Glider.GAUGE + 0.27), -Glider.SKID - 0.12, 0)), 0.015)
	# Cords of small lamps up the mast's corners.
	for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		for i: int in 11:
			var p: Vector3 = Mast.leg(q.x, q.y, 6.6 + i * 2.35) + Vector3(q.x, 0, q.y).normalized() * 0.36
			b.box("trim:#ffa347", Vector3(0.14, 0.42, 0.14), KitMesh.xf(p), 0.04)
	# The rack the other glider hangs on.
	for sx: float in [-1.0, 1.0]:
		b.tube(Mast.RIG, PackedVector3Array([Mast.leg(sx, -1, 14.6), Vector3(sx * 0.62, 14.7, -4.15)]), 0.1, 6)
		b.tube(Mast.RIG, PackedVector3Array([Mast.leg(sx, -1, 11.6), Vector3(sx * 0.62, 13.3, -4.15)]), 0.1, 6)
	_mesh(parent, root, b, "Rigging")
	_lanterns(parent, root, opts)


static func _sag(a: Vector3, b: Vector3, deep: float) -> PackedVector3Array:
	var p := PackedVector3Array()
	for k: int in 11:
		var t: float = k / 10.0
		p.append(a.lerp(b, t) - Vector3(0, deep * 4.0 * t * (1.0 - t), 0))
	return p


## Lanterns on floats under the route, on alternate sides of it, where he flies over open water.
static func lantern_spots() -> Array[Vector3]:
	var out: Array[Vector3] = []
	var s: float = 34.0
	var k: int = 0
	while s < Path.length() - 62.0:
		var f: Transform3D = Path.frame(s)
		var r: Vector3 = (f.basis.x * Vector3(1, 0, 1)).normalized()
		var p: Vector3 = f.origin + r * (3.2 if k % 2 == 0 else -3.2)
		out.append(Vector3(p.x, -(p.x * p.x + p.z * p.z) / (2.0 * GLOBE_R), p.z))
		s += 14.0
		k += 1
	return out


static func _lanterns(parent: Node3D, root: Root, opts: Dictionary) -> void:
	var b := _builder(opts)
	# A cork float with a coral band, deep enough for a swell or a bank of sand, and a lantern in a cage.
	b.add("wood:#b08a58", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.9, 0), Vector3(0.4, -0.9, 0), Vector3(0.75, -0.2, 0), Vector3(0.8, 0.1, 1), Vector3(0.66, 0.26, 1), Vector3(0, 0.3, 0)]), 12))
	b.cyl(Mast.CORAL, 0.83, 0.16, KitMesh.xf(Vector3(0, -0.04, 0)), 0.04, 12)
	b.cyl("trim:#ff9a3c", 0.36, 0.8, KitMesh.xf(Vector3(0, 0.5, 0)), 0.12, 10)
	b.cyl(Mast.TEAL, 0.42, 0.1, KitMesh.xf(Vector3(0, 0.42, 0)), 0.03, 10)
	b.add(Mast.TEAL, KitMesh.lathe(PackedVector3Array([Vector3(0.46, 1.28, 1), Vector3(0.46, 1.34, 1), Vector3(0.12, 1.6, 1), Vector3(0, 1.62, 0)]), 10))
	for i: int in 4:
		var d := Vector3(cos(i * PI * 0.5), 0, sin(i * PI * 0.5)) * 0.4
		b.tube(Mast.TEAL, PackedVector3Array([d + Vector3(0, 0.2, 0), d + Vector3(0, 1.32, 0)]), 0.025, 4)
	var mesh: ArrayMesh = b.commit()
	for i: int in mesh.get_surface_count():
		mesh.surface_set_material(i, root.glow if mesh.surface_get_name(i) == "trim" else KitMat.for_key(mesh.surface_get_name(i), "restored"))
	var at: Array[Vector3] = lantern_spots()
	if opts.has("ground"):  # the base's plateau is flat, so the round globe's height is wrong there
		for i: int in at.size():
			at[i].y = float((opts["ground"] as Callable).call(at[i]))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i: int in at.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, i * 1.7), at[i]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Lanterns"
	mi.multimesh = mm
	parent.add_child(mi)


# --- light and what stands solid -------------------------------------------------------------------------

static func _lights(old: Node3D, fresh: Node3D, root: Root, stage: int, low: bool) -> void:
	# [parent, place, range, energy, colour]: the foot, the deck, the mast's inside, the landing deck.
	var warm := Color(1.0, 0.72, 0.42)
	var spots: Array = [[old, Vector3(0, 4.6, 8.6), 15.0, 2.6, warm], [old, Vector3(0, 35.8, 1.0), 13.0, 2.2, warm]]
	if not low:
		spots.append([old, Vector3(1.6, 15.0, 0.9 if stage == 2 else -1.4), 26.0, 6.5, warm])
		spots.append([old, Mast.LAND + Vector3(0, 3.6, 1.0), 12.0, 2.0, warm])
		if stage == 2:
			spots.append([fresh, Vector3(0, 19.0, -4.6), 22.0, 4.5, warm])
			spots.append([root.car, Vector3(0, 2.3, 2.2), 8.0, 2.2, Color(1.0, 0.82, 0.6)])
	for q: Array in spots:
		var l := OmniLight3D.new()
		l.name = "Lamp"
		l.light_color = q[4]
		l.omni_range = q[2]
		l.light_energy = 0.0
		l.visible = false
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 220.0
		l.distance_fade_length = 60.0
		l.position = q[1]
		(q[0] as Node3D).add_child(l)
		root.lamps.append(l)
		root.energy.append(q[3])


## Plain shapes in a mesh no camera draws (SitePrefab.collision_for makes the collider from it).
static func _solid(parent: Node3D) -> void:
	var b := KitMesh.Builder.new(1)
	var k := "steel"
	var H: float = Mast.HALF
	var F: float = Mast.FLOOR
	b.box(k, Vector3(H * 2, 2.4, H * 2), KitMesh.xf(Vector3(0, F - 1.2, 0)), 0.01)
	b.box(k, Vector3(3.6, 0.6, 2.9), Mast.ramp_xf() * KitMesh.xf(Vector3(0, -0.3, 1.4)), 0.01)
	b.box(k, Vector3(5.0, 3.4, 5.0), KitMesh.xf(Vector3(0, F + 1.6, -0.4)), 0.01)
	for q: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		b.box(k, Vector3(0.9, 5.0, 0.9), KitMesh.xf(Mast.leg(q.x, q.y, F + 2.4)), 0.01)
		b.box(k, Vector3(1.2, 1.4, 1.2), KitMesh.xf(Vector3(q.x * 5.1, F + 0.6, q.y * 5.05)), 0.01)
	for sx: float in [-1.0, 1.0]:
		b.box(k, Vector3(0.12, 1.1, H * 2 - 0.4), KitMesh.xf(Vector3(sx * (H - 0.25), F + 0.55, 0)), 0.01)
		b.box(k, Vector3(H - 2.1, 1.1, 0.12), KitMesh.xf(Vector3(sx * (H + 1.7) * 0.5, F + 0.55, H - 0.2)), 0.01)
		b.box(k, Vector3(0.5, 4.0, 0.6), KitMesh.xf(Vector3(sx * 1.2, F + 2.0, Mast.LIFT_Z)), 0.01)
	b.box(k, Vector3(H * 2 - 0.4, 1.1, 0.12), KitMesh.xf(Vector3(0, F + 0.55, -H + 0.25)), 0.01)
	# Up there: the deck and its rails.
	var mid: float = (Mast.DECK_Z.x + Mast.DECK_Z.y) * 0.5
	var deep: float = Mast.DECK_Z.y - Mast.DECK_Z.x
	b.box(k, Vector3(Mast.DECK_X * 2, 0.4, deep), KitMesh.xf(Vector3(0, Mast.DECK - 0.2, mid)), 0.01)
	for sx: float in [-1.0, 1.0]:
		b.box(k, Vector3(0.1, 1.1, deep), KitMesh.xf(Vector3(sx * (Mast.DECK_X - 0.1), Mast.DECK + 0.55, mid)), 0.01)
	for z: float in [Mast.DECK_Z.x + 0.1, Mast.DECK_Z.y - 0.1]:
		b.box(k, Vector3(Mast.DECK_X * 2, 1.1, 0.1), KitMesh.xf(Vector3(0, Mast.DECK + 0.55, z)), 0.01)
	# The landing deck and its ramp.
	b.box(k, Vector3(Mast.LAND_SIZE.x, 2.6, Mast.LAND_SIZE.y), KitMesh.xf(Mast.LAND + Vector3(0, -1.3, 0)), 0.01)
	b.box(k, Vector3(4.5, 0.8, Mast.RAMP_LAND + 0.1), Mast.land_ramp() * KitMesh.xf(Vector3(0, -0.4, Mast.RAMP_LAND * 0.5)), 0.01)
	var mi := MeshInstance3D.new()
	mi.name = "Solid"
	mi.mesh = b.commit()
	mi.layers = 0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
