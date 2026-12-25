extends GutTest
## What stands beside the rails of Engine Nine, built straight from its own file
## (planet/planets/anvil/rail_yard_props.gd): every piece stands on the ground, or goes as far into it as
## its footing is meant to, has only finite numbers, stays light and is really gone after it is freed.
## Names, sizes and the way the parts move: tests/test_anvil_rail_props.gd.

const Props := preload("res://planet/planets/anvil/rail_yard_props.gd")

const SMALL_TRIS: int = 8000
const BIG_TRIS: int = 30000   # the shed with all that is in it, and a garden
const NEAR: float = 0.03      # how exactly a piece's lowest point is known


## Each maker, how high its lowest point is meant to be, and its limit of triangles.
func _pieces() -> Array:
	var out: Array = [
		[Props.switch_stand, 0.02, SMALL_TRIS],
		[Props.buffer_stop, -0.07, SMALL_TRIS],
		[Props.signal_post, -0.2, SMALL_TRIS],
		[Props.shed, -0.3, BIG_TRIS],
		[Props.fuse_box, -0.35, SMALL_TRIS],
		[Props.brake_wheel, 0.0, SMALL_TRIS],
		[Props.waybill_board, -0.5, SMALL_TRIS],
		[Props.platform.bind(14.0), -0.46, SMALL_TRIS],
		[Props.loader, 0.0, SMALL_TRIS],
		[Props.water_crane, -0.04, SMALL_TRIS],
		[Props.turntable.bind(9.0), -0.5, SMALL_TRIS],
		[Props.fallen_pipe, -0.12, SMALL_TRIS],
		[Props.book, 0.0, SMALL_TRIS],
	]
	for kind: String in Props.KINDS:
		out.append([Props.garden_bed.bind(kind), -0.13, BIG_TRIS])
		out.append([Props.enamel_sign.bind(kind), -0.25, SMALL_TRIS])   # held by its middle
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


static func _box(a: Array) -> AABB:
	var v: PackedVector3Array = a[KitMesh.ARR_V]
	var out := AABB(v[0], Vector3.ZERO)
	for p: Vector3 in v:
		out = out.expand(p)
	return out


func test_every_piece_stands_on_the_ground_and_leaves_nothing_behind() -> void:
	for row: Array in _pieces():
		var loose: int = _orphans()
		var one: Node3D = (row[0] as Callable).call()
		var got: Dictionary = _look(one)
		gut.p("%s: %d triangles, from %s to %s" % [one.name, got["tris"], got["lo"], got["hi"]])
		assert_almost_eq((got["lo"] as Vector3).y, float(row[1]), NEAR, "%s: its foot" % one.name)
		assert_gt((got["hi"] as Vector3).y, 0.0, "%s: seen above the ground" % one.name)
		assert_between(int(got["tris"]), 1, int(row[2]), "%s: triangles" % one.name)
		_goes(one, loose)
	assert_engine_error_count(0)
	assert_push_error_count(0)


func test_a_platform_of_any_length_keeps_clear_of_the_wagons() -> void:
	for length: float in [3.0, 14.0, 30.0]:
		var loose: int = _orphans()
		var one: Node3D = Props.platform(length)
		var got: Dictionary = _look(one)
		var lo: Vector3 = got["lo"]
		var hi: Vector3 = got["hi"]
		assert_gt(lo.x, -0.01, "%.0f m: nothing sticks out over the track" % length)
		assert_almost_eq(lo.z, -length * 0.5, 0.1, "%.0f m: as long as asked" % length)
		assert_between(hi.z, length * 0.5 + 1.0, length * 0.5 + 1.6, "%.0f m: the steps are at its end" % length)
		assert_lt(int(got["tris"]), SMALL_TRIS, "%.0f m" % length)
		_goes(one, loose)
	assert_engine_error_count(0)


func test_the_rope_of_the_loader_reaches_its_hook() -> void:
	var crane: Node3D = autofree(Props.loader())
	var hook: Node3D = crane.get_node("Arm/Hook")
	var rope: Node3D = crane.get_node("Arm/Rope")
	for down: float in [0.0, 1.5, 3.2]:
		Props.set_hook(crane, down)
		assert_almost_eq(hook.position.y, Props.LOADER_HOOK_Y - down, 0.001)
		assert_almost_eq((rope.transform * Vector3(0, -1, 0)).distance_to(hook.position + Vector3(0, 0.24, 0)), 0.0, 0.001, "%.1f m down" % down)
	assert_gt((_look(crane)["lo"] as Vector3).y, -0.01, "let right down, it does not go into the ground")


func test_levers_and_arms_can_stand_half_way() -> void:
	var stand: Node3D = autofree(Props.switch_stand())
	Props.set_switch(stand, 0.0)
	assert_almost_eq((stand.get_node("Lever") as Node3D).rotation.z, 0.0, 0.001, "half thrown, the lever is upright")
	_look(stand)
	var post: Node3D = autofree(Props.signal_post())
	for k: float in [0.0, 0.4, 0.6, 1.0]:
		Props.set_signal(post, k)
		assert_ne((post.get_node("Lamp/Red") as Node3D).visible, (post.get_node("Lamp/Green") as Node3D).visible, "at %.1f one lamp is lit, never both" % k)
	_look(post)


func test_a_garden_starts_as_a_pegged_out_plot() -> void:
	for kind: String in Props.KINDS:
		var bed: Node3D = autofree(Props.garden_bed(kind))
		assert_true((bed.get_node("Before") as Node3D).visible, kind)
		assert_false((bed.get_node("After") as Node3D).visible, kind + ": nothing grows before the wagon came")
		assert_eq(bed.get_node("After/Light").find_children("*", "OmniLight3D", false, false).size(), 1, kind + ": its lantern has a light")


func test_the_workshop_makes_sound_parts() -> void:
	var block: Array = Props.slab(Vector3(1.0, 0.5, 0.3), 0.01)
	_sound("a planed block", block)
	assert_eq((block[KitMesh.ARR_I] as PackedInt32Array).size(), 44 * 3)
	assert_almost_eq(_box(block).size.distance_to(Vector3(1.0, 0.5, 0.3)), 0.0, 0.001, "as large as asked")
	var thin: Array = Props.slab(Vector3(1.0, 0.5, 0.01), 0.01)
	_sound("a thin plate", thin)
	assert_eq((thin[KitMesh.ARR_I] as PackedInt32Array).size(), 12 * 3, "a thin one is a plain box")
	_sound("a lens", Props.lens(0.1, 0.03))
	var flat: Array[PackedVector3Array] = [PackedVector3Array([Vector3(0, 1, 0), Vector3(1, 1, 0)]), PackedVector3Array([Vector3(0, 1, 2), Vector3(1, 1, 2)])]
	var plate: Array = Props.sheet(flat, 0.05, Vector3.ZERO)
	_sound("a bent plate", plate)
	assert_almost_eq(_box(plate).position.y, 0.95, 0.001, "its thickness goes to the side of the inner point")
	assert_almost_eq(_box(plate).end.y, 1.0, 0.001)
	var b: KitMesh.Builder = Props.builder(5)
	Props.spring(b, "steel", Vector3(0, 1, 0), 0.5, 0.1, 0.01)
	var coil: AABB = _box(b.surf["steel"])
	assert_between(coil.position.y, 0.999, 1.03, "a spring stands on its foot")
	assert_between(coil.end.y, 1.47, 1.501, "and is as high as asked")
	b = Props.builder(6)
	Props.pot(b, Transform3D.IDENTITY, 0.4)
	assert_almost_eq(_box(b.surf["clay"]).position.y, 0.0, 0.001)
	assert_almost_eq(_box(b.surf["clay"]).end.y, 0.5, 0.001, "a pot is 1.25 times its radius high")
	# One of each of the rest on one builder: no part may hand on a bad corner.
	Props.box(b, "paint:iron", Vector3(0.4, 0.2, 0.3))
	Props.bar(b, "steel", Vector3.ZERO, Vector3(0.3, 1.0, 0.2), 0.02)
	Props.plank(b, Vector3(0.2, 0.05, 1.4), Transform3D.IDENTITY)
	Props.rivets(b, "steel", Vector3.ZERO, Vector3(1, 0, 0), Vector3.UP)
	Props.pot(b, Transform3D.IDENTITY, 0.3, 0.2, "clay_dark")
	Props.sapling(b, Transform3D.IDENTITY, 2.0)
	Props.sapling(b, Transform3D.IDENTITY, 2.0, false)
	Props.lashing(b, Vector3(0, 1, 0), Vector2(0.1, 0.1), 3)
	Props.nine(b, Transform3D.IDENTITY, 0.5)
	Props.shape(b, "paint:cream", Transform3D.IDENTITY, Props.oval(Vector2.ZERO, Vector2(0.2, 0.1)))
	for key: String in b.surf:
		_sound(key, b.surf[key])
	assert_engine_error_count(0)
