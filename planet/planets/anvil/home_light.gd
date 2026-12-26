extends Node3D
## The home light: the end of Anvil's story (docs/planets/ANVIL_CHAPTERS.md, route.json steps with
## "trail": "cast"). In a casting yard beside The Pour Lumi makes five rings, one from each planet's
## metal, sets them on a mast and lights a lamp the Cradle can steer by.
##
## This is the foreman: it finds the ground for the yard, puts Lumi at the machine the work needs now
## and counts. The machines only play their own part: cast_crane.gd (load, lift), cast_furnace.gd
## (heat), cast_ladle.gd (pour, cool). A ring counts four: 1 loaded, 2 melted, 3 poured, 4 on the mast.
## Then its planet answers, in WREN's words and a sound. The last scene is light_scene.gd.
##
## Saved: GameState.flags[STATE] = {"at": the yard's place, "covers": "010", "job": "copper:heat" and
## "mach": what that machine keeps, "sat": Lumi is at it, "poured", "open": the mould, "lamp", "lit"}.
## Numbers: light.json. Texts: light_words.gd.

const Trail := preload("res://planet/planets/anvil/foundry_trail.gd")
const Words := preload("res://planet/planets/anvil/light_words.gd")
const CONFIG: String = "res://planet/planets/anvil/light.json"
const PROPS: String = "res://planet/planets/anvil/cast_props.gd"
const FILM: String = "res://planet/planets/anvil/light_scene.gd"
const MACHINES: Dictionary = {
	"crane": "res://planet/planets/anvil/cast_crane.gd",
	"furnace": "res://planet/planets/anvil/cast_furnace.gd",
	"ladle": "res://planet/planets/anvil/cast_ladle.gd",
}
const STATE: String = "anvil_light"
const FIRST_STEP: String = "anvil_light_yard"
const SITE: int = 7                              # The Pour
const NEAR_STEPS: int = 3                        # the yard is there from the flight to The Pour on
const HALF := Vector2(22.0, 15.0)                # of the yard
const PARTS: Array[String] = ["copper", "glass", "bronze", "cold", "steel"]
const COVERS: Array[String] = ["crane", "furnace", "mould"]
const KINDS: Dictionary = {"load": "crane", "heat": "furnace", "pour": "ladle", "cool": "ladle", "lift": "crane", "lamp": "crane"}
const MOULD := Vector3(8.0, 0.0, 0.0)
## What Lumi can't walk through: [middle of the foot, size], in the yard; and on the crane's bridge.
const SOLID: Array[Array] = [
	[Vector3(-3.0, 0.0, -4.0), Vector3(3.2, 5.0, 3.2)], [Vector3(-6.0, 0.0, -3.5), Vector3(1.7, 1.8, 1.9)],
	[Vector3(-3.0, 0.0, -7.4), Vector3(1.2, 1.2, 3.6)], [Vector3(-3.0, 0.0, -12.6), Vector3(2.3, 6.0, 2.3)],
	[Vector3(-0.25, 0.0, -1.95), Vector3(0.6, 3.6, 0.5)], [Vector3(8.0, 0.0, 0.0), Vector3(4.6, 0.7, 4.6)],
	[Vector3(17.0, 0.0, 0.0), Vector3(1.9, 6.0, 1.9)], [Vector3(-14.0, 0.0, -4.6), Vector3(8.0, 1.3, 1.6)],
	[Vector3(-14.0, 0.0, 4.6), Vector3(8.0, 1.3, 1.6)], [Vector3(8.0, 0.0, -12.5), Vector3(9.4, 1.4, 3.6)],
	[Vector3(14.6, 0.0, 11.6), Vector3(2.4, 1.1, 1.1)], [Vector3(18.9, 0.0, 5.6), Vector3(1.1, 6.0, 1.1)],
]
const SOLID_BRIDGE: Array[Array] = [[Vector3(0.0, 0.0, 8.9), Vector3(3.7, 3.8, 1.9)], [Vector3(0.0, 0.0, -9.0), Vector3(4.6, 3.8, 0.5)]]
const RING_Y: float = 0.4                        # the ring's middle in the sand
const LAMP_AT := Vector3(8.0, 0.0, 5.2)          # the lamp waits before the moulds
const MAST := Vector3(17.0, 0.0, 0.0)
const LENS_M: float = 1.0                        # the lamp's lens over its foot
const USE_M: float = 3.0
const POLL_S: float = 0.4
const SHOW_M: float = 900.0                      # further off only the light itself is drawn
const SAT_M: float = 60.0                        # saved at a machine, he is within this of the yard's middle
const LIP_M: float = 0.06                        # the slab stands this much over the highest ground
const HEX_M: float = 6.0                         # a hex whose middle is this near is under the yard too

var trail: Trail
var cfg: Dictionary = {}
var props: GDScript
var yard: Node3D
var mast: Node3D
var rings: Array[Node3D] = []
var machines: Dictionary = {}                    # "crane" -> its node
var busy: bool = false                           # a film, or Lumi is just stepping off

var _state: Dictionary = {}
var _wait: float = 0.0
var _waited: float = 0.0
var _keep_t: float = 0.0
var _anchors: Dictionary = {}                    # "crane" -> where E is pressed
var _covers: Array[Node3D] = []
var _begun: String = ""                          # the job its machine has now
var _lift: Node3D                                # the finished ring, or the lamp, for the crane's hook
var _ring_k := PackedFloat32Array([0, 0, 0, 0, 0])
var _ring_tw: Dictionary = {}                    # ring -> the tween it warms or fades by
var _light: Node3D
var _lamp: Node3D
var _lamp_light: OmniLight3D
var _halo: MeshInstance3D
var _beam: MeshInstance3D
var _beam_mat: StandardMaterial3D
var _halo_mat: StandardMaterial3D
var _white: float = 0.0


func setup(p_trail: Trail) -> void:
	name = "HomeLight"
	trail = p_trail
	trail.seat.left.connect(_on_left)
	cfg = JSON.parse_string(FileAccess.get_file_as_string(CONFIG))
	props = load(PROPS)
	_state = GameState.flags.get(STATE, {})
	_state["covers"] = str(_state.get("covers", "")).rpad(COVERS.size(), "0")
	if int(GameState.stats.get("anvil_light_open", 0)) >= COVERS.size():
		_state["covers"] = "111"
	if _state.has("at"):
		_reserve()


## Whether the story has come near enough for the yard to be there.
func near_story() -> bool:
	return _state.has("at") or trail.steps_until(FIRST_STEP) <= NEAR_STEPS


func _keep() -> void:
	GameState.flags[STATE] = _state


# --- The ground ----------------------------------------------------------------------------------

## Looks for the yard's place once Lumi is at The Pour and what that base lays out itself is there:
## the slag gates of its own job may lie anywhere round it.
func _find_ground() -> void:
	var sites: OrbitSites = OrbitSites.of(trail.world)
	if sites.purpose.site != SITE or sites.sm.prefab(SITE) == null or not sites.sm.prefab(SITE).is_built:
		return
	_waited += POLL_S
	if not HubPlan.job_peek(SITE, "gates").get("spots") is Array and _waited < float(cfg["place"]["wait_s"]):
		return
	var lumi: Vector3 = (trail.world.get("patch") as Node3D).global_position
	var pad: Transform3D = sites.sm.sites[SITE]["transform"]
	var spot: Dictionary = pick_ground(pad, trail.ctx["terrain"], trail.ctx["grid"], trail.ctx["cells"], _taken(), cfg["place"], lumi)
	if spot.is_empty():
		return
	var xf: Transform3D = spot["xf"]
	_state["at"] = [xf.origin.x, xf.origin.y, xf.origin.z, xf.basis.z.x, xf.basis.z.y, xf.basis.z.z, xf.basis.y.x, xf.basis.y.y, xf.basis.y.z]
	_keep()
	print("[home light] the yard stands %.0f m from The Pour, ground even to %.2f m" % [xf.origin.distance_to(pad.origin), spot["uneven"]])
	_reserve()
	_clear_ground(sites)


## Where something stands already that must stay free: slag gates, finds, whatever takes E.
func _taken() -> PackedVector3Array:
	var out := PackedVector3Array()
	for s: Array in HubPlan.job_peek(SITE, "gates").get("spots", []):
		out.append(Vector3(float(s[0]), float(s[1]), float(s[2])))
	for e: Dictionary in (trail.world.get("interactables") as Interactables)._items:
		if is_instance_valid(e["node"]) and (e["node"] as Node3D).is_inside_tree():
			out.append((e["node"] as Node3D).global_position)
	return out


## The best level place round a base: {"xf", "uneven"}, {} when there is none. The yard's open side
## (+Z) looks at the base. `lumi`: not where he stands.
static func pick_ground(pad: Transform3D, terrain: SphereTerrain, grid: SphereGrid, cells: SphereCells, taken: PackedVector3Array, how: Dictionary, lumi := Vector3.INF) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = INF
	var turns: int = int(how["turns"])
	var gate: float = float(how["gate_m"])
	for strict: bool in [true, false]:  # a yard over an old gate is better than no yard
		for t: int in turns:
			var out: Vector3 = Vector3(sin(TAU * t / turns), 0.0, cos(TAU * t / turns))
			var m: float = float(how["from"])
			while m <= float(how["to"]):
				var up: Vector3 = pad.basis.y
				var z: Vector3 = -(pad.basis * out)
				var xf := Transform3D(Basis(up.cross(z), up, z), pad * (out * m))
				m += float(how["step"])
				if lumi != Vector3.INF and lumi.distance_to(xf.origin) < float(how["apart_m"]):
					continue
				var inv: Transform3D = xf.affine_inverse()
				var free: bool = true
				for p: Vector3 in taken if strict else PackedVector3Array():
					var q: Vector3 = inv * p
					if absf(q.x) < HALF.x + gate and absf(q.z) < HALF.y + gate:
						free = false
						break
				if not free:
					continue
				var low: float = INF
				var high: float = -INF
				var c: int = grid.cell_at(xf.origin.normalized())
				for ix: int in range(-4, 5):
					for iz: int in range(-3, 4):
						var d: Vector3 = (xf * Vector3((HALF.x + 1.0) * ix / 4.0, 0.0, (HALF.y + 1.0) * iz / 3.0)).normalized()
						c = grid.cell_at_from(d, c)
						free = free and cells.state[c] != OrbitPlanet.WATER
						var h: float = (inv * terrain.ground(d)).y
						low = minf(low, h)
						high = maxf(high, h)
				var score: float = (high - low) * 10.0 + (m - float(how["from"])) * 0.1
				if free and high - low <= float(how["uneven"]) and score < best_score:
					best_score = score
					best = {"xf": xf.translated_local(Vector3(0.0, high + LIP_M, 0.0)), "uneven": high - low}
		if not best.is_empty():
			break
	return best


func place() -> Transform3D:
	var a: Array = _state["at"]
	var up := Vector3(float(a[6]), float(a[7]), float(a[8]))
	var z := Vector3(float(a[3]), float(a[4]), float(a[5]))
	return Transform3D(Basis(up.cross(z), up, z).orthonormalized(), Vector3(float(a[0]), float(a[1]), float(a[2])))


## Junk and plants keep off the yard. Soft: Lumi and the robots walk there.
func _reserve() -> void:
	var keep: YardKeepOut = trail.ctx["keep_out"]
	if keep != null:
		keep.add_world("anvil_home_light", [[place(), Rect2(-HALF, HALF * 2.0)]], true)


## The hexes under it become the base's own ground: not cleaned by anyone, not counted, not paid.
func _clear_ground(sites: OrbitSites) -> void:
	var grid: SphereGrid = trail.ctx["grid"]
	var cells: SphereCells = trail.ctx["cells"]
	var inv: Transform3D = place().affine_inverse()
	for c: int in grid.cells_within(place().origin.normalized(), HALF.length() + HEX_M * 2.0):
		var q: Vector3 = inv * (trail.ctx["terrain"] as SphereTerrain).ground(grid.centers[c])
		if absf(q.x) < HALF.x + HEX_M and absf(q.z) < HALF.y + HEX_M and cells.state[c] != OrbitPlanet.WATER and not cells.has_flag(c, SphereCells.F_HUB):
			sites.sm._clear_cell(c)


func _sweep_ground() -> void:
	var changed: PackedInt32Array = (trail.world.get("field") as SphereField).clear_piles_near(place().origin, HALF.length())
	var view: Object = trail.world.get("view")
	if view != null and view.has_method("piles_changed"):
		for c: int in changed:
			view.call("piles_changed", c)
	OrbitSites.of(trail.world).sweep_ground(place().origin, HALF.length() + HEX_M)


# --- The yard ------------------------------------------------------------------------------------

func _build() -> void:
	_sweep_ground()
	yard = Node3D.new()
	yard.name = "CastingYard"
	add_child(yard)
	yard.global_transform = place()
	yard.add_child(props.call("yard_slab"))
	yard.add_child(props.call("clutter"))
	_build_floor()
	mast = props.call("mast")
	mast.position = MAST
	yard.add_child(mast)
	for i: int in PARTS.size():
		var ring: Node3D = props.call("ring", PARTS[i])
		mast.get_node("Ring%d" % i).add_child(ring)
		rings.append(ring)
	for key: String in MACHINES:
		var machine: Node3D = (load(str(MACHINES[key])) as GDScript).new()
		machine.name = key.capitalize()
		machine.call("setup", yard, trail.seat, props)
		machine.connect("finished", _on_finished)
		machines[key] = machine
	_solid(_bridge(), SOLID_BRIDGE)
	_build_light()
	var use: Interactables = trail.world.get("interactables") as Interactables
	for key: String in cfg["stand"]:
		var at := Node3D.new()
		at.name = "Use_" + key
		yard.add_child(at)
		at.global_position = _stand_at(key)
		_anchors[key] = at
		var words: String = "cover" if key.begins_with("cover") else key
		use.mark_build(use.register(at, USE_M, _prompt.bind(words), _use.bind(key), _wanted.bind(key)), true)
	for i: int in COVERS.size():
		var cover: Node3D
		if str(_state["covers"])[i] == "0":
			cover = props.call("cover", COVERS[i])  # it knows its own place
			yard.add_child(cover)
			if i == 0:  # over the cab, wherever the crane is parked
				cover.position.x = _bridge().position.x
		_covers.append(cover)
	_show_rings()
	var now: String = str(_step().get("part"))
	if now == "yard":  # the first mould waits under its cloth
		_set_mould(PARTS[0])
	elif PARTS.has(now):
		_set_mould(now)
		if bool(_state.get("open", false)):
			_lid(1.0)
	_prepare()
	_beside_the_machine()


## Saved at a machine: he stands beside it now. Not when he is far off, as a save from before 25 December 2026 may
## have it: the rocket had taken him out of the seat, and coming back within SHOW_M he was pulled to the yard.
func _beside_the_machine() -> void:
	var sat: bool = bool(_state.get("sat", false))
	_state["sat"] = false
	if sat and (trail.world.get("patch") as Node3D).global_position.distance_to(yard.global_position) < SAT_M:
		_step_off(_job_kind())


func _stand_at(key: String) -> Vector3:
	var a: Array = cfg["stand"][key]
	return yard.global_transform * Vector3(float(a[0]), 0.0, float(a[1]))


func _bridge() -> Node3D:
	return (machines["crane"] as Node3D).find_child("Bridge", true, false) as Node3D


## The slab can be walked onto from every side: its solid part slopes down into the ground all round.
func _build_floor() -> void:
	var points := PackedVector3Array()
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			points.append(Vector3(x * HALF.x, 0.0, z * HALF.y))
			points.append(Vector3(x * (HALF.x + 3.0), -1.2, z * (HALF.y + 3.0)))
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var hold := CollisionShape3D.new()
	hold.shape = shape
	var body := StaticBody3D.new()
	body.name = "Floor"
	body.collision_layer = PhysLayers.WORLD
	body.collision_mask = 0
	body.add_child(hold)
	yard.add_child(body)
	_solid(yard, SOLID)


func _solid(on: Node3D, boxes: Array[Array]) -> void:
	var body := AnimatableBody3D.new()
	body.name = "Solid"
	body.sync_to_physics = false
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	for b: Array in boxes:
		var size: Vector3 = b[1]
		var box := BoxShape3D.new()
		box.size = size
		var hold := CollisionShape3D.new()
		hold.shape = box
		hold.position = (b[0] as Vector3) + Vector3(0.0, size.y * 0.5, 0.0)
		body.add_child(hold)
	on.add_child(body)


func _show_rings() -> void:
	for i: int in rings.size():
		rings[i].visible = _count(i) >= 4


## Several times a second: the yard comes when the story is near, and the next machine is made ready.
func _process(delta: float) -> void:
	if trail == null or trail.world == null:
		return
	if yard != null:
		_work(delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = POLL_S
	if yard == null:
		if not near_story():
			return
		if not _state.has("at"):
			_find_ground()
		elif (trail.world.get("patch") as Node3D).global_position.distance_to(place().origin) < SHOW_M or bool(_state.get("lit", false)):
			_build()
		return
	yard.visible = trail.seat.taken() or (trail.world.get("patch") as Node3D).global_position.distance_to(yard.global_position) < SHOW_M
	_tend_light()
	for key: String in ["crane", "cover0"]:  # the cab goes with the bridge
		var at: Node3D = _anchors[key]
		at.position.x = _bridge().position.x
	if not trail.seat.taken() and not busy:
		_prepare()


# --- What there is to do ---------------------------------------------------------------------------

func _step() -> Dictionary:
	return trail.step_of("cast")


func _count(ring: int) -> int:
	return int(GameState.stats.get("anvil_light_r%d" % (ring + 1), 0))


## The job of a machine that is due now ("" = none: a cover, the mould or the switch comes first).
func _job_kind() -> String:
	var part: String = str(_step().get("part"))
	var i: int = PARTS.find(part)
	if part == "on":
		return "" if bool(_state.get("lamp", false)) else "lamp"
	if i < 0:
		return ""
	match _count(i):
		0:
			return "load"
		1:
			return "heat"
		2:
			return "cool" if bool(_state.get("poured", false)) else "pour"
		3:
			return "lift" if bool(_state.get("open", false)) else ""
	return ""


## Where E is pressed next: a key of light.json "stand" ("" = nowhere).
func _thing() -> String:
	if busy or yard == null:
		return ""
	match str(_step().get("part", "")):
		"":
			return ""
		"yard":
			return _nearest_cover()
	var kind: String = _job_kind()
	if kind == "cool":
		return "vents"
	if kind != "":
		return str(KINDS[kind])
	if str(_step().get("part")) == "on":
		return "" if _is_lit() else "switch"  # the card keeps the step a moment after the film
	return "mould"


func _nearest_cover() -> String:
	var lumi: Vector3 = (trail.world.get("patch") as Node3D).global_position
	var best: String = ""
	for i: int in COVERS.size():
		var key: String = "cover%d" % i
		if str(_state["covers"])[i] == "0" and (best == "" or _at(key).distance_to(lumi) < _at(best).distance_to(lumi)):
			best = key
	return best


func _at(key: String) -> Vector3:
	return (_anchors[key] as Node3D).global_position


func _wanted(key: String) -> bool:
	if trail.seat.taken():
		return false
	if key.begins_with("cover"):
		return not busy and str(_step().get("part")) == "yard" and str(_state["covers"])[int(key.right(1))] == "0"
	return _thing() == key


func _prompt(words: String) -> String:
	return tr(str(Words.PROMPTS[words])) % "E"


func _use(key: String) -> void:
	if not _wanted(key):
		return
	match key:
		"mould":
			_open_mould()
		"switch":
			_throw_switch()
		_:
			if key.begins_with("cover"):
				_pull_cover(int(key.right(1)))
			else:
				_sit()


# --- Covers, mould, switch ---------------------------------------------------------------------------

func _pull_cover(i: int) -> void:
	var bits: String = _state["covers"]
	bits[i] = "1"
	_state["covers"] = bits
	_keep()
	var cover: Node3D = _covers[i]
	Audio.play("sweep", 0.7, -3.0)
	cover.create_tween().tween_method(func(k: float) -> void: props.call("set_slip", cover, k), 0.0, 1.0, 1.7).set_trans(Tween.TRANS_SINE)
	GameState.stats["anvil_light_open"] = bits.count("1")
	if bits.count("1") == COVERS.size():
		_say(tr(Words.OPENED))


func _say(text: String, cue: Callable = Callable()) -> void:
	var wren: Object = trail.world.get("wren")
	if wren != null:
		wren.call("speak", text, 2, false, Callable(), cue)


func _open_mould() -> void:
	busy = true
	_state["open"] = true
	_keep()
	_prepare()  # the ring lies in the sand, under the lid
	Audio.play("an_light_mould_hiss")
	var tw: Tween = create_tween()
	tw.tween_method(_lid, 0.0, 1.0, 1.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	Audio.play("an_light_ring_set")
	busy = false


## What stands on the moulding floor for a ring: its mould, empty, poured, or with the ring lying loose.
func _set_mould(part: String) -> void:
	var ring: Dictionary = cfg["rings"][part]
	var job: Dictionary = (ring["cool"] if ring.has("cool") and _count(PARTS.find(part)) >= 3 else ring["pour"] as Dictionary).duplicate()
	job["metal"] = part
	machines["ladle"].call("set_mould", job, _count(PARTS.find(part)) >= 3)


## The lid swings up on its front edge (1) and stays there, leaning back.
func _lid(k: float) -> void:
	var mould: Node3D = (machines["ladle"] as Node3D).get("mould")
	var lid: Node3D = mould.get_node("Lid")
	if not lid.has_meta("shut"):
		lid.set_meta("shut", lid.position)
	var shut: Vector3 = lid.get_meta("shut")
	var edge := Vector3(0.0, 0.5, float(mould.get_meta("r")) + 0.36)
	var turn := Basis(Vector3.RIGHT, 1.7 * k)
	lid.visible = true
	lid.transform = Transform3D(turn, shut + edge - turn * edge)


func _throw_switch() -> void:
	busy = true
	Audio.play("an_train_lever")
	mast.create_tween().tween_method(func(k: float) -> void: props.call("set_switch", mast, k), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if not await trail.stage_free(self, 0.9):
		props.call("set_switch", mast, 0.0)  # it waits for him
		busy = false
		return
	var film: Node = (load(FILM) as GDScript).new()
	add_child(film)
	await film.call("play", self)
	film.queue_free()
	_state["lit"] = true
	_state["job"] = ""
	_keep()
	light_up(1.0)
	GameState.stats["anvil_light_lit"] = 1
	EventBus.toast.emit(tr(Words.LIT), "reward")
	busy = false


# --- At a machine ---------------------------------------------------------------------------------------

func _machine() -> Node3D:
	return machines.get(str(KINDS.get(_begun.get_slice(":", 1), ""))) as Node3D


## Gives the machine that is due its job, as it was left.
func _prepare() -> void:
	var kind: String = _job_kind()
	var job: String = "%s:%s" % [_step().get("part"), kind]
	if kind == "" or job == _begun:
		return
	_begun = job
	if kind == "lift":
		machines["ladle"].call("empty_mould")
	var part: String = str(_step()["part"])
	var def: Dictionary = {}
	if kind in ["lift", "lamp"]:
		_lift = props.call("lamp") if kind == "lamp" else props.call("ring", part)
		yard.add_child(_lift)
		_lift.position = (MOULD + Vector3(0.0, RING_Y, 0.0)) if kind == "lift" else LAMP_AT
		def = {"lift": _lift, "to": "mast", "seat": "LampSeat" if kind == "lamp" else "Ring%d" % PARTS.find(part)}
	else:
		def = (cfg["rings"][part][kind] as Dictionary).duplicate(true)
		def["metal"] = part
		if kind == "load":
			def["to"] = "furnace"
	_machine().call("begin", def)
	if str(_state.get("job", "")) == job and not (_state.get("mach", {}) as Dictionary).is_empty():
		_machine().call("from_state", _state["mach"])
	else:
		_state["job"] = job
		_state["mach"] = {}


func _sit() -> void:
	_prepare()
	var machine: Node3D = _machine()
	if _job_kind() == "load":  # out of sight: the next ring's own mould
		_set_mould(str(_step()["part"]))
	Audio.play("an_train_sit")
	trail.seat.sit(machine, machine.call("view"))
	_state["sat"] = true
	for cover: Node3D in _covers:  # the cloths are folded away while he climbs up
		if is_instance_valid(cover):
			cover.queue_free()
	_keep()


func _work(delta: float) -> void:
	if not trail.seat.taken() or trail.seat.machine != _machine() or busy:
		return
	if trail.seat.pressed("drop"):
		_step_off(_job_kind())
		return
	trail.seat.machine.call("tick", delta)
	_keep_t -= delta
	if _keep_t <= 0.0 and not busy:
		_keep_t = 0.25
		_state["mach"] = trail.seat.machine.call("to_state")


func _step_off(kind: String) -> void:
	_state["sat"] = false
	var key: String = "vents" if kind == "cool" else str(KINDS.get(kind, "mould"))
	var at: Vector3 = _at(key)
	if key == "crane":
		at = yard.global_transform * Vector3(_bridge().position.x, 0.0, float(cfg["stand"][key][1]))
	var fwd: Vector3 = -yard.global_basis.z
	if trail.seat.taken():
		_state["mach"] = trail.seat.machine.call("to_state")
		trail.seat.stand(at, fwd)
	else:
		(trail.world.get("patch") as Patch).place_on_sphere(at, fwd)
	_keep()


## He is out of the seat, whoever took him: the rocket does so without a word to the machine.
func _on_left() -> void:
	_state["sat"] = false


## The machine is done: it counts at once, Lumi stays a moment to see it.
func _on_finished() -> void:
	if busy:
		return
	busy = true
	var kind: String = _begun.get_slice(":", 1)
	var part: String = _begun.get_slice(":", 0)
	var ring: int = PARTS.find(part)
	_state["job"] = ""
	_state["mach"] = {}
	var then: int = {"load": 1, "heat": 2, "pour": 3, "cool": 3}.get(kind, 0)
	match kind:
		"pour":
			if (cfg["rings"][part] as Dictionary).has("cool"):
				_state["poured"] = true
				then = 2
		"lift":
			_state["open"] = false
			_state["poured"] = false
			_lift.queue_free()
			rings[ring].visible = true
			_answer(part)
			then = 4
		"lamp":
			_state["lamp"] = true
			_lift.queue_free()
			_lamp.visible = true
	_keep()
	if then > 0:
		GameState.stats["anvil_light_r%d" % (ring + 1)] = then
	Audio.play("chime", 0.8 + 0.06 * maxi(then, 1), -8.0)
	await get_tree().create_timer(float(cfg["after_s"])).timeout
	if trail.seat.taken():  # the last metre goes by itself: he may have stepped off already and walked away
		_step_off(kind)
	busy = false


# --- The planets answer ------------------------------------------------------------------------------------

## Before the count goes to four: the card's own next line comes after it.
func _answer(metal: String) -> void:
	var lines: Array = Words.ANSWERS[metal]
	for i: int in lines.size():
		_say(tr(str(lines[i])), _answer_sound.bind(metal) if i == 0 else Callable())
	glow_ring(PARTS.find(metal), 0.7, 1.5)
	get_tree().create_timer(7.0).timeout.connect(glow_ring.bind(PARTS.find(metal), 0.0, 4.0))


func _answer_sound(metal: String) -> void:
	match metal:
		"copper":  # lamp after lamp, along the bridge
			Audio.play("an_light_answer_verdance")
		"glass":
			Audio.play("an_light_answer_ochre")
		"bronze":
			Audio.play("an_light_answer_tidewell")
		"cold":
			Audio.play("an_light_answer_rime")
		"steel":  # nothing at all, for once
			Audio.hush_music(STATE)
			await get_tree().create_timer(9.0).timeout
			Audio.unhush_music(STATE)


func _exit_tree() -> void:
	Audio.unhush_music(STATE)


# --- The light ----------------------------------------------------------------------------------------------

static func _adding(colour: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.disable_fog = true
	m.albedo_color = colour
	return m


## Ring `i` glows in its own colour, 0 to 1, over `s` seconds.
func glow_ring(i: int, k: float, s: float) -> void:
	if _ring_tw.has(i):
		(_ring_tw[i] as Tween).kill()  # the film was skipped: that ring went on to full and stayed brighter than the rest
	if s <= 0.0:
		_set_ring(k, i)
		return
	_ring_tw[i] = create_tween()
	(_ring_tw[i] as Tween).tween_method(_set_ring.bind(i), _ring_k[i], k, s).set_trans(Tween.TRANS_SINE)


func _set_ring(k: float, i: int) -> void:
	_ring_k[i] = k
	props.call("light_ring", rings[i], k, _white)


## The lamp on the mast, its light on the ground, the glow round it and the faint shaft of light that
## stands over the horizon. Not in the yard's node: it is drawn when the yard is too far off.
func _build_light() -> void:
	_light = Node3D.new()
	_light.name = "Light"
	add_child(_light)
	_light.global_transform = (mast.get_node("LampSeat") as Node3D).global_transform.translated_local(Vector3(0.0, LENS_M, 0.0))
	_lamp = props.call("lamp")
	mast.get_node("LampSeat").add_child(_lamp)
	_lamp.visible = bool(_state.get("lamp", false)) or int(GameState.stats.get("anvil_light_lit", 0)) > 0
	_lamp_light = OmniLight3D.new()
	_lamp_light.omni_range = 70.0
	_lamp_light.omni_attenuation = 0.7
	_lamp_light.shadow_enabled = false
	_light.add_child(_lamp_light)
	_halo = MeshInstance3D.new()
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	_halo.mesh = card
	_halo_mat = _adding(Color.WHITE)
	_halo_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	_halo_mat.billboard_keep_scale = true
	_halo_mat.albedo_texture = _soft_disc()
	_halo.material_override = _halo_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.add_child(_halo)
	_beam = MeshInstance3D.new()
	_beam.mesh = _beam_mesh(1.3, 17.0, 260.0)
	_beam_mat = _adding(Color.WHITE)
	_beam_mat.vertex_color_use_as_albedo = true
	_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_light.add_child(_beam)
	props.call("set_switch", mast, 1.0 if _is_lit() else 0.0)
	light_up(1.0 if _is_lit() else 0.0)


func _is_lit() -> bool:
	return bool(_state.get("lit", false)) or int(GameState.stats.get("anvil_light_lit", 0)) > 0


static func _soft_disc() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.06, 0.18, 0.45, 1.0])
	g.colors = PackedColorArray([Color.WHITE, Color(0.85, 0.85, 0.85), Color(0.34, 0.34, 0.34), Color(0.09, 0.09, 0.09), Color.BLACK])
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t


## A shaft that widens upward and fades to nothing: three crossed sheets, soft to both sides.
static func _beam_mesh(low: float, high: float, tall: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for sheet: int in 3:
		var side := Vector3(cos(PI * sheet / 3.0), 0.0, sin(PI * sheet / 3.0))
		for row: int in 12:
			for col: int in 8:
				for v: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)] as Array[Vector2i]:
					var across: float = (col + v.x) / 4.0 - 1.0
					var up: float = (row + v.y) / 12.0
					var k: float = 0.16 * pow(1.0 - up, 2.0) * pow(1.0 - across * across, 2.0)
					st.set_color(Color(k, k, k))
					st.add_vertex(side * (across * lerpf(low, high, up)) + Vector3.UP * (tall * up))
	return st.commit()


## The whole light: 0 out, 1 as it stays for good.
func light_up(k: float) -> void:
	for i: int in PARTS.size():
		glow_ring(i, 0.45 * k, 0.0)
	set_lamp(k, k)


## The lamp's strength, and how far its light has gone from the rings' colours to white (both 0..1).
func set_lamp(k: float, white: float) -> void:
	_white = white
	var mixed := Color(1.0, 0.72, 0.42).lerp(Color(1.0, 0.97, 0.91), white)
	var day: float = _daylight()
	props.call("light_lamp", _lamp, k)
	_lamp_light.light_color = mixed
	_lamp_light.light_energy = 5.0 * k * lerpf(1.0, 0.25, day)
	_lamp_light.visible = k > 0.01
	var h: float = k * lerpf(1.0, 0.45, day)
	_halo_mat.albedo_color = Color(mixed.r * h, mixed.g * h, mixed.b * h)
	_halo.visible = k > 0.01
	_beam.visible = k > 0.01
	var b: float = k * white * lerpf(1.0, 0.25, day)
	_beam_mat.albedo_color = Color(mixed.r * b, mixed.g * b, mixed.b * b)
	for i: int in PARTS.size():
		_set_ring(_ring_k[i], i)


func _daylight() -> float:
	var sky: SkyDirector = trail.world.get("sky_director") as SkyDirector
	return clampf(sky.daylight, 0.0, 1.0) if sky != null else 0.0


## From far off the glow keeps a size that can be seen; by day it is paler.
func _tend_light() -> void:
	if not _halo.visible or busy:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam != null:
		size_halo(cam.global_position.distance_to(_light.global_position))
	set_lamp(1.0, 1.0)


func size_halo(away: float) -> void:
	_halo.scale = Vector3.ONE * clampf(away * 0.2, 6.0, 160.0)


# --- What the card asks (foundry_trail.gd) ------------------------------------------------------------------

func trail_site(_def: Dictionary) -> int:
	return trail.flight(SITE, place().origin if _state.has("at") else trail.hub_pos(SITE))


func trail_target(_def: Dictionary) -> Variant:
	if yard == null:
		return place().origin if _state.has("at") else trail.hub_pos(SITE)
	if trail.seat.taken() and trail.seat.machine.has_method("mark"):
		return trail.seat.machine.call("mark")
	var key: String = _thing()
	return _at(key) if key != "" else _stand_at("mould")


func trail_press(_def: Dictionary) -> bool:
	return _thing() != "" and not trail.seat.taken()


## The test player at a machine: only the seat's own keys.
func trail_play(_def: Dictionary, delta: float) -> bool:
	if trail.seat.taken() and not busy and trail.seat.machine == _machine():
		trail.seat.machine.call("bot", delta)
		return true
	return busy or trail.seat.taken()
