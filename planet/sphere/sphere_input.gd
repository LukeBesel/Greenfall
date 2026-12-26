class_name SphereInput
extends PlayerInput
## [smove] PlayerInput plus the two planet-walk intents: hover-boost (hold, or double-tap forward and keep it down) and jump (press).
## Actions "boost" / "jump" are registered here if the project doesn't define them yet
## (Shift / left trigger, Space / A); Settings defines both in the game.
## [input] How the controls feel in play (numbers: data/patch.json "input"; the pieces:
## planet/sphere/input_feel.gd; the window and the mouse: planet/sphere/input_guard.gd;
## tools/input_probe.gd measures all of it):
## - the move stick: a radial dead zone with a smooth rescale, a full-speed edge, a response curve,
##   and no twitch the other way when it is let go; keys: a diagonal is no faster than straight on;
## - the scoop: Hold = while the button or trigger is down (a trigger counts from one depth and lets
##   go at a lower one); Toggle = a tap turns it on or off, a longer press works as a hold. A screen,
##   a film or leaving the window turns a toggled scoop off; a press that began while a screen was
##   open (the click that closed it) does not scoop until it is let go;
## - "use" pressed a moment before there is something to use (walking up to the bench, the end of
##   a bale press) still uses it when it turns up (interact_buffer_s). The hop keeps its own press
##   buffer and coyote time on the motor (data/patch.json "jump");
## - a screen or a film taking the keys drops every press held in memory and lets go of any action
##   that reads as down with nothing bound to it down (no stuck key); keys really held stay held;
## - three options for playing with less (docs/ACCESS.md): the boost as a toggle, the full hop from a
##   tap, and the mouse alone. See "One hand, or the mouse alone" below.

## The gameplay actions this source reads (and sweeps for stuck presses).
const OWN_ACTIONS: Array[String] = ["move_forward", "move_back", "move_left", "move_right",
	"look_left", "look_right", "look_up", "look_down", "scoop", "cube", "interact", "drop", "boost", "jump"]

## The Patch that reads this source (found by the "patch" group on the first buffered press; tests
## set it). Without one there is no "use" buffer: the press acts on its own frame only.
var body: Node

var _stick: InputFeel.Stick
var _move_frame: int = -1
var _move_v := Vector2.ZERO
var _was_enabled: bool = true
var _seen_epoch: int = 0
var _scoop_trig := InputFeel.Trigger.new()
var _scoop_on: bool = false       # the scoop's button counts as down for play this frame
var _scoop_at_off: bool = false   # it was down when a screen took the keys
var _skip_until: int = -1          # and on to this tick for a click that is over at once (skip_click)
var _scoop_block: bool = false    # a press that began while the keys were away: not until let go
var _scoop_press_t: float = 0.0
var _back_t: float = 0.0          # how long the click that brought the window back is held
var _press_turned_on: bool = false
var _interact_now: bool = false
var _interact_left: float = 0.0
var _interact_age: int = 0
var _interact_carried: int = 0
var _upd_frame: int = -1          # the physics tick update() last ran in


static func ensure_actions() -> void:
	_ensure("boost", [_k(KEY_SHIFT), _ax(JOY_AXIS_TRIGGER_LEFT, 1.0)])
	_ensure("jump", [_k(KEY_SPACE), _jb(JOY_BUTTON_A)])


static func _ensure(action: String, evs: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.25)
	for e: InputEvent in evs:
		InputMap.action_add_event(action, e)


static func _k(code: Key) -> InputEvent:
	var e := InputEventKey.new()
	e.physical_keycode = code
	return e


static func _ax(axis: JoyAxis, v: float) -> InputEvent:
	var e := InputEventJoypadMotion.new()
	e.axis = axis
	e.axis_value = v
	return e


static func _jb(b: JoyButton) -> InputEvent:
	var e := InputEventJoypadButton.new()
	e.button_index = b
	return e


## [input] A captured mouse's look in screen pixels (on a Retina screen, in points), times `inv` on
## y and `inv_x` on x (look_signs gives both).
## `relative` is measured on the stretched 1280x720 canvas: full screen at 1440p halved the turn
## for the same hand movement and a 150% interface scale cut it by a third. A motion made in code
## with only `relative` set still counts.
static func mouse_look(m: InputEventMouseMotion, inv: float, inv_x: float = 1.0) -> Vector2:
	var d: Vector2 = m.screen_relative
	if d == Vector2.ZERO:
		d = m.relative
	else:
		d /= maxf(DisplayServer.screen_get_scale(), 1.0)
	return Vector2(d.x * inv_x, d.y * inv)


## What a look is multiplied by, across and up and down: Invert look X and Y, and Vertical look speed.
## Every view the player turns by looking takes it (the walk, photo mode, the map's stick, the telescope).
static func look_signs() -> Vector2:
	return Vector2(-1.0 if Settings.invert_x else 1.0, (-1.0 if Settings.invert_y else 1.0) * Settings.look_y_scale)


## The look stick's answer to a push (its dead zone already taken out, 0..1 long): a small push turns
## slowly, a full one at full speed, and it starts from nothing whatever the dead zone is.
static func look_curve(push: Vector2) -> Vector2:
	return push * lerpf(0.45, 1.0, minf(push.length(), 1.0))


func _init() -> void:
	ensure_actions()
	_stick = InputFeel.Stick.new(InputFeel.cfg())
	InputGuard.install()
	InputGuard.watch(self)  # it sees a screen come and go while the tree is paused (no physics ticks)


# --- per physics frame ------------------------------------------------------------------------

func update(delta: float) -> void:
	_upd_frame = Engine.get_physics_frames()
	_sync()
	_take_asked()
	_update_scoop(delta)
	_update_interact(delta)
	_update_sprint(delta)
	_sample_move()
	_update_boost(delta)
	_update_hop(delta)


# --- the double tap ---------------------------------------------------------------------------

## Lucas, 23 Dec: "boost like sprint for minecraft ... double tap w". Two quick presses of the
## forward KEY (whatever is bound to "move_forward" in Controls; not the stick) start the boost,
## and it runs while that key stays down. Letting go ends it, and so does an empty charge (Patch).
## Holding the boost button (Shift / left trigger) works as before.
## A double tap counts when the first press was a tap (down under sprint_first_tap_s) and the
## second came within sprint_tap_s of the first: steps nudged one after the other by the bench are
## slower than that, and a boost begun by accident ends with the key (data/patch.json "input").
var _sprint: bool = false
var _fwd_down: bool = false
var _fwd_since: float = 99.0   # seconds since the last press of the forward key
var _fwd_held: float = 0.0     # how long that press lasted (or has lasted)
var _fwd_tapped: bool = false  # that press was a tap


func _forward_key_down() -> bool:
	for e: InputEvent in InputMap.action_get_events("move_forward"):
		var k := e as InputEventKey
		if k == null:
			continue
		if k.physical_keycode != KEY_NONE and Input.is_physical_key_pressed(k.physical_keycode):
			return true
		if k.keycode != KEY_NONE and Input.is_key_pressed(k.keycode):
			return true
	return false


func _update_sprint(delta: float) -> void:
	var down: bool = enabled and not keys_withheld() and (_forward_key_down() if sprint_key.is_null() else bool(sprint_key.call()))
	_fwd_since += delta
	# On a slow computer a whole tap, or the gap between the two presses, can begin and end between
	# two ticks. The key then reads as it did before; only the press itself is reported. (Not in the
	# tick after a press that was seen: it can be the same one, reported a tick late.)
	if down == _fwd_down and _fwd_since > delta * 1.5 and _fresh() and InputMap.has_action("move_forward") and Input.is_action_just_pressed("move_forward"):
		if down:
			_fwd_let_go()
		else:
			_fwd_pressed()
	if down and not _fwd_down:
		_fwd_pressed()
	elif down:
		_fwd_held += delta
	elif _fwd_down:
		_fwd_let_go()
	if not enabled:
		_sprint = false
		_fwd_tapped = false


func _fwd_pressed() -> void:
	_sprint = _fwd_tapped and _fwd_since <= float(InputFeel.cfg().get("sprint_tap_s", 0.3))
	if _sprint and not Settings.hold_to_boost:
		_set_boost(true)  # the same toggle as the boost button's
	_fwd_since = 0.0
	_fwd_held = 0.0
	_fwd_tapped = false
	_fwd_down = true


func _fwd_let_go() -> void:
	_fwd_tapped = not _sprint and _fwd_held <= float(InputFeel.cfg().get("sprint_first_tap_s", 0.22))
	_sprint = false
	_fwd_down = false


## Tests: stands in for the forward key (a Callable that returns whether it is down).
var sprint_key: Callable = Callable()


## A full screen is still up, or the window is in the background, where a controller goes on
## sending. The old TV and the telescope's eyepiece are not in the world's own list of screens.
func keys_withheld() -> bool:
	return _screens_up() if _held < 0 else _held == 1


## Lumi's physics tick asks about 29 times whether a screen is up. For the length of that tick the
## answer from its start stands.
var _held: int = -1

func hold_screens(on: bool) -> void:
	_held = int(_screens_up()) if on else -1


func _screens_up() -> bool:
	if InputGuard.away:
		return true
	if not is_instance_valid(body) and _find_body() == null:
		return false
	var w: Variant = body.get("world")
	if not is_instance_valid(w):
		return false
	if (w as Object).has_method("any_screen_open") and bool((w as Object).call("any_screen_open")):
		return true
	var eggs: Variant = (w as Object).get("eggs")
	return is_instance_valid(eggs) and (is_instance_valid(eggs.get("_tv")) or is_instance_valid(eggs.get("_peek")))


## A screen or a film took the keys or gave them back, or the window lost focus: what was held in
## memory is dropped. Called each physics tick by update() and each frame by InputGuard (the pause
## menu stops the ticks).
func _sync() -> void:
	var on: bool = enabled  # asks for every screen: once
	if InputGuard.focus_epoch != _seen_epoch:
		_seen_epoch = InputGuard.focus_epoch
		_drop_latched()
	if not on and _was_enabled:
		_scoop_at_off = _scoop_on
		_drop_latched()
		InputGuard.release_orphans(OWN_ACTIONS)
	elif on and not _was_enabled:
		var raw: float = Input.get_action_raw_strength("scoop") if InputMap.has_action("scoop") else 0.0
		if not InputGuard.click_back and (_scoop_trig.on or raw >= InputFeel.num("trigger_press")) and not _scoop_at_off:
			_scoop_block = true  # pressed while the keys were away (the click that closed a screen)
		_drop_latched()
		InputGuard.release_orphans(OWN_ACTIONS)
		swallow()  # the press that closed the last screen does nothing in play
	_was_enabled = on


func _drop_latched() -> void:
	# The double tap's memory too: the pause menu stops the ticks, so its clock stood still and a
	# tap before Esc counted with a press after it (and a boost went on after the menu).
	_sprint = false
	_fwd_tapped = false
	_fwd_since = 99.0
	_scoop_toggled = false
	_press_turned_on = false
	_interact_left = 0.0
	_interact_now = false
	_stick.reset()
	_move_v = Vector2.ZERO
	clear_toggles()


func _update_scoop(delta: float) -> void:
	var raw: float = Input.get_action_raw_strength("scoop") if InputMap.has_action("scoop") else 0.0
	var down: bool = _scoop_trig.feed(raw, InputFeel.num("trigger_press"), InputFeel.num("trigger_release"))
	# The click that brought the window back: a tap does nothing, held on it scoops.
	var back: bool = InputGuard.click_back
	_back_t = _back_t + delta if back and down else 0.0
	if not down:
		var blocked: bool = _scoop_block  # that click only took hold of the pointer, however short it was
		_scoop_block = Engine.get_physics_frames() <= _skip_until
		InputGuard.click_back = false
		# A tap that began and ended between two ticks (a slow computer) still counts as one tick held.
		down = not blocked and not back and not _scoop_on and raw <= 0.0 and enabled and _fresh() and InputMap.has_action("scoop") and Input.is_action_just_pressed("scoop")
	var was: bool = _scoop_on
	_scoop_on = down and enabled and not _scoop_block and (not back or _back_t >= InputFeel.num("scoop_tap_s"))
	if _scoop_on:
		_scoop_press_t += delta
	if _scoop_holds():
		return
	if _scoop_on and not was:
		_scoop_press_t = _back_t
		_press_turned_on = not _scoop_toggled
		_scoop_toggled = not _scoop_toggled
	elif was and not _scoop_on:
		# With the mouse alone every click is a toggle: a slow click is not a hold.
		if _press_turned_on and _scoop_press_t >= InputFeel.num("scoop_tap_s") and not Settings.mouse_only:
			_scoop_toggled = false  # held: it worked as a hold
		_press_turned_on = false


func _update_interact(delta: float) -> void:
	_interact_now = false
	if not enabled:
		_interact_left = 0.0
		return
	if _ask_now.has("interact") or (_fresh() and Input.is_action_just_pressed("interact")):
		_interact_now = true
		_interact_left = 0.0
		# Nothing to use yet: the press is kept a moment for what turns up. Not when the same button
		# also hops (A on a pad): with nothing to use the hop took it.
		if not Input.is_action_just_pressed("jump") and _find_body() != null and not _usable_now():
			_interact_left = InputFeel.num("interact_buffer_s")
			_interact_age = 0
			_interact_carried = _carried_n()
		return
	if _interact_left <= 0.0:
		return
	_interact_left -= delta
	_interact_age += 1
	if _carried_n() != _interact_carried:
		_interact_left = 0.0  # the press did something after all
	elif _usable_now():
		# The tick after the press shows what the press itself met (it acts after Lumi moved that
		# tick): something usable then was the press's own, not a new thing to use.
		_interact_now = _interact_age > 1
		_interact_left = 0.0


func _find_body() -> Node:
	if is_instance_valid(body):
		return body
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null:
		return null
	for n: Node in tree.get_nodes_in_group("patch"):
		if n.get("input") == self:
			body = n
			return n
	return null


func _carried_n() -> int:
	var c: Variant = body.get("carried") if is_instance_valid(body) else null
	return (c as Array).size() if c is Array else 0


## What Patch._handle_interact would act on now: a prompt, a bale in hand, a bale in reach
## or something of the world's (the bench, a shard, the seed tin). Not mid bale press, and not a line
## that is only to read ("~ ").
func _usable_now() -> bool:
	var b: Node = body
	if not is_instance_valid(b):
		return true
	var cubing: Variant = b.get("_cubing")
	if cubing != null and float(cubing) > 0.0:
		return false
	var pr: Variant = b.get("prompt")
	if pr != null and str(pr) != "" and not str(pr).begins_with("~ "):
		return true
	var n: int = _carried_n()
	if n > 0:
		return true
	if b.has_method("nearest_loose_cube") and b.call("nearest_loose_cube") != null \
			and (not b.has_method("carry_cap") or n < int(b.call("carry_cap"))):
		return true
	var w: Variant = b.get("world")
	if not (w is Object) or not (w as Object).has_method("interact_prompt"):
		return false
	var said := str((w as Object).call("interact_prompt", b))
	return said != "" and not said.begins_with("~ ")


func _sample_move() -> void:
	var f: int = Engine.get_physics_frames()
	var dt: float = 1.0 / Engine.physics_ticks_per_second if _move_frame < 0 else float(f - _move_frame) / Engine.physics_ticks_per_second
	_move_frame = f
	var raw: Vector2 = Input.get_vector("move_left", "move_right", "move_forward", "move_back", 0.0)
	if _walk_on:  # added here, never pressed: InputGuard lets go of an action with nothing down
		if raw.y > 0.5:
			_walk_on = false  # the back key stops him
		else:
			raw = (raw + Vector2(0.0, -1.0)).limit_length(1.0)
	_move_v = _stick.feed(raw, dt) if enabled else Vector2.ZERO


# --- what play reads ----------------------------------------------------------------------------

## The last flight frame and the first controllable frame can share one physics tick.
## Read the stick again without advancing the scoop or interact latches.
func sample_touchdown() -> void:
	_sample_move()


func get_world_move(cam_yaw: float) -> Vector3:
	if not enabled:
		return Vector3.ZERO
	if _move_frame != Engine.get_physics_frames():
		_sample_move()
	var w: Vector3 = Basis(Vector3.UP, cam_yaw) * Vector3(_move_v.x, 0.0, _move_v.y)
	return w.limit_length(1.0)


func scoop_held() -> bool:
	if not enabled:
		return false
	if _upd_frame < 0:  # update() never ran: the plain reading
		return Input.is_action_pressed("scoop") if _scoop_holds() else false
	return _scoop_on if _scoop_holds() else _scoop_toggled


func interact_pressed() -> bool:
	if _upd_frame != Engine.get_physics_frames():  # read outside update()'s tick: as before
		return _fresh() and Input.is_action_just_pressed("interact")
	return enabled and _interact_now


func drop_pressed() -> bool:
	return (_ask_now.has("drop") and _fresh()) or super()


func boost_held() -> bool:
	return enabled and (_boost_on or (Settings.hold_to_boost and (Input.is_action_pressed("boost") or _sprint)))


func jump_pressed() -> bool:
	return _ask_now.has("jump") or (_fresh() and Input.is_action_just_pressed("jump"))


## The right button is the mouse's own while it plays alone (mouse_event): it asks for the bale itself,
## or uses something, and its plain press must not bale as well.
func cube_pressed() -> bool:
	if _ask_now.has("cube"):
		return true
	if not super():
		return false
	if not Settings.mouse_only or not mouse_free(MOUSE_BUTTON_RIGHT):
		return true
	return not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and Engine.get_physics_frames() - _right_tick > 2


## [v11jump] The hop button is down (a hold makes the full hop, letting go early a small one).
func jump_held() -> bool:
	return enabled and (Input.is_action_pressed("jump") or _hop_left > 0.0)


# --- One hand, or the mouse alone -----------------------------------------------------------------

## Settings.hold_to_boost off: a press of the boost button (or the double tap) starts the boost, the
## next one ends it, and so do standing still for boost_idle_s and an empty charge.
## Settings.full_hop_on_tap: a tap counts as held for full_hop_s. For that long only: a hop button that
## reads as down also tells Lumi's pocket watch that the player is trying to get away (Patch._move).
## Settings.mouse_only: ui/mouse_bar.gd hands the mouse's events to mouse_event().
## None of this is saved, and clear_toggles() ends all of it: a screen, a film, leaving the window,
## getting on or off the sled, boarding and landing.

## What mouse_event() did with an event: nothing (it goes on to the others), took it, or the action
## bar is wanted.
enum Took { NO, YES, BAR }

## What each button does by default in play. One the player bound to anything else is left alone.
const MOUSE_MEANS: Dictionary = {
	MOUSE_BUTTON_MIDDLE: "", MOUSE_BUTTON_RIGHT: "cube",
	MOUSE_BUTTON_WHEEL_UP: "zoom_in", MOUSE_BUTTON_WHEEL_DOWN: "zoom_out",
}

var _walk_on: bool = false
var _boost_on: bool = false
var _boost_idle: float = 0.0
var _hop_left: float = 0.0
## Presses asked for from outside (the mouse, the bar): each counts as pressed for one whole tick,
## the first one in which play listens again.
var _asked: Array[String] = []
var _ask_now: Array[String] = []
var _right_tick: int = -100   # the tick of the right button's last press
var _wheel_ms: int = -100000  # the wheel's last step
var _swipe: float = 0.0
var _swiped: bool = false     # this swipe has already done its one thing


func clear_toggles() -> void:
	_walk_on = false
	_boost_on = false
	_boost_idle = 0.0
	_hop_left = 0.0
	_asked = []
	_ask_now = []
	if Settings.mouse_only:
		_scoop_toggled = false
		_press_turned_on = false


## The click that only took hold of the pointer: with the mouse alone it would switch the scoop on.
func skip_click() -> void:
	if Settings.mouse_only:
		_scoop_block = true
		_skip_until = Engine.get_physics_frames() + 1  # a short click reads as new one tick later


func _scoop_holds() -> bool:
	return Settings.hold_to_scoop and not Settings.mouse_only


func _set_boost(on: bool) -> void:
	_boost_on = on
	_boost_idle = 0.0


func _update_boost(delta: float) -> void:
	if (not Settings.hold_to_boost or _boost_on) and _fresh() and Input.is_action_just_pressed("boost"):
		_set_boost(not _boost_on)
	if not _boost_on:
		return
	_boost_idle = _boost_idle + delta if _move_v.length_squared() < 0.0025 else 0.0
	var charge: BoostCharge = null
	if _find_body() != null:
		charge = body.get("boost_charge") as BoostCharge
	if not enabled or _boost_idle >= InputFeel.num("boost_idle_s") or (charge != null and charge.dry):
		_set_boost(false)


func _update_hop(delta: float) -> void:
	_hop_left = maxf(0.0, _hop_left - delta)
	var tap: bool = Settings.full_hop_on_tap and _fresh() and Input.is_action_just_pressed("jump")
	if tap and _interact_now and _find_body() != null and _usable_now():
		tap = false  # A on a controller: "use" took the press
	if tap or _ask_now.has("jump"):  # the wheel can't be held: always the full hop
		_hop_left = InputFeel.num("full_hop_s")


func _take_asked() -> void:
	_ask_now = []
	if not _asked.is_empty() and _fresh():
		_ask_now = _asked
		_asked = []


## One press of "interact", "cube", "drop" or "jump" for the next tick, without a key.
func ask(action: String) -> void:
	if enabled and not _asked.has(action):
		_asked.append(action)


## "Use" as E does it: the sled first (it reads the key's event itself), then Lumi.
func ask_use() -> void:
	var sled := _sled()
	if sled == null or not sled.use():
		ask("interact")


## Lumi can be played right now: not under a screen, in a film or aboard the rocket.
func in_play() -> bool:
	if not enabled:
		return false
	var b: Node = _find_body()
	return b == null or (b.process_mode != Node.PROCESS_MODE_DISABLED and b.get("cine_hold") != true)


## Whether the mouse alone may use button `b`: nothing the player chose is on it.
static func mouse_free(b: int) -> bool:
	if not MOUSE_MEANS.has(b):
		return false
	# Use the same play set as Controls, including the four camera directions.
	return Settings.find_conflict(str(MOUSE_MEANS[b]), Settings._mouse(b as MouseButton)) == ""


## The mouse alone: middle click walks and stops, right click uses or bales, the wheel hops (up) or
## opens the bar (down). A trackpad has neither: there two fingers swiped up or down are the wheel, and
## a right click with the left button held opens the bar too (the bar has Walk). The left button is the
## scoop's own (_update_scoop).
func mouse_event(event: InputEvent) -> int:
	if not Settings.mouse_only or not in_play():
		return Took.NO
	if event is InputEventPanGesture:
		return _turn_wheel((event as InputEventPanGesture).delta.y)
	var mb := event as InputEventMouseButton
	if mb == null or not mouse_free(mb.button_index):
		return Took.NO
	if not mb.pressed or InputGuard.click_back:  # the click that brought the window back does nothing
		return Took.YES
	match mb.button_index:
		MOUSE_BUTTON_MIDDLE:
			_walk_on = not _walk_on
		MOUSE_BUTTON_RIGHT:
			_right_tick = Engine.get_physics_frames()
			# A rebound left button can be steering while the right one uses or bales.
			if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and Settings.find_conflict("scoop", Settings._mouse(MOUSE_BUTTON_LEFT)) == "":
				if _scoop_on:
					_scoop_toggled = not _press_turned_on  # the left click was for the bar: undone
				return Took.BAR
			_use_or_bale()
		MOUSE_BUTTON_WHEEL_UP:
			return _turn_wheel(-InputFeel.num("swipe_min"))
		MOUSE_BUTTON_WHEEL_DOWN:
			return _turn_wheel(InputFeel.num("swipe_min"))
	return Took.YES


## One thing per turn of the wheel, however many steps it has (up is negative, as in a pan gesture).
func _turn_wheel(by: float) -> int:
	var now: int = Time.get_ticks_msec()
	if now - _wheel_ms >= roundi(InputFeel.num("wheel_rest_s") * 1000.0):
		_swipe = 0.0
		_swiped = false
	_wheel_ms = now
	_swipe += by
	if _swiped or absf(_swipe) < InputFeel.num("swipe_min"):
		return Took.YES
	_swiped = true
	if _swipe > 0.0:
		return Took.BAR
	ask("jump")
	return Took.YES


## On the sled a right click bales, as it always did there, and gets off only with an empty chest
## (the bar's Use gets off at any time).
func _use_or_bale() -> void:
	var sled := _sled()
	if sled != null and sled.mounted:
		var chest: Variant = body.get("compartment")
		if chest is Object and float((chest as Object).call("reserved_fill")) > 0.0001:
			ask("cube")
		else:
			sled.use()
	elif sled != null and sled.takes_e():
		sled.use()
	else:
		ask("interact" if _find_body() != null and _usable_now() else "cube")


## Lumi's hover-sled: under him while he rides, else parked in the world.
func _sled() -> HoverSled:
	var b: Node = _find_body()
	if b == null:
		return null
	var ridden := b.get_node_or_null("HoverSled") as HoverSled
	if ridden != null:
		return ridden
	var w: Variant = b.get("world")
	if not is_instance_valid(w) or not w is Node:
		return null
	return (w as Node).get_node_or_null("HoverSled") as HoverSled


## What goes on now, for the bar to put back when it closes (it takes the keys as a screen does).
func keep() -> Dictionary:
	return {"walk": _walk_on, "boost": _boost_on, "scoop": _scoop_toggled, "epoch": InputGuard.focus_epoch}


func resume(kept: Dictionary) -> void:
	if not enabled or int(kept.get("epoch", -1)) != InputGuard.focus_epoch:
		return  # the window was left meanwhile, or nothing was kept
	_walk_on = bool(kept.get("walk", false))
	_set_boost(bool(kept.get("boost", false)))
	_scoop_toggled = bool(kept.get("scoop", false))
