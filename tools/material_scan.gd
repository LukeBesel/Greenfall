extends RefCounted
## Dev, for `--record-shaders`: the materials that scripts keep in their variables. They start their
## shader as they are made, long before a mesh wears them.

const MAX_DEPTH: int = 3


static func held(root: Node) -> Array[Material]:
	var out: Array[Material] = []
	for n: Node in root.find_children("*", "", true, false):
		if n.get_script() != null:
			_variables(n, 0, out)
	for c: Dictionary in ProjectSettings.get_global_class_list():
		var script: GDScript = load(c["path"]) if not String(c["path"]).contains("addons") else null
		if script:  # its static variables
			for p: Dictionary in script.get_property_list():
				_take(script.get(p["name"]), 0, out)
	return out


static func _variables(o: Object, depth: int, out: Array[Material]) -> void:
	for p: Dictionary in o.get_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
			_take(o.get(p["name"]), depth, out)


static func _take(v: Variant, depth: int, out: Array[Material]) -> void:
	if depth > MAX_DEPTH:
		return
	if v is Material:
		if ShaderWarmup._spatial(v):
			out.append(v)
	elif v is Mesh:
		for i: int in (v as Mesh).get_surface_count():
			_take((v as Mesh).surface_get_material(i), depth, out)
	elif v is Array:
		for x: Variant in v:
			_take(x, depth + 1, out)
	elif v is Dictionary:
		for x: Variant in (v as Dictionary).values():
			_take(x, depth + 1, out)
	elif v is RefCounted and (v as RefCounted).get_script() != null:
		_variables(v, depth + 2, out)
