class_name ShaderWatch
extends Node
## [stutter] Shaders first seen in play (`--shader-watch`, any run; headless works). On Metal / Vulkan
## a shader the loading screen's warm-up never drew compiles in the frame it first shows (a hitch),
## and a canvas (2D) shader always compiles on its first draw. This watch notes every shader key in
## the tree once the loader is done (what the warm-up drew) and then prints each new one as it
## appears, with the node that brought it:
##     [shaderw] t=455.4 new bm:StandardMaterial3D,no_depth_test=true,shading_mode=0,transparency=1 on /root/Vfx/VfxRoot/HeavyMark/@MeshInstance3D@10042
## Keys: a ShaderMaterial's shader (file path, or the code's hash for a shader made in code); a
## BaseMaterial3D's generating features (every bool / enum / texture-set property: what picks its
## generated shader); a Label3D / Sprite3D's 2D material flags; a canvas item's material.
## `--shader-watch-record[=PATH]` also writes every key seen in the run (and the earlier recorded
## ones) to data/shader_warm.json (or PATH), which ShaderWarmup draws behind the loading screen. At
## exit it prints the per-node material copies (same key, separate Material objects) as
## `[shaderw] copies` lines, and as `[shaderw] identical` lines the copies that match another in
## every parameter and texture (one shared material would do: fewer uniform sets, better batching).
## On a real GPU (Forward+ / Mobile) it also prints Godot's pipeline compile counters whenever one
## goes up in play: `draw` compiles stall the frame they happen in (the number to keep at 0),
## `canvas` ones are 2D first draws, `surface` / `mesh` ones run in the background as things
## appear, `specialization` ones are background optimised variants. Headless they stay 0.

const RECORD_PATH := "res://data/shader_warm.json"
const SCAN_EVERY_S: float = 2.0
const LOG_CAP: int = 200

static var _props_cache: Dictionary = {}  # class name -> Array[[name, kind]]

var _seen: Dictionary = {}  # key -> true
var _descs: Dictionary = {}  # key -> descriptor (for the record)
var _new: Array = []  # [t, key, where]
var _ready_t: float = -1.0
var _t: float = 0.0
var _scan_t: float = 0.0
var _logged: int = 0
var _queued: Array[Node] = []
var _pipe: PackedInt64Array = [0, 0, 0, 0, 0]
const PIPE_MONITORS: Array[int] = [Performance.PIPELINE_COMPILATIONS_DRAW, Performance.PIPELINE_COMPILATIONS_CANVAS,
	Performance.PIPELINE_COMPILATIONS_SURFACE, Performance.PIPELINE_COMPILATIONS_MESH, Performance.PIPELINE_COMPILATIONS_SPECIALIZATION]
const PIPE_NAMES: Array[String] = ["draw", "canvas", "surface", "mesh", "specialization"]
var _pipe_play: PackedInt64Array = [0, 0, 0, 0, 0]


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(func(n: Node) -> void:
		if _ready_t >= 0.0 and (n is GeometryInstance3D or n is CanvasItem):
			_queued.append(n))


func _loader_busy() -> bool:
	var ld: Node = get_tree().root.get_node_or_null("Loader")
	return ld != null and ld.get("active") == true


func _process(delta: float) -> void:
	_t += delta
	if _loader_busy():  # a scene load: its own warm-up draws what it brings
		_ready_t = -1.0
		_queued.clear()
		return
	if _ready_t < 0.0:
		for k: String in ShaderWarmup.warmed:  # what the warm-up drew counts as seen
			_seen[k] = true
		# Keys in the tree now that the warm-up did not draw (made during its frames or the fade)
		# count as new: they draw right after the cover lifts.
		var warm_ran: bool = not ShaderWarmup.warmed.is_empty()
		for n: Node in get_tree().root.find_children("*", "", true, false):
			_note(n, not warm_ran)
		_read_pipes(false)
		_ready_t = _t
		print("[shaderw] t=%.1f %d shader keys seen once the loader is done (%d drawn by its warm-up)" % [_t, _seen.size(), ShaderWarmup.warmed.size()])
		return
	_read_pipes(true)
	# Nodes added since the last frame: their materials are set by now.
	var q: Array[Node] = _queued
	_queued = []
	for n: Node in q:
		if is_instance_valid(n) and n.is_inside_tree():
			_note(n, false)
	_scan_t += delta
	if _scan_t >= SCAN_EVERY_S:  # material swaps on nodes already in the tree
		_scan_t = 0.0
		for n: Node in get_tree().root.find_children("*", "", true, false):
			if n is GeometryInstance3D or n is CanvasItem:
				_note(n, false)


func _exit_tree() -> void:
	report()


var _reported: bool = false


func _read_pipes(in_play: bool) -> void:
	var up: PackedStringArray = []
	for i: int in PIPE_MONITORS.size():
		var v: int = int(Performance.get_monitor(PIPE_MONITORS[i]))
		if in_play and v > _pipe[i]:
			up.append("%s +%d" % [PIPE_NAMES[i], v - _pipe[i]])
			_pipe_play[i] += v - _pipe[i]
		_pipe[i] = v
	if not up.is_empty() and _logged < LOG_CAP:
		_logged += 1
		print("[shaderw] t=%.1f pipeline compiles in play: %s" % [_t, ", ".join(up)])


## The summary (DevHooks calls it before --quit-after; otherwise it prints as the watch leaves).
func report() -> void:
	if _reported:
		return
	_reported = true
	print("[shaderw] summary: %d keys at the start, %d new in play; pipeline compiles in play: draw %d, canvas %d, surface %d, mesh %d, specialization %d" % [
		_seen.size() - _new.size(), _new.size(), _pipe_play[0], _pipe_play[1], _pipe_play[2], _pipe_play[3], _pipe_play[4]])
	var by: Dictionary = {}
	for e: Array in _new:
		var w: String = _owner_hint(str(e[2]))
		by[w] = int(by.get(w, 0)) + 1
	for w: String in by:
		print("[shaderw]   %3d new under %s" % [by[w], w])
	if get_tree() and get_tree().current_scene:
		_print_copies()
	if DevHooks.has("shader-watch-record"):
		_record()


func _note(n: Node, at_start: bool) -> void:
	for e: Array in keys_of(n):
		var k: String = e[0]
		if not _descs.has(k):  # the record holds every key seen, at the start too (a night start, a late save)
			_descs[k] = e[1]
		if _seen.has(k):
			continue
		_seen[k] = true
		if at_start:
			continue
		_new.append([_t, k, str(n.get_path())])
		if _logged < LOG_CAP:
			_logged += 1
			print("[shaderw] t=%.1f new %s on %s" % [_t, k.left(160), str(n.get_path()).right(110)])


static func _owner_hint(path: String) -> String:
	var parts: PackedStringArray = path.split("/", false)
	var keep: PackedStringArray = []
	for p: String in parts:
		if p.begins_with("@") or p.is_valid_int():
			break
		keep.append(p)
		if keep.size() >= 4:
			break
	return "/".join(keep)


## [[key, descriptor], ...] for every shader a node draws with.
static func keys_of(n: Node) -> Array:
	var out: Array = []
	if n is GeometryInstance3D:
		for m: Material in ShaderWarmup._materials_of(n as GeometryInstance3D):
			var mm: Material = m
			var depth: int = 0
			while mm != null and depth < 4:
				var e: Array = material_entry(mm)
				if not e.is_empty():
					out.append(e)
				mm = mm.next_pass
				depth += 1
		if n is Label3D or n is SpriteBase3D:
			if (n as GeometryInstance3D).material_override == null:
				out.append(flat3d_entry(n as GeometryInstance3D))
	elif n is CanvasItem:
		var cm: Material = (n as CanvasItem).material
		if cm != null:
			var e2: Array = material_entry(cm)
			if not e2.is_empty():
				out.append(e2)
	return out


## [key, descriptor] for one material ([] for a material with no shader of its own).
static func material_entry(m: Material) -> Array:
	if m is ShaderMaterial:
		var sh: Shader = (m as ShaderMaterial).shader
		if sh == null:
			return []
		var src: String = sh.resource_path if sh.resource_path != "" and not sh.resource_path.contains("::") else ""
		var k: String = "sh:" + (src if src != "" else "code#%x" % sh.code.hash())
		var d: Dictionary = {"type": "shader", "mode": sh.get_mode()}
		if src != "":
			d["path"] = src
		else:
			d["code"] = sh.code
		return [k, d]
	if m is BaseMaterial3D:
		var props: Dictionary = feature_props(m)
		var parts: PackedStringArray = [m.get_class()]
		var names: Array = props.keys()
		names.sort()
		for p: String in names:
			parts.append("%s=%s" % [p, str(props[p])])
		return ["bm:" + ",".join(parts), {"type": "base", "class": m.get_class(), "props": props}]
	if m is CanvasItemMaterial:
		var c: CanvasItemMaterial = m
		var p2: Dictionary = {"blend_mode": c.blend_mode, "light_mode": c.light_mode, "particles_animation": c.particles_animation}
		return ["ci:%d,%d,%s" % [c.blend_mode, c.light_mode, c.particles_animation], {"type": "canvas_item", "props": p2}]
	return []


## The properties of a BaseMaterial3D that pick its generated shader, as they differ from a new
## material of the same class: every bool and enum, and which texture slots are set. (Floats,
## colours and the texture images are uniforms: they never make a new shader.)
static func feature_props(m: Material) -> Dictionary:
	var cls: String = m.get_class()
	if not _props_cache.has(cls):
		var lst: Array = []
		var fresh: Object = ClassDB.instantiate(cls)
		for p: Dictionary in m.get_property_list():
			if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE):
				continue
			var nm: String = p["name"]
			if nm.begins_with("resource_") or nm == "render_priority" or nm == "next_pass" or nm == "script":
				continue
			match int(p["type"]):
				TYPE_BOOL, TYPE_INT:
					lst.append([nm, 0, fresh.get(nm)])
				TYPE_OBJECT:
					if str(p["hint_string"]).contains("Texture"):
						lst.append([nm, 1, null])
		_props_cache[cls] = lst
	var out: Dictionary = {}
	for e: Array in _props_cache[cls]:
		var v: Variant = m.get(e[0])
		if int(e[1]) == 1:
			if v != null:
				out[e[0]] = "tex"
		elif v != e[2]:
			out[e[0]] = v
	return out


## Label3D / Sprite3D: the engine's shared 2D-in-3D material, picked by these flags.
static func flat3d_entry(g: GeometryInstance3D) -> Array:
	var p: Dictionary = {}
	for nm: String in ["billboard", "shaded", "double_sided", "no_depth_test", "fixed_size", "alpha_cut", "texture_filter", "transparent", "alpha_antialiasing_mode"]:
		if nm in g:
			p[nm] = g.get(nm)
	var cls: String = "Label3D" if g is Label3D else "Sprite3D"
	var names: Array = p.keys()
	names.sort()
	var parts: PackedStringArray = [cls]
	for nm: String in names:
		parts.append("%s=%s" % [nm, str(p[nm])])
	return ["2d3d:" + ",".join(parts), {"type": "flat3d", "class": cls, "props": p}]


## Material objects that share one key: separate copies made per node (each its own uniform set
## and parameter upload; the same shader, so no extra compile). `identical` lines: objects whose
## every parameter and texture is the same as another's (one shared material would do).
func _print_copies() -> void:
	var by_key: Dictionary = {}  # key -> {material id -> a node path}
	var by_content: Dictionary = {}  # content -> {material id -> a node path}
	for n: Node in get_tree().root.find_children("*", "GeometryInstance3D", true, false):
		for m: Material in ShaderWarmup._materials_of(n as GeometryInstance3D):
			var e: Array = material_entry(m)
			if e.is_empty():
				continue
			var k: String = e[0]
			if not by_key.has(k):
				by_key[k] = {}
			var d: Dictionary = by_key[k]
			if not d.has(m.get_instance_id()):
				d[m.get_instance_id()] = _owner_hint(str(n.get_path()))
				var ck: String = k + "|" + _content(m)
				if not by_content.has(ck):
					by_content[ck] = {}
				(by_content[ck] as Dictionary)[m.get_instance_id()] = d[m.get_instance_id()]
	var dup_rows: Array = []
	var dup_total: int = 0
	for ck2: String in by_content:
		var dd: Dictionary = by_content[ck2]
		if dd.size() >= 2:
			dup_total += dd.size() - 1
			var w2: Dictionary = {}
			for id2: int in dd:
				w2[dd[id2]] = int(w2.get(dd[id2], 0)) + 1
			dup_rows.append([dd.size(), ck2.get_slice("|", 0), w2])
	dup_rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	print("[shaderw] identical: %d material objects could be shared (same shader, parameters and textures as another)" % dup_total)
	for r2: Array in dup_rows.slice(0, 25):
		var ww: Dictionary = r2[2]
		var wk: Array = ww.keys()
		wk.sort_custom(func(a: String, b: String) -> bool: return int(ww[a]) > int(ww[b]))
		var tops: PackedStringArray = []
		for s2: String in wk.slice(0, 4):
			tops.append("%s x%d" % [s2, ww[s2]])
		print("[shaderw] identical %4d of %s: %s" % [r2[0], str(r2[1]).left(90), ", ".join(tops)])
	var rows: Array = []
	for k: String in by_key:
		var d2: Dictionary = by_key[k]
		if d2.size() >= 8:
			var where: Dictionary = {}
			for id: int in d2:
				where[d2[id]] = int(where.get(d2[id], 0)) + 1
			rows.append([d2.size(), k, where])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return int(a[0]) > int(b[0]))
	var total: int = 0
	for k2: String in by_key:
		total += (by_key[k2] as Dictionary).size()
	print("[shaderw] copies: %d material objects on %d shader keys in the tree" % [total, by_key.size()])
	for r: Array in rows.slice(0, 25):
		var w: Dictionary = r[2]
		var ws: Array = w.keys()
		ws.sort_custom(func(a: String, b: String) -> bool: return int(w[a]) > int(w[b]))
		var top: PackedStringArray = []
		for s: String in ws.slice(0, 4):
			top.append("%s x%d" % [s, w[s]])
		print("[shaderw] copies %4d of %s: %s" % [r[0], str(r[1]).left(90), ", ".join(top)])


## Every parameter of a material (textures by object), to find identical copies.
static func _content(m: Material) -> String:
	var parts: PackedStringArray = []
	if m is ShaderMaterial:
		var sm: ShaderMaterial = m
		if sm.shader:
			for u: Dictionary in sm.shader.get_shader_uniform_list():
				var v: Variant = sm.get_shader_parameter(u["name"])
				parts.append(str(v.get_instance_id()) if v is Object else str(v))
	else:
		for p: Dictionary in m.get_property_list():
			if not (int(p["usage"]) & PROPERTY_USAGE_STORAGE) or str(p["name"]).begins_with("resource_"):
				continue
			var v2: Variant = m.get(p["name"])
			parts.append(str(v2.get_instance_id()) if v2 is Object else str(v2))
	parts.append(str(m.render_priority))
	parts.append(str(m.next_pass.get_instance_id()) if m.next_pass else "-")
	return ",".join(parts)


func _record() -> void:
	var path: String = str(DevHooks.args.get("shader-watch-record", "1"))
	if path == "1" or path == "":
		path = RECORD_PATH
	var have: Dictionary = {}
	if FileAccess.file_exists(path):
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if old is Dictionary:
			have = (old as Dictionary).get("keys", {})
	var added: int = 0
	for k: String in _descs:
		if not have.has(k):
			have[k] = _descs[k]
			added += 1
	var keys: Array = have.keys()
	keys.sort()
	var out: Dictionary = {}
	for k: String in keys:
		out[k] = have[k]
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("[shaderw] could not write %s" % path)
		return
	f.store_string(JSON.stringify({"note": "Shader keys ShaderWarmup compiles behind the loading screen. Refresh: add --shader-watch --shader-watch-record to runs that reach new content (docs/PERFORMANCE.md).", "keys": out}, "\t"))
	print("[shaderw] recorded %d keys (%d new) to %s" % [out.size(), added, path])
