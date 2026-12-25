extends GutTest
## The hot side of the casting yard and what the whole yard is built with, straight from their own files
## (planet/planets/anvil/cast_fire_props.gd and cast_kit.gd): every piece stands on the ground, has only
## finite numbers, stays light and is really gone after it is freed; metal runs where it is told to; heat
## belongs to one model alone. The whole yard together: tests/test_anvil_cast_props.gd.

const Fire := preload("res://planet/planets/anvil/cast_fire_props.gd")
const Kit := preload("res://planet/planets/anvil/cast_kit.gd")

const SMALL_TRIS: int = 16000
const BIG_TRIS: int = 30000
const NEAR: float = 0.03      # how exactly a piece's lowest point is known


## Each maker, how high its lowest point is meant to be, and its limit of triangles.
func _pieces() -> Array:
	var out: Array = [
		[Fire.furnace, -0.6, BIG_TRIS],                          # its flue goes down into the ground
		[Fire.ladle, 0.055, SMALL_TRIS],                         # it rides on its rails
		[Fire.ladle_track.bind(0.0, -5.0, 4.0), 0.0, SMALL_TRIS],
		[Fire.vent, 0.005, SMALL_TRIS],
		[Fire.mould.bind("ring", "cold"), 0.0, SMALL_TRIS],
	]
	for kind: String in ["ring", "glass", "two_gates", "cool", "turning"]:
		out.append([Fire.mould.bind(kind), 0.0, SMALL_TRIS])
	return out


static func _orphans() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))


## Where `n` stands in the frame of `root` (nothing here is in the tree).
static func _in(root: Node, n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var at: Node = n
	while at != root and at != null:
		t = (at as Node3D).transform * t
		at = at.get_parent()
	return t


## Looks at every point a piece draws, hidden parts too: its corners in its own space and its triangles.
func _look(root: Node3D) -> Dictionary:
	var lo := Vector3(INF, INF, INF)
	var hi := -lo
	var tris: int = 0
	var sane: bool = true
	var inside: bool = true
	for n: Node in root.find_children("*", "Node3D", true, false):
		assert_true((n as Node3D).transform.is_finite(), "%s/%s stands somewhere" % [root.name, n.name])
	for n: Node in root.find_children("*", "Light3D", true, false):
		assert_false((n as Light3D).shadow_enabled, "%s: its light draws no shadows" % root.name)
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		var xf: Transform3D = _in(root, mi)
		for s: int in mi.mesh.get_surface_count():
			assert_not_null(mi.get_active_material(s), "%s/%s has a material on surface %d" % [root.name, mi.name, s])
			var a: Array = mi.mesh.surface_get_arrays(s)
			tris += AutoLod.triangles(a)
			var v: PackedVector3Array = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for p: Vector3 in v:
				sane = sane and p.is_finite()
				lo = lo.min(p)
				hi = hi.max(p)
			for q: Vector2 in (a[Mesh.ARRAY_TEX_UV] as PackedVector2Array):
				sane = sane and q.is_finite()
			for i: int in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
				inside = inside and i >= 0 and i < v.size()
	assert_true(sane, "%s: every number is finite" % root.name)
	assert_true(inside, "%s: every triangle has its corners" % root.name)
	return {"lo": lo, "hi": hi, "tris": tris}


static func _meshes(root: Node3D) -> Array[WeakRef]:
	var out: Array[WeakRef] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		out.append(weakref((n as MeshInstance3D).mesh))
	return out


## Frees a piece: none of its nodes and none of its meshes may stay. loose: the loose nodes there were before it.
func _goes(root: Node3D, loose: int) -> void:
	var nm: String = root.name
	var nodes: Array[int] = [root.get_instance_id()]
	for n: Node in root.find_children("*", "", true, false):
		nodes.append(n.get_instance_id())
	var meshes: Array[WeakRef] = _meshes(root)
	root.free()
	assert_eq(nodes.filter(func(id: int) -> bool: return is_instance_id_valid(id)).size(), 0, nm + ": no node is left")
	assert_eq(meshes.filter(func(m: WeakRef) -> bool: return m.get_ref() != null).size(), 0, nm + ": no mesh is left")
	assert_eq(_orphans(), loose, nm + ": no loose node is left")


## Raw arrays as the kit takes them: as many of each, whole triangles, finite, and normals one long.
func _sound(what: String, a: Array) -> void:
	var v: PackedVector3Array = a[KitMesh.ARR_V]
	var n: PackedVector3Array = a[KitMesh.ARR_N]
	var idx: PackedInt32Array = a[KitMesh.ARR_I]
	assert_gt(idx.size(), 0, what + " is there")
	assert_eq(idx.size() % 3, 0, what + ": whole triangles")
	assert_eq([n.size(), (a[KitMesh.ARR_C] as PackedColorArray).size(), (a[KitMesh.ARR_UV] as PackedVector2Array).size()], [v.size(), v.size(), v.size()], what + ": each corner has all it needs")
	var bad: int = 0
	for i: int in v.size():
		if not v[i].is_finite() or not n[i].is_finite() or absf(n[i].length() - 1.0) > 0.02:
			bad += 1
	for i: int in idx:
		if i < 0 or i >= v.size():
			bad += 1
	assert_eq(bad, 0, what + ": no bad corner")


## How many triangles of a closed shape round the origin are seen from inside (Godot's fronts run clockwise).
static func _inside_out(a: Array) -> int:
	var v: PackedVector3Array = a[KitMesh.ARR_V]
	var idx: PackedInt32Array = a[KitMesh.ARR_I]
	var out: int = 0
	for i: int in range(0, idx.size(), 3):
		var p: Vector3 = v[idx[i]]
		var q: Vector3 = v[idx[i + 1]]
		var r: Vector3 = v[idx[i + 2]]
		if (q - p).cross(r - p).dot(p + q + r) > 0.000001:
			out += 1
	return out


## The box round everything on a builder.
static func _box(b: KitMesh.Builder) -> AABB:
	var out := AABB()
	var first: bool = true
	for key: String in b.surf:
		for p: Vector3 in (b.surf[key][KitMesh.ARR_V] as PackedVector3Array):
			out = AABB(p, Vector3.ZERO) if first else out.expand(p)
			first = false
	return out


static func _param(root: Node3D, path: String, what: String) -> Variant:
	return ((root.get_node(path) as MeshInstance3D).get_active_material(0) as ShaderMaterial).get_shader_parameter(what)


func test_every_piece_stands_on_the_ground_and_leaves_nothing_behind() -> void:
	for row: Array in _pieces():
		var loose: int = _orphans()
		var one: Node3D = (row[0] as Callable).call()
		var got: Dictionary = _look(one)
		gut.p("%s: %d triangles, from %s to %s" % [one.name, got["tris"], got["lo"], got["hi"]])
		assert_almost_eq((got["lo"] as Vector3).y, float(row[1]), NEAR, "%s: its foot" % one.name)
		assert_gt((got["hi"] as Vector3).y, 0.05, "%s: seen above the ground" % one.name)
		assert_between(int(got["tris"]), 1, int(row[2]), "%s: triangles" % one.name)
		_goes(one, loose)
	assert_engine_error_count(0)
	assert_push_error_count(0)


func test_the_stream_fills_the_way_from_lip_to_cup() -> void:
	var loose: int = _orphans()
	var yard := Node3D.new()
	yard.name = "Yard"
	var one: Node3D = Fire.stream()
	yard.add_child(one)
	Fire.set_stream(one, Vector3(1.0, 2.0, 0.5), Vector3(1.0, 0.7, 0.5), 1.0)
	var got: Dictionary = _look(yard)
	var lo: Vector3 = got["lo"]
	var hi: Vector3 = got["hi"]
	assert_almost_eq(hi.y, 2.0, 0.001, "it leaves the lip")
	assert_almost_eq(lo.y, 0.7, 0.001, "it ends in the cup")
	assert_almost_eq((lo.x + hi.x) * 0.5, 1.0, 0.001, "it falls straight")
	assert_between(hi.x - lo.x, 0.1, 0.25, "as thick as a wrist")
	assert_lt(int(got["tris"]), 1000)
	var lamp: OmniLight3D = one.get_node("Splash")
	var bright: float = lamp.light_energy
	assert_gt(bright, 0.0, "it lights up the cup")
	Fire.set_stream(one, Vector3(1.0, 2.0, 0.5), Vector3(1.0, 0.7, 0.5), 5.0)
	assert_almost_eq(lamp.light_energy, bright, 0.001, "more than all is no brighter")
	Fire.set_stream(one, Vector3(1.0, 2.0, 0.5), Vector3(1.0, 0.7, 0.5), 0.0)
	assert_false(one.visible)
	_goes(yard, loose)
	assert_engine_error_count(0)


func test_metal_runs_only_at_the_gate_that_is_poured() -> void:
	var m: Node3D = autofree(Fire.mould("two_gates"))
	var first: Node3D = m.get_node("Run0")
	var second: Node3D = m.get_node("Run1")
	assert_false(first.visible or second.visible, "nothing runs at the start")
	Fire.set_run(m, 1, 0.6)
	assert_false(first.visible)
	assert_true(second.visible)
	assert_almost_eq(float(_param(m, "Run1", "heat")), 0.6, 0.001)
	assert_almost_eq(float(_param(m, "Run0", "heat")), 1.0, 0.001, "the other keeps its own")
	Fire.set_run(m, 1, 0.0)
	assert_false(second.visible, "what stayed behind is gone")
	var plain: Node3D = autofree(Fire.mould("ring"))
	Fire.set_run(plain, 1, 1.0)   # it has one gate only
	assert_false((plain.get_node("Run0") as Node3D).visible, "a gate that is not there runs nowhere")
	assert_engine_error_count(0)


func test_a_vent_opens_its_flap_upwards() -> void:
	var v: Node3D = autofree(Fire.vent())
	var flap: Node3D = v.get_node("Flap")
	Fire.set_vent(v, 0.0)
	assert_almost_eq((flap.basis * Vector3.BACK).y, 0.0, 0.001, "shut, it lies flat")
	Fire.set_vent(v, 1.0)
	assert_gt((flap.basis * Vector3.BACK).y, 0.8, "open, it stands up")
	var open: float = flap.rotation.x
	Fire.set_vent(v, 3.0)
	assert_almost_eq(flap.rotation.x, open, 0.001, "it opens no further")


func test_heat_belongs_to_one_model_alone() -> void:
	var hot: Node3D = autofree(Fire.furnace())
	var cold: Node3D = autofree(Fire.furnace())
	var lamp: OmniLight3D = hot.get_node("HotLight")
	Kit.set_heat(hot, 0.5)
	for path: String in ["Melt", "Melt/Lining", "Melt/Bed", "Flame/Card0"]:
		assert_almost_eq(float(_param(hot, path, "heat")), 0.5, 0.001, path)
		assert_almost_eq(float(_param(cold, path, "heat")), 0.0, 0.001, path + " of the other furnace")
	var half: float = lamp.light_energy
	assert_gt(half, 0.0)
	assert_almost_eq((cold.get_node("HotLight") as OmniLight3D).light_energy, 0.0, 0.001)
	Kit.set_heat(hot, 9.0)
	assert_almost_eq(float(_param(hot, "Melt", "heat")), 1.2, 0.001, "it cannot get hotter than that")
	assert_almost_eq(lamp.light_energy, half * 2.4, 0.001)
	Kit.set_heat(hot, -1.0)
	assert_almost_eq(lamp.light_energy, 0.0, 0.001, "nor colder than cold")


func test_a_bath_takes_the_look_of_its_metal() -> void:
	var f: Node3D = autofree(Fire.furnace())
	var coke: Variant = _param(f, "Melt/Bed", "cold_col")
	for what: String in Kit.METALS:
		Kit.set_metal(f, what)
		assert_eq(_param(f, "Melt", "cold_col"), Kit.SET_COL[what], what)
	assert_eq(_param(f, "Melt/Bed", "cold_col"), coke, "the coke stays coke")
	for what: String in Kit.METALS:
		assert_true(Kit.LIGHT_COL.has(what), what + " gives light back")
		assert_not_null(Kit.metal(what, 1.0).shader, what)


func test_the_kit_makes_sound_parts() -> void:
	for size: Vector3 in [Vector3(1.0, 0.5, 0.3), Vector3(0.05, 2.0, 0.05), Vector3(3.0, 0.004, 1.0)]:
		var a: Array = Kit.chamfered(size, 0.01)
		_sound("a box of %s" % size, a)
		assert_eq((a[KitMesh.ARR_I] as PackedInt32Array).size(), 44 * 3)
		assert_eq(_inside_out(a), 0, "every face of it looks out")
		var b0: KitMesh.Builder = Kit.builder(1)
		b0.add("steel", a)
		assert_almost_eq(_box(b0).size.distance_to(size), 0.0, 0.001, "as large as asked")
	# A band broader than 5 cm keeps its paint, a narrow one wears.
	for high: float in [1.0, 0.04]:
		var line := PackedVector3Array([Vector3(1, 0, 1), Vector3(1, high, 1)])
		var worn: Array = Kit.lathe(line, 8)
		_sound("a band", worn)
		assert_almost_eq((worn[KitMesh.ARR_C] as PackedColorArray)[0].r, 0.4 if high > 0.05 else 1.0, 0.001, "%.2f m broad" % high)
		assert_almost_eq((KitMesh.lathe(line, 8)[KitMesh.ARR_C] as PackedColorArray)[0].r, 1.0, 0.001, "the art kit's own is left alone")
	var b: KitMesh.Builder = Kit.builder(2)
	Kit.bar(b, "steel", Vector3.ZERO, Vector3(0, 2, 0), 0.1, 0.05)
	assert_almost_eq(_box(b).position.y, 0.0, 0.001, "a bar begins where it is told to")
	assert_almost_eq(_box(b).end.y, 2.0, 0.001, "and ends there")
	b = Kit.builder(3)
	Kit.angle_iron(b, "steel", Vector3(0, 0, 0), Vector3(1, 1, 0), 0.08)
	assert_almost_eq(_box(b).get_center().distance_to(Vector3(0.5, 0.5, 0.0)), 0.0, 0.1)
	b = Kit.builder(4)
	Kit.rivets_round(b, Transform3D.IDENTITY, 1.0, 0.5, 8)
	assert_almost_eq(_box(b).get_center().y, 0.5, 0.01)
	var near: float = INF
	var far: float = 0.0
	for p: Vector3 in (b.surf["dark_steel"][KitMesh.ARR_V] as PackedVector3Array):
		near = minf(near, Vector2(p.x, p.z).length())
		far = maxf(far, Vector2(p.x, p.z).length())
	assert_between(near, 0.999, 1.01, "rivets sit on the drum")
	assert_between(far, 1.01, 1.04, "and stand out of it")
	b = Kit.builder(5)
	Kit.handwheel(b, Kit.RED, Transform3D.IDENTITY, 0.3)
	assert_between(_box(b).size.x, 0.6, 0.66, "a handwheel is as wide as asked")
	assert_between(_box(b).size.y, 0.6, 0.66)
	Kit.board(b, Vector3(0.2, 0.05, 2.0), Transform3D.IDENTITY)
	for key: String in b.surf:
		_sound(key, b.surf[key])


func test_a_heap_lies_on_the_ground() -> void:
	for seed_v: int in 4:
		var b: KitMesh.Builder = Kit.builder(seed_v)
		Kit.heap(b, "cast:sand", Vector3.ZERO, Vector3(0.8, 0.4, 0.8), seed_v)
		_sound("heap %d" % seed_v, b.surf["cast:sand"])
		var box: AABB = _box(b)
		assert_between(box.position.y, -0.15, 0.0, "heap %d goes a little into the ground" % seed_v)
		assert_between(box.end.y, 0.33, 0.55, "heap %d is about as high as asked" % seed_v)
		assert_between(box.size.x, 1.3, 2.2, "heap %d is about as wide as asked" % seed_v)


func test_letters_stand_in_the_middle_and_go_round_a_drum() -> void:
	var b: KitMesh.Builder = Kit.builder(6)
	Kit.letters(b, "steel", "8", 0.2, 0.01, Transform3D.IDENTITY)
	assert_true(b.surf.has("steel"), "there is a letter")
	if not b.surf.has("steel"):
		return
	var one: AABB = _box(b)
	assert_true(one.is_finite())
	assert_almost_eq(Vector2(one.get_center().x, one.get_center().y).length(), 0.0, 0.002, "it stands in the middle")
	assert_between(one.size.y, 0.14, 0.26, "about as high as asked")
	assert_almost_eq(one.size.z, 0.01, 0.001, "as deep as asked")
	b = Kit.builder(7)
	Kit.letters(b, "steel", "ANVIL", 0.2, 0.01, Transform3D.IDENTITY, 1.0)
	assert_gt(_box(b).size.x, one.size.x * 3.0, "a word is longer")
	var near: float = INF
	var far: float = 0.0
	for p: Vector3 in (b.surf["steel"][KitMesh.ARR_V] as PackedVector3Array):
		near = minf(near, Vector2(p.x, p.z).length())
		far = maxf(far, Vector2(p.x, p.z).length())
	assert_almost_eq(near, 1.0, 0.012, "it follows the drum")
	assert_almost_eq(far - near, 0.01, 0.001, "and is as deep all the way round")
