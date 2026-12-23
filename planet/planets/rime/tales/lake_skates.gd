extends Node
## The ferrymen's skates under Lumi (lake.gd): his own motor, retuned while he stands on the chapter's
## ice (as player/vehicle.gd does for the hover-sled) and put back to the last digit when he leaves it.
## The motor alone slides him sideways to a new way and loses his speed over it; a skate turns with him.
## So each tick, before Lumi moves, his speed is turned toward the way he is asked to go and kept.

const Props := preload("res://planet/planets/rime/tales/lake_props.gd")
const KEYS: Array[String] = ["speed_mult", "boost_mult", "boost_lift", "accel", "decel", "turn_rate", "turn_max", "ease_rate", "ease_floor"]
## The sled keeps the motor's values under names of its own while he rides it.
const SLED_KEYS: Dictionary = {"speed_mult": "speed_mult", "boost_mult": "boost_mult", "accel": "accel", "decel": "decel", "turn": "turn_rate"}
const TOP: float = 8.6          # m/s on dark ice
const WHITE_TOP: float = 3.0
const FEEL: Dictionary = {"boost_mult": 1.35, "boost_lift": 0.0, "accel": 5.5, "decel": 1.5, "turn_rate": 9.0, "turn_max": 7.0, "ease_rate": 1.7, "ease_floor": 0.8}
const TOP_FAST: float = 11.0    # m/s, however fast his upgrades make him on foot: the lines are drawn for skating
const EDGE: float = 16.0        # m/s2 sideways that the blades hold: at TOP a bow of 4.6 m
const BOW: float = TOP * TOP / EDGE  # m: a faster Lumi must still be able to follow the lines' bends
const SPIN: float = 4.5         # rad/s, the fastest turn when slow
const BRAKE: float = 10.0       # m/s2 when he is steered back the way he came
const BRAKE_AT: float = 2.2     # rad

var lumi: Patch
var on: bool = false            # under him now
var lean: float = 0.0           # rad, to his left
var push: float = 0.0           # 0..1: he strides to gain speed
var _saved: Dictionary = {}
var _pair: Node3D
var _t: float = 0.0


func _init() -> void:
	name = "Skates"


func _exit_tree() -> void:
	take_off()


func put_on(p_lumi: Patch) -> void:
	if on or p_lumi.sphere_motor == null:
		return
	lumi = p_lumi
	var m: SphereMotor = lumi.sphere_motor
	for k: String in KEYS:
		_saved[k] = m.get(k)
	for k: String in FEEL:
		m.set(k, FEEL[k])
	on = true
	if lumi.model != null:
		_pair = Props.skates()
		lumi.model.add_child(_pair)
	var sled: HoverSled = _sled()
	if sled != null and not sled.mounted_changed.is_connected(_on_sled):
		sled.mounted_changed.connect(_on_sled)


func take_off() -> void:
	if not on:
		return
	on = false
	lean = 0.0
	push = 0.0
	if is_instance_valid(_pair):
		_pair.queue_free()
	if not is_instance_valid(lumi):
		return
	if lumi.model != null:
		lumi.model.rotation.z = 0.0
	for k: String in _saved:
		lumi.sphere_motor.set(k, _saved[k])
	_saved.clear()


func _sled() -> HoverSled:
	return lumi.world.get_node_or_null("HoverSled") as HoverSled if lumi.world != null else null


## He got on the sled with the skates on: it has kept the skates' values as his own, and would give him
## those back when he gets off. It gets his real ones.
func _on_sled(mounted: bool) -> void:
	if not mounted or not on:
		return
	var sled: HoverSled = lumi.get_node_or_null("HoverSled") as HoverSled
	var kept: Dictionary = sled.get("_saved")
	for k: String in SLED_KEYS:
		kept[k] = _saved[SLED_KEYS[k]]
		_saved.erase(SLED_KEYS[k])  # the motor has the sled's now
	take_off()


## The way he is asked to go, as Patch._move reads it: 0..1 long, along the ground.
func wish() -> Vector3:
	if lumi.input == null:
		return Vector3.ZERO
	var mv: Vector3 = lumi.input.get_world_move(0.0)
	if lumi.input.get("world_space") == true:
		return mv.slide(lumi.up())
	var f: Basis = lumi.sphere_cam.get("frame") if lumi.sphere_cam != null and "frame" in lumi.sphere_cam else lumi.global_basis
	return f.x * mv.x + f.z * mv.z


## One physics tick, before Lumi's own. white: he stands on dead ice. groove: the way an old line under
## him runs (zero: none), with a pull back to its middle in it; his blades find it by themselves.
func tick(delta: float, white: bool, groove: Vector3) -> void:
	if not on:
		return
	var m: SphereMotor = lumi.sphere_motor
	var walk: float = maxf(lumi.stat("move_speed"), 0.1)
	m.speed_mult = (WHITE_TOP if white else clampf(walk * 1.25, TOP, TOP_FAST)) / walk
	var want: Vector3 = wish()
	var v: float = m.hv.length()
	m.decel = 7.0 if white else (3.0 if v < 1.6 else float(FEEL["decel"]))
	var turn: float = 0.0
	if want.length() > 0.1 and v > 0.4 and m.grounded:
		var to: Vector3 = want.normalized()
		if groove != Vector3.ZERO and to.dot(groove.normalized()) > 0.6:
			to = to.lerp(groove.normalized(), 0.7).normalized()
		turn = m.hv.signed_angle_to(to, lumi.up())
		if absf(turn) > BRAKE_AT:
			m.hv = m.hv.move_toward(Vector3.ZERO, BRAKE * delta)
			turn = 0.0
		else:
			var most: float = minf(maxf(EDGE / v, v / BOW), SPIN) * delta
			turn = clampf(turn, -most, most)
			m.hv = m.hv.rotated(lumi.up(), turn)
	push = move_toward(push, clampf(want.length(), 0.0, 1.0) * float(v < m.speed * m.speed_mult * 0.93), delta * 3.0)
	_pose(delta, turn / maxf(delta, 0.001), v)


## He leans into the bow, and rocks from skate to skate while he gains speed.
func _pose(delta: float, rate: float, v: float) -> void:
	if lumi.model == null:
		return
	_t += delta * (3.4 + v * 0.25)
	var calm: float = 0.3 if Settings.reduced_motion else 1.0
	lean = lerpf(lean, clampf(rate * v * 0.02, -0.34, 0.34) * calm, 1.0 - exp(-7.0 * delta))
	lumi.model.rotation.z = lean + sin(_t) * 0.075 * push * calm
