class_name KeeperPost
extends Node3D
## [planets] A Keeper standing at a base of a planet the player has left (docs/ROBOTS_LATER_PLANETS.md).
## It is no crew member and walks nowhere: it stands by the pad, looks round the base, and every
## so often turns its dish to the sky and sends the base's take home. Progression places one with
## KeeperPost.place(); the away-work numbers are progression's, this is only the robot you see.

const SEND_EVERY := 11.0  # seconds between sends
const SEND_FOR := 2.6

var visual: RobotVisual
var _t: float = 0.0


## A Keeper under `parent` at `pos` (global), standing on `up` (the planet's normal there) and
## facing `facing` (projected flat). `look` is the tier look (salvage, restored, modern, hover).
static func place(parent: Node3D, pos: Vector3, up: Vector3, facing: Vector3, look: String = "restored") -> KeeperPost:
	var k := KeeperPost.new()
	k.name = "KeeperPost"
	parent.add_child(k)
	var u: Vector3 = up.normalized() if up.length() > 0.001 else Vector3.UP
	var f: Vector3 = (facing - u * facing.dot(u))
	if f.length() < 0.001:
		f = u.cross(Vector3.RIGHT if absf(u.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD)
	f = f.normalized()
	# RobotVisual faces -Z: basis z = -facing.
	var z: Vector3 = -f
	var x: Vector3 = u.cross(z).normalized()
	k.global_transform = Transform3D(Basis(x, u, z), pos)
	k.visual = RobotVisual.new()
	k.add_child(k.visual)
	k.visual.build(PlanetRobots.KEEPER, look)
	k.visual.idle = false
	k._t = randf() * SEND_EVERY
	return k


func _process(delta: float) -> void:
	if visual == null:
		return
	_t += delta
	visual.animate(0.0, fmod(_t, SEND_EVERY) < SEND_FOR, delta)
