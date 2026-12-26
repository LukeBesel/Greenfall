class_name RobotFarProxy
extends RefCounted
## [planets] A cheap far view for the procedural robot bodies (robots/kinds/*.gd), like the Blender
## workers' far mesh (RobotVisual FAR_M): from FAR_M on a robot is ONE mesh of a few hundred
## triangles in its paint colours (vertex colours, one shared material) plus two small eye dots in
## the robot's own eye material (so the Locker's glow colour and the blink/sputter still apply).
## RobotVisual.build calls build(v) right after the body script's build(): it walks v._body, skips
## tiny parts, glow halos and stencils, stands low-segment primitives in for spheres, cylinders,
## capsules and tori (and the cached rounded boxes), coarsens other meshes by vertex clustering,
## and ends every near mesh at FAR_M.

## Parts whose longest side (robot space) is under this many metres are left out far away.
const MIN_LONG: float = 0.07
## ...and thin parts (wires, rods, rims) whose middle side is under this.
const MIN_MID: float = 0.028
## Fade margins, as the workers.
const MARGIN: float = 3.0
## Coarse stand-ins: segments round, rings down.
const ROUND_SEGS: int = 7
const SMALL_SEGS: int = 5
## A clustered mesh with more triangles than this falls back to a coarser grid, then to its box.
const CLUSTER_MAX: int = 120

static var _mat: StandardMaterial3D
static var _prim_cache: Dictionary = {}
static var _cluster_cache: Dictionary = {}


## Builds v._far for a procedural body and ends the near meshes at FAR_M. Nothing for the workers.
static func build(v: RobotVisual) -> void:
	if v == null or v._body == null or v._worker:
		return
	var acc := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	var eyes := {"v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	_walk(v, v._body, v._body.transform, false, false, acc, eyes)
	if (acc["i"] as PackedInt32Array).is_empty():
		return
	var mesh := ArrayMesh.new()
	_commit(mesh, acc)
	var eye_surface: int = -1
	if not (eyes["i"] as PackedInt32Array).is_empty() and v._eye_mat != null:
		_commit(mesh, eyes)
		eye_surface = 1
	var far := MeshInstance3D.new()
	far.name = "Far"
	far.mesh = mesh
	far.material_override = null
	mesh.surface_set_material(0, _shared_mat())
	if eye_surface >= 0:
		far.set_surface_override_material(eye_surface, v._eye_mat)
	far.visibility_range_begin = RobotVisual.FAR_M
	far.visibility_range_begin_margin = MARGIN
	v.add_child(far)
	v._far = far


## Triangles of v._far (0 when it has none).
static func far_tris(v: RobotVisual) -> int:
	if v == null or v._far == null or v._far.mesh == null:
		return 0
	var t: int = 0
	for s: int in v._far.mesh.get_surface_count():
		t += v._far.mesh.surface_get_array_index_len(s) / 3
	return t


static func _shared_mat() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.62
		_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	return _mat


static func _commit(mesh: ArrayMesh, a: Dictionary) -> void:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = a["v"]
	arrays[Mesh.ARRAY_NORMAL] = a["n"]
	arrays[Mesh.ARRAY_COLOR] = a["c"]
	arrays[Mesh.ARRAY_INDEX] = a["i"]
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)


static func _walk(v: RobotVisual, n: Node, xf: Transform3D, hidden: bool, in_eye: bool, acc: Dictionary, eyes: Dictionary) -> void:
	var gi := n as GeometryInstance3D
	if gi != null:
		if gi.visibility_range_end <= 0.0 or gi.visibility_range_end > RobotVisual.FAR_M:
			gi.visibility_range_end = RobotVisual.FAR_M
			gi.visibility_range_end_margin = MARGIN
		var mi := n as MeshInstance3D
		if mi != null:
			v._near.append(mi)
			if not hidden and mi.mesh != null:
				_take(mi, xf, in_eye, acc, eyes)
	for c: Node in n.get_children():
		var c3 := c as Node3D
		if c3 == null:
			continue
		_walk(v, c3, xf * c3.transform, hidden or not c3.visible, in_eye or c3 == v._eye, acc, eyes)


## What a part's material looks like far away: "skip" (halos, fields), "glow" (lamps, eyes) or
## "paint" with its colour (sRGB).
static func _look_of(m: Material) -> Dictionary:
	if m == null:
		return {"kind": "paint", "col": Color(0.5, 0.5, 0.5)}
	var bm := m as BaseMaterial3D
	if bm != null:
		if bm.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			return {"kind": "skip"}
		if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and bm.albedo_color.a < 0.5:
			return {"kind": "skip"}
		if bm.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
			return {"kind": "glow", "col": bm.albedo_color}
		if bm.emission_enabled and bm.emission_energy_multiplier * maxf(bm.emission.r, maxf(bm.emission.g, bm.emission.b)) > 0.3:
			return {"kind": "glow", "col": bm.emission}
		var c: Color = bm.albedo_color
		var vcol: bool = bm.vertex_color_use_as_albedo
		if bm.albedo_texture != null:
			c = c.darkened(0.15)
		if bm.metallic > 0.6:
			c = c.darkened(0.25)  # bare metal reads darker than its albedo without reflections
		return {"kind": "paint", "col": Color(c.r, c.g, c.b, 1.0), "vcol": vcol, "vcol_srgb": bm.vertex_color_is_srgb}
	var sm := m as ShaderMaterial
	if sm != null and sm.shader != null:
		var rm: String = _render_mode(sm.shader)
		if rm.contains("blend_add") or rm.contains("blend_premul"):
			return {"kind": "skip"}
		var col: Variant = null
		for p: String in ["paint_color", "albedo", "albedo_color", "base_color", "color", "paint", "tint"]:
			col = _param(sm, p)
			if col is Color:
				break
		if not (col is Color):
			return {"kind": "paint", "col": Color(0.5, 0.5, 0.5)}
		var c2: Color = col
		if rm.contains("unshaded"):
			return {"kind": "glow", "col": c2}
		# Wear the worn-paint shaders put on top: bare metal or rust through the paint, dust, grime.
		var cover: Variant = _param(sm, "paint_coverage")
		if cover is float:
			var bare: float = clampf(1.0 - float(cover), 0.0, 1.0)
			var rust: Variant = _param(sm, "rust_amount")
			var under: Color = Color(0.42, 0.4, 0.38).lerp(Color(0.42, 0.24, 0.14), float(rust) if rust is float else 0.3)
			c2 = c2.lerp(under, bare * 0.45)
		var dust: Variant = _param(sm, "dust")
		if dust is float:
			c2 = c2.lerp(Color(0.66, 0.6, 0.5), clampf(float(dust), 0.0, 1.0) * 0.18)
		var grime: Variant = _param(sm, "grime")
		if grime is float:
			c2 = c2.darkened(clampf(float(grime), 0.0, 1.0) * 0.12)
		var metal: Variant = _param(sm, "paint_metallic")
		if metal is float and float(metal) > 0.6:
			c2 = c2.darkened(0.2)
		return {"kind": "paint", "col": Color(c2.r, c2.g, c2.b, 1.0)}
	return {"kind": "paint", "col": Color(0.5, 0.5, 0.5)}


static func _render_mode(sh: Shader) -> String:
	var key: String = "rm|%d" % sh.get_instance_id()
	if not _prim_cache.has(key):
		var re := RegEx.create_from_string("(?m)^\\s*render_mode[^;]*;")
		var m: RegExMatch = re.search(sh.code)
		_prim_cache[key] = m.get_string() if m != null else ""
	return _prim_cache[key]


static func _param(sm: ShaderMaterial, p: String) -> Variant:
	var val: Variant = sm.get_shader_parameter(p)
	if val == null:
		val = RenderingServer.shader_get_parameter_default(sm.shader.get_rid(), p)
	if val is Vector4:
		var q: Vector4 = val
		return Color(q.x, q.y, q.z, q.w)
	if val is Vector3:
		var q3: Vector3 = val
		return Color(q3.x, q3.y, q3.z, 1.0)
	return val


static func _mat_of(mi: MeshInstance3D, s: int) -> Material:
	if mi.material_override != null:
		return mi.material_override
	var m: Material = mi.get_surface_override_material(s)
	if m == null and s < mi.mesh.get_surface_count():
		m = mi.mesh.surface_get_material(s)
	return m


static func _take(mi: MeshInstance3D, xf: Transform3D, in_eye: bool, acc: Dictionary, eyes: Dictionary) -> void:
	var mesh: Mesh = mi.mesh
	var bb: AABB = xf * mesh.get_aabb()
	var ext: Array[float] = [bb.size.x, bb.size.y, bb.size.z]
	ext.sort()
	var look: Dictionary = _look_of(_mat_of(mi, 0))
	if in_eye and str(look["kind"]) == "glow":
		_eye_dot(mi, xf, eyes)
		return
	if ext[2] < MIN_LONG or ext[1] < MIN_MID:
		return
	if str(look["kind"]) != "paint":
		return
	var col: Color = look["col"]
	# The later crew has purpose-built silhouettes for details such as
	# open grabs. An empty outline leaves that fitting off at a distance.
	var arr: Array = mi.get_meta(&"planet_outline") if mi.has_meta(&"planet_outline") else _coarse(mesh)
	if arr.is_empty():
		return
	_append(acc, arr, xf, col, bool(look.get("vcol", false)), bool(look.get("vcol_srgb", false)))


## Two small lit dots where the eyes are: a flat box the size of each eye mesh, a little in front.
static func _eye_dot(mi: MeshInstance3D, xf: Transform3D, eyes: Dictionary) -> void:
	var lb: AABB = mi.mesh.get_aabb()
	var s := Vector3(lb.size.x * 0.8, lb.size.y * 0.8, maxf(lb.size.z, 0.01))
	var key: String = "eye|%s" % s
	if not _prim_cache.has(key):
		var b := BoxMesh.new()
		b.size = s
		_prim_cache[key] = MeshData.arrays(b, 0)
	var arr: Array = _prim_cache[key]
	_append(eyes, arr, xf * Transform3D(Basis.IDENTITY, lb.get_center()), Color.WHITE)


static func _append(acc: Dictionary, arr: Array, xf: Transform3D, col: Color, vcol: bool = false, vcol_srgb: bool = false) -> void:
	var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var pn: Variant = arr[Mesh.ARRAY_NORMAL]
	var pc: Variant = arr[Mesh.ARRAY_COLOR] if vcol else null
	var has_c: bool = pc is PackedColorArray and (pc as PackedColorArray).size() == pv.size()
	var pi: Variant = arr[Mesh.ARRAY_INDEX]
	var vs: PackedVector3Array = acc["v"]
	var ns: PackedVector3Array = acc["n"]
	var cs: PackedColorArray = acc["c"]
	var ids: PackedInt32Array = acc["i"]
	var base: int = vs.size()
	var nb: Basis = xf.basis.inverse().transposed()
	var has_n: bool = pn is PackedVector3Array and (pn as PackedVector3Array).size() == pv.size()
	for k: int in pv.size():
		vs.append(xf * pv[k])
		ns.append((nb * (pn as PackedVector3Array)[k]).normalized() if has_n else Vector3.UP)
		if has_c:  # the material multiplies its albedo by the vertex colour (linear unless it says sRGB)
			var vc: Color = (pc as PackedColorArray)[k]
			cs.append((col.srgb_to_linear() * (vc.srgb_to_linear() if vcol_srgb else vc)).linear_to_srgb())
		else:
			cs.append(col)
	var flip: bool = xf.basis.determinant() < 0.0
	var idx: PackedInt32Array = pi if pi is PackedInt32Array and not (pi as PackedInt32Array).is_empty() else PackedInt32Array()
	if idx.is_empty():
		for k: int in range(0, pv.size() - 2, 3):
			idx.append_array([k, k + 1, k + 2])
	for t: int in range(0, idx.size() - 2, 3):
		if flip:
			ids.append_array([base + idx[t], base + idx[t + 2], base + idx[t + 1]])
		else:
			ids.append_array([base + idx[t], base + idx[t + 1], base + idx[t + 2]])
	acc["v"] = vs
	acc["n"] = ns
	acc["c"] = cs
	acc["i"] = ids


## A coarse stand-in for a mesh (surface arrays): low-segment primitives, the family's rounded
## boxes with one bevel step, other meshes clustered on a grid of at most 3 cells a side.
static func _coarse(mesh: Mesh) -> Array:
	var key: String = ""
	var stand: PrimitiveMesh = null
	if mesh is SphereMesh:
		var s: SphereMesh = mesh
		key = "sph|%.4f|%.4f|%s" % [s.radius, s.height, s.is_hemisphere]
		if not _prim_cache.has(key):
			var n := SphereMesh.new()
			n.radius = s.radius
			n.height = s.height
			n.is_hemisphere = s.is_hemisphere
			var big: bool = maxf(s.radius, s.height * 0.5) > 0.12
			n.radial_segments = ROUND_SEGS + 1 if big else SMALL_SEGS + 1
			n.rings = 4 if big else 3
			stand = n
	elif mesh is CylinderMesh:
		var c: CylinderMesh = mesh
		key = "cyl|%.4f|%.4f|%.4f|%s|%s" % [c.top_radius, c.bottom_radius, c.height, c.cap_top, c.cap_bottom]
		if not _prim_cache.has(key):
			var n2 := CylinderMesh.new()
			n2.top_radius = c.top_radius
			n2.bottom_radius = c.bottom_radius
			n2.height = c.height
			n2.cap_top = c.cap_top
			n2.cap_bottom = c.cap_bottom
			n2.radial_segments = ROUND_SEGS if maxf(c.top_radius, c.bottom_radius) > 0.08 else SMALL_SEGS
			n2.rings = 0
			stand = n2
	elif mesh is CapsuleMesh:
		var cp: CapsuleMesh = mesh
		key = "cap|%.4f|%.4f" % [cp.radius, cp.height]
		if not _prim_cache.has(key):
			var n3 := CapsuleMesh.new()
			n3.radius = cp.radius
			n3.height = cp.height
			n3.radial_segments = SMALL_SEGS
			n3.rings = 0
			stand = n3
	elif mesh is TorusMesh:
		var tr: TorusMesh = mesh
		key = "tor|%.4f|%.4f" % [tr.inner_radius, tr.outer_radius]
		if not _prim_cache.has(key):
			var n4 := TorusMesh.new()
			n4.inner_radius = tr.inner_radius
			n4.outer_radius = tr.outer_radius
			n4.rings = 7
			n4.ring_segments = 3
			stand = n4
	elif mesh is BoxMesh:
		var bx: BoxMesh = mesh
		key = "box|%s" % bx.size
		if not _prim_cache.has(key):
			var n5 := BoxMesh.new()
			n5.size = bx.size
			stand = n5
	elif mesh is PrimitiveMesh:
		key = "prim|%d" % mesh.get_instance_id()
		if not _prim_cache.has(key):
			_prim_cache[key] = MeshData.arrays(mesh, 0) if mesh.get_surface_count() > 0 else []
	if key != "":
		if stand != null:
			if mesh is PrimitiveMesh and (mesh as PrimitiveMesh).flip_faces:
				stand.flip_faces = true
			_prim_cache[key] = MeshData.arrays(stand, 0)
		return _prim_cache[key]
	# A rounded box from RobotVisual._rbox: the same box with one bevel step.
	for k: String in RobotVisual._rbox_cache:
		if RobotVisual._rbox_cache[k] == mesh:
			var rk: String = "rbox|" + k
			if not _prim_cache.has(rk):
				var r: float = float(k.split("|")[1])
				_prim_cache[rk] = ProcMesh.rounded_arrays(mesh.get_aabb().size, r, 1)
			return _prim_cache[rk]
	return _clustered(mesh)


## Vertex clustering (all surfaces merged): each vertex snaps to the mean of its grid cell, triangles
## that fold are dropped. Cached per mesh resource.
static func _clustered(mesh: Mesh) -> Array:
	var id: int = mesh.get_instance_id()
	if _cluster_cache.has(id):
		var hit: Array = _cluster_cache[id]
		if (hit[0] as WeakRef).get_ref() == mesh:
			return hit[1]
	if _cluster_cache.size() > 256:
		_cluster_cache.clear()
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pc := PackedColorArray()
	var pi := PackedInt32Array()
	for s: int in mesh.get_surface_count():
		var a: Array = MeshData.plain(mesh, s)
		if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null:
			continue
		var sv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var sn: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var si: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var base: int = pv.size()
		pv.append_array(sv)
		var sc: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		if sc.size() == sv.size():
			pc.append_array(sc)
		else:
			for k: int in sv.size():
				pc.append(Color.WHITE)
		if sn.size() == sv.size():
			pn.append_array(sn)
		else:
			for k: int in sv.size():
				pn.append(Vector3.ZERO)
		if si.is_empty():
			for k: int in sv.size():
				pi.append(base + k)
		else:
			for k: int in si:
				pi.append(base + k)
	var out: Array = []
	if pi.size() / 3 <= 48:
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = pv
		out[Mesh.ARRAY_NORMAL] = pn
		out[Mesh.ARRAY_COLOR] = pc
		out[Mesh.ARRAY_INDEX] = pi
	else:
		# Finest grid first; front and back faces kept apart first, merged when that is still too many.
		for att: Array in [[3, true], [3, false], [2, true], [2, false]]:
			out = _cluster_grid(mesh.get_aabb(), pv, pn, pc, pi, int(att[0]), bool(att[1]))
			if (out[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 <= CLUSTER_MAX:
				break
		if (out[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 > CLUSTER_MAX:
			var b := BoxMesh.new()
			b.size = mesh.get_aabb().size
			var ba: Array = MeshData.arrays(b, 0)
			var off: Vector3 = mesh.get_aabb().get_center()
			var bv: PackedVector3Array = ba[Mesh.ARRAY_VERTEX]
			for k: int in bv.size():
				bv[k] += off
			ba[Mesh.ARRAY_VERTEX] = bv
			var avg := Color(0, 0, 0, 0)
			for c: Color in pc:
				avg += c
			var bc := PackedColorArray()
			bc.resize(bv.size())
			bc.fill(avg / maxf(1.0, float(pc.size())))
			ba[Mesh.ARRAY_COLOR] = bc
			out = ba
	_cluster_cache[id] = [weakref(mesh), out]
	return out


static func _cluster_grid(bb: AABB, pv: PackedVector3Array, pn: PackedVector3Array, pc: PackedColorArray, pi: PackedInt32Array, side: int, split: bool) -> Array:
	var out: Array = []
	var longest: float = maxf(bb.size.x, maxf(bb.size.y, bb.size.z))
	var cell: float = maxf(longest / float(side), 0.04)
	# Every side over 8 cm keeps at least two cells: a loop (a track belt) keeps its top and bottom.
	var cells := Vector3i.ZERO
	for ax: int in 3:
		cells[ax] = clampi(ceili(bb.size[ax] / cell - 0.25), 2 if bb.size[ax] > 0.08 else 1, side)
	var which := PackedInt32Array()
	which.resize(pv.size())
	var sums: Dictionary = {}
	var order: Array[int] = []
	for k: int in pv.size():
		var q: Vector3 = (pv[k] - bb.position) / bb.size.max(Vector3(0.0001, 0.0001, 0.0001))
		var c := Vector3i(clampi(int(q.x * cells.x), 0, cells.x - 1), clampi(int(q.y * cells.y), 0, cells.y - 1), clampi(int(q.z * cells.z), 0, cells.z - 1))
		# Normals that face apart stay apart (front and back of a thin plate).
		var nrm: Vector3 = pn[k]
		var ax: int = nrm.abs().max_axis_index()
		var nk: int = (ax * 2 + (1 if nrm[ax] < 0.0 else 0)) if split else 0
		var key: int = ((c.x * 4 + c.y) * 4 + c.z) * 8 + nk
		if not sums.has(key):
			sums[key] = [Vector3.ZERO, Vector3.ZERO, 0, order.size(), Color(0, 0, 0, 0)]
			order.append(key)
		var e: Array = sums[key]
		e[0] = (e[0] as Vector3) + pv[k]
		e[1] = (e[1] as Vector3) + nrm
		e[2] = int(e[2]) + 1
		e[4] = (e[4] as Color) + pc[k]
		which[k] = int(e[3])
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	for key: int in order:
		var e2: Array = sums[key]
		ov.append((e2[0] as Vector3) / float(e2[2]))
		oc.append((e2[4] as Color) / float(e2[2]))
		var nn: Vector3 = e2[1]
		on.append(nn.normalized() if nn.length() > 0.0001 else Vector3.UP)
	var oi := PackedInt32Array()
	var seen: Dictionary = {}
	for t: int in range(0, pi.size() - 2, 3):
		var a0: int = which[pi[t]]
		var a1: int = which[pi[t + 1]]
		var a2: int = which[pi[t + 2]]
		if a0 == a1 or a1 == a2 or a0 == a2:
			continue
		# Same triangle, same winding: once.
		var lo: int = mini(a0, mini(a1, a2))
		var tri: Vector3i = Vector3i(a0, a1, a2) if lo == a0 else (Vector3i(a1, a2, a0) if lo == a1 else Vector3i(a2, a0, a1))
		if seen.has(tri):
			continue
		seen[tri] = true
		oi.append_array([a0, a1, a2])
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = ov
	out[Mesh.ARRAY_NORMAL] = on
	out[Mesh.ARRAY_COLOR] = oc
	out[Mesh.ARRAY_INDEX] = oi
	return out
