extends "res://planet/planets/tidewell/fun_favours_play.gd"
## Tern Rocks: three terns nobody has in the book yet. Lumi stands inside a post's ring of stones and
## doesn't move, and the tern comes down turn by turn; a step, and it is off again. The first wants
## only that. The second also wants him to turn his back on its post. The third wants the
## sardines on his head, and sits down there first. They stay on their posts.

const PropsB := preload("res://planet/planets/tidewell/fun_favours_props_b.gd")
const DOWN_S: Array = [13.0, 14.0, 16.0]
const UP_S: float = 3.0
const HIGH_M: float = 11.0
const WIDE_M: float = 10.0
const APART_M: float = 9.0
const BACK_DEG: float = 100.0
const ON_HEAD_S: float = 3.5
const HEAD_M: float = 1.62

var _posts: Array[Node3D] = []
var _terns: Array[Node3D] = []
var _low: Array[float] = [0.0, 0.0, 0.0]   # 0 high over the post, 1 down
var _tin: bool = false
var _box_at := Transform3D.IDENTITY
var _room := false
var _sat: float = -1.0                     # so long on his head
var _over: float = -1.0                    # 0 to 1, from his head to the post
var _t: float = 0.0
var _call: float = 0.0
var _try: int = -1
var _spoilt: int = 0


func moment() -> bool:
	return _sat >= 0.0 or _over >= 0.0  # five seconds, on his head and over to the post


func place_keys() -> Array[String]:
	return ["post1", "post2", "box"]


func put_away() -> void:
	drop()
	_tin = false
	if _sat >= 0.0:
		_sat = -1.0
		_low[2] = 0.5


## [post, ..] in the book.
func named(k: int) -> bool:
	return st().get("named") is Array and (st()["named"] as Array).any(func(v: Variant) -> bool: return int(v) == k)


func lay_out() -> void:
	var here: Transform3D = facing(at, fun.pad(site))
	# Plan before drawing. If a satellite or its tin would be in water,
	# the host can discard the centre and try the next stretch of coast.
	var plan: Array[Transform3D] = [here]
	var avoid: Array[Vector3] = host.call("taken_on", site)
	var reach: TargetReach = TargetReach.for_world(fun.world, true)
	for k: int in [1, 2]:
		var xf: Transform3D = _post_place(here, k, plan, avoid, reach)
		if xf.origin == Vector3.ZERO:
			return
		plan.append(xf)
		await StoryScene.frame(self)
	_room = true
	for k: int in 3:
		var post: Node3D = put(Node3D.new(), plan[k])
		_posts.append(post)
		if not is_done():
			fun.make_room(post.global_position, PropsB.RING_M + 0.6)
		host.call("keep_bare", post.global_position, PropsB.RING_M)
		_dress(k)
		_terns.append(put(PropsB.sitting_tern(), post.global_transform))
		await StoryScene.frame(self)
	if is_done():
		return
	var box: Node3D = put(PropsB.sardines(), _box_at)
	usable(box, 1.9, func() -> String: return tr("put the sardines back") if _tin else tr("take a tin of sardines"), _take_tin, _can_take_tin)


func has_room() -> bool:
	return _room


## Try the saved station first, then around the centre, then nearer.
func _post_place(here: Transform3D, k: int, plan: Array[Transform3D], avoid: Array[Vector3], reach: TargetReach) -> Transform3D:
	var key: String = "post%d" % k
	for go: int in range(-1, 64):
		var p: Vector3
		if go < 0:
			p = host.call("_saved", st().get(key))
			if p == Vector3.ZERO:
				continue
		else:
			var turn: int = go % 16
			var m: float = APART_M * [1.0, 0.84, 1.0, 0.72][go / 16]
			var a: float = (0.0 if k == 2 else PI) + (turn + 1) / 2 * 0.36 * (1.0 if turn % 2 == 0 else -1.0)
			p = beside(here, cos(a) * m, sin(a) * m).origin
		if plan.any(func(x: Transform3D) -> bool: return flat_m(x.origin, p) < PropsB.RING_M * 2.0 + 0.4):
			continue
		if avoid.any(func(q: Vector3) -> bool: return p.distance_to(q) < PropsB.RING_M + 1.0):
			continue
		if not is_open(p) or (go >= 0 and go < 32 and bool(host.call("heap", p, 1.2))):
			continue
		var xf: Transform3D = facing(p, fun.pad(site))
		var fits: bool = true
		for j: int in 8:
			var angle: float = j * TAU / 8.0
			if not is_open(beside(xf, cos(angle) * PropsB.RING_M, sin(angle) * PropsB.RING_M).origin):
				fits = false
				break
		if not fits or not reach.is_free(p) or not reach.is_free(beside(xf, 0.0, 2.0).origin):
			continue
		if k == 2 and not is_done() and not _place_tin(xf, plan, avoid, reach):
			continue
		st()[key] = [p.x, p.y, p.z]
		return xf
	return Transform3D.IDENTITY


func _place_tin(post: Transform3D, plan: Array[Transform3D], avoid: Array[Vector3], reach: TargetReach) -> bool:
	for j: int in range(-1, 12):
		var p: Vector3
		if j < 0:
			p = host.call("_saved", st().get("box"))
			if p == Vector3.ZERO or absf(flat_m(p, post.origin) - 4.2) > 0.25:
				continue
		else:
			var a: float = 0.39 + j * TAU / 12.0
			p = beside(post, 4.2 * cos(a), 4.2 * sin(a)).origin
		if plan.any(func(x: Transform3D) -> bool: return flat_m(p, x.origin) < PropsB.RING_M + 1.2):
			continue
		if avoid.any(func(q: Vector3) -> bool: return p.distance_to(q) < 2.0):
			continue
		var box: Transform3D = facing(p, fun.pad(site))
		var approach: Vector3 = beside(box, 0.0, 1.0).origin
		if is_open(p) and is_open(approach) and reach.is_free(p) and reach.is_free(approach):
			_box_at = box
			st()["box"] = [p.x, p.y, p.z]
			return true
	return false


func _dress(k: int) -> void:
	for old: Node in _posts[k].get_children():
		old.queue_free()
	_posts[k].add_child(PropsB.tern_post(k, named(k)))


func _can_take_tin() -> bool:
	return not named(2) and not is_done() and _over < 0.0 and _sat < 0.0


func _take_tin() -> void:
	if not _can_take_tin():
		return
	_tin = not _tin
	sound(["tw_fun_tin", "clink"], 1.2, -7.0)
	if _tin:
		carry(PropsB.tin(), 1.42)
	else:
		drop()


# --- Standing still ------------------------------------------------------------------------------------

func still() -> bool:
	return lumi.sphere_motor.hv.length() < 0.2 and not lumi.sphere_motor.hopping


func _back_to(p: Vector3) -> bool:
	return lumi.forward().angle_to((p - lumi.global_position).slide(lumi.up())) > deg_to_rad(BACK_DEG)


## Whether tern k would come down to him now.
func likes(k: int) -> bool:
	if not still() or bool(host.call("elsewhere")) or flat_m(lumi.global_position, _posts[k].global_position) > PropsB.RING_M:
		return false
	match k:
		1: return _back_to(_posts[1].global_position)
		2: return _tin
	return true


func _process(delta: float) -> void:
	if not stands or fun.near_m(at) > 130.0:
		return
	_t += delta
	for k: int in 3:
		if named(k) and not (k == 2 and _over >= 0.0):
			_sit(k, _post_top(k), 0.0)
			continue
		if k == 2 and _over >= 0.0:
			_go_over(delta)
			continue
		if k == 2 and _sat >= 0.0:
			_on_head(delta)
			continue
		var likes_: bool = likes(k)
		var was: float = _low[k]
		_low[k] = clampf(_low[k] + delta * (1.0 / float(DOWN_S[k]) if likes_ else -1.0 / UP_S), 0.0, 1.0)
		if likes_:
			_try = k
			_calls(k, delta)
		elif was > 0.35 and _try == k:
			_try = -1
			_spoilt += 1
			sound(["tw_fun_tern_off", "bird"], 1.2, -7.0)
			if _spoilt % 5 == 3:
				hint("terns", [tr("It was nearly down. Then you moved. I think that is the whole trick."), tr("That one is shy. Turn your back and it might forget you are there."), tr("It likes the sardines. It doesn't like the walking.")][k])
		_circle(k, _low[k])
		if _low[k] >= 1.0:
			_try = -1
			if k == 2:
				_sat = 0.0
				sound(["tw_fun_tern", "bird"], 1.0, -5.0)
			else:
				_name(k)


## Nearer and louder as it comes down: the shy one can only be heard.
func _calls(k: int, delta: float) -> void:
	_call -= delta
	if _call <= 0.0:
		_call = lerpf(3.4, 1.5, _low[k])
		sound(["tw_fun_tern", "bird"], 1.0 + 0.1 * k, lerpf(-19.0, -8.0, _low[k]), 0.06)


func _post_top(k: int) -> Transform3D:
	var xf: Transform3D = _posts[k].global_transform
	return Transform3D(xf.basis * Basis(Vector3.UP, [0.5, -0.4, 0.2][k]), xf * Vector3(0.05, PropsB.POST_H + 0.12, 0.02))


func _circle(k: int, low: float) -> void:
	var to: Vector3 = _post_top(k).origin
	if k == 2:
		to = to.lerp(lumi.global_position + lumi.up() * HEAD_M, smoothstep(0.0, 0.6, low))
	var xf: Transform3D = _posts[k].global_transform
	var a: float = _t * lerpf(0.55, 0.9, low) + k * 2.1
	var out: float = WIDE_M * pow(1.0 - low, 0.8)
	var side: Vector3 = xf.basis.x * cos(a) + xf.basis.z * sin(a)
	var ahead: Vector3 = (xf.basis.z * cos(a) - xf.basis.x * sin(a)).normalized()
	var up: Vector3 = xf.basis.y
	_terns[k].global_transform = Transform3D(Basis(up.cross(ahead).normalized(), up, ahead) * Basis(Vector3.BACK, 0.35 * (1.0 - low)), to + side * out + up * (HIGH_M * (1.0 - low) + 0.35 * sin(_t * 0.8 + k) * (1.0 - low)))
	_flap(k, 9.0 if low < 0.8 else 15.0, 0.5)


func _flap(k: int, fast: float, wide: float) -> void:
	PropsB.pose(_terns[k], _t * fast + k, wide)


func _sit(k: int, xf: Transform3D, wide: float) -> void:
	_terns[k].global_transform = Transform3D(xf.basis * Basis(Vector3.UP, 0.25 * sin(_t * 0.31 + k * 2.0)), xf.origin)
	_flap(k, 12.0, wide)


## The third one sits on his head as long as he holds still; then it goes to its post, fish and all.
func _on_head(delta: float) -> void:
	_sat += delta
	_sit(2, Transform3D(lumi.global_basis.orthonormalized() * Basis(Vector3.UP, PI * 0.5), lumi.global_position + lumi.up() * (HEAD_M + 0.02)), 0.0)
	if _sat > ON_HEAD_S or (not still() and _sat > 0.6):
		_sat = -1.0
		_over = 0.0
		_tin = false
		drop()
		_name(2)


func _go_over(delta: float) -> void:
	_over += delta / 1.6
	var to: Transform3D = _post_top(2)
	var from: Vector3 = lumi.global_position + lumi.up() * HEAD_M
	var ahead: Vector3 = (to.origin - from).slide(to.basis.y)
	var xf := Transform3D(facing(to.origin, to.origin + ahead).basis if ahead.length() > 0.1 else to.basis, from.lerp(to.origin, smoothstep(0.0, 1.0, _over)) + to.basis.y * sin(_over * PI) * 1.2)
	_sit(2, xf, 0.6)
	if _over >= 1.0:
		_over = -1.0


func _name(k: int) -> void:
	if not st().get("named") is Array:
		st()["named"] = []
	(st()["named"] as Array).append(k)
	host.call("touch", id)
	_dress(k)
	sound(["ding"], 1.0 + 0.12 * k, -6.0)
	if (st()["named"] as Array).size() >= 3:
		host.call("finish", id, _posts[k].global_position + _posts[k].global_basis.y)


func demo(p: Node) -> void:
	p.call("say", "terns: posts %.0f and %.0f m apart" % [flat_m(_posts[0].global_position, _posts[1].global_position), flat_m(_posts[0].global_position, _posts[2].global_position)], true)
	await p.call("stand_at", _posts[1].global_position, 2.0)
	await p.call("seconds", 3.0)
	p.call("say", "terns: faced, the second stays up (%.2f)" % _low[1], _low[1] < 0.1)
	lumi.sphere_motor.fwd = -lumi.forward()
	p.call("look_at_", lumi.global_position * 2.0 - _posts[1].global_position)
	await p.call("seconds", 8.0)
	await p.call("pic", "terns_back")
	p.call("say", "terns: behind his back it comes (%.2f)" % _low[1], await p.call("until", named.bind(1), 40.0))
	var box: Vector3 = _box_at.origin
	await p.call("stand_at", box, 1.0)
	await p.call("press")
	p.call("say", "terns: a tin of sardines on his head", _tin)
	await p.call("stand_at", _posts[2].global_position, 2.0)
	p.call("say", "terns: the third sits down on his head", await p.call("until", func() -> bool: return _sat > 0.8, 30.0))
	await p.call("pic", "terns_head", lumi.global_position + lumi.up() * 0.9, lumi.global_position + lumi.up() * 1.7 + lumi.global_basis.x * 2.2 - lumi.global_basis.z * 2.4)
	await p.call("until", is_done, 10.0)
	await p.call("seconds", 2.5)
	await p.call("stand_at", _posts[0].global_position, 7.0)
	await p.call("pic", "terns_done")
	await p.call("pic", "terns_post", _posts[2].global_transform * Vector3(0, 1.2, 0), _posts[2].global_transform * Vector3(1.0, 1.9, 3.0))


func half(p: Node) -> void:
	await p.call("stand_at", _posts[0].global_position, 6.0)
	await p.call("pic", "terns_before")
	await p.call("stand_at", _posts[0].global_position, 2.0)
	await p.call("seconds", 6.0)
	var low: float = _low[0]
	p.call("say", "terns: the first comes down while he stands (%.2f)" % low, low > 0.25)
	await p.call("pic", "terns_down")
	await p.call("stand_at", _posts[0].global_position, 5.0)
	p.call("say", "terns: a step, and it is off again (%.2f)" % _low[0], _low[0] < low)
	await p.call("stand_at", _posts[0].global_position, 2.0)
	p.call("say", "terns: the first is in the book", await p.call("until", named.bind(0), 25.0))


func half_ok() -> bool:
	return named(0) and not named(1) and _terns[0].global_position.distance_to(_post_top(0).origin) < 0.3
