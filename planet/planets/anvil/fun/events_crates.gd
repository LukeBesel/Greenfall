extends "res://planet/planets/anvil/fun/events_unit.gd"
## Three crates off some old conveyor have lost their line. The first thing that moves is their line
## now: they follow Lumi like ducklings for two minutes, hop when he hops, then line up and stop.

const FIRST_M: float = 1.7
const GAP_M: float = 1.0
const CRUMB_M: float = 0.25

var _crates: Array[Node3D] = []
var _crumbs := PackedVector3Array()  # where he went, newest first
var _hops: Array[float] = []         # each crate's own hop, seconds left before it
var _air: Array[float] = []
var _following: bool = false
var _t: float = 0.0
var _was_up: bool = false
var _rattle: float = 0.0
var _far_m: float = 0.0


func start() -> void:
	for k: int in 3:
		var c: Node3D = Props.crate(k)
		add_child(c)
		c.position = to_local(part.call("ground_at", to_global(Vector3(-1.1 + k * 1.1, 0, -0.2 * k))))
		c.rotation.y = 0.5 - k * 0.6
		_crates.append(c)
		_hops.append(-1.0)
		_air.append(0.0)
	sound("an_fun_crates", "clunk", global_position, 1.4, -6.0)
	talk("hello")


func _process(delta: float) -> void:
	if over:
		return
	_t += delta
	var him: Patch = fun.lumi()
	if not _following:
		_peek(delta)
		if lumi_m(global_position) < float(cfg["wake_m"]):
			_wake()
		elif _t > float(cfg["wait_s"]):
			end(false)
		return
	var ground: Vector3 = part.call("ground_at", him.global_position)
	if ground.distance_to(_crumbs[0]) > CRUMB_M:
		_crumbs.insert(0, ground)
		if _crumbs.size() > 120:
			_crumbs.resize(120)
	var is_up: bool = him.hop_lift() > 0.12
	if is_up and not _was_up:
		for k: int in 3:
			_hops[k] = 0.18 + 0.17 * k
	_was_up = is_up
	for k: int in 3:
		_follow(k, delta)
	if _t > float(cfg["follow_s"]) and him.sphere_motor.hv.length() < 0.3 or _t > float(cfg["follow_s"]) * 1.4:
		_stop()


## While they wait, a lid lifts now and then for a look.
func _peek(_delta: float) -> void:
	for k: int in 3:
		var look: float = maxf(0.0, sin(_t * 0.9 - k * 1.4) - 0.55) / 0.45
		(_crates[k].get_node("Flap") as Node3D).rotation.x = -0.45 * look


func _wake() -> void:
	_following = true
	_t = 0.0
	_crumbs = PackedVector3Array([part.call("ground_at", fun.lumi().global_position)])
	# The first way leads from Lumi back to where they stand.
	var back: Vector3 = _crates[1].global_position
	var n: int = maxi(1, int(_crumbs[0].distance_to(back) / CRUMB_M))
	for k: int in range(1, n + 1):
		_crumbs.append(part.call("ground_at", _crumbs[0].lerp(back, k / float(n))))
	for k: int in 3:
		_hops[k] = 0.1 + 0.15 * k
	talk("follow", true)


func _behind(m: float) -> Vector3:
	var f: float = m / CRUMB_M
	if _crumbs.size() < 2 or f >= _crumbs.size() - 1:
		return _crumbs[_crumbs.size() - 1]
	return _crumbs[int(f)].lerp(_crumbs[int(f) + 1], f - int(f))


func _follow(k: int, delta: float) -> void:
	var c: Node3D = _crates[k]
	var foot: Vector3 = part.call("ground_at", c.global_position)
	var goal: Vector3 = _behind(FIRST_M + k * GAP_M)
	var way: Vector3 = (goal - foot).slide(foot.normalized())
	var gap: float = way.length()
	var step: float = minf(gap, clampf(gap * 3.0, 0.0, 9.0) * delta)
	if gap > 0.12:
		foot = part.call("ground_at", foot + way / gap * step)
		var want: Quaternion = AnvilFun.stand(foot, foot + way).basis.get_rotation_quaternion()
		c.global_basis = Basis(c.global_basis.get_rotation_quaternion().slerp(want, minf(1.0, delta * 7.0)))
		_far_m += step
		if k == 0:
			_rattle -= step
			if _rattle <= 0.0:
				_rattle = 1.6
				sound("an_fun_crate_wheels", "tick", foot, 1.3, -16.0)
	if _hops[k] > 0.0:
		_hops[k] -= delta
		if _hops[k] <= 0.0:
			_air[k] = 0.42
	_air[k] = maxf(0.0, _air[k] - delta)
	var lift: float = sin(PI * _air[k] / 0.42) * 0.34 if _air[k] > 0.0 else 0.0
	c.global_position = foot + foot.normalized() * lift
	(c.get_node("Flap") as Node3D).rotation.x = -0.05 * absf(sin(_far_m * 3.0 + k)) - lift * 1.6


func _stop() -> void:
	for k: int in 3:
		var c: Node3D = _crates[k]
		c.global_position = part.call("ground_at", c.global_position)
		var body: StaticBody3D = PropColliders.body(self, "Crate%d" % k)
		if lumi_m(c.global_position) > 1.1:
			PropColliders.add_box(body, c.global_transform * Transform3D(Basis(), Vector3(0, 0.3, 0)), Vector3(0.55, 0.6, 0.6))
	var last: Node3D = _crates[2]
	create_tween().tween_property(last.get_node("Flap"), "rotation:x", -1.9, 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sound("an_fun_crates", "clunk", last.global_position, 1.5, -6.0)
	pay(last.global_position + up() * 0.6)
	note("stop")
	end(true)


func leftovers() -> Array[Vector3]:
	return [_crates[0].global_position, _crates[2].global_position]


func demo(snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	await wait(1.5)
	await go_to(global_position, 3.0)
	await wait(0.5)
	if not _following:
		bad.append("they do not follow")
		return bad
	var him: Patch = fun.lumi()
	for k: int in 48:  # a walk in a bend
		var at: Vector3 = him.global_position + him.forward().rotated(him.up(), 0.05) * 0.3
		if not part.call("is_open", at, 0.6, TargetReach.for_world(world, true)):
			at = him.global_position + him.forward().rotated(him.up(), 0.6) * 0.1
		him.place_on_sphere(part.call("ground_at", at), at - him.global_position)
		await wait(0.1)
	await wait(1.5)
	for k: int in 3:
		if lumi_m(_crates[k].global_position) > 6.5:
			bad.append("crate %d lags %.1f m" % [k, lumi_m(_crates[k].global_position)])
	var mid: Vector3 = to_local(_crates[1].global_position)
	var ahead: Vector3 = to_local(him.global_position) - mid
	await shoot(snap, "crates", mid + ahead * 0.6 + ahead.cross(Vector3.UP).normalized() * 3.6 + Vector3(0, 1.5, 0), mid + ahead * 0.3 + Vector3(0, 0.4, 0))
	_t = float(cfg["follow_s"]) + 1.0  # two minutes later
	return bad
