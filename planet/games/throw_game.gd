extends "res://planet/games/yard_game.gd"
## What the games with a throw share (toss.gd, cans.gd): so many throws, no clock. Hold the button, look, let
## go; the next piece is in Lumi's hand a moment later. He stays behind the line.
## A game overrides thrown(p) and, for a green arc, would_hit(from, to). It ends when over() says so.

const Thrown := preload("res://planet/games/thrown.gd")
const Arm := preload("res://planet/games/throw_arm.gd")
const YardProps := preload("res://planet/games/yard_props.gd")
const AGAIN_S: float = 0.35      # so long after a throw the next piece is in his hand

var arm: Arm
var left: int = 12
var junk: Array = [["can_rusted", "metal"], ["dirty_football", "rubber"], ["plastic_bottle_gallon", "plastic"], ["rubber_boots", "rubber"], ["oil_tin", "metal"], ["bleach_bottle", "plastic"], ["rubber_duck_toy", "rubber"]]
var _again: float = 0.5
var _held: bool = false
var _wall: StaticBody3D
var _next: int = 0


func begin() -> void:
	left = int(def["throws"])
	arm = Arm.new()
	add_child(arm)
	arm.setup(lumi(), games.so.cam as SphereCam)
	arm.good = would_hit
	_wall = YardProps.fence(9.0)
	add_child(_wall)
	stand(_wall, 0.0, 0.75)
	arm.except.append(_wall.get_rid())
	var mark: Node3D = YardProps.mark(2.3)
	add_child(mark)
	stand(mark, 0.0, 0.45)
	_next = randi() % junk.size()
	to_line()
	games.hud.note(Objectives.glyphs(tr("Hold {drop}, look at the target, then let go.")), 5.0)
	show_points()


func room_m() -> float:
	return 9.0


func show_points() -> void:
	var won: bool = YardGames.won(def["id"])
	games.hud.show_points(points, tr("Throws left: %d") % left, (tr("Master: %d points") if won else tr("To win: %d points")) % int(def["master"] if won else def["pass"]))


func would_hit(_from: Vector3, _to: Vector3) -> bool:
	return false


func thrown(_p: Thrown) -> void:
	pass


## All thrown and everything at rest.
func over() -> bool:
	return true


static func button_down() -> bool:
	return Input.is_action_pressed("drop") or Input.is_action_pressed("scoop")


func tick(delta: float) -> void:
	_again = maxf(0.0, _again - delta)
	var down: bool = button_down() and lumi().input.get("enabled") != false
	if not arm.aiming:
		if down and not _held and _again <= 0.0 and left > 0:
			arm.take(_piece())
		elif down and _again > 0.0:
			down = false  # pressed a moment early: it counts as soon as his hand is free
	elif down:
		arm.aim(delta)
	else:
		var p: Thrown = arm.let_go()
		left -= 1
		_again = AGAIN_S
		show_points()
		thrown(p)
	_held = down
	if left <= 0 and not arm.aiming and _again <= 0.0 and over():
		done = true


func _piece() -> Thrown:
	_next = (_next + 1 + randi() % 2) % junk.size()
	var p := Thrown.new()
	add_child(p)
	p.setup(junk[_next][0], junk[_next][1], 0.0, games.so.globe.terrain.ground)
	return p


func end() -> void:
	super()
	if arm != null and arm.aiming:
		arm.drop()
