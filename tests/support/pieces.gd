extends GutTest
## What every built piece is asked (test_tidewell_lost_pieces.gd, test_tidewell_wind_props.gd,
## test_tidewell_wind_jobs.gd): are its numbers numbers, has each surface a material, are there few
## enough triangles, where does it stand, and is any of it left once it is freed.


## All the shapes under a piece, the piece itself among them.
static func _meshes(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if root is MeshInstance3D:
		out.append(root as MeshInstance3D)
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		out.append(m as MeshInstance3D)
	return out


static func _crowds(root: Node) -> Array[MultiMeshInstance3D]:
	var out: Array[MultiMeshInstance3D] = []
	if root is MultiMeshInstance3D:
		out.append(root as MultiMeshInstance3D)
	for m: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		out.append(m as MultiMeshInstance3D)
	return out


static func _mesh_tris(mesh: Mesh) -> int:
	var n: int = 0
	for i: int in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(i)
		var idx: Variant = a[Mesh.ARRAY_INDEX]
		@warning_ignore("integer_division")
		n += ((idx as PackedInt32Array).size() if idx != null else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
	return n


## A crowd counts with each of its members.
static func _tris(root: Node) -> int:
	var n: int = 0
	for m: MeshInstance3D in _meshes(root):
		n += _mesh_tris(m.mesh)
	for c: MultiMeshInstance3D in _crowds(root):
		n += _mesh_tris(c.multimesh.mesh) * c.multimesh.instance_count
	return n


## Where `n` stands in the space of `root`; works outside the tree too.
static func _in(root: Node, n: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	var at: Node = n
	while at != root and at != null:
		if at is Node3D:
			t = (at as Node3D).transform * t
		at = at.get_parent()
	return t


## The room a piece takes, in its own space.
static func _box(root: Node3D) -> AABB:
	var out := AABB()
	for m: MeshInstance3D in _meshes(root):
		var one: AABB = _in(root, m) * m.mesh.get_aabb()
		out = one if out.size == Vector3.ZERO else out.merge(one)
	return out


static func _bad_mesh(mesh: Mesh) -> String:
	if mesh == null:
		return "no shape"
	for i: int in mesh.get_surface_count():
		var a: Array = mesh.surface_get_arrays(i)
		for part: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
			if a[part] == null:
				continue
			for v: Vector3 in (a[part] as PackedVector3Array):
				if not v.is_finite():
					return "a point or a normal that is no number in surface %d" % i
	return ""


## The first thing wrong with a piece, "" for a sound one.
static func _fault(root: Node) -> String:
	for m: MeshInstance3D in _meshes(root):
		var bad: String = _bad_mesh(m.mesh)
		if bad != "":
			return "%s: %s" % [m.name, bad]
		if not _in(root, m).is_finite():
			return "%s stands nowhere" % m.name
		for i: int in m.mesh.get_surface_count():
			if m.get_active_material(i) == null:
				return "%s: surface %d has no material" % [m.name, i]
	for c: MultiMeshInstance3D in _crowds(root):
		var bad: String = _bad_mesh(c.multimesh.mesh)
		if bad != "":
			return "%s: %s" % [c.name, bad]
		if c.multimesh.instance_count < 1:
			return "%s is a crowd of nobody" % c.name
	return ""


func _sound(root: Node, what: String, most: int) -> void:
	assert_eq(_fault(root), "", what)
	assert_between(_tris(root), 1, most, "%s: triangles" % what)


## Sound, and from `low` to `high` metres over what it stands on. Both are [from, to].
func _stands(root: Node3D, what: String, low: Array, high: Array, most: int) -> void:
	_sound(root, what, most)
	var box: AABB = _box(root)
	assert_between(box.position.y, float(low[0]), float(low[1]), "%s: its lowest point" % what)
	assert_between(box.end.y, float(high[0]), float(high[1]), "%s: its highest point" % what)


## A tail of what is built, for _left(): every node under `root`, itself too.
static func _hold(root: Node) -> Array[WeakRef]:
	var out: Array[WeakRef] = [weakref(root)]
	for n: Node in root.find_children("*", "", true, false):
		out.append(weakref(n))
	return out


## The names of what has not gone.
static func _left(held: Array[WeakRef]) -> Array[String]:
	var out: Array[String] = []
	for w: WeakRef in held:
		var n: Object = w.get_ref()
		if n != null:
			out.append(str(n))
	return out


## Nodes that hang nowhere and nobody will free.
static func _loose() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))


## Frames of the tree itself: these pass while the game is paused, too.
func _frames(n: int) -> void:
	for k: int in n:
		await get_tree().process_frame
