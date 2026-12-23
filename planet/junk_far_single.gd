class_name JunkFarSingle
extends RefCounted
## [orbE] Far junk impostors in one draw per model (docs/PERFORMANCE.md, perf pass 4). The far
## band (JunkLod.far_mesh) keeps every surface of a model with its own material: a crate of wine
## bottles was 16 draws per MultiMesh. At impostor distance a piece is a few pixels, so its
## surfaces merge into one, each tinted with its material's average colour (albedo x texture
## average) in the vertex colours, under one shared material.

static var _cache: Dictionary = {}  # mesh rid -> Mesh
static var _colors: Dictionary = {}  # material id -> Color
static var _mat: StandardMaterial3D
const GREY := Color(0.5, 0.5, 0.5)


static func single(mesh: Mesh) -> Mesh:
	if mesh == null or mesh.get_surface_count() <= 1:
		return mesh
	var key: int = mesh.get_rid().get_id()
	if _cache.has(key):
		return _cache[key]
	var colors: Array = []
	for s: int in mesh.get_surface_count():
		colors.append(average_color(mesh.surface_get_material(s)))
	return keep(mesh, one_surface(JunkLod.arrays_of(mesh), colors))


## single()'s slow half, for any thread: these surfaces' arrays as one's, each in its colour.
static func one_surface(surfaces: Array, colors: Array) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: int in surfaces.size():
		var arrays: Array = surfaces[s]
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] if arrays[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var col: Color = colors[s]
		var count: int = idx.size() if not idx.is_empty() else verts.size()
		for i: int in count:
			var vi: int = idx[i] if not idx.is_empty() else i
			st.set_color(col)
			if not norms.is_empty():
				st.set_normal(norms[vi])
			st.add_vertex(verts[vi])
	st.index()
	return st.commit_to_arrays()


## The mesh of one_surface()'s arrays, as single(mesh) from now on.
static func keep(mesh: Mesh, arrays: Array) -> Mesh:
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	out.surface_set_material(0, material())
	_cache[mesh.get_rid().get_id()] = out
	return out


## The shared far material: vertex colour, matte (the far band casts no shadow).
static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.85
	return _mat


## A material's look at a distance: albedo colour times its texture's average.
static func average_color(m: Material) -> Color:
	if not knows(m):
		_colors[m.get_instance_id()] = averaged(picture(m))
	return _colors[m.get_instance_id()] if m else GREY


static func has(mesh: Mesh) -> bool:
	return _cache.has(mesh.get_rid().get_id())


static func know(m: Material, c: Color) -> void:
	if not knows(m):
		_colors[m.get_instance_id()] = c


static func knows(m: Material) -> bool:
	return m == null or _colors.has(m.get_instance_id())


## What colours a material: [its colour, its texture's picture or null]. For the main thread, which reads it back.
static func picture(m: Material) -> Array:
	var bm := m as BaseMaterial3D
	if bm == null:
		return [GREY, null]
	return [bm.albedo_color, bm.albedo_texture.get_image() if bm.albedo_texture else null]


## picture() as one colour, on any thread.
static func averaged(of: Array) -> Color:
	var c: Color = of[0]
	if of[1] == null:
		return c
	var img: Image = (of[1] as Image).duplicate()
	if img.is_compressed():
		img.decompress()
	# A direct bilinear resize to 1x1 samples only the centre
	# of the atlas. Trilinear needs the mip chain to exist first.
	if not img.has_mipmaps():
		img.generate_mipmaps()
	img.resize(1, 1, Image.INTERPOLATE_TRILINEAR)
	var t: Color = img.get_pixel(0, 0)
	return Color(c.r * t.r, c.g * t.g, c.b * t.b, 1.0)
