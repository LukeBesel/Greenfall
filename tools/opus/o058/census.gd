extends RefCounted
## O058 census: leak and subscription counters for the running tree. Pure reads.


static func _conn_owner(c: Dictionary) -> String:
	var cb: Callable = c["callable"]
	var o: Object = cb.get_object()
	var who := "<null>"
	if o != null and is_instance_valid(o):
		var sc: Script = o.get_script()
		who = sc.resource_path if sc != null and sc.resource_path != "" else o.get_class()
	elif cb.get_object_id() != 0:
		who = "<freed>"
	return "%s::%s" % [who, cb.get_method()]


## Every connection on one emitter: {total, freed, keys: {"signal|owner::method": n}}.
static func connections(src: Object) -> Dictionary:
	var out := {"total": 0, "freed": 0, "keys": {}}
	for s: Dictionary in src.get_signal_list():
		for c: Dictionary in src.get_signal_connection_list(s["name"]):
			out["total"] += 1
			var cb: Callable = c["callable"]
			if cb.get_object_id() != 0 and not is_instance_id_valid(cb.get_object_id()):
				out["freed"] += 1
			var k := "%s|%s" % [s["name"], _conn_owner(c)]
			out["keys"][k] = int(out["keys"].get(k, 0)) + 1
	return out


static func take(tree: SceneTree) -> Dictionary:
	var d := {}
	d["objects"] = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	d["nodes"] = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	d["orphans"] = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	d["resources"] = int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
	d["tweens"] = tree.get_processed_tweens().size()
	var timers := 0
	var running := 0
	var input_nodes := 0
	var all := tree.root.find_children("*", "", true, false)
	for n: Node in all:
		if n is Timer:
			timers += 1
			if not (n as Timer).is_stopped():
				running += 1
		if n.is_processing_input() or n.is_processing_unhandled_input() or n.is_processing_unhandled_key_input() or n.is_processing_shortcut_input():
			input_nodes += 1
	d["tree_nodes"] = all.size()
	d["timers"] = timers
	d["timers_running"] = running
	d["input_nodes"] = input_nodes
	var auto := {}
	var scene := tree.current_scene
	for n: Node in tree.root.get_children():
		if n == scene or n.name == "O058Driver":
			continue
		auto[str(n.name)] = connections(n)
	auto["@SceneTree"] = connections(tree)
	auto["@Input"] = connections(Input)
	auto["@root"] = connections(tree.root)
	auto["@TranslationServer"] = connections(TranslationServer)
	d["auto"] = auto
	return d


static func brief(c: Dictionary) -> Dictionary:
	var out := {}
	for k: String in ["cycle", "where", "objects", "nodes", "orphans", "resources", "tweens", "tree_nodes", "timers", "timers_running", "input_nodes"]:
		out[k] = c.get(k)
	var tot := 0
	var freed := 0
	for a: String in c["auto"]:
		tot += int(c["auto"][a]["total"])
		freed += int(c["auto"][a]["freed"])
	out["conns"] = tot
	out["conns_freed"] = freed
	return out


## Growth between the first and last sample of each phase, per autoload connection key.
static func summary(samples: Array[Dictionary]) -> Dictionary:
	var out := {}
	for where: String in ["title", "game", "resumed"]:
		var list: Array[Dictionary] = []
		for s: Dictionary in samples:
			if s["where"] == where:
				list.append(s)
		if list.size() < 2:
			continue
		var a: Dictionary = list[0]
		var b: Dictionary = list[-1]
		var row := {"n": list.size()}
		for k: String in ["objects", "nodes", "orphans", "resources", "tweens", "tree_nodes", "timers", "timers_running", "input_nodes"]:
			row[k] = [a[k], b[k]]
		var grew := {}
		var freed := {}
		for au: String in b["auto"]:
			var kb: Dictionary = b["auto"][au]["keys"]
			var ka: Dictionary = a["auto"].get(au, {"keys": {}})["keys"]
			for key: String in kb:
				var d := int(kb[key]) - int(ka.get(key, 0))
				if d != 0:
					grew["%s.%s" % [au, key]] = [int(ka.get(key, 0)), int(kb[key])]
				if key.contains("<freed>"):
					freed["%s.%s" % [au, key]] = int(kb[key])
		row["conn_growth"] = grew
		row["conn_freed"] = freed
		out[where] = row
	return out


## Sizes of every Array/Dictionary property on autoloads and every static var on global classes.
static func containers(tree: SceneTree) -> Dictionary:
	var out := {}
	for n: Node in tree.root.get_children():
		if n == tree.current_scene or n.name == "O058Driver":
			continue
		for p: Dictionary in n.get_property_list():
			if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
				continue
			var v: Variant = n.get(p["name"])
			if v is Array or v is Dictionary or v is Object:
				out["%s.%s" % [n.name, p["name"]]] = deep(v, 0)
	for path: String in _scripts():
		if not ResourceLoader.has_cached(path):
			continue
		var sc := load(path) as GDScript
		if sc == null:
			continue
		var g := {"class": path.get_file()}
		for p: Dictionary in sc.get_script_property_list():
			if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
				continue
			var v: Variant = sc.get(p["name"])
			if v is Array or v is Dictionary or (v is Object and not v is Node):
				out["%s::%s" % [g["class"], p["name"]]] = deep(v, 0)
	return out


static func diff_keys(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for au: String in b["auto"]:
		var kb: Dictionary = b["auto"][au]["keys"]
		var ka: Dictionary = a["auto"].get(au, {"keys": {}})["keys"]
		for key: String in kb:
			if int(kb[key]) != int(ka.get(key, 0)):
				out["%s.%s" % [au, key]] = [int(ka.get(key, 0)), int(kb[key])]
		for key: String in ka:
			if not kb.has(key):
				out["%s.%s" % [au, key]] = [int(ka[key]), 0]
	return out


## Elements plus objects reachable through containers (and RefCounted members), depth-limited.
static func deep(v: Variant, depth: int) -> int:
	if depth > 5:
		return 0
	if v is Array:
		var n: int = (v as Array).size()
		for e: Variant in v:
			if e is Array or e is Dictionary or e is Object:
				n += deep(e, depth + 1)
		return n
	if v is Dictionary:
		var n: int = (v as Dictionary).size()
		for k: Variant in v:
			var e: Variant = v[k]
			if e is Array or e is Dictionary or e is Object:
				n += deep(e, depth + 1)
		return n
	if v is Object and is_instance_valid(v) and v is RefCounted and not v is Resource:
		var n := 1
		for p: Dictionary in (v as Object).get_property_list():
			if p["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
				var e: Variant = (v as Object).get(p["name"])
				if e is Array or e is Dictionary or e is Object:
					n += deep(e, depth + 1)
		return n
	return 1 if v is Object else 0


static var _list: PackedStringArray = []


static func _scripts() -> PackedStringArray:
	if _list.is_empty():
		var todo: Array[String] = ["res://"]
		while not todo.is_empty():
			var d: String = todo.pop_back()
			for sub: String in DirAccess.get_directories_at(d):
				if sub.begins_with(".") or (d == "res://" and sub in ["tests", "tools", "addons", "screenshots"]):
					continue
				todo.append(d.path_join(sub))
			for f: String in DirAccess.get_files_at(d):
				if f.ends_with(".gd"):
					_list.append(d.path_join(f))
	return _list
