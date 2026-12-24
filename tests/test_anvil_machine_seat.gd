extends GutTest
## Lumi at the controls of one of Anvil's machines (planet/planets/anvil/machine_seat.gd), in a small
## empty world: what he hands over when he sits down, what the machine hears, and what he gets back.

const Seat := preload("res://planet/planets/anvil/machine_seat.gd")
const R := 500.0


class World extends Node3D:
	var patch: Patch
	var orbit: SliceOrbit
	var hud: CanvasLayer
	var screen := false
	func any_screen_open() -> bool:
		return screen


## A test player as Lumi's input: it counts its own ticks.
class Player extends InputSource:
	var ticks := 0
	func update(_delta: float) -> void:
		ticks += 1


## A machine's own _process, after the seat's: how often it hears a press.
class Ear extends Node:
	var seat: Seat
	var action := ""
	var heard := 0
	func _process(_delta: float) -> void:
		heard += int(seat.pressed(action))


var _world: World
var _seat: Seat
var _cam: SphereCam
var _lumi: Patch
var _engine: Node3D


func before_each() -> void:
	_world = World.new()
	add_child_autofree(_world)
	_world.hud = CanvasLayer.new()
	_world.add_child(_world.hud)
	_world.orbit = autofree(SliceOrbit.new())
	var ball := SphereSurface.new(R)
	_cam = SphereCam.new()
	_cam.surface = ball
	_world.add_child(_cam)
	_world.orbit.cam = _cam
	_lumi = Patch.new()
	_lumi.input = PlayerInput.new()
	_lumi.enable_sphere(ball, _cam)
	_world.add_child(_lumi)
	_world.patch = _lumi
	_lumi.place_on_sphere(Vector3(0, R, 0), Vector3.FORWARD)
	_cam.target = _lumi
	_engine = Node3D.new()
	_world.add_child(_engine)
	_put_engine(0.1)
	_seat = Seat.new()
	_seat.world = _world
	_world.add_child(_seat)


func after_each() -> void:
	get_tree().paused = false
	for action: String in Seat.ACTIONS + ["move_forward"]:
		Input.action_release(action)


## The engine on the ground, `a` radians round the planet.
func _put_engine(a: float) -> void:
	var up := Vector3.UP.rotated(Vector3.RIGHT, -a)
	_engine.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, Vector3.FORWARD), up * (R + 1.0))


func _sit(opts: Dictionary = {}) -> void:
	_seat.sit(_engine, opts)
	await wait_process_frames(4)


func test_he_sits_and_gets_everything_back() -> void:
	var had := Vector3(_cam.distance, _cam.max_distance, _cam.pitch)
	_lumi.prompt = "E   Sit down"
	_lumi.model.air = true
	_lumi.sphere_motor.vv = 3.0
	await _sit({"distance": 20.0, "pitch": -0.5, "keys": [["interact", "Let go"]]})
	assert_true(_seat.taken())
	assert_false(_lumi.can_process(), "his own tick is off")
	assert_true(_lumi.has_meta("aboard"), "the parked sled leaves E alone")
	assert_eq(_lumi.prompt, "", "the prompt he sat down with is gone")
	assert_false(_lumi.model.air)
	assert_eq(_lumi.sphere_motor.vv, 0.0)
	assert_eq(_cam.target, _engine)
	assert_almost_eq(_cam.distance, 20.0, 0.001)
	watch_signals(_seat)
	_seat.stand(Vector3(0, R, 0), Vector3.FORWARD)
	assert_signal_emitted(_seat, "left")
	assert_false(_seat.taken())
	assert_true(_lumi.can_process())
	assert_false(_lumi.has_meta("aboard") or _lumi.cine_hold)
	assert_eq(_lumi.model.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(_lumi.pickup_fx.process_mode, Node.PROCESS_MODE_INHERIT)
	assert_eq(_cam.target, _lumi)
	assert_eq(Vector3(_cam.distance, _cam.max_distance, _cam.pitch), had)
	assert_almost_eq(_lumi.global_position.length(), R, 0.5)


func test_he_goes_with_the_machine_round_the_planet() -> void:
	await _sit()
	for k: int in 12:
		_put_engine(0.1 + 0.25 * k)
		await wait_physics_frames(1)
		await wait_process_frames(1)
		assert_almost_eq(_lumi.global_position.distance_to(_engine.global_position), 0.0, 0.001)
	assert_gt(_lumi.global_basis.y.dot(_lumi.up()), 0.999, "upright on the far side too")


func test_the_machine_hears_a_press_once_and_not_the_one_that_sat_him_down() -> void:
	Input.action_press("interact")
	await _sit()
	assert_false(_seat.pressed("interact"))
	assert_false(_seat.held("interact"), "still down from sitting down")
	Input.action_release("interact")
	await wait_process_frames(2)
	assert_eq(await _presses("interact"), 1)
	Input.action_press("move_forward")
	assert_almost_eq(_seat.axis().y, 1.0, 0.01)


func _ear(action: String) -> Ear:
	var ear := Ear.new()
	ear.seat = _seat
	ear.action = action
	_world.add_child(ear)
	return ear


## How often the machine hears one press of `action`, held for a few frames.
func _presses(action: String) -> int:
	var ear := _ear(action)
	Input.action_press(action)
	await wait_process_frames(3)
	Input.action_release(action)
	await wait_process_frames(2)
	ear.queue_free()
	return ear.heard


func test_a_screen_takes_the_keys_and_the_press_that_closes_it() -> void:
	await _sit({"keys": [["drop", "Get out"]]})
	Input.action_press("move_forward")
	_world.screen = true
	await wait_process_frames(3)
	assert_eq(_seat.axis(), Vector2.ZERO)
	assert_false(_seat._strip.visible)
	var ear := _ear("drop")
	Input.action_press("drop")
	_world.screen = false
	for k: int in 4:
		assert_false(_seat.held("drop"))
		await wait_process_frames(1)
	assert_eq(ear.heard, 0, "B closed the map, he stays in the seat")
	Input.action_release("drop")
	await wait_process_frames(2)
	assert_eq(await _presses("drop"), 1, "the next one counts")
	assert_true(_seat._strip.visible)
	assert_almost_eq(_seat.axis().y, 1.0, 0.01, "a key still held drives on")


func test_a_pause_a_film_and_the_robots_map_hold_the_machine() -> void:
	await _sit()
	Input.action_press("move_forward")
	get_tree().paused = true
	assert_eq(_seat.axis(), Vector2.ZERO)
	assert_false(_lumi.model.can_process(), "he stands still in the pause as well")
	get_tree().paused = false
	(_lumi.input as PlayerInput).enabled = false
	assert_eq(_seat.axis(), Vector2.ZERO)
	(_lumi.input as PlayerInput).enabled = true
	_cam.view = "command"
	assert_eq(_seat.axis(), Vector2.ZERO)
	_cam.view = "follow"
	assert_almost_eq(_seat.axis().y, 1.0, 0.01)
	_cam.lens_view = true
	await wait_process_frames(2)
	assert_false(_cam.lens_view, "no lens view from inside the cab")


func test_the_test_player_plays_through_the_same_calls() -> void:
	var player := Player.new()
	_lumi.input = player
	await _sit()
	player.ticks = 0
	await wait_physics_frames(5)
	assert_gt(player.ticks, 2, "it goes on thinking while his own tick is off")
	_seat.bot = true
	_seat.bot_axis = Vector2(0, 3)
	assert_eq(_seat.axis(), Vector2(0, 1))
	var ear := _ear("interact")
	_seat.bot_press("interact")
	await wait_process_frames(5)
	assert_eq(ear.heard, 1)


func test_what_he_sits_on_goes_away() -> void:
	var hook := Node3D.new()
	_engine.add_child(hook)
	await _sit()
	_seat.look_at_part(hook)
	hook.free()
	await wait_process_frames(2)
	assert_eq(_cam.target, _engine, "the view goes back to the seat")
	_engine.free()
	await wait_process_frames(2)
	assert_false(_seat.taken())
	assert_true(_lumi.can_process(), "he stands free")
	assert_eq(_cam.target, _lumi)


func test_the_rocket_takes_him_out_of_the_seat() -> void:
	await _sit({"distance": 30.0})
	var had := _seat._cam.x
	_seat._on_boarded()
	assert_false(_seat.taken())
	assert_almost_eq(_cam.distance, had, 0.001, "the flight keeps his own camera, not the machine's")
