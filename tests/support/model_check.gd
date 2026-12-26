extends RefCounted
## What a test wants to know about a model that is built in code: where its real corners are, how many
## triangles it draws, what is wrong with it, and whether it is really gone once it was freed.
## Copies in a MultiMesh are counted, but they have no place in the box: without a window the engine
## does not keep where they stand.


## Everything drawn under `root`, seen from `frame` (root itself, or a node above it).
##   box: AABB round every corner of every single mesh, but not of those `skip` says true to (nor of their children)
##   tris, meshes: what there is to draw, the skipped ones too
##   faults: PackedStringArray, a line for each thing that is wrong. Empty is good.
static func measure(root: Node3D, frame: Node3D = null, skip: Callable = Callable()) -> Dictionary:
	if frame == null:
		frame = root
	var lo := Vector3.INF
	var hi := -Vector3.INF
	var tris: int = 0
	var meshes: int = 0
	var faults := PackedStringArray()
	var nodes: Array[Node] = [root]
	nodes.append_array(root.find_children("*", "", true, false))
	for n: Node in nodes:
		if n is Node3D and not (n as Node3D).transform.is_finite():
			faults.append("%s stands at no real place" % _name(n))
			continue
		if not (n is MeshInstance3D or n is MultiMeshInstance3D):
			continue
		var copies: int = 1
		var mesh: Mesh
		if n is MultiMeshInstance3D:
			var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
			mesh = mm.mesh if mm else null
			copies = mm.instance_count if mm else 0
		else:
			mesh = (n as MeshInstance3D).mesh
		if mesh == null or mesh.get_surface_count() == 0:
			faults.append("%s has nothing to draw" % _name(n))
			continue
		meshes += 1
		var place: Variant = null if n is MultiMeshInstance3D else _place(n, frame, skip)
		for s: int in mesh.get_surface_count():
			var a: Array = mesh.surface_get_arrays(s)
			tris += AutoLod.triangles(a) * copies
			if not _painted(n as GeometryInstance3D, mesh, s):
				faults.append("%s has no material on surface %d" % [_name(n), s])
			if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
				continue
			var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			if place != null:
				pts = (place as Transform3D) * pts
			var odd: int = 0
			for p: Vector3 in pts:
				if not p.is_finite():
					odd += 1
				elif place != null:
					lo = lo.min(p)
					hi = hi.max(p)
			if odd > 0:
				faults.append("%s has %d corners that are no numbers" % [_name(n), odd])
	return {"box": AABB(lo, hi - lo) if lo.is_finite() else AABB(), "tris": tris, "meshes": meshes, "faults": faults}


## Every node of a model, to ask for again after it was freed.
static func ids(root: Node) -> PackedInt64Array:
	var out := PackedInt64Array([root.get_instance_id()])
	for n: Node in root.find_children("*", "", true, false):
		out.append(n.get_instance_id())
	return out


## How many of them are still there.
static func left(of: PackedInt64Array) -> int:
	var n: int = 0
	for id: int in of:
		if is_instance_id_valid(id):
			n += 1
	return n


## Nodes that stand in no tree. What a builder forgets to hang up or to free shows up here.
static func orphans() -> int:
	return int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))


## The way from a mesh up to `frame`, or null for one that is skipped.
static func _place(n: Node, frame: Node3D, skip: Callable) -> Variant:
	var t := Transform3D.IDENTITY
	while n != frame and n != null:
		if skip.is_valid() and skip.call(n):
			return null
		if n is Node3D:
			t = (n as Node3D).transform * t
		n = n.get_parent()
	return t


static func _painted(n: GeometryInstance3D, mesh: Mesh, surface: int) -> bool:
	var m: Material = n.material_override
	if m == null and n is MeshInstance3D:
		m = (n as MeshInstance3D).get_active_material(surface)
	if m == null:
		m = mesh.surface_get_material(surface)
	return m != null and not (m is ShaderMaterial and (m as ShaderMaterial).shader == null)


static func _name(n: Node) -> String:
	return "%s in %s" % [n.name, n.get_parent().name] if n.get_parent() else str(n.name)
