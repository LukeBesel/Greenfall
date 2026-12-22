class_name YardModels
extends RefCounted
## The landing yard's modelled stations (docs/ART_LOG.md, slots 46 and 47): the settlers' workbench
## and the Bot Bay. Each file is a library of parts; this mounts one state of each part, with one
## light far mesh in its place at distance. Lights, power and repair stay YardArt's.
## Part nodes carry the meta "yard_part" (the part's name in the file): YardArt.set_wear and
## set_powered call show_state, which swaps in the part's "Worn" mesh while broken or unlit.

const BENCH: String = "res://assets/yard/workbench.glb"
const BAY: String = "res://assets/yard/bot_bay.glb"
const PATHS: Array[String] = [BENCH, BAY]
## How far away (m) the near parts are drawn: about 70 pixels across on a 1080p screen. On Low
## LOW_K of that.
const BENCH_NEAR_M: float = 30.0
const BAY_NEAR_M: float = 40.0
const LOW_K: float = 0.55
const MARGIN_M: float = 1.5
const LOD_GROUP: StringName = &"yard_model_lod"

## The workbench's moving parts: where they sit fixed and broken (in the bench body's space).
const UPPER_FIXED := Transform3D.IDENTITY
const DRAWER_FIXED := Transform3D(Basis.IDENTITY, Vector3(-0.65, 0.54, 0.0))
static var UPPER_BROKEN := Transform3D(Basis.from_euler(Vector3(-0.32, 0.04, 0.1)), Vector3(0.1, -0.42, -0.2))
static var DRAWER_BROKEN := Transform3D(Basis.from_euler(Vector3(0.5, 0.0, 0.22)), Vector3(-0.62, 0.42, 0.34))

static var _files: Dictionary = {}  # path -> {part name: Mesh}
static var _mats: Dictionary = {}  # surface name and colour -> the one material both files share
static var _bench_far: Dictionary = {}  # fixed? -> Mesh


## Behind the loading screen: waits, drawing frames, for a file its loader thread is still reading.
static func fetch(path: String) -> void:
	if _files.has(path):
		return
	var held: Resource = await BuildBudget.fetch(path)
	_parts(path)
	held = null


static func mesh(path: String, part: String) -> Mesh:
	return _parts(path).get(part) as Mesh


static func _parts(path: String) -> Dictionary:
	if _files.has(path):
		return _files[path]
	var out: Dictionary = {}
	var root: Node = (load(path) as PackedScene).instantiate()
	for n: Node in root.find_children("*", "MeshInstance3D", true, false):
		var m: Mesh = (n as MeshInstance3D).mesh
		for s: int in m.get_surface_count():
			var mat := m.surface_get_material(s) as BaseMaterial3D
			var key: String = "%s %s" % [mat.resource_name, mat.albedo_color.to_html()]
			if not _mats.has(key):
				_mats[key] = mat
			m.surface_set_material(s, _mats[key])
		out[str(n.name)] = m
	root.free()
	_files[path] = out
	return out


# --- Near and far -----------------------------------------------------------------------------------

static func _near(node: MeshInstance3D, near_m: float) -> void:
	node.set_meta("yard_near_m", near_m)
	_ranged(node)


static func _far(parent: Node3D, nm: String, m: Mesh, near_m: float) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = nm
	node.mesh = m
	node.set_meta("yard_far_m", near_m)
	_ranged(node)
	parent.add_child(node)
	return node


static func _ranged(node: MeshInstance3D) -> void:
	node.add_to_group(LOD_GROUP)
	_set_range(node)
	if not Settings.changed.is_connected(_on_settings):
		Settings.changed.connect(_on_settings)


static func _set_range(node: GeometryInstance3D) -> void:
	var k: float = LOW_K if Settings.quality == Settings.Quality.LOW else 1.0
	if node.has_meta("yard_near_m"):
		node.visibility_range_end = float(node.get_meta("yard_near_m")) * k
		node.visibility_range_end_margin = MARGIN_M
	else:
		node.visibility_range_begin = float(node.get_meta("yard_far_m")) * k
		node.visibility_range_begin_margin = MARGIN_M


static func _on_settings() -> void:
	for n: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(LOD_GROUP):
		_set_range(n as GeometryInstance3D)


# --- The workbench ---------------------------------------------------------------------------------

## Puts part `part` of the workbench on `node`.
static func bench_part(node: MeshInstance3D, part: String) -> void:
	node.material_override = null
	node.set_meta("yard_part", part)
	_near(node, BENCH_NEAR_M)
	show_state(node)


static func bench_far(body: MeshInstance3D) -> void:
	_far(body, "BenchFar", _far_bench(true), BENCH_NEAR_M)
	_far_bench(false)  # made now, so the repair itself builds nothing


## The mesh a part shows: `worn` (rusty, unlit) while the bench is broken, or while it has no power.
static func show_state(node: MeshInstance3D) -> void:
	var part: String = str(node.get_meta("yard_part"))
	var worn: bool = bool(node.get_meta("yard_worn", false)) or not bool(node.get_meta("yard_on", false))
	var m: Mesh = mesh(BENCH, part + "Worn") if worn else null
	node.mesh = m if m else mesh(BENCH, part)


## The whole bench as one far mesh, each part where it ends up in that state.
static func _far_bench(ok: bool) -> Mesh:
	if _bench_far.has(ok):
		return _bench_far[ok]
	var rows: Array = [["Body", Transform3D.IDENTITY], ["Upper", UPPER_FIXED if ok else UPPER_BROKEN],
		["Drawer", DRAWER_FIXED if ok else DRAWER_BROKEN], ["Lantern", Transform3D.IDENTITY]]
	var st := SurfaceTool.new()
	for r: Array in rows:
		st.append_from(mesh(BENCH, str(r[0]) + ("Far" if ok else "WornFar")), 0, r[1])
	if not ok:
		st.append_from(mesh(BENCH, "ScrapsFar"), 0, Transform3D.IDENTITY)
	st.set_material(mesh(BENCH, "BodyFar").surface_get_material(0))
	_bench_far[ok] = st.commit()
	return _bench_far[ok]


static func bench_far_state(body: Node, ok: bool) -> void:
	var far := body.get_node_or_null("BenchFar") as MeshInstance3D
	if far:
		far.mesh = _far_bench(ok)


# --- The Bot Bay -----------------------------------------------------------------------------------

## The Bot Bay's meshes and lights under `bay`: [shell, pad]. The shell has power as soon as it
## stands; YardArt.set_powered(pad, on) lights the pad's ring and the build light.
static func bot_bay(bay: Node3D) -> Array[MeshInstance3D]:
	var shell := _bay_part(bay, "BayShell")
	YardArt.kit_light(shell, Vector3(0, 2.1, -0.3), YardArt.WARM, 0.55, 3.8)
	YardArt.kit_light(shell, Vector3(0, 1.9, 0.9), YardArt.WARM, 0.3, 2.2)
	var pad := _bay_part(bay, "BayPad")
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	YardArt.kit_light(pad, Vector3(0, 1.4, 0.1), YardArt.CYAN, 0.9, 3.2)
	var ring := _bay_part(pad, "BayRing")
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.set_meta("yard_shaft", true)
	_far(bay, "BayFar", mesh(BAY, "BayFar"), BAY_NEAR_M)
	YardArt.set_powered(shell, true)
	YardArt.set_powered(pad, false)
	return [shell, pad]


static func _bay_part(parent: Node3D, part: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = part
	node.mesh = mesh(BAY, part)
	_near(node, BAY_NEAR_M)
	parent.add_child(node)
	return node
