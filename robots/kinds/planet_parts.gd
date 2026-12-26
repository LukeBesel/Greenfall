extends RefCounted
## One shelf of joint-local meshes per job. The body scripts keep ownership of
## pivots, pose, paint, job effects, attachment points and Locker expressions.
## A group has one node per finish, with the same finish on its lighter mesh.
## The far builder consumes only the authored outlines, in the original pose.

const HELMET := preload("res://assets/helpers/planet_helm.glb")
static var _shelves: Dictionary = {}
var _v: RobotVisual
var _parts: Dictionary


func _init(visual: RobotVisual, library: PackedScene) -> void:
	_v = visual
	_parts = _read(library)
	_v._body.set_meta(&"planet_mesh_pairs", true)


static func _read(library: PackedScene) -> Dictionary:
	var path: String = library.resource_path
	if _shelves.has(path):
		return _shelves[path]
	var prefix: String = path.get_file().get_basename() + "_"
	var meshes: Dictionary = {}
	var root := library.instantiate()
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		meshes[str(node.name)] = (node as MeshInstance3D).mesh
	root.free()
	var groups: Dictionary = {}
	for key: String in meshes:
		if not key.ends_with("_high"):
			continue
		var name: String = key.trim_suffix("_high")
		var finish: String = name.substr(name.rfind("_") + 1)
		var group: String = name.trim_prefix(prefix).trim_suffix("_" + finish)
		var far: Mesh = meshes.get(name + "_far")
		if not groups.has(group):
			groups[group] = {}
		var outline: Array = MeshData.arrays(far, 0) if far else []
		groups[group][finish] = [name, meshes[key], outline]
		RobotVisual._mids[name] = meshes[name + "_low"]
	_shelves[path] = groups
	return groups


func _pair(mi: MeshInstance3D, record: Array) -> void:
	mi.mesh = record[1]
	mi.set_meta(&"planet_outline", record[2])
	_v._mid_parts.append([mi, record[0], null])


## Mount one finish on a joint. Forge keeps the GLB's three crew textures.
func put(parent: Node3D, key: String, at: Vector3 = Vector3.ZERO, angles: Vector3 = Vector3.ZERO,
		finish: String = "forge", paint: Material = null) -> MeshInstance3D:
	var record: Array = _parts[key][finish]
	var mi: MeshInstance3D = _v._mi(parent, record[1], paint, at, angles)
	mi.name = record[0]
	_pair(mi, record)
	return mi


func fit(parent: Node3D, key: String, paints: Dictionary, at: Vector3 = Vector3.ZERO, angles: Vector3 = Vector3.ZERO) -> void:
	for finish: String in _parts[key]:
		var paint: Material = null if finish == "forge" else paints[finish]
		put(parent, key, at, angles, finish, paint)


## Called just after PlanetRobots.face. Keep the shell and glass transforms
## and both eye nodes intact. WorkerTheme.fit still owns the named ear pair.
func helmet(width: float) -> void:
	var parts: Dictionary = _read(HELMET)
	var head: Node3D = _v._head
	var shell := head.get_child(0) as MeshInstance3D
	var lens := head.get_child(1) as MeshInstance3D
	var ears := head.get_node("EarGuards") as MeshInstance3D
	var light := head.get_child(ears.get_index() + 1) as MeshInstance3D
	_pair(shell, parts["shell"]["paint"])
	_pair(lens, parts["lens"]["glass"])
	# Locker fittings cache the stock ears by theme and size. Keeper and
	# Skimmer have the same size, so leave that shared mount unchanged.
	if _v.theme_id.is_empty():
		_pair(ears, parts["ears"]["forge"])
		ears.scale = Vector3.ONE * width
		ears.material_override = null
	_pair(light, parts["light"]["glow"])
	light.scale = Vector3.ONE * width
	var seal: MeshInstance3D = _v._mi(head, parts["seal"]["forge"][1], null, Vector3.ZERO)
	_pair(seal, parts["seal"]["forge"])
	seal.scale = Vector3(width, shell.scale.y / 0.8, width)
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
