extends RefCounted
## [F156] Census of what a running game holds, and which of it grows. Pure functions so the
## counting itself can be tested (tests/test_fable_156.gd).

const DEPTH := 2
## Containers with fewer entries than this are noise.
const MIN_SIZE := 1


static func census(tree: SceneTree, so: Object = null) -> Dictionary:
	var c: Dictionary = {
		"engine/objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"engine/nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"engine/orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"engine/resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"engine/static_bytes": int(Performance.get_monitor(Performance.MEMORY_STATIC)),
	}
	c["engine/other_objects"] = c["engine/objects"] - c["engine/nodes"] - c["engine/resources"]
	_count_tree(tree.root, c)
	for id: int in Node.get_orphan_node_ids():
		var n: Object = instance_from_id(id)
		if n is Node:
			_bump(c, "orphan/" + _kind(n))
	var roots: Dictionary = {}
	for child: Node in tree.root.get_children():
		if child != tree.current_scene and child.get_script() != null and not child.name.begins_with("F15"):
			roots[str(child.name)] = child  # autoloads
	if so != null:
		roots["so"] = so
		for part: String in ["w", "sites", "crews", "globe", "cam"]:
			var v: Variant = so.get(part)
			if v is Object:
				roots["so." + part] = v
	for label: String in roots:
		var o: Object = roots[label]
		_signals(o, label, c)
		_containers(o, label, c)
	return c


static func _kind(n: Object) -> String:
	var s: Script = n.get_script()
	return s.resource_path.get_file() if s != null and s.resource_path != "" else n.get_class()


static func _bump(c: Dictionary, key: String, by: int = 1) -> void:
	c[key] = int(c.get(key, 0)) + by


## Counts every node by script, and by the branch of the tree that owns it: the first
## OWNER_DEPTH names of its path, numbers folded (Site3 and Site7 are one owner).
const OWNER_DEPTH := 5


static func _count_tree(n: Node, c: Dictionary, owner: String = "", depth: int = 0) -> void:
	_bump(c, "tree/" + _kind(n))
	if depth <= OWNER_DEPTH:
		owner = owner + "/" + fold(str(n.name))
	_bump(c, "under" + owner)
	for child: Node in n.get_children(true):
		_count_tree(child, c, owner, depth + 1)


static func fold(node_name: String) -> String:
	var out := ""
	var in_number := false
	for ch: String in node_name:
		if ch >= "0" and ch <= "9":
			if not in_number:
				out += "#"
			in_number = true
		else:
			in_number = false
			out += ch
	return out.trim_prefix("@")


static func _signals(o: Object, label: String, c: Dictionary) -> void:
	for sig: Dictionary in o.get_signal_list():
		for con: Dictionary in o.get_signal_connection_list(sig.name):
			var target: Object = (con.callable as Callable).get_object()
			var who: String = "freed" if target == null or not is_instance_valid(target) else _kind(target)
			_bump(c, "signal/%s.%s <- %s" % [label, sig.name, who])


static func _containers(o: Object, label: String, c: Dictionary) -> void:
	for p: Dictionary in o.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		_size(o.get(p.name), "held/%s.%s" % [label, p.name], c, DEPTH)


static func _size(v: Variant, key: String, c: Dictionary, depth: int) -> void:
	if v is Dictionary:
		if (v as Dictionary).size() >= MIN_SIZE:
			c[key] = (v as Dictionary).size()
		if depth > 0 and (v as Dictionary).size() <= 64:
			for k: Variant in v:
				if k is String or k is StringName or k is int:
					_size(v[k], "%s[%s]" % [key, k], c, depth - 1)
	elif v is Array:
		if (v as Array).size() >= MIN_SIZE:
			c[key] = (v as Array).size()
	elif typeof(v) >= TYPE_PACKED_BYTE_ARRAY and typeof(v) <= TYPE_PACKED_VECTOR4_ARRAY:
		if v.size() >= MIN_SIZE:
			c[key] = v.size()


## Keys larger after every one of the returns past the warm-up.
static func growing(series: Array[Dictionary], warm_up: int) -> Array:
	var out: Array = []
	if series.size() < warm_up + 3:
		return out
	for key: String in series[-1]:
		var ok := true
		for i: int in range(warm_up + 1, series.size()):
			if int(series[i].get(key, 0)) <= int(series[i - 1].get(key, 0)):
				ok = false
				break
		if ok:
			var first: int = int(series[warm_up].get(key, 0))
			var last: int = int(series[-1].get(key, 0))
			out.append({"key": key, "first": first, "last": last, "rate": float(last - first) / float(series.size() - 1 - warm_up)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.key < b.key)
	return out


## Keys larger at the end than after the warm-up without growing every time, biggest gain first.
static func drifting(series: Array[Dictionary], warm_up: int) -> Array:
	var out: Array = []
	if series.size() < warm_up + 3:
		return out
	var sure: Dictionary = {}
	for g: Dictionary in growing(series, warm_up):
		sure[g.key] = true
	for key: String in series[-1]:
		var first: int = int(series[warm_up].get(key, 0))
		var last: int = int(series[-1].get(key, 0))
		if last > first and not sure.has(key):
			out.append({"key": key, "first": first, "last": last})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.last - a.first > b.last - b.first)
	return out
