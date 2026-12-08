class_name TexCensus
extends RefCounted
## [mem] Texture and memory census of the running game, for memory work without a GPU profiler.
## DevHooks `--tex-census[=S]` prints it S seconds after start (rendered runs give real VRAM numbers;
## headless lists the same textures with 0 MB from the renderer). Every texture reachable from the
## scene tree (materials of meshes, MultiMeshes, particles, decals, sprites, the sky, UI nodes) once,
## with its size, format, mipmaps and an estimated GPU size, biggest first, then the renderer's own
## totals and the process memory. `TEX_CENSUS_ALL=1` lists every texture (default: the top 60).

const FORMAT_NAMES: Array[String] = ["L8", "LA8", "R8", "RG8", "RGB8", "RGBA8", "RGBA4444", "RGB565", "RF", "RGF",
	"RGBF", "RGBAF", "RH", "RGH", "RGBH", "RGBAH", "RGBE9995", "DXT1", "DXT3", "DXT5", "RGTC_R", "RGTC_RG",
	"BPTC_RGBA", "BPTC_RGBF", "BPTC_RGBFU", "ETC", "ETC2_R11", "ETC2_R11S", "ETC2_RG11", "ETC2_RG11S", "ETC2_RGB8",
	"ETC2_RGBA8", "ETC2_RGB8A1", "ETC2_RA_AS_RG", "DXT5_RA_AS_RG", "ASTC_4x4", "ASTC_4x4_HDR", "ASTC_8x8", "ASTC_8x8_HDR"]


static func print_census(root: Node) -> void:
	var t0: int = Time.get_ticks_msec()
	var texs: Dictionary = {}  # rid id -> [Texture, users]
	var seen_mats: Dictionary = {}
	for n: Node in root.find_children("*", "", true, false):
		_node(n, texs, seen_mats)
	# Textures only scripts hold (model caches, the preloaded model files): loaded, so on the GPU,
	# but not drawn by any node now. Listed as "held:<dir>".
	var in_tree: Dictionary = texs.duplicate()
	var tree_seen: Dictionary = seen_mats.duplicate()
	for d: Dictionary in [AssetLib._meshes, AssetLib._lite, AssetLib._parts, AssetLib._lite_by_rid]:
		for m: Variant in d.values():
			if m is Mesh:
				_mesh(m, texs, seen_mats)
	for r: Resource in OrbitPreload._held:
		if r is PackedScene:
			var st: SceneState = (r as PackedScene).get_state()
			for i: int in st.get_node_count():
				for pi: int in st.get_node_property_count(i):
					var v: Variant = st.get_node_property_value(i, pi)
					if v is Mesh:
						_mesh(v, texs, seen_mats)
					elif v is Material:
						_mat(v, texs, seen_mats)
		elif r is Texture:
			_tex(r, texs)
	var rows: Array = []
	var total: float = 0.0
	var by_kind: Dictionary = {}
	for k: Variant in texs:
		var t: Texture = texs[k][0]
		var info: Dictionary = _info(t)
		info["users"] = texs[k][1]
		if not in_tree.has(k):
			info["dir"] = "held:" + str(info["dir"])
		rows.append(info)
		total += float(info["bytes"])
		var kind: String = "%s %s%s" % [info["dir"], info["fmt"], "" if info["mips"] else " nomips"]
		var e: Array = by_kind.get(kind, [0, 0.0])
		by_kind[kind] = [int(e[0]) + 1, float(e[1]) + float(info["bytes"])]
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["bytes"]) > float(b["bytes"]))
	var lim: int = rows.size() if OS.get_environment("TEX_CENSUS_ALL") != "" else mini(rows.size(), 60)
	for i: int in lim:
		var r: Dictionary = rows[i]
		print("[texcensus] %7.2f MB %4dx%-4d %-10s mips=%s users=%d %s%s" % [float(r["bytes"]) / 1048576.0, int(r["w"]), int(r["h"]),
			r["fmt"], "y" if r["mips"] else "n", int(r["users"]), "held " if str(r["dir"]).begins_with("held:") else "", r["name"]])
	var kinds: Array = by_kind.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return float(by_kind[a][1]) > float(by_kind[b][1]))
	for kd: String in kinds:
		print("[texcensus-kind] %8.1f MB n=%-4d %s" % [float(by_kind[kd][1]) / 1048576.0, int(by_kind[kd][0]), kd])
	if OS.get_environment("TEX_CENSUS_MESH") != "":
		_mesh_census(root, seen_mats, tree_seen)
	var rs := RenderingServer
	print("[texcensus] total textures=%d est=%.1f MB | renderer tex_mem=%.1f MB buffer_mem=%.1f MB video_mem=%.1f MB | static=%.1f MB (max %.1f) | objects=%d resources=%d nodes=%d | rss=%s | %d ms" % [
		rows.size(), total / 1048576.0,
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0,
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576.0,
		rs.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0,
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		Performance.get_monitor(Performance.MEMORY_STATIC_MAX) / 1048576.0,
		int(Performance.get_monitor(Performance.OBJECT_COUNT)), int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), _rss(), Time.get_ticks_msec() - t0])


## `TEX_CENSUS_MESH=1`: GPU bytes of every mesh (vertex, attribute, index and LOD index data, read
## back from the renderer: slow) reachable from the tree or only from the caches ("held"), and of
## the MultiMesh instance buffers.
static func _mesh_census(root: Node, seen: Dictionary, tree_seen: Dictionary) -> void:
	var rows: Array = []
	var sums: Dictionary = {"tree": 0, "held": 0}
	for m: Variant in seen.keys():
		if not (m is Mesh):
			continue
		var b: int = 0
		var tris: int = 0
		for si: int in (m as Mesh).get_surface_count():
			var d: Dictionary = RenderingServer.mesh_get_surface((m as Mesh).get_rid(), si)
			for k: String in ["vertex_data", "attribute_data", "skin_data", "index_data"]:
				b += (d.get(k, PackedByteArray()) as PackedByteArray).size()
			for lod: Dictionary in d.get("lods", []):
				b += (lod.get("index_data", PackedByteArray()) as PackedByteArray).size()
			@warning_ignore("integer_division")
			tris += int(d.get("index_count", d.get("vertex_count", 0))) / 3
		var where: String = "tree" if tree_seen.has(m) else "held"
		sums[where] = int(sums[where]) + b
		var nm: String = (m as Mesh).resource_path if (m as Mesh).resource_path != "" else "<%s %s>" % [(m as Mesh).get_class(), (m as Mesh).resource_name]
		rows.append([b, where, tris, nm])
	rows.sort_custom(func(a: Array, c: Array) -> bool: return int(a[0]) > int(c[0]))
	for i: int in mini(rows.size(), 40):
		print("[meshcensus] %7.2f MB %-4s tris=%-7d %s" % [int(rows[i][0]) / 1048576.0, rows[i][1], int(rows[i][2]), rows[i][3]])
	var mm_bytes: int = 0
	var mm_n: int = 0
	for n: Node in root.find_children("*", "MultiMeshInstance3D", true, false):
		var mm: MultiMesh = (n as MultiMeshInstance3D).multimesh
		if mm:
			var floats: int = (12 if mm.transform_format == MultiMesh.TRANSFORM_3D else 8) + (4 if mm.use_colors else 0) + (4 if mm.use_custom_data else 0)
			mm_bytes += mm.instance_count * floats * 4
			mm_n += 1
	print("[meshcensus] meshes=%d tree=%.1f MB held-only=%.1f MB | multimesh buffers=%d %.1f MB" % [rows.size(),
		int(sums["tree"]) / 1048576.0, int(sums["held"]) / 1048576.0, mm_n, mm_bytes / 1048576.0])
	# Collision shapes: triangle soups and height maps (their data, before the physics engine's own copy).
	var shapes: Dictionary = {}
	var by_kind: Dictionary = {}
	for n: Node in root.find_children("*", "CollisionShape3D", true, false):
		var sh: Shape3D = (n as CollisionShape3D).shape
		if sh == null or shapes.has(sh):
			continue
		shapes[sh] = true
		var b: int = 0
		if sh is ConcavePolygonShape3D:
			b = (sh as ConcavePolygonShape3D).get_faces().size() * 12
		elif sh is HeightMapShape3D:
			b = (sh as HeightMapShape3D).map_data.size() * 4
		elif sh is ConvexPolygonShape3D:
			b = (sh as ConvexPolygonShape3D).points.size() * 12
		var e: Array = by_kind.get(sh.get_class(), [0, 0])
		by_kind[sh.get_class()] = [int(e[0]) + 1, int(e[1]) + b]
	for k: String in by_kind:
		print("[meshcensus] shapes %s n=%d data=%.1f MB" % [k, int(by_kind[k][0]), int(by_kind[k][1]) / 1048576.0])


static func _rss() -> String:
	var f := FileAccess.open("/proc/self/status", FileAccess.READ)  # Linux only; "?" elsewhere
	if f == null:
		return "?"
	var out: PackedStringArray = []
	while not f.eof_reached():
		var line: String = f.get_line()
		if line.begins_with("VmRSS:") or line.begins_with("VmHWM:"):
			out.append(" ".join(line.replace("\t", " ").split(" ", false)))
	return ", ".join(out) if not out.is_empty() else "?"


static func _node(n: Node, texs: Dictionary, seen: Dictionary) -> void:
	if n is GeometryInstance3D:
		var g := n as GeometryInstance3D
		_mat(g.material_override, texs, seen)
		_mat(g.material_overlay, texs, seen)
		if g is MeshInstance3D:
			var mi := g as MeshInstance3D
			for s: int in mi.get_surface_override_material_count():
				_mat(mi.get_surface_override_material(s), texs, seen)
			_mesh(mi.mesh, texs, seen)
		elif g is MultiMeshInstance3D:
			var mm: MultiMesh = (g as MultiMeshInstance3D).multimesh
			if mm:
				_mesh(mm.mesh, texs, seen)
		elif g is GPUParticles3D:
			var p := g as GPUParticles3D
			_mat(p.process_material, texs, seen)
			for i: int in p.draw_passes:
				_mesh(p.get_draw_pass_mesh(i), texs, seen)
		elif g is CPUParticles3D:
			_mesh((g as CPUParticles3D).mesh, texs, seen)
		elif g is SpriteBase3D:
			if g is Sprite3D:
				_tex((g as Sprite3D).texture, texs)
	elif n is Decal:
		for k: int in Decal.TEXTURE_MAX:
			_tex((n as Decal).get_texture(k), texs)
	elif n is WorldEnvironment:
		_env((n as WorldEnvironment).environment, texs, seen)
	elif n is Camera3D:
		_env((n as Camera3D).environment, texs, seen)
	elif n is CanvasItem:
		_mat((n as CanvasItem).material, texs, seen)
		for prop: String in ["texture", "texture_normal", "texture_pressed", "texture_hover", "texture_disabled", "texture_focused", "icon"]:
			if prop in n:
				var v: Variant = n.get(prop)
				if v is Texture:
					_tex(v, texs)


static func _env(e: Environment, texs: Dictionary, seen: Dictionary) -> void:
	if e and e.sky:
		_mat(e.sky.sky_material, texs, seen)


static func _mesh(m: Mesh, texs: Dictionary, seen: Dictionary) -> void:
	if m == null or seen.has(m):
		return
	seen[m] = true
	for s: int in m.get_surface_count():
		_mat(m.surface_get_material(s), texs, seen)


static func _mat(m: Material, texs: Dictionary, seen: Dictionary) -> void:
	if m == null or seen.has(m):
		return
	seen[m] = true
	if m is BaseMaterial3D:
		for k: int in BaseMaterial3D.TEXTURE_MAX:
			_tex((m as BaseMaterial3D).get_texture(k), texs)
	elif m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		if sh:
			for u: Dictionary in sh.get_shader_uniform_list(true):
				var v: Variant = (m as ShaderMaterial).get_shader_parameter(u["name"])
				if v is Texture:
					_tex(v, texs)
	elif m is ParticleProcessMaterial:
		for k: int in ParticleProcessMaterial.PARAM_MAX:
			_tex((m as ParticleProcessMaterial).get_param_texture(k), texs)
	_mat(m.next_pass, texs, seen)


static func _tex(t: Texture, texs: Dictionary) -> void:
	if t == null:
		return
	var k: int = t.get_rid().get_id()
	if texs.has(k):
		texs[k][1] += 1
	else:
		texs[k] = [t, 1]


static func _info(t: Texture) -> Dictionary:
	var w: int = 0
	var h: int = 0
	var fmt: int = -1
	var mips: bool = false
	var layers: int = 1
	if t is Texture2D:
		w = (t as Texture2D).get_width()
		h = (t as Texture2D).get_height()
	elif t is Texture3D:
		w = (t as Texture3D).get_width()
		h = (t as Texture3D).get_height()
		layers = (t as Texture3D).get_depth()
	if t is ImageTexture:
		fmt = (t as ImageTexture).get_format()
		var im: Image = (t as ImageTexture).get_image()
		mips = im != null and im.has_mipmaps()
	elif t is CompressedTexture2D and t.resource_path != "":
		var hd: Array = _ctex_header(t.resource_path)
		if not hd.is_empty():
			fmt = hd[0]
			mips = hd[1]
	var bytes: float = 0.0
	if fmt >= 0:
		bytes = _data_size(w, h, fmt, mips) * layers
	else:
		bytes = float(w * h * 4) * layers
	var name: String = t.resource_path if t.resource_path != "" else "<%s %s>" % [t.get_class(), t.resource_name]
	var dir: String = name.get_base_dir().trim_prefix("res://")
	if name.begins_with("<"):
		dir = "runtime"
	elif dir.begins_with("art/vendor/polyhaven/models"):
		dir = "vendor models"
	elif dir.begins_with("art/vendor/polyhaven/textures"):
		dir = "vendor textures"
	return {"name": name, "w": w, "h": h, "fmt": FORMAT_NAMES[fmt] if fmt >= 0 and fmt < FORMAT_NAMES.size() else "?", "mips": mips,
		"bytes": bytes, "dir": dir}


## Bytes on the GPU: RGB8 counts as RGBA8 (Vulkan and Metal store it so), block formats by 4x4 blocks.
static func _data_size(w: int, h: int, fmt: int, mips: bool) -> float:
	# bits per pixel, by Image.Format (L8 .. ASTC_8x8_HDR)
	var bpp: Array[int] = [8, 16, 8, 16, 32, 32, 16, 16, 32, 64, 96, 128, 16, 32, 48, 64, 32, 4, 8, 8, 4, 8, 8, 8, 8,
		4, 4, 4, 8, 8, 4, 8, 4, 8, 8, 8, 8, 2, 2]
	var bits: int = bpp[fmt] if fmt < bpp.size() else 32
	var block: bool = fmt >= Image.FORMAT_DXT1 and fmt != Image.FORMAT_RGBE9995 and fmt <= Image.FORMAT_ASTC_8x8_HDR
	var total: float = 0.0
	while true:
		var bw: int = maxi(w, 4) if block else w
		var bh: int = maxi(h, 4) if block else h
		total += float(bw * bh) * bits / 8.0
		if not mips or (w <= 1 and h <= 1):
			break
		w = maxi(1, w >> 1)
		h = maxi(1, h >> 1)
	return total


## [format, has mipmaps] of an imported texture, from the header of the file desktop GPUs load
## (the .s3tc.ctex variant when there is one; Godot's 'GST2' layout), or [] if unreadable.
static func _ctex_header(src: String) -> Array:
	var imp := FileAccess.open(src + ".import", FileAccess.READ)
	if imp == null:
		return []
	var path: String = ""
	for line: String in imp.get_as_text().split("\n"):
		if line.begins_with("path.s3tc=") or (path == "" and line.begins_with("path=")):
			path = line.get_slice("=", 1).trim_prefix("\"").trim_suffix("\"")
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 52 or f.get_buffer(4).get_string_from_ascii() != "GST2":
		return []
	f.seek(44)
	var mip_count: int = f.get_32()
	var fmt: int = f.get_32()
	return [fmt, mip_count > 0]
