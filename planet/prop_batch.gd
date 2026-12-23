class_name PropBatch
extends RefCounted
## [orbE] Draw-call batching for static loose props (docs/PERFORMANCE.md, perf pass 3): the
## direct mesh children of a container that never changes after it is built (the crash site's
## furrow clods and shards, an Anvil site's loose pieces) merge into one mesh per material and
## shadow mode. Conservative on purpose: only auto-named (never looked up by name), script-less,
## childless, visible MeshInstance3D children with no per-node overlay; everything else is left
## alone, and nothing that animates or is found by name is touched. The originals are hidden
## (kept for collision tools and unmerge); call merge() again after the container is rebuilt.

const NODE_NAME: String = "PropMerged"


static func merge(root: Node3D) -> Dictionary:
	if DevHooks.has("no-prop-batch"):  # A/B for the draw-call numbers
		return {"meshes": 0, "surfaces_out": 0}
	unmerge(root)
	var groups: Dictionary = {}
	var order: Array = []
	var hidden: Array[MeshInstance3D] = []
	for c: Node in root.get_children():
		var mi: MeshInstance3D = c as MeshInstance3D
		if mi == null or not _eligible(mi):
			continue
		var mesh: Mesh = mi.mesh
		for s: int in MeshData.count(mesh):
			var mat: Material = mi.get_active_material(s)
			var key: Array = [mat.get_instance_id() if mat else 0, _format(mesh, s), mi.cast_shadow]
			var g: Dictionary = groups.get(key, {})
			if g.is_empty():
				g = {"st": SurfaceTool.new(), "mat": mat, "shadow": mi.cast_shadow}
				groups[key] = g
				order.append(key)
			(g["st"] as SurfaceTool).append_from(MeshData.source(mesh), s, mi.transform)
		hidden.append(mi)
	if hidden.size() < 2:
		return {"meshes": 0, "surfaces_out": 0}
	var by_shadow: Dictionary = {}  # cast_shadow mode -> ArrayMesh
	var built: Dictionary = {}  # ArrayMesh -> the arrays of its surfaces
	for key: Array in order:
		var g: Dictionary = groups[key]
		var am: ArrayMesh = by_shadow.get(g["shadow"])
		if am == null:
			am = ArrayMesh.new()
			by_shadow[g["shadow"]] = am
		(g["st"] as SurfaceTool).commit(am)
		(built.get_or_add(am, []) as Array).append((g["st"] as SurfaceTool).commit_to_arrays())
		am.surface_set_material(am.get_surface_count() - 1, g["mat"])
	var n_out: int = 0
	var made: Array[MeshInstance3D] = []
	for mode: Variant in by_shadow:
		AutoLod.later(by_shadow[mode], built[by_shadow[mode]])
		var out := MeshInstance3D.new()
		out.name = "%s%d" % [NODE_NAME, int(mode)]  # one per shadow mode: siblings must not share a name (Godot renames the second)
		out.mesh = by_shadow[mode]
		out.cast_shadow = mode
		out.set_meta("no_collide", true)  # the originals' colliders were made at build time
		root.add_child(out)
		made.append(out)
		n_out += (by_shadow[mode] as ArrayMesh).get_surface_count()
	if Settings.quality == Settings.Quality.LOW and n_out > FarTwin.WORTH:
		root.add_child(FarTwin.of(made))
	for mi: MeshInstance3D in hidden:
		mi.visible = false
	root.set_meta("prop_batch_hidden", hidden)
	return {"meshes": hidden.size(), "surfaces_out": n_out}


static func unmerge(root: Node3D) -> void:
	for c: Node in root.get_children():
		if String(c.name).begins_with(NODE_NAME):
			root.remove_child(c)
			c.free()
	for mi: Variant in root.get_meta("prop_batch_hidden", []):
		if is_instance_valid(mi):
			(mi as MeshInstance3D).visible = true
	if root.has_meta("prop_batch_hidden"):
		root.remove_meta("prop_batch_hidden")


## Vertex format of a surface (ArrayMesh knows it; primitive meshes: which arrays it has), so
## only like surfaces share a SurfaceTool.
static func _format(mesh: Mesh, s: int) -> int:
	if mesh is ArrayMesh:
		return (mesh as ArrayMesh).surface_get_format(s)
	var a: Array = MeshData.arrays(mesh, s)
	var f: int = 0
	for i: int in a.size():
		if a[i] != null:
			f |= 1 << i
	return f


static func _eligible(mi: MeshInstance3D) -> bool:
	return mi.visible and mi.mesh != null and String(mi.name).begins_with("@") and mi.get_script() == null \
		and mi.get_child_count() == 0 and mi.material_overlay == null and mi.skin == null \
		and not mi.has_meta("no_batch")


# --- [v6flat] Builder batches for the planets' hub sites and props (Rime, Tidewell, Anvil) -----
# Moved here from the flat frontier district view (planet/frontier_view.gd), which went with the
# flat world.

## Merges primitive meshes per material into one ArrayMesh each.
class Batch:
	var sts: Dictionary = {}

	func add(mesh: Mesh, xf: Transform3D, mat: Material) -> void:
		var key: int = mat.get_instance_id()
		if not sts.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			sts[key] = [st, mat]
		for s: int in MeshData.count(mesh):
			(sts[key][0] as SurfaceTool).append_from(MeshData.source(mesh), s, xf)

	func flush(parent: Node3D, shadows: bool = true) -> void:
		for key: int in sts:
			var st: SurfaceTool = sts[key][0]
			var mi := MeshInstance3D.new()
			var arr: Array = st.commit_to_arrays()
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			AutoLod.later(am, [arr])
			mi.mesh = am
			mi.material_override = sts[key][1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mi)
		sts.clear()


## A transform for a box `size` from a to b (thin beams, struts, cables).
static func _beam_xf(a: Vector3, b: Vector3, thick: float) -> Transform3D:
	var d: Vector3 = b - a
	var len_: float = d.length()
	var y: Vector3 = d / maxf(len_, 0.0001)
	var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Transform3D(Basis(x * thick, y * len_, z * thick), (a + b) * 0.5)


# --- Far away on Low ----------------------------------------------------------------------------

## Low: from FROM_M on, a merged wreck of many materials is one plain mesh in each material's mean
## colour (a 12 m ruin is 55 pixels wide there, and cost 25 draws a frame from anywhere in town).
class FarTwin extends MeshInstance3D:
	const WORTH: int = 8       # surfaces; fewer are not worth a second mesh
	const FROM_M: float = 130.0
	const GRIME: float = 0.6
	static var _plain: StandardMaterial3D
	static var _means: Dictionary = {}  # texture -> its mean colour (linear)
	var _near: Array[MeshInstance3D] = []

	static func of(near: Array[MeshInstance3D]) -> FarTwin:
		var twin := FarTwin.new()
		twin.name = NODE_NAME + "Far"
		twin._near = near
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for g: MeshInstance3D in near:
			for s: int in g.mesh.get_surface_count():
				var tint: Color = mean(g.mesh.surface_get_material(s))
				if tint.a < 0.4:
					continue
				var a: Array = MeshData.arrays(g.mesh, s)
				var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
				var order: Variant = a[Mesh.ARRAY_INDEX]
				st.set_color(Color(tint.r, tint.g, tint.b))
				for i: int in (order if order != null else range(points.size())):
					st.set_normal(normals[i])
					st.add_vertex(points[i])
		st.index()
		twin.mesh = st.commit()
		if _plain == null:
			_plain = StandardMaterial3D.new()
			_plain.vertex_color_use_as_albedo = true
			_plain.roughness = 0.85
		twin.material_override = _plain
		twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		twin.visibility_range_begin = FROM_M
		twin.set_meta("no_collide", true)
		return twin

	func _ready() -> void:
		Settings.changed.connect(func() -> void: _fit.call_deferred())  # after LowDetail put its ranges back
		_fit()

	func _fit() -> void:
		visible = Settings.quality == Settings.Quality.LOW
		for g: MeshInstance3D in _near:
			if is_instance_valid(g):
				g.visibility_range_end = FROM_M if visible else 0.0
				g.visibility_range_end_margin = 0.0

	## Linear, as vertex colours are.
	static func mean(m: Material) -> Color:
		var std := m as BaseMaterial3D
		if std:
			var c: Color = std.albedo_color.srgb_to_linear()
			return c * _mean_of(std.albedo_texture) if std.albedo_texture else c
		var own := m as ShaderMaterial
		var paint: Variant = own.get_shader_parameter("paint_color") if own else null
		if paint == null:
			return Color(0.2, 0.19, 0.17)
		# The paint is chipped and carries grime and dust, so it reads darker than its own colour.
		var cover: float = own.get_shader_parameter("paint_coverage")
		var c: Color = _mean_of(own.get_shader_parameter("rust_alb")).lerp((paint as Color).srgb_to_linear(), cover * 0.75)
		return Color(c.r * GRIME, c.g * GRIME, c.b * GRIME)

	## From the texture's smallest picture, which is its mean.
	static func _mean_of(t: Texture2D) -> Color:
		if t == null:
			return Color.WHITE
		if not _means.has(t):
			var out := Color(0.2, 0.17, 0.14)
			var img: Image = t.get_image()
			if img and not img.is_empty():
				if img.is_compressed():
					img.decompress()
				img.resize(1, 1, Image.INTERPOLATE_TRILINEAR if img.has_mipmaps() else Image.INTERPOLATE_LANCZOS)
				out = img.get_pixel(0, 0).srgb_to_linear()
			_means[t] = out
		return _means[t]
