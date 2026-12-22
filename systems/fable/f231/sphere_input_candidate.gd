extends SphereInput
## [F231] CANDIDATE, not wired into the game: SphereInput with three more moments that count as
## "the keys were away". The proposed change to planet/sphere/sphere_input.gd is the body below.
##  - the pause menu and a hold on Lumi (cine_hold): a toggled scoop is dropped when either begins
##    and ends (first measured in F096; repeated here so a generated trace comes out clean);
##  - the window is not focused: no walk, scoop or boost is read. A controller keeps sending while
##    the window is away, and one push of the stick after the focus loss walked Lumi unseen;
##  - a controller goes or comes back: the stick filter starts afresh and any action left pressed
##    with nothing bound to it down is let go. A toggled scoop stays (the mouse may have set it).

var _was_away: bool = false
var _unfocused: bool = false
var _epoch_out: int = -1
var _hooked: bool = false


## InputGuard counts focus losses but not returns; the runner (or, wired in, InputGuard.settle on
## focus-in) says when the window is back.
func window_back() -> void:
	_unfocused = false


func _on_pad(_device: int, _connected: bool) -> void:
	_stick.reset()
	_move_v = Vector2.ZERO
	InputGuard.release_orphans(OWN_ACTIONS)


func _sync() -> void:
	if not _hooked:
		_hooked = true
		Input.joy_connection_changed.connect(_on_pad)
	if InputGuard.focus_epoch != _epoch_out:
		if _epoch_out >= 0:
			_unfocused = true
		_epoch_out = InputGuard.focus_epoch
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var away: bool = (tree != null and tree.paused) or (is_instance_valid(body) and body.get("cine_hold") == true)
	if away != _was_away:
		_was_away = away
		_drop_latched()
	super()


func get_world_move(cam_yaw: float) -> Vector3:
	return Vector3.ZERO if _unfocused else super(cam_yaw)


func scoop_held() -> bool:
	return false if _unfocused else super()


func boost_held() -> bool:
	return false if _unfocused else super()


func jump_held() -> bool:
	return false if _unfocused else super()


func _update_scoop(delta: float) -> void:
	if _unfocused:
		_scoop_block = _scoop_trig.feed(Input.get_action_raw_strength("scoop") if InputMap.has_action("scoop") else 0.0,
			InputFeel.num("trigger_press"), InputFeel.num("trigger_release"))
		_scoop_on = false
		return
	super(delta)
