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
## A manually released bale is still kinematic for 0.2 s. Its landing
## transform lets a checkpoint put it down without disturbing the lift.
const DROP_POSE := &"manual_drop_pose"
const CUBE_TIME: float = 1.7
## Pieces at least this big get the heavy pickup animation.
const BIG_PIECE_VOL: float = 1.5
## [v6feel] Lumi's collision radius on a round planet.
const BODY_R: float = 0.5

var input: InputSource
var world: Node  # the slice scene: field, view, collect_piece(), depot
var cam_yaw_provider: Callable = func() -> float: return 0.0

var thermal := preload("res://systems/thermal_control.gd").new()
## The boost's charge: drains while he boosts on foot, refills by itself (player/boost_charge.gd).
var boost_charge := BoostCharge.new()
var compartment := Compartment.new()
var carried: Array[JunkCube] = []
var model: PatchModel
var pickup_fx: PickupFx

var _scoop_timer: float = 0.0
## [O082] The plain pulse period still to run since the last take. Letting go of the scoop clears
## only the Perfect pause on top of it, so tapping never pulses faster than holding.
var _pulse_left: float = 0.0
var _tap_skips: bool = false
var _incoming: Dictionary = {}  # timer ID -> [type, volume] already removed from the field
var _held_bites: Array[int] = []
var _magnet_arm := Pace.MagnetArm.new()
var _scoop_combo: int = 0
var _combo_timer: float = 0.0
var _cubing: float = 0.0
var _cube_spawned: bool = false
var _ejected_bale: JunkCube
var _crunched: bool = false
var _sweep_timer: float = 0.0
var _full_feedback_sent := false
var _prev_vel := Vector3.ZERO
var _moving: bool = false
var _idle_time: float = 0.0
## [idle] Settle, attention, fidgets, drowse and waking while he stands still (player/lumi_idle.gd).
var idle_life := LumiIdle.new()
## Left alone with a song playing, he dances to it (player/lumi_dance.gd).
var dance := LumiDance.new()
## [v9intro] A cinematic is acting with Lumi (story/intro.gd): no idle fidgets, no dozing off, and
## the model's eyes and gaze are left to the film (they were overridden every frame).
var cine_hold: bool = false
var hands_busy: bool = false  # he aims a throw (planet/games/throw_arm.gd): the scoop waits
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
var prompt_bill := {}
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
const GLIDE_SINK: float = 0.55   # how slowly he sinks while he glides, m/s (planet/games/, Beetle Bop)
var _hop_fx: Dictionary = {}  # [v11jump] data/patch.json "jump" (puff, dust and sound levels)
var water: float = 0.0
var _plant_t: float = 0.0
var _water_t: float = 0.0


func _ready() -> void:
	add_to_group("patch")
	collision_layer = 2
	collision_mask = 1 | 4 | PhysLayers.PROP | PhysLayers.ROBOT  # [world2] props are solid; robots: BotSolids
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
	add_child(dance)
	EventBus.upgrade_bought.connect(_refresh_chest_size)
	EventBus.upgrade_bought.connect(func(_id: String, _level: int) -> void: _forget_stats())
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
	sphere_motor.max_dt = 1.0 / 120.0  # [O059] the rate the hop and the hover spring are tuned at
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
	m.mound_mask = 0 if bool(j.get("onto_heaps", true)) else PhysLayers.MOUND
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
## on any planet. Walking and loading into a tight space also trigger a check after sustained
## movement input without progress. The rescue log records the position for geometry audits.
const RESCUE_AFTER_S: float = 6.0
## Where his own round body has a way out, only pushing on without getting anywhere for this many
## times RESCUE_AFTER_S brings the lift: a gap he fits but does not find.
const RESCUE_NARROW: int = 3
var _stalls: int = 0
var _was_hop: bool = false
var _shut_check: float = 0.0
var _shut: bool = false
var _shut_try: float = 0.0
var rescues: int = 0
## Lifted out of the same pocket again and again, he is walking straight back in: his way leads through
## it. From the third time on he is set down farther off, so he comes at it from another side.
const RESCUE_AGAIN_M: Array[float] = [0.0, 0.0, 4.0, 8.0, 12.0]
var _rescued_at := Vector3.INF
var _rescued_again: int = 0
var _stalled_at := Vector3.INF
var _stalled_for := 0.0
var _hung_at := Vector3.INF
var _hung_for := 0.0
var _hung_way := Vector3.ZERO  # the first way he tried from there
var _hung_back := false        # and he has tried the other way too


## A site can close around a walker without a hop, including on load.
## Measure actual displacement. A motor pressed between two surfaces
## can still report full walking speed. Only probe after sustained input.
func _stall_due(delta: float, trying: bool, at: Vector3) -> bool:
	if at.distance_squared_to(_stalled_at) > 0.25:
		_stalls = 0
	if not trying or at.distance_squared_to(_stalled_at) > 0.25:
		_stalled_at = at
		_stalled_for = 0.0
	if not trying:
		return false
	_stalled_for += delta
	if _stalled_for < RESCUE_AFTER_S:
		return false
	_stalled_for = 0.0
	_stalls += 1
	return true


## Off the ground, and no nearer to anywhere after RESCUE_AFTER_S of trying, one way and then back
## the other: he hangs between two walls or in a notch. Pushing at one wall from a crate is not that.
func _hang_due(delta: float, wish: Vector3, at: Vector3) -> bool:
	if at.distance_squared_to(_hung_at) > 0.25 or sphere.altitude(at) - sphere_motor.ride_height < 0.45:
		_hung_at = at
		_hung_for = 0.0
		_hung_way = Vector3.ZERO
		_hung_back = false
	if wish.length() < 0.3:
		return false
	if _hung_way == Vector3.ZERO:
		_hung_way = wish.normalized()
	_hung_back = _hung_back or wish.normalized().dot(_hung_way) < -0.3
	_hung_for += delta
	return _hung_back and _hung_for >= RESCUE_AFTER_S


func _pocket_watch(delta: float, trying: bool, wish: Vector3 = Vector3.ZERO) -> void:
	if sphere_motor == null or world == null or not (world.get("field") is SphereField):
		return
	if _stall_due(delta, trying and not _shut and sphere_motor.grounded and not cine_hold, global_position):
		if (_is_shut() and (_stalls >= RESCUE_NARROW or _is_shut(true))) or is_indoors():
			_rescue()
			return
		# [bughunt] Not a pocket, but an islet with the sled left out over the lake: it comes to him.
		var os_: OrbitSites = OrbitSites.of(world)
		if os_ != null and (os_.unstrand() or os_.fetch_wet_sled()):
			return
	# Hung up in a notch on top of something: he is not on the ground, so neither look sees it.
	if not cine_hold and _hang_due(delta, wish, global_position) and can_hop():
		_rescue()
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
		if _is_shut(true):
			_rescue()
		else:  # there is a way he fits: the look at a stall (above) goes on from here
			_shut = false
			_shut_check = 0.0
			_shut_try = 0.0


## Standing on the ground (not on a crate, a bale, the sled or in a film) with no walking way out. A
## base's own deck or plateau is ground too: a pocket up there held him for good.
## `close`: with his own round body and quarter steps, asked only when the quick look says shut.
func _is_shut(close: bool = false) -> bool:
	var m: SphereMotor = sphere_motor
	# (There shut_in() starts from the floor under him and knows a step down as a way out.)
	var high: float = 0.45 if PlanetCfg.uses_towns(PlanetCfg.current_or("verdance")) else TargetReach.SURFACE_M
	if not m.grounded or cine_hold or m._perch > 0.0 or sphere.altitude(global_position) - m.ride_height > high or not can_hop():
		return false
	var t: TargetReach = TargetReach.for_world(world, true, self)
	if t == null:
		return false
	if close:
		return t.shut_in_close(global_position, _junk_node(), can_hover_water())
	return t.shut_in(global_position, _junk_node(), can_hover_water())


## [bughunt] He is shut in a building: a base went up a level round him, and its new office stood where
## he did. It is roomier than a pocket, so _is_shut said no, and its walls held him for good.
func is_indoors() -> bool:
	var t: TargetReach = TargetReach.for_world(world, true, self)
	return t != null and t.indoors(global_position, _junk_node(), can_hover_water())


## [bughunt] SiteManager calls this when a base has been rebuilt: out of the building that now stands
## round him, to the nearest open ground.
func step_out_of_buildings() -> void:
	if sphere_motor != null and is_inside_tree() and can_process() and is_indoors():
		_rescue()


func _junk_node() -> Node:
	var g: Variant = world.get("orbit").get("globe") if world != null and world.get("orbit") != null else null
	return g.get("junk_view") as Node if g is Object else null


## How far the lift out of the pocket at `from` must go at least.
func _rescue_least(from: Vector3) -> float:
	_rescued_again = _rescued_again + 1 if from.distance_to(_rescued_at) < 3.0 else 0
	if _rescued_again == 0:
		_rescued_at = from
	return RESCUE_AGAIN_M[mini(_rescued_again, RESCUE_AGAIN_M.size() - 1)]


func _rescue() -> void:
	_shut = false
	_shut_try = 0.0
	_shut_check = 0.0
	_hung_at = Vector3.INF
	var t: TargetReach = TargetReach.for_world(world, true, self)
	if t == null:
		return
	var soft: Node = _junk_node()
	var hover: bool = can_hover_water()
	var from: Vector3 = global_position
	var least: float = _rescue_least(from)
	# A closed room is walked over once: its other spots are then known without looking.
	var rooms: Array[Dictionary] = [t.last_room if t.indoors(from, soft, hover) else {}]
	var feet: float = sphere.altitude(from) - sphere_motor.ride_height
	var to: Vector3 = t.open_spot(from, func(p: Vector3) -> bool:
		if p.distance_to(from) < least or rooms.any(func(r: Dictionary) -> bool: return t.in_room(r, p)) or t.buried(p, feet) or t.shut_in(p, soft, hover):
			return true
		if not rooms[0].is_empty() and t.shut_in(p, soft, hover, TargetReach.ROOM_M, TargetReach.ROOM_STEP_M, TargetReach.ROOM_STEPS):
			rooms.append(t.last_room)
			return true
		return false)
	if to.distance_to(from) < 0.6:
		return  # nowhere better was found
	Vfx.burst("puff", from + up() * 0.1, Color(0.78, 0.95, 1.0, 0.6), 1.5)
	place_on_sphere(to, forward())
	# [O088] A sled he got off in this pocket (it hovers over lakes and low fences he can't cross on
	# foot) comes along, or it would be left where he can't walk back to it.
	var sled: HoverSled = world.get_node_or_null("HoverSled") as HoverSled
	if sled != null and not sled.mounted and sled.global_position.distance_to(from) < 12.0 and t.shut_in(sled.global_position, soft, false):
		sled.global_transform = Transform3D(global_basis, global_position - up() * sphere_motor.ride_height - global_basis.z * 1.2)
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
	if has_meta("aboard"):
		return false  # at the wheel of Tidewell's mail boat, or at its crane's lever
	if _water_at(global_position) and not can_hover_water():
		return false
	return true


## [v11jump] A press that is both "use" and "hop" (A on a controller): use wins when there is
## something to use: a prompt on screen, a bale in hand to put down, or anything _handle_interact
## would act on this frame (a bale in reach), even before the prompt shows it. A line that only tells
## something ("~ ": what a robot is doing) is nothing to use, and a press that hopped uses nothing.
func _use_takes_press() -> bool:
	return input.interact_pressed() and has_use_target()


var _hop_frame: int = -1  # the physics frame whose press became a hop


func has_use_target() -> bool:
	if (prompt != "" and not prompt.begins_with("~ ")) or not carried.is_empty():
		return true
	return nearest_loose_cube() != null and carried.size() < carry_cap()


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
func place_on_sphere(pos: Vector3, fwd: Vector3, keep_height: bool = false) -> void:
	sphere_motor.place(self, pos, fwd, keep_height)
	_break_trail()
	if model:
		model.air = false  # [v11jump] moved in the middle of a hop
	_prev_vel = Vector3.ZERO


## During his own physics ticks each stat is worked out once for each drawn frame: a tick asks for
## about 16, and a slow computer runs several ticks before each picture.
var _tick_stats: Dictionary = {}
## An upgrade's worth of rules stands behind every stat, and one tick asks for about fifteen. They
## change only when something is bought, woken or worn: the answers stand for this long.
const STATS_S: float = 0.1
var _stats_left: float = 0.0
var _in_tick: bool = false

## The boost: a breath as it catches, then a low rush for as long as it runs.
func _boost_sound(on: bool, delta: float) -> void:
	if on and _boost_k <= 0.0:
		Audio.play("boost_on")
	_boost_k = move_toward(_boost_k, 1.0 if on else 0.0, delta * 3.0)
	Audio.loop("boost_loop", _boost_k)


func stat(id: String) -> float:
	if not _in_tick:
		return Economy.stat(id)
	var v: Variant = _tick_stats.get(id)
	if v == null:
		v = Economy.stat(id)
		_tick_stats[id] = v
	return v


func _forget_stats() -> void:
	_stats_left = STATS_S
	_tick_stats.clear()


func capacity() -> float:
	return stat("capacity")


func _refresh_chest_size(id: String, _level: int) -> void:
	if id == "compartment_size":
		_show_chest(capacity())


## The ram takes all pieces in flight. Show that same load on Lumi even
## during radio calls, when the instrument panel gives way to subtitles.
func _show_chest(cap: float) -> void:
	model.set_fill(compartment.reserved_ratio(cap), Economy.cube_rules.get("perfect_band", [0.9, 1.0]))


func carry_cap() -> int:
	return int(round(stat("carry_stack"))) + int(YardGames.perk("carry"))  # the yard game Bale Tower


var _boost_k: float = 0.0


func _physics_process(delta: float) -> void:
	var keys := input as SphereInput
	if keys:
		keys.hold_screens(true)
	input.update(delta)
	_stats_left -= delta
	if _stats_left <= 0.0:
		_forget_stats()
	_in_tick = true
	_tick(delta)
	_in_tick = false
	if keys:
		keys.hold_screens(false)


func _tick(delta: float) -> void:
	# The input source may take Lumi out of play inside this tick (the autoplay bot boards the
	# rocket: HubHop disables him, which takes his body out of the physics space at once). The
	# rest of the tick then moved a body with no space: 'Parameter "space" is null' in
	# body_test_motion at every launch of a soak.
	if not can_process():
		return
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
	_tick_hints(delta)


# --- Movement -----------------------------------------------------------------

## [v4bots] Hover Jets (data/upgrades.json hover_jets), a world where everyone floats (Tidewell),
## or riding the hover-sled (player/vehicle.gd parks itself under Lumi while mounted).
func can_hover_water() -> bool:
	if stat("hover_water") >= 1.0 or (world != null and world.has_meta("hover_water")):
		return true
	return riding_sled()


func riding_sled() -> bool:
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
	return shore_clamp_at(global_position, up(), wish, probe_m, _water_at) if shore_old else shore_way(_shore, global_position, up(), wish, probe_m, _water_at)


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


## Let a glancing slide along the coast pass without spending the one
## Hover Jets lesson. Count contact once per tick, even on a put-back.
var _shore_push_s := 0.0


func _shore_hint(pressing: bool, delta: float) -> void:
	if not pressing:
		_shore_push_s = 0.0
		return
	_shore_push_s += delta
	if _shore_push_s < 0.4:
		return
	if GameState.flags.get("shore_hint", false) or stat("hover_water") >= 1.0:
		return
	GameState.flags["shore_hint"] = true
	EventBus.toast.emit(tr("Lumi can't swim. Hover Jets at the workbench let him float over lakes."), "info")


## The rear hatch can finish closing while the drive and front scoop work.
## Pending cargo can hold the ram longer, so use the actual ejection.
func _ram_released() -> bool:
	return _cubing <= 0.0 or _cube_spawned


func _move(delta: float) -> void:
	var wish: Vector3 = Vector3.ZERO
	var released := _ram_released()
	if released:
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
	if input.scoop_held() and wish.length() > 0.1 and _scoop_ready() and (tool != Tool.SCOOP or compartment.can_accept(capacity())):
		scoop_k = scoop_work if _scoop_busy > 0.0 else scoop_walk
		# Trash right under the scoop's mouth (he is about to pass it): he creeps till it is in. In a
		# thick patch the scoop_work pace alone still outran the scoop (12 of 33 pieces of a lane left).
		_scoop_look -= delta
		if _scoop_look <= 0.0:
			_scoop_look = 0.1
			_scoop_near = tool == Tool.SCOOP and world != null and world.get("field") != null \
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
	var wet: bool = here >= 0 and world.field.is_water(here) and not Bellford.deck_at(global_position)  # [O230] the repaired Wend deck is land here too (as _water_at)
	if wet and not hover:  # [planet-tidewell] floats over water there
		speed *= 0.45
		if _tangent(velocity).length() > 0.5 and randf() < 0.15:
			Vfx.burst("soil", global_position + up() * 0.15, Color(0.6, 0.7, 0.75, 0.7), 0.3)
	# [v4bots] Owner item 54: no Hover Jets, no lakes. On land he stops at the shore (sliding along
	# it); already in the water (a load, a knock) he can still wade out.
	var shore: bool = here >= 0 and not hover and not wet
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
		var boost: bool = released and not cine_hold and input.has_method("boost_held") and bool(input.call("boost_held"))
		# [O081] The scoop sets the pace while it runs: the boost (x4 on foot) no longer multiplies
		# scoop_walk / scoop_work / scoop_crawl, which let a boosted sweep outrun the scoop.
		boost = boost and scoop_k >= 1.0
		# The charge: empty = a normal walk (or the sled's cruise). speed_mult is the sled's, 1.0 on
		# foot: the sled's bigger cell makes the same charge last `sled_mult` times as long.
		var cell_s: float = stat("boost_seconds")
		if not is_equal_approx(sphere_motor.speed_mult, 1.0):
			cell_s *= float(BoostCharge.cfg().get("sled_mult", 2.0))
		# Frost or heat has stopped the booster (systems/thermal_control.gd): a held key runs nothing,
		# so it costs no charge and the charge refills meanwhile.
		boost = boost and thermal.reset_left <= 0.0
		boost = boost_charge.tick(delta, boost and wish.length_squared() > 0.01, cell_s) and boost
		if not cine_hold and input.get("enabled") != false:
			var pushing := boost and wish.length_squared() > 0.01
			var ready := thermal.tick(delta, world, global_position, here, pushing, _scoop_busy > 0.0 or _cubing > 0.0)
			boost = boost and ready
		# [v11jump] The hop: Space / A. Held = the full hop, a tap = a small one.
		sphere_motor.can_jump = can_hop()
		if input.get("enabled") == false:
			sphere_motor.clear_jump()  # a menu or a film took the keys: no remembered press fires later
		var jump: bool = input.has_method("jump_pressed") and bool(input.call("jump_pressed"))  # read every tick (a latched source forgets it here)
		jump = jump and sphere_motor.can_jump and not _use_takes_press()
		if jump:
			_hop_frame = Engine.get_physics_frames()
		sphere_motor.jump_hold = input.has_method("jump_held") and bool(input.call("jump_held"))
		sphere_motor.glide_sink = GLIDE_SINK if YardGames.perk("glide") else 0.0
		sphere_motor.wind = WindStorm.push(self, wish, speed, input.scoop_held())
		sphere_motor.step(self, wish, delta, boost, jump)
		_boost_sound(boost and wish.length_squared() > 0.01, delta)
		_aim_scoop(delta, wish)
		_pocket_watch(delta, maxf(wish.length(), raw.length()) > 0.3 or sphere_motor.jump_hold, raw)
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
		put_back = true
		if shore_trace_on:
			shore_stats[["stopped", "slid", "hopped"][int(r[2])]] += 1
	_shore_hint(shore and raw.length_squared() > 0.0001 and (put_back or not raw.is_equal_approx(wish)), delta)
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
	var aiming: bool = tool == Tool.SCOOP and input.scoop_held() and wish.length() < 0.05 and _scoop_ready() \
		and sphere_motor.grounded and sphere_motor.hv.length() < 0.5 and input.get("world_space") != true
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
	# [perf] A full can does not ask where he is: the hex and the workbench were looked up in every tick.
	if water < _water_cap and at_water_refill():
		water = minf(_water_cap, water + delta * 8.0)
	elif water < _water_cap and world and not cine_hold and input.get("enabled") != false:
		var local_sky := world.get("sky_director") as SkyDirector
		if local_sky and local_sky.rain > 0.0:
			water = minf(_water_cap, water + delta * local_sky.rain * 0.8)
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


## The front scoop is free as soon as the bale clears the rear hatch.
func _scoop_ready() -> bool:
	return not cine_hold and not hands_busy and _ram_released()


func _handle_scoop(delta: float) -> void:
	_pulse_left = maxf(0.0, _pulse_left - delta)
	if world == null or not _scoop_ready():
		_break_trail()
		return
	var cap := capacity()
	var has_room := compartment.can_accept(cap)
	if has_room:
		_full_feedback_sent = false
	var holding: bool = input.scoop_held()
	var passive: bool = not holding and has_room and Pace.auto_collect() and input.get("enabled") != false
	if passive:
		# Keep a manual Perfect window intact when Auto Bale is switched off.
		if not Pace.automatic_press() and compartment.entered_band(0.0,cap,Economy.cube_rules.get("perfect_band", [0.9,1.0])):
			return
		holding = true
	if not holding or not has_room:
		# A modal reads as no Scoop. Freeze the Perfect window instead of
		# spending it: only a real release or a full chest ends the wait.
		if input.get("enabled") != false or not has_room:
			_scoop_timer = 0.0 if _tap_skips else _pulse_left  # [O082 x O102]
		_break_trail()
		if not has_room:
			_scoop_busy = 0.0
			# A fast new load can land while the old hatch is still closing.
			# Retry on the first free tick, even after a release or Continue.
			if _auto_bale_full_load():
				return
			# One full-chest cue after the last piece lands.
			if holding and compartment.pending <= 0.0 and not _full_feedback_sent:
				_full_feedback_sent = true
				Audio.play("buzz", 1.0, -8.0, 0.04, "chest")
				model.shudder(0.12)
				rumble(0.35, 0.0, 0.12)
				EventBus.compartment_changed.emit(compartment.fill, cap)
		return
	if not passive:
		model.set_scooping(true)
		_trail_step(delta)
	else:
		_break_trail()
	_sweep_timer -= delta
	if not passive and _sweep_timer <= 0.0 and world.get("litter") != null:
		_sweep_timer = 0.08
		var swept: int = world.litter.sweep(scoop_origin() + forward() * 0.9, stat("scoop_width") * 0.55)
		if swept > 0:
			Vfx.burst("dust", scoop_origin() + forward() * 0.9, Color(0.62, 0.58, 0.52, 0.35), 0.3)
			if randf() < 0.35:
				Audio.play("whoosh", randf_range(1.4, 1.8), -18.0, 0.04, "sweep")  # [v6sound]
	# Magnet arm: pull nearby junk toward the scoop.
	var mag: float = stat("magnet_radius")
	var preferred := -1
	if passive or mag > 0.0:
		var goal := world.get("objectives") as Objectives
		if goal:
			preferred = goal.finishing_yard_hex()
	if mag > 0.0:
		var limit := 2 + int(round(mag / 0.6))
		_magnet_arm.step(world.field, world.view, scoop_origin(), stat("scoop_reach") + mag,
			delta, limit, Pace.lift_class(), velocity, sphere_motor != null and sphere_motor.boost_t > 0.0, preferred)
	# Carry only the fraction of a tick that ran past the last deadline.
	# Rounding every interval up to a whole tick made Scoop Speed 12–14
	# identical at 120 Hz. A fresh hold or an empty sweep starts on time.
	var late := 0.0
	if _scoop_timer > 0.0:
		_scoop_timer -= delta
		if _scoop_timer > 0.000001:
			return
		late = maxf(0.0, -_scoop_timer)
		_scoop_timer = 0.0
	# Multi-Lock: one laser per piece, several pieces per pulse once upgraded.
	var locks: int = maxi(1, int(round(stat("pickup_count"))))
	var took: int = 0
	var band: Array = Economy.cube_rules.get("perfect_band", [0.9, 1.0])
	var before := compartment.reserved_fill()
	var manual := Pace.baler_unlocked() and not Pace.automatic_press()
	var lift := Pace.lift_class()
	for k: int in locks:
		if k > 0 and (not compartment.can_accept(cap) or (manual and compartment.entered_band(before,cap,band))):
			break
		var pid := Pace.MagnetArm.nearest_loose(world.field, scoop_origin(), stat("scoop_reach"), lift, preferred) if passive else Pace.find_scoop_target(
			world.field, scoop_origin(), forward(), stat("scoop_reach"), stat("scoop_width"), lift)
		if pid < 0:
			if passive:
				_scoop_timer = 0.12
				break
			if _take_local_salvage():
				took += 1
				continue
			if k == 0 and not Pace.press_hint(self, world.field):  # [orbC] stuck with a part-full chest: say "press"
				Pace.heavy_hint(self, world.field, scoop_origin(), forward(), stat("scoop_reach"), stat("scoop_width"))  # [pace]
			break
		var extra: PackedInt32Array = world.field.cluster_extra(pid)  # [world2] gen-2 junk is finer: grab the little cluster
		_take_piece(pid)
		took += 1
		for e: int in extra:
			if not compartment.can_accept(cap) or (manual and compartment.entered_band(before,cap,band)):
				break
			if world.field.piece_alive[e] == 1 and Pace.can_lift(world.field,e,lift) and (not passive or Pace.MagnetArm._loose(world.field,e,lift)):
				_take_piece(e)
	if took > 0:
		if passive:
			model.set_scooping(true)
		_show_chest(cap)
		var period := 1.0 / maxf(stat("scoop_rate"), 0.5)
		# Long hitches never bank extra scoops.
		_scoop_timer = period - late if late < period else period
		_pulse_left = _scoop_timer
		_tap_skips = false
		# Match the checkmark as soon as the bite is reserved. Its flight
		# can take 0.52 s, nearly the whole time available to react.
		if manual and compartment.entered_band(before, cap, band):
			model.flash()
			model.hopper_pulse(0.8)
			if Settings.last_input_pad:
				rumble(0.16, 0.0, 0.07)
			Audio.play("ding", 1.0, -6.0, 0.04, "band")  # muted by default, the bale itself rewards
			# Releasing and pressing again skips the delay. Automation never waits.
			if compartment.can_accept(cap):
				_scoop_timer = maxf(_scoop_timer, PuzzleHelp.wider(float(Economy.cube_rules.get("perfect_window_s", 0.74))))
				_tap_skips = true
		_scoop_busy = _scoop_timer + 0.2  # [g9] he works the trash in reach before he moves on


## [g9] The swept path: while the scoop is held and he moves, the ground under its mouth is marked
## swept (art/clean_trail.gd draws it), one unbroken strip as wide as the scoop. Only ground the
## scoop has really cleared: not with a full chest (he walks over the trash then), and not while
## any piece, liftable or not, still lies within SCOOP_NEAR_M of the mouth (looked at ten times a
## second; with move.scoop_crawl he waits there for what he can lift, so the strip seldom breaks).
const TRAIL_AHEAD_M: float = 0.3
var _trail_from := Vector3.ZERO
var _trail_look: float = 0.0
var _trail_blocker := -1
var trail_m: float = 0.0  # (for checks) metres of strip laid
var trail_on: bool = true  # (for checks) false = no strip, to time it against


func _break_trail() -> void:
	_trail_from = Vector3.ZERO
	_trail_blocker = -1
	_trail_look = 0.0


func _trail_step(delta: float) -> void:
	var field: SphereField = world.get("field") as SphereField if world else null
	if sphere_motor == null or not sphere_motor.grounded or field == null or not compartment.can_accept(capacity()):
		_break_trail()
		return
	_trail_look -= delta
	if _trail_look <= 0.0:
		_trail_look = 0.1
		var previous := _trail_blocker
		_trail_blocker = field.find_scoop_target_sized(scoop_origin(), forward(), SCOOP_NEAR_M, stat("scoop_width"), 99)
		# When a piece actually lifts, paint through to the new position.
		# Turning or walking past an intact piece must leave the gap dirty.
		if previous >= 0 and previous != _trail_blocker:
			if previous >= field.piece_alive.size() or field.piece_alive[previous] != 0:
				_trail_from = Vector3.ZERO
	if _trail_blocker >= 0:
		return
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


## A site's loose salvage sits outside the hex ledger. Give it the same
## pulse, inventory reservation, flight and arrival events as field junk.
func _take_local_salvage() -> bool:
	var source := get_tree().get_first_node_in_group("local_salvage")
	if source == null:
		return false
	var scrap: Dictionary = source.take_near(scoop_origin(), forward(), stat("scoop_reach"), stat("scoop_width"))
	if scrap.is_empty():
		return false
	_reserve_piece(scrap["volume"])
	_fly_piece(scrap["type"], scrap["volume"], scrap["mesh"], scrap["xf"], scrap["on_arrival"])
	return true


## Quay salvage has no field ID, but earns the same streak credit per pickup.
func _reserve_piece(vol: float, pid: int = -1) -> void:
	compartment.reserve(vol)
	if world.get("events") != null:
		world.events.on_patch_take(pid, vol)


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
	_reserve_piece(vol, pid)
	if whole:
		if world.has_method("collect_lumi_piece"):
			world.collect_lumi_piece(pid)
		else:
			world.collect_piece(pid)
	elif world.has_method("piece_bitten"):  # [orbB] the piece stays; its cell's junk goes down
		world.call("piece_bitten", pid)
	_fly_piece(type_id, vol, mesh, start_xf)


func _fly_piece(type_id: String, vol: float, mesh: Mesh, start_xf: Transform3D, on_arrival: Callable = Callable()) -> void:
	var color: Color = Color.html(str(Economy.junk_types[type_id].get("cube_color", "#888888")))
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
	if on_arrival.is_null():
		_queue_field_bite(type_id, vol, dur)
	else:
		# Quay salvage stays on the saved deck until its callback marks it swept.
		get_tree().create_timer(dur, false).timeout.connect(_piece_arrived.bind(type_id, vol, on_arrival))


func _queue_field_bite(type_id: String, vol: float, delay: float) -> void:
	var timer := get_tree().create_timer(delay, false)
	var ticket := timer.get_instance_id()
	_incoming[ticket] = [type_id, vol]
	timer.timeout.connect(_deliver_field_bite.bind(ticket))


func _deliver_field_bite(ticket: int) -> void:
	if not _incoming.has(ticket):
		return  # an older timer on a player whose cargo has been restored
	if Loader.active or process_mode == PROCESS_MODE_DISABLED:
		# SceneTreeTimer keeps running during takeoff and Quit. Rolling
		# salvage here would pay the departing pilot and roll again on
		# return. Keep the reservation until this pilot can step off.
		_held_bites.append(ticket)
		if Loader.active and not Loader.done.is_connected(_deliver_held_bites):
			Loader.done.connect(_deliver_held_bites, CONNECT_ONE_SHOT)
		return
	if get_tree().paused:  # the loader finished with a menu up
		get_tree().create_timer(0.0, false).timeout.connect(_deliver_field_bite.bind(ticket))
		return
	var bite: Array = _incoming[ticket]
	_incoming.erase(ticket)
	_piece_arrived(bite[0], bite[1], Callable())


func _notification(what: int) -> void:
	if what == NOTIFICATION_ENABLED and not _held_bites.is_empty():
		# HubHop re-enables Lumi just before placing him on the ramp.
		_deliver_held_bites.call_deferred()
	elif what in [NOTIFICATION_PAUSED, NOTIFICATION_DISABLED, NOTIFICATION_EXIT_TREE]:
		# His ticks fade the boost's rush, and there are none in a machine's seat, on a late ride or once the world is left.
		if what != NOTIFICATION_PAUSED:
			_boost_k = 0.0
		Audio.loop("boost_loop", 0.0)


func _deliver_held_bites() -> void:
	if process_mode == PROCESS_MODE_DISABLED:
		return
	var due := _held_bites
	_held_bites = []
	for ticket: int in due:
		_deliver_field_bite(ticket)


func _piece_arrived(type_id: String, vol: float, on_arrival: Callable) -> void:
	compartment.add(type_id, vol)
	if on_arrival.is_valid():
		on_arrival.call()
	_maybe_salvage_part(type_id)
	_salvage_materials(type_id, vol)
	GameState.add_junk_removed(type_id, vol)
	_scoop_combo = mini(_scoop_combo + 1, 10)
	_combo_timer = 0.7
	Audio.play_ladder("clink", _scoop_combo - 1, -7.0, "scoop")  # [first] gentle combo ladder
	# [scoop] The body's squash as it lands is the model's (scoop_take's gulp, sized by the piece).
	var cap: float = capacity()
	EventBus.junk_scooped.emit(type_id, global_position)
	EventBus.compartment_changed.emit(compartment.fill, cap)
	_show_chest(cap)
	if not compartment.can_accept(cap):
		_auto_bale_full_load()


# --- Cubing -------------------------------------------------------------------

var _empty_bale_ms: int = -100000


## Called only with a full or fully reserved load. Auto Bale owns it even
## while the ram is returning. Never queue a tap or press an empty chest.
func _auto_bale_full_load() -> bool:
	if not Pace.baler_unlocked() or not Pace.automatic_press():
		return false
	if _cubing <= 0.0 and compartment.fill > 0.0 and not cine_hold and input.get("enabled") != false:
		start_cube()
	return true


func _handle_cubing(delta: float) -> void:
	# Consume even a latched tap while the ram is busy. It belongs to this
	# frame, never to the next load after a film, a menu or the hatch closing.
	var pressed := input.cube_pressed()
	if _cubing > 0.0:
		_cubing -= delta
		var t: float = 1.0 - _cubing / CUBE_TIME  # 0..1 through the cycle
		# Ram down (0-0.5), ram up + hatch open (0.5-0.7), eject (0.68), hatch closes (0.8-1.0).
		model.press(clampf(t / 0.5, 0.0, 1.0) if t < 0.55 else clampf(1.0 - (t - 0.55) / 0.2, 0.0, 1.0))
		model.open_hatch(clampf((t - 0.5) / 0.15, 0.0, 1.0) if t < 0.8 else clampf(1.0 - (t - 0.8) / 0.2, 0.0, 1.0))
		if not _cube_spawned:
			model.bale_act.hold(t)
		var voice: String = model.bale_act.cue()
		if voice != "":
			Audio.play(voice, 1.0, -4.0, 0.03)
		if t > 0.3 and not _crunched:
			_crunched = true
			Audio.play("crunch", 0.85, -3.0)
			FeelFx.bale_press(self)  # [first] squash/stretch, thunk, small shake
			rumble(0.5, 0.7, 0.25)  # [v6feel] was pad 0 always, also for the autoplay bot
		if not _cube_spawned and t >= 0.68:
			# The longest pickup takes 0.52 s, before ejection at 1.16 s.
			# A slow frame can still run physics before the arrival timers.
			if compartment.pending > 0.0:
				_cubing = CUBE_TIME * 0.32
				return
			_cube_spawned = true
			_spawn_cube()
			model.bale_act.release()
		if _cubing <= 0.0:
			_ejected_bale = null
			model.press(0.0)
			model.open_hatch(0.0)
		return
	if pressed and not cine_hold and input.get("enabled") != false:
		if not Pace.baler_unlocked():  # [pace] the bale press is an upgrade
			Pace.baler_hint(self)
			return
		if compartment.reserved_fill() <= 0.0001:
			if _take_sorted_batch():
				start_cube()
				return
			Audio.play("buzz", 1.2, -10.0)
			if Time.get_ticks_msec() - _empty_bale_ms > 2500:  # [v9d] the bale key on an empty chest said nothing
				_empty_bale_ms = Time.get_ticks_msec()
				EventBus.toast.emit(tr("Your chest is empty. Pick up some trash first."), "info")
			return
		start_cube()


## The Request Board adds a precision option without slowing ordinary sweeps.
## With an empty chest, the first lock selects a material. A single pulse can
## use the remaining locks on that material only. Normal flight, weight and
## payment rules still apply, including to partial bites of a heavy piece.
func _take_sorted_batch() -> bool:
	if tool != Tool.SCOOP or not world or not BenchTiers.tab_open("contracts"):
		return false
	var field := world.get("field") as HexField
	if not field or not world.get("view"):
		return false
	var origin := scoop_origin()
	var aim := forward()
	var reach := stat("scoop_reach")
	var width := stat("scoop_width")
	var lift := Pace.lift_class()
	var material := -1
	var cap := capacity()
	var juno := GlimDirector.of(world)
	for k: int in maxi(1, roundi(stat("pickup_count"))):
		if not compartment.can_accept(cap):
			break
		var pid := Pace.find_scoop_target(field, origin, aim, reach, width, lift, material)
		if pid < 0:
			break
		if k == 0 and juno and juno.scan and juno.scan.field == field:
			pid = juno.scan.marked_sort_target(pid, origin, aim, reach, width, lift)
		material = field.piece_type[pid]
		_take_piece(pid)
	if material >= 0:
		_show_chest(cap)
	return material >= 0


func start_cube() -> void:
	# Commit on the actual press, before another scoop pulse can spoil the
	# indicated fill. No queued input can fire on a later load or after travel.
	if _cubing > 0.0 or compartment.reserved_fill() <= 0.0001 or not Pace.baler_unlocked():
		return
	_cubing = CUBE_TIME
	_cube_spawned = false
	_ejected_bale = null
	_crunched = false
	model.shudder(CUBE_TIME * 0.45)
	model.bale_act.begin()
	Audio.play("hydraulic", 1.0, -4.0)
	Audio.play("groan", 1.0, -8.0)
	for vp: Vector3 in model.vent_points:
		Vfx.burst("steam", to_global(vp), Color(0.92, 0.92, 0.9, 0.5), 0.6)


## A press makes cargo. The +amount belongs to the sale at the scale.
## Show the work that changed this bale's value in one compact line.
func press_grade(info: Dictionary) -> String:
	var streak := float(info.get("streak_bonus", 0.0))
	var factor := float(info.get("press_mult", 1.0)) * (1.0 + streak)
	var number := "×" + String.num(factor, 3) if factor != 1.0 else ""
	var grade := number
	if info.get("perfect", false):
		grade = tr("PERFECT BALE  %s") % number
	elif info.get("penalized", false):
		grade = (tr("OVERSTUFFED  %s") % number).strip_edges()  # it makes what a loose load does: no number
	if info.get("pure", false):
		return tr("PURE  %s") % grade
	if grade != number:
		return grade
	if streak > 0.0:
		return tr("STREAK") + "  " + number
	return tr("BALE READY")


func _spawn_cube() -> void:
	var cap: float = capacity()
	var contents: Dictionary = compartment.take_all()
	_scoop_timer = _pulse_left  # the Perfect window belonged to the ejected load
	_tap_skips = false
	_break_trail()
	var info: Dictionary = Economy.evaluate_cube(contents, cap)
	if world.get("events") != null:
		info = world.events.apply_bale_bonus(info)  # [events] streak tier
	model.set_fill(0.0, [0.9, 1.0])
	EventBus.compartment_changed.emit(0.0, cap)
	var first_odd: bool = OddBales.mark(info)  # now and then one is odd; it weighs and sells the same
	var cube: JunkCube = JunkCube.create(info["value"], info)
	world.add_cube(cube)
	if cube.odd:
		cube.odd.fresh(first_odd)
	_ejected_bale = cube
	_full_feedback_sent = false
	cube.global_position = to_global(model.back_hatch_point + Vector3(0, 0.05, 0.3))
	cube.global_basis = global_basis.orthonormalized()
	# Pushed out by the ram: slides off the lip and drops with weight.
	cube.linear_velocity = global_transform.basis.z * 1.4 + up() * 0.4
	cube.angular_velocity = global_transform.basis.x * -1.2
	Audio.play("clunk", 1.0, -4.0)
	GameState.inc_stat("cubes_made")
	var color := Color(0.92, 0.94, 0.9)
	if info["perfect"]:
		GameState.inc_stat("perfect_cubes")
		color = Color(1.0, 0.82, 0.4)
		var pitch := 1.18 if info["pure"] else 0.98
		Audio.play("ding", pitch + float(info.get("streak_bonus", 0.0)), -8.0, 0.0)
		model.set_happy(1.0)
	elif info["lumpy"]:
		GameState.inc_stat("lumpy_cubes")
		if info["penalized"]:
			color = Color(0.8, 0.78, 0.82)
	if info["pure"]:
		GameState.inc_stat("pure_cubes")
		if not info["perfect"] and not info["penalized"]:
			color = FxPalette.work_of(model)
	Vfx.float_text(global_position + up() * 1.9, press_grade(info), color, 0.45, 0.7)
	EventBus.cube_made.emit(info)
	get_tree().create_timer(1.5).timeout.connect(func() -> void: if is_instance_valid(model): model.set_happy(0.5))


# --- Carrying -----------------------------------------------------------------

## Workbench reach is wider than bale reach. Never reserve that whole
## circle for the menu. Face the console to use it, or step over to the
## bale and turn away. Compare in the local ground plane, even off-world.
func _bench_first(bale: JunkCube = null) -> bool:
	if not carried.is_empty() or not world or not world.has_method("near_bench") or not world.call("near_bench"):
		return false
	if not world.has_method("bench_pos") or _cubing > 0.0:
		return true
	if bale == null:
		bale = nearest_loose_cube()
	if not bale:
		return true
	var at: Vector3 = world.call("bench_pos")
	var bench := (at - global_position).slide(up())
	var load_dir := (bale.global_position - global_position).slide(up())
	var heading := forward().slide(up()).normalized()
	var facing := heading.dot(bench.normalized())
	if facing < 0.0 or load_dir.length() < 0.55:
		return false
	# A loose bale behind Lumi on the walk back to the console shouldn't
	# steal the button. Turning to it, or stepping onto it, still picks it up.
	var bale_facing := heading.dot(load_dir.normalized())
	if facing > 0.65 and (bench.length() <= 1.25 or bale_facing < -0.5):
		return true
	var bonus := 0.25
	return bench.length() - facing * bonus <= load_dir.length() - maxf(0.0, bale_facing) * bonus


## A pile at the next hire should not keep turning E into pick up / put
## down. Only the centre of the pad takes precedence, a little wider if
## Juno led us here. The rim stays within pickup range even of a bale
## sitting exactly on the console. Test the same live entry as try_use.
func _at_bay_controls() -> bool:
	if not world or not world.is_inside_tree():
		return false
	if not carried.is_empty():
		# Hauling checks the prompt every frame. Skip the full interaction
		# registry on the walk to the scale, allowing for deck height.
		var nearby := false
		for node: Node in world.get_tree().get_nodes_in_group("bot_bay"):
			if node is BotBay and node.visible and global_position.distance_squared_to(node.stand_point()) < 3.2 * 3.2:
				nearby = true
				break
		if not nearby:
			return false
	var ia := world.get("interactables") as Interactables
	if not ia:
		return false
	var item := ia.nearest(global_position)
	if not item.get("bay", false):
		return false
	var at := (item["node"] as Node3D).global_position
	var gap := (at - global_position).slide(up()).length()
	if gap <= 1.0:
		return true
	var ob := world.get("objectives") as Objectives
	if gap >= PICKUP_RANGE - 0.25 or not ob:
		return false
	if ob.waypoint and ob.waypoint.points_to(at):
		return true
	# Both optional hires leave the beam on the street while the card
	# invites Lumi back to this console.
	var task := ob.current()
	return task.has("_scoopie_offer") or task.has("_haul_offer")


## A bale beside the Bot Bay's console, with empty hands: it goes first when Lumi looks at it, or when it is
## nearer than the console and not behind him. One lying on the console never does.
func _beats_bay(bale: JunkCube) -> bool:
	if not carried.is_empty() or not _at_bay_controls():
		return false
	var item := (world.get("interactables") as Interactables).nearest(global_position)
	var bay := ((item["node"] as Node3D).global_position - global_position).slide(up())
	var to := (bale.global_position - global_position).slide(up())
	if to.distance_to(bay) < 0.6:
		return false
	var ahead := forward().slide(up()).normalized().dot(to.normalized())
	return ahead > 0.7 or (to.length() < bay.length() and ahead > -0.2)


## The spots where E is the station's, whatever Lumi carries or has at his feet.
func _at_controls() -> bool:
	return _at_bay_controls() or Bellford.at_repair_controls(self) or Outposts.at_repair_controls(self) or _at_build_spot()


## A marked build spot (the trash bin, a far base's Workbench, Locker, Bot Bay, the first rocket, a
## later planet's landing workbench) that can be paid for now: wherever its prompt shows, E builds.
func _at_build_spot() -> bool:
	var ia := world.get("interactables") as Interactables if world else null
	if ia == null:
		return false
	if ia.at_build(global_position, up()):
		return true
	var so := world.get("orbit") as SliceOrbit
	if so == null or not so.at_bench_spot():
		return false
	# A line to read leaves E to the bench (SliceOrbit.try_interact).
	return ia.nearest(global_position).is_empty() or ia.prompt(global_position).begins_with("~ ")


## Input and Juno share one choice, including when a bale is under the bench.
func pickup_target() -> JunkCube:
	if carried.size() >= carry_cap():
		return null
	if _cubing > 0.0:
		# Only the bale that just came out may interrupt the closing hatch.
		if _at_build_spot():
			return null
		if _cube_spawned and is_instance_valid(_ejected_bale) and _pickup_score(_ejected_bale) < PICKUP_RANGE and not _bench_first(_ejected_bale):
			return _ejected_bale
		return null
	var loose := nearest_loose_cube()
	if loose and _beats_bay(loose):
		return loose
	return null if loose and (_bench_first(loose) or _at_controls()) else loose


## Keep the stack at the controls. The dedicated drop button still works.
func _carry_prompt() -> String:
	if _at_controls():
		return world.interact_prompt(self)
	return OrbitSites.boarding_prompt(world, global_position)


func _handle_interact() -> void:
	if _cubing > 0.0:
		if input.interact_pressed():
			var fresh := pickup_target()
			if fresh:
				pick_up(fresh)
			elif _at_build_spot():
				world.try_interact(self)
		return
	if input.interact_pressed():
		# [v9a] The same order as the prompt (_update_hints): a bale in reach first.
		var c := pickup_target()
		if c:
			pick_up(c)
		elif not carried.is_empty() and _carry_prompt().is_empty():
			if not has_meta("aboard"):  # at a boat's wheel E is the boat's, also while it has no use for it
				place_top_cube()
		elif world and world.has_method("try_interact") and _hop_frame != Engine.get_physics_frames():
			world.try_interact(self)
	elif input.drop_pressed() and not carried.is_empty():
		place_top_cube()


## Only Lumi's own scrap sends a gear to the counter. Ordinary workers earn cubes.
func _salvage_materials(type_id: String, vol: float) -> void:
	var before := Currencies.have_units(GameState.get_currency("parts").to_float())
	world.salvage_materials(type_id, vol)
	var earned := Currencies.have_units(GameState.get_currency("parts").to_float()) - before
	if earned > 0.0:
		_show_found_parts(earned)


## The gear leaves from just over the hopper the junk went into.
func _show_found_parts(paid: float) -> void:
	if model and is_inside_tree():
		CoinFlight.fly_parts(to_global(model.chest_point) + up() * 0.45, paid)


## Electronics (and rarely metal) junk sometimes yields a usable robot part.
static func scoop_part_chance(type_id: String) -> float:
	var chance: float = float(Economy.robot_cfg.get("part_drop", {}).get(type_id, 0.0))
	chance *= Designs.mult("junk_part_chance")
	if Codex.is_unlocked("relics:echo"):
		chance *= 1.2
	return clampf(chance * RobotParts.scoop_share(), 0.0, 1.0)


func _maybe_salvage_part(type_id: String) -> void:
	var chance := scoop_part_chance(type_id)
	if chance <= 0.0:
		return
	var now := float(GameState.stats.get("time_played", 0.0))
	var owed := HaulLuck.owed(HaulLuck.short_of_parts(world), now)
	if not owed and randf() >= chance:
		return
	var r := roll_rarity()
	if owed:
		r = maxi(r, HaulLuck.least())
		HaulLuck.paid(now)
	_pay_scoop_part(randi() % Economy.parts.get("types", [1]).size(), r)


static func roll_rarity() -> int:
	var rar: Array = Economy.parts.get("rarities", [])
	var roll: float = randf() * 100.0
	var r: int = 0
	var acc: float = 0.0
	for i: int in rar.size():
		acc += float(rar[i]["weight"])
		if roll <= acc:
			r = i
			break
	return r


func _pay_scoop_part(t: int, r: int) -> void:
	GameState.inc_stat("parts_found")  # Count one find, regardless of its Parts value.
	var paid := RobotParts.salvage(t, r)
	_show_found_parts(paid)
	var rd: Dictionary = Economy.rarity(r)
	var gain := RobotParts.gain_text(r)
	# The wallet merges simultaneous gains. Show the rare scoop's own value above him.
	if paid > 0.0 and rd.get("id") == "legendary" and Currencies.planet_id() == Currencies.VERDANCE and is_inside_tree():
		Vfx.float_text(global_position + up() * 1.8, gain, UITheme.rarity_color(r), 0.55, 0.0 if Settings.reduced_motion else 0.8)
	EventBus.toast.emit(tr("Found: %s") % L10nFmt.part_label(tr(str(rd.get("name", ""))), tr(str(Economy.part_type(t).get("name", "part")))) + "  " + gain, "reward")  # [v4calm] cut  [i18n2] [ui2]
	Audio.play("ding", 1.3, -10.0)


func _pickup_score(c: JunkCube) -> float:
	if c.carried or c.claimed or c.is_queued_for_deletion():
		return INF
	var d := c.global_position - global_position
	d -= up() * d.dot(up()) * 0.5
	# Prefer cubes in front.
	return d.length() - maxf(0.0, d.normalized().dot(forward())) * 0.4


func nearest_loose_cube() -> JunkCube:
	var best: JunkCube = null
	var best_d: float = PICKUP_RANGE
	# Asked several times a frame, with hundreds of bales about: the far ones are passed over first.
	# The score is never under half the distance less 0.4.
	var here := global_position
	var far := (PICKUP_RANGE + 0.4) * 2.0 + 0.01
	far *= far
	for n: Node in get_tree().get_nodes_in_group("junk_cube"):
		var c: JunkCube = n
		if c.global_position.distance_squared_to(here) > far:
			continue
		var score := _pickup_score(c)
		if score < best_d:
			best_d = score
			best = c
	return best


func pick_up(c: JunkCube) -> void:
	# Lumi owns the delivery from here, even if he puts it back on the belt.
	# Continue also brings older carried bales through this pickup.
	if c.has_meta("crew_delivery"):
		c.remove_meta("crew_delivery")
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
	model.load_released(c.size)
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


## Where a bale of this size goes when he puts it down: 1.25 m ahead or on the bale that lies there.
## With a wall, a fence or a machine in the way it goes to the first free spot nearer to him or round
## him (the flat world had JunkCube.free_spot for this); walled in all round, ahead after all, on top
## of what stands there.
func _put_down_spot(size: float) -> Vector3:
	var front: Vector3 = _stand() + forward() * 1.25
	var ahead: Vector3 = _on_top_of(front, size, 2.5)
	if _from_above(front).get("collider") is JunkCube:
		return ahead
	# Steps of 0.4: twice as wide, none of them led along a gap between two houses he looked into askew.
	for turn: float in [0.0, 0.4, -0.4, 0.8, -0.8, 1.2, -1.2, 1.6, -1.6, 2.0, -2.0, 2.4, -2.4, 2.8, -2.8, PI]:
		for m: float in [1.25, 0.95]:
			var dest: Vector3 = _on_top_of(_stand() + forward().rotated(up(), turn) * m, size)
			if _bale_fits(dest, size):
				return dest
	return ahead


## Where Lumi stands, or the sled under him: riding he is 0.55 m higher, and what he can reach over
## must not grow with that.
func _stand() -> Vector3:
	return global_position - up() * (sphere_motor.ride_height if sphere_motor else 0.0)


## The bale or the heap at `front`, up to 2.5 m over Lumi's feet.
func _from_above(front: Vector3) -> Dictionary:
	var u: Vector3 = sphere.up_at(front)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		front + u * 2.5, front - u, PhysLayers.CUBE | PhysLayers.MOUND))


## The middle of a bale that rests on what lies at `front`: a bale, a heap, the ground, or a thing no
## higher than `top_m` (a plate, a bench). Never a roof over it.
func _on_top_of(front: Vector3, size: float, top_m: float = 1.0) -> Vector3:
	var u: Vector3 = sphere.up_at(front)
	var rest: float = size * 0.5 + 0.02
	var above: Dictionary = _from_above(front)
	if above.get("collider") is JunkCube:
		var cp: Vector3 = (above["collider"] as JunkCube).global_position
		return cp + u * (((above["position"] as Vector3) - cp).dot(u) + rest)
	var low: Dictionary = get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(
		front + u * top_m, front - u, PhysLayers.SOLID))
	var h: float = (sphere.ground(u) - front).dot(u)
	if not low.is_empty():
		h = ((low["position"] as Vector3) - front).dot(u)
	if not above.is_empty():
		h = maxf(h, ((above["position"] as Vector3) - front).dot(u))
	return front + u * (h + rest)


## Whether Lumi can reach over to `dest` and a bale has room there.
func _bale_fits(dest: Vector3, size: float) -> bool:
	var u: Vector3 = up()
	var spot: Vector3 = dest + u * size * 0.25  # the upper half: a slope or a kerb under it is no wall
	var h: float = (spot - _stand()).dot(u)
	var over: Vector3 = spot + u * maxf(0.0, 0.6 - h)
	var from: Vector3 = _stand() + u * maxf(0.6, h)
	var to: Vector3 = over + (over - from).normalized() * size * 0.475
	var facing := Basis.looking_at(to - from, u)
	return not _blocked(Vector3(size * 0.95, size * 0.5, from.distance_to(to)), Transform3D(facing, (from + to) * 0.5)) \
		and not _blocked(Vector3(size * 0.95, size * 0.5, size * 0.95), Transform3D(facing, spot))


## Something solid in this box. The ground is not meant, nor trash: bales rest on heaps.
func _blocked(box: Vector3, at: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = box
	q.shape = shape
	q.transform = at
	q.collision_mask = PhysLayers.SOLID
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 16):
		var co := hit["collider"] as CollisionObject3D
		if co != null and (co.collision_layer & PhysLayers.MOUND) == 0 and not SphereStreamer.is_ground(co):
			return true
	return false


## [orbit] place_top_cube on a round planet: everything along the local up.
func _place_cube_sphere(c: JunkCube) -> void:
	var dest: Vector3 = _put_down_spot(c.size)
	var u: Vector3 = sphere.up_at(dest)
	var start: Vector3 = c.global_position
	var rest_basis: Basis = global_basis.orthonormalized()
	c.set_meta(DROP_POSE, Transform3D(rest_basis, dest))
	var tw := c.create_tween()
	tw.tween_method(func(t: float) -> void:
		var top: Vector3 = (start + dest) * 0.5 + u * 0.6
		c.global_position = start.lerp(top, t).lerp(top.lerp(dest, t), t)
		, 0.0, 1.0, 0.2)
	tw.tween_callback(func() -> void:
		c.global_basis = rest_basis
		c.remove_meta(DROP_POSE)
		c.set_carried(false)
		c.linear_velocity = Vector3.ZERO
		Audio.play("thud", 1.0, -6.0)
		rumble(0.15, 0.3, 0.08)  # [v6feel]
		c.squish(0.18))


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
	# The spring compresses the robot. Keep its motion at the seat, but
	# never pass the squash through to the rigid bodies on the tray.
	var seat := CarryPoint.frame(model, self)
	_stack_root.transform = Transform3D(seat.basis.orthonormalized(), seat * CarryPoint.of(model, self))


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
				model.bale_seated(c.size)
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

var _hint_frame: int = -1
var _hint_dt: float = 0.0
## Finding a piece costs more than the rest of these hints together, so it is not done for every
## picture. The head turns slowly anyway; the ring keeps to its piece in between and moves on at
## once when that is gone.
const LOOK_EVERY_S: float = 0.12
const AIM_EVERY_S: float = 0.05
var _look_wait: float = 0.0
var _look_pid: int = -1
var _aim_wait: float = 0.0
var _aim_pid: int = -1
var _salvage_pid: int = -1  # the same on the landing deck, when the field has nothing in reach


## What only the picture shows (the prompt, the aim ring, where he looks). A slow computer runs
## several physics ticks before each picture: only the first of them works this out.
func _tick_hints(delta: float) -> void:
	_hint_dt += delta
	if _hint_frame == Engine.get_process_frames():
		return
	_hint_frame = Engine.get_process_frames()
	# What stands in reach is asked for ANSWER_EVERY_S, and at once after a key that uses it.
	_answer_wait -= _hint_dt
	if input.interact_pressed() or input.drop_pressed():
		_answer_wait = 0.0
	_update_hints(_hint_dt, _answer_wait > 0.0)
	_hint_dt = 0.0


const ANSWER_EVERY_S: float = 0.05
var _answer_wait: float = 0.0
var _answer: String = ""      # what the world offered last
var _answer_bill: Dictionary = {}


## `keep`: the world's last answer still stands (only _tick_hints says so).
func _update_hints(delta: float, keep: bool = false) -> void:
	prompt_bill.clear()
	if cine_hold:  # [v9intro]
		prompt = ""
		_idle_time = 0.0
		return
	prompt = ""
	var look: Variant = null
	var near_cube: JunkCube = pickup_target()
	if near_cube:
		prompt = "pick_up"
		look = near_cube.global_position
	elif not carried.is_empty():
		prompt = _carry_prompt()
		if prompt.is_empty():
			var depot: Node3D = world.depot if world else null
			if depot:
				look = depot.global_position
				prompt = "place" if not has_meta("aboard") and not (depot as Depot).pad_contains(global_position) else ""
	elif world and world.field:
		_look_wait -= delta
		if _look_wait <= 0.0 or not _still_lies(_look_pid):
			_look_wait = LOOK_EVERY_S
			_look_pid = world.field.find_scoop_target(scoop_origin(), forward(), stat("scoop_reach") + 2.0, stat("scoop_width") + 1.5)
		if _look_pid >= 0:
			look = world.field.piece_pos[_look_pid]
	# The parked sled reads E before he does (HoverSled._unhandled_input), also over a bale or with one
	# in his hands. The screen said "pick up" then, and E rode the sled.
	var sites := OrbitSites.of(world)
	var ride: String = sites.interact_prompt() if sites else ""
	if ride != "":
		prompt = ride
	if world and world.has_method("interact_prompt") and prompt == "":
		if keep:
			prompt_bill.merge(_answer_bill)
		else:
			_answer = world.interact_prompt(self)
			_answer_bill = prompt_bill.duplicate()
			_answer_wait = ANSWER_EVERY_S
		prompt = _answer
	if _cubing > 0.0 and near_cube == null and not _at_build_spot():
		prompt = ""
	model.look_toward(look)
	_update_aim(delta)
	# Idle: he settles, looks about, now and then fidgets; much later he dozes off (player/lumi_idle.gd).
	if model.holding:  # [v10ui] the map in his hands: the player is turning it, not away (a snore's "z" floated over the globe)
		_idle_time = 0.0
	_idle_time = idle_life.tick_patch(self, delta, _idle_time)  # [idle] the clock stops while he is busy
	_idle_time = dance.tick_patch(self, delta, _idle_time)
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


## True for no piece at all (-1): that answer stands until the next search too.
func _still_lies(pid: int) -> bool:
	return pid < 0 or (pid < world.field.piece_alive.size() and world.field.piece_alive[pid] != 0)


## The ring marks the next scoop pulse. As in _handle_scoop, a field
## piece takes priority over the loose salvage on the landing deck.
## `delta` counts down to the next search; without it this call searches.
func _update_aim(delta: float = INF) -> void:
	pickup_fx.aim = null
	if not world or tool != Tool.SCOOP or not _scoop_ready() or not compartment.can_accept(capacity()):
		return
	var source: Object = world.get("view")
	if not source or world.get("field") == null:
		return
	var origin := scoop_origin()
	var dir := forward()
	var reach := stat("scoop_reach")
	var width := stat("scoop_width")
	_aim_wait -= delta
	var fresh: bool = _aim_wait <= 0.0 or not _still_lies(_aim_pid)
	if fresh:
		_aim_wait = AIM_EVERY_S
		_aim_pid = Pace.find_scoop_target(world.field, origin, dir, reach, width, Pace.lift_class())
	var pid: int = _aim_pid
	if pid < 0:
		# The loose salvage is a list of its own, looked through as rarely as the field.
		source = get_tree().get_first_node_in_group(&"local_salvage")
		if not source:
			return
		if fresh or not source.has_piece(_salvage_pid):
			_salvage_pid = source.scoop_target(origin, dir, reach, width)
		pid = _salvage_pid
		if pid < 0:
			return
	var xf: Transform3D = source.piece_transform(pid)
	var mesh: Mesh = source.piece_mesh(pid)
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
	var cargo := {
		"pos": [global_position.x, global_position.y, global_position.z],
		"yaw": rotation.y,
		"compartment": compartment.to_dict(),
		"carried": c,
	}
	# Juno's first voluntary delivery belongs to one carried bale. Store
	# its position in this planet's stack, never a live node or a sale.
	var ob := world.get("objectives") as Objectives if world else null
	if ob and is_instance_valid(ob.offered_bale):
		var slot := carried.find(ob.offered_bale)
		if slot >= 0:
			cargo["guided_bale"] = slot
	# The field lost these bites already. Keep each one separate because
	# each arrival earns its own XP and salvage. Saving never pays it.
	if not _incoming.is_empty():
		cargo["incoming"] = _incoming.values().duplicate(true)
	# The price bonus belongs to this load. The live combo clock,
	# chimes, and contract awards are never restarted by Continue.
	var events := world.get("events") as WorldEvents if world else null
	if events and events.streak and events.streak.bale_peak > 0 and (compartment.fill > 0.0 or not _incoming.is_empty()):
		cargo["bale_peak"] = events.streak.bale_peak
	return cargo


func from_dict(d: Dictionary) -> void:
	var p: Array = d.get("pos", [0.0, 0.0, 3.0])
	global_position = Vector3(float(p[0]), float(p[1]) + 0.05, float(p[2]))
	rotation.y = float(d.get("yaw", 0.0))
	restore_cargo(d)


## Cargo stays with the planet that supplied it. A local hop carries it,
## while a return from orbit restores this planet's stack and chest.
func restore_cargo(d: Dictionary) -> void:
	_incoming.clear()
	_held_bites.clear()
	compartment.from_dict(d.get("compartment", {}))
	if d.get("incoming") is Array:
		for bite: Variant in d["incoming"]:
			if not bite is Array or bite.size() != 2 or not bite[0] is String or not Economy.junk_types.has(bite[0]):
				continue
			if not (bite[1] is int or bite[1] is float) or not is_finite(bite[1]) or bite[1] <= 0.0:
				continue
			# The scoop streak was credited at take. Only the ordinary
			# arrival remains, on the first unpaused frame after loading.
			compartment.reserve(bite[1])
			_queue_field_bite(bite[0], bite[1], 0.0)
	var events := world.get("events") as WorldEvents if world else null
	if events and events.streak:
		var peak: Variant = d.get("bale_peak", 0)
		var valid := (peak is int or peak is float) and is_finite(peak) and compartment.reserved_fill() > 0.0
		events.streak.bale_peak = clampi(int(peak), 0, events.streak.max_tier) if valid else 0
	_show_chest(capacity())
	EventBus.compartment_changed.emit(compartment.fill, capacity())
	# The saved stack replaces the live one. Restoring twice never adds a copy.
	for old: JunkCube in carried:
		if is_instance_valid(old):
			old.queue_free()
	carried.clear()
	_lifts.clear()
	for cd: Dictionary in d.get("carried", []):
		var cube: JunkCube = JunkCube.from_dict(cd)
		world.add_cube(cube)
		pick_up(cube)
	var slot: Variant = d.get("guided_bale")
	if (slot is int or slot is float) and slot >= 0 and slot < carried.size() and slot == int(slot):
		var ob := world.get("objectives") as Objectives if world else null
		if ob:
			ob.resume_delivery(carried[int(slot)])
