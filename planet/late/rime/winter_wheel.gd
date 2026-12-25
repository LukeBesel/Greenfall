extends RefCounted
## [late] The Winter Wheel (docs/LATE_WORKS.md): Rime's landmark, a slow observation wheel 59 m tall on legs made
## from four old drilling derricks. Its face looks to +Z. Four stages:
##   1  The Four Derricks   the stone base in the snow, the legs, the bearings and the hub
##   2  The Great Rim       the double rim truss on its spokes, and the drives at its foot; it stands still
##   3  The Cabins          eighteen round cabins with lit windows, two boarding decks; it turns in four minutes
##   4  The Snow Star       six arms of icicle-glass, lamps along the spokes, the lantern plaza
## Parts: _frame.gd (base, legs, hub), _rim.gd (wheel, drives, star), _cabin.gd (cabin, decks), _plaza.gd,
## _root.gd (motion, night), _geo.gd (builder). On the ground nothing is beyond x 20, z 13; from 14 m up the rim
## reaches x 28.5.

const Geo := preload("winter_wheel_geo.gd")
const Frame := preload("winter_wheel_frame.gd")
const Rim := preload("winter_wheel_rim.gd")
const Cabin := preload("winter_wheel_cabin.gd")
const Plaza := preload("winter_wheel_plaza.gd")
const Root := preload("winter_wheel_root.gd")
const HUB := Vector3(0, Frame.HUB_Y, 0)


static func build(stage: int, opts: Dictionary) -> Node3D:
	stage = clampi(stage, 1, 4)
	var low: bool = opts.get("low", false)
	var seed_: int = int(opts.get("seed", 1))
	var root := Root.new()
	root.name = "WinterWheel"
	root.stage = stage
	var fresh := Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	var mats: Dictionary = _mats(root)

	# What stood before this stage goes into `old`, what it adds into `now`; the same for the turning parts.
	var old := Geo.new(seed_, {}, "restored")
	var now := Geo.new(seed_ + 1, {}, "restored")
	var old_turn := Geo.new(seed_ + 2, {}, "restored")
	var now_turn := Geo.new(seed_ + 3, {}, "restored")
	var b: Geo = now if stage == 1 else old
	Frame.base(b, stage, low)
	Frame.legs(b, low)
	Frame.bearings(b, low)
	b.add("snow", Frame.snow_field(stage, low))
	Frame.hub(now_turn if stage == 1 else old_turn, low)
	if stage >= 2:
		Rim.rim(now_turn if stage == 2 else old_turn, low)
		Rim.drives(now if stage == 2 else old, low)
		var tb := Geo.new(4, {}, "restored")
		Rim.tyre(tb)
		var xfs: Array[Transform3D] = []
		for i: int in 8:
			xfs.append(Rim.tyre_xf(i, 0.0))
		root.tyres = _many(fresh if stage == 2 else root as Node3D, "Tyres", _dress(tb.commit(), mats, ""), xfs)
	if stage == 2:
		Rim.rim_snow(now_turn)
	if stage >= 3:
		Cabin.decks(now if stage == 3 else old, low)
		_cabins(root, fresh if stage == 3 else root as Node3D, mats, low)
	if stage == 4:
		Rim.star(now_turn, low)
		Plaza.plaza(now, low)
		Plaza.curtain(now, low)
		_many(fresh, "Firs", Plaza.fir(), Plaza.fir_xfs())
	_mesh(root, old, "Works", mats, "")
	_mesh(fresh, now, "NewWorks", mats, "")
	_spun(root, root, old_turn, "Wheel", mats)
	var dress: Node3D = _spun(root, fresh, now_turn, "NewWheel", mats)
	if stage == 4:
		var lb := Geo.new(6, {}, "restored")
		Plaza.bulb(lb, Vector3.ZERO, 0.3)
		var xfs: Array[Transform3D] = []
		for p: Vector3 in Rim.lamps(low):
			xfs.append(Transform3D(Basis.IDENTITY, p))
		_many(dress, "Lamps", _dress(lb.commit(), mats, ""), xfs)
	root.pose()

	_lights(root, stage, low)
	_solid(root, stage, low)
	_facts(root, stage)
	root.set_night(0.0)
	return root


static func _mats(root: Root) -> Dictionary:
	var out: Dictionary = {}
	out["stone"] = KitMat.concrete("restored", Color(1.0, 1.03, 1.08))
	for q: Array in [["paint", false, false, 0.62], ["turn:paint", true, false, 0.62], ["cabin:paint", true, true, 0.12]]:
		var m := ShaderMaterial.new()
		m.shader = load("res://planet/late/rime/winter_wheel_steel.gdshader")
		m.set_shader_parameter("plate", KitMat._tex("metal_plate", "diff"))
		m.set_shader_parameter("arm", KitMat._tex("metal_plate", "arm"))
		m.set_shader_parameter("rusty", KitMat._tex("rusty_metal_02", "diff"))
		m.set_shader_parameter("turning", q[1])
		m.set_shader_parameter("instanced", q[2])
		m.set_shader_parameter("frost", q[3])
		m.set_shader_parameter("rust", 0.0 if q[2] else (0.25 if q[1] else 0.55))
		out[q[0]] = m
		root.night_mats.append(m)
	for q: String in ["window", "ice"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://planet/late/rime/winter_wheel_%s.gdshader" % q)
		out[q] = m
		root.night_mats.append(m)
	root.trim = KitMat.trim_vc(true).duplicate()
	out["trim"] = root.trim
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color(0.12, 0.09, 0.07)
	lit.roughness = 0.12
	lit.emission_enabled = true
	lit.emission = Color(1.0, 0.62, 0.3)
	lit.emission_energy_multiplier = 0.75
	out["lit"] = lit
	out["snow"] = KitMat.snow()
	out["rubber"] = KitMat.rubber()
	return out


## Puts the work's materials on a mesh by its surfaces' names; `kind` picks a variant of the steel.
static func _dress(am: ArrayMesh, mats: Dictionary, kind: String) -> ArrayMesh:
	for s: int in am.get_surface_count():
		var key: String = am.surface_get_name(s)
		am.surface_set_material(s, mats.get(kind + key, mats.get(key)))
	return am


static func _mesh(parent: Node3D, b: Geo, name_: String, mats: Dictionary, kind: String) -> void:
	if b.order.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = _dress(b.commit(), mats, kind)
	mi.set_meta("no_collide", true)     # the plain shapes of _solid stand in for it
	parent.add_child(mi)


static func _spun(root: Root, parent: Node3D, b: Geo, name_: String, mats: Dictionary) -> Node3D:
	var n := Node3D.new()
	n.name = name_
	n.position = HUB
	parent.add_child(n)
	root.spin.append(n)
	_mesh(n, b, "Mesh", mats, "turn:")
	return n


static func _many(parent: Node3D, name_: String, mesh: Mesh, xfs: Array[Transform3D]) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = name_
	mi.multimesh = mm
	parent.add_child(mi)
	return mm


static func _cabins(root: Root, parent: Node3D, mats: Dictionary, low: bool) -> void:
	var b := Geo.new(9, {}, "restored")
	Cabin.cabin(b, low)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _dress(b.commit(), mats, "cabin:")
	mm.instance_count = Rim.CABINS
	for i: int in Rim.CABINS:
		mm.set_instance_custom_data(i, Color.html(Cabin.COLOURS[i % 3]))
	root.cabins = mm
	var mi := MultiMeshInstance3D.new()
	mi.name = "Cabins"
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-29, 1, -3), Vector3(58, 60, 6))
	parent.add_child(mi)


static func _lights(root: Root, stage: int, low: bool) -> void:
	var put := func(l: Light3D, pos: Vector3, day: float, night: float) -> void:
		l.position = pos
		l.shadow_enabled = false
		root.add_child(l)
		root.night_lights.append({"light": l, "day": day, "night": night})
	# Floodlights on the ground, up the legs and over the wheel: front, front, back.
	for i: int in (1 if low else 3):
		var s := SpotLight3D.new()
		s.light_color = Color(0.8, 0.88, 1.0)
		s.light_specular = 0.3
		s.spot_range = 85.0
		s.spot_attenuation = 0.5
		s.spot_angle = 58.0 if low or i == 2 else 46.0
		var from: Vector3 = [Vector3(-10.0, 1.6, 12.0), Vector3(10.0, 1.6, 12.0), Vector3(0, 1.6, -13.0)][i]
		if low:
			from.x = 0.0
		s.look_at_from_position(from, Vector3(from.x * 0.2, 25.0, 0.0))
		put.call(s, from, 0.0, 9.0 if i < 2 else 11.0)
	var omni := func(pos: Vector3, reach: float, day: float, night: float) -> void:
		var o := OmniLight3D.new()
		o.light_color = Color(1.0, 0.72, 0.42)
		o.omni_range = reach
		put.call(o, pos, day, night)
	if stage < 4 or low:
		omni.call(Vector3(0, 6.0, 8.4), 20.0, 0.0, 6.0)
	if low:
		return
	omni.call(Vector3(0, 5.4, -7.2), 18.0, 0.0, 5.0)
	if stage == 4:
		for x: float in [-6.6, 6.6]:     # the plaza's lanterns
			omni.call(Vector3(x, 5.0, 9.2), 15.0, 0.0, 6.0)


## Plain shapes to stand on and bump into. In no render layer, so they are never drawn.
static func _solid(root: Node3D, stage: int, low: bool) -> void:
	var b := Geo.new(1, {})
	var pts: PackedVector2Array = Frame.outline()
	for i: int in 8:
		var p: Vector2 = pts[i]
		var q: Vector2 = pts[(i + 1) % 8]
		var out := Vector3(p.x + q.x, 0, p.y + q.y).normalized()
		b.add("solid", Geo.sheet(Vector3(p.x, -1.5, p.y), Vector3(q.x, -1.5, q.y), Vector3(q.x, Frame.TOP, q.y), Vector3(p.x, Frame.TOP, p.y), out))
	for k: int in range(1, 7):
		b.add("solid", Frame._tri(_v(pts[0]), _v(pts[k]), _v(pts[k + 1])))
	var ramp := func(z0: float, y0: float, z1: float, y1: float, hw: float, sz: float) -> void:
		var a := Vector3(0, y0, z0 * sz)
		var c := Vector3(0, y1, z1 * sz)
		var h := Vector3(hw, 0, 0)
		b.add("solid", Geo.sheet(a - h, a + h, c + h, c - h, Vector3(0, absf(z1 - z0), (y0 - y1) * sz).normalized()))
	ramp.call(Frame.HALF.y - 0.1, Frame.TOP + 0.01, 15.0, -1.2, Frame.STAIR_W * 0.5, 1.0)
	# The snow banks against the walls can be walked up.
	for q: Array in [[Vector3(-18, 0.75, -7.6), Vector3(-18, 0.75, 7.6), Vector3(-1, 0, 0)], [Vector3(18, 0.75, -7.6), Vector3(18, 0.75, 7.6), Vector3(1, 0, 0)], [Vector3(-14.6, 0.75, -11), Vector3(14.6, 0.75, -11), Vector3(0, 0, -1)],
			[Vector3(-14.6, 0.75, 11), Vector3(-3.8, 0.75, 11), Vector3(0, 0, 1)], [Vector3(3.8, 0.75, 11), Vector3(14.6, 0.75, 11), Vector3(0, 0, 1)]]:
		var o: Vector3 = (q[2] as Vector3) * 2.0 - Vector3(0, 1.1, 0)
		b.add("solid", Geo.sheet(q[0], q[1], q[1] + o, q[0] + o, (Vector3.UP * 2.0 + (q[2] as Vector3) * 1.1).normalized()))
	for sx: float in [-1.0, 1.0]:
		b.cube("solid", Vector3(0.8, 2.9, 2.2), KitMesh.xf(Vector3(sx * (Frame.STAIR_W * 0.5 + 0.35), 0.15, Frame.HALF.y + 0.75)))
		for sz: float in [-1.0, 1.0]:
			b.cube("solid", Vector3(3.8, 3.4, 3.8), KitMesh.xf(Vector3(sx * Frame.FOOT.x, 1.6, sz * Frame.FOOT.z)))
			var l: Array = Frame.leg_xf(sx, sz)
			var y: Vector3 = ((l[1] as Vector3) - (l[0] as Vector3)).normalized()
			b.cube("solid", Vector3(2.3, (l[0] as Vector3).distance_to(l[1]), 2.3), Transform3D(Basis(l[2], y, (l[2] as Vector3).cross(y)), Frame.leg_point(l, 0.5)))
	if not low:  # the old drill bit is not drawn on Low (Frame.base)
		b.cube("solid", Vector3(1.4, 2.6, 1.4), KitMesh.xf(Vector3(9.8, Frame.TOP + 1.2, 7.6)))
	if stage >= 2:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				b.cube("solid", Vector3(3.4, 8.0, 2.9), KitMesh.xf(Vector3(sx * 7.09, 4.8, sz * 4.35)))
	if stage >= 3:
		for sz: float in [-1.0, 1.0]:
			var d: Vector3 = Cabin.DECK
			b.cube("solid", Vector3(d.x * 2.0, 1.7, d.z - d.y), KitMesh.xf(Vector3(0, Cabin.DECK_Y - 0.85, sz * (d.y + d.z) * 0.5)))
			ramp.call(d.z - 0.05, Cabin.DECK_Y, d.z + Cabin.RUN, Frame.TOP, 2.05, sz)
			for sx: float in [-1.0, 1.0]:
				b.cube("solid", Vector3(0.12, 1.1, d.z - d.y), KitMesh.xf(Vector3(sx * (d.x - 0.08), Cabin.DECK_Y + 0.55, sz * (d.y + d.z) * 0.5)))
				b.cube("solid", Vector3(d.x - 2.1, 1.1, 0.12), KitMesh.xf(Vector3(sx * (d.x + 2.1) * 0.5, Cabin.DECK_Y + 0.55, sz * (d.z - 0.08))))
				b.cube("solid", Vector3(0.14, 2.6, Cabin.RUN), KitMesh.xf(Vector3(sx * 2.15, 2.2, sz * (d.z + Cabin.RUN * 0.5))))
			b.cube("solid", Vector3(d.x * 2.0, 1.1, 0.12), KitMesh.xf(Vector3(0, Cabin.DECK_Y + 0.55, sz * (d.y + 0.1))))  # nobody falls under a cabin
		b.cube("solid", Vector3(2.0, 2.3, 1.8), KitMesh.xf(Vector3(4.15, Cabin.DECK_Y + 1.1, 4.9)))
	if stage >= 4:
		for p: Vector2 in Plaza.POSTS:
			b.cube("solid", Vector3(0.5, 4.0, 0.5), KitMesh.xf(Vector3(p.x, Frame.TOP + 1.9, p.y)))
		for p: Vector2 in Plaza.TALL:
			b.cube("solid", Vector3(1.2, 2.6, 1.2), KitMesh.xf(Vector3(p.x, Frame.TOP + 1.2, p.y)))
		for p: Vector2 in Plaza.SMALL:
			b.cube("solid", Vector3(0.9, 1.4, 0.9), KitMesh.xf(Vector3(p.x, Frame.TOP + 0.6, p.y)))
		for p: Vector2 in Plaza.BENCHES:
			b.cube("solid", Vector3(2.3, 0.6, 0.6), KitMesh.xf(Vector3(p.x, Frame.TOP + 0.2, p.y), Vector3(0, -12.0 * signf(p.x), 0)))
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


static func _v(p: Vector2) -> Vector3:
	return Vector3(p.x, Frame.TOP, p.y)


static func _facts(root: Root, stage: int) -> void:
	root.set_meta("console", Vector3(0, 0, 16.0))
	root.set_meta("top", Vector3(0, [33.4, 54.9, 59.0, 59.0][stage - 1], 0))
	root.cams = [
		[[Vector3(24, 4, 38), Vector3(0, 15, 0), 3.0], [Vector3(-24, 26, 34), Vector3(0, 24, 0), 4.0]],
		[[Vector3(24, 6, 52), Vector3(0, 28, 0), 3.5], [Vector3(-40, 34, 52), Vector3(0, 31, 0), 4.5]],
		[[Vector3(9, 6, 27), Vector3(0, 8, 0), 3.5], [Vector3(-34, 44, 46), Vector3(0, 36, 0), 4.5]],
		[[Vector3(13, 5, 26), Vector3(0, 6, 4), 3.5], [Vector3(-26, 28, 56), Vector3(0, 32, 0), 4.0], [Vector3(20, 24, 92), Vector3(0, 30, 0), 5.0]],
	][stage - 1]
