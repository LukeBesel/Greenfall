class_name ProcMesh
extends RefCounted
## Procedural mesh helpers. All meshes carry vertex colors so one toon material can serve many parts.
## Vertex color alpha is used by the junk shader as "how much the instance tint applies".


## Rounded box centered at origin. Built from a subdivided cube whose points are pushed onto
## an inner box + radius, giving soft toy-like edges.
static func rounded_box(size: Vector3, radius: float, seg: int = 4, color: Color = Color.WHITE) -> ArrayMesh:
	var out := ArrayMesh.new()
	var arrays: Array = rounded_arrays(size, radius, seg, color)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	MeshData.made(out, arrays, true)
	return out


## Its surface arrays, for a box that is only merged into something else (MeshData.of).
static func rounded_arrays(size: Vector3, radius: float, seg: int = 4, color: Color = Color.WHITE) -> Array:
	var h: Vector3 = size * 0.5
	var r: float = minf(radius, minf(h.x, minf(h.y, h.z)) * 0.999)
	var inner: Vector3 = h - Vector3(r, r, r)
	var n: int = maxi(2, seg * 2)
	var row: int = n + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	verts.resize(6 * n * n * 6)
	norms.resize(verts.size())
	var at: int = 0
	var pts := PackedVector3Array()
	var dirs := PackedVector3Array()
	pts.resize(row * row)
	dirs.resize(row * row)
	# Each face: normal axis and two tangent axes.
	var faces: Array = [
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
	]
	for f: Array in faces:
		var nrm: Vector3 = f[0]
		var u: Vector3 = f[1]
		var v: Vector3 = f[2]
		for j: int in row:
			var b: float = float(j) / n * 2.0 - 1.0
			for i: int in row:
				var a: float = float(i) / n * 2.0 - 1.0
				var p: Vector3 = (nrm + u * a + v * b) * h
				var c: Vector3 = p.clamp(-inner, inner)
				var d: Vector3 = p - c
				var dn: Vector3 = d.normalized() if d.length() > 0.00001 else nrm
				pts[j * row + i] = c + dn * r
				dirs[j * row + i] = dn
		for j: int in n:
			for i: int in n:
				var k: int = j * row + i
				for q: int in [k, k + 1, k + row + 1, k, k + row + 1, k + row]:  # [world2] clockwise from outside (was inside-out: see-through with back-face culling)
					verts[at] = pts[q]
					norms[at] = dirs[q]
					at += 1
	var cols := PackedColorArray()
	cols.resize(verts.size())
	cols.fill(color)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	return arrays


## Merges parts into one ArrayMesh. parts: Array of {mesh: Mesh, xform: Transform3D, color: Color}.
## Colors overwrite per part so the result has consistent vertex colors.
static func merge(parts: Array) -> ArrayMesh:
	var out := ArrayMesh.new()
	var arrays: Array = merged_arrays(parts)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	MeshData.briefly(out, arrays)
	AutoLod.later(out, [arrays])
	return out


static func merged_arrays(parts: Array) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()
	for part_: Dictionary in parts:
		var mesh: Mesh = part_["mesh"]
		var xf_: Transform3D = part_.get("xform", Transform3D.IDENTITY)
		var col: Color = part_.get("color", Color.WHITE)
		var basis_n: Basis = xf_.basis.inverse().transposed()
		var even: bool = basis_n.is_conformal() and is_equal_approx(basis_n.x.length_squared(), 1.0)  # lengths stay as they are
		for s: int in MeshData.count(mesh):
			var arr: Array = MeshData.plain(mesh, s)
			if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null or arr[Mesh.ARRAY_NORMAL] == null:
				continue  # [main] empty surface (a zero-size piece): nothing to merge
			var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var pi: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var pc: Variant = arr[Mesh.ARRAY_COLOR]
			var use_src_col: bool = part_.get("keep_colors", false) and pc != null
			var base: int = verts.size()
			verts.append_array(xf_ * pv)
			var turned: PackedVector3Array = Transform3D(basis_n, Vector3.ZERO) * pn
			if not even:
				for i: int in turned.size():
					turned[i] = turned[i].normalized()
			if turned.size() != pv.size():
				var had: int = turned.size()
				turned.resize(pv.size())
				for i: int in range(had, pv.size()):
					turned[i] = Vector3.UP
			norms.append_array(turned)
			if use_src_col:
				cols.append_array((pc as PackedColorArray).slice(0, pv.size()))
			else:
				var flat := PackedColorArray()
				flat.resize(pv.size())
				flat.fill(col)
				cols.append_array(flat)
			var count: int = pv.size() if pi.is_empty() else pi.size()
			var from: int = idxs.size()
			idxs.resize(from + count)
			if pi.is_empty():
				for i: int in count:
					idxs[from + i] = base + i
			else:
				for i: int in count:
					idxs[from + i] = base + pi[i]
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idxs
	return arrays


static func part(mesh: Mesh, xform: Transform3D = Transform3D.IDENTITY, color: Color = Color.WHITE) -> Dictionary:
	return {"mesh": mesh, "xform": xform, "color": color}


static func cyl(r_top: float, r_bot: float, height: float, segs: int = 12) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = r_top
	m.bottom_radius = r_bot
	m.height = height
	m.radial_segments = segs
	m.rings = 1
	return m


static func sphere(radius: float, segs: int = 12, rings: int = 6) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segs
	m.rings = rings
	return m


static func hemisphere(radius: float, segs: int = 16, rings: int = 6) -> SphereMesh:
	var m := sphere(radius, segs, rings)
	m.is_hemisphere = true
	m.height = radius
	return m


static func torus(inner: float, outer: float, rings: int = 16, ring_segs: int = 8) -> TorusMesh:
	var m := TorusMesh.new()
	m.inner_radius = inner
	m.outer_radius = outer
	m.rings = rings
	m.ring_segments = ring_segs
	return m


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func capsule(radius: float, height: float) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 10
	m.rings = 3
	return m


static func xf(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot_deg * (PI / 180.0)).scaled(scl)
	return Transform3D(b, pos)


static func toon_material(color: Color, rust: float = 0.0, seed_: float = 0.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/toon.gdshader")
	m.set_shader_parameter("albedo", color)
	m.set_shader_parameter("rust_amount", rust)
	m.set_shader_parameter("rust_seed", seed_)
	return m
