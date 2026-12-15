class_name FairWake
extends Node3D
## Fairground's wake (issue 98, V04): the moment the base's power comes back, the fair starts up in
## the order a fair opens. The ticket booth first: its lamp catches (a stutter, then steady) and the
## roller shutter over its window rolls up into the sign box, so the lit window shows. Then the
## carousel: the lamps round its crown come on a quarter at a time and a warm light opens under the
## canopy; the drive takes up and the carousel turns half a round, the horses rising and falling on
## their brass poles from the crank, and coasts to a stop in its home pose. Then it stands still,
## lit. Nothing runs once it has stopped.
##
## Everything is a pure function of one time t (pose_at): t = 0 is the asleep pose (shutter down,
## lamps dark, the canopy light off), t = DURATION the settled pose. A half turn brings every horse
## back to its own height and look (the ring repeats every 6 of its 12 horses), so the settled
## carousel is the same carousel the fair was built with. A loaded or streamed-in base that already
## has power shows pose_at(DURATION); only a live broken -> powered change plays it (fairground.gd
## set_state). Reduced motion: no stutter, no turn, no bob; the shutter and the lamps still come on.
##
## Frame: the site's (this node sits at the character layer's origin); the rotor and the shutter are
## placed by fairground.gd.

signal settled

const DURATION: float = 12.0
const T_BOOTH: float = 0.5       # the booth lamp catches (stutters until T_BOOTH_ON)
const T_BOOTH_ON: float = 0.95
const T_SHUTTER: float = 1.0     # the shutter starts up
const T_SHUTTER_UP: float = 2.5  # rolled into the sign box
const T_CROWN: float = 2.9       # the crown lamps, a quarter at a time, CROWN_STEP apart
const CROWN_STEP: float = 0.3
const T_TURN: float = 4.2        # the drive takes up
const T_STOP: float = 11.2       # coasted to a stop
const TURN: float = PI           # half a round: every horse back at its own height
const BOB: float = 0.11          # crank throw (m): a horse rides BOB * 2 at most below/above rest
const SHUTTER_MIN: float = 0.06  # the shutter's rolled-up height (fraction of the window)
const LIGHT_ENERGY: float = 0.9  # the canopy light, modest
## Past this distance (m) from the camera the wake is not played: it goes to the settled pose.
const FAR_M: float = 160.0

var rotor: Node3D                         # the carousel's turning part (deck, drum, poles, canopy)
var horses: Array[Node3D] = []            # three crank groups of four horses (children of rotor)
var crown_lamps: Array[MeshInstance3D] = []  # four quarters of the crown's lamps (children of rotor)
var shutter: Node3D                       # the booth's roller shutter (scaled from its top edge)
var booth_lamp: MeshInstance3D
var light: OmniLight3D
var rotor_yaw: float = 0.0                # the rotor's home yaw (site)

var t: float = DURATION
var playing: bool = false
var played: int = 0
var powered: bool = false
var _calm: bool = false
var _lamp_key: Array = []                 # per lamp mesh the material state last set (no per-frame churn)


## Wires up the parts (fairground.gd builds them). Lamps keep their own materials: the base's paint
## pass leaves them alone.
func setup(p_rotor: Node3D, p_horses: Array[Node3D], p_crown: Array[MeshInstance3D], p_shutter: Node3D, p_booth_lamp: MeshInstance3D) -> void:
	rotor = p_rotor
	horses = p_horses
	crown_lamps = p_crown
	shutter = p_shutter
	booth_lamp = p_booth_lamp
	if rotor:
		rotor_yaw = rotor.rotation.y
		light = OmniLight3D.new()
		light.name = "CanopyLight"
		light.light_color = KitMat.GLOW["warm"]
		light.omni_range = 8.0
		light.omni_attenuation = 1.4
		light.light_energy = 0.0
		light.shadow_enabled = false
		light.visible = false
		light.position = Vector3(0, 3.5, 0)
		rotor.add_child(light)
	_lamp_key.resize(crown_lamps.size() + 1)
	set_process(false)


# --- Playing ---------------------------------------------------------------------------------------

## The asleep pose. Stops a wake in progress.
func show_broken() -> void:
	powered = false
	_stop_at(0.0)


## The awake pose at once (a load, a base streamed back in, a far base, a repeated update).
func show_settled() -> void:
	powered = true
	_stop_at(DURATION)


## Plays the wake from the asleep pose. Does nothing while it plays or once it has settled
## (repeated state updates never replay it). A far base settles at once.
func play() -> void:
	if playing or (t >= DURATION and played > 0 and powered):
		return
	powered = true
	if _too_far():
		print("[base-restart] fairground: woken out of sight, settled at once")
		show_settled()
		return
	played += 1
	_calm = _reduced_motion()
	t = 0.0
	playing = true
	pose_at(t)
	set_process(true)
	print("[base-restart] fairground: the fair wakes (%s)" % ("reduced motion" if _calm else "booth, crown lamps, a half turn"))


func _stop_at(at_t: float) -> void:
	var was: bool = playing
	playing = false
	t = at_t
	set_process(false)
	pose_at(t)
	if was and at_t >= DURATION:
		settled.emit()


func _process(delta: float) -> void:
	if not playing:
		set_process(false)
		return
	if _too_far():  # the rocket left mid-wake: finish it unseen
		show_settled()
		return
	var t0: float = t
	t = minf(t + delta, DURATION)
	_sounds(t0, t)
	pose_at(t)
	if t >= DURATION:
		playing = false
		set_process(false)
		print("[base-restart] fairground: the carousel has stopped, lit")
		settled.emit()


func _sounds(t0: float, t1: float) -> void:
	if not is_inside_tree() or not has_node("/root/Audio"):
		return
	if t0 < T_SHUTTER_UP and t1 >= T_SHUTTER_UP and shutter:
		Audio.play_machine("clink", shutter, 0.9, -16.0)  # the shutter seats in its box
	if not _calm and t0 < T_STOP - 0.1 and t1 >= T_STOP - 0.1 and rotor:
		Audio.play_machine("clunk", rotor, 1.1, -14.0)  # the brake takes it


func _too_far() -> bool:
	if not is_inside_tree():
		return true
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return false  # headless tests without a camera: play it
	var at: Vector3 = rotor.global_position if rotor else global_position
	return cam.global_position.distance_to(at) > FAR_M


static func _reduced_motion() -> bool:
	var s: Variant = Engine.get_main_loop().root.get_node_or_null("/root/Settings") if Engine.get_main_loop() is SceneTree else null
	return s != null and bool(s.get("reduced_motion"))


# --- The pose --------------------------------------------------------------------------------------

## The carousel's turn (rad from home) at time `at`: the drive takes up, runs, and the carousel
## coasts to its stop (smootherstep: no jerk at either end).
func turn_at(at: float) -> float:
	if _calm or not powered:
		return 0.0
	var u: float = clampf((at - T_TURN) / (T_STOP - T_TURN), 0.0, 1.0)
	return TURN * u * u * u * (u * (u * 6.0 - 15.0) + 10.0)


## A crank group's lift (m) on its poles at a turn `a`: zero at home and after a half turn.
static func bob_at(group: int, a: float) -> float:
	var ph: float = TAU * group / 3.0
	return BOB * (sin(2.0 * a + ph) - sin(ph))


## How far the shutter is down (1 closed .. SHUTTER_MIN rolled up).
func shutter_at(at: float) -> float:
	if not powered:
		return 1.0
	var u: float = smoothstep(T_SHUTTER, T_SHUTTER_UP, at)
	return lerpf(1.0, SHUTTER_MIN, u)


## The booth lamp: off, a stutter (two blinks, none with reduced motion), then on.
func booth_lit_at(at: float) -> bool:
	if not powered or at < T_BOOTH:
		return false
	if at >= T_BOOTH_ON or _calm:
		return true
	var k: float = (at - T_BOOTH) / (T_BOOTH_ON - T_BOOTH)
	return k < 0.2 or (k > 0.45 and k < 0.6) or k > 0.85


## How many crown quarters are lit.
func crown_lit_at(at: float) -> int:
	if not powered or at < T_CROWN:
		return 0
	return mini(int((at - T_CROWN) / CROWN_STEP) + 1, crown_lamps.size())


## The canopy light's energy (0 .. LIGHT_ENERGY), opening with the crown lamps.
func light_at(at: float) -> float:
	if not powered:
		return 0.0
	return LIGHT_ENERGY * smoothstep(T_CROWN, T_CROWN + CROWN_STEP * 4.0 + 0.4, at)


## Puts every part where it is at time `at` (0 asleep .. DURATION settled).
func pose_at(at: float) -> void:
	var a: float = turn_at(at)
	if rotor:
		rotor.rotation.y = rotor_yaw - a  # clockwise seen from above
	for g: int in horses.size():
		horses[g].position.y = bob_at(g, a) if not _calm else 0.0
	if shutter:
		shutter.scale = Vector3(1, shutter_at(at), 1)
	_lamp(0, booth_lamp, booth_lit_at(at), 2.2)
	var n: int = crown_lit_at(at)
	for k: int in crown_lamps.size():
		var e: float = 2.2
		if k == n - 1 and at < T_CROWN + CROWN_STEP * 4.0:  # the newest quarter warms up
			e = 1.2
		_lamp(k + 1, crown_lamps[k], k < n, e)
	if light:
		var en: float = light_at(at)
		light.light_energy = en
		light.visible = en > 0.01


func _lamp(slot: int, mi: MeshInstance3D, lit: bool, energy: float) -> void:
	if mi == null:
		return
	var key: String = "%s:%.1f" % [lit, energy]
	if slot < _lamp_key.size() and _lamp_key[slot] == key:
		return
	if slot < _lamp_key.size():
		_lamp_key[slot] = key
	var m: StandardMaterial3D = KitMat.trim("warm", lit, energy)
	for s: int in mi.mesh.get_surface_count():
		mi.set_surface_override_material(s, m)


# --- For tests and tools ---------------------------------------------------------------------------

## The carousel (world): where a camera should look.
func focus_point() -> Vector3:
	return rotor.global_position + Vector3(0, 2.0, 0) if rotor else global_position


func booth_is_lit() -> bool:
	return _lamp_key.size() > 0 and str(_lamp_key[0]).begins_with("true")


func crown_lamps_lit() -> int:
	var n: int = 0
	for k: int in crown_lamps.size():
		if str(_lamp_key[k + 1]).begins_with("true"):
			n += 1
	return n
