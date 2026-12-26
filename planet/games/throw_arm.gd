extends Node3D
## Lumi's throwing arm, the same in the games and everywhere else: hold the button, look where it should
## go, let go. Looking further up throws higher and farther. Lumi turns to where he aims, and his own
## speed goes into the throw.

const Thrown := preload("res://planet/games/thrown.gd")
const Arc := preload("res://planet/games/aim_arc.gd")
const SPEED: float = 21.0        # m/s: about 23 m from standing
const RUN_SHARE: float = 0.6     # of his own speed goes with it
const UP_AT_TOP: float = 0.79    # radians, with the view as high as it goes (SphereCam: pitch -0.06)
const TOP_PITCH: float = -0.06
const PER_PITCH: float = 1.62    # so much steeper for each radian the view goes up
const TURN: float = 14.0

var lumi: Patch
var cam: SphereCam
var arc: Arc
var aiming: bool = false
var power: float = 1.0
var mask: int = PhysLayers.SOLID
var except: Array[RID] = []
var good: Callable               # (from, to) -> bool: would it be caught there (the arc turns green)
var piece: Thrown                # in his hand while he aims


func setup(p_lumi: Patch, p_cam: SphereCam) -> void:
	lumi = p_lumi
	cam = p_cam
	except = [lumi.get_rid()]
	arc = Arc.new()
	add_child(arc)


static func rise(pitch: float) -> float:
	return clampf(UP_AT_TOP + (pitch - TOP_PITCH) * PER_PITCH, 0.04, 0.95)


func dir() -> Vector3:
	return (-cam.view_frame().z).slide(lumi.up()).normalized()


func hand() -> Vector3:
	return lumi.global_position + lumi.up() * 1.15 + lumi.global_basis.x * 0.32


func speed() -> Vector3:
	var e: float = rise(cam.pitch)
	return (dir() * cos(e) + lumi.up() * sin(e)) * SPEED * power + lumi.sphere_motor.hv * RUN_SHARE


## Starts to aim with this piece in his hand.
func take(p_piece: Thrown) -> void:
	aiming = true
	piece = p_piece
	lumi.hands_busy = true
	lumi.model.throw_ready(true)


func aim(delta: float) -> void:
	if not aiming:
		return
	lumi._idle_time = 0.0
	var to: float = lumi.forward().signed_angle_to(dir(), lumi.up())
	lumi.sphere_motor.face(lumi, lumi.forward().rotated(lumi.up(), to * (1.0 - exp(-TURN * delta))))
	if is_instance_valid(piece):
		piece.global_transform = Transform3D(lumi.global_basis.orthonormalized(), lumi.model.hand_point() + lumi.up() * 0.1)
	arc.lay(hand(), speed(), mask, except, good, delta)


## Lets go of the button: the piece flies.
func let_go() -> Thrown:
	var p: Thrown = piece
	var v: Vector3 = speed()
	drop()
	if is_instance_valid(p):
		p.mask = mask
		p.except = except
		p.throw_from(hand(), v, lumi.global_position)
	lumi.model.throw_now()
	Audio.play("whoosh", randf_range(1.15, 1.3), -9.0)
	lumi.rumble(0.1, 0.18, 0.08)
	return p


## Stops aiming without a throw; the piece is the caller's again.
func drop() -> void:
	aiming = false
	piece = null
	arc.clear()
	if is_instance_valid(lumi):
		lumi.hands_busy = false
		lumi.model.throw_ready(false)
