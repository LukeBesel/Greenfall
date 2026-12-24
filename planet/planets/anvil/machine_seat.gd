extends Node3D
## Lumi at the controls of one of Anvil's machines: the cab of Engine Nine (engine_nine.gd), the crane,
## the furnace and the ladle of the casting yard (home_light.gd). He sits still on the machine, the
## game's own camera follows it, and the walking keys, E and the drop key belong to the machine.
##   seat.sit(machine, opts)   opts: "at" Node3D he sits on (its frame is his), "look" Node3D the
##                             camera follows (default: at), "distance" m, "pitch" rad, "fwd" Vector3
##                             the view starts along, "keys" [[action, words]..] for the strip
##   seat.axis()               the walking keys or the left stick: x right, y ahead (-1..1)
##   seat.pressed(action)      a press of this frame: "interact", "drop" (Q / B), "cube", "scoop"
##   seat.held(action)
##   seat.say(text)            the line where the game's prompts stand, "E   words" or "~ words"
##   seat.stand(at, fwd)       he steps off, there
## Nothing is read while a screen or a film is up, over the robots' map, or from the press that closed
## one. Ask for pressed() in _process: a frame can hold several physics ticks, or none. When the rocket
## takes off with him in the seat he is out of it (`left`). The test player plays through the same
## calls: bot_axis, bot_press() (tools/autoplay.gd, tools/anvil_chapters_preview.gd).

const STRIP_UP_PX: float = 154.0  # over the hotbar, under the prompt
const ACTIONS: Array[String] = ["interact", "drop", "cube", "scoop"]

signal left

var world: Node
var lumi: Patch
var machine: Node3D
var bot: bool = false                # the test player has the controls
var bot_axis := Vector2.ZERO
var _bot_press: Dictionary = {}
var _at: Node3D
var _look: Node3D
var _cam: Vector3                    # distance, maximum distance, pitch before he sat down
var _strip: CanvasLayer
var _row: HBoxContainer
var _keys: Array = []
var _seated: bool = false            # not `machine != null`: that is false as well once it is freed
var _fresh: int = 0                  # presses count from this frame on: not the one that sat him down
var _heard: int = -1                 # the last frame the machine had the keys (a pause stops the count)
var _stale: Dictionary = {}          # keys down when it got them: held() waits until they are let go


func _init() -> void:
	name = "MachineSeat"
	process_priority = -5            # before the machines read it
	process_physics_priority = 5     # after they have moved


func _ready() -> void:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null and sites.hop != null:
		sites.hop.boarded.connect(_on_boarded)


## The rocket can be sent off from the map. It takes Lumi and the camera with it.
func _on_boarded() -> void:
	if taken():
		stand(lumi.global_position, lumi.forward())


func taken() -> bool:
	return _seated


func sit(on: Node3D, opts: Dictionary) -> void:
	if taken():
		return
	lumi = world.get("patch") as Patch
	var sled: Node = lumi.get_node_or_null("HoverSled")
	if sled is HoverSled and (sled as HoverSled).mounted:
		(sled as HoverSled).dismount()
	_seated = true
	machine = on
	_at = opts.get("at", on)
	_look = opts.get("look", _at)
	lumi.set_meta("aboard", true)  # the parked sled leaves E alone (player/vehicle.gd)
	lumi.cine_hold = true
	lumi.process_mode = Node.PROCESS_MODE_DISABLED
	for part: Node in [lumi.model, lumi.pickup_fx]:
		part.process_mode = Node.PROCESS_MODE_PAUSABLE  # he goes on breathing, a last piece comes in
	_settle()
	var cam: SphereCam = _sphere_cam()
	cam.lens_view = false
	_cam = Vector3(cam.distance, cam.max_distance, cam.pitch)
	cam.target = _look
	cam.max_distance = maxf(float(opts.get("distance", 14.0)) * 1.8, cam.max_distance)
	cam.distance = float(opts.get("distance", 14.0))
	cam.pitch = float(opts.get("pitch", -0.36))
	_place()
	cam.reset_frame(opts.get("fwd", -_at.global_basis.z))
	set_keys(opts.get("keys", []))
	_regain()


## His own tick is off now: what it left in the middle (a run's lean, a hop, a bale press) ends here.
func _settle() -> void:
	lumi.prompt = ""
	lumi.prompt_bill.clear()
	lumi.sphere_motor.vv = 0.0
	lumi.sphere_motor.boost_t = 0.0
	lumi.sphere_motor.hopping = false
	lumi.model.air = false
	lumi.model.sleeping = false
	lumi.model.look_toward(null)
	lumi.model.press(0.0)
	lumi.model.open_hatch(0.0)


func stand(at: Vector3, fwd: Vector3) -> void:
	if not taken():
		return
	_seated = false
	machine = null
	lumi.remove_meta("aboard")
	lumi.cine_hold = false
	for part: Node in [lumi.model, lumi.pickup_fx]:
		part.process_mode = Node.PROCESS_MODE_INHERIT
	lumi.process_mode = Node.PROCESS_MODE_INHERIT
	lumi.prompt = ""
	lumi.place_on_sphere(at, fwd)
	var cam: SphereCam = _sphere_cam()
	cam.target = lumi
	cam.distance = _cam.x
	cam.max_distance = _cam.y
	cam.pitch = _cam.z
	cam.reset_frame(fwd)
	if lumi.input is PlayerInput:
		(lumi.input as PlayerInput).swallow()
	set_keys([])
	bot_axis = Vector2.ZERO
	_bot_press.clear()
	left.emit()


## The view may follow another part of the machine (the hook, then the furnace).
func look_at_part(part: Node3D, distance: float = -1.0) -> void:
	_look = part
	var cam: SphereCam = _sphere_cam()
	cam.target = part
	if distance > 0.0:
		cam.distance = distance


## Turns the view with a machine that turns (radians about up, + = left).
func turn_view(a: float) -> void:
	_sphere_cam().add_yaw(a)


func say(text: String) -> void:
	if taken():
		lumi.prompt = text


func axis() -> Vector2:
	if not _listens():
		return Vector2.ZERO
	if bot:
		return bot_axis.limit_length(1.0)
	var v: Vector2 = Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	return v if v.length() > 0.12 else Vector2.ZERO


func pressed(action: String) -> bool:
	if not _listens() or not _settled() or Engine.get_process_frames() < _fresh:
		return false
	return int(_bot_press.get(action, -1)) == 0 if bot else Input.is_action_just_pressed(action)


func held(action: String) -> bool:
	if not _listens() or not _settled():
		return false
	return _bot_press.has(action) if bot else Input.is_action_pressed(action) and not _stale.has(action)


## The test player's press: counts as pressed for one frame.
func bot_press(action: String) -> void:
	_bot_press[action] = 1


## The world's list of screens leaves out the robots' map and the films: those take Lumi's own keys.
func _listens() -> bool:
	if not taken() or get_tree().paused or (world.has_method("any_screen_open") and bool(world.call("any_screen_open"))):
		return false
	return _sphere_cam().view == "follow" and lumi.input.get("enabled") != false


func _settled() -> bool:
	return Engine.get_process_frames() - _heard <= 1


## The keys come (back) to the machine: B closes the map and also leaves the seat, so that press is not one.
func _regain() -> void:
	_heard = Engine.get_process_frames()
	_fresh = _heard + 2
	_stale.clear()
	for action: String in ACTIONS:
		if Input.is_action_pressed(action):
			_stale[action] = true


func _sphere_cam() -> SphereCam:
	return (world.get("orbit") as SliceOrbit).cam as SphereCam


func _process(delta: float) -> void:
	if not taken():
		return
	if not is_instance_valid(machine) or not is_instance_valid(_at):
		stand(lumi.global_position, lumi.forward())
		return
	if not is_instance_valid(_look):
		look_at_part(_at)
	var cam: SphereCam = _sphere_cam()
	if cam.lens_view:
		cam.lens_view = false  # his eyes see the inside of the cab
	lumi.cine_hold = true  # a film that ends lets go of it
	lumi.model.set_motion(0.0, 0.0, Vector2.ZERO, delta)
	_place.call_deferred()  # after a machine that moves in _process, before the picture
	for action: String in _bot_press.keys():
		_bot_press[action] = int(_bot_press[action]) - 1
		if int(_bot_press[action]) < 0:
			_bot_press.erase(action)
	var on: bool = _listens()
	if on and not _settled():
		_regain()
	elif on:
		_heard = Engine.get_process_frames()
		for action: String in _stale.keys():
			if not Input.is_action_pressed(action):
				_stale.erase(action)
	if _strip != null:
		_strip.visible = on and world.get("hud") != null and (world.get("hud") as CanvasLayer).visible


func _physics_process(delta: float) -> void:
	if not taken():
		return
	_place()
	lumi.thermal.tick(delta, world, lumi.global_position, -1, false, false)  # a hot casing cools: its gauge stood still
	if lumi.input != null and not lumi.input is PlayerInput:
		lumi.input.update(delta)  # the test player thinks in Lumi's own tick, and that one is off


func _place() -> void:
	if not taken() or not is_instance_valid(_at):
		return
	lumi.global_transform = Transform3D(_at.global_basis.orthonormalized(), _at.global_position)
	lumi.velocity = Vector3.ZERO
	lumi.sphere_motor.hv = Vector3.ZERO
	lumi.sphere_motor.fwd = -_at.global_basis.z.normalized()


# --- The keys, in a strip over the hotbar -----------------------------------------------------------

func set_keys(keys: Array) -> void:
	if str(keys) == str(_keys):
		return
	_keys = keys
	if keys.is_empty():
		if _strip != null:
			_strip.queue_free()
		_strip = null
		return
	if _strip == null:
		_build_strip()
	for old: Node in _row.get_children():
		_row.remove_child(old)
		old.queue_free()
	for k: Array in keys:
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override("separation", 7)
		pair.add_child(PromptGlyph.new(str(k[0]), 15))
		var words: Label = UITheme.label(str(k[1]), 15, Color(0.93, 0.93, 0.9))
		words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pair.add_child(words)
		_row.add_child(pair)


func _build_strip() -> void:
	_strip = CanvasLayer.new()
	_strip.layer = 5
	add_child(_strip)
	var pill := PanelContainer.new()
	pill.theme = UITheme.get_theme()
	pill.add_theme_stylebox_override("panel", UITheme.box(Color(0.03, 0.04, 0.055, 0.66), Color(1, 1, 1, 0.07), 1, 12, 9))
	pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pill.grow_horizontal = Control.GROW_DIRECTION_BOTH
	pill.grow_vertical = Control.GROW_DIRECTION_BEGIN
	pill.offset_bottom = -STRIP_UP_PX
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_strip.add_child(pill)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 20)
	pill.add_child(_row)


func _exit_tree() -> void:
	if taken() and is_instance_valid(lumi):  # the world is left with him at the controls
		lumi.process_mode = Node.PROCESS_MODE_INHERIT
