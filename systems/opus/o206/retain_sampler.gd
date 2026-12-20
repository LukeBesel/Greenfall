extends RefCounted
## [O206] What a running game holds on to: engine object counts, static memory, resident memory,
## the scene tree by class and by script, orphan nodes, live tweens, listeners on autoload signals
## and physics bodies. Pure reading: nothing here changes the game. docs/opus/O206.md.

const MONITORS := {
	"objects": Performance.OBJECT_COUNT,
	"nodes": Performance.OBJECT_NODE_COUNT,
	"resources": Performance.OBJECT_RESOURCE_COUNT,
	"orphans": Performance.OBJECT_ORPHAN_NODE_COUNT,
	"mem_static": Performance.MEMORY_STATIC,
	"mem_static_max": Performance.MEMORY_STATIC_MAX,
	"msg_buf_max": Performance.MEMORY_MESSAGE_BUFFER_MAX,
	"phys3d_active": Performance.PHYSICS_3D_ACTIVE_OBJECTS,
	"phys3d_pairs": Performance.PHYSICS_3D_COLLISION_PAIRS,
	"phys3d_islands": Performance.PHYSICS_3D_ISLAND_COUNT,
	"video_mem": Performance.RENDER_VIDEO_MEM_USED,
	"tex_mem": Performance.RENDER_TEXTURE_MEM_USED,
	"buf_mem": Performance.RENDER_BUFFER_MEM_USED,
}


## Resident set size of this process in bytes (Linux /proc; 0 elsewhere).
static func rss_bytes() -> int:
	var f := FileAccess.open("/proc/self/statm", FileAccess.READ)
	if f == null:
		return 0
	var parts := f.get_line().strip_edges().split(" ")
	return int(parts[1]) * 4096 if parts.size() > 1 else 0


static func script_key(n: Object) -> String:
	var s: Script = n.get_script() as Script
	if s == null:
		return ""
	if s.resource_path != "":
		return s.resource_path.get_file()
	return "<inline %s>" % n.get_class()


## Counts every node under `top` by engine class and by script file.
static func tree_census(top: Node) -> Dictionary:
	var by_class: Dictionary = {}
	var by_script: Dictionary = {}
	var by_anchor: Dictionary = {}
	var total := 0
	# each entry: [node, the key of its nearest scripted ancestor (itself included)]
	var stack: Array = [[top, "root"]]
	while not stack.is_empty():
		var e: Array = stack.pop_back()
		var n: Node = e[0]
		total += 1
		var c := n.get_class()
		by_class[c] = int(by_class.get(c, 0)) + 1
		var sk := script_key(n)
		var anchor: String = e[1]
		if sk != "":
			by_script[sk] = int(by_script.get(sk, 0)) + 1
			anchor = "%s<%s>" % [_clean_name(n.name), sk]
		by_anchor[anchor] = int(by_anchor.get(anchor, 0)) + 1
		for ch: Node in n.get_children(true):
			stack.append([ch, anchor])
	return {"total": total, "by_class": by_class, "by_script": by_script, "by_anchor": by_anchor}


## "@Node3D@123" and "Prop17" both fold to a stable stem so the census does not split per instance.
static func _clean_name(nm: StringName) -> String:
	var s := String(nm)
	if s.begins_with("@"):
		return s.get_slice("@", 1)
	var i := s.length()
	while i > 0 and s[i - 1] >= "0" and s[i - 1] <= "9":
		i -= 1
	return s.left(i)


## Listeners connected to each autoload's signals (a listener that outlives its scene is a leak).
static func autoload_listeners(root: Node) -> Dictionary:
	var out: Dictionary = {}
	for n: Node in root.get_children():
		if not ProjectSettings.has_setting("autoload/" + String(n.name)):
			continue
		var k := 0
		for sig: Dictionary in n.get_signal_list():
			k += n.get_signal_connection_list(StringName(sig["name"])).size()
		out[String(n.name)] = k
	return out


## Every listener on every autoload signal, as "Autoload.signal -> target class/script:method" counts.
static func listener_detail(root: Node) -> Dictionary:
	var out: Dictionary = {}
	for n: Node in root.get_children():
		if not ProjectSettings.has_setting("autoload/" + String(n.name)):
			continue
		for sig: Dictionary in n.get_signal_list():
			for con: Dictionary in n.get_signal_connection_list(StringName(sig["name"])):
				var cb: Callable = con["callable"]
				var o: Object = cb.get_object()
				var who := "?"
				if o != null:
					who = o.get_class()
					var sk := script_key(o)
					if sk != "":
						who += "/" + sk
				var key := "%s.%s -> %s:%s%s" % [n.name, sig["name"], who, cb.get_method(), " (lambda)" if cb.is_custom() else ""]
				out[key] = int(out.get(key, 0)) + 1
	return out


## Size of a container value: [shallow element count, encoded bytes]. Objects inside encode as ids.
static func _vsize(v: Variant) -> Array:
	match typeof(v):
		TYPE_ARRAY, TYPE_DICTIONARY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, \
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, \
		TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY, TYPE_PACKED_VECTOR4_ARRAY:
			return [v.size(), var_to_bytes(v).size()]
		TYPE_STRING:
			return [1, (v as String).length()]
	return [0, 0]


## Every container held in a static var of a named script class or in a member of an autoload,
## as "Class.var" -> [elements, bytes]. Only entries with any elements are listed.
static func container_census(root: Node) -> Dictionary:
	var out: Dictionary = {}
	var names: Dictionary = {}
	for g: Dictionary in ProjectSettings.get_global_class_list():
		names[g["path"]] = g["class"]
	for path: String in game_scripts():
		if not ResourceLoader.has_cached(path):
			continue  # never loaded: holds nothing
		var sc: Script = load(path) as Script
		if sc == null:
			continue
		var label: String = names.get(path, path.get_file())
		for p: Dictionary in sc.get_property_list():
			if not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var sz := _vsize(sc.get(p["name"]))
			if int(sz[0]) > 0:
				out["%s.%s" % [label, p["name"]]] = sz
	for n: Node in root.get_children():
		if not ProjectSettings.has_setting("autoload/" + String(n.name)):
			continue
		for p: Dictionary in n.get_property_list():
			if not (int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE):
				continue
			var sz := _vsize(n.get(p["name"]))
			if int(sz[0]) > 0:
				out["%s.%s" % [n.name, p["name"]]] = sz
	return out


## Mesh caches keyed by a source mesh's RID id: how many entries, how many whose mesh nothing but
## the cache still holds (reference count at most 3: the dictionary and the two loop variables),
## and the vertex bytes those carry (surface arrays as encoded; the renderer keeps its own copy).
static func mesh_cache_audit() -> Dictionary:
	var out: Dictionary = {}
	var caches: Dictionary = {}
	var al: Script = load("res://art/asset_lib.gd")
	caches["AssetLib._lite_by_rid"] = al.get("_lite_by_rid")
	caches["AssetLib._lite"] = al.get("_lite")
	caches["AssetLib._meshes"] = al.get("_meshes")
	if ResourceLoader.has_cached("res://planet/lumi_lod.gd"):
		caches["LumiLod._coarse_cache"] = (load("res://planet/lumi_lod.gd") as Script).get("_coarse_cache")
	for name: String in caches:
		var d: Variant = caches[name]
		if not (d is Dictionary):
			continue
		var only := 0
		var bytes := 0
		var seen: Dictionary = {}
		for k: Variant in d:
			var m: Variant = d[k]
			if not (m is Mesh):
				continue
			var mesh: Mesh = m
			if seen.has(mesh.get_instance_id()):
				continue
			seen[mesh.get_instance_id()] = true
			if mesh.get_reference_count() <= 3:  # the dictionary, `m` and `mesh`
				only += 1
				for si: int in mesh.get_surface_count():
					var arr: Array = mesh.surface_get_arrays(si)
					for a: Variant in arr:
						if a is PackedVector3Array:
							bytes += (a as PackedVector3Array).size() * 12
						elif a is PackedVector2Array:
							bytes += (a as PackedVector2Array).size() * 8
						elif a is PackedFloat32Array:
							bytes += (a as PackedFloat32Array).size() * 4
						elif a is PackedInt32Array:
							bytes += (a as PackedInt32Array).size() * 4
						elif a is PackedColorArray:
							bytes += (a as PackedColorArray).size() * 16
		out[name] = {"entries": (d as Dictionary).size(), "meshes": seen.size(), "held_only_by_cache": only, "their_array_bytes": bytes}
	return out


static var _scripts: PackedStringArray = []


## Every .gd file of the game (addons, tests and tools left out), listed once.
static func game_scripts() -> PackedStringArray:
	if not _scripts.is_empty():
		return _scripts
	var todo: Array[String] = ["res://"]
	while not todo.is_empty():
		var dir: String = todo.pop_back()
		var da := DirAccess.open(dir)
		if da == null:
			continue
		for sub: String in da.get_directories():
			var p := dir.path_join(sub)
			if sub.begins_with(".") or p in ["res://addons", "res://tests", "res://tools"]:
				continue
			todo.append(p)
		for f: String in da.get_files():
			if f.ends_with(".gd"):
				_scripts.append(dir.path_join(f))
	return _scripts


static func orphan_ids() -> Array:
	if ClassDB.class_has_method("Node", "get_orphan_node_ids"):
		return ClassDB.class_call_static("Node", "get_orphan_node_ids")
	return []


## The orphan nodes (out of the tree, not freed) by class/script; capped.
static func orphan_census(cap: int = 4000) -> Dictionary:
	var out: Dictionary = {}
	var ids: Array = orphan_ids()
	for i: int in mini(ids.size(), cap):
		var o: Object = instance_from_id(int(ids[i]))
		if o == null:
			continue
		var k := o.get_class()
		var sk := script_key(o)
		if sk != "":
			k += "/" + sk
		out[k] = int(out.get(k, 0)) + 1
	return out


static func sample(tree: SceneTree, label: String = "") -> Dictionary:
	var d: Dictionary = {"label": label, "msec": Time.get_ticks_msec(), "frame": Engine.get_process_frames()}
	for k: String in MONITORS:
		d[k] = Performance.get_monitor(MONITORS[k])
	d["rss"] = rss_bytes()
	d["os_static"] = OS.get_static_memory_usage()
	var cen := tree_census(tree.root)
	d["tree_total"] = cen["total"]
	d["by_class"] = cen["by_class"]
	d["by_script"] = cen["by_script"]
	d["by_anchor"] = cen["by_anchor"]
	d["orphan_census"] = orphan_census()
	d["tweens"] = tree.get_processed_tweens().size()
	var al := autoload_listeners(tree.root)
	d["autoload_listeners"] = al
	d["listener_detail"] = listener_detail(tree.root)
	var cc := container_census(tree.root)
	d["containers"] = cc
	d["mesh_caches"] = mesh_cache_audit()
	var cbytes: Dictionary = {}
	var celems: Dictionary = {}
	for k: String in cc:
		cbytes[k] = cc[k][1]
		celems[k] = cc[k][0]
	d["container_bytes"] = cbytes
	d["container_elems"] = celems
	var s := 0
	for k: String in al:
		s += int(al[k])
	d["listeners_total"] = s
	d["rs_objects"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	d["rs_tex"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	d["rs_buf"] = RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)
	return d


## Ordinary least squares slope and intercept of ys over xs = 0..n-1, plus the largest residual.
static func fit(ys: Array) -> Dictionary:
	var n := ys.size()
	if n < 2:
		return {"slope": 0.0, "intercept": float(ys[0]) if n == 1 else 0.0, "max_resid": 0.0, "n": n}
	var mx := (n - 1) / 2.0
	var my := 0.0
	for y: Variant in ys:
		my += float(y)
	my /= n
	var sxy := 0.0
	var sxx := 0.0
	for i: int in n:
		sxy += (i - mx) * (float(ys[i]) - my)
		sxx += (i - mx) * (i - mx)
	var slope := sxy / sxx
	var icpt := my - slope * mx
	var mr := 0.0
	for i: int in n:
		mr = maxf(mr, absf(float(ys[i]) - (icpt + slope * i)))
	return {"slope": slope, "intercept": icpt, "max_resid": mr, "n": n}


## Entries of two count dictionaries whose difference is not zero, largest first.
static func hist_delta(a: Dictionary, b: Dictionary, cap: int = 25) -> Array:
	var keys: Dictionary = {}
	for k: Variant in a:
		keys[k] = true
	for k: Variant in b:
		keys[k] = true
	var rows: Array = []
	for k: Variant in keys:
		var d := int(b.get(k, 0)) - int(a.get(k, 0))
		if d != 0:
			rows.append([str(k), d])
	rows.sort_custom(func(x: Array, y: Array) -> bool: return absi(int(x[1])) > absi(int(y[1])))
	return rows.slice(0, cap)


## Keys whose count rises at every step of the series (a monotone climb over >= 3 samples).
static func monotone_climbers(series: Array, field: String) -> Array:
	if series.size() < 3:
		return []
	var keys: Dictionary = {}
	for s: Dictionary in series:
		for k: Variant in (s.get(field, {}) as Dictionary):
			keys[k] = true
	var out: Array = []
	for k: Variant in keys:
		var up := true
		var prev := -1
		for s: Dictionary in series:
			var v := int((s.get(field, {}) as Dictionary).get(k, 0))
			if prev >= 0 and v <= prev:
				up = false
				break
			prev = v
		if up:
			out.append([str(k), int((series[0].get(field, {}) as Dictionary).get(k, 0)), int((series[-1].get(field, {}) as Dictionary).get(k, 0))])
	return out
