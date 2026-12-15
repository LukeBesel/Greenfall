extends RefCounted
## F096: a reference trace for inputs held across a transition. Drives the real Patch, SphereInput,
## SphereMotor, SphereCam and InputGuard with engine input events (Input.parse_input_event through
## tools/input_probe.gd; no native or OS-level injection) and records, after the transition, three
## separate facts for each hold:
##   pressed  the engine's action state (Input.is_action_pressed)
##   bound    something bound to the action is down in the engine's key, button or axis table
##   acts     the game is acting on it (Lumi walks, the scoop runs, the camera turns)
## and compares them with what the player's hand is doing. That separates a lost release (the
## engine still thinks a key is down) from persisted gameplay state (the game acts with nothing down).

const Probe := preload("res://tools/input_probe.gd")

const HOLDS: Array[String] = ["W key", "left stick", "Shift boost", "Space hop", "mouse scoop (hold)", "trigger scoop (hold)", "scoop (toggle)", "right stick look"]
const TRANSITIONS: Array[String] = ["window loses focus", "screen or Command view", "pause menu", "film", "Lumi held only (cine_hold)", "landing"]
## hand: what the player's hand does during the transition.
##   "holds"    still down throughout and after
##   "lets go"  let go while away and the game is told (a release event arrives)
##   "lost"     let go while away and the release never arrives
const HANDS: Array[String] = ["holds", "lets go", "lost"]

const V_HELD := "held, acts"
const V_IDLE := "idle"
const V_REPRESS := "held but ignored until pressed again"
const V_GHOST_LOST := "LOST RELEASE: acts after he let go, engine still sees it down"
const V_GHOST_STATE := "PERSISTED STATE: acts with nothing down"
const V_GHOST_ORPHAN := "ORPHAN PRESS: action pressed with nothing bound down"
const V_STALE_TABLE := "idle, but the engine's key table still says down"


static func _action(hold: String) -> String:
	return {"W key": "move_forward", "left stick": "move_forward", "Shift boost": "boost", "Space hop": "jump",
		"mouse scoop (hold)": "scoop", "trigger scoop (hold)": "scoop", "scoop (toggle)": "scoop", "right stick look": "look_right"}[hold]


static func set_hold(hold: String, down: bool) -> void:
	match hold:
		"W key": Probe.key(KEY_W, down)
		"left stick": Probe.axis(JOY_AXIS_LEFT_Y, -1.0 if down else 0.0)
		"Shift boost": Probe.key(KEY_SHIFT, down)
		"Space hop": Probe.key(KEY_SPACE, down)
		"mouse scoop (hold)", "scoop (toggle)": Probe.mouse_btn(MOUSE_BUTTON_LEFT, down)
		"trigger scoop (hold)": Probe.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0 if down else 0.0)
		"right stick look": Probe.axis(JOY_AXIS_RIGHT_X, 1.0 if down else 0.0)


## Whether the game is acting on the hold right now.
static func acts(hold: String, lumi: Patch, cam: SphereCam, yaw_before: float) -> bool:
	var inp: SphereInput = lumi.input
	match hold:
		"W key", "left stick": return lumi.sphere_motor.hv.length() > 1.0
		"Shift boost": return not lumi.cine_hold and inp.boost_held()
		"Space hop": return not lumi.cine_hold and inp.jump_held()
		"right stick look": return absf(Probe._yaw_of(cam) - yaw_before) > 0.01
	return not lumi.cine_hold and inp.scoop_held()


static func verdict(hand_down: bool, pressed: bool, bound: bool, acting: bool) -> String:
	if acting:
		if hand_down:
			return V_HELD
		if pressed and bound:
			return V_GHOST_LOST
		if pressed:
			return V_GHOST_ORPHAN
		return V_GHOST_STATE
	if hand_down:
		return V_REPRESS
	if pressed and not bound:
		return V_GHOST_ORPHAN
	return V_STALE_TABLE if bound else V_IDLE


## One cell of the trace. `during_press`: for the toggle, tap once while away instead of before.
static func run(tree: SceneTree, lumi: Patch, cam: SphereCam, hold: String, transition: String, hand: String, during_press: bool = false) -> Dictionary:
	var inp: SphereInput = lumi.input
	inp.body = lumi
	var guard: InputGuard = InputGuard.instance()
	var toggle := hold == "scoop (toggle)"
	var hold0: bool = Settings.hold_to_scoop
	Settings.hold_to_scoop = not toggle
	await Probe._home(tree, lumi)
	cam.input_enabled = true
	cam.set_process(true)
	if not during_press:
		set_hold(hold, true)
		await Probe.ticks(tree, 4)
		if toggle:
			set_hold(hold, false)  # a tap: the scoop stays on with nothing held
		await Probe.ticks(tree, 20)
	var yaw0: float = Probe._yaw_of(cam)
	await Probe.ticks(tree, 4)
	var before: bool = acts(hold, lumi, cam, yaw0)
	# --- away ---
	match transition:
		"window loses focus": guard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		"screen or Command view":
			inp.enabled = false  # as SphereCommand.set_active and every panel do
			cam.input_enabled = false
		"pause menu": tree.paused = true
		"film":
			inp.enabled = false  # story/cine.gd and story/intro.gd _set_player_enabled
			lumi.cine_hold = true
			cam.input_enabled = false
		"Lumi held only (cine_hold)":
			lumi.cine_hold = true  # story/intro.gd _hold_lumi on its own: the keys are not taken
		"landing":
			inp.enabled = false  # the flight owns the keys
			cam.input_enabled = false
	for i: int in 6:
		await tree.process_frame
	if during_press:
		set_hold(hold, true)
		for i: int in 3:
			await tree.process_frame
		set_hold(hold, false)
	elif hand == "lets go" and not toggle:
		set_hold(hold, false)
	for i: int in 6:
		await tree.process_frame
	# --- back ---
	match transition:
		"window loses focus": guard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		"screen or Command view":
			inp.enabled = true
			cam.input_enabled = true
		"pause menu": tree.paused = false
		"film":
			lumi.cine_hold = false
			inp.enabled = true
			cam.input_enabled = true
		"Lumi held only (cine_hold)":
			lumi.cine_hold = false
		"landing":
			inp.enabled = true
			inp.sample_touchdown()  # planet/sites/hub_hop.gd on touchdown
			cam.input_enabled = true
	await Probe.ticks(tree, 30)
	var yaw1: float = Probe._yaw_of(cam)
	await Probe.ticks(tree, 6)
	var action := _action(hold)
	var hand_down: bool = hand == "holds" and not toggle and not during_press
	var out := {"hold": hold, "transition": transition, "hand": "taps while away" if during_press else ("tapped on before" if toggle else hand),
		"before": before, "pressed": Input.is_action_pressed(action), "bound": InputGuard.bound_down(action),
		"acts": acts(hold, lumi, cam, yaw1)}
	out["verdict"] = verdict(hand_down, out.pressed, out.bound, out.acts)
	# --- clean up, so no cell leaks into the next ---
	lumi.cine_hold = false
	tree.paused = false
	inp.enabled = true
	Settings.hold_to_scoop = hold0
	cam.set_process(false)
	set_hold(hold, false)
	Probe.all_up()
	Probe.axis(JOY_AXIS_RIGHT_X, 0.0)
	inp._drop_latched()
	return out


static func line(r: Dictionary) -> String:
	return "[f096] %s | %s | hand %s | before %s | pressed %s bound %s acts %s | %s" % [r.hold, r.transition, r.hand,
		r.before, r.pressed, r.bound, r.acts, r.verdict]
