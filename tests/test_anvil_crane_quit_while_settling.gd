extends GutTest
## A game left while the casting yard's crane (planet/planets/anvil/cast_crane.gd) lays a ring onto its seat.
## The last centimetres already look finished in the save, but the ring counts only once the crane says so:
## loaded again, it has to set the ring down and say it, once. The control test saves a little earlier.
## The set-up is that of tests/test_anvil_cast_machines.gd.

const Props := preload("res://planet/planets/anvil/cast_props.gd")
const Crane := preload("res://planet/planets/anvil/cast_crane.gd")
const FRAME: float = 1.0 / 60.0


class FakeSeat extends Node:
	var bot_axis := Vector2.ZERO
	var press: bool = false

	func axis() -> Vector2: return bot_axis.limit_length(1.0)
	func held(action: String) -> bool: return press and action == "interact"
	func pressed(action: String) -> bool: return held(action)
	func bot_press(action: String) -> void: press = press or action == "interact"
	func say(_text: String) -> void: pass
	func set_keys(_keys: Array) -> void: pass
	func look_at_part(_part: Node3D, _distance: float = -1.0) -> void: pass
	func turn_view(_a: float) -> void: pass


var _yard: Node3D
var _seat: FakeSeat
var _job: Dictionary
var _ends: int = 0


func before_each() -> void:
	_ends = 0
	_yard = Node3D.new()
	add_child_autofree(_yard)
	_yard.global_transform = Transform3D(Basis(Vector3(1, 2, 0.5).normalized(), 0.7), Vector3(120, 1500, -300))
	_seat = FakeSeat.new()
	add_child_autofree(_seat)
	var mast: Node3D = Props.mast()
	mast.position = Vector3(17, 0, 0)
	_yard.add_child(mast)
	var ring: Node3D = Props.ring("copper", 1)
	_yard.add_child(ring)
	ring.position = Vector3(8, 0.5, 0)
	_job = {"lift": ring, "to": "mast", "seat": "Ring0"}


func _made() -> Node3D:
	var crane: Node3D = Crane.new()
	crane.call("setup", _yard, _seat, Props)
	crane.connect("finished", func() -> void: _ends += 1)
	crane.set_process(false)
	crane.call("begin", _job.duplicate())
	return crane


func _work(crane: Node3D) -> void:
	_seat.press = false
	_seat.bot_axis = Vector2.ZERO
	crane.call("bot", FRAME)
	crane.call("tick", FRAME)


## The crane's own test player winds the ring up to `part`; then the save, and a new crane from it works for a minute.
func _quit_and_continue_at(part: float) -> void:
	var first: Node3D = _made()
	for k: int in 60 * 400:
		if _ends > 0 or float(first.call("progress")) >= part:
			break
		_work(first)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(first.call("to_state")))
	gut.p("saved at %.4f: %s, wound %.3f m" % [first.call("progress"), kept["lift"], kept["wind"]])
	assert_eq(_ends, 0, "the ring is still on its way when the game is saved")
	assert_eq(str(kept["lift"]), "wind", "and the derrick has it")
	first.free()
	var second: Node3D = _made()
	second.call("from_state", kept)
	for k: int in 60 * 60:
		if _ends > 0:
			break
		_work(second)
	for k: int in 120:  # and it says so only once
		_work(second)
	gut.p("after Continue: %s, progress %.4f, finished %d times" % [second.get("lift_state"), second.call("progress"), _ends])


func test_control_a_save_a_little_earlier_goes_on() -> void:
	_quit_and_continue_at(0.985)
	assert_eq(_ends, 1, "after Continue the ring is set and counts")


func test_a_save_in_the_last_centimetres() -> void:
	_quit_and_continue_at(0.9991)
	assert_eq(_ends, 1, "after Continue the ring is set and counts")


## What the save holds once the player has sat down at the crane again after such a load.
func test_a_save_that_is_already_stuck_is_freed() -> void:
	var first: Node3D = _made()
	for k: int in 60 * 400:
		if _ends > 0:
			break
		_work(first)
	var kept: Dictionary = JSON.parse_string(JSON.stringify(first.call("to_state")))
	assert_eq(str(kept["lift"]), "done", "the ring is down")
	first.free()
	_ends = 0
	var second: Node3D = _made()
	second.call("from_state", kept)
	for k: int in 60 * 60:
		if _ends > 0:
			break
		_work(second)
	assert_eq(_ends, 1, "the ring that is down counts")
