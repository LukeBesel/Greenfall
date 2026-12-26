extends Node3D
## The mail boat (mail_run.gd). Lumi stands at its wheel and steers it with the walking keys, as on
## the hover-sled (player/vehicle.gd): his own motor, retuned. It keeps to open water, and its bow
## pushes the trash out of the sea: every hex it comes to is cleaned like one a robot cleaned.

const Props := preload("res://planet/planets/tidewell/mail_props.gd")
const STERN_M: float = 1.75     # Lumi stands this far behind the boat's middle
const PROBE_M: float = 5.5      # the bow, ahead of Lumi

var world: Node
var lumi: Patch
var cfg: Dictionary = {}
var lane: RefCounted            # mail_lane.gd: what is open water
var aboard: bool = false
var running: bool = false: set = _set_running
var plants: bool = false: set = _set_plants   # young mangroves aboard in place of the sacks (grove_run.gd)
var nets: int = -1: set = _set_nets   # the mail is out: no sacks, so many cut nets on deck instead (song_run.gd)
var flags: int = 0: set = _set_flags   # strings of flags on the mast (the last leg of the mail)
var _saved: Dictionary = {}
var _model: Node3D
var _good := Vector3.ZERO
var _speed: float = 0.0
var _push: float = 0.0          # seconds the bow still counts as in trash
var _next: float = 0.0
var _may_t: float = 0.0
var _may: bool = true
var _t: float = 0.0
var _bank: float = 0.0
var _was := Vector3.ZERO


func _init() -> void:
	name = "MailBoat"


func _set_running(on: bool) -> void:
	if _model != null and on == running:
		return
	running = on
	if _model != null:
		_model.queue_free()
	_model = Props.boat(on, plants, nets, flags)
	add_child(_model)
	_model.rotation.y = PI


func _set_plants(on: bool) -> void:
	if on == plants:
		return
	plants = on
	_build_again()


func _set_nets(n: int) -> void:
	if n == nets:
		return
	nets = n
	_build_again()


func _set_flags(n: int) -> void:
	if n == flags:
		return
	flags = n
	_build_again()


func _build_again() -> void:
	if _model != null:
		_model.queue_free()
		_model = null
		_set_running(running)


## Puts the boat on the sea at a direction, looking along `fwd`.
func moor(dir: Vector3, fwd: Vector3) -> void:
	if aboard:
		return
	var up: Vector3 = dir.normalized()
	var on: Vector3 = fwd.slide(up)
	if on.length_squared() < 1e-8:
		on = SphereGrid.frame(up).z
	global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, on.normalized()), up * sea_r(up))


func sea_r(dir: Vector3) -> float:
	var globe: Node = world.get("orbit").get("globe")
	return (globe.get("terrain") as SphereTerrain).ground(dir).length() - SphereWater.BELOW_LAND


## The boat's own place, aboard or moored.
func spot() -> Vector3:
	return lumi.global_position if aboard else global_position


func board() -> void:
	if aboard or lumi == null or lumi.sphere_motor == null:
		return
	var m: SphereMotor = lumi.sphere_motor
	_saved = {"speed_mult": m.speed_mult, "boost_mult": m.boost_mult, "accel": m.accel, "decel": m.decel, "turn_rate": m.turn_rate, "ride_height": m.ride_height}
	var up: Vector3 = global_position.normalized()
	var look: Vector3 = -global_basis.z
	lumi.global_position = global_position - look * STERN_M + up * 1.4
	m.fwd = look.slide(up).normalized()
	m.hv = Vector3.ZERO
	m.boost_mult = float(cfg.get("boost", 1.35))
	m.accel = float(cfg.get("accel", 5.0))
	m.decel = float(cfg.get("decel", 4.0))
	m.turn_rate = float(cfg.get("turn", 2.6))
	m.ride_height = float(_saved["ride_height"]) + float(cfg.get("deck_m", 0.7))
	get_parent().remove_child(self)
	lumi.add_child(self)
	transform = Transform3D.IDENTITY
	lumi.set_meta("aboard", true)  # the parked sled leaves E alone (player/vehicle.gd)
	_good = lumi.global_position
	_speed = float(cfg.get("clean_ms", 13.0))
	_was = Vector3.ZERO
	aboard = true
	Audio.play("tw_mail_board")


## With Lumi at the wheel: both to another place on the sea, looking along `fwd`, the view behind them.
func carry(to: Vector3, fwd: Vector3) -> void:
	if not aboard:
		return
	var up: Vector3 = to.normalized()
	var look: Vector3 = fwd.slide(up).normalized()
	lumi.place_on_sphere(to - look * STERN_M, look)
	_good = lumi.global_position
	_was = Vector3.ZERO
	_push = 0.0
	var cam: SphereCam = world.get("orbit").get("cam") as SphereCam
	if cam != null:
		cam.reset_frame(look)


## Lumi steps off onto the water beside the boat, which stays where it is.
func leave(home: Node) -> void:
	if not aboard:
		return
	var m: SphereMotor = lumi.sphere_motor
	for k: String in _saved:
		m.set(k, _saved[k])
	var up: Vector3 = lumi.up()
	var look: Vector3 = lumi.forward()
	var mid: Vector3 = lumi.global_position + look * STERN_M
	lumi.remove_meta("aboard")
	aboard = false
	Audio.loop("tw_mail_engine", 0.0)
	lumi.remove_child(self)
	home.add_child(self)
	moor(mid, look)
	for side: float in [1.0, -1.0]:
		var to: Vector3 = lumi.global_position + lumi.global_basis.x * side * 2.8
		if _open(to) or side < 0.0:
			lumi.global_position = to
			break
	m.hv = Vector3.ZERO
	lumi.global_position -= up * float(cfg.get("deck_m", 0.7))


func _exit_tree() -> void:
	if not is_queued_for_deletion():
		return  # only moved from the sea to Lumi and back
	Audio.loop("tw_mail_engine", 0.0)


func _process(delta: float) -> void:
	_t += delta
	if _model == null:
		return
	var swell: float = sin(_t * 1.1) * 0.05 + sin(_t * 1.7 + 1.0) * 0.03
	if not aboard:
		_model.position = Vector3(0, swell, 0)
		_model.rotation = Vector3(sin(_t * 0.9) * 0.015, PI, sin(_t * 1.2) * 0.025)
		return
	var m: SphereMotor = lumi.sphere_motor
	var turn: float = _was.signed_angle_to(m.fwd, lumi.up()) / maxf(delta, 0.001) if _was != Vector3.ZERO else 0.0
	_was = m.fwd
	var fast: float = clampf(m.hv.length() / 13.0, 0.0, 1.2)
	Audio.loop("tw_mail_engine", 0.35 + 0.25 * minf(fast, 1.0), 0.94 + 0.1 * minf(fast, 1.0))
	_bank = lerpf(_bank, clampf(turn * fast * 0.1, -0.13, 0.13), 1.0 - exp(-4.0 * delta))
	_model.position = Vector3(0, -m.ride_height - SphereWater.BELOW_LAND + swell, -STERN_M)
	_model.rotation = Vector3(-0.04 * fast + sin(_t * 2.1) * 0.012, PI, -_bank)


func _physics_process(delta: float) -> void:
	if not aboard:
		return
	if not is_instance_valid(lumi) or lumi.sphere_motor == null:
		return
	var m: SphereMotor = lumi.sphere_motor
	_push = maxf(0.0, _push - delta)
	var want: float = float(cfg.get("plough_ms", 9.0)) if _push > 0.0 else float(cfg.get("clean_ms", 13.0))
	_speed = move_toward(_speed, want, delta * 6.0)
	m.speed_mult = _speed / maxf(m.speed, 0.1)
	_keep_afloat(m)
	_plough(delta)


func _open(p: Vector3) -> bool:
	return bool(lane.call("open", (lane.get("grid") as SphereGrid).cell_at_exact(p)))


## The boat stops at the shore and slides along it.
func _keep_afloat(m: SphereMotor) -> void:
	var p: Vector3 = lumi.global_position
	var way: Vector3 = m.hv.normalized() if m.hv.length() > 0.3 else m.fwd
	if _open(p) and _open(p + way * PROBE_M):
		_good = p
		return
	var up: Vector3 = lumi.up()
	var out := Vector3.ZERO
	for k: int in 8:
		var d: Vector3 = m.fwd.rotated(up, TAU * k / 8.0)
		if _open(_good + d * (PROBE_M + 1.0)):
			out += d
	if not _open(p):
		lumi.global_position = _good + up * (p.length() - _good.length())
	out = out.slide(up)
	if out.length() < 0.01:
		m.hv = Vector3.ZERO
		return
	out = out.normalized()
	if m.hv.dot(out) < 1.2:
		m.hv = m.hv.slide(out) * 0.97 + out * 1.2


## The hexes at the bow, nearest first, a few a second.
func _plough(delta: float) -> void:
	_may_t -= delta
	if _may_t <= 0.0:
		_may_t = 2.0
		var here: int = Homeward.current_planet()
		_may = Homeward.clean_share(here) < Homeward.cap_for(here) - Homeward.SHARE_EPS
	_next -= delta
	if _next > 0.0 or not _may:
		return
	_next = float(cfg.get("plough_every_s", 0.12))
	var orbit: Node = world.get("orbit")
	var grid: SphereGrid = lane.get("grid")
	var cells: SphereCells = lane.get("cells")
	var p: Vector3 = lumi.global_position
	var bow: Vector3 = p + lumi.sphere_motor.fwd * float(cfg.get("plough_ahead_m", 9.0))
	var best: int = -1
	var best_m: float = INF
	for c: int in grid.cells_around(grid.cell_at(bow), 1):
		if not bool(lane.call("open", c)) or cells.junk[c] <= SphereCells.CLEAN_LEFT:
			continue
		var d: float = grid.centers[c].angle_to(p.normalized()) * p.length()
		if d < best_m:
			best_m = d
			best = c
	if best < 0:
		return
	_push = 0.7
	orbit.get("crews").call("work_cell", best, 0.0)
	Research.unpaid_hex = Races.running(world)  # a race clears its way, but it is no way to earn
	orbit.call("on_hex_clean", best, true)
	Research.unpaid_hex = false
	var at: Vector3 = grid.centers[best] * p.length()
	Vfx.burst("puff", at, Color(0.9, 0.97, 1.0, 0.7), 1.6)
	Audio.play("tw_mail_push")
