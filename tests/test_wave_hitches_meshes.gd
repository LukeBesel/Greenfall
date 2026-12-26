extends GutTest
## Merging meshes in play (a robot out of the Bot Bay, a machine): the simple shapes are worked out and
## a merged mesh carries its arrays, so nothing waits for the graphics chip to hand them back. What
## comes out is what the plain code gave before (_plain_box and _plain_merge below are that code).

const KEPT := &"made_from"  # MeshData.MADE
## How far a channel may be off: a mesh read back is packed (normals in 16 bits, colours in 8, cut off).
const OFF: Dictionary = {Mesh.ARRAY_VERTEX: 0.0005, Mesh.ARRAY_NORMAL: 0.002, Mesh.ARRAY_COLOR: 0.01, Mesh.ARRAY_INDEX: 0.5}


func before_each() -> void:
	assert_null(BuildBudget.current, "in play, not behind a loading screen")
	MeshData.clear()


func after_each() -> void:
	BuildBudget.end()


func _shapes() -> Array:
	return [ProcMesh.box(Vector3(0.4, 0.1, 0.7)), ProcMesh.cyl(0.1, 0.2, 0.5, 9), ProcMesh.sphere(0.3, 10, 5), ProcMesh.torus(0.2, 0.3, 12, 5)]


func _same(got: Array, want: Array, what: String) -> void:
	for k: int in OFF:
		assert_eq(typeof(got[k]), typeof(want[k]), "%s: array %d" % [what, k])
		if typeof(got[k]) == TYPE_NIL or typeof(want[k]) == TYPE_NIL:
			continue
		assert_eq(got[k].size(), want[k].size(), "%s: size of array %d" % [what, k])
		var off: float = 0.0
		for i: int in mini(got[k].size(), want[k].size()):
			var d: Variant = got[k][i] - want[k][i]
			if d is Color:
				d = Vector4(d.r, d.g, d.b, d.a)
			off = maxf(off, absf(d) if d is float or d is int else d.length())
		assert_lt(off, float(OFF[k]), "%s: array %d" % [what, k])


func test_simple_shapes_are_worked_out_in_play_too() -> void:
	var parts: Array = []
	for mesh: Mesh in _shapes():
		parts.append(ProcMesh.part(mesh))
	ProcMesh.merge(parts)
	assert_eq(MeshData._shapes.size(), 4, "one model of each kind is read, once")
	ProcMesh.merge(parts)
	ProcMesh.merge([ProcMesh.part(ProcMesh.box(Vector3(2.0, 3.0, 4.0))), ProcMesh.part(ProcMesh.cyl(0.4, 0.4, 2.0, 9))])
	assert_eq(MeshData._shapes.size(), 4, "a box or a cylinder of another size needs no new one")


func test_a_mesh_made_in_play_carries_its_arrays() -> void:
	var made: Array = [ProcMesh.rounded_box(Vector3(0.5, 0.3, 0.4), 0.06, 2, Color(0.8, 0.4, 0.2, 0.5)),
		ProcMesh.merge([ProcMesh.part(ProcMesh.sphere(0.3, 8, 4), ProcMesh.xf(Vector3.ONE), Color.CORAL)])]
	for mesh: ArrayMesh in made:
		assert_true(mesh.has_meta(KEPT), "the next merge finds them on the mesh")
		if mesh.has_meta(KEPT):
			_same(mesh.get_meta(KEPT), mesh.surface_get_arrays(0), "carried")


## The robots keep their rounded boxes for the whole game. One first made behind the loading screen, or
## while a town builds, is merged again by every such robot in play: it is read back once, not each time.
func test_a_box_from_a_build_is_read_back_once_in_play() -> void:
	BuildBudget.begin(get_tree())
	var box: ArrayMesh = ProcMesh.rounded_box(Vector3(0.5, 0.3, 0.4), 0.06, 2)
	var parts: Array = [ProcMesh.part(box, ProcMesh.xf(Vector3.ONE, Vector3(30, 40, 50)), Color.CORAL)]
	_same(ProcMesh.merged_arrays(parts), _plain_merge(parts), "during the build")
	BuildBudget.end()
	assert_eq(box.get_meta(KEPT, []), [], "a build has its own copies: a box nobody merges in play keeps none")
	_same(ProcMesh.merged_arrays(parts), _plain_merge(parts), "the first merge in play")
	var kept: Array = box.get_meta(KEPT, [])
	assert_false(kept.is_empty(), "the next merge finds them on the box")
	if not kept.is_empty():
		_same(kept, box.surface_get_arrays(0), "kept")
		_same(ProcMesh.merged_arrays(parts), _plain_merge(parts), "the next merge")


func test_a_merge_gives_what_the_plain_loop_gave() -> void:
	var made: ArrayMesh = ProcMesh.rounded_box(Vector3(0.5, 0.3, 0.4), 0.06, 2, Color(0.8, 0.4, 0.2, 0.5))
	var ways: Dictionary = {
		"turned": ProcMesh.xf(Vector3(1.0, 2.0, 3.0), Vector3(30, 40, 50)),
		"stretched": ProcMesh.xf(Vector3(0.0, 1.0, 0.0), Vector3(10, 0, 70), Vector3(1.0, 0.4, 2.0)),
		"smaller": ProcMesh.xf(Vector3.ZERO, Vector3(0, 90, 0), Vector3.ONE * 0.3),
		"mirrored": Transform3D(Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), Vector3.RIGHT),
	}
	for way: String in ways:
		var parts: Array = []
		for mesh: Mesh in _shapes() + [made, MeshData.of(made.surface_get_arrays(0))]:
			parts.append(ProcMesh.part(mesh, ways[way], Color(0.2, 0.6, 0.9)))
		parts.append({"mesh": made, "xform": ways[way], "keep_colors": true})
		var once: ArrayMesh = ProcMesh.merge(parts)
		parts.append({"mesh": once, "xform": ways[way], "keep_colors": true})  # merged again, as a far stand-in is
		_same(ProcMesh.merged_arrays(parts), _plain_merge(parts), way)


func test_a_rounded_box_is_the_same_box() -> void:
	for box: Array in [[Vector3(0.5, 0.3, 0.4), 0.06, 4], [Vector3(1.0, 0.02, 2.0), 0.5, 1], [Vector3.ONE, 0.0, 2]]:
		var mesh: ArrayMesh = ProcMesh.rounded_box(box[0], box[1], box[2], Color(0.3, 0.9, 0.1, 0.4))
		_same(mesh.surface_get_arrays(0), _plain_box(box[0], box[1], box[2], Color(0.3, 0.9, 0.1, 0.4)).surface_get_arrays(0), str(box))


## Only the far stand-in reads a merged mesh again, right after the robot is built. Kept any longer, the
## copy would double what every robot, machine and prop made in play holds.
func test_a_merged_mesh_lets_go_of_its_arrays_after_the_frame() -> void:
	var box: ArrayMesh = ProcMesh.rounded_box(Vector3(0.5, 0.3, 0.4), 0.06, 2)
	var again: Array = []
	for i: int in 2:
		again.append({"mesh": ProcMesh.merge([ProcMesh.part(box), ProcMesh.part(ProcMesh.sphere(0.3 + i, 8, 4))]), "keep_colors": true})
	for part: Dictionary in again:
		assert_true(part["mesh"].has_meta(KEPT), "the far stand-in finds them")
	var want: Array = ProcMesh.merged_arrays(again)
	for i: int in 2:
		await get_tree().process_frame
	for part: Dictionary in again:
		assert_false(part["mesh"].has_meta(KEPT), "the frame is over")
	assert_true(box.has_meta(KEPT), "a small box keeps them for the next robot")
	_same(ProcMesh.merged_arrays(again), want, "merged again later")


## Who asks for arrays() may change them (the Scrap Cutter's track shoes do).
func test_the_copy_is_the_callers_in_play_too() -> void:
	for mesh: Mesh in _shapes():
		var mine: Array = MeshData.arrays(mesh, 0)
		mine[Mesh.ARRAY_VERTEX][0] = Vector3.ONE * 9.0
		assert_ne(MeshData.arrays(mesh, 0)[Mesh.ARRAY_VERTEX][0], Vector3.ONE * 9.0, mesh.get_class())


# --- The code from before ------------------------------------------------------------------------

func _plain_box(size: Vector3, radius: float, seg: int, color: Color) -> ArrayMesh:
	var h: Vector3 = size * 0.5
	var r: float = minf(radius, minf(h.x, minf(h.y, h.z)) * 0.999)
	var inner: Vector3 = h - Vector3(r, r, r)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n: int = maxi(2, seg * 2)
	var faces: Array = [
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP], [Vector3.LEFT, Vector3.FORWARD, Vector3.UP],
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK], [Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD],
		[Vector3.BACK, Vector3.LEFT, Vector3.UP], [Vector3.FORWARD, Vector3.RIGHT, Vector3.UP],
	]
	for f: Array in faces:
		var nrm: Vector3 = f[0]
		var grid: Array = []
		for j: int in n + 1:
			var row: Array = []
			for i: int in n + 1:
				var a: float = float(i) / n * 2.0 - 1.0
				var b: float = float(j) / n * 2.0 - 1.0
				var p: Vector3 = (nrm + (f[1] as Vector3) * a + (f[2] as Vector3) * b) * h
				var c: Vector3 = p.clamp(-inner, inner)
				var d: Vector3 = p - c
				var dn: Vector3 = d.normalized() if d.length() > 0.00001 else nrm
				row.append([c + dn * r, dn])
			grid.append(row)
		for j: int in n:
			for i: int in n:
				var q: Array = [grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], grid[j + 1][i]]
				for idx: int in [0, 1, 2, 0, 2, 3]:
					st.set_color(color)
					st.set_normal(q[idx][1])
					st.add_vertex(q[idx][0])
	return st.commit()


func _plain_merge(parts: Array) -> Array:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idxs := PackedInt32Array()
	for part: Dictionary in parts:
		var mesh: Mesh = part["mesh"]
		var xf: Transform3D = part.get("xform", Transform3D.IDENTITY)
		var col: Color = part.get("color", Color.WHITE)
		var basis_n: Basis = xf.basis.inverse().transposed()
		for s: int in mesh.get_surface_count():
			var arr: Array = mesh.surface_get_arrays(s)
			var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var pn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var pi: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var pc: Variant = arr[Mesh.ARRAY_COLOR]
			var own: bool = part.get("keep_colors", false) and pc != null
			var base: int = verts.size()
			for i: int in pv.size():
				verts.append(xf * pv[i])
				norms.append((basis_n * pn[i]).normalized())
				cols.append((pc as PackedColorArray)[i] if own else col)
			if pi.is_empty():
				for i: int in pv.size():
					idxs.append(base + i)
			else:
				for i: int in pi:
					idxs.append(base + i)
	var out: Array = []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_INDEX] = idxs
	return out
