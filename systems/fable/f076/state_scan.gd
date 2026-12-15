extends RefCounted
## F076: reads every piece of process-wide state the game keeps outside the scene, so
## two moments of a session can be compared. Process-wide state is what survives a
## change of save profile or world: the autoload nodes' own variables and the static
## variables of every script (inner classes too).
##
## snapshot() gives {key: text}, where the key names the variable
## ("res://systems/remote_progress.gd::_acc", "/root/GameState::flags") and the text is
## its value written out in full, in a form that is equal for equal content: nodes and
## resources by kind (never by id), dictionaries with sorted keys, packed arrays by size
## and hash. Read only: nothing is ever written to the game.

const SKIP_DIRS: Array[String] = ["res://addons", "res://tests", "res://tools", "res://systems/fable", "res://.godot", "res://build", "res://docs"]
const MAX_DEPTH := 6

static var _paths: PackedStringArray = []


## Every game script under res:// (not the test, tool and add-on folders).
static func script_paths() -> PackedStringArray:
	if _paths.is_empty():
		_walk("res://", _paths)
		_paths.sort()
	return _paths


static func _walk(dir: String, out: PackedStringArray) -> void:
	if dir.trim_suffix("/") in SKIP_DIRS:
		return
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_walk(dir.path_join(d), out)


## The static variables of one script: {name: value}. A script's own property list holds
## them between "script/source" and "script".
static func statics_of(script: GDScript) -> Dictionary:
	var out := {}
	var on := false
	for p: Dictionary in script.get_property_list():
		var n: String = p["name"]
		if n == "script/source":
			on = true
		elif n == "script":
			on = false
		elif on and int(p["usage"]) & PROPERTY_USAGE_CATEGORY == 0 and int(p["usage"]) & PROPERTY_USAGE_GROUP == 0:
			out[n] = script.get(n)
	return out


static func _add_script(key: String, script: GDScript, out: Dictionary, seen: Dictionary) -> void:
	if seen.has(script):
		return
	seen[script] = true
	var st := statics_of(script)
	for n: String in st:
		out["%s::%s" % [key, n]] = digest(st[n])
	var consts: Dictionary = script.get_script_constant_map()
	for c: String in consts:
		if consts[c] is GDScript and (consts[c] as GDScript).resource_path in ["", script.resource_path]:
			_add_script("%s::%s" % [key, c], consts[c], out, seen)


## {key: text} for every autoload variable and every static variable. `only` narrows the
## scripts (tests); empty means the whole game.
static func snapshot(tree: SceneTree, only: PackedStringArray = []) -> Dictionary:
	var out := {}
	for prop: Dictionary in ProjectSettings.get_property_list():
		var pn: String = prop["name"]
		if not pn.begins_with("autoload/"):
			continue
		var node: Node = tree.root.get_node_or_null(pn.trim_prefix("autoload/"))
		if node == null or node.get_script() == null:
			continue
		for p: Dictionary in node.get_property_list():
			if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				out["/root/%s::%s" % [node.name, p["name"]]] = digest(node.get(p["name"]))
	# Nodes parked on the root outside the scene outlive it too (toasts, input helpers).
	var parked: PackedStringArray = []
	for c: Node in tree.root.get_children():
		if c != tree.current_scene and not ProjectSettings.has_setting("autoload/" + c.name):
			parked.append(_object(c, MAX_DEPTH))
	parked.sort()
	out["/root::parked"] = ",".join(parked)
	var seen := {}
	for path: String in (script_paths() if only.is_empty() else only):
		var s: Variant = load(path)
		if s is GDScript:
			_add_script(path, s, out, seen)
	return out


## The value as text. Equal content gives equal text whatever the instance ids are.
static func digest(v: Variant, depth: int = 0) -> String:
	match typeof(v):
		TYPE_NIL:
			return "null"
		TYPE_DICTIONARY:
			var d: Dictionary = v
			if depth >= MAX_DEPTH:
				return "{..%d}" % d.size()
			var parts: PackedStringArray = []
			for k: Variant in d:
				parts.append(digest(k, depth + 1) + ":" + digest(d[k], depth + 1))
			parts.sort()
			return "{" + ",".join(parts) + "}"
		TYPE_ARRAY:
			var a: Array = v
			if depth >= MAX_DEPTH:
				return "[..%d]" % a.size()
			var parts: PackedStringArray = []
			for e: Variant in a:
				parts.append(digest(e, depth + 1))
			return "[" + ",".join(parts) + "]"
		TYPE_OBJECT:
			return "FREED" if not is_instance_valid(v) else _object(v, depth)
		TYPE_CALLABLE:
			var c: Callable = v
			if c.is_null():
				return "Callable()"
			return "Callable(%s on %s)" % [c.get_method() if c.is_standard() else "lambda", _object(c.get_object(), MAX_DEPTH) if c.is_valid() and is_instance_valid(c.get_object()) else "GONE"]
		TYPE_SIGNAL:
			return "Signal(%s)" % (v as Signal).get_name()
		TYPE_RID:
			return "RID" if (v as RID).is_valid() else "RID(0)"
		TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, \
		TYPE_PACKED_STRING_ARRAY, TYPE_PACKED_VECTOR2_ARRAY, TYPE_PACKED_VECTOR3_ARRAY, TYPE_PACKED_COLOR_ARRAY, TYPE_PACKED_VECTOR4_ARRAY:
			return "%s[%d]#%d" % [type_string(typeof(v)), v.size(), hash(v)]
		TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH:
			return "\"%s\"" % str(v)
	return str(v)


static func _object(o: Object, depth: int) -> String:
	if o == null:
		return "null"
	if not is_instance_valid(o):
		return "FREED"
	var s: Variant = o.get_script()
	var kind: String = o.get_class() if not (s is Script) else "%s<%s>" % [o.get_class(), (s as Script).resource_path.get_file()]
	if o is Node:
		return "Node(%s%s)" % [kind, "" if (o as Node).is_inside_tree() else ", out of tree"]
	if o is Script:
		return "Script(%s)" % (o as Script).resource_path
	if o is Resource and (o as Resource).resource_path != "":
		return "Res(%s)" % (o as Resource).resource_path
	if not (s is Script) or depth >= MAX_DEPTH:
		return "Obj(%s)" % kind
	var parts: PackedStringArray = []
	for p: Dictionary in o.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			parts.append("%s=%s" % [p["name"], digest(o.get(p["name"]), depth + 2)])
	return "Obj(%s){%s}" % [kind, ",".join(parts)]


## Keys whose text differs between two snapshots (a key missing on one side counts).
static func changed(a: Dictionary, b: Dictionary) -> PackedStringArray:
	var out: PackedStringArray = []
	for k: String in a:
		if not b.has(k) or a[k] != b[k]:
			out.append(k)
	for k: String in b:
		if not a.has(k):
			out.append(k)
	out.sort()
	return out


## What the earlier session left behind. All three snapshots are taken at the same point
## (save B just loaded). `control` and `control_again` followed a session on a copy of B;
## `after_other` followed a session on a different save. A key is a leak when the two
## controls agree and `after_other` does not: its value depends on which save was open
## before. Keys the controls disagree on are noise (clocks, ids, random picks) and are
## returned apart, so a reader can see what was not judged.
static func carried_over(control: Dictionary, control_again: Dictionary, after_other: Dictionary) -> Dictionary:
	var noise := {}
	for k: String in changed(control, control_again):
		noise[k] = true
	var leaks: PackedStringArray = []
	for k: String in changed(control, after_other):
		if not noise.has(k):
			leaks.append(k)
	var noisy: PackedStringArray = []
	for k: String in noise:
		noisy.append(k)
	noisy.sort()
	return {"leaks": leaks, "noise": noisy}


## Keys whose text holds one of the marker strings (values only one save can own).
static func holding(snap: Dictionary, markers: PackedStringArray) -> Dictionary:
	var out := {}
	for k: String in snap:
		for m: String in markers:
			if (snap[k] as String).contains(m):
				out[k] = m
				break
	return out


## Where two texts part, with a little of each around that point (for reports).
static func where(a: String, b: String, span: int = 70) -> String:
	var n := mini(a.length(), b.length())
	var i := 0
	while i < n and a.unicode_at(i) == b.unicode_at(i):
		i += 1
	var from := maxi(i - 20, 0)
	return "at %d: %s | %s" % [i, a.substr(from, span), b.substr(from, span)]


## Paths at which two save dictionaries differ (JSON-shaped data), skipping `ignore` keys.
static func save_diff(a: Variant, b: Variant, ignore: PackedStringArray = [], at: String = "", out: PackedStringArray = [], limit: int = 200) -> PackedStringArray:
	if out.size() >= limit:
		return out
	if a is Dictionary and b is Dictionary:
		var keys := {}
		for k: Variant in a:
			keys[str(k)] = true
		for k: Variant in b:
			keys[str(k)] = true
		var ad := {}
		for k: Variant in a:
			ad[str(k)] = a[k]
		var bd := {}
		for k: Variant in b:
			bd[str(k)] = b[k]
		var names: Array = keys.keys()
		names.sort()
		for k: String in names:
			if k in ignore:
				continue
			if not ad.has(k) or not bd.has(k):
				out.append("%s/%s (only in %s)" % [at, k, "first" if ad.has(k) else "second"])
			else:
				save_diff(ad[k], bd[k], ignore, "%s/%s" % [at, k], out, limit)
	elif a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			out.append("%s (length %d against %d)" % [at, (a as Array).size(), (b as Array).size()])
		else:
			for i: int in (a as Array).size():
				save_diff(a[i], b[i], ignore, "%s[%d]" % [at, i], out, limit)
	elif typeof(a) in [TYPE_INT, TYPE_FLOAT] and typeof(b) in [TYPE_INT, TYPE_FLOAT]:
		if not is_equal_approx(float(a), float(b)):
			out.append("%s (%s against %s)" % [at, str(a), str(b)])
	elif typeof(a) != typeof(b) or a != b:
		out.append("%s (%s against %s)" % [at, str(a).left(40), str(b).left(40)])
	return out
