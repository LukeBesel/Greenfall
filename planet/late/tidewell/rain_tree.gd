extends RefCounted
## [late] The Rain Tree (docs/LATE_WORKS.md): Tidewell's landmark, a fountain the shape of a mangrove, 51 m tall.
## Four stages:
##   1  The Roots     a round basin with a rim walk and an island, the arching roots, their crown of low jets
##   2  The Trunk     the braid of old pipes, 31 m, a channel of water winding down it, a bud of small leaves
##   3  The Branches  five broad leaves of sea glass, each letting a curtain fall round the island
##   4  The Crown     twenty more leaves up to 51 m, water from leaf to leaf, mist
## Parts: rain_tree_geo.gd (builder), _works.gd (what is built, all sizes), _leaf.gd, _water.gd (what falls), _root.gd.
## Lumi walks: the rim (12 to 14.6 m out), three flights of steps, the causeway in front, the island inside the falls.

const Geo := preload("rain_tree_geo.gd")
const Works := preload("rain_tree_works.gd")
const Leaf := preload("rain_tree_leaf.gd")
const Water := preload("rain_tree_water.gd")
const Root := preload("rain_tree_root.gd")
const DIR := "res://planet/late/tidewell/rain_tree_"
const SEA_GLASS := Color(0.36, 0.88, 0.92)


static func build(stage: int, opts: Dictionary) -> Node3D:
	stage = clampi(stage, 1, 4)
	var low: bool = opts.get("low", false)
	var seed_: int = int(opts.get("seed", 1))
	var root := Root.new()
	root.name = "RainTree"
	var fresh := Node3D.new()
	fresh.name = "New"
	root.add_child(fresh)
	var mats: Dictionary = _mats(root, stage)

	# What was there before this stage goes into `old`, what it adds into `now`; the same for the falling water.
	var old := Geo.new(seed_, {}, "repaired")
	var now := Geo.new(seed_ + 1, {}, "repaired")
	var rain_old := Water.new(seed_, low)
	var rain := Water.new(seed_ + 2, low)
	var b: Geo = now if stage == 1 else old
	Works.basin(b, low)
	Works.roots(b, low)
	Works.hub(b, low)
	Works.braid(b, TOP_OF_ISLE, Works.HUB_Y, low, stage == 1)
	b.ring("pool", PackedVector3Array([Vector3(11.4, Works.POOL, 0), Vector3(5.5, Works.POOL, 0)]), 0.0, 360.0, 48)
	(rain if stage == 1 else rain_old).rim_jets()
	if stage == 1:
		Works.bowl(now, low)
		for m: Vector3 in Works.mouths():
			rain.jet(m, m * Vector3(2.35, 0, 2.35) + Vector3(0, Works.POOL, 0), 0.7, 0.24)
		rain.plume(Vector3(0, Works.HUB_Y + 1.0, 0), 4.2)
	if stage >= 2:
		b = now if stage == 2 else old
		var w: Water = rain if stage == 2 else rain_old
		Works.braid(b, Works.HUB_Y, Works.KNOT_Y, low, false)
		Works.knot(b, low)
		Works.spiral(b, low)
		w.veils()
		w.spout()
		if stage < 4:
			Works.bud(b, low)
			w.plume(Vector3(0, Works.KNOT_Y + 2.5, 0), 3.4)
			_leaves(fresh if stage == 2 else root as Node3D, "bud", mats, low)
	if stage >= 3:
		Works.low_branches(now if stage == 3 else old, low)
		_leaves(fresh if stage == 3 else root as Node3D, "low", mats, low)
		for l: Dictionary in Works.leaves("low"):
			(rain if stage == 3 else rain_old).leaf(l, [])
	if stage == 4:
		Works.crown(now, low)
		var under: Array[Dictionary] = Works.leaves("low")
		var wide: Array[Dictionary] = Works.leaves("wide")
		var mid: Array[Dictionary] = Works.leaves("mid")
		var high: Array[Dictionary] = Works.leaves("high")
		for l: Dictionary in wide:
			rain.leaf(l, under)
		for l: Dictionary in mid:
			rain.leaf(l, under + wide)
		for l: Dictionary in high:
			rain.leaf(l, under + wide + mid)
		for l: Dictionary in Works.leaves("top"):
			rain.leaf(l, under + wide + mid + high)
		for tier: String in ["wide", "mid", "high", "top"]:
			_leaves(fresh, tier, mats, low)
		_mist(fresh, root, low)
	if not old.order.is_empty():
		_mesh(root, old, "Tree", mats)
		root.add_child(rain_old.instance("RainOld", mats["fall"]))
	_mesh(fresh, now, "Works", mats)
	fresh.add_child(rain.instance("Rain", mats["fall"]))

	_lights(root, fresh, stage, low)
	_solid(root, stage)
	_facts(root, stage)
	root.set_night(0.0)
	return root


const TOP_OF_ISLE: float = 0.9


static func _mats(root: Root, stage: int) -> Dictionary:
	var out: Dictionary = {}
	for k: String in ["fall", "pool", "leaf", "shell", "mist"]:
		var m := ShaderMaterial.new()
		m.shader = load(DIR + k + ".gdshader")
		out[k] = m
		root.night_mats.append(m)
	var shell: ShaderMaterial = out["shell"]
	shell.set_shader_parameter("alb", AssetLib.tex("concrete_floor_worn_001", "diff"))
	shell.set_shader_parameter("arm", AssetLib.tex("concrete_floor_worn_001", "arm"))
	var core: ShaderMaterial = shell.duplicate()
	core.set_shader_parameter("core", 1.0)
	out["core"] = core
	root.night_mats.append(core)
	(out["pool"] as ShaderMaterial).set_shader_parameter("rings", [0.5, 0.6, 1.0, 1.0][stage - 1])
	# Old pipes off the rigs: the sea has had half of their paint.
	var paint: ShaderMaterial = KitMat.paint_vc("repaired").duplicate()
	for q: Array in [["patch_wear", 0.46], ["rust", 0.75], ["fade", 0.3], ["streaks", 0.85], ["edge_wear", 0.5], ["paint_normal_strength", 0.05]]:
		paint.set_shader_parameter(q[0], q[1])
	out["paint"] = paint
	out["trim"] = KitMat.trim_vc(true).duplicate()
	root.trim = out["trim"]
	return out


static func _mesh(parent: Node3D, b: Geo, name_: String, mats: Dictionary) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name_
	var am: ArrayMesh = b.commit()
	mi.mesh = am
	for s: int in am.get_surface_count():
		mi.set_surface_override_material(s, mats[am.surface_get_name(s)])
	mi.set_meta("no_collide", true)  # the plain shapes of _solid stand in for it
	parent.add_child(mi)


static func _leaves(parent: Node3D, tier: String, mats: Dictionary, low: bool) -> void:
	var all: Array[Dictionary] = Works.leaves(tier)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var kind: int = all[0]["kind"]
	var key: String = "_leaf%d" % kind
	if not mats.has(key):
		mats[key] = Leaf.mesh(kind, low, mats["leaf"])
	mm.mesh = mats[key]
	mm.instance_count = all.size()
	for i: int in all.size():
		mm.set_instance_transform(i, Works.leaf_xf(all[i]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Leaves_" + tier
	mi.multimesh = mm
	parent.add_child(mi)


static func _mist(fresh: Node3D, root: Root, low: bool) -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	q.material = root.night_mats[4]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = q
	mm.instance_count = 7 if low else 14
	for i: int in mm.instance_count:
		var a: float = i * 137.5
		var p: Vector3 = Geo.at(a, 7.5 + 3.0 * fposmod(i * 0.37, 1.0), 2.2 + 1.8 * fposmod(i * 0.61, 1.0))
		var s := Vector3(9.0, 5.5, 1.0)
		if i % 3 == 2:  # some hangs in the crown
			p = Geo.at(a, 5.0 + 6.0 * fposmod(i * 0.29, 1.0), 33.0 + 8.0 * fposmod(i * 0.43, 1.0))
			s = Vector3(12.0, 7.0, 1.0)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(s), p))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Mist"
	mi.multimesh = mm
	mi.custom_aabb = AABB(Vector3(-16, 0, -16), Vector3(32, 46, 32))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fresh.add_child(mi)


static func _lights(root: Root, fresh: Node3D, stage: int, low: bool) -> void:
	var omni := func(parent: Node3D, pos: Vector3, reach: float, energy: float) -> void:
		var l := OmniLight3D.new()
		l.position = pos
		l.light_color = SEA_GLASS
		l.omni_range = reach
		l.omni_attenuation = 0.8
		l.light_specular = 0.3
		l.shadow_enabled = false
		parent.add_child(l)
		root.night_lights.append({"light": l, "day": 0.0, "night": energy})
	var first: Node3D = fresh if stage == 1 else root as Node3D
	if low:
		omni.call(first, Vector3(0, 6.0, 9.5), 24.0, 2.4)
		if stage >= 2:
			omni.call(fresh if stage != 3 else root as Node3D, Vector3(0, 24.0, 6.0), 24.0, 2.0)
		return
	for d: float in [0.0, 120.0, 240.0]:
		omni.call(first, Geo.at(d, 9.6, 3.2), 17.0, 3.4)
	if stage == 2:
		omni.call(fresh, Vector3(0, 21.0, 6.5), 15.0, 1.6)
	if stage >= 3:
		omni.call(fresh if stage == 3 else root as Node3D, Vector3(0, 18.0, 5.5), 17.0, 1.7)
		omni.call(fresh, Vector3(0, 30.5, 6.0), 16.0, 1.6)
	if stage == 4:
		omni.call(fresh, Vector3(0, 39.5, 5.0), 17.0, 1.7)


## Plain shapes to stand on and bump into. In no render layer, so they are never drawn.
static func _solid(root: Node3D, stage: int) -> void:
	var b := Geo.new(1, {})
	var t: float = Works.TOP
	# From the outer wall over the walk, down the bank, across the bed, up to the island and the trunk.
	b.ring("solid", PackedVector3Array([Vector3(14.95, Works.FOOT, 0), Vector3(14.95, t, 0), Vector3(Works.RIM_IN, t, 0), Vector3(10.7, Works.BED, 0), Vector3(6.6, Works.BED, 0), Vector3(Works.ISLE, t, 0), Vector3(3.6, t, 0), Vector3(3.4, 1.6, 0), Vector3(2.8, 3.0, 0), Vector3(2.75, Works.HUB_Y, 0), Vector3(0, Works.HUB_Y + 1.0, 0)]), 0.0, 360.0, 54)
	if stage >= 2:
		b.ring("solid", PackedVector3Array([Vector3(2.5, Works.HUB_Y, 0), Vector3(2.2, Works.KNOT_Y, 0), Vector3(0, Works.KNOT_Y + 2.0, 0)]), 0.0, 360.0, 12)
	b.cube("solid", Vector3(2.6, 0.5, 8.0), KitMesh.xf(Vector3(0, t - 0.25, 8.5)))
	for d: float in Works.STAIRS:
		var f: Transform3D = Geo.pol(d)
		# A ramp of 28 degrees through the steps' edges, carried on below the ground.
		var hw := Vector3(1.68, 0, 0)
		var a := Vector3(0, t + 0.01, 14.2)
		var c := Vector3(0, t - 0.162 * 9.4, 17.02)
		b.add("solid", Geo.sheet(a - hw, a + hw, c + hw, c - hw, Vector3(0, c.z - a.z, a.y - c.y).normalized()), f)
		for sx: float in [-1.0, 1.0]:
			b.cube("solid", Vector3(0.5, 3.3, 1.3), f * KitMesh.xf(Vector3(sx * 1.92, -0.35, 14.95)))
			b.cube("solid", Vector3(0.5, 2.6, 1.36), f * KitMesh.xf(Vector3(sx * 1.92, -0.7, 16.24)))
	for d: float in Works.OUTER:
		var p: PackedVector3Array = Geo.radial(d, Works.outer_root(d), 1)
		for i: int in p.size() - 1:
			b.bar("solid", p[i], p[i + 1], 0.8, 7)
		b.ring("solid", PackedVector3Array([Vector3(1.05, Works.FOOT, 0), Vector3(1.0, 0.5, 0), Vector3(0, 0.6, 0)]), 0.0, 360.0, 10, KitMesh.xf(Geo.at(d, 15.86, 0)))
	for d: float in Works.INNER:
		var p: PackedVector3Array = Geo.radial(d, Works.inner_root(d), 1)
		for i: int in p.size() - 1:
			b.bar("solid", p[i], p[i + 1], 0.6, 7)
	for d: float in Works.lamp_degs():
		b.ring("solid", PackedVector3Array([Vector3(0.2, t, 0), Vector3(0.2, t + 0.95, 0), Vector3(0, t + 0.95, 0)]), 0.0, 360.0, 6, KitMesh.xf(Geo.at(d, 14.5, 0)))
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
	root.set_meta("console", Vector3(0, 0, 19.0))
	root.set_meta("top", Vector3(0, [14.5, 36.5, 36.5, 51.0][stage - 1], 0))
	root.cams = [
		[[Vector3(16, 5, 24), Vector3(0, 5, 0), 3.0], [Vector3(-20, 15, 22), Vector3(0, 4.5, 0), 4.0]],
		[[Vector3(12, 4, 26), Vector3(0, 15, 0), 3.5], [Vector3(-24, 30, 28), Vector3(0, 20, 0), 4.5]],
		[[Vector3(16, 5, 32), Vector3(0, 17, 0), 3.5], [Vector3(-26, 27, 27), Vector3(0, 19, 0), 4.0], [Vector3(6.05, 2.6, 1.3), Vector3(10.7, 4.9, 4.3), 4.0]],
		[[Vector3(22, 5, 44), Vector3(0, 27, 0), 3.5], [Vector3(-34, 50, 36), Vector3(0, 38, 0), 4.0], [Vector3(52, 24, 84), Vector3(0, 25, 0), 5.0]],
	][stage - 1]
