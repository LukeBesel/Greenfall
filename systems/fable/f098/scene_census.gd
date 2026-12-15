extends RefCounted
## F098: a census of a built town, to compare an incremental re-dress with a full rebuild and to
## catch what repeated unloads leave behind. Read-only.

const CLASSES: Array[String] = ["CollisionObject3D", "CollisionShape3D", "Area3D", "StaticBody3D", "MeshInstance3D",
	"MultiMeshInstance3D", "Light3D", "GPUParticles3D", "AudioStreamPlayer3D", "Marker3D", "Timer"]


## {nodes, classes: {class: n}, scripts: {path: n}, groups: {group: n}, bodies: [key], areas: [key]}
## bodies / areas: one key per collider (class, script, position to 5 cm) for duplicate checks.
static func take(root: Node) -> Dictionary:
	var out := {"nodes": 0, "classes": {}, "scripts": {}, "groups": {}, "bodies": [], "areas": [], "paths": {}}
	if not is_instance_valid(root):
		return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.is_queued_for_deletion():
			continue
		out.nodes += 1
		for c: String in CLASSES:
			if n.is_class(c):
				out.classes[c] = int(out.classes.get(c, 0)) + 1
		var s: Script = n.get_script()
		if s != null and s.resource_path != "":
			out.scripts[s.resource_path] = int(out.scripts.get(s.resource_path, 0)) + 1
		for g: StringName in n.get_groups():
			if not str(g).begins_with("_"):
				out.groups[str(g)] = int(out.groups.get(str(g), 0)) + 1
		if n is CollisionObject3D and n.is_inside_tree():
			var p: Vector3 = (n as Node3D).global_position.snappedf(0.05)
			var key := "%s|%s|%s" % [n.get_class(), s.resource_path if s else "", p]
			(out.areas if n is Area3D else out.bodies).append(key)
			var path := str(root.get_path_to(n))
			out.paths[path] = (n as Node).get_child_count()
		for ch: Node in n.get_children():
			stack.append(ch)
	return out


## Keys that appear more than once: two colliders of the same kind at the same spot.
static func duplicates(keys: Array) -> Dictionary:
	var seen := {}
	for k: String in keys:
		seen[k] = int(seen.get(k, 0)) + 1
	var out := {}
	for k: String in seen:
		if int(seen[k]) > 1:
			out[k] = seen[k]
	return out


## Differences between two censuses: {"classes.X": [a, b], ...}. Empty when they match.
static func diff(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	if a.nodes != b.nodes:
		out["nodes"] = [a.nodes, b.nodes]
	for part: String in ["classes", "scripts", "groups"]:
		var keys := {}
		for k: String in a[part]:
			keys[k] = true
		for k: String in b[part]:
			keys[k] = true
		for k: String in keys:
			var x: int = int(a[part].get(k, 0))
			var y: int = int(b[part].get(k, 0))
			if x != y:
				out["%s.%s" % [part, k]] = [x, y]
	for part: String in ["bodies", "areas"]:
		var mine := {}
		for k: String in a[part]:
			mine[k] = int(mine.get(k, 0)) + 1
		var moved := 0
		for k: String in b[part]:
			if int(mine.get(k, 0)) > 0:
				mine[k] = int(mine[k]) - 1
			else:
				moved += 1
		if moved > 0 or a[part].size() != b[part].size():
			out[part + ".not_matched"] = [a[part].size(), b[part].size(), moved]
	return out


## Collider paths in `a` that `b` does not have, with their child (shape) counts.
static func extra_colliders(a: Dictionary, b: Dictionary) -> Dictionary:
	var out := {}
	for path: String in a.paths:
		if not b.paths.has(path):
			out[path] = a.paths[path]
	return out


## Engine-wide counters.
static func engine() -> Dictionary:
	return {"nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)),
		"resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))}
