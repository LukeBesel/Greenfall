extends RefCounted
## [late] The Night Sun (docs/LATE_WORKS.md): Ochre's giant landmark, 74 m tall. It keeps the light of the
## two suns all day and gives it back over the pit at night. Four stages:
##   1  The Footing    stone terraces, the door arch and hall, 14 m of shaft with a crane at work on it
##   2  The Shaft      the whole tapering lattice, its warm glass climbing round it, closed by a glass lantern
##   3  The Gallery    a round glazed deck at 58 m under its own roof, and the lift
##   4  The Night Sun  the cut lens in its cradle inside twelve petals of mirrors
## Parts: night_sun_geo.gd (builder), _parts.gd (footing, shaft), _crown.gd (all above), _root.gd (motion, night).
## Kept free for the slide that leaves the gallery: nothing beyond 11 m from the axis between 12 and 56 m,
## and in front (|x| < 5) nothing beyond z = 6 from the terraces' floor up to 60 m.

const Geo := preload("night_sun_geo.gd")
const Parts := preload("night_sun_parts.gd")
const Crown := preload("night_sun_crown.gd")
const Root := preload("night_sun_root.gd")

const PALETTE: Dictionary = {"main": "#e2d8c6", "accent": "#a5482c", "frame": "#4a3428", "brace": "#75665a", "rail": "#d9a13c",
	"pipe": "#a5482c", "pole": "#4a3428", "crate": "#c8743a", "barrel": "#a5482c"}


static func build(stage: int, opts: Dictionary) -> Node3D:
	stage = clampi(stage, 1, 4)
	var low: bool = opts.get("low", false)
	var root := Root.new()
	root.name = "NightSun"
	root.stage = stage
	var fresh := Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	var mats: Dictionary = _mats(root)
	if stage == 4:
		_wash(root, mats)
	var top: int = Parts.LEVELS.size() - 1
	var seed_: int = int(opts.get("seed", 1))
	var old := Geo.new(seed_, PALETTE, "restored")
	var now := Geo.new(seed_ + 1, PALETTE, "restored")

	# What was there before this stage goes into `old`, what it adds into `now`.
	var b: Geo = now if stage == 1 else old
	Parts.footing(b, low)
	Parts.shaft(b, 0, Parts.CUT, low)
	if stage == 1:
		Crown.crane_base(now, Parts.LEVELS[Parts.CUT])
		var c := Geo.new(3, PALETTE, "restored")
		Crown.crane_top(c)
		root.crane = Node3D.new()
		root.crane.position.y = Parts.LEVELS[Parts.CUT] + 8.0
		fresh.add_child(root.crane)
		_mesh(root.crane, c, "Crane", mats)
	else:
		Parts.shaft(now if stage == 2 else old, Parts.CUT, top, low)
	if stage == 2:
		Crown.crown(now, low)
	if stage >= 3:
		var g: Geo = now if stage == 3 else old
		Crown.gallery(g, low)
		Crown.lift_frame(g, Parts.SILL, 61.0, low)
		var c := Geo.new(4, PALETTE, "restored")
		Crown.lift_car(c)
		root.lift = Node3D.new()
		root.lift.name = "Lift"
		root.lift.position.y = 1.2 if stage == 3 else 24.0
		(fresh if stage == 3 else root as Node3D).add_child(root.lift)
		_mesh(root.lift, c, "Cabin", mats)
	if stage == 3:
		Crown.lantern(now)
	if stage == 4:
		Crown.cradle(now, low)
		_lens(root, fresh, mats, low)
	if not old.order.is_empty():
		_mesh(root, old, "Tower", mats)
	_mesh(fresh, now, "Works", mats)

	# Repeats: the stair's treads and the bolts.
	var y1: float = Parts.LEVELS[Parts.CUT] - 0.4 if stage == 1 else 57.0
	_many(root, "Steps", Parts.step_mesh(), Parts.stair_steps(Parts.ROOF, y1), 160.0)
	if not low:
		_many(root, "Bolts", Parts.bolt_mesh(), Parts.bolts(0, Parts.CUT if stage == 1 else top), 90.0)

	_lights(root, fresh, stage, low)
	_solid(root, stage)
	_facts(root, stage)
	root.set_night(0.0)
	return root


static func _mats(root: Root) -> Dictionary:
	var out: Dictionary = {}
	out["stone"] = KitMat.concrete("restored", Color(1.2, 1.0, 0.78))
	out["concrete"] = KitMat.concrete("restored", Color(0.98, 0.93, 0.84))
	var g := ShaderMaterial.new()
	g.shader = load("res://planet/late/ochre/night_sun_glass.gdshader")
	out["sunglass"] = g
	var trim: ShaderMaterial = KitMat.trim_vc(true).duplicate()
	out["trim"] = trim
	root.trim = trim
	var pane := StandardMaterial3D.new()
	pane.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.albedo_color = Color(0.78, 0.72, 0.62, 0.16)
	pane.roughness = 0.06
	pane.metallic_specular = 0.7
	pane.cull_mode = BaseMaterial3D.CULL_DISABLED
	out["pane"] = pane
	root.night_mats.append(g)
	return out


## The second pass of paint and stone at night: the lens's light on them.
static func _wash(root: Root, mats: Dictionary) -> void:
	for key: String in ["paint", "stone", "concrete"]:
		var m: Material = (KitMat.paint_vc("restored") if key == "paint" else mats[key] as Material).duplicate()
		var w: ShaderMaterial = _shader(root, "wash")
		w.set_shader_parameter("stone", key != "paint")
		root.washed.append([m, w])
		mats[key] = m


static func _mesh(parent: Node3D, b: Geo, name_: String, mats: Dictionary) -> MeshInstance3D:
	var mi: MeshInstance3D = KitMesh.instance(b, "restored")
	mi.name = name_
	var am: ArrayMesh = mi.mesh as ArrayMesh
	for s: int in am.get_surface_count():
		var key: String = am.surface_get_name(s)
		if mats.has(key):
			mi.set_surface_override_material(s, mats[key])
	mi.set_meta("no_collide", true)  # the plain shapes of _solid stand in for it
	parent.add_child(mi)
	return mi


static func _many(parent: Node3D, name_: String, mesh: Mesh, xfs: Array[Transform3D], far: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = name_
	mi.multimesh = mm
	mi.visibility_range_end = far
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


static func _shader(root: Root, name_: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://planet/late/ochre/night_sun_%s.gdshader" % name_)
	root.night_mats.append(m)
	return m


static func _lens(root: Root, fresh: Node3D, mats: Dictionary, low: bool) -> void:
	var lens := MeshInstance3D.new()
	lens.name = "Lens"
	lens.mesh = Crown.lens_mesh(low)
	lens.material_override = _shader(root, "lens")
	lens.position = Crown.LENS
	lens.set_meta("no_collide", true)
	fresh.add_child(lens)
	mats["mirror"] = _shader(root, "mirror")
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Crown.petal_mesh(mats, PALETTE, low)
	mm.instance_count = Crown.PETALS
	for i: int in Crown.PETALS:
		mm.set_instance_transform(i, Root.petal_xf(i, 38.0))
	root.petals = mm
	var mi := MultiMeshInstance3D.new()
	mi.name = "Petals"
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-13, 60, -13), Vector3(26, 10, 26))
	fresh.add_child(mi)
	# The light in the air.
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	var q := QuadMesh.new()
	q.size = Vector2(150, 150)
	q.custom_aabb = AABB(Vector3(-75, -75, -75), Vector3(150, 150, 150))
	halo.mesh = q
	halo.material_override = _shader(root, "halo")
	halo.position = Crown.LENS
	var cone := MeshInstance3D.new()
	cone.name = "Fall"
	var b := Geo.new(1, {})
	b.ring("cone", PackedVector3Array([Vector3(40, 0, 0), Vector3(23, 28, 0), Vector3(7.2, 61, 0)]), 0.0, 360.0, 48)
	cone.mesh = b.commit()
	cone.material_override = _shader(root, "cone")
	for m: MeshInstance3D in [halo, cone]:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.set_meta("no_collide", true)
		fresh.add_child(m)
		root.night_only.append(m)


static func _lights(root: Root, fresh: Node3D, stage: int, low: bool) -> void:
	var omni := func(parent: Node3D, pos: Vector3, reach: float, day: float, night: float) -> void:
		var l := OmniLight3D.new()
		l.position = pos
		l.light_color = Color(1.0, 0.76, 0.5)
		l.omni_range = reach
		l.shadow_enabled = false
		parent.add_child(l)
		root.night_lights.append({"light": l, "day": day, "night": night})
	omni.call(root if stage > 1 else fresh, Vector3(0, 4.6, 3.1), 8.0, 1.3, 2.2)      # the hall
	if not low:
		omni.call(root if stage > 1 else fresh, Vector3(0, 4.8, 9.8), 17.0, 0.0, 2.6)   # the forecourt
	if stage == 4:
		var s := SpotLight3D.new()  # the pool on the ground
		s.name = "Pool"
		s.position = Vector3(0, 66, 0)
		s.rotation_degrees.x = -90.0
		s.spot_range = 150.0
		s.spot_angle = 57.0
		s.spot_angle_attenuation = 2.2
		s.spot_attenuation = 0.35
		s.light_color = Color(1.0, 0.77, 0.5)
		s.light_specular = 0.2
		s.shadow_enabled = false
		fresh.add_child(s)
		root.night_lights.append({"light": s, "day": 0.0, "night": 44.0})
	if low:
		return
	if stage == 1:
		omni.call(fresh, Vector3(-1.6, 18.5, 2.6), 14.0, 0.0, 2.2)                      # the crane's work lamp
	if stage == 2 or stage == 3:
		omni.call(root if stage > 2 else fresh, Vector3(0, 40, 0), 14.0, 0.0, 1.4)       # inside the shaft's waist
	if stage >= 3:
		omni.call(root if stage > 3 else fresh, Vector3(0, 60.3, 3.2), 11.0, 0.25, 2.6)  # the gallery
	if stage == 4:
		omni.call(fresh, Crown.LENS + Vector3(0, -0.5, 0), 18.0, 0.0, 5.0)               # the lens on its petals
		omni.call(fresh, Vector3(0, 50, 0), 26.0, 0.0, 4.0)                              # and thrown back up, under them


## Plain shapes to stand on and bump into. In no render layer, so they are never drawn.
static func _solid(root: Node3D, stage: int) -> void:
	var b := Geo.new(1, {})
	var add := func(profile: PackedVector3Array, a0: float, a1: float, sides: int, inward: bool = false) -> void:
		b.ring("solid", profile, a0, a1, sides, Transform3D.IDENTITY, inward)
	var y: float = Parts.SILL
	add.call(PackedVector3Array([Vector3(13, -1.5, 0), Vector3(13, 0.6, 0), Vector3(11, 0.6, 0), Vector3(11, y, 0), Vector3(0, y, 0)]), 0.0, 360.0, 36)
	add.call(PackedVector3Array([Vector3(9.5, y, 0), Vector3(9.5, 1.85, 0), Vector3(8.25, 1.85, 0), Vector3(7.85, 6.15, 0), Vector3(8.3, 6.2, 0), Vector3(8.3, 6.6, 0), Vector3(0, 6.6, 0)]), 40.5, 319.5, 28)
	add.call(PackedVector3Array([Vector3(4.9, y, 0), Vector3(4.9, 6.1, 0)]), 20.3, 339.7, 28, true)
	add.call(PackedVector3Array([Vector3(Parts.LIFT_R + 0.17, y, 0), Vector3(Parts.LIFT_R + 0.17, 6.05, 0)]), 0.0, 360.0, 12)
	for sx: float in [-1.0, 1.0]:
		b.cube("solid", Vector3(3.65, 5.4, 1.6), KitMesh.xf(Vector3(sx * 3.525, 3.9, 5.2)))
		b.cube("solid", Vector3(0.7, 2.7, 2.3), KitMesh.xf(Vector3(sx * 3.85, 0.45, 13.9)))
		b.cube("solid", Vector3(0.7, 0.75, 1.7), KitMesh.xf(Vector3(sx * 3.85, 0.95, 11.6)))
	b.cube("solid", Vector3(3.4, 1.4, 1.6), KitMesh.xf(Vector3(0, 6.0, 5.2)))
	for i: int in range(1, 7):
		b.cube("solid", Vector3(1.6, 5.5, 1.9), Geo.pol(i * 45.0 + 22.5) * KitMesh.xf(Vector3(0, 3.9, 8.5)))
	# Ramps under the steps (19 degrees), carried on below the ground.
	for q: Array in [[Vector3(0, 0.62, 12.7), Vector3(0, -0.9, 17.0)], [Vector3(0, y + 0.01, 10.75), Vector3(0, 0.55, 12.6)]]:
		var a: Vector3 = q[0]
		var c: Vector3 = q[1]
		var n := Vector3(0, c.z - a.z, a.y - c.y).normalized()
		var hw := Vector3(3.5, 0, 0)
		b.add("solid", Geo.sheet(a - hw, a + hw, c + hw, c - hw, n))
	var hi: float = Parts.LEVELS[Parts.CUT] if stage == 1 else 57.2
	var wall := PackedVector3Array()
	for k: int in Parts.LEVELS.size():
		if Parts.LEVELS[k] <= hi:
			wall.append(Vector3(Parts.rad(Parts.LEVELS[k]) + 0.3, Parts.LEVELS[k], 0))
	wall.append(Vector3(0, hi + 0.3, 0))
	b.ring("solid", wall, 22.5, 382.5, 8)
	if stage >= 3:
		var f: float = Crown.FLOOR
		add.call(PackedVector3Array([Vector3(5.4, 57.3, 0), Vector3(Crown.DECK_R, 57.7, 0), Vector3(Crown.DECK_R, f, 0), Vector3(0, f, 0)]), 0.0, 360.0, 48)
		var rail := PackedVector3Array([Vector3(Crown.RAIL_R - 0.04, f, 0), Vector3(Crown.RAIL_R - 0.04, 61.0, 0)])
		add.call(rail, Crown.GAP, 360.0 - Crown.GAP, 44, true)
		add.call(PackedVector3Array([Vector3(Crown.GLASS_R + 0.04, f, 0), Vector3(Crown.GLASS_R + 0.04, 61.0, 0)]), Crown.GAP, 360.0 - Crown.GAP, 44)
		add.call(PackedVector3Array([Vector3(Parts.LIFT_R + 0.17, f, 0), Vector3(Parts.LIFT_R + 0.17, 61.0, 0)]), 0.0, 360.0, 12)
		add.call(PackedVector3Array([Vector3(1.4, 61.0, 0), Vector3(7.0, 61.0, 0), Vector3(7.05, 61.4, 0), Vector3(0, 62.4, 0)]), 0.0, 360.0, 24)
	var mi := MeshInstance3D.new()
	mi.name = "Solid"
	var am := ArrayMesh.new()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.surf["solid"][0]
	arr[Mesh.ARRAY_INDEX] = b.surf["solid"][4]
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = am
	mi.layers = 0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


static func _facts(root: Root, stage: int) -> void:
	root.set_meta("console", Vector3(0, 0, 17.5))
	root.set_meta("top", Vector3(0, [31.0, 65.4, 68.8, 74.2][stage - 1], 0))
	if stage >= 3:
		root.set_meta("gallery", Vector3(0, Crown.FLOOR, 0))
		root.set_meta("gallery_gap", Vector3(0, Crown.FLOOR, Crown.DECK_R))
		root.set_meta("lift_column", Vector3(0, Parts.SILL, 0))
	root.cams = [
		[[Vector3(20, 5, 30), Vector3(0, 7, 0), 3.0], [Vector3(-14, 22, 24), Vector3(0, 17, 0), 4.0]],
		[[Vector3(26, 6, 34), Vector3(0, 22, 0), 3.5], [Vector3(-34, 44, 46), Vector3(0, 38, 0), 4.5]],
		[[Vector3(12, 40, 26), Vector3(0, 56, 0), 3.5], [Vector3(-13, 62, 22), Vector3(0, 59, 0), 4.5]],
		[[Vector3(24, 6, 42), Vector3(0, 52, 0), 3.5], [Vector3(-30, 74, 34), Vector3(0, 66, 0), 4.0], [Vector3(60, 30, 110), Vector3(0, 40, 0), 5.0]],
	][stage - 1]
