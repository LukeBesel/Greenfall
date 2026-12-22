extends RefCounted
## [F231] Plays a trace (trace_model.gd) on the real Patch, SphereInput, SphereMotor and InputGuard
## with engine input events (Input.parse_input_event through tools/input_probe.gd). After every
## event it compares what the game does with what the hand and the screen say it should.
##
## Faults:
##   GHOST_WALK / GHOST_SCOOP / GHOST_BOOST   in play, the game acts with nothing down
##   LEAK_WALK / LEAK_SCOOP / LEAK_BOOST      the game acts while play is away (a screen, a film,
##                                            the pause menu, the window unfocused)
##   LEAK_ENABLED    a screen or film is open and input.enabled is true
##   STUCK_OFF       nothing is open and input.enabled is false
##   DEAD_WALK / DEAD_SCOOP / DEAD_BOOST      in play, really held, and nothing happens (not
##                                            counting keys held through a focus change, which
##                                            need a new press by design)

const Model := preload("res://systems/fable/f231/trace_model.gd")
const Probe := preload("res://tools/input_probe.gd")
const Gate := preload("res://systems/fable/f231/input_gate.gd")

## Lumi glides for about 40 ticks after the stick is let go (measured), so each event gets 45
## ticks and the last 5 are watched.
const STEP_TICKS := 45
const WATCH_TICKS := 5

var tree: SceneTree
var lumi: Patch
var cam: SphereCam
## Candidate mode: screens take and give the keys through the owner gate (input_gate.gd).
var gate: Gate = null
var steps_run: int = 0


func setup(p_tree: SceneTree, p_lumi: Patch, p_cam: SphereCam, use_gate: bool = false) -> RefCounted:
	tree = p_tree
	lumi = p_lumi
	cam = p_cam
	(lumi.input as SphereInput).body = lumi
	if use_gate:
		gate = Gate.new().attach(lumi.input, cam)
	return self


func _frames(n: int) -> void:
	for i: int in n:
		if tree.paused:
			await tree.process_frame
		else:
			await tree.physics_frame


func _owner(name: String, on: bool) -> void:
	var inp: SphereInput = lumi.input
	if gate != null:
		if on:
			gate.take(name)
		else:
			gate.give(name)
		return
	match name:
		"SCREEN":
			inp.enabled = not on  # automation/rocket.gd 607/671, story/first_seed.gd 234/273, ...
		"CMD":
			# robots/sphere/sphere_command.gd 337
			inp.enabled = not on and (cam == null or cam.input_enabled)
		"FILM":
			inp.enabled = not on  # story/cine.gd _set_player_enabled
			cam.input_enabled = not on


func _send(s: Model.State, ev: String) -> void:
	var guard: InputGuard = InputGuard.instance()
	if ev == "TAPM" or ev == "TAPT":
		if ev == "TAPT" and not s.pad:
			return
		_hand("MOUSE" if ev == "TAPM" else "TRIG", true)
		await _frames(2)
		_hand("MOUSE" if ev == "TAPM" else "TRIG", false)
		return
	var name: String = ev.substr(0, ev.length() - 1)
	var on: bool = ev.ends_with("+")
	if name in Model.HAND:
		var pad_ev: bool = name in ["STICK", "TRIG"]
		if (pad_ev and s.pad) or (not pad_ev and s.focus):
			_hand(name, on)
		return
	match name:
		"FOCUS":
			guard.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT if not on else Node.NOTIFICATION_APPLICATION_FOCUS_IN)
			if on and lumi.input.has_method("window_back"):
				lumi.input.call("window_back")
		"PAUSE":
			tree.paused = on
		"HOLD":
			lumi.cine_hold = on
		"PAD":
			if not on:
				# The engine (core/input/input.cpp, 4.7) drops this device's action states. A script
				# cannot call that, so the same end state is made with the device's own zero events.
				Probe.axis(JOY_AXIS_LEFT_Y, 0.0)
				Probe.axis(JOY_AXIS_TRIGGER_RIGHT, 0.0)
			Input.joy_connection_changed.emit(0, on)
			if on:
				# Back: the stick or trigger still held reports its position on its next change.
				if s.hand["STICK"]:
					Probe.axis(JOY_AXIS_LEFT_Y, -1.0)
				if s.hand["TRIG"]:
					Probe.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0)
		_:
			_owner(name, on)


static func _hand(name: String, on: bool) -> void:
	match name:
		"W": Probe.key(KEY_W, on)
		"SHIFT": Probe.key(KEY_SHIFT, on)
		"STICK": Probe.axis(JOY_AXIS_LEFT_Y, -1.0 if on else 0.0)
		"TRIG": Probe.axis(JOY_AXIS_TRIGGER_RIGHT, 1.0 if on else 0.0)
		"MOUSE": Probe.mouse_btn(MOUSE_BUTTON_LEFT, on)


func _observe(s: Model.State) -> Array[String]:
	var inp: SphereInput = lumi.input
	var p0: Vector3 = lumi.global_position
	await _frames(WATCH_TICKS)
	var walks: bool = lumi.global_position.distance_to(p0) > 0.04
	if walks and not (s.play() and s.hand_walk()) and not tree.paused:
		# A boosted Lumi takes up to two seconds to glide to a stop: look again before calling it.
		await _frames(110)
		p0 = lumi.global_position
		await _frames(WATCH_TICKS)
		walks = lumi.global_position.distance_to(p0) > 0.04
	var live: bool = not tree.paused and not lumi.cine_hold
	var scoops: bool = live and inp.scoop_held()
	var boosts: bool = live and inp.boost_held()
	var out: Array[String] = []
	var play: bool = s.play()
	var want_scoop: bool = s.hand_scoop() if s.hold_mode else s.toggle
	var clean_scoop: bool = (s.clean_scoop() if s.hold_mode else s.toggle) and not s.hold
	if play:
		if walks and not s.hand_walk():
			out.append("GHOST_WALK")
		if scoops and not want_scoop:
			out.append("GHOST_SCOOP")
		if boosts and not s.hand_boost():
			out.append("GHOST_BOOST")
		if not walks and s.clean_walk():
			out.append("DEAD_WALK")
		if not scoops and clean_scoop:
			out.append("DEAD_SCOOP")
		if not boosts and s.clean_boost() and not s.hold:
			out.append("DEAD_BOOST")
		if not inp.enabled:
			out.append("STUCK_OFF")
	else:
		if walks:
			out.append("LEAK_WALK")
		if scoops:
			out.append("LEAK_SCOOP")
		if boosts:
			out.append("LEAK_BOOST")
		if not s.open.is_empty() and inp.enabled:
			out.append("LEAK_ENABLED")
	return out


## Plays `trace`. Returns {"faults": {kind: first step index}, "log": [[event, [faults]]]}.
func run(trace: Array, hold_mode: bool) -> Dictionary:
	var inp: SphereInput = lumi.input
	var hold0: bool = Settings.hold_to_scoop
	Settings.hold_to_scoop = hold_mode
	_reset()
	await Probe._home(tree, lumi)
	var s := Model.State.new()
	s.hold_mode = hold_mode
	var faults := {}
	var log: Array = []
	var i: int = 0
	for ev: String in trace:
		var before := Model.State.new()
		_copy(s, before)
		if not Model.apply(s, ev):
			continue
		await _send(before, ev)
		await _frames(STEP_TICKS - WATCH_TICKS)
		var f: Array[String] = await _observe(s)
		for k: String in f:
			if not faults.has(k):
				faults[k] = i
		log.append([ev, f])
		i += 1
		steps_run += 1
	_reset()
	Settings.hold_to_scoop = hold0
	return {"faults": faults, "log": log}


func _reset() -> void:
	var inp: SphereInput = lumi.input
	tree.paused = false
	lumi.cine_hold = false
	if gate != null:
		gate.clear()
	inp.enabled = true
	cam.input_enabled = true
	Probe.all_up()
	Probe.key(KEY_SHIFT, false)
	inp._drop_latched()
	inp.set("_scoop_block", false)
	if inp.has_method("window_back"):
		inp.call("window_back")


static func _copy(a: Model.State, b: Model.State) -> void:
	b.hand = a.hand.duplicate()
	b.focus = a.focus
	b.pad = a.pad
	b.paused = a.paused
	b.hold = a.hold
	b.open = a.open.duplicate()
	b.toggle = a.toggle
	b.refocus_dead = a.refocus_dead.duplicate()
	b.hold_mode = a.hold_mode
	b.taint = a.taint.duplicate()
