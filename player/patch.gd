class_name Patch
extends CharacterBody3D
## P-47CH "Lumi": the player robot. Movement on treads, scooping junk into the chest compartment,
## compacting cubes (Pure / Perfect / Lumpy), carrying a wobbly stack and dropping or stacking cubes.
## All intent comes from an InputSource so the player, touch and the autoplay bot share this code.

const ACCEL: float = 16.0
const DECEL: float = 22.0
const TURN_RATE: float = 9.0
const GRAVITY: float = 20.0
const PICKUP_RANGE: float = 1.9
const CUBE_TIME: float = 1.7
## Pieces at least this big get the heavy pickup animation.
const BIG_PIECE_VOL: float = 1.5
## [v6feel] Lumi's collision radius on a round planet.
const BODY_R: float = 0.5

var input: InputSource
var world: Node  # the slice scene: field, view, collect_piece(), depot
var cam_yaw_provider: Callable = func() -> float: return 0.0

var compartment := Compartment.new()
var carried: Array[JunkCube] = []
var model: PatchModel
var detector: PartDetector
var pickup_fx: PickupFx

var _scoop_timer: float = 0.0
var _scoop_combo: int = 0
var _combo_timer: float = 0.0
var _cubing: float = 0.0
var _cube_spawned: bool = false
var _crunched: bool = false
var _sweep_timer: float = 0.0
var _buzz_cooldown: float = 0.0
var _was_in_band: bool = false
var _prev_vel := Vector3.ZERO
var _moving: bool = false
var _idle_time: float = 0.0
## [idle] Settle, attention, fidgets, drowse and waking while he stands still (player/lumi_idle.gd).
var idle_life := LumiIdle.new()
## [v9intro] A cinematic is acting with Lumi (story/intro.gd): no idle fidgets, no dozing off, and
## the model's eyes and gaze are left to the film (they were overridden every frame).
var cine_hold: bool = false
var _stack_root: Node3D
var _stack_sway := Vector2.ZERO
var _stack_sway_v := Vector2.ZERO
var _stack_acc := Vector3.ZERO
## [v6feel] Bales on their way up to the stack: cube instance id -> [start in the stack's space, seconds so far].
var _lifts: Dictionary = {}
const LIFT_TIME: float = 0.3
var _distance_accum: float = 0.0
var _dust_timer: float = 0.0
var _focus_hex: int = -1
var prompt: String = ""
enum Tool { SCOOP, PLANT, WATER }
var tool: int = Tool.SCOOP
## [orbit] Set by enable_sphere() when Lumi walks a round planet (planet/orbit/): radial gravity
## and hover through SphereMotor, input in the camera's surface frame. Null = the flat districts.
var sphere: SphereSurface
var sphere_motor: SphereMotor
var sphere_cam: Node3D  # SphereCam (anything with a `frame: Basis`)
var _shape: CollisionShape3D
## [g9] The share of his walking speed he keeps with the scoop running (data/patch.json "move").
var scoop_walk: float = 0.55
## [g9] ... and the share he keeps while the scoop is taking trash in (till a moment after the last take).
var scoop_work: float = 0.55
var _scoop_busy: float = 0.0
## [g9] ... and the share while trash lies within SCOOP_NEAR_M of the scoop's mouth (looked at ten times a second).
var scoop_crawl: float = 0.55
const SCOOP_NEAR_M: float = 1.0
var _scoop_near: bool = false
var _scoop_look: float = 0.0
var _hop_fx: Dictionary = {}  # [v11jump] data/patch.json "jump" (puff, dust and sound levels)
var water: float = 0.0
var _plant_t: float = 0.0
var _water_t: float = 0.0


func _ready() -> void:
	add_to_group("patch")
	collision_layer = 2
	collision_mask = 1 | 4 | PhysLayers.PROP  # [world2] props are solid
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.1, 1.2, 1.0)
	shape.shape = box
	shape.position = Vector3(0, 0.6, 0)
	add_child(shape)
	_shape = shape
	_fit_shape()
	model = PatchModel.new()
	model.name = "Model"
	add_child(model)
	detector = PartDetector.new()
	detector.name = "Detector"
	detector.patch = self
	add_child(detector)
	pickup_fx = PickupFx.new()
	pickup_fx.name = "PickupFx"
	pickup_fx.model = model
	add_child(pickup_fx)
	_stack_root = Node3D.new()
	_stack_root.name = "Stack"
	_stack_root.position = model.stack_point
	add_child(_stack_root)
	_build_carry_rig()
	if input == null:
		input = PlayerInput.new()


## [orbit] Local up: the radial direction on a round planet, world +Y in the flat districts.
func up() -> Vector3:
	return sphere.up_at(global_position) if sphere else Vector3.UP


## [orbit] Switches Lumi to a round planet: SphereMotor movement (hover, radial gravity, boost,
## jump), the collision box lifted so it only meets walls and props.
func enable_sphere(surface: SphereSurface, cam_node: Node3D) -> void:
	sphere = surface
	sphere_cam = cam_node
	sphere_motor = SphereMotor.new(surface)
	sphere_motor.landed.connect(_on_landed)
	sphere_motor.jumped.connect(_on_hop)
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	wall_min_slide_angle = 0.0
	# [v6feel] A round body that slides on the level: a box caught on every corner, post and heap
	# (its flat front met them square on), and turning beside a wall shoved him off it.
	sphere_motor.flat_slide = true
	sphere_motor.ray_mask = PhysLayers.WORLD | PhysLayers.PROP
	sphere_motor.step_mask = PhysLayers.WORLD | PhysLayers.PROP
	sphere_motor.ray_top = 0.9
	var mv: Dictionary = Economy.read_json("res://data/patch.json").get("move", {})  # [v6feel] tunables
	sphere_motor.max_step = float(mv.get("max_step", sphere_motor.max_step))
	sphere_motor.round_keep = float(mv.get("round_keep", sphere_motor.round_keep))
	apply_move_cfg(mv)
	apply_jump_cfg(Economy.read_json("res://data/patch.json").get("jump", {}))
	_fit_shape()


## [g9] How Lumi starts, stops and turns (data/patch.json "move"; tools/feel_probe.gd --feel=numbers
## prints what they come to).
func apply_move_cfg(mv: Dictionary) -> void:
	var m: SphereMotor = sphere_motor
	if m == null:
		return
	m.accel = float(mv.get("accel", m.accel))
	m.decel = float(mv.get("decel", m.decel))
	m.ease_rate = float(mv.get("ease_rate", m.ease_rate))
	m.ease_floor = float(mv.get("ease_floor", m.ease_floor))
	m.turn_rate = float(mv.get("turn_rate", m.turn_rate))
	m.turn_max = float(mv.get("turn_max", m.turn_max))
	m.boost_mult = float(mv.get("boost_mult", m.boost_mult))
	m.boost_ramp = float(mv.get("boost_ramp", m.boost_ramp))
	scoop_walk = float(mv.get("scoop_walk", scoop_walk))
	scoop_work = float(mv.get("scoop_work", scoop_walk))
	scoop_crawl = float(mv.get("scoop_crawl", scoop_work))


## [v11jump] The hop's numbers (data/patch.json "jump") on the motor: height_m and rise_s give the
## take-off speed and the pull on the way up, fall_s the pull on the way down.
func apply_jump_cfg(j: Dictionary) -> void:
	var m: SphereMotor = sphere_motor
	if m == null or j.is_empty():
		return
	var h: float = maxf(float(j.get("height_m", 0.7)), 0.05)
	var rise: float = maxf(float(j.get("rise_s", 0.25)), 0.05)
	var fall: float = maxf(float(j.get("fall_s", 0.22)), 0.05)
	m.jump_speed = 2.0 * h / rise
	m.gravity_up = 2.0 * h / (rise * rise)
	m.gravity_down = 2.0 * h / (fall * fall)
	m.jump_cut_speed = float(j.get("cut_speed", 2.2))
	m.coyote_s = float(j.get("coyote_s", 0.12))
	m.jump_buffer_s = float(j.get("buffer_s", 0.14))
	m.air_control = float(j.get("air_control", 0.6))
	m.mound_mask = PhysLayers.MOUND
	m.wall_from_above = true
	_hop_fx = j


## [v11jump] Take-off: a soft thruster puff under him, a quiet whiff, the model crouches and stretches.
func _on_hop() -> void:
	_was_hop = true
	model.hop(1.0)
	var u: Vector3 = up()
	Vfx.burst("puff", global_position + u * 0.1, Color(0.78, 0.95, 1.0, 0.55), float(_hop_fx.get("puff", 1.0)))
	Audio.play("hop", 1.0, float(_hop_fx.get("hop_db", -9.0)), 0.07, "lumi")
	_idle_time = 0.0


## [v11jump] Landing: the model settles, a little dust, a soft pat (louder falls stay soft too).
func _on_landed(impact: float) -> void:
	if _was_hop:
		_was_hop = false
		_shut_check = 0.4  # the pocket watch: is there a way out of where the hop put him?
	if impact <= 2.0:
		model.air = false
		return
	var k: float = clampf(impact / 8.0, 0.25, 1.0)
	rumble(0.0, clampf(impact * 0.06, 0.1, 0.4), 0.1)  # [v6feel]
	model.land(k)
	Vfx.burst("dust", global_position + up() * 0.08, Color(0.8, 0.68, 0.52, 0.55), float(_hop_fx.get("dust", 0.6)) * k)
	Audio.play("land", lerpf(1.1, 0.9, k), float(_hop_fx.get("land_db", -14.0)) + linear_to_db(lerpf(0.6, 1.0, k)), 0.07, "lumi")


## [v11jump] The safety net under the hop: a moment after a hop lands on the ground, is there a
## walking way out of where he is (TargetReach.shut_in: walls, props and water count, junk does
## not)? If not, and the player keeps trying to move for RESCUE_AFTER_S and is still shut in, his
## thrusters lift him to the nearest open ground. So no hop can leave a player stuck, in any town
## on any planet. Only after a hop: the autoplay bot never hops, so a spot that traps a walker
## still shows up in the audits.
const RESCUE_AFTER_S: float = 6.0
var _was_hop: bool = false
var _shut_check: float = 0.0
var _shut: bool = false
var _shut_try: float = 0.0
var rescues: int = 0


func _pocket_watch(delta: float, trying: bool) -> void:
	if sphere_motor == null or world == null or not (world.get("field") is SphereField):
		return
	if _shut_check > 0.0:
		_shut_check -= delta
		if _shut_check <= 0.0 and not sphere_motor.grounded:
			_shut_check = 0.2  # in the air: look when he is down
		elif _shut_check <= 0.0:
			_shut = _is_shut()
			if _shut:
				_shut_check = 1.5  # look again: he may hop or walk out
			else:
				_shut_try = 0.0
	if not _shut:
		return
	if trying:
		_shut_try += delta
	if _shut_try >= RESCUE_AFTER_S and sphere_motor.grounded and _is_shut():
		_rescue()


## Standing on the ground (not on a crate, a bale, the sled or in a film) with no walking way out.
func _is_shut() -> bool:
	var m: SphereMotor = sphere_motor
	if not m.grounded or cine_hold or m._perch > 0.0 or sphere.altitude(global_position) - m.ride_height > 0.45 or not can_hop():
		return false
	var t: TargetReach = TargetReach.for_world(world, true, self)
	if t == null:
		return false
	return t.shut_in(global_position, _junk_node(), can_hover_water())


func _junk_node() -> Node:
	var g: Variant = world.get("orbit").get("globe") if world.get("orbit") != null else null
	return g.get("junk_view") as Node if g is Object else null


func _rescue() -> void:
	_shut = false
	_shut_try = 0.0
	_shut_check = 0.0
	var t: TargetReach = TargetReach.for_world(world, true, self)
	if t == null:
		return
	var soft: Node = _junk_node()
	var hover: bool = can_hover_water()
	var from: Vector3 = global_position
	var to: Vector3 = t.open_spot(from, func(p: Vector3) -> bool: return t.shut_in(p, soft, hover))
	if to.distance_to(from) < 0.6:
		return  # nowhere better was found
	Vfx.burst("puff", from + up() * 0.1, Color(0.78, 0.95, 1.0, 0.6), 1.5)
	place_on_sphere(to, forward())
	Vfx.burst("puff", to + up() * 0.1, Color(0.78, 0.95, 1.0, 0.6), 1.5)
	Audio.play("hop", 0.85, float(_hop_fx.get("hop_db", -9.0)), 0.05, "lumi")
	rescues += 1
	print("[hop] Lumi was shut in at %s: lifted %.1f m to open ground" % [str(from.snapped(Vector3.ONE * 0.1)), to.distance_to(from)])


## [v11jump] Whether a hop may start now. Not while pressing a bale, in a film, on the sled or
## wading; carrying bales, a full chest, the scoop and the other tools do not stop it.
func can_hop() -> bool:
	if _cubing > 0.0 or cine_hold or sphere_motor == null:
		return false
	var sled: HoverSled = get_node_or_null("HoverSled") as HoverSled
	if sled != null and sled.mounted:
		return false
	if _water_at(global_position) and not can_hover_water():
		return false
	return true


## [v11jump] A press that is both "use" and "hop" (A on a controller): use wins when there is
## something to use: a prompt on screen, a bale in hand to put down, or anything _handle_interact
## would act on this frame (a bale in reach, a buried part), even before the prompt shows it.
func _use_takes_press() -> bool:
	if not input.interact_pressed():
		return false
	if prompt != "" or not carried.is_empty():
		return true
	if nearest_loose_cube() != null and carried.size() < carry_cap():
		return true
	return detector != null and detector.can_dig()


## [v11jump] How far the hop has lifted him off his take-off height (0 on the ground): the camera
## leaves most of it out so the view stays level.
func hop_lift() -> float:
	var m: SphereMotor = sphere_motor
	if m == null or not m.hopping:
		return 0.0
	return maxf(0.0, sphere.altitude(global_position) - m._hop_from)


## [v6feel] The round planet's body: lifted off the ground (he hovers; only walls and props touch
## it). enable_sphere runs before _ready in the game, where there was no shape yet: the lift never
## happened and the flat world's box dragged along the ground.
func _fit_shape() -> void:
	if _shape == null or sphere == null:
		return
	var cyl := CylinderShape3D.new()
	cyl.radius = BODY_R
	cyl.height = 0.95
	_shape.shape = cyl
	_shape.position = Vector3(0, 0.25 + 0.475, 0)


## [orbit] Puts Lumi on the planet's ground under `pos`, facing `fwd`.
func place_on_sphere(pos: Vector3, fwd: Vector3) -> void:
	sphere_motor.place(self, pos, fwd)
	if model:
		model.air = false  # [v11jump] moved in the middle of a hop
	_prev_vel = Vector3.ZERO


func stat(id: String) -> float:
	return Economy.stat(id)


func capacity() -> float:
	return stat("capacity")


func carry_cap() -> int:
	return int(round(stat("carry_stack")))


func _physics_process(delta: float) -> void:
	input.update(delta)
	# The input source may take Lumi out of play inside this tick (the autoplay bot boards the
	# rocket: HubHop disables him, which takes his body out of the physics space at once). The
	# rest of the tick then moved a body with no space: 'Parameter "space" is null' in
	# body_test_motion at every launch of a soak.
	if not can_process():
		return
	_buzz_cooldown = maxf(0.0, _buzz_cooldown - delta)
	_combo_timer -= delta
	if _combo_timer <= 0.0:
		_scoop_combo = 0
	_move(delta)
	# Safety net: if physics ever pushes Patch through the ground (seen once in a long autoplay run,
	# wedged against the base), put him back in the yard instead of falling forever.
	if sphere and sphere.altitude(global_position) < -3.0:  # [orbit] under the planet's ground
		place_on_sphere(global_position, forward())
		GameState.inc_stat("fell_through")
	elif sphere == null and global_position.y < -30.0:
		global_position = Vector3(0.0, 0.6, 3.0)
		velocity = Vector3.ZERO
		GameState.inc_stat("fell_through")
		EventBus.toast.emit(tr("Lumi is back in the yard."), "info")
	_handle_cubing(delta)
	_handle_tools(delta)
	if tool == Tool.SCOOP:
		_handle_scoop(delta)
	_handle_interact()
	_update_stack(delta)
	_update_hints(delta)


# --- Movement -----------------------------------------------------------------

## [v4bots] Hover Jets (data/upgrades.json hover_jets), a world where everyone floats (Tidewell),
## or riding the hover-sled (player/vehicle.gd parks itself under Lumi while mounted).
func can_hover_water() -> bool:
	if stat("hover_water") >= 1.0 or (world != null and world.has_meta("hover_water")):
		return true
	var sled: HoverSled = get_node_or_null("HoverSled") as HoverSled
	return sled != null and sled.mounted


func _water_at(p: Vector3) -> bool:
	if world == null or world.field == null:
		return false
	var h: int = world.field.hex_at_exact(p)  # [v9a] one sharp shoreline (hex_at speckles by an edge)
	return h >= 0 and world.field.is_water(h) and not Bellford.deck_at(p)  # [bellford] the repaired Wend Bridge is land


## [v4bots] The move with the lake taken out: straight on if the ground ahead is land, else the
## nearest turn (up to 85 degrees either way) that stays on land, slowed by how far it turns, so
## he slides along the shore. ZERO when every way ahead is water.
func shore_clamp(wish: Vector3, probe_m: float) -> Vector3:
	var out: Vector3 = shore_clamp_at(global_position, up(), wish, probe_m, _water_at) if shore_old else shore_way(_shore, global_position, up(), wish, probe_m, _water_at)
	if not out.is_equal_approx(wish):
		_shore_hint()
	return out


## [lake] shore_clamp_at for a held key: `state` (an empty Dictionary to start; clear() it when the
## key is let go) remembers the side he slides to. He keeps that side while any turn on it is
## free: taking the smallest turn afresh on every tick swapped +85 and -85 degrees every few
## centimetres in a bend of the shore, and he shuffled on the spot with the key held. A side with
## no way left hands over to the other side once; a second hand-over within POCKET_M of the first
## is a pocket of the shore with water ahead: he stands (ZERO) until the key points another way
## (more than KEY_TURN_DEG off) or the way straight on is free.
const POCKET_M: float = 1.5
const KEY_TURN_DEG: float = 20.0

static func shore_way(state: Dictionary, pos: Vector3, u: Vector3, wish: Vector3, probe_m: float, is_water: Callable) -> Vector3:
	var n: Vector3 = wish.normalized()
	if not state.is_empty() and n.dot(state["key"] as Vector3) < cos(deg_to_rad(KEY_TURN_DEG)):
		state.clear()
	if _shore_free(pos, n, probe_m, is_water):
		state.clear()
		return wish
	if bool(state.get("pocket", false)):
		return Vector3.ZERO
	var out: Vector3 = shore_clamp_at(pos, u, wish, probe_m, is_water, int(state.get("side", 0)))
	if out == Vector3.ZERO:
		return out
	var side: int = 1 if n.cross(out).dot(u) > 0.0 else -1
	if state.is_empty():
		state["key"] = n
		state["side"] = side
	elif side != int(state["side"]):
		if state.has("swap_at") and pos.distance_to(state["swap_at"] as Vector3) < POCKET_M:
			state["pocket"] = true
			return Vector3.ZERO
		state["swap_at"] = pos
		state["side"] = side
	return out


## `side` (+1 / -1, 0 = none): the side whose turns are tried first, all of them.
static func shore_clamp_at(pos: Vector3, u: Vector3, wish: Vector3, probe_m: float, is_water: Callable, side: int = 0) -> Vector3:
	var n: Vector3 = wish.normalized()
	if _shore_free(pos, n, probe_m, is_water):
		return wish
	var turns: Array[float] = [25.0, -25.0, 50.0, -50.0, 70.0, -70.0, 85.0, -85.0]
	if side != 0:
		turns = [25.0 * side, 50.0 * side, 70.0 * side, 85.0 * side, -25.0 * side, -50.0 * side, -70.0 * side, -85.0 * side]
	for deg: float in turns:
		var d: Vector3 = n.rotated(u, deg_to_rad(deg))
		if _shore_free(pos, d, probe_m, is_water):
			return d * wish.length() * cos(deg_to_rad(deg))
	return Vector3.ZERO


## [v9a] Land all the way along `dir`, not only at the far probe: a corner of the lake nearer than
## the probe let him step into the water, the rule below put him back with no speed, and that
## happened again every tick while the key was held (frozen by the bin's lake side).
const SHORE_NEAR: Array[float] = [0.02, 0.08, 0.3, 0.6]

static func _shore_free(pos: Vector3, dir: Vector3, probe_m: float, is_water: Callable) -> bool:
	if bool(is_water.call(pos + dir * probe_m)):
		return false
	for m: float in SHORE_NEAR:
		if m < probe_m and bool(is_water.call(pos + dir * m)):
			return false
	return true


## [lake] Dev: one line per physics tick of a held key on land (the wish, the turn the shore rule
## gave it, his speed, the step), and counts of what a held key must never meet at the water:
## put_backs (his step ended in the water and shore_settle moved him), flips (the slide changed
## sides from one tick to the next), still (ticks with a free way and no step); per tick the step
## he made, the step the rule allowed and how far his speed is from the speed the rule asks for.
## tools/walk_opening.gd reads them.
var _shore: Dictionary = {}  # shore_way's memory of the held key
static var shore_old: bool = false  # dev (--walk-opening-shore-old): the rule as it was, to count its dead pushes
static var shore_trace_on: bool = false
static var shore_trace: PackedStringArray = []
static var shore_stats: Dictionary = {}

static func shore_trace_start(on: bool) -> void:
	shore_trace_on = on
	shore_trace.clear()
	shore_stats = {"ticks": 0, "put_backs": 0, "flips": 0, "no_way": 0, "still": 0, "stopped": 0, "slid": 0, "hopped": 0, "hindered": 0, "pocket": 0, "side": 0, "path": 0.0, "steps": PackedFloat32Array(), "allowed": PackedFloat32Array(), "gap": PackedFloat32Array()}


func _shore_trace_line(raw: Vector3, wish: Vector3, from: Vector3, put_back: bool, motor_to: Vector3, motor_hv: Vector3) -> void:
	var u: Vector3 = up()
	var f: Basis = sphere_cam.get("frame") if sphere_cam and "frame" in sphere_cam else global_basis
	var east: Vector3 = (Vector3.UP.cross(u)).normalized()
	var north: Vector3 = u.cross(east)
	var hv: Vector3 = sphere_motor.hv if sphere_motor else velocity
	var step: Vector3 = global_position - from
	step -= u * step.dot(u)
	var turn: float = rad_to_deg(raw.signed_angle_to(wish, u)) if wish.length() > 0.001 else 0.0
	var side: int = 0 if absf(turn) < 1.0 else (1 if turn > 0.0 else -1)
	# Not the lake's doing: a slope that slows or turns him, a wall or a prop he slides along.
	var steep: float = SphereMath.tangent(sphere_motor.ground_normal, u).length() if sphere_motor else 0.0
	var hindered: bool = steep > 0.15 or (sphere_motor != null and not sphere_motor.hits.is_empty())
	if hindered:
		shore_stats["hindered"] += 1
	var ms: Vector3 = motor_to - from
	ms -= u * ms.dot(u)
	var allowed: PackedFloat32Array = shore_stats["allowed"]
	allowed.append(0.0 if hindered else wish.length() * stat("move_speed") * get_physics_process_delta_time())
	shore_stats["allowed"] = allowed
	# How far his speed is from the speed the rule asks for (m/s); -1 where nothing is asked or
	# something else holds him. With a way free this must shrink tick by tick.
	var dt: float = get_physics_process_delta_time()
	var gap: PackedFloat32Array = shore_stats["gap"]
	gap.append(-1.0 if hindered or wish.length() <= 0.001 else (SphereMath.tangent(wish, u) * stat("move_speed") - step / dt).length())
	shore_stats["gap"] = gap
	shore_stats["ticks"] += 1
	shore_stats["path"] += step.length()
	var steps: PackedFloat32Array = shore_stats["steps"]  # (a packed array in a Dictionary is a copy: put it back)
	steps.append(step.length())
	shore_stats["steps"] = steps
	if put_back:
		shore_stats["put_backs"] += 1
	if wish.length() <= 0.001:
		shore_stats["no_way"] += 1
	elif step.length() < 1e-5 and not hindered:
		shore_stats["still"] += 1
	if side != 0 and int(shore_stats["side"]) == -side:
		shore_stats["flips"] += 1
	if side != 0 or wish.length() <= 0.001:
		shore_stats["side"] = side
	shore_trace.append("f%d t%d key %6.1f deg -> %s, x%.2f | hv %.2f m/s at %6.1f deg | step %.4f m at %6.1f deg | cam %6.1f deg%s" % [
		Engine.get_process_frames(), Engine.get_physics_frames(),
		rad_to_deg(atan2(raw.dot(north), raw.dot(east))),
		"turn %+5.1f" % turn if wish.length() > 0.001 else "NO WAY   ",
		wish.length() / maxf(raw.length(), 0.001), hv.length(), rad_to_deg(atan2(hv.dot(north), hv.dot(east))),
		step.length(), rad_to_deg(atan2(step.dot(north), step.dot(east))),
		rad_to_deg(atan2((-f.z).dot(north), (-f.z).dot(east))),
		(" | stepped into the water (the motor's step %.4f m at %.1f deg, its speed %.2f m/s at %.1f deg): settled" % [ms.length(), rad_to_deg(atan2(ms.dot(north), ms.dot(east))), motor_hv.length(), rad_to_deg(atan2(motor_hv.dot(north), motor_hv.dot(east)))]) if put_back else ""])
	if bool(_shore.get("pocket", false)):
		shore_stats["pocket"] += 1
	if sphere_motor and (sphere_motor.altitude > sphere_motor.ride_height + 0.3 or not sphere_motor.grounded):
		shore_trace[-1] += " | up: %.2f m over what is under him, %.2f m over the planet's ground, %s" % [sphere_motor.altitude, sphere_motor.surface.altitude(global_position), "on the ground" if sphere_motor.grounded else "in the air"]
	if hindered:
		var who: PackedStringArray = []
		for h: KinematicCollision3D in (sphere_motor.hits if sphere_motor else []):
			var co: Object = h.get_collider()
			who.append("%s (normal up %.2f)" % [str((co as Node).get_path()).right(60) if co is Node else str(co), h.get_normal().dot(u)])
		shore_trace[-1] += " | steep %.2f, hits %s" % [steep, ", ".join(who)]
	if shore_trace.size() > 400:
		shore_trace = shore_trace.slice(200)


## [lake] After the move: `to` is in the water, though the rule gave the way `way` (this tick's
## shore_way answer). The body does not go where the key points: speed left from a boost or a turn
## still easing carries it, a steep bank or a collider he overlaps shoves it (0.5 m in a tick was
## seen), and a first step from rest is 1 mm, far inside the rule's nearest look (the tip of a lake
## corner fits in between). Putting him back with no speed froze him for as long as the key was
## held: the same step into the same water on every tick.
## While the rule gives a way he keeps it: from where he stood, the step his own speed makes along
## that way (`hv` over `delta`), or, where that is water too (a corner's tip), the nearest spot the
## rule looked at; he keeps the part of his speed that points along the way. No way: back where he
## stood, stopped.
## Returns [where he stands, his ground speed, what was done: 1 = his step along the way, 2 = the
## nearest spot the rule looked at, 0 = put back].
static func shore_settle(from: Vector3, to: Vector3, hv: Vector3, u: Vector3, way: Vector3, is_water: Callable, delta: float = 1.0 / 120.0) -> Array:
	var rise: Vector3 = u * (to - from).dot(u)  # [v11jump] along the ground only: a hop at the shore still rises and falls
	if way.length() > 0.001:
		var d: Vector3 = way.normalized()
		var keep: Vector3 = d * maxf(hv.dot(d), 0.0)
		var along: float = keep.length() * delta
		if along > 1e-5 and not bool(is_water.call(from + rise + d * along)):
			return [from + rise + d * along, keep, 1]
		if not bool(is_water.call(from + rise + d * SHORE_NEAR[0])):
			return [from + rise + d * SHORE_NEAR[0], keep, 2]
	var pos: Vector3 = from + rise
	if bool(is_water.call(pos)):  # a hair off the waterline after the ground-only step back: exactly where he stood
		pos = from
	return [pos, Vector3.ZERO, 0]


## Once per save: why he stopped, and the fix.
func _shore_hint() -> void:
	if GameState.flags.get("shore_hint", false) or stat("hover_water") >= 1.0:
		return
	GameState.flags["shore_hint"] = true
	EventBus.toast.emit(tr("Lumi can't swim. Hover Jets at the workbench let him float over lakes."), "info")


func _move(delta: float) -> void:
	var wish: Vector3 = Vector3.ZERO
	if _cubing <= 0.0:
		if sphere_motor:  # [orbit] stick is camera-local (x right, z back): read it in the camera's surface frame
			var mv: Vector3 = input.get_world_move(0.0)
			if input.get("world_space") == true:  # [orbB] the autoplay bot steers in world space
				wish = mv - up() * mv.dot(up())
			else:
				var f: Basis = sphere_cam.get("frame") if sphere_cam and "frame" in sphere_cam else global_basis
				wish = f.x * mv.x + f.z * mv.z
		else:
			wish = input.get_world_move(cam_yaw_provider.call())
	# [g9] With the scoop running he walks slower, and slower still while it is taking trash in
	# (scoop_work): a plain walk with the scoop held outran it and left two thirds of a lane behind.
	_scoop_busy = maxf(0.0, _scoop_busy - delta)
	var scoop_k: float = 1.0
	if input.scoop_held() and wish.length() > 0.1:
		scoop_k = scoop_work if _scoop_busy > 0.0 else scoop_walk
		# Trash right under the scoop's mouth (he is about to pass it): he creeps till it is in. In a
		# thick patch the scoop_work pace alone still outran the scoop (12 of 33 pieces of a lane left).
		_scoop_look -= delta
		if _scoop_look <= 0.0:
			_scoop_look = 0.1
			_scoop_near = tool == Tool.SCOOP and world != null and world.get("field") != null and compartment.can_accept(capacity()) \
				and Pace.find_scoop_target(world.field, scoop_origin(), forward(), SCOOP_NEAR_M, stat("scoop_width"), Pace.lift_class()) >= 0
		if _scoop_near:
			scoop_k = minf(scoop_k, scoop_crawl)
	else:
		_scoop_near = false
		_scoop_look = 0.0
	var speed: float = stat("move_speed") * scoop_k
	# Wading: Patch can't swim yet. Shallow lake water slows him and splashes.
	var here: int = world.field.hex_at_exact(global_position) if world and world.field else -1  # [v9a] as _water_at
	var hover: bool = can_hover_water()
	if here >= 0 and world.field.is_water(here) and not hover:  # [planet-tidewell] floats over water there
		speed *= 0.45
		if _tangent(velocity).length() > 0.5 and randf() < 0.15:
			Vfx.burst("soil", global_position + up() * 0.15, Color(0.6, 0.7, 0.75, 0.7), 0.3)
	# [v4bots] Owner item 54: no Hover Jets, no lakes. On land he stops at the shore (sliding along
	# it); already in the water (a load, a knock) he can still wade out.
	var shore: bool = here >= 0 and not hover and not world.field.is_water(here)
	var from: Vector3 = global_position
	var raw: Vector3 = wish
	var put_back: bool = false
	if shore and wish.length() > 0.01:
		wish = shore_clamp(wish, 0.9 + stat("move_speed") * delta * 4.0)
	else:
		_shore.clear()  # the key is let go (or he floats): the next press picks its side afresh
	# A heavy stack slows him a touch, never much.
	speed *= 1.0 - 0.03 * carried.size()
	if sphere_motor:
		sphere_motor.speed = speed
		var boost: bool = _cubing <= 0.0 and input.has_method("boost_held") and bool(input.call("boost_held"))
		# [v11jump] The hop: Space / A. Held = the full hop, a tap = a small one.
		sphere_motor.can_jump = can_hop()
		if input.get("enabled") == false:
			sphere_motor.clear_jump()  # a menu or a film took the keys: no remembered press fires later
		var jump: bool = input.has_method("jump_pressed") and bool(input.call("jump_pressed"))  # read every tick (a latched source forgets it here)
		jump = jump and sphere_motor.can_jump and not _use_takes_press()
		sphere_motor.jump_hold = input.has_method("jump_held") and bool(input.call("jump_held"))
		sphere_motor.step(self, wish, delta, boost, jump)
		_aim_scoop(delta, wish)
		_pocket_watch(delta, wish.length() > 0.3 or sphere_motor.jump_hold)
	else:
		var target: Vector3 = wish * speed
		var hv := Vector3(velocity.x, 0.0, velocity.z)
		var rate: float = ACCEL if target.length() > hv.length() else DECEL
		hv = hv.move_toward(target, rate * delta)
		velocity.x = hv.x
		velocity.z = hv.z
		velocity.y = 0.0 if is_on_floor() else velocity.y - GRAVITY * delta
		if wish.length() > 0.1:
			var target_yaw: float = atan2(-wish.x, -wish.z)
			rotation.y = lerp_angle(rotation.y, target_yaw, clampf(TURN_RATE * delta, 0.0, 1.0))
		move_and_slide()
	var motor_to: Vector3 = global_position
	var motor_hv: Vector3 = sphere_motor.hv if sphere_motor else velocity
	if shore and _water_at(global_position):  # [v4bots] his speed carried him past the probes: along the free way, or back
		var hv0: Vector3 = sphere_motor.hv if sphere_motor else velocity
		var r: Array = shore_settle(from, global_position, hv0, up(), Vector3.ZERO if shore_old else wish, _water_at, delta)
		if int(r[2]) != 0:
			# [lake] The step along the way is his to take only where nothing solid stands in it: a
			# quay wall that turns him to the water is a wall still (taken blind, each tick put him
			# 3 cm deeper into it, half a metre in the end, and it shoved him at the lake for good).
			var back: Array = shore_settle(from, global_position, hv0, up(), Vector3.ZERO, _water_at, delta)
			var at: Vector3 = back[0]
			if test_move(Transform3D(global_basis, at), (r[0] as Vector3) - at):
				r = [at, r[1], 0]
		global_position = r[0]
		if sphere_motor:
			sphere_motor.hv = r[1]
		velocity = up() * velocity.dot(up()) + (r[1] as Vector3)
		_shore_hint()
		put_back = true
		if shore_trace_on:
			shore_stats[["stopped", "slid", "hopped"][int(r[2])]] += 1
	if shore_trace_on and shore and raw.length() > 0.01:
		_shore_trace_line(raw, wish, from, put_back, motor_to, motor_hv)
	# Nudge cubes we bump into.
	var bumps: Array[KinematicCollision3D] = []
	if sphere_motor and sphere_motor.flat_slide:
		bumps = sphere_motor.hits  # [v6feel]
	else:
		for i: int in get_slide_collision_count():
			bumps.append(get_slide_collision(i))
	for col: KinematicCollision3D in bumps:
		var body: Object = col.get_collider()
		if body is JunkCube and not (body as JunkCube).carried:
			(body as JunkCube).apply_central_impulse(-col.get_normal() * 0.6)
	var hspeed: float = _tangent(velocity).length()
	var accel_w: Vector3 = (velocity - _prev_vel) / maxf(delta, 0.0001)
	_prev_vel = velocity
	var local_acc: Vector3 = global_transform.basis.inverse() * accel_w
	_stack_acc = local_acc.limit_length(30.0)  # [v6feel] the sway read velocity - _prev_vel after this line: always zero
	model.set_motion(hspeed, hspeed / maxf(stat("move_speed"), 0.1), Vector2(local_acc.x, -local_acc.z), delta)
	var now_moving: bool = hspeed > 0.6
	if now_moving != _moving:
		_moving = now_moving
		Vfx.burst("dust", global_position + up() * 0.1, Color(0.8, 0.65, 0.5, 0.7), 0.8)
		Audio.play("squeak", 1.0 if now_moving else 0.85, -10.0, 0.1, "lumi")  # [v6sound] gap: data/sound.json
		model.squash(0.25 if now_moving else -0.3)
	if now_moving:
		_idle_time = 0.0
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = 0.35
			Vfx.burst("dust", global_position + global_transform.basis.z * 0.5, Color(0.8, 0.65, 0.5, 0.45), 0.35)
		_distance_accum += hspeed * delta
		if _distance_accum > 1.0:
			GameState.inc_stat("distance_m", _distance_accum)
			_distance_accum = 0.0
	else:
		_idle_time += delta


## [g9] Standing with the scoop running, Lumi turns with the view: the player sweeps the beam over
## the trash with the mouse, the trackpad or the right stick instead of shuffling his feet to aim.
## Only what the player turns by hand counts (the view's own lazy follow does not), only while he
## stands, and never faster than AIM_MAX rad/s (what is over waits, up to a half turn).
const AIM_MAX: float = 5.0
var _aim_left: float = 0.0


func _aim_scoop(delta: float, wish: Vector3) -> void:
	if sphere_cam == null or not "look_yaw" in sphere_cam:
		return
	var turned: float = float(sphere_cam.get("look_yaw"))
	sphere_cam.set("look_yaw", 0.0)
	var aiming: bool = tool == Tool.SCOOP and input.scoop_held() and wish.length() < 0.05 and _cubing <= 0.0 \
		and sphere_motor.grounded and sphere_motor.hv.length() < 0.5 and not cine_hold and input.get("world_space") != true
	if not aiming:
		_aim_left = 0.0
		return
	_aim_left = clampf(_aim_left + turned, -PI, PI)
	var step: float = clampf(_aim_left, -AIM_MAX * delta, AIM_MAX * delta)
	if absf(step) < 1e-5:
		return
	_aim_left -= step
	sphere_motor.face(self, forward().rotated(up(), step))


## The part of v along the ground (drops the local-up component).
func _tangent(v: Vector3) -> Vector3:
	var u: Vector3 = up()
	return v - u * v.dot(u)


# --- Tools: plant and water ---------------------------------------------------------

func water_cap() -> float:
	return float(Economy.read_json("res://data/plants.json").get("water_tank", 30)) if _water_cap < 0.0 else _water_cap

var _water_cap: float = -1.0
var _no_slot_ms: int = -100000  # [v4grow]
var _plant_first_ms: int = -100000  # [v8seed]


## Where the can fills: a hub hex, and [v5play] on the globe anywhere on the yard (within
## REFILL_YARD_M of the workbench). Only some of the pad's hexes carry the hub flag there, and the
## bench's own hex doesn't: "Refill at the hub" did nothing by the bench or the pod.
const REFILL_YARD_M: float = 16.0
func at_water_refill() -> bool:
	if world == null or world.get("field") == null:
		return false
	var h: int = world.field.hex_at(global_position)
	if h >= 0 and world.field.hex_hub[h] == 1:
		return true
	if sphere_motor != null and world.has_method("bench_pos"):
		var b: Variant = world.call("bench_pos")
		return b is Vector3 and global_position.distance_to(b) < REFILL_YARD_M
	return false


func set_tool(t: int) -> void:
	if t != Tool.SCOOP and AutoGrow.on():
		return  # [v13goals] the scoop is Lumi's only tool: clean ground greens by itself
	if t != Tool.SCOOP and (world == null or world.get("garden") == null or not world.garden.unlocked()):
		EventBus.toast.emit(tr("Get the seed tin first: follow the beam to the greenhouse.") if GameState.flags.get("seed_signal", false)
			else tr("No seeds yet. Keep cleaning."), "info")  # [v8seed]
		return
	if t == tool:
		return
	tool = t
	Audio.play("servo", 1.2 + t * 0.1, -10.0)
	EventBus.tool_changed.emit(t)


func _handle_tools(delta: float) -> void:
	if input is PlayerInput and (input as PlayerInput).enabled:
		if Input.is_action_just_pressed("tool_scoop"):
			set_tool(Tool.SCOOP)
		elif Input.is_action_just_pressed("tool_plant"):
			set_tool(Tool.PLANT)
		elif Input.is_action_just_pressed("tool_water"):
			set_tool(Tool.WATER)
	if _water_cap < 0.0:
		_water_cap = float(Economy.read_json("res://data/plants.json").get("water_tank", 30))
	# Refill at the hub's water barrel (anywhere in the yard).
	if at_water_refill():
		if water < _water_cap:
			water = minf(_water_cap, water + delta * 8.0)
	if world == null or world.get("garden") == null or _cubing > 0.0:
		return
	var g: Garden = world.garden
	_plant_t -= delta
	_water_t -= delta
	if not input.scoop_held():
		return
	if tool == Tool.PLANT and _plant_t <= 0.0:
		_plant_t = 0.65
		var s: int = g.free_slot_near(global_position, forward())
		if s < 0 and Time.get_ticks_msec() - _no_slot_ms > 2500:  # [v4grow] [v8seed] always say why nothing went in
			_no_slot_ms = Time.get_ticks_msec()
			Audio.play("buzz", 1.2, -12.0)
			EventBus.toast.emit(plant_refusal_text(g.plant_refusal(global_position, forward())), "info")
		if s >= 0:
			if g.plant(s):
				model.set_scooping(true)
				model.shudder(0.15)
			else:
				Audio.play("buzz", 1.2, -10.0)
				EventBus.toast.emit(tr("Out of seeds. Blooming plants drop more."), "info")
				_plant_t = 2.0
	elif tool == Tool.WATER and _water_t <= 0.0:
		_water_t = 0.25
		if int(GameState.stats.get("plants_planted", 0)) == 0 and GameState.can_afford("seeds", BigNum.from_float(1.0)) \
				and Time.get_ticks_msec() - _plant_first_ms > 2500:  # [v8seed] watering before the first seed is in
			_plant_first_ms = Time.get_ticks_msec()
			EventBus.toast.emit(Tutorial.glyphs(tr("Plant first: press  {tool_plant}  for the seed")), "info")
		if water <= 0.0:
			Audio.play("buzz", 1.0, -12.0)
			_water_t = 1.5
			EventBus.toast.emit(tr("Watering can is empty. Refill at the base."), "info")
			return
		# The old can leaks: a bit is lost with every pour (an upgrade fixes it).
		water = maxf(0.0, water - (1.0 if GameState.level_of("fix_can") > 0 else 1.3))
		var spot: Vector3 = global_position + forward() * 1.3
		Vfx.burst("soil", spot + up() * 0.6, Color(0.55, 0.75, 1.0, 0.8), 0.7)
		Vfx.burst("dust", spot + up() * 0.05, Color(0.6, 0.75, 0.9, 0.4), 0.3)
		if randf() < 0.5:
			Audio.play("steam", 1.8, -16.0)
		for slot: int in g.planted_near(global_position, forward()):
			g.water(slot, 60.0)  # [v5play] planted_near lists a plant once now (it came twice: 2 x 30)


## [v8seed] The line for a refused seed (Garden.plant_refusal's reason).
func plant_refusal_text(why: String) -> String:
	match why:
		"seeds":
			return tr("Out of seeds. Blooming plants drop more.")
		"dirty":
			return tr("Clean this hex first. Seeds need clean ground.")
		"full":
			return tr("Something is growing here already. Try a free spot.")
	return tr("Seeds need soil, not road or the pad. Try the greenhouse beds.") if int(GameState.stats.get("plants_planted", 0)) == 0 \
		else tr("Seeds need soil, not road or the pad.")


# --- Scooping -----------------------------------------------------------------

## [v11jump] How far ahead of Lumi's middle the scoop reaches from (--city-walk counts it).
const SCOOP_AHEAD: float = 0.25


func scoop_origin() -> Vector3:
	return global_position + up() * 0.2 - global_transform.basis.z * SCOOP_AHEAD


func forward() -> Vector3:
	return -global_transform.basis.z


func _handle_scoop(delta: float) -> void:
	if world == null or _cubing > 0.0:
		return
	var holding: bool = input.scoop_held()
	if not holding:
		_scoop_timer = 0.0
		_trail_from = Vector3.ZERO
		return
	model.set_scooping(true)
	_trail_step(delta)
	_sweep_timer -= delta
	if _sweep_timer <= 0.0 and world.get("litter") != null:
		_sweep_timer = 0.08
		var swept: int = world.litter.sweep(scoop_origin() + forward() * 0.9, stat("scoop_width") * 0.55)
		if swept > 0:
			Vfx.burst("dust", scoop_origin() + forward() * 0.9, Color(0.62, 0.58, 0.52, 0.35), 0.3)
			if randf() < 0.35:
				Audio.play("whoosh", randf_range(1.4, 1.8), -18.0, 0.04, "sweep")  # [v6sound]
	var cap: float = capacity()
	if not compartment.can_accept(cap):
		if _buzz_cooldown <= 0.0:
			_buzz_cooldown = 0.8
			Audio.play("buzz", 1.0, -8.0, 0.04, "chest")  # [sound] tagged: once per full chest, at the clink's level (data/sound.json "chest:buzz")
			model.shudder(0.12)
			rumble(0.35, 0.0, 0.12)  # [v6feel] chest full
			EventBus.compartment_changed.emit(compartment.fill, cap)  # HUD shakes the meter
		return
	# Magnet arm: pull nearby junk toward the scoop.
	var mag: float = stat("magnet_radius")
	if mag > 0.0:
		if sphere:  # [orbit] pull along the ground (local up)
			var field: HexField = world.field
			for pid: int in field.pieces_within(scoop_origin(), stat("scoop_reach") + mag):
				var to_me: Vector3 = _tangent(scoop_origin() - field.piece_pos[pid])
				if to_me.length() > 0.4:
					world.view.move_piece(pid, field.piece_pos[pid] + to_me.normalized() * minf(2.5 * delta, to_me.length()))
		else:
			Pace.magnet_step(self, world.field, world.view, scoop_origin(), stat("scoop_reach") + mag, delta)  # [pace] capped, smooth, liftable only
	_scoop_timer -= delta
	if _scoop_timer > 0.0:
		return
	# Multi-Lock: one laser per piece, several pieces per pulse once upgraded.
	var locks: int = maxi(1, int(round(stat("pickup_count"))))
	var took: int = 0
	for k: int in locks:
		if k > 0 and not compartment.can_accept(cap):
			break
		var pid: int = Pace.find_scoop_target(world.field, scoop_origin(), forward(), stat("scoop_reach"), stat("scoop_width"), Pace.lift_class())  # [pace] Lift Strength
		if pid < 0:
			if k == 0 and not Pace.press_hint(self, world.field):  # [orbC] stuck with a part-full chest: say "press"
				Pace.heavy_hint(self, world.field, scoop_origin(), forward(), stat("scoop_reach"), stat("scoop_width"))  # [pace]
			break
		var extra: PackedInt32Array = world.field.cluster_extra(pid)  # [world2] gen-2 junk is finer: grab the little cluster
		_take_piece(pid)
		took += 1
		for e: int in extra:
			if world.field.piece_alive[e] == 1 and compartment.can_accept(cap):
				_take_piece(e)
	if took > 0:
		_scoop_timer = 1.0 / maxf(stat("scoop_rate"), 0.5)
		_scoop_busy = _scoop_timer + 0.2  # [g9] he works the trash in reach before he moves on


## [g9] The swept path: while the scoop is held and he moves, the ground under its mouth is marked
## swept (art/clean_trail.gd draws it), one unbroken strip as wide as the scoop. Only ground the
## scoop has really cleared: not with a full chest (he walks over the trash then), and not while
## any piece, liftable or not, still lies within SCOOP_NEAR_M of the mouth (looked at ten times a
## second; with move.scoop_crawl he waits there for what he can lift, so the strip seldom breaks).
const TRAIL_AHEAD_M: float = 0.3
var _trail_from := Vector3.ZERO
var _trail_look: float = 0.0
var _trail_clear: bool = false
var trail_m: float = 0.0  # (for checks) metres of strip laid
var trail_on: bool = true  # (for checks) false = no strip, to time it against


func _trail_step(delta: float) -> void:
	var field: Variant = world.get("field") if world else null
	if sphere_motor == null or not sphere_motor.grounded or not (field is SphereField) or not compartment.can_accept(capacity()):
		_trail_from = Vector3.ZERO
		return
	_trail_look -= delta
	if _trail_look <= 0.0:
		_trail_look = 0.1
		_trail_clear = (field as SphereField).find_scoop_target_sized(scoop_origin(), forward(), SCOOP_NEAR_M, stat("scoop_width"), 99) < 0
	if not _trail_clear:
		return  # the strip waits where it is; once the mouth is clear it is laid up to him in one piece
	var at: Vector3 = scoop_origin() + forward() * TRAIL_AHEAD_M
	if _trail_from == Vector3.ZERO:
		_trail_from = at
		return
	var step: float = at.distance_to(_trail_from)
	if step < 0.03:
		return
	if step < 10.0 and trail_on:  # (further: he was put somewhere else)
		CleanTrail.sweep(_trail_from, at, stat("scoop_width") * 0.5, _scoop_busy > 0.0)
		trail_m += step
	_trail_from = at


func _take_piece(pid: int) -> void:
	var field: HexField = world.field
	var type_id: String = Economy.junk_ids[field.piece_type[pid]]
	var vol: float = field.piece_vol[pid]
	var whole: bool = true
	if field.has_method("bite"):  # [orbB] globe pieces are heavy: a flat scoop pulse's worth per take
		vol = float(field.call("bite", pid, SphereField.FLAT_BITE_VOL))
		whole = bool(field.call("is_whole_take", pid, vol))
	var start_xf: Transform3D = world.view.piece_transform(pid)
	var mesh: Mesh = world.view.piece_mesh(pid)
	var color: Color = Color.html(str(Economy.junk_types[type_id].get("cube_color", "#888888")))
	compartment.reserve(vol)
	if world.get("events") != null:
		world.events.on_patch_take(pid, vol)  # [events] streak
	if whole:
		world.collect_piece(pid)
	elif world.has_method("piece_bitten"):  # [orbB] the piece stays; its cell's junk goes down
		world.call("piece_bitten", pid)
	# Tractor beam show (pooled, see PickupFx): lock-on reticle, twin lasers, lift with arcs,
	# compress to light and stream into the chest hopper. Big pieces get a heavier, slower take.
	var big: bool = vol >= BIG_PIECE_VOL
	if big:
		rumble(0.25, 0.2, 0.12)  # [v6feel] a heavy piece leaves the ground
	var dur: float = 0.52 if big else 0.4
	# [scoop] One grab per take, timed to the flight: the claw shuts as the piece reaches it, pulls it
	# in and the body takes its weight as it drops into the hopper (a heavy bite dips deeper).
	model.scoop_take(clampf(vol / BIG_PIECE_VOL, 0.0, 1.0), dur)
	pickup_fx.launch(mesh, start_xf, dur, big, color)
	# Arrival is timer-driven so a cut-short animation can never leave volume stuck as pending.
	get_tree().create_timer(dur, false).timeout.connect(func() -> void:
		if is_instance_valid(self):
			_piece_arrived(type_id, vol, color))


func _piece_arrived(type_id: String, vol: float, color: Color) -> void:
	compartment.add(type_id, vol)
	_maybe_salvage_part(type_id)
	world.salvage_materials(type_id, vol)
	GameState.add_junk_removed(type_id, vol)
	_scoop_combo = mini(_scoop_combo + 1, 10)
	_combo_timer = 0.7
	Audio.play_ladder("clink", _scoop_combo - 1, -7.0, "scoop")  # [first] gentle combo ladder
	# [scoop] The body's squash as it lands is the model's (scoop_take's gulp, sized by the piece).
	var cap: float = capacity()
	EventBus.junk_scooped.emit(type_id, global_position)
	EventBus.compartment_changed.emit(compartment.fill, cap)
	var band: Array = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
	model.set_fill(compartment.ratio(cap), band)
	var in_band: bool = compartment.in_perfect_band(cap, band)
	if in_band and not _was_in_band:
		Audio.play("ding", 1.0, -6.0, 0.04, "band")  # [polish] tagged: data/sound.json sound_db "band:ding" mutes it (the bale's own ding rewards)
		model.flash()
	_was_in_band = in_band
	if stat("auto_compactor") >= 1.0 and Pace.baler_unlocked() and not compartment.can_accept(cap) and _cubing <= 0.0:  # [pace]
		start_cube()


# --- Cubing -------------------------------------------------------------------

var _empty_bale_ms: int = -100000


func _handle_cubing(delta: float) -> void:
	if _cubing > 0.0:
		_cubing -= delta
		var t: float = 1.0 - _cubing / CUBE_TIME  # 0..1 through the cycle
		# Ram down (0-0.5), ram up + hatch open (0.5-0.7), eject (0.68), hatch closes (0.8-1.0).
		model.press(clampf(t / 0.5, 0.0, 1.0) if t < 0.55 else clampf(1.0 - (t - 0.55) / 0.2, 0.0, 1.0))
		model.open_hatch(clampf((t - 0.5) / 0.15, 0.0, 1.0) if t < 0.8 else clampf(1.0 - (t - 0.8) / 0.2, 0.0, 1.0))
		if t > 0.3 and not _crunched:
			_crunched = true
			Audio.play("crunch", 0.85, -3.0)
			FeelFx.bale_press(self)  # [first] squash/stretch, thunk, small shake
			rumble(0.5, 0.7, 0.25)  # [v6feel] was pad 0 always, also for the autoplay bot
		if not _cube_spawned and t >= 0.68:
			_cube_spawned = true
			_spawn_cube()
		if _cubing <= 0.0:
			model.press(0.0)
			model.open_hatch(0.0)
		return
	if input.cube_pressed():
		if not Pace.baler_unlocked():  # [pace] the bale press is an upgrade
			Pace.baler_hint(self)
			return
		if compartment.is_empty() or compartment.pending > 0.0:
			if compartment.is_empty():
				Audio.play("buzz", 1.2, -10.0)
				if Time.get_ticks_msec() - _empty_bale_ms > 2500:  # [v9d] the bale key on an empty chest said nothing
					_empty_bale_ms = Time.get_ticks_msec()
					EventBus.toast.emit(tr("Your chest is empty. Pick up some trash first."), "info")
			return
		start_cube()


func start_cube() -> void:
	if compartment.is_empty() or not Pace.baler_unlocked():  # [pace]
		return
	_cubing = CUBE_TIME
	_cube_spawned = false
	_crunched = false
	model.shudder(CUBE_TIME * 0.45)
	Audio.play("hydraulic", 1.0, -4.0)
	Audio.play("groan", 1.0, -8.0)
	for vp: Vector3 in model.vent_points:
		Vfx.burst("steam", to_global(vp), Color(0.92, 0.92, 0.9, 0.5), 0.6)


func _spawn_cube() -> void:
	var cap: float = capacity()
	var contents: Dictionary = compartment.take_all()
	var info: Dictionary = Economy.evaluate_cube(contents, cap)
	if world.get("events") != null:
		info = world.events.apply_bale_bonus(info)  # [events] streak tier
	_was_in_band = false
	model.set_fill(0.0, [0.9, 1.0])
	EventBus.compartment_changed.emit(0.0, cap)
	var cube: JunkCube = JunkCube.create(info["value"], info)
	world.add_cube(cube)
	cube.global_position = to_global(model.back_hatch_point + Vector3(0, 0.05, 0.3))
	cube.global_basis = global_basis.orthonormalized()
	# Pushed out by the ram: slides off the lip and drops with weight.
	cube.linear_velocity = global_transform.basis.z * 1.4 + up() * 0.4
	cube.angular_velocity = global_transform.basis.x * -1.2
	Audio.play("clunk", 1.0, -4.0)
	GameState.inc_stat("cubes_made")
	var label: String = "+" + Settings.fmt(info["value"])
	var color: Color = Color(0.92, 0.94, 0.9)
	if info["perfect"]:
		GameState.inc_stat("perfect_cubes")
		label = tr("PERFECT BALE  %s") % label
		color = Color(1.0, 0.82, 0.4)
		Audio.play("ding", 0.9, -8.0)
		model.set_happy(1.0)
	elif info["lumpy"]:
		GameState.inc_stat("lumpy_cubes")
		label = tr("OVERSTUFFED  %s") % label
		color = Color(0.8, 0.78, 0.82)
	if info["pure"]:
		GameState.inc_stat("pure_cubes")
		label = tr("PURE  %s") % label
	if float(info.get("streak_bonus", 0.0)) > 0.0:
		label += tr("  (streak +%d%%)") % int(round(float(info["streak_bonus"]) * 100.0))
	Vfx.float_text(global_position + up() * 1.9, label, color, 0.45, 0.7)
	EventBus.cube_made.emit(info)
	get_tree().create_timer(1.5).timeout.connect(func() -> void: if is_instance_valid(model): model.set_happy(0.5))


# --- Carrying -----------------------------------------------------------------

## [v9a] Goal audit: with a bale lying by the bench, E picked it up, the next E put it down, and
## the bench never opened. At the bench with empty hands E (and its prompt) is the bench's.
func _bench_first() -> bool:
	return carried.is_empty() and world != null and world.has_method("near_bench") and bool(world.call("near_bench"))


func _handle_interact() -> void:
	if _cubing > 0.0:
		return
	if input.interact_pressed():
		# [v9a] The same order as the prompt (_update_hints): a bale in reach first, then the buried
		# part. A bale pressed over a buried part showed "pick up" and E dug the part instead (the
		# opening walk: "bale: E picks it up").
		var c: JunkCube = nearest_loose_cube()
		if c and carried.size() < carry_cap() and not _bench_first():
			pick_up(c)
		elif detector.can_dig() and carried.is_empty():
			detector.dig(_on_part_found)
		elif not carried.is_empty():
			place_top_cube()
		elif world and world.has_method("try_interact"):
			world.try_interact(self)
	elif input.drop_pressed() and not carried.is_empty():
		place_top_cube()


## Electronics (and rarely metal) junk sometimes yields a usable robot part.
func _maybe_salvage_part(type_id: String) -> void:
	var chance: float = float(Economy.robot_cfg.get("part_drop", {}).get(type_id, 0.0))
	if randf() >= chance:
		return
	var rar: Array = Economy.parts.get("rarities", [])
	var roll: float = randf() * 100.0
	var r: int = 0
	var acc: float = 0.0
	for i: int in rar.size():
		acc += float(rar[i]["weight"])
		if roll <= acc:
			r = i
			break
	var t: int = randi() % Economy.parts.get("types", [1]).size()
	RobotParts.salvage(t, r)  # [ui2] salvaged robot parts pay Parts
	var rd: Dictionary = Economy.rarity(r)
	EventBus.toast.emit(tr("Found: %s") % L10nFmt.part_label(tr(str(rd.get("name", ""))), tr(str(Economy.part_type(t).get("name", "part")))) + "  " + RobotParts.gain_text(r), "reward")  # [v4calm] cut  [i18n2] [ui2]
	Audio.play("ding", 1.3, -10.0)


func _on_part_found(idx: int) -> void:
	var f: HexField = world.field
	var t: int = f.part_type[idx]
	var r: int = f.part_rarity[idx]
	GameState.inc_stat("parts_found")
	RobotParts.salvage(t, r)  # [ui2] pays Parts at the rarity's value
	var rar: Dictionary = Economy.rarity(r)
	var pt: Dictionary = Economy.part_type(t)
	var col: Color = UITheme.rarity_color(r)
	var pos: Vector3 = f.part_pos[idx]
	# The part surfaces: a dirty little prop pops up and glints in its rarity color.
	var mi := MeshInstance3D.new()
	mi.mesh = AssetLib.model_mesh(str(pt.get("model", "metal_toolbox")))
	get_tree().current_scene.add_child(mi)
	var pu: Vector3 = up()  # [v6feel] local up: on the globe the part rose along world +Y, sideways out of the ground
	mi.global_basis = global_basis.orthonormalized()
	mi.global_position = pos - pu * 0.3
	var tw := mi.create_tween()
	tw.tween_property(mi, "global_position", pos + pu * 0.6, 0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.8)
	tw.tween_property(mi, "global_position", to_global(model.chest_point), 0.35)
	tw.tween_callback(mi.queue_free)
	Vfx.burst("sparkle", pos + pu * 0.6, col, 0.7)
	Audio.play("ding", 1.0 if r < 3 else 0.8, -6.0)
	if r >= 3:
		Audio.play("fanfare", 1.0, -8.0)
	Vfx.float_text(pos + pu * 1.4, L10nFmt.part_label(tr(str(rar.get("name", ""))), tr(str(pt.get("name", "Part")))), col, 0.55, 0.8)  # [i18n2]
	EventBus.toast.emit(tr("Found: %s") % L10nFmt.part_label(tr(str(rar.get("name", ""))), tr(str(pt.get("name", "part")))) + "  " + RobotParts.gain_text(r), "reward")  # [v4calm] cut  [i18n2] [qafix] QA #20: name the Parts it paid


func nearest_loose_cube() -> JunkCube:
	var best: JunkCube = null
	var best_d: float = PICKUP_RANGE
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c: JunkCube = n
		if c.carried or c.claimed:
			continue
		var d: Vector3 = c.global_position - global_position
		d -= up() * d.dot(up()) * 0.5
		# Prefer cubes in front.
		var score: float = d.length() - maxf(0.0, d.normalized().dot(forward())) * 0.4
		if score < best_d:
			best_d = score
			best = c
	return best


func pick_up(c: JunkCube) -> void:
	c.set_carried(true)
	c.reparent(_stack_root, true)
	carried.append(c)
	# [v6feel] No tween: _update_stack places every carried bale each physics tick. A tween lost to
	# that write whenever Lumi moved during the lift (the physics server hands a moving frozen body
	# its last transform back before each tick), and the bale stayed at ground height inside him.
	_seat_stack()
	_lifts[c.get_instance_id()] = [_stack_root.to_local(c.global_position), 0.0, _stack_root.global_basis.inverse() * c.global_basis, randf_range(-0.15, 0.15)]
	Audio.play("pop", 0.8, -6.0)
	model.squash(-0.2)
	c.squish(0.2)
	rumble(0.2, 0.35, 0.1)


## [v6feel] The way up: out to arm's length from Lumi's middle first, then over his head and down
## onto the stack, so a bale picked up from right behind him never passes through his body.
static func lift_point(from: Vector3, rest: Vector3, t: float) -> Vector3:
	var flat := Vector2(from.x, from.z)
	var out: Vector2 = (flat.normalized() if flat.length() > 0.05 else Vector2(0, 1)) * maxf(flat.length(), LIFT_CLEAR)
	var top: float = maxf(rest.y, from.y) + 0.45
	var p1 := Vector3(out.x, lerpf(from.y, top, 0.75), out.y)
	var p2 := Vector3(out.x * 0.7, top + 0.25, out.y * 0.7)
	var e: float = clampf(t, 0.0, 1.0)
	e = e * e * (3.0 - 2.0 * e)
	return from.bezier_interpolate(p1, p2, rest, e)

const LIFT_CLEAR: float = 1.15


func _stack_height(index: int) -> float:
	var h: float = 0.0
	for i: int in index:
		h += carried[i].size
	return h + carried[index].size * 0.5 if index < carried.size() else h


## Removes the top carried cube (for the Depot). Returns null when empty.
func pop_carried_cube() -> JunkCube:
	if carried.is_empty():
		return null
	var c: JunkCube = carried.pop_back()
	# Hand it back to the world's Cubes node so it persists (Depot/stations reparent it again).
	var root: Node = world.get_node_or_null("Cubes") if world else null
	c.reparent(root if root else get_tree().current_scene, true)
	return c


## Places the top carried cube in front: on the ground or on top of a cube already there (towers!).
func place_top_cube() -> void:
	var c: JunkCube = pop_carried_cube()
	if c == null:
		return
	if sphere:
		_place_cube_sphere(c)
		return
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var front: Vector3 = JunkCube.free_spot(space, global_position, forward(), c.size)  # [world2] never into a wall or prop
	var q := PhysicsRayQueryParameters3D.create(front + Vector3(0, 2.5, 0), front + Vector3(0, -1.0, 0), 1 | 4 | PhysLayers.MOUND)  # [world2] from just above (not onto roofs), heaps count
	var hit: Dictionary = space.intersect_ray(q)
	var y: float = 0.0
	if not hit.is_empty():
		y = (hit["position"] as Vector3).y
		if hit["collider"] is JunkCube:
			front = (hit["collider"] as JunkCube).global_position
			front.y = y
	var dest: Vector3 = front + Vector3(0, c.size * 0.5 + 0.02, 0)
	var start: Vector3 = c.global_position
	var tw := c.create_tween()
	tw.tween_method(func(t: float) -> void:
		var top: Vector3 = (start + dest) * 0.5 + Vector3(0, 0.6, 0)
		c.global_position = start.lerp(top, t).lerp(top.lerp(dest, t), t)
		, 0.0, 1.0, 0.2)
	tw.tween_callback(func() -> void:
		c.rotation = Vector3(0, rotation.y, 0)
		c.set_carried(false)
		c.linear_velocity = Vector3.ZERO
		Audio.play("thud", 1.0, -6.0)
		rumble(0.15, 0.3, 0.08)  # [v6feel]
		c.squish(0.18))
	model.squash(0.2)


## [orbit] place_top_cube on a round planet: everything along the local up.
func _place_cube_sphere(c: JunkCube) -> void:
	var front: Vector3 = global_position + forward() * 1.25
	var u: Vector3 = sphere.up_at(front)
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(front + u * 2.5, front - u * 1.0, 1 | 4 | PhysLayers.MOUND)
	var hit: Dictionary = space.intersect_ray(q)
	var base: Vector3 = sphere.ground(u)
	if not hit.is_empty():
		var hp: Vector3 = hit["position"]
		base = front + u * (hp - front).dot(u)
		if hit["collider"] is JunkCube:
			var cp: Vector3 = (hit["collider"] as JunkCube).global_position
			base = cp + u * (hp - cp).dot(u)
	var dest: Vector3 = base + u * (c.size * 0.5 + 0.02)
	var start: Vector3 = c.global_position
	var rest_basis: Basis = global_basis.orthonormalized()
	var tw := c.create_tween()
	tw.tween_method(func(t: float) -> void:
		var top: Vector3 = (start + dest) * 0.5 + u * 0.6
		c.global_position = start.lerp(top, t).lerp(top.lerp(dest, t), t)
		, 0.0, 1.0, 0.2)
	tw.tween_callback(func() -> void:
		c.global_basis = rest_basis
		c.set_carried(false)
		c.linear_velocity = Vector3.ZERO
		Audio.play("thud", 1.0, -6.0)
		rumble(0.15, 0.3, 0.08)  # [v6feel]
		c.squish(0.18))
	model.squash(0.2)


# [v7look] The carry rig: a chunky lift tray under the stack (gunmetal, a hazard-yellow lip) held by a
# soft beam from Lumi's head. At 960x540 his raised arms can't be made out, so a bale riding over his
# head read as floating; the tray and the beam say "he is holding it".
var _carry_rig: Node3D
var _rig_tray: Node3D
var _rig_beam: MeshInstance3D
var _rig_beam_mat: StandardMaterial3D
var _rig_k: float = 0.0


func _build_carry_rig() -> void:
	_carry_rig = Node3D.new()
	_carry_rig.name = "CarryRig"
	_stack_root.add_child(_carry_rig)
	_rig_tray = Node3D.new()
	_carry_rig.add_child(_rig_tray)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.25, 0.27, 0.3)
	metal.roughness = 0.45
	metal.metallic = 0.4
	var lip := StandardMaterial3D.new()
	lip.albedo_color = Color(0.96, 0.74, 0.16)
	lip.roughness = 0.5
	var tray := MeshInstance3D.new()  # unit size; scaled to the bale under it
	tray.mesh = ProcMesh.rounded_box(Vector3(1.0, 0.05, 1.0), 0.02, 2)
	tray.material_override = metal
	tray.position = Vector3(0, -0.03, 0)
	tray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig_tray.add_child(tray)
	var band := MeshInstance3D.new()
	band.mesh = ProcMesh.rounded_box(Vector3(1.06, 0.035, 1.06), 0.015, 2)
	band.material_override = lip
	band.position = Vector3(0, -0.065, 0)
	band.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rig_tray.add_child(band)
	_rig_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.3
	cyl.bottom_radius = 0.09
	cyl.height = 1.0
	cyl.radial_segments = 16
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	_rig_beam.mesh = cyl
	_rig_beam_mat = StandardMaterial3D.new()
	_rig_beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rig_beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	# mixed, not added: an additive beam vanished against bright sand at Low
	_rig_beam_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rig_beam_mat.no_depth_test = false
	_rig_beam.material_override = _rig_beam_mat
	_rig_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_carry_rig.add_child(_rig_beam)
	_carry_rig.visible = false


func _update_carry_rig(delta: float) -> void:
	if _carry_rig == null:
		return
	_rig_k = move_toward(_rig_k, 1.0 if not carried.is_empty() else 0.0, delta * 6.0)
	_carry_rig.visible = _rig_k > 0.01
	if not _carry_rig.visible:
		return
	var w: float = (carried[0].size if not carried.is_empty() else 0.6) * 1.08
	_rig_tray.scale = Vector3(w, 1.0, w) * lerpf(0.4, 1.0, _rig_k)
	var gap: float = maxf(CarryPoint.GAP - 0.02, 0.05)  # from the tray's lip down into the top of his head
	_rig_beam.scale = Vector3(1.0, gap, 1.0) * Vector3(_rig_k, 1.0, _rig_k)
	_rig_beam.position = Vector3(0, -0.08 - gap * 0.5, 0)
	var col: Color = LumiStyle.laser_of(model) if model else Color(0.55, 0.9, 1.0)
	_rig_beam_mat.albedo_color = Color(col.lightened(0.15), 0.42 * _rig_k * (0.85 + 0.15 * sin(Time.get_ticks_msec() * 0.006)))


## [v6feel] The stack's base rides Lumi's floating body (bob, lean, squash), a fixed gap over his head.
func _seat_stack() -> void:
	_stack_root.transform = CarryPoint.frame(model, self) * Transform3D(Basis.IDENTITY, CarryPoint.of(model, self))


func _update_stack(delta: float) -> void:
	model.carrying = not carried.is_empty()
	_update_carry_rig(delta)
	if not carried.is_empty():
		_seat_stack()  # [world2] held clearly above Lumi, not inside him
	# Wobbly spring sway driven by acceleration.
	var acc: Vector3 = _stack_acc
	_stack_sway_v += (Vector2(acc.z, -acc.x) * 0.45 - _stack_sway * 60.0 - _stack_sway_v * 7.0) * delta
	_stack_sway += _stack_sway_v * delta
	_stack_sway = _stack_sway.clamp(Vector2(-0.35, -0.35), Vector2(0.35, 0.35))
	for i: int in carried.size():
		var c: JunkCube = carried[i]
		var k: float = float(i + 1) / maxf(carried.size(), 1.0)
		# [v6feel] The whole transform, every tick (see pick_up). The stack leans from its base: a
		# bale's lean also lifts it by what its low edge would drop, so it never dips toward his head.
		var tilt := Vector2(_stack_sway.x * 0.5 * k, _stack_sway.y * 0.5 * k)
		var rest := Vector3(-_stack_sway.y * k * 0.6 * (i + 1) * 0.5, _stack_height(i) + c.size * 0.5 * (absf(sin(tilt.x)) + absf(sin(tilt.y))), _stack_sway.x * k * 0.6 * (i + 1) * 0.5)
		var id: int = c.get_instance_id()
		var yaw: float = float(c.get_meta("stack_yaw", 0.0))
		if _lifts.has(id):
			var l: Array = _lifts[id]
			l[1] = float(l[1]) + delta
			var t: float = float(l[1]) / LIFT_TIME
			if t >= 1.0:
				_lifts.erase(id)
				c.set_meta("stack_yaw", float(l[3]))
				yaw = float(l[3])
			else:
				var e: float = t * t * (3.0 - 2.0 * t)
				c.position = lift_point(l[0], rest, t)
				c.basis = (l[2] as Basis).orthonormalized().slerp(Basis.from_euler(Vector3(tilt.x, float(l[3]), tilt.y)), e)
				continue
		c.position = rest
		c.rotation = Vector3(tilt.x, yaw, tilt.y)
	if not _lifts.is_empty() and _lifts.size() > carried.size():  # a bale left the stack mid-lift
		for id: int in _lifts.keys():
			if not carried.any(func(c: JunkCube) -> bool: return c.get_instance_id() == id):
				_lifts.erase(id)


# --- Hints / idle ---------------------------------------------------------------

func _update_hints(delta: float) -> void:
	if cine_hold:  # [v9intro]
		prompt = ""
		_idle_time = 0.0
		return
	prompt = ""
	var look: Variant = null
	var near_cube: JunkCube = nearest_loose_cube()
	if near_cube and carried.size() < carry_cap() and not _bench_first():
		prompt = "pick_up"
		look = near_cube.global_position
	elif not carried.is_empty():
		var depot: Node3D = world.depot if world else null
		if depot:
			look = depot.global_position
			prompt = "place" if not (depot as Depot).pad_contains(global_position) else ""
	elif world and world.field:
		var pid: int = world.field.find_scoop_target(scoop_origin(), forward(), stat("scoop_reach") + 2.0, stat("scoop_width") + 1.5)
		if pid >= 0:
			look = world.field.piece_pos[pid]
	if prompt == "" and detector.can_dig() and carried.is_empty():
		prompt = "dig"
	if world and world.has_method("interact_prompt") and prompt == "":
		prompt = world.interact_prompt(self)
	if _cubing > 0.0:  # [v9a] E waits out the press (_handle_interact): offer nothing meanwhile. With the
		prompt = ""  # auto-compactor the prompt said "Repair outpost" while E did nothing (travel walk).
	model.look_toward(look)
	_update_aim()
	# Idle: he settles, looks about, now and then fidgets; much later he dozes off (player/lumi_idle.gd).
	if model.holding:  # [v10ui] the map in his hands: the player is turning it, not away (a snore's "z" floated over the globe)
		_idle_time = 0.0
	_idle_time = idle_life.tick_patch(self, delta, _idle_time)  # [idle] the clock stops while he is busy
	model.sleeping = _idle_time > 45.0
	if idle_life.started != "" and idle_life.fidget_count == 1 and _idle_time < 20.0:  # [v4calm] item 50: one soft beep per idle stretch
		Audio.play("beep", 0.9, -20.0)
	if model.sleeping and fmod(_idle_time, 3.0) < delta:
		Vfx.float_text(global_position + up() * 1.8 + global_basis.x * 0.3, "z", Color(0.9, 0.9, 1.0), 0.7, 0.8)  # [v4calm] silent snore
	# Hex under the scoop for the HUD readout.
	if world and world.field:
		var h: int = world.field.hex_at(scoop_origin() + forward() * 1.0)
		if h != _focus_hex:
			_focus_hex = h
			world.view.set_focus_hex(h if h >= 0 and world.field.hex_hub[h] == 0 else -1)


## [v6feel] The dim reticle on the piece the next scoop pulse would take (none while the chest is
## full, while pressing, with a bale in hand to put down first, or with another tool out).
func _update_aim() -> void:
	var pid: int = -1
	if world and world.get("field") != null and world.get("view") != null and tool == Tool.SCOOP and _cubing <= 0.0 and compartment.can_accept(capacity()):
		pid = Pace.find_scoop_target(world.field, scoop_origin(), forward(), stat("scoop_reach"), stat("scoop_width"), Pace.lift_class())
	if pid < 0:
		pickup_fx.aim = null
		return
	var xf: Transform3D = world.view.piece_transform(pid)
	var mesh: Mesh = world.view.piece_mesh(pid)
	var sc: Vector3 = xf.basis.get_scale()
	pickup_fx.aim = xf.origin
	pickup_fx.aim_radius = clampf(mesh.get_aabb().size.length() * 0.5 * maxf(sc.x, maxf(sc.y, sc.z)), 0.06, 0.6) if mesh else 0.15


## [v6feel] Controller rumble for the things Lumi's body does (weak, strong 0..1; seconds). Only for
## a real player, scaled by the Shake setting, off with Reduced motion.
func rumble(weak: float, strong: float, secs: float) -> void:
	if not (input is PlayerInput) or not (input as PlayerInput).enabled or Settings.reduced_motion or Settings.shake_intensity <= 0.0:
		return
	var k: float = Settings.shake_intensity
	Input.start_joy_vibration(Settings.last_pad_device, clampf(weak * k, 0.0, 1.0), clampf(strong * k, 0.0, 1.0), secs)


func focus_hex() -> int:
	return _focus_hex


# --- Persistence ----------------------------------------------------------------

func to_dict() -> Dictionary:
	var c: Array = []
	for cube: JunkCube in carried:
		c.append(cube.to_dict())
	return {
		"pos": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y,
		"compartment": compartment.to_dict(),
		"carried": c,
	}


func from_dict(d: Dictionary) -> void:
	var p: Array = d.get("pos", [0.0, 0.0, 3.0])
	global_position = Vector3(float(p[0]), float(p[1]) + 0.05, float(p[2]))
	rotation.y = float(d.get("yaw", 0.0))
	restore_cargo(d)


## Portable cargo (compartment + carried stack): {"compartment": {...}, "carried": [cube dicts]}.
## Also used when Patch arrives by rocket with the cargo he took off with.
func restore_cargo(d: Dictionary) -> void:
	compartment.from_dict(d.get("compartment", {}))
	model.set_fill(compartment.ratio(capacity()), Economy.cube_rules.get("perfect_band", [0.9, 1.0]))
	EventBus.compartment_changed.emit(compartment.fill, capacity())
	for cd: Dictionary in d.get("carried", []):
		var cube: JunkCube = JunkCube.from_dict(cd)
		world.add_cube(cube)
		pick_up(cube)
