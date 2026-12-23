class_name YardModels
extends RefCounted
## The landing yard's modelled stations (docs/ART_LOG.md, slots 46 to 50): the settlers' workbench,
## the Bot Bay, the chest incinerator, the outposts' recharge pad and the signal tower. Each file is
## a library of parts; this mounts one state of each part (its "Low" mesh on Low, where there is
## one), with one light far mesh in its place at distance. Lights, power and repair stay YardArt's.
## Part nodes carry the meta "yard_part" (the part's name in the file): YardArt.set_wear and
## set_powered call show_state, which swaps in the part's "Worn" mesh while broken or unlit.

const BENCH: String = "res://assets/yard/workbench.glb"
const BAY: String = "res://assets/yard/bot_bay.glb"
const BIN: String = "res://assets/yard/incinerator.glb"
const CHARGER: String = "res://assets/yard/charger.glb"
const SIGNAL: String = "res://assets/yard/signal.glb"
const LOCKER: String = "res://assets/yard/locker.glb"
const PATHS: Array[String] = [BENCH, BAY, BIN, CHARGER, SIGNAL, LOCKER, "res://assets/yard/shelter.glb",
	"res://assets/yard/baler.glb", "res://assets/yard/conveyor.glb", "res://assets/yard/conveyor_belt.glb", "res://assets/yard/recycler.glb", "res://assets/yard/fabricator.glb",
	"res://assets/yard/generator.glb", "res://assets/yard/yard_lamp.glb", "res://assets/yard/depot_pad.glb",
	"res://assets/yard/signs.glb", "res://assets/yard/radio_stand.glb", "res://assets/yard/nursery.glb",
	"res://assets/yard/telescope.glb", "res://assets/yard/scrubber.glb", "res://assets/yard/museum.glb", "res://assets/yard/boombox.glb"]
## Machines only one planet has: read behind the loading screen when that planet loads.
const PLANET_PATHS: Dictionary = {
	"ochre": ["res://assets/yard/haul_truck.glb", "res://assets/yard/excavator.glb"],
	"anvil": ["res://assets/yard/reclaimer.glb"],
}
## How far away (m) the near parts are drawn: about 70 pixels across on a 1080p screen. On Low
## LOW_K of that.
const BENCH_NEAR_M: float = 30.0
const BAY_NEAR_M: float = 40.0
const BIN_NEAR_M: float = 30.0
const CHARGER_NEAR_M: float = 28.0
const SIGNAL_NEAR_M: float = 40.0
const MACHINE_NEAR_M: float = 30.0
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
static var _joined: Dictionary = {}  # name -> several parts as one Mesh


## Behind the loading screen: waits, drawing frames, for a file its loader thread is still reading.
static func fetch(path: String) -> void:
	if _files.has(path):
		return
	var held: Resource = await BuildBudget.fetch(path)
	_parts(path)
	held = null


## Behind the loading screen: the joined meshes of every level still to be bought. Joining reads the
## parts back from the graphics card, which would hold up the frame an upgrade is bought in.
static func join_ahead() -> void:
	for path: String in [BIN, CHARGER, SIGNAL]:
		await fetch(path)
	var low: bool = _on_low()
	for l: int in range(int(Later.of("res://automation/trash_bin.gd").level()), 6):
		_bin_body(low, l)
		await BuildBudget.check("yard join")
		_bin_far(l)
		await BuildBudget.check("yard join")
	for i: int in range(1, 5):
		_tower_far(i)
		await BuildBudget.check("yard join")
	_charger_far()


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
		Settings.changed.connect(_on_settings, CONNECT_DEFERRED)  # after LowDetail has put its ranges back


static func _on_low() -> bool:
	return Settings.quality == Settings.Quality.LOW


static func _set_range(node: GeometryInstance3D) -> void:
	var low: bool = _on_low()
	var k: float = LOW_K if low else 1.0
	if node.has_meta("yard_lod"):
		_show_lod(node as MeshInstance3D, low)
	elif node.has_meta("yard_bin"):
		(node as MeshInstance3D).mesh = (node.get_meta("yard_bin") as Callable).call(low)
	elif node.has_meta("yard_part"):
		show_state(node as MeshInstance3D)
	if node.has_meta("yard_on_low"):
		node.visible = bool(node.get_meta("yard_on_low")) == low
	if node.has_meta("yard_near_m"):
		node.visibility_range_end = float(node.get_meta("yard_near_m")) * k
		node.visibility_range_end_margin = MARGIN_M
	else:
		node.visibility_range_begin = float(node.get_meta("yard_far_m")) * k
		node.visibility_range_begin_margin = MARGIN_M


static func _on_settings() -> void:
	for n: Node in (Engine.get_main_loop() as SceneTree).get_nodes_in_group(LOD_GROUP):
		_set_range(n as GeometryInstance3D)


## A near part that shows its "Low" mesh on Low. `live` (surface name -> material): the lamps the
## game drives, whichever mesh is up.
static func _part(parent: Node3D, nm: String, path: String, part: String, near_m: float, live: Dictionary = {}) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = nm
	node.set_meta("yard_lod", [path, part, live])
	_near(node, near_m)
	parent.add_child(node)
	return node


static func _lod_mesh(low: bool, path: String, part: String) -> Mesh:
	var m: Mesh = mesh(path, part + "Low") if low else null
	return m if m else mesh(path, part)


static func _show_lod(node: MeshInstance3D, low: bool) -> void:
	var of: Array = node.get_meta("yard_lod")
	var m: Mesh = _lod_mesh(low, of[0], of[1])
	node.mesh = m if m else mesh(of[0], str(of[1]) + "Low")  # the light sign has no other mesh
	for s: int in node.mesh.get_surface_count():
		node.set_surface_override_material(s, (of[2] as Dictionary).get(node.mesh.surface_get_material(s).resource_name) as Material)
	if node.has_meta("yard_lamps"):
		show_lamps(node)


## Several parts of one file as one mesh, a surface for each material. `rows`: [part, where].
static func _join(key: String, path: String, rows: Array) -> Mesh:
	if _joined.has(key):
		return _joined[key]
	var tools: Dictionary = {}  # Material -> SurfaceTool
	for r: Array in rows:
		var m: Mesh = mesh(path, r[0])
		for s: int in m.get_surface_count():
			var mat: Material = m.surface_get_material(s)
			if not tools.has(mat):
				tools[mat] = SurfaceTool.new()
			(tools[mat] as SurfaceTool).append_from(MeshData.source(m), s, r[1])
	var out := ArrayMesh.new()
	for mat: Material in tools:
		(tools[mat] as SurfaceTool).set_material(mat)
		# Packed as the files' own meshes are: another vertex format is another pipeline to compile,
		# a freeze of half a second on the first frame that shows it.
		(tools[mat] as SurfaceTool).commit(out, Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
	_joined[key] = out
	return out


# --- Machines made with tools/yard_build (docs/ART_PIPELINE.md) --------------------------------------

## Part `part` of the file `path` under `parent`: its Low mesh on Low and, where the file has one,
## its Far mesh at distance (a child, so it follows a part that moves). YardArt.set_powered lights
## its "Lamp" and "Pilot" surfaces; they start dark.
static func machine(parent: Node3D, path: String, part: String, near_m: float = MACHINE_NEAR_M) -> MeshInstance3D:
	var node := _part(parent, part, path, part, near_m)
	node.set_meta("yard_lamps", true)
	show_lamps(node)
	var far: Mesh = mesh(path, part + "Far")
	if far:
		var f := _far(node, part + "Far", far, near_m)
		f.set_meta("yard_lamps", true)
		show_lamps(f)
	return node


## Lamps and pilot lights follow the meta "yard_on"; without power they are the lens, unlit.
static func show_lamps(node: MeshInstance3D) -> void:
	var on: bool = bool(node.get_meta("yard_on", false))
	for s: int in node.mesh.get_surface_count():
		var mat := node.mesh.surface_get_material(s) as BaseMaterial3D
		if mat.resource_name == "Lamp" or mat.resource_name == "Pilot":
			node.set_surface_override_material(s, null if on else _unlit(mat))


static func _unlit(lit: BaseMaterial3D) -> Material:
	var key: String = "unlit " + lit.resource_name
	if not _mats.has(key):
		var m := lit.duplicate() as BaseMaterial3D
		m.emission_enabled = false
		m.albedo_color = Color(0.22, 0.2, 0.18)
		_mats[key] = m
	return _mats[key]


## The Locker (systems/camp/locker_cabinet.gd, far yards): built by the player, so always lit.
static func locker(parent: Node3D) -> MeshInstance3D:
	var body := machine(parent, LOCKER, "Locker")
	body.name = "LockerBody"
	YardArt.kit_light(body, Vector3(0, 1.4, 0.7), YardArt.WARM, 0.25, 1.8)
	YardArt.set_powered(body, true)
	return body


# --- The workbench ---------------------------------------------------------------------------------

## Puts part `part` of the workbench on `node`.
static func bench_part(node: MeshInstance3D, part: String) -> void:
	node.material_override = null
	node.set_meta("yard_part", part)
	_near(node, BENCH_NEAR_M)


static func bench_far(body: MeshInstance3D) -> void:
	_far(body, "BenchFar", _far_bench(true), BENCH_NEAR_M)
	_far_bench(false)  # made now, so the repair itself builds nothing


## The mesh a part shows, its light one on Low: `worn` (rusty, unlit) while the bench is broken, or while it has no power.
static func show_state(node: MeshInstance3D) -> void:
	var part: String = str(node.get_meta("yard_part"))
	var worn: bool = bool(node.get_meta("yard_worn", false)) or not bool(node.get_meta("yard_on", false))
	if worn and mesh(BENCH, part + "Worn"):
		part += "Worn"
	node.mesh = _lod_mesh(_on_low(), BENCH, part)


## The whole bench as one far mesh, each part where it ends up in that state.
static func _far_bench(ok: bool) -> Mesh:
	var end: String = "Far" if ok else "WornFar"
	var rows: Array = [["Body" + end, Transform3D.IDENTITY], ["Upper" + end, UPPER_FIXED if ok else UPPER_BROKEN],
		["Drawer" + end, DRAWER_FIXED if ok else DRAWER_BROKEN], ["Lantern" + end, Transform3D.IDENTITY]]
	if not ok:
		rows.append(["ScrapsFar", Transform3D.IDENTITY])
	return _join("bench " + end, BENCH, rows)


static func bench_far_state(body: Node, ok: bool) -> void:
	var far := body.get_node_or_null("BenchFar") as MeshInstance3D
	if far:
		far.mesh = _far_bench(ok)


# --- The Bot Bay -----------------------------------------------------------------------------------

## The Bot Bay's meshes and lights under `bay`: [shell, pad]. The shell has power as soon as it
## stands; YardArt.set_powered(pad, on) lights the pad's ring and the build light.
static func bot_bay(bay: Node3D) -> Array[MeshInstance3D]:
	var shell := _part(bay, "BayShell", BAY, "BayShell", BAY_NEAR_M)
	YardArt.kit_light(shell, Vector3(0, 2.1, -0.3), YardArt.WARM, 0.55, 3.8)
	YardArt.kit_light(shell, Vector3(0, 1.9, 0.9), YardArt.WARM, 0.3, 2.2)
	var pad := _part(bay, "BayPad", BAY, "BayPad", BAY_NEAR_M)
	pad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	YardArt.kit_light(pad, Vector3(0, 1.4, 0.1), YardArt.CYAN, 0.9, 3.2)
	var ring := _part(pad, "BayRing", BAY, "BayRing", BAY_NEAR_M)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.set_meta("yard_shaft", true)
	_far(bay, "BayFar", mesh(BAY, "BayFar"), BAY_NEAR_M)
	YardArt.set_powered(shell, true)
	YardArt.set_powered(pad, false)
	return [shell, pad]


# --- The chest incinerator (automation/depot.gd) ------------------------------------------------------

const RAM_REST := Vector3(0, 1.95, 0)


## Level `l` (1 to 5) under `root`: Body, Induction (`flux` lights it), Hearth (`fire`) and, from
## level 4, the Ram, which is returned.
static func incinerator(root: Node3D, l: int, flux: Material, fire: Material) -> MeshInstance3D:
	_bin_mesh(root, "Body", _bin_body.bind(l), null)
	_bin_mesh(root, "Induction", _lod_mesh.bind(BIN, "bin_induction_l%d" % mini(l, 5) if l >= 2 else "bin_induction_core"), flux)
	_bin_mesh(root, "Hearth", _lod_mesh.bind(BIN, "bin_hearth_twin" if l >= 2 else "bin_hearth_core"), fire)
	_far(root, "BinFar", _bin_far(l), BIN_NEAR_M)
	if l < 4:
		return null
	var ram := _bin_mesh(root, "Ram", _lod_mesh.bind(BIN, "bin_ram"), null)
	ram.position = RAM_REST
	return ram


static func _bin_body(low: bool, l: int) -> Mesh:
	var end: String = "Low" if low else ""
	if l < 2:
		return mesh(BIN, "bin_body_core" + end)
	var paint: String = "cream" if l >= 5 else "teal"
	var rows: Array = [["bin_body_twin" + end, Transform3D.IDENTITY], ["bin_shell_" + paint + end, Transform3D.IDENTITY]]
	if l >= 4:
		rows.append(["bin_press_" + paint + end, Transform3D.IDENTITY])
	return _join("bin %s %s %s" % [paint, l >= 4, end], BIN, rows)


static func _bin_far(l: int) -> Mesh:
	var paint: String = "core" if l < 2 else ("cream" if l >= 5 else "teal")
	if l < 4:
		return mesh(BIN, "bin_far_" + paint)
	return _join("bin far " + paint, BIN, [["bin_far_" + paint, Transform3D.IDENTITY],
		["bin_press_%s_far" % paint, Transform3D.IDENTITY], ["bin_ram_far", Transform3D(Basis.IDENTITY, RAM_REST)]])


## `pick`: called with whether the game is on Low, returns the mesh to show.
static func _bin_mesh(root: Node3D, nm: String, pick: Callable, glow: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = nm
	node.set_meta("yard_bin", pick)
	if glow:
		node.material_override = glow
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_near(node, BIN_NEAR_M)
	root.add_child(node)
	return node


# --- The recharge pad (automation/outpost.gd) ---------------------------------------------------------

const POST_AT := Vector3(1.4, 0, -0.3)
const TIP_AT := Vector3(1.4, 1.6, -0.3)


## The deck, the coil post and its beacon under `root`. Three nodes: PropColliders.fit gives the post
## its cylinder and leaves the low deck clear to walk on. `flux` pulses, `beacon` stays lit.
static func charger(root: Node3D, flux: Material, beacon: Material) -> void:
	var live: Dictionary = {"Flux": flux, "Element": beacon}
	_part(root, "ChargerDeck", CHARGER, "ChargerDeck", CHARGER_NEAR_M, live)
	_part(root, "ChargerPost", CHARGER, "ChargerPost", CHARGER_NEAR_M, live).position = POST_AT
	_part(root, "ChargerTip", CHARGER, "ChargerTip", CHARGER_NEAR_M, live).position = TIP_AT
	_far(root, "ChargerFar", _charger_far(), CHARGER_NEAR_M)


static func _charger_far() -> Mesh:
	return _join("charger far", CHARGER, [["ChargerDeckFar", Transform3D.IDENTITY],
		["ChargerPostFar", Transform3D(Basis.IDENTITY, POST_AT)], ["ChargerTipFar", Transform3D(Basis.IDENTITY, TIP_AT)]])


# --- The signal tower (story/signal_tower.gd) ---------------------------------------------------------

const TIP_Y: Array[float] = [3.565, 4.765, 5.965, 7.365]
const MARK_M: float = 0.42  # the light signs' width in the file


## The mast of tier `t` (1 to 4) and where its live beacon goes: [Mast, Vector3].
static func signal_tower(t: int) -> Array:
	var i: int = clampi(t, 1, 4)
	var root := Node3D.new()
	root.name = "Mast"
	_part(root, "Tower", SIGNAL, "Signal%d" % i, SIGNAL_NEAR_M)
	YardArt.kit_light(root, Vector3(0, TIP_Y[i - 1] - (0.8 if i == 4 else 0.6), 0.4), YardArt.CYAN, 0.3, 2.0)
	# [v6yard] The picture sign (a mast and its waves) on the cabinet: data/machine_art.json.
	if bool(MachineArt.sign_def("signal_tower")["show"]):
		var at := _mark_at()
		var k := YardArt.Kit.new()
		MachineArt.put_sign(k, "signal_tower", at.origin, Vector3.ZERO, true)
		var full: MeshInstance3D = k.mi(0.12, "Sign")
		full.set_meta("yard_on_low", false)
		_near(full, SIGNAL_NEAR_M)
		root.add_child(full)
		var light := _part(root, "SignLow", SIGNAL, "SignalMark", SIGNAL_NEAR_M)
		light.transform = at
		light.set_meta("yard_on_low", true)
		_set_range(light)
	_far(root, "TowerFar", _tower_far(i), SIGNAL_NEAR_M)
	return [root, Vector3(0, TIP_Y[i - 1], 0)]


static func _mark_at() -> Transform3D:
	var size: float = float(MachineArt.sign_def("signal_tower")["size"])
	return Transform3D(Basis.from_scale(Vector3.ONE * size / MARK_M), Vector3(0, 1.18 + size * 0.5, 0.56))


static func _tower_far(i: int) -> Mesh:
	var rows: Array = [["Signal%dFar" % i, Transform3D.IDENTITY]]
	if bool(MachineArt.sign_def("signal_tower")["show"]):
		rows.append(["SignalMarkFar", _mark_at()])
	return _join("signal far %d" % i, SIGNAL, rows)
