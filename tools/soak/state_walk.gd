extends RefCounted
## Dev: how much every container in the running game holds. From the nodes in the tree (autoloads,
## the scene, the interface) and the static variables of every script in memory, through each array,
## dictionary and scripted object. One line of the answer is "script.gd:variable" -> things held, added
## up over all objects of that script; "signals script.gd:signal" -> connections; "nodes ..." -> nodes.
## The numbers only mean something next to an earlier look at the same game (grown()).

const DIRS: Array[String] = ["autoload", "core", "systems", "planet", "robots", "ui", "story", "audio", "fauna", "plants", "player", "scenes", "art", "steam"]
const MAX_DEPTH: int = 10
const MAX_OBJECTS: int = 400000

static var _statics: Dictionary = {}  # script path -> names of its static variables
static var _names: Dictionary = {}    # script id -> [variables that can hold something]
static var _files: Dictionary = {}    # script id -> path

var out: Dictionary = {}
var _seen: Dictionary = {}
var _todo: Array[Object] = []


static func look(tree: SceneTree) -> Dictionary:
	if _statics.is_empty():
		var re := RegEx.create_from_string("(?m)^static var (\\w+)")
		for d: String in DIRS:
			_scan("res://" + d, re)
	var s := new()
	s._run(tree)
	return s.out


static func _scan(dir: String, re: RegEx) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var names: Array = []
			for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(dir.path_join(f))):
				names.append(m.get_string(1))
			if not names.is_empty():
				_statics[dir.path_join(f)] = names
	for d: String in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(d), re)


func _run(tree: SceneTree) -> void:
	var nodes: Array[Node] = [tree.root]
	while not nodes.is_empty():
		var n: Node = nodes.pop_back()
		if str(n.name) == "SoakProbe":
			continue
		_add("nodes " + _label(n), 1)
		_add("groups", n.get_groups().size())
		_add("signals of nodes", _connections(n))
		_push(n)
		nodes.append_array(n.get_children(true))
	for path: String in _statics:
		if not ResourceLoader.has_cached(path):
			continue
		var sc: Script = load(path)
		for v: String in _statics[path]:
			_value("static %s:%s" % [path.trim_prefix("res://"), v], sc.get(v), 0)
	for sig: Dictionary in tree.get_signal_list():
		_add("signals SceneTree:" + str(sig["name"]), tree.get_signal_connection_list(sig["name"]).size())
	for sig: Dictionary in RenderingServer.get_signal_list():
		_add("signals RenderingServer:" + str(sig["name"]), RenderingServer.get_signal_connection_list(sig["name"]).size())
	_add("tweens", tree.get_processed_tweens().size())
	while not _todo.is_empty() and _seen.size() < MAX_OBJECTS:
		_object(_todo.pop_back())
	_add("objects walked", _seen.size())


func _add(key: String, n: int) -> void:
	out[key] = int(out.get(key, 0)) + n


static func _connections(o: Object) -> int:
	return o.get_incoming_connections().size()


static func _label(o: Object) -> String:
	var sc: Script = o.get_script()
	if sc == null:
		return o.get_class()
	var id: int = sc.get_instance_id()
	if not _files.has(id):
		_files[id] = sc.resource_path.trim_prefix("res://") if sc.resource_path != "" else "inner class of " + str(sc.get_base_script())
		if sc.resource_path == "":
			_files[id] = "inner(%s)" % ",".join(sc.get_script_property_list().slice(1, 5).map(func(p: Dictionary) -> String: return str(p["name"])))
	return _files[id]


func _push(o: Object) -> void:
	var id: int = o.get_instance_id()
	if not _seen.has(id):
		_seen[id] = true
		_todo.append(o)


func _object(o: Object) -> void:
	if not is_instance_valid(o):
		return
	var sc: Script = o.get_script()
	if sc == null:
		return
	var id: int = sc.get_instance_id()
	var label: String = _label(o)
	if not o is Node:
		_add("objects " + label, 1)
	if not _names.has(id):
		var names: Array[StringName] = []
		for p: Dictionary in o.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE and (int(p["type"]) in [TYPE_NIL, TYPE_OBJECT] or int(p["type"]) >= TYPE_DICTIONARY):
				names.append(p["name"])
		_names[id] = names
	for v: StringName in _names[id]:
		_value(label + ":" + v, o.get(v), 0)
	for sig: Dictionary in sc.get_script_signal_list():
		_add("signals %s:%s" % [label, sig["name"]], o.get_signal_connection_list(sig["name"]).size())
	var metas: Array[StringName] = o.get_meta_list()
	if not metas.is_empty():
		_add("metas " + label, metas.size())
		for m: StringName in metas:
			_value("meta %s:%s" % [label, m], o.get_meta(m), 0)


func _value(key: String, v: Variant, depth: int) -> void:
	match typeof(v):
		TYPE_OBJECT:
			if is_instance_valid(v):
				if not v is Node or not (v as Node).is_inside_tree():
					_push(v)
		TYPE_DICTIONARY:
			_add(key, (v as Dictionary).size())
			if depth < MAX_DEPTH and not _plain(v):
				for k: Variant in v:
					if k is Object:
						_value(key, k, depth + 1)
					_value(key, v[k], depth + 1)
		TYPE_ARRAY:
			_add(key, (v as Array).size())
			if depth < MAX_DEPTH and not _plain(v):
				for x: Variant in v:
					_value(key, x, depth + 1)
		_:
			if typeof(v) >= TYPE_PACKED_BYTE_ARRAY:
				_add(key, v.size())


## Typed containers of numbers or text hold nothing further.
static func _plain(v: Variant) -> bool:
	var t: int = (v as Array).get_typed_builtin() if v is Array else (v as Dictionary).get_typed_value_builtin()
	return t != TYPE_NIL and t != TYPE_OBJECT and t < TYPE_DICTIONARY


## What rose from look to look: `looks` are in order. A line is told when it never fell between
## the later looks, rose in at least half of them, and holds more than before: [key, first, last, rises].
static func grown(looks: Array[Dictionary], least: int = 2) -> Array:
	var rows: Array = []
	if looks.size() < 3:
		return rows
	for k: String in looks[-1]:
		var rises: int = 0
		var falls: int = 0
		for i: int in range(1, looks.size()):
			var d: int = int(looks[i].get(k, 0)) - int(looks[i - 1].get(k, 0))
			if d > 0:
				rises += 1
			elif d < 0:
				falls += 1
		var by: int = int(looks[-1][k]) - int(looks[0].get(k, 0))
		if by >= least and rises >= maxi(2, (looks.size() - 1) / 2) and falls * 3 <= rises:
			rows.append([k, int(looks[0].get(k, 0)), int(looks[-1][k]), rises])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[2] - a[1] > b[2] - b[1])
	return rows
