extends RefCounted
## [late] The Great Orrery (docs/LATE_WORKS.md): Anvil's giant landmark, 53 m of cast iron on which the five
## planets go slowly round a sun of dark glass. Four stages:
##   1  The Great Gears  a round plinth of slag and iron, three great wheels half sunk round it, firelight below
##   2  The Dark Sun     the pillar with its gear housings, and the glass sun in iron claws, unlit
##   3  Three Worlds     the first arms: Tidewell, Verdance and Ochre, turning
##   4  Five Worlds      the mast with Rime and Anvil, all the moons, the sun lit, the planets lit at night
## Parts: great_orrery_geo.gd (builder), _parts.gd (what stands), _arms.gd (what turns), _planets.gd (the
## balls), _root.gd (motion, night).

const Geo := preload("great_orrery_geo.gd")
const Parts := preload("great_orrery_parts.gd")
const Arms := preload("great_orrery_arms.gd")
const Planets := preload("great_orrery_planets.gd")
const Root := preload("great_orrery_root.gd")
const IRON := preload("great_orrery_iron.gdshader")
const PLANET := preload("great_orrery_planet.gdshader")
const SUN := preload("great_orrery_sun.gdshader")
const HALO := preload("great_orrery_halo.gdshader")


static func build(stage: int, opts: Dictionary) -> Node3D:
	stage = clampi(stage, 1, 4)
	var low: bool = opts.get("low", false)
	var root := Root.new()
	root.name = "GreatOrrery"
	root.stage = stage
	var fresh := Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	var iron: ShaderMaterial = _iron(root, stage)

	# What was there before this stage goes into `old`, what it adds into `now`.
	var old := Geo.new(1, {})
	var now := Geo.new(2, {})
	var old_riv: Array[Transform3D] = []
	var now_riv: Array[Transform3D] = []
	Parts.plinth(now if stage == 1 else old, now_riv if stage == 1 else old_riv, low)
	if stage == 1:
		Parts.lid(now, now_riv)
	else:
		Parts.pillar(now if stage == 2 else old, now_riv if stage == 2 else old_riv, low)
		_sun(root, fresh if stage == 2 or stage == 4 else root as Node3D, stage, low)
		_wheels(root, fresh if stage == 2 else root as Node3D, iron)
		if stage < 4:
			Parts.cap(now if stage == 2 else old)
		else:
			Parts.mast(now)
	_mesh(root, old, "Standing", iron)
	_mesh(fresh, now, "Works", iron)
	if not low:
		_rivets(root, old_riv, iron)
		_rivets(fresh, now_riv, iron)
	for a: Dictionary in Arms.ARMS:
		if stage >= int(a["stage"]):
			_arm(root, fresh, a, stage, low)
	_lights(root, stage, low)

	var solid := MeshInstance3D.new()
	solid.name = "Solid"
	solid.mesh = Parts.solid(stage)
	solid.layers = 0
	solid.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(solid)
	_facts(root, stage)
	root.set_night(0.0)
	return root


static func _iron(root: Root, stage: int, foot: float = 1.0, sun_y: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = IRON
	m.set_shader_parameter("tex_alb", AssetLib.tex("rusty_metal_02", "diff"))
	m.set_shader_parameter("tex_nrm", AssetLib.tex("rusty_metal_02", "nor_gl"))
	m.set_shader_parameter("lit", 1.0 if stage == 4 else 0.0)
	m.set_shader_parameter("foot", foot)
	m.set_shader_parameter("sun_at", Vector3(0, Parts.SUN.y - sun_y, 0))
	root.night_mats.append(m)
	return m


static func _mesh(parent: Node3D, b: Geo, name_: String, mat: Material) -> void:
	if b.order.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = b.commit()
	mi.material_override = mat
	mi.set_meta("no_collide", true)  # Parts.solid stands in for it
	parent.add_child(mi)


static func _multi(parent: Node3D, name_: String, mesh: Mesh, xfs: Array[Transform3D], mat: Material) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i: int in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = name_
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _rivets(parent: Node3D, xfs: Array[Transform3D], mat: Material) -> void:
	if xfs.is_empty():
		return
	var b := Geo.new(3, {})
	b.add("iron:bare", Geo.rivet(0.095))
	_multi(parent, "Rivets", b.commit(), xfs, mat).visibility_range_end = 110.0


static func _wheels(root: Root, parent: Node3D, mat: Material) -> void:
	root.wheels = _multi(parent, "HouseWheels", Parts.house_wheel_mesh(), Parts.house_wheels(0.0), mat).multimesh


static func _sun(root: Root, parent: Node3D, stage: int, low: bool) -> void:
	var m := ShaderMaterial.new()
	m.shader = SUN
	m.set_shader_parameter("lit", 1.0 if stage == 4 else 0.0)
	root.night_mats.append(m)
	var s := SphereMesh.new()
	s.radius = Parts.SUN_R
	s.height = Parts.SUN_R * 2.0
	s.radial_segments = 32 if low else 56
	s.rings = 16 if low else 28
	var mi := MeshInstance3D.new()
	mi.name = "Sun"
	mi.mesh = s
	mi.material_override = m
	mi.position = Parts.SUN
	mi.set_meta("no_collide", true)
	parent.add_child(mi)
	if stage < 4:
		return
	var h := ShaderMaterial.new()
	h.shader = HALO
	root.night_mats.append(h)
	var q := QuadMesh.new()
	q.size = Vector2(44, 44)
	q.custom_aabb = AABB(Vector3(-22, -22, -22), Vector3(44, 44, 44))
	var halo := MeshInstance3D.new()
	halo.name = "Halo"
	halo.mesh = q
	halo.material_override = h
	halo.position = Parts.SUN
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	halo.set_meta("no_collide", true)
	parent.add_child(halo)


static func _arm(root: Root, fresh: Node3D, a: Dictionary, stage: int, low: bool) -> void:
	var arm := Node3D.new()
	arm.name = "Arm" + str(a["id"]).capitalize()
	arm.position.y = a["y"]
	(fresh if stage == int(a["stage"]) else root as Node3D).add_child(arm)
	_turn(root, arm, a["turn"], a["phase"])
	var iron: ShaderMaterial = _iron(root, stage, 0.0, a["y"])
	var b := Geo.new(4, {})
	Arms.girder(b, a, low)
	_mesh(arm, b, "Girder", iron)

	var at := Vector3(0, a["at"], a["reach"])
	var m := ShaderMaterial.new()
	m.shader = PLANET
	m.set_shader_parameter("kind", Planets.KIND[a["id"]])
	m.set_shader_parameter("radius", a["r"])
	m.set_shader_parameter("gain", 1.0 if stage == 4 else 0.4)
	root.night_mats.append(m)
	var ball := MeshInstance3D.new()
	ball.name = "Planet"
	ball.mesh = Planets.ball(a["id"], a["r"], low)
	ball.material_override = m
	ball.position = at
	ball.set_meta("no_collide", true)
	arm.add_child(ball)
	_turn(root, ball, 140.0, 0.0)
	if stage < 4:
		return
	for i: int in (a["moons"] as Array).size():
		var n := Node3D.new()
		n.name = "Moon%d" % i
		n.position = at
		arm.add_child(n)
		_turn(root, n, a["moons"][i][4], 70.0 + i * 75.0)
		var mb := Geo.new(6, {})
		Arms.moon(mb, a, a["moons"][i], i)
		_mesh(n, mb, "Moon", iron)


static func _turn(root: Root, n: Node3D, seconds: float, phase: float) -> void:
	n.rotation.y = deg_to_rad(phase)
	root.turning.append({"node": n, "rate": TAU / seconds, "phase": deg_to_rad(phase)})


static func _lights(root: Root, stage: int, low: bool) -> void:
	var omni := func(pos: Vector3, reach: float, day: float, night: float) -> void:
		var l := OmniLight3D.new()
		l.position = pos
		l.light_color = Color(1.0, 0.56, 0.28)
		l.omni_range = reach
		l.shadow_enabled = false
		root.add_child(l)
		root.night_lights.append({"light": l, "day": day, "night": night})
	omni.call(Vector3(0, 4.4, 14.5), 17.0, 0.0, 2.6)                                # the stair and the yard
	if stage == 4:
		omni.call(Parts.SUN, 48.0, 0.0, 5.0)                                        # the sun, on arms and ground
	if low:
		return
	for w: Array in Parts.WHEELS:                                                   # before each great wheel
		omni.call(Geo.at(w[0], 14.6, 2.6), 13.0, 0.0, 2.4)


static func _facts(root: Root, stage: int) -> void:
	root.set_meta("console", Vector3(0, 0, 17.5))
	root.set_meta("top", Vector3(0, [10.7, 46.4, 46.4, 53.3][stage - 1], 0))
	root.cams = [
		[[Vector3(-19, 5, 25), Vector3(0, 4, 0), 3.0], [Vector3(20, 13, 20), Vector3(0, 3.5, 0), 4.0]],
		[[Vector3(22, 5, 34), Vector3(0, 19, 0), 3.5], [Vector3(-16, 32, 24), Vector3(0, 32, 0), 4.0]],
		[[Vector3(-30, 6, 42), Vector3(0, 20, 0), 3.5], [Vector3(34, 27, 34), Vector3(0, 22, 0), 4.5]],
		[[Vector3(25, 6, 56), Vector3(0, 29, 0), 3.5], [Vector3(30, 46, 40), Vector3(0, 37, 0), 4.0], [Vector3(40, 30, 80), Vector3(0, 28, 0), 5.0]],
	][stage - 1]
