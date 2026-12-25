class_name OchreSigns
extends Node3D
## "The long joke": five signs the miners painted for the drivers, one line on each, in a row along
## the haul road out of the depot. They have fallen over. A sign comes free once its hex is clean;
## then Lumi stands it up and its line can be read. When all five stand it turns out that the joke
## was true: the desert says "you just passed it", and behind the fourth sign there is a tap. Lumi
## opens it, the basin fills and it grows green round it. Any order, nothing is timed, nothing can go
## wrong, no step of the card needs it.
##
## Where: choose(), from the land's plan alone, so the same place on every load of a planet. A planet
## with no room for them has none.
## Saved: GameState.flags[STATE] = {"up": "01101", "tap": 1, "said": how many of WREN's lines}.
## Dev: --ochre-signs[=N] puts Lumi before them, N of them standing (6: the tap runs too).

const Props := preload("res://planet/planets/ochre/ochre_signs_props.gd")
const Camps := preload("res://planet/planets/ochre/moments/ochre_moment_camps.gd")

const STATE: String = "ochre_signs"
const N: int = 5
const TAP: int = 5               # its place in `places`, after the signs
const TAP_SIGN: int = 3          # it stands behind the fourth sign
const PAY: float = 500.0         # cubes, times the trade multiplier: five scrap beetles, once

const STEP: int = 7              # road points (OchreHinter.SEG_M apart) from sign to sign
const FIRST: int = 8             # the first one stands at least this many points up the road
const NUDGE: Array[int] = [0, 1, -1]
const OFF_M: Array[float] = [6.3, 7.4]   # from the road's middle
const TURN: float = 0.38         # radians: they look back down the road, and a little to it
const SIGN_HALF := Vector2(1.45, 0.45)
const SIGN_ROAD_M: float = 4.4
const TAP_HALF := Vector2(2.3, 1.6)
const TAP_ROAD_M: float = 3.7
const TAP_ON_M: float = 4.4      # so far past the fourth sign
const CAMP_M: float = 42.0       # B shift's camps need their own ground

const TICK_S: float = 0.3
const BUILD_M: float = 190.0     # from the row's middle
const FREE_M: float = 260.0
const HINT_M: float = 9.0
const USE_M: float = 3.0
## How each lies before: degrees back or forward, degrees to a side, metres sunk.
const FALLEN: Array[Vector3] = [Vector3(-38, 5, 0.3), Vector3(30, -7, 0.25), Vector3(-27, -10, 0.35), Vector3(-44, 8, 0.3), Vector3(35, 6, 0.3)]
const RISE_S: float = 0.9
const GROW_S: float = 6.0

var land: OchreHinter
var world: Node
var planned: bool = false
var places: Array[Transform3D] = []  # the five signs, then the tap; empty: this planet has none
var built: Dictionary = {}           # place -> {"root", "use", ..}

var _t: float = 0.0
var _glint: float = 0.0
var _running: AudioStreamPlayer3D
var _all_free: bool = false      # dev: no hex need be clean


func _init() -> void:
	name = "OchreSigns"


func setup(p_land: OchreHinter, p_world: Node) -> void:
	land = p_land
	world = p_world


# --- The joke ------------------------------------------------------------------------------------

func line(k: int) -> String:
	match k:
		0: return tr("A driver asked the desert:")
		1: return tr("How far is it to water?")
		2: return tr("The desert thought about it.")
		3: return tr("Deserts think slowly.")
	return tr("Then it said: you just passed it.")


# --- Where they stand ----------------------------------------------------------------------------

func plan() -> void:
	planned = true
	places = choose(land)
	for i: int in places.size():
		var room := Rect2(-1.7, -0.8, 3.4, 3.4) if i < N else Rect2(-2.7, -2.4, 5.8, 5.2)
		land.keep_out.add_world("ochre_signs_%d" % i, [[places[i], room]], true)
	_keep_wrecks_off()


## The first road out of the depot with room for the whole row on one side, else any road that leaves a base.
static func choose(p_land: OchreHinter) -> Array[Transform3D]:
	var camps: Array = p_land.places("camp", Vector3.UP)
	for home: bool in [true, false]:
		for r: int in p_land.roads.size():
			for back: bool in [false, true]:
				var road: PackedVector3Array = (p_land.roads[r] as PackedVector3Array).duplicate()
				if back:
					road.reverse()
				if road.is_empty() or p_land._pad_gap(road[0]) > 30.0:
					continue  # it leaves another road here
				if (p_land.hub_dirs[0].angle_to(road[0]) * p_land.terrain.R < OchreHinter.HOME_PAD_M + 30.0) != home:
					continue
				var out: Array[Transform3D] = _row(p_land, road, -1.0 if back else 1.0, camps)
				if not out.is_empty():
					return out
	return []


## The nearest free row along this road. `lamps`: the side Sam's lamps stand on (the other one is tried first).
static func _row(p_land: OchreHinter, road: PackedVector3Array, lamps: float, camps: Array) -> Array[Transform3D]:
	var seen: Dictionary = {}  # side and point -> its frame, or null
	for from: int in range(FIRST, road.size() - STEP * (N - 1) - 6, 2):
		for side: float in [-lamps, lamps]:
			var out: Array[Transform3D] = []
			for k: int in N:
				var got: Variant = null
				for n: int in NUDGE:
					var at := Vector2i(int(side), from + k * STEP + n)
					if not seen.has(at):
						seen[at] = _sign_at(p_land, road, at.y, side, camps)
					if seen[at] != null:
						got = seen[at]
						break
				if got == null:
					break
				out.append(got)
			if out.size() < N:
				continue
			var tap: Variant = _tap_at(p_land, road, out[TAP_SIGN], side)
			if tap != null:
				out.append(tap)
				return out
	return []


static func _sign_at(p_land: OchreHinter, road: PackedVector3Array, i: int, side: float, camps: Array) -> Variant:
	if i < 1 or i > road.size() - 2:
		return null
	var p: Vector3 = road[i]
	for c: Array in camps:
		if (c[0] as Vector3).angle_to(p) * p_land.terrain.R < CAMP_M:
			return null
	var along: Vector3 = (road[i + 1] - road[i - 1]).normalized()
	var out: Vector3 = p.cross(along).normalized() * side
	var front: Vector3 = -along * cos(TURN) - out * sin(TURN)
	for off: float in OFF_M:
		var xf: Transform3D = Camps._ground(p_land, p_land._at(p, along, out, 0.0, off), front)
		if Camps._free(p_land, xf, SIGN_HALF, SIGN_ROAD_M):
			return xf
	return null


## Behind the fourth sign, for one who comes from the base; its front to the road.
static func _tap_at(p_land: OchreHinter, road: PackedVector3Array, board: Transform3D, side: float) -> Variant:
	var dir: Vector3 = board.origin.normalized()
	var i: int = 1
	for k: int in range(1, road.size() - 1):
		if road[k].dot(dir) > road[i].dot(dir):
			i = k
	var along: Vector3 = (road[i + 1] - road[i - 1]).normalized()
	var out: Vector3 = road[i].cross(along).normalized() * side
	for on: float in [TAP_ON_M, TAP_ON_M + 1.2]:
		for off: float in [1.0, 2.2, 0.2]:
			var xf: Transform3D = Camps._ground(p_land, p_land._off(dir, along * on + out * off), -out)
			if Camps._free(p_land, xf, TAP_HALF, TAP_ROAD_M):
				return xf
	return null


## The big wrecks of the trash have a list of their own (as at B shift's camps).
func _keep_wrecks_off() -> void:
	var s: OrbitSites = OrbitSites.of(world)
	var field: SphereField = s.so.globe.get("field") as SphereField if s != null and s.so != null and s.so.globe != null else null
	if field == null:
		return
	var view: Object = world.get("view")
	for i: int in places.size():
		for cell: int in field.clear_piles_near(places[i] * Vector3(0, 0, 0.8), 3.0 if i < N else 4.0):
			if view != null and view.has_method("piles_changed"):
				view.call("piles_changed", cell)


func _cell(i: int) -> int:
	return land.grid.cell_at(places[i].origin.normalized())


## Under the trash until its hex is clean.
func stuck(k: int) -> bool:
	return not _all_free and land.cells.is_dirty(_cell(k))


# --- What is done --------------------------------------------------------------------------------

func state() -> Dictionary:
	return GameState.flags.get(STATE, {})


func _keep(key: String, value: Variant) -> void:
	var s: Dictionary = state()
	s[key] = value
	GameState.flags[STATE] = s


func up() -> String:
	return str(state().get("up", "")).rpad(N, "0")


func count() -> int:
	return up().count("1")


func is_open() -> bool:
	return int(state().get("tap", 0)) > 0


## Each of WREN's lines once; without his radio, or with speech off, it is a notice.
func _tell(n: int, text: String, kind: String = "story") -> void:
	if int(state().get("said", 0)) >= n:
		return
	_keep("said", n)
	var w: Wren = world.get("wren") as Wren
	if w != null and w.heard():
		w.speak(text, w.stage())
	else:
		EventBus.toast.emit(text, kind)


func stand_up(k: int) -> void:
	var bits: String = up()
	if bits[k] == "1" or stuck(k):
		return
	bits[k] = "1"
	_keep("up", bits)
	var n: int = bits.count("1")
	if built.has(k):
		_drop_use(k)
		_rise(k)
	EventBus.toast.emit(tr("Sign %d: %s") % [k + 1, line(k)], "story")
	Audio.play("chime", 0.8 + 0.08 * n, -8.0)
	if n == 1:
		_tell(2, tr("Painted signs, one line on each. The miners put them up for the drivers. There should be five."))
	elif n == N:
		_tell(3, tr("Wait. That is no joke, Lumi. That is directions. Look behind the fourth sign."))


func open_tap() -> void:
	if count() < N:
		return
	if is_open():
		_splash()
		return
	_keep("tap", 1)
	var pay: float = Hub.nice(PAY * Hub.trade_mult())
	GameState.award_scaled_cubes(pay)  # a find's reward, not production
	var at: Vector3 = places[TAP] * Props.SPOUT_AT
	Audio.play("coin", 1.1, -6.0, 0.0)
	CoinFlight.receipt(at, pay)
	CoinFlight.fly(at, pay)
	if built.has(TAP):
		_run_water()
	else:
		_said_true()


func _said_true() -> void:
	Audio.play("fanfare", 1.0, -8.0)
	EventBus.toast.emit(tr("The joke was true: water, right by the road."), "reward")
	_tell(4, tr("Cold and clean. They told everyone, and everyone laughed and drove on."))


# --- Standing and going --------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or land == null or not land.is_planned() or not is_instance_valid(land.focus) or not land.focus.is_inside_tree():
		return
	_t = TICK_S
	if not planned:
		var s: OrbitSites = OrbitSites.of(world)
		if s == null or s.sm == null:
			return
		plan()
		if DevHooks.has("ochre-signs"):
			_dev(int(DevHooks.get_s("ochre-signs", "0")))
	tend(land.focus.global_position)


## Three times a second. One thing is put up at a time.
func tend(lumi: Vector3) -> void:
	if places.is_empty():
		return
	var d: float = places[2].origin.distance_to(lumi)
	if d > FREE_M:
		if not built.is_empty():
			clear()
		return
	if d < BUILD_M:
		for i: int in places.size():
			if not built.has(i):
				_build(i)
				break
	if int(state().get("said", 0)) < 1:
		for k: int in N:
			if up()[k] == "0" and stuck(k) and places[k].origin.distance_to(lumi) < HINT_M:
				_tell(1, tr("A painted sign, stuck in the trash. Clean this hex and it comes free."), "hint")
				break
	if built.has(TAP):
		_tend_tap(lumi)


func _tend_tap(lumi: Vector3) -> void:
	var tap: Dictionary = built[TAP]
	var dark: float = 0.0
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	if sky != null:
		dark = TownLife.dusk(sky.time_of_day)
	var lamp: OmniLight3D = tap["light"]
	lamp.visible = is_open() and dark > 0.03
	lamp.light_energy = 5.0 * sqrt(dark)
	((tap["halo"].mesh as QuadMesh).material as ShaderMaterial).set_shader_parameter("dark", dark)
	_glint -= TICK_S
	if count() == N and not is_open() and _glint <= 0.0 and places[TAP].origin.distance_to(lumi) < 70.0:
		_glint = 1.8  # a drop catches the light: here
		Vfx.burst("sparkle", places[TAP] * Props.SPOUT_AT, OchreLampLine.WARM, 0.35)


func clear() -> void:
	for i: int in built.keys():
		_drop_use(i)
		(built[i]["root"] as Node3D).queue_free()
	built.clear()
	_running = null


func _build(i: int) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_transform = places[i]
	built[i] = {"root": root}
	if i < N:
		_build_sign(i, root)
	else:
		_build_tap(root)


func _use(i: int, words: Variant, reach: float, on_use: Callable, enabled: Callable) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	if use == null:
		return
	var spot := Node3D.new()
	(built[i]["root"] as Node3D).add_child(spot)
	spot.position = Vector3(0, 0, 0.9)
	use.mark_build(use.register(spot, reach, words, on_use, enabled), true)
	built[i]["use"] = spot


func _drop_use(i: int) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	if use != null and built[i].has("use"):
		use.unregister(built[i]["use"])
	built[i].erase("use")


func _solid(root: Node3D, size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = at + Vector3(0, size.y * 0.5, 0)
	root.add_child(body)


# --- A sign --------------------------------------------------------------------------------------

func _build_sign(k: int, root: Node3D) -> void:
	var board := Node3D.new()
	root.add_child(board)
	built[k]["board"] = board
	_solid(root, Vector3(2.2, 2.3, 0.3), Vector3.ZERO)
	if up()[k] == "1":
		_painted(k)
		return
	var old: MeshInstance3D = OchreMoment.kit(410 + k, func(b: KitMesh.Builder) -> void: Props.sign_board(b, k, false), false)
	board.add_child(old)
	var lie: Vector3 = FALLEN[k]
	board.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(lie.x), 0, deg_to_rad(lie.y))), Vector3(0, -lie.z, 0))
	var sand: MeshInstance3D = OchreMoment.kit(420, Props.sign_sand, false)
	root.add_child(sand)
	built[k]["old"] = old
	built[k]["sand"] = sand
	_use(k, tr("%s   stand the sign up") % "E", USE_M, stand_up.bind(k), func() -> bool: return not stuck(k))


## Clean, straight, and to be read.
func _painted(k: int) -> void:
	var board: Node3D = built[k]["board"]
	board.add_child(OchreMoment.kit(400 + k, func(b: KitMesh.Builder) -> void: Props.sign_board(b, k, true)))
	Props.paint_words(board, k, line(k))
	for old: String in ["old", "sand"]:
		if built[k].has(old):
			(built[k][old] as Node3D).queue_free()
			built[k].erase(old)


func _rise(k: int) -> void:
	var board: Node3D = built[k]["board"]
	var at: Vector3 = places[k] * Vector3(0, 0.4, 0.3)
	Audio.play_at("squeak", at, 0.6, -13.0)
	Vfx.burst("dust", at, Color(0.78, 0.58, 0.4, 0.7), 1.4)
	var tw: Tween = board.create_tween()
	tw.tween_property(board, "quaternion", Quaternion.IDENTITY, RISE_S).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(board, "position", Vector3.ZERO, RISE_S * 0.7).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		_painted(k)
		var mid: Vector3 = places[k] * Props.BOARD_AT
		Audio.play_at("thunk", mid, 0.9, -8.0)
		Vfx.burst("dust", mid, Color(0.78, 0.58, 0.4, 0.6), 0.9)
		Vfx.burst("sparkle", mid, OchreLampLine.WARM, 0.8))


# --- The tap -------------------------------------------------------------------------------------

## The height of the ground at x, z in the tap's own frame.
func _tap_ground(x: float, z: float) -> float:
	var at: Vector3 = land.mesh_ground((places[TAP] * Vector3(x, 0, z)).normalized())
	return (places[TAP].affine_inverse() * at).y


func _build_tap(root: Node3D) -> void:
	var tap: Dictionary = built[TAP]
	root.add_child(OchreMoment.kit(430, Props.tap, is_open()))
	_solid(root, Vector3(1.25, 1.2, 1.3), Vector3(0, 0, 0.05))
	var wheel: MeshInstance3D = OchreMoment.kit(431, Props.wheel)
	root.add_child(wheel)
	wheel.position = Props.WHEEL_AT
	tap["wheel"] = wheel
	var lamp := OmniLight3D.new()
	lamp.light_color = OchreLampLine.WARM
	lamp.omni_range = 13.0
	lamp.shadow_enabled = false
	lamp.visible = false
	root.add_child(lamp)
	lamp.position = Props.LANTERN_FOOT + Props.Camps.LANTERN_AT + Vector3(0, 0, 0.3)
	tap["light"] = lamp
	var halo: MeshInstance3D = Props.Camps.halo(OchreLampLine.WARM, 1.5)
	root.add_child(halo)
	halo.position = Props.LANTERN_FOOT + Props.Camps.LANTERN_AT
	halo.visible = is_open()
	tap["halo"] = halo
	_use(TAP, func() -> String: return (tr("%s   rinse off the dust") if is_open() else tr("%s   open the tap")) % "E",
		2.8, open_tap, func() -> bool: return count() == N)
	if is_open():
		_wet()
		_fill(1.0)
		_grow(1.0)


## The water, the grass and the plants, there but not yet to be seen.
func _wet() -> void:
	var tap: Dictionary = built[TAP]
	var root: Node3D = tap["root"]
	tap["stream"] = Props.stream(_tap_ground)
	tap["pool"] = Props.pool()
	tap["grass"] = Props.grass(_tap_ground)
	for part: String in ["stream", "pool", "grass"]:
		root.add_child(tap[part])
	var beds: Array = []
	for kind: Array in Props.plants():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kind[0]
		var spots: Array[Vector3] = kind[1]
		mm.instance_count = spots.size()
		mm.custom_aabb = AABB(Vector3(-4, -1, -4), Vector3(8, 9, 8))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 240.0
		root.add_child(mi)
		var feet := PackedVector3Array()  # the ground does not move while they grow
		for s: Vector3 in spots:
			feet.append(Vector3(s.x, _tap_ground(s.x, s.y) - 0.04, s.y))
		beds.append([mm, spots, feet])
	tap["beds"] = beds
	_running = AudioStreamPlayer3D.new()
	_running.bus = "SFX"
	_running.unit_size = 3.0
	_running.max_distance = 26.0
	_running.volume_db = -10.0
	root.add_child(_running)
	_running.position = Props.BASIN_AT
	var takes: Array = Audio.streams_of("ochre_stream")
	if not takes.is_empty():
		_running.stream = takes[0]
		_running.finished.connect(_running.play)


## k: 0 dry .. 1 full to the rim.
func _fill(k: float) -> void:
	var tap: Dictionary = built[TAP]
	(tap["pool"] as Node3D).position = Vector3(Props.BASIN_AT.x, lerpf(Props.WATER_LOW, Props.WATER_FULL + 0.06, k), Props.BASIN_AT.z)
	if k >= 1.0 and _running.stream != null and not _running.playing and _running.is_inside_tree():
		_running.play()


## k: 0 bare sand .. 1 all grown, each plant in its own time.
func _grow(k: float) -> void:
	var tap: Dictionary = built[TAP]
	((tap["grass"] as MeshInstance3D).material_override as StandardMaterial3D).albedo_color = Color(1, 1, 1, smoothstep(0.0, 0.7, k))
	var j: int = 0
	for bed: Array in tap["beds"]:
		var spots: Array[Vector3] = bed[1]
		var feet: PackedVector3Array = bed[2]
		for i: int in spots.size():
			var late: float = 0.4 * fposmod(j * 0.618, 1.0)
			var size: float = spots[i].z * maxf(smoothstep(0.0, 1.0, clampf((k - late) / 0.6, 0.0, 1.0)), 0.001)
			(bed[0] as MultiMesh).set_instance_transform(i, Transform3D(Basis(Vector3.UP, j * 2.4).scaled(Vector3.ONE * size), feet[i]))
			j += 1


## The wheel turns, the old pipe coughs, then the water comes.
func _run_water() -> void:
	var tap: Dictionary = built[TAP]
	var root: Node3D = tap["root"]
	var spout: Vector3 = places[TAP] * Props.SPOUT_AT
	_wet()
	_fill(0.0)
	_grow(0.0)
	(tap["stream"] as Node3D).visible = false
	(tap["pool"] as Node3D).visible = false
	Audio.play_at("squeak", spout, 0.7, -11.0)
	var tw: Tween = root.create_tween()
	tw.tween_property(tap["wheel"], "rotation:y", TAU * 1.75, 1.3).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	for pitch: float in [0.7, 0.85]:
		tw.tween_callback(func() -> void:
			Audio.play_at("clank", spout, pitch, -10.0)
			Vfx.burst("dust", spout, Color(0.78, 0.58, 0.4, 0.6), 0.35))
		tw.tween_interval(0.45)
	tw.tween_callback(func() -> void:
		(tap["stream"] as Node3D).visible = true
		(tap["pool"] as Node3D).visible = true
		(tap["halo"] as Node3D).visible = true
		_splash()
		_said_true())
	tw.tween_method(_fill, 0.0, 1.0, 2.6)
	tw.parallel().tween_method(_grow, 0.0, 1.0, GROW_S)


func _splash() -> void:
	var at: Vector3 = places[TAP] * (Props.BASIN_AT + Vector3(0, 0.5, 0))
	Audio.play_at("ochre_seep" if Audio.has_sound("ochre_seep") else "pop", at, 1.0, -8.0)
	Vfx.burst("sparkle", at, Color(0.6, 0.9, 0.95), 1.0)


# --- Dev -----------------------------------------------------------------------------------------

func _dev(n: int) -> void:
	if places.is_empty():
		print("[ochre-signs] no room for them on this planet")
		return
	GameState.flags[STATE] = {"up": "1".repeat(mini(n, N)), "tap": 1 if n > N else 0}
	_all_free = true
	var i: int = clampi(n, 0, TAP)
	var up_: Vector3 = places[i].origin.normalized()
	var at: Vector3 = land.mesh_ground((places[i] * Vector3(0.6, 0, 7.0)).normalized()) + up_ * 0.6
	var look: Vector3 = (places[i].origin - at).slide(up_).normalized()
	if land.focus.has_method("place_on_sphere"):
		land.focus.call("place_on_sphere", at, look)
	var cam: Object = OrbitSites.of(world).so.get("cam")
	if cam != null:
		cam.call("reset_frame", look)
		cam.call("snap")
	print("[ochre-signs] Lumi stands before %s" % ("the tap" if i == TAP else "sign %d" % (i + 1)))
