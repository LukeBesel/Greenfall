extends RefCounted
## Ferry Cut's own buildings are one merged mesh per kind (rime_more_bases.gd _ferry). For the channel job
## (channel.gd) the ferry must be able to roll upright, and the ice that is built into the cut has to make
## way for ice that can break. loosen() takes both out of the merged meshes, once for each time the base is
## built: the ferry's parts hang under a node "FerryLoose" in every group (so they still show and hide with
## it) and turn round her keel; the old ice of the cut is left out. Everything is in the base's own metres.

const LAKE := Vector3(24.0, 0.045, 3.0)        # as _ferry builds it: the lake's middle, its surface
const KEEL := Vector3(24.2, -0.805, 3.5)       # the ferry's origin
const HEEL_DEG: float = 3.5
const SLICE: int = 9000                        # triangles looked at before a frame is let go
const NAME := "FerryLoose"

const KEEP: int = 0
const FERRY: int = 1
const DROP: int = 2


## The ferry as she was built: bow to the slip, leaning a little.
static func heeled() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, deg_to_rad(HEEL_DEG)), KEEL)


## She sits `lift` metres higher, leans `roll` degrees and dips her bow `pitch` degrees.
static func afloat(roll: float, pitch: float, lift: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -PI * 0.5) * Basis(Vector3.BACK, deg_to_rad(roll)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)), KEEL + Vector3.UP * lift)


## The nodes that carry her parts. `tree` lets frames go between the slices; null does it all at once.
static func loosen(base: Node3D, tree: SceneTree) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var into: Transform3D = heeled().affine_inverse()
	var groups: Dictionary = base.get("_groups")
	var kit: Array = (base.get("_mats") as Dictionary).get("_kit_always", [])
	var seen: int = 0
	for g: String in groups:
		var group: Node3D = groups[g]
		if group.has_node(NAME):
			out.append(group.get_node(NAME))
			continue
		var pivot := Node3D.new()
		pivot.name = NAME
		pivot.transform = heeled()
		for n: Node in group.get_children():
			var mi := n as MeshInstance3D
			if mi == null or not mi.mesh is ArrayMesh:
				continue
			var is_kit: bool = mi.material_override == null  # the kit paints by surface, the ice batches by one material
			var rest := ArrayMesh.new()
			var hers := ArrayMesh.new()
			var rest_mats: Array[Material] = []
			var her_mats: Array[Material] = []
			var changed: bool = false
			var rest_arrays: Array = []
			for s: int in mi.mesh.get_surface_count():
				var a: Array = (mi.mesh as ArrayMesh).surface_get_arrays(s)
				var parts: Array[PackedInt32Array] = split(a, into, is_kit)
				seen += AutoLod.triangles(a)
				if not parts[FERRY].is_empty() or not parts[DROP].is_empty():
					changed = true
				_add(rest, rest_mats, mi, s, a, parts[KEEP], Transform3D.IDENTITY, rest_arrays)
				_add(hers, her_mats, mi, s, a, parts[FERRY], into, [])
				if tree != null and seen > SLICE:
					seen = 0
					await tree.process_frame
					if not is_instance_valid(base) or not is_instance_valid(group) or not is_instance_valid(mi):
						pivot.free()  # still outside the base until this group is complete
						return []
			if not changed:
				continue
			if hers.get_surface_count() > 0:
				var her := MeshInstance3D.new()
				her.name = "%s_%d" % [mi.name if is_kit else "Ice", pivot.get_child_count()]
				her.mesh = hers
				her.material_override = mi.material_override
				her.cast_shadow = mi.cast_shadow
				her.set_meta("no_collide", true)
				for s: int in her_mats.size():
					her.set_surface_override_material(s, her_mats[s])
				pivot.add_child(her)
				if mi in kit:
					kit.append(her)  # her rust goes with the base's (TideProps.set_rust)
			mi.mesh = rest
			for s: int in rest_mats.size():
				mi.set_surface_override_material(s, rest_mats[s])
			AutoLod.later(rest, rest_arrays)
		group.add_child(pivot)
		out.append(pivot)
	var water: Node3D = (groups["green"] as Node3D).get_node_or_null("CutWater") as Node3D
	if water != null:
		water.visible = false
	return out


## Triangle corners for each of KEEP, FERRY, DROP. No part of the ferry shares corners with anything else,
## so a triangle's first corner speaks for all three.
static func split(a: Array, into: Transform3D, is_kit: bool) -> Array[PackedInt32Array]:
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(pts.size()))
	var kind := PackedByteArray()
	kind.resize(pts.size())
	for i: int in pts.size():
		var p: Vector3 = pts[i]
		if p.x > 15.2 and p.x < 38.2 and p.z < 7.6 and p.z > -2.4:
			kind[i] = kind_of(p, into * p, is_kit)
	var out: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array(), PackedInt32Array()]
	if not kind.has(FERRY) and not kind.has(DROP):
		out[KEEP] = idx
		return out
	for t: int in range(0, idx.size() - 2, 3):
		var to: PackedInt32Array = out[kind[idx[t]]]
		to.append(idx[t])
		to.append(idx[t + 1])
		to.append(idx[t + 2])
		out[kind[idx[t]]] = to
	return out


## p in the base's metres, q in the ferry's.
static func kind_of(p: Vector3, q: Vector3, is_kit: bool) -> int:
	if is_kit:
		return FERRY if absf(q.x) < 2.8 and q.z > -6.6 and q.z < 8.07 and q.y > -0.1 else KEEP
	if p.z < -0.55 and p.z > -2.4 and p.y < 1.4:
		return DROP  # the wall of sawn blocks on the side that opens
	if absf(p.x - 37.4) < 0.02 and p.y < 0.12 and (absf(p.z + 0.7) < 0.03 or absf(p.z - 6.7) < 0.03):
		return DROP  # the far corners of the frozen cut's sheet, beside the wall that stays
	if p.z > 6.95 or p.x > 37.25:
		return KEEP  # the other walls
	if p.y < 0.75:
		return DROP  # the frozen cut, the plates shoved up in it, the floes
	return FERRY if absf(q.x) < 2.8 and q.z > -6.6 and q.z < 7.0 else KEEP


static func _add(to: ArrayMesh, mats: Array[Material], from: MeshInstance3D, s: int, a: Array, idx: PackedInt32Array, xf: Transform3D, keep: Array) -> void:
	if idx.is_empty():
		return
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var b: Array = []
	b.resize(Mesh.ARRAY_MAX)
	# Only the corners these triangles use, moved to the new frame.
	var now := PackedInt32Array()
	now.resize(pts.size())
	now.fill(-1)
	var used := PackedInt32Array()
	var order := PackedInt32Array()
	order.resize(idx.size())
	for i: int in idx.size():
		var v: int = idx[i]
		if now[v] < 0:
			now[v] = used.size()
			used.append(v)
		order[i] = now[v]
	b[Mesh.ARRAY_INDEX] = order
	for ch: int in Mesh.ARRAY_INDEX:
		if a[ch] == null:
			continue
		@warning_ignore("integer_division")
		var wide: int = a[ch].size() / pts.size()
		var out: Variant = a[ch].duplicate()
		out.resize(used.size() * wide)
		for i: int in used.size():
			for w: int in wide:
				out[i * wide + w] = a[ch][used[i] * wide + w]
		b[ch] = out
	if xf != Transform3D.IDENTITY:
		b[Mesh.ARRAY_VERTEX] = xf * (b[Mesh.ARRAY_VERTEX] as PackedVector3Array)
		if b[Mesh.ARRAY_NORMAL] != null:
			b[Mesh.ARRAY_NORMAL] = Transform3D(xf.basis, Vector3.ZERO) * (b[Mesh.ARRAY_NORMAL] as PackedVector3Array)
	var mesh := from.mesh as ArrayMesh
	to.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b, [], {}, mesh.surface_get_format(s) & AutoLod.CUSTOM_BITS)
	to.surface_set_name(to.get_surface_count() - 1, mesh.surface_get_name(s))
	to.surface_set_material(to.get_surface_count() - 1, mesh.surface_get_material(s))
	mats.append(from.get_surface_override_material(s))
	keep.append(b)
