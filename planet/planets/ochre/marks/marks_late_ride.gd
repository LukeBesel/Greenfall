extends Node3D
## Lumi sits on something that moves (the swing, the wheel's seats, the balloon, a place to sit). Interact or a hop gets
## him off, and so does anything bigger: a film, a flight, the thing taken away. While he sits he is out of play
## (no keys, no scoop) and is carried by `seat`; the camera follows him and the player can look round.
##   Ride.start(mark, func(delta: float) -> Transform3D: .., func() -> Transform3D: ..)
## `seat`: called every frame, moves the thing and gives the place of his feet, his front on -Z.
## `foot`: where he is set down. A save in between puts him where he got on.

signal over

const Self := preload("res://planet/planets/ochre/marks/marks_late_ride.gd")
const HOP_S: float = 0.7

var world: Node
var lumi: Patch
var seat: Callable
var foot: Callable

var leaving: bool = false       # he asked to get off
var wait_low: Callable          # says when it is low enough to get off (none: at once)

var _t: float = 0.0
var _off: bool = false
var _from := Transform3D.IDENTITY
var _home := Transform3D.IDENTITY
var _was: Dictionary = {}


static func start(mark: CleanMark, p_seat: Callable, p_foot: Callable = Callable()) -> Self:
	var p: Patch = mark.world.get("patch") as Patch
	if p == null or p.sphere_motor == null or not p.can_process() or p.cine_hold or p._cubing > 0.0 or not p.carried.is_empty():
		return null
	var sled: HoverSled = p.get_node_or_null("HoverSled") as HoverSled
	if sled != null and sled.mounted:
		return null
	var r := Self.new()
	r.world = mark.world
	r.lumi = p
	r.seat = p_seat
	r.foot = p_foot
	mark.add_child(r)
	r._board()
	return r


func _board() -> void:
	add_to_group(&"persist")  # after the world has written the save, his place in it is put right
	_home = lumi.global_transform
	_from = _home
	_was = {"mode": lumi.process_mode, "model": lumi.model.process_mode}
	if lumi.input is SphereInput:
		(lumi.input as SphereInput).clear_toggles()
	lumi.sphere_motor.hv = Vector3.ZERO
	lumi.sphere_motor.vv = 0.0
	lumi.sphere_motor.clear_jump()
	lumi.velocity = Vector3.ZERO
	lumi.model.set_scooping(false)
	lumi.model.beam_at(null)
	Audio.loop("beam_hum", 0.0)
	# (No cine_hold: he and Juno may talk up there, and a stopped Lumi takes no keys anyway.)
	lumi.process_mode = Node.PROCESS_MODE_DISABLED
	lumi.model.process_mode = Node.PROCESS_MODE_PAUSABLE  # he still blinks
	Audio.play_at("whoosh", _home.origin, 1.3, -16.0)


## During launch the flight owns Lumi and saves his departure pad.
func _in_flight() -> bool:
	if not is_instance_valid(world) or not world.is_inside_tree():
		return false
	var sites: OrbitSites = OrbitSites.of(world)
	return world.get("launching") == true or (sites != null and sites.hop != null and sites.hop.flying)


func cancel() -> void:
	var restore := is_instance_valid(lumi) and lumi.process_mode == Node.PROCESS_MODE_DISABLED and not _in_flight()
	_release(_home, restore)


func _can_leave() -> bool:
	return _t > HOP_S and not leaving and not _was.is_empty() and not StoryScene.taken(world)


## SphereInput normally maps free mouse buttons to actions. It suspends that
## mapping when he boards, so the ride must honor the same binding here.
func _unhandled_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or not Settings.mouse_only or InputGuard.click_back:
		return
	if mb.button_index not in [MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_WHEEL_UP]:
		return
	if _can_leave() and SphereInput.mouse_free(mb.button_index):
		leaving = true
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _was.is_empty():
		return
	if not is_instance_valid(lumi) or lumi.process_mode != Node.PROCESS_MODE_DISABLED or _in_flight() or StoryScene.busy(world):
		cancel()
		return
	_t += delta
	var at: Transform3D = seat.call(delta)
	if (Input.is_action_just_pressed("interact") or Input.is_action_just_pressed("jump")) and _can_leave():
		leaving = true
	if leaving and not _off and (not wait_low.is_valid() or bool(wait_low.call())):
		_off = true
		_t = 0.0
		_from = lumi.global_transform
	var to: Transform3D = _down() if _off else at
	var k: float = smoothstep(0.0, 1.0, minf(_t / HOP_S, 1.0))
	var xf: Transform3D = _from.interpolate_with(to, k)
	xf.origin += xf.origin.normalized() * sin(k * PI) * 0.7
	lumi.global_transform = xf
	lumi.prompt = "" if leaving else tr("%s   hop off") % Settings.glyph("interact")
	if _off and _t >= HOP_S:
		_release(to, true)


func _down() -> Transform3D:
	return foot.call() if foot.is_valid() else _home


func _release(to: Transform3D, place: bool) -> void:
	if _was.is_empty():
		return
	if is_instance_valid(lumi):
		if place:
			lumi.process_mode = _was["mode"]
		if is_instance_valid(lumi.model) and lumi.model.process_mode == Node.PROCESS_MODE_PAUSABLE:
			lumi.model.process_mode = _was["model"]
		lumi.prompt = ""
		if place and lumi.is_inside_tree():
			lumi.place_on_sphere(to.origin, -to.basis.z)
	_was = {}
	over.emit()
	if not is_queued_for_deletion():
		queue_free()


func _exit_tree() -> void:
	cancel()


func persist_save() -> void:
	if _in_flight():
		return
	var orb: Variant = world.get("orbit") if is_instance_valid(world) else null
	var globe: Variant = (orb as Object).get("globe") if orb is Object and is_instance_valid(orb) else null
	var at: Variant = GameState.orbit.get("lumi")
	if _was.is_empty() or not globe is Object or not (globe as Object).has_method("to_dirh") or not at is Dictionary:
		return
	(at as Dictionary)["at"] = (globe as Object).call("to_dirh", _home.origin)
	var f: Vector3 = -_home.basis.z
	(at as Dictionary)["fwd"] = [f.x, f.y, f.z]
