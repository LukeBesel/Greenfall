class_name ShadowProxy
extends RefCounted
## [perf] The same shadow in fewer draws. The sun draws every shadow-casting mesh surface once per
## shadow split (Low 1, Medium 2, High 4), and an imported part has one surface per material: a
## six-material part of Lumi costs six shadow draws per split. apply() turns a mesh's own shadow
## off and gives it a shadows-only child holding the same triangles in as few surfaces as the
## materials allow:
##  - every surface the renderer already draws with its shared default depth shader (opaque, back
##    faces culled, no vertex shader moving it, no alpha test, discard or next pass: Godot's
##    `uses_shared_shadow_material`) is merged into one surface with no material;
##  - any other surface is copied as it is, with its own material, so its shadow (alpha scissor,
##    double-sided, a vertex shader) or its lack of one (alpha blended) stays what it was.
## The child takes the mesh's layers and visibility range and sits at its origin, so it follows
## the mesh's transform and visibility: the shadow is the same triangles in the same place. The
## mesh itself still draws in the colour and depth passes and keeps its GI mode.
## A mesh with one surface, a skin or blend shapes is left alone (nothing to gain, or it deforms).
## Collider fitting skips proxies (PropColliders._see_through). A/B: `--no-shadow-proxy`.

const NAME := "ShadowProxy"
const META := "shadow_proxy"
## Proxy meshes by source mesh and kept materials, held weakly (a proxy mesh lives as long as a
## proxy uses it): the same library part or kit piece shares one proxy mesh.
static var _cache: Dictionary = {}
static var _simple_shaders: Dictionary = {}  # Shader instance id -> bool


## Gives `mi` a shadows-only child with merged surfaces and stops its own shadow. Returns the
## child, or null when nothing changed. `cache`: the mesh is never edited in place (library parts,
## kit pieces), so instances with the same mesh and materials share one proxy mesh.
static func apply(mi: MeshInstance3D, cache: bool = true) -> MeshInstance3D:
	if mi == null or mi.mesh == null or mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		return null
	if DevHooks.has("no-shadow-proxy"):  # A/B for the draw-call numbers
		return null
	if mi.skin != null or (mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).get_blend_shape_count() > 0):
		return null
	if mi.has_meta(META) or mi.get_node_or_null(NAME) != null or mi.material_overlay != null or mi.transparency > 0.0:
		return null
	var n: int = mi.mesh.get_surface_count()
	if n < 2:
		return null
	var mats: Array[Material] = []
	for s: int in n:
		mats.append(mi.get_active_material(s))
	var pm: ArrayMesh = _proxy_for(mi.mesh, mats, cache)
	if pm == null or pm.get_surface_count() >= n:
		return null  # unreadable, or every surface needs its own material: no draw saved
	var p := MeshInstance3D.new()
	p.name = NAME
	p.mesh = pm
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED  # the mesh itself still feeds GI
	p.layers = mi.layers
	p.extra_cull_margin = mi.extra_cull_margin
	p.custom_aabb = mi.custom_aabb
	p.lod_bias = mi.lod_bias
	copy_range(mi, p)
	mi.add_child(p)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta(META, p)
	return p


## The MultiMesh form of apply() for a STATIC MultiMesh (built once, never moved: city facade
## pieces, street props): a shadows-only MultiMeshInstance3D child with the merged mesh and the same
## instance transforms `xfs` (the caller's copy: a MultiMesh can't be read back headless).
static func apply_multimesh(mmi: MultiMeshInstance3D, xfs: Array, cache: bool = true) -> MultiMeshInstance3D:
	if mmi == null or mmi.multimesh == null or mmi.multimesh.mesh == null or mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_ON:
		return null
	if DevHooks.has("no-shadow-proxy") or mmi.has_meta(META) or mmi.get_node_or_null(NAME) != null:
		return null
	if mmi.material_overlay != null or mmi.transparency > 0.0:
		return null
	var mm: MultiMesh = mmi.multimesh
	var mesh: Mesh = mm.mesh
	var n: int = mesh.get_surface_count()
	if n < 2 or mm.transform_format != MultiMesh.TRANSFORM_3D or xfs.size() != mm.instance_count:
		return null
	if mm.visible_instance_count >= 0 and mm.visible_instance_count != mm.instance_count:
		return null
	if mesh is ArrayMesh and (mesh as ArrayMesh).get_blend_shape_count() > 0:
		return null
	var mats: Array[Material] = []
	for s: int in n:
		mats.append(mmi.material_override if mmi.material_override else mesh.surface_get_material(s))
	var pm: ArrayMesh = _proxy_for(mesh, mats, cache)
	if pm == null or pm.get_surface_count() >= n:
		return null
	if pm.get_surface_count() > 1 and (mm.use_colors or mm.use_custom_data):
		return null  # a kept surface's shader might read the per-instance data: leave it as it is
	var mm2 := MultiMesh.new()
	mm2.transform_format = MultiMesh.TRANSFORM_3D
	mm2.mesh = pm
	mm2.instance_count = xfs.size()
	for i: int in xfs.size():
		mm2.set_instance_transform(i, xfs[i])
	var p := MultiMeshInstance3D.new()
	p.name = NAME
	p.multimesh = mm2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	p.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	p.layers = mmi.layers
	p.extra_cull_margin = mmi.extra_cull_margin
	p.custom_aabb = mmi.custom_aabb
	p.lod_bias = mmi.lod_bias
	copy_range(mmi, p)
	mmi.add_child(p)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.set_meta(META, p)
	return p


static func _proxy_for(mesh: Mesh, mats: Array[Material], cache: bool) -> ArrayMesh:
	# Merged surfaces carry no material: only a kept surface's material makes two proxies differ
	# (so a rebuilt model with fresh materials reuses its parts' proxy meshes).
	var key: String = "%d" % mesh.get_instance_id()
	for m: Material in mats:
		key += "|s" if simple(m) else "|%d" % (m.get_instance_id() if m else 0)
	if cache and _cache.has(key):
		var held: ArrayMesh = (_cache[key] as WeakRef).get_ref()
		if held:
			return held
	var pm: ArrayMesh = proxy_mesh(mesh, mats)
	if pm and cache:
		if _cache.size() > 2048:  # drop the entries whose proxy meshes are gone
			for k: String in _cache.keys():
				if (_cache[k] as WeakRef).get_ref() == null:
					_cache.erase(k)
		_cache[key] = weakref(pm)
	return pm


## apply() on every mesh under `root` (and root itself). Returns how many proxies were made.
static func apply_tree(root: Node, cache: bool = true) -> int:
	var made: int = 0
	var list: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		list.push_front(root)
	for n: Node in list:
		if n.name == NAME:
			continue
		if apply(n as MeshInstance3D, cache) != null:
			made += 1
	return made


## Puts back the mesh's own shadow and frees its proxy (before a mesh is swapped or re-merged).
static func remove(mi: GeometryInstance3D) -> void:
	if mi == null or not mi.has_meta(META):
		return
	var p: Variant = mi.get_meta(META)
	mi.remove_meta(META)
	if p is GeometryInstance3D and is_instance_valid(p):
		(p as Node).get_parent().remove_child(p)
		(p as Node).queue_free()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## The proxy of a mesh drawn with `mats` (one per surface): merged simple surfaces first (no
## material), then the others with their materials. Null when a surface can't be read.
static func proxy_mesh(mesh: Mesh, mats: Array[Material]) -> ArrayMesh:
	var shadow_src: Mesh = (mesh as ArrayMesh).shadow_mesh if mesh is ArrayMesh else null
	if shadow_src and shadow_src.get_surface_count() != mesh.get_surface_count():
		shadow_src = null
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	var keep: Array[int] = []
	for s: int in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES or not simple(mats[s] if s < mats.size() else null):
			keep.append(s)
			continue
		# The renderer draws a shared-material surface's shadow from the mesh's shadow mesh
		# (positions welded by the importer) when it has one: same positions, fewer vertices.
		var arr: Array = (shadow_src if shadow_src else mesh).surface_get_arrays(s)
		if arr.size() <= Mesh.ARRAY_INDEX or arr[Mesh.ARRAY_VERTEX] == null:
			return null
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var base: int = verts.size()
		verts.append_array(pv)
		if arr[Mesh.ARRAY_INDEX] == null:
			for i: int in pv.size():
				idx.append(base + i)
		else:
			for i: int in (arr[Mesh.ARRAY_INDEX] as PackedInt32Array):
				idx.append(base + i)
	var out := ArrayMesh.new()
	if not verts.is_empty():
		var a: Array = []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = verts
		a[Mesh.ARRAY_INDEX] = idx
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	for s: int in keep:
		var arr2: Array = mesh.surface_get_arrays(s)
		if arr2.size() <= Mesh.ARRAY_INDEX or arr2[Mesh.ARRAY_VERTEX] == null:
			return null
		out.add_surface_from_arrays(mesh.surface_get_primitive_type(s), arr2)
		out.surface_set_material(out.get_surface_count() - 1, mats[s] if s < mats.size() else null)
	return out


## True when the renderer draws this material's shadow with its shared default depth shader:
## opaque (not in the alpha pass), back faces culled, nothing written to VERTEX / POSITION / the
## matrices, no discard, alpha test, point size, world-space vertices, stencil or next pass.
## Anything unknown is not simple (its surface keeps its own material in the proxy).
static func simple(mat: Material) -> bool:
	if mat == null:
		return true
	if mat.next_pass != null:
		return false
	if mat is BaseMaterial3D:
		var b: BaseMaterial3D = mat
		if b.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or b.cull_mode != BaseMaterial3D.CULL_BACK:
			return false
		if b.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED or b.no_depth_test:
			return false
		if b.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED or b.grow or b.use_point_size or b.use_particle_trails:
			return false
		if b.distance_fade_mode != BaseMaterial3D.DISTANCE_FADE_DISABLED or b.proximity_fade_enabled or b.refraction_enabled:
			return false
		if b.uv1_world_triplanar or b.uv2_world_triplanar or b.fixed_size or b.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			return false
		for prop: String in ["use_z_clip_scale", "use_fov_override"]:
			if bool(b.get(prop)):
				return false
		if int(b.get("stencil_mode")) != 0:
			return false
		return true
	if mat is ShaderMaterial:
		var sh: Shader = (mat as ShaderMaterial).shader
		if sh == null:
			return false
		var id: int = sh.get_instance_id()
		if not _simple_shaders.has(id):
			_simple_shaders[id] = simple_code(sh.code)
		return _simple_shaders[id]
	return false


static var _re_write: RegEx
static var _re_comment: RegEx


## A spatial shader's code read the way Godot sets its usage flags (see `simple`).
static func simple_code(code: String) -> bool:
	if _re_comment == null:
		_re_comment = RegEx.create_from_string("(?s)/\\*.*?\\*/|//[^\\n]*")
		# VERTEX / POSITION / matrices written (=, +=, ...; swizzles too) or passed to a function.
		_re_write = RegEx.create_from_string("\\b(VERTEX|POSITION|MODELVIEW_MATRIX|PROJECTION_MATRIX|MODEL_MATRIX|POINT_SIZE)\\b(\\.[xyzw]+|\\[[^\\]]*\\])*\\s*([-+*/]?=(?!=)|\\+\\+|--)|[(,]\\s*(VERTEX|POSITION)\\s*[,)]")
	var c: String = _re_comment.sub(code, "", true)
	if not c.contains("shader_type spatial") or c.contains("#include"):
		return false
	for word: String in ["ALPHA", "discard", "POSITION", "POINT_SIZE", "Z_CLIP_SCALE", "hint_screen_texture", "hint_depth_texture", "hint_normal_roughness_texture", "stencil_mode"]:
		if c.contains(word):
			return false
	for mode: String in ["cull_disabled", "cull_front", "depth_draw_never", "depth_test_disabled", "depth_prepass_alpha", "alpha_to_coverage", "world_vertex_coords", "skip_vertex_transform", "wireframe", "particle_trails", "blend_add", "blend_sub", "blend_mul", "blend_premul_alpha"]:
		if c.contains(mode):
			return false
	return _re_write.search(c) == null


## The same visibility range on `to` as on `from` (the proxy hides with its mesh).
static func copy_range(from: GeometryInstance3D, to: GeometryInstance3D) -> void:
	to.visibility_range_begin = from.visibility_range_begin
	to.visibility_range_begin_margin = from.visibility_range_begin_margin
	to.visibility_range_end = from.visibility_range_end
	to.visibility_range_end_margin = from.visibility_range_end_margin
	to.visibility_range_fade_mode = from.visibility_range_fade_mode
