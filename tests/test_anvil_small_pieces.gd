extends GutTest
## Anvil's smaller builders, each straight from its own file below planet/planets/anvil/: the shapes of the
## foundry land (anvil_land_kit.gd), what stands at the spots of the first jobs (foundry_job_props_row.gd
## and _water.gd), the turbines' rotor (anvil_rotor.gd) and the bucket-wheel reclaimer (reclaimer.gd).
## They stand on the ground, have only finite numbers and no hole, stay light and are gone once freed.

const Row := preload("res://planet/planets/anvil/foundry_job_props_row.gd")
const Water := preload("res://planet/planets/anvil/foundry_job_props_water.gd")

const SPOT_TRIS: int = 20000   # one spot of a job, the full table being the largest
const PALLET_TRIS: int = 40000 # twelve rolls of grass; there is one pallet
## The reclaimer as it is: a landmark some 25 m long. docs/ART_PIPELINE.md asks machines for far less.
const RECLAIMER_TRIS: int = 60000
const RECLAIMER_FAR_TRIS: int = 10000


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
			for i: int in (a[Mesh.ARRAY_INDEX] as PackedInt32Array):
				inside = inside and i >= 0 and i < v.size()
	assert_true(sane, "%s: every number is finite" % root.name)
	assert_true(inside, "%s: every triangle has its corners" % root.name)
	return {"lo": lo, "hi": hi, "tris": tris}


## The meshes that nobody but the piece itself holds: not those of a model file and not the art kit's
## shared ones, which both stay on purpose.
static func _own_meshes(root: Node3D) -> Array[WeakRef]:
	var shared: Array = KitMesh._meshes.values()
	var out: Array[WeakRef] = []
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (n as MeshInstance3D).mesh
		if m.resource_path == "" and not shared.has(m):
			out.append(weakref(m))
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		out.append(weakref((n as MultiMeshInstance3D).multimesh))
	return out


## What has not gone, and how often something else holds it.
static func _left(meshes: Array[WeakRef]) -> Array[String]:
	var out: Array[String] = []
	for w: WeakRef in meshes:
		var m: Resource = w.get_ref()
		if m != null:
			out.append("%s, held %d times" % [m.get_class(), m.get_reference_count() - 1])
	return out


## Frees a piece: none of its nodes and none of its own meshes may stay. loose: the loose nodes there were
## before it.
func _goes(root: Node3D, loose: int) -> void:
	var nm: String = root.name
	var nodes: Array[int] = [root.get_instance_id()]
	for n: Node in root.find_children("*", "", true, false):
		nodes.append(n.get_instance_id())
	var meshes: Array[WeakRef] = _own_meshes(root)
	assert_gt(meshes.size(), 0, nm + " has a mesh of its own")
	root.free()
	assert_eq(nodes.filter(func(id: int) -> bool: return is_instance_id_valid(id)).size(), 0, nm + ": no node is left")
	var left: Array[String] = _left(meshes)
	assert_eq(left.size(), 0, "%s: no mesh is left %s" % [nm, left])
	assert_eq(_orphans(), loose, nm + ": no loose node is left")


## Raw arrays as the kit takes them: as many of each, whole triangles, finite, normals one long and every
## triangle seen from the side its normal looks to (Godot's fronts run clockwise).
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
	for i: int in range(0, idx.size(), 3):
		var p: Vector3 = v[idx[i]]
		if (v[idx[i + 1]] - p).cross(v[idx[i + 2]] - p).dot(n[idx[i]]) > 0.000001:
			bad += 1
	assert_eq(bad, 0, what + ": no bad corner and nothing inside out")


static func _tris(a: Array) -> int:
	@warning_ignore("integer_division")
	return (a[KitMesh.ARR_I] as PackedInt32Array).size() / 3


static func _box(a: Array) -> AABB:
	var v: PackedVector3Array = a[KitMesh.ARR_V]
	var out := AABB(v[0], Vector3.ZERO)
	for p: Vector3 in v:
		out = out.expand(p)
	return out


## All faces of a shape added up as arrows, each as long as the face is large. Round a closed shape they
## cancel out; with only its foot open they add up to the area of the foot, straight up.
static func _open(a: Array) -> Vector3:
	var v: PackedVector3Array = a[KitMesh.ARR_V]
	var idx: PackedInt32Array = a[KitMesh.ARR_I]
	var out := Vector3.ZERO
	for i: int in range(0, idx.size(), 3):
		out -= (v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]]) * 0.5
	return out


# --- anvil_land_kit.gd ---------------------------------------------------------------------------

func test_a_wall_has_a_real_opening_and_no_hole_beside_it() -> void:
	var wall: Array = AnvilLandKit.wall(10.0, 0.5, -1.3, PackedFloat32Array([4.0]), [[0.0, 0.5, 2.0, 2.0, 1.0]], 8)
	_sound("a wall", wall)
	var box: AABB = _box(wall)
	assert_almost_eq(box.position.distance_to(Vector3(-5.0, -1.3, -0.25)), 0.0, 0.001, "from its footing")
	assert_almost_eq(box.end.distance_to(Vector3(5.0, 4.0, 0.25)), 0.0, 0.001, "to its top")
	var v: PackedVector3Array = wall[KitMesh.ARR_V]
	var n: PackedVector3Array = wall[KitMesh.ARR_N]
	var idx: PackedInt32Array = wall[KitMesh.ARR_I]
	var front: float = 0.0
	for i: int in range(0, idx.size(), 3):
		if n[idx[i]].z > 0.9:
			front += (v[idx[i + 1]] - v[idx[i]]).cross(v[idx[i + 2]] - v[idx[i]]).length() * 0.5
	# 10 x 5.3 m less an opening 2 m wide: 1.5 m upright and an arch of eight straight pieces over it.
	assert_almost_eq(front, 53.0 - 3.0 - 4.0 * sin(PI / 8.0), 0.01, "the opening is really open")
	assert_almost_eq(_open(wall).distance_to(Vector3(0.0, 5.0, 0.0)), 0.0, 0.01, "closed all round but for its foot")


func test_a_broken_wall_leaves_its_gap_free() -> void:
	var wall: Array = AnvilLandKit.wall(8.0, 0.4, 0.0, PackedFloat32Array([3.0, 0.0, 2.0, 2.0]))
	_sound("a broken wall", wall)
	var stray: int = 0
	for p: Vector3 in (wall[KitMesh.ARR_V] as PackedVector3Array):
		if p.x > -1.99 and p.x < -0.01:
			stray += 1
	assert_eq(stray, 0, "nothing stands in the gap")
	assert_almost_eq(_open(wall).distance_to(Vector3(0.0, 6.0 * 0.4, 0.0)), 0.0, 0.01, "both ends beside it are closed")
	var rng := RandomNumberGenerator.new()
	for seed_v: int in 8:
		rng.seed = seed_v
		var tops: PackedFloat32Array = AnvilLandKit.ragged(rng, 26, 1.0, 4.0)
		assert_eq(tops.size(), 26)
		var least: float = INF
		var most: float = -INF
		var off: float = 0.0
		for t: float in tops:
			least = minf(least, t)
			most = maxf(most, t)
			off = maxf(off, absf((4.0 - t) / 0.23 - roundf((4.0 - t) / 0.23)))
		assert_between(least, 0.88, 3.0, "seed %d: something has fallen out of it" % seed_v)
		assert_lt(most, 4.001, "seed %d: nothing is higher than the wall was" % seed_v)
		assert_lt(off, 0.01, "seed %d: it breaks along its courses" % seed_v)
		_sound("ragged wall %d" % seed_v, AnvilLandKit.wall(12.0, 0.5, -0.5, tops))


func test_arches_and_stacks_are_closed() -> void:
	var ring: Array = AnvilLandKit.arch_ring(3.0, 1.0, 0.4, 0.6, 10)
	_sound("an arch", ring)
	assert_almost_eq(_box(ring).position.y, 0.0, 0.001, "it springs from 0")
	assert_almost_eq(_box(ring).end.y, 1.4, 0.001)
	assert_almost_eq(_box(ring).size.x, 3.8, 0.001)
	assert_eq(_tris(ring), 80)
	assert_almost_eq(_open(ring).distance_to(Vector3(0.0, 2.0 * 0.4 * 0.6, 0.0)), 0.0, 0.001, "open only where it stands")
	var rings := PackedVector2Array([Vector2(2.6, -1.0), Vector2(2.6, 0.7), Vector2(2.12, 0.98), Vector2(2.05, 1.3), Vector2(1.78, 8.0)])
	var jag := PackedFloat32Array([0.0, 0.6, 0.0, 1.2, 0.3])
	var stack: Array = AnvilLandKit.tower(rings, 10, jag, 0.45, 2.4)
	_sound("a stack", stack)
	assert_almost_eq(_box(stack).position.y, -1.0, 0.001)
	assert_almost_eq(_box(stack).end.y, 9.2, 0.001, "its broken top")
	assert_lt(_tris(stack), 400)
	# Its foot has ten corners, 2.6 m from the middle.
	assert_almost_eq(_open(stack).distance_to(Vector3(0.0, 5.0 * sin(TAU / 10.0) * 2.6 * 2.6, 0.0)), 0.0, 0.02, "open only at its foot")


func test_stones_and_heaps_stand_on_the_ground() -> void:
	# What it is, how many there are, its foot from .. to, its top from .. to, most triangles, closed but for a level foot
	var rows: Array = [
		[AnvilLandKit.column, 8, -0.001, 0.001, 0.9, 1.1, 28, true],
		[AnvilLandKit.slab, 6, -0.46, -0.2, 0.1, 0.14, 45, false],
		[AnvilLandKit.boulder, 6, -0.2, 0.0, 0.5, 0.75, 154, true],
		[AnvilLandKit.bale, 4, -0.001, 0.12, 0.85, 1.15, 250, false],
		[AnvilLandKit.mound, 3, -0.051, -0.049, 0.85, 0.87, 84, true],
		[AnvilLandKit.pool, 4, -0.001, 0.001, -0.001, 0.001, 24, false],
	]
	for row: Array in rows:
		var kind: Callable = row[0]
		var seen: Dictionary = {}
		for vi: int in int(row[1]):
			var a: Array = kind.call(vi)
			var what: String = "%s %d" % [kind.get_method(), vi]
			_sound(what, a)
			var box: AABB = _box(a)
			assert_between(box.position.y, float(row[2]), float(row[3]), what + ": its foot")
			assert_between(box.end.y, float(row[4]), float(row[5]), what + ": its top")
			assert_between(_tris(a), 1, int(row[6]), what + ": triangles")
			assert_between(maxf(box.size.x, box.size.z), 0.6, 2.6, what + ": how wide")
			if bool(row[7]):
				var open: Vector3 = _open(a)
				assert_almost_eq(Vector2(open.x, open.z).length(), 0.0, 0.001, what + ": no face is missing")
			seen[hash(a[KitMesh.ARR_V])] = vi
		assert_eq(seen.size(), int(row[1]), "no two of %s are alike" % kind.get_method())


func test_a_torn_shell_never_goes_into_its_pipe() -> void:
	for vi: int in 4:
		var a: Array = AnvilLandKit.torn_shell(0.5, vi)
		_sound("shell %d" % vi, a)
		var near: float = INF
		for p: Vector3 in (a[KitMesh.ARR_V] as PackedVector3Array):
			near = minf(near, Vector2(p.y, p.z).length())
		assert_gt(near, 0.5, "shell %d stays outside the pipe" % vi)
		assert_almost_eq(_box(a).size.x, 1.0, 0.001, "one metre of it")
		assert_eq(_tris(a), 140)


func test_ivy_climbs_from_the_ground_or_hangs_from_the_top() -> void:
	for hang: bool in [false, true]:
		for vi: int in 4:
			var a: Array = AnvilLandKit.ivy(3.0, 2.5, hang, vi)
			var box: AABB = _box(a)
			var what: String = "ivy %d%s" % [vi, ", hanging" if hang else ""]
			assert_true(box.is_finite(), what)
			assert_between(box.position.y, -0.001, 2.1, what + ": it does not go into the ground")
			assert_between(box.end.y, 0.4, 2.501, what + ": it does not go over the wall")
			assert_almost_eq(box.end.y if hang else box.position.y, 2.5 if hang else 0.0, 0.001, what + ": its root")
			assert_gt(box.position.z, -0.001, what + ": in front of its wall")
			assert_between(_tris(a), 1, 432, what)


# --- foundry_job_props_row.gd, foundry_job_props_water.gd ------------------------------------------

static func _builder(index: int) -> KitMesh.Builder:
	return KitMesh.Builder.new(7100 + index * 17, {}, "restored")


## Looks at what is on b, on a node of its own, and at what stays of it. The foot has to be between low and top.
func _spot(b: KitMesh.Builder, nm: String, low: float, top: float, most: int = SPOT_TRIS) -> Dictionary:
	var loose: int = _orphans()
	return _checked(Node3D.new(), loose, b, nm, low, top, most)


func _checked(one: Node3D, loose: int, b: KitMesh.Builder, nm: String, low: float, top: float, most: int = SPOT_TRIS) -> Dictionary:
	one.name = nm
	one.add_child(KitMesh.instance(b))
	var got: Dictionary = _look(one)
	gut.p("%s: %d triangles, from %s to %s" % [nm, got["tris"], got["lo"], got["hi"]])
	assert_between((got["lo"] as Vector3).y, low, top, nm + ": its foot")
	assert_between(int(got["tris"]), 1, most, nm + ": triangles")
	_goes(one, loose)
	return got


func test_a_chair_is_taken_and_leaves_its_marks() -> void:
	for index: int in 5:
		var b: KitMesh.Builder = _builder(index)
		Row.chair_spot(b, index, false)
		assert_gt((_spot(b, "Chair%d" % index, -0.3, 0.001)["hi"] as Vector3).y, 1.0, "a chair stands there")
		b = _builder(index)
		Row.chair_spot(b, index, true)
		assert_lt((_spot(b, "Taken%d" % index, -0.05, 0.001)["hi"] as Vector3).y, 0.2, "only marks are left")
	assert_engine_error_count(0)


func test_the_table_fills_up_chair_by_chair() -> void:
	var before: int = 0
	for brought: int in Row.PLACES.size() + 1:
		var b: KitMesh.Builder = _builder(0)
		Row.table(b, brought)
		assert_eq(b.surf.has("trim"), brought == Row.PLACES.size(), "%d chairs: the lamp is lit with the last one" % brought)
		var got: Dictionary = _spot(b, "Table%d" % brought, -0.001, 0.001)
		assert_gt(int(got["tris"]), before, "%d chairs: there is more of it" % brought)
		before = int(got["tris"])
	var more: KitMesh.Builder = _builder(0)
	Row.table(more, 9)
	assert_eq(more.tri_count(), before, "there are no more places than that")
	assert_engine_error_count(0)


func test_wound_clocks_all_say_the_same() -> void:
	var wound: Array = []
	var stopped: Dictionary = {}
	for index: int in 3:
		for on: bool in [false, true]:
			var b: KitMesh.Builder = _builder(index)
			Row.clock(b, index, on)
			assert_eq(b.surf.has("trim"), on, "only a wound clock is lit")
			var drawn: PackedVector3Array = b.surf["paint"][KitMesh.ARR_V]
			if on:
				wound.append(drawn)
			else:
				stopped[hash(drawn)] = index
			var got: Dictionary = _spot(b, "Clock%d%s" % [index, "Wound" if on else ""], -0.001, 0.001)
			assert_between((got["hi"] as Vector3).y, 3.3, 3.7)
	assert_true(wound[0] == wound[1] and wound[1] == wound[2], "ten past ten on all of them")
	assert_eq(stopped.size(), 3, "each had stopped at a time of its own")
	assert_engine_error_count(0)


## The blades of grass under root.
static func _blade_count(root: Node3D) -> int:
	var out: int = 0
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		out += (n as MultiMeshInstance3D).multimesh.instance_count
	return out


## A node with the game's laid grass on it, or with an empty MultiMesh that no code of the game has seen.
static func _grass(laid: bool) -> Node3D:
	var root := Node3D.new()
	var grass: MultiMeshInstance3D = Water._blades(0) if laid else MultiMeshInstance3D.new()
	if not laid:
		grass.multimesh = MultiMesh.new()
	root.add_child(grass)
	return root


## Laid grass whose blades are counted in the function that frees it: what is left while that still runs.
func _left_when_counted_here() -> Array[String]:
	var root: Node3D = _grass(true)
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		assert_eq((n as MultiMeshInstance3D).multimesh.instance_count, 90)
	var held: Array[WeakRef] = _own_meshes(root)
	root.free()
	return _left(held)


## Step by step, so that a failure says who holds the grass: the engine (the first), the game (the second) or
## the counting (the third). The last way is only written down.
func test_laid_grass_is_gone_once_freed() -> void:
	for way: String in ["empty", "laid", "laid and counted"]:
		var root: Node3D = _grass(way != "empty")
		if way == "laid and counted":
			assert_eq(_blade_count(root), 90, way)
		var held: Array[WeakRef] = _own_meshes(root)
		assert_eq(held.size(), 1, way + ": it has one mesh of its own")
		root.free()
		var left: Array[String] = _left(held)
		assert_eq(left.size(), 0, "%s: gone once freed %s" % [way, left])
	gut.p("laid, and counted where it is freed: left %s" % [_left_when_counted_here()])


func test_what_lies_flat_goes_on_below_the_ground() -> void:
	for kind: String in ["turf", "valves", "moorings"]:
		for index: int in 3:
			var tris: Array[int] = []
			for done: bool in [false, true]:
				var loose: int = _orphans()
				var root := Node3D.new()
				var b: KitMesh.Builder = _builder(index)
				Water.spot(root, b, kind, index, done)
				assert_eq(_blade_count(root), 90 if kind == "turf" and done else 0, kind + ": grass stands only on laid turf")
				tris.append(b.tri_count())
				_checked(root, loose, b, "%s%d%s" % [kind, index, "Done" if done else ""], -0.5, -0.25)
			assert_ne(tris[0], tris[1], kind + " looks different when it is done")
	var none: Node3D = autofree(Node3D.new())
	var empty: KitMesh.Builder = _builder(0)
	Water.spot(none, empty, "nothing of the kind", 0, true)
	assert_eq(empty.tri_count() + none.get_child_count(), 0, "a kind it does not know adds nothing")
	assert_engine_error_count(0)


func test_rolls_of_grass_on_the_pallet_and_over_lumi() -> void:
	var b: KitMesh.Builder = _builder(0)
	Water.pallet(b)
	_spot(b, "Pallet", -0.2, -0.15, PALLET_TRIS)
	var before: int = 0
	for count: int in [1, 2, 3]:
		b = _builder(count)
		Water.rolls(b, count)
		var got: Dictionary = _spot(b, "Rolls%d" % count, -0.02, 0.001)
		assert_gt(int(got["tris"]), before, "one more roll")
		before = int(got["tris"])
		assert_between((got["hi"] as Vector3).y, 0.9 if count == 3 else 0.45, 1.0 if count == 3 else 0.55, "the third lies on top")
	assert_engine_error_count(0)


# --- anvil_rotor.gd --------------------------------------------------------------------------------

func test_a_rotor_turns_at_its_speed_and_keeps_its_size() -> void:
	var rotor: AnvilRotor = autofree(AnvilRotor.new())
	rotor.speed = 1.0
	rotor._process(0.5)
	assert_almost_eq(rotor.basis.x.angle_to(Vector3.RIGHT), 0.5, 0.001)
	assert_almost_eq(rotor.basis.z.distance_to(Vector3.BACK), 0.0, 0.001, "round its own axis")
	rotor.basis = Basis.from_scale(Vector3.ONE * 1.6)
	rotor.speed = 0.8
	for k: int in 36000:   # ten minutes at 60 pictures a second
		rotor._process(1.0 / 60.0)
	for axis: Vector3 in [rotor.basis.x, rotor.basis.y, rotor.basis.z]:
		assert_almost_eq(axis.length(), 1.6, 0.016, "ten minutes later it is as large as before")
	assert_almost_eq(rotor.basis.x.normalized().dot(rotor.basis.y.normalized()), 0.0, 0.01, "and not askew")


func test_a_rotor_turns_by_itself() -> void:
	var rotor := AnvilRotor.new()
	add_child_autofree(rotor)
	await wait_process_frames(3)
	assert_gt(rotor.basis.x.angle_to(Vector3.RIGHT), 0.0)


func test_a_turbine_stands_and_its_blades_clear_the_ground() -> void:
	for stage: int in [1, 3, 5]:   # broken, repaired, restored
		var loose: int = _orphans()
		var root := Node3D.new()
		root.name = "Site%d" % stage
		AnvilSites.turbine(root, stage, Vector3.ZERO, 1.0, 0)
		var rotor: AnvilRotor = root.get_node("TurbineRotor0")
		var got: Dictionary = _look(root)
		gut.p("turbine %d: %d triangles, from %s to %s" % [stage, got["tris"], got["lo"], got["hi"]])
		assert_almost_eq((got["lo"] as Vector3).y, 0.0, 0.03, "stage %d: it stands on the ground" % stage)
		assert_between(int(got["tris"]), 1, SPOT_TRIS, "stage %d" % stage)
		var reach: float = 0.0
		for n: Node in rotor.find_children("*", "MeshInstance3D", true, false):
			for p: Vector3 in ((n as MeshInstance3D).mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				reach = maxf(reach, Vector2(p.x, p.y).length())
		assert_between(reach, 5.0, 7.0, "stage %d: its blades are there" % stage)
		assert_gt(rotor.position.y - reach, 5.0, "stage %d: they pass high over Lumi" % stage)
		_goes(root, loose)
	assert_engine_error_count(0)


# --- reclaimer.gd ----------------------------------------------------------------------------------

static func _mesh_tris(m: Mesh) -> int:
	var out: int = 0
	for s: int in m.get_surface_count():
		out += AutoLod.triangles(m.surface_get_arrays(s))
	return out


## In a function of its own, so that nothing here goes on holding the mesh.
static func _node_tris(mi: MeshInstance3D) -> int:
	return _mesh_tris(mi.mesh)


func test_the_reclaimer_stands_on_its_crawlers() -> void:
	# The three it is built with (anvil_hubs.gd): the state, how far the boom is raised, how deep it may go.
	for row: Array in [["repaired", 3.0, -0.03], ["broken", -3.0, -0.03], ["broken", -8.0, -1.2]]:
		var loose: int = _orphans()
		var root := Node3D.new()
		root.name = "Hub %s %.0f" % [row[0], row[1]]
		var b := KitMesh.Builder.new(1, {}, str(row[0]))
		AnvilReclaimer.add(b, Transform3D.IDENTITY, deg_to_rad(float(row[1])))
		AnvilReclaimer.mount_all(b, root, str(row[0]) == "repaired")
		var one: Node3D = root.get_node("Reclaimer")
		var got: Dictionary = _look(root)
		gut.p("%s: %d triangles in all, from %s to %s" % [root.name, got["tris"], got["lo"], got["hi"]])
		assert_between((got["lo"] as Vector3).y, float(row[2]), 0.03, "%s: its foot" % root.name)
		assert_between((got["hi"] as Vector3).y, 10.0, 16.0, "%s: its mast" % root.name)
		var solid: MeshInstance3D = one.get_node("ReclaimerSolid")
		assert_eq(solid.layers, 0, "the plain solid is not seen")
		assert_false(solid.has_meta("no_collide"), "but met")
		assert_lt(_node_tris(solid), 5000, "and simple")
		var ruin: String = "Ruin" if str(row[0]) == "broken" else ""
		for path: String in ["Base", "Boom/Boom", "Boom/Wheel/Wheel"]:
			var part: MeshInstance3D = one.get_node_or_null(path + ruin)
			assert_not_null(part, "%s has %s" % [root.name, path + ruin])
			if part != null:
				assert_true(part.has_meta("no_collide"), "%s is only looked at" % part.name)
		assert_almost_eq(_in(one, one.get_node("Boom/Wheel")).origin.distance_to(AnvilReclaimer.HINGE), AnvilReclaimer.AXLE.length(), 0.001, "the wheel is at the boom's end")
		solid = null
		_goes(root, loose)
	assert_engine_error_count(0)


func test_the_reclaimer_draws_less_from_afar() -> void:
	for look: String in ["", "Ruin"]:
		var all: Array[int] = [0, 0, 0]
		for part: String in ["Base", "Boom", "Wheel"]:
			for k: int in 3:
				var m: Mesh = YardModels.mesh(AnvilReclaimer.GLB, part + look + ["", "Low", "Far"][k])
				assert_not_null(m, "the file has %s%s%s" % [part, look, ["", "Low", "Far"][k]])
				if m != null:
					all[k] += _mesh_tris(m)
		gut.p("reclaimer%s: %d triangles near, %d on Low, %d far" % [look, all[0], all[1], all[2]])
		assert_between(all[0], 1, RECLAIMER_TRIS, "near")
		assert_lt(all[1] * 2, all[0], "on Low less than half")
		assert_lt(all[2], RECLAIMER_FAR_TRIS, "far")
