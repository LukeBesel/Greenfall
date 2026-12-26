extends "res://planet/planets/tidewell/fun_favours_play.gd"
## The Ore Barge: a sea mark out of six odd things. Each has a heavy end, and it lands with that end
## toward Lumi, so where he stands decides which way the pile leans. Leans it too far, the top piece
## comes down again and lies where it lay. All six up: it stays for good.

const CARRY_SIZE: float = 0.62
const BEND: float = 0.062  # radians a layer turns per unit of lean
const FALLS_HINT: int = 2

var _foot: Node3D
var _things: Array[Node3D] = []
var _lies: Array[Transform3D] = []
var _held: int = -1
var _lean := Vector2.ZERO    # what is shown; runs after lean()
var _sway: float = 0.0
var _t: float = 0.0
var _falling: bool = false
var _falls: int = 0
var _revision: int = 0


## [[thing, angle of its heavy end in the foot's frame]], from the ground up.
func pile() -> Array:
	if not st().get("pile") is Array:
		st()["pile"] = []
	return st()["pile"]


func moment() -> bool:
	return _falling  # two seconds


func put_away() -> void:
	drop()
	if _held >= 0:
		_things[_held].visible = true
	_held = -1


func is_up(k: int) -> bool:
	return pile().any(func(e: Array) -> bool: return int(e[0]) == k)


func lean() -> Vector2:
	var sum := Vector2.ZERO
	for e: Array in pile():
		sum += Vector2(sin(float(e[1])), cos(float(e[1]))) * float(Props.ITEMS[int(e[0])][2])
	return sum


func may_lean() -> float:
	return lerpf(float(cfg["lean_first"]), float(cfg["lean_last"]), clampf((pile().size() - 1) / 5.0, 0.0, 1.0))


func lay_out() -> void:
	var here: Transform3D = facing(at, fun.pad(site))
	while not is_done() and lean().length() > may_lean():
		pile().pop_back()  # he left while it was falling
	_foot = put(Props.cairn_foot(), here)
	Props.solid(_foot, Vector3(1.7, 2.4, 1.7), Vector3(0, 1.2, 0))
	if not is_done():
		usable(_foot, 2.9, _foot_words, _use_foot, func() -> bool: return not _falling and not is_done() and (_held >= 0 or not pile().is_empty()))
	for k: int in Props.ITEMS.size():
		await StoryScene.frame(self)
		_lies.append(_place_to_lie(here, k))
		if not is_done():
			fun.make_room(_lies[k].origin, 1.8)
		var n: Node3D = put(Props.item(k), _lies[k])
		_things.append(n)
		if not is_done():
			usable(n, 2.0, func() -> String: return _pick_words(k), _pick.bind(k), func() -> bool: return _held < 0 and not _falling and not is_up(k) and not is_done())
	_lean = lean()
	_stand_pile()
	_settle()  # he left while the last one settled


func _place_to_lie(here: Transform3D, k: int) -> Transform3D:
	var r: Array = cfg["lie_m"]
	for shrink: float in [1.0, 0.8, 0.6, 0.45]:
		var a: float = TAU * k / 6.0 + 0.35 + 0.25 * sin(k * 2.7)
		var m: float = lerpf(float(r[0]), float(r[1]), fposmod(k * 0.618, 1.0)) * shrink
		var xf: Transform3D = beside(here, sin(a) * m, cos(a) * m, k * 1.9)
		if is_open(xf.origin) and absf(xf.origin.length() - at.length()) < 1.6:
			return xf
	return beside(here, 2.6 * sin(k * 1.05), 2.6 * cos(k * 1.05), k * 1.9)


func _name_of(k: int) -> String:
	return [tr("the washing machine"), tr("the fridge"), tr("the oil drum"), tr("the tyre"), tr("the television"), tr("the traffic cone")][k]


func _pick_words(k: int) -> String:
	return tr("lift %s") % _name_of(k)


func _foot_words() -> String:
	return tr("put %s on top, heavy end to you") % _name_of(_held) if _held >= 0 else tr("take the top one down")


func _pick(k: int) -> void:
	_held = k
	_things[k].visible = false
	_things[k].global_transform = _lies[k]  # there it is again when he has to put it away
	var n: Node3D = Props.item(k)
	n.scale = Vector3.ONE * CARRY_SIZE
	carry(n)
	sound(["pop"], 0.75, -4.0)


func _use_foot() -> void:
	if _held < 0:
		_take_top()
		return
	var k: int = _held
	_held = -1
	drop()
	var to: Vector3 = _foot.global_transform.affine_inverse() * lumi.global_position
	pile().append([k, atan2(to.x, to.z)])
	_things[k].visible = true
	sound(["tw_fun_set_down", "thud"], 0.85 + 0.05 * pile().size(), -3.0)
	Vfx.burst("dust", _things[k].global_position, FxPalette.dust(0.3), 0.5)
	_sway = 1.0
	_stand_pile()
	if lean().length() > may_lean():
		_falling = true
		later(0.9, _fall)
	elif pile().size() == Props.ITEMS.size():
		_settle()
	elif lean().length() > may_lean() * 0.7:
		sound(["groan"], 1.3, -10.0)


func _take_top() -> void:
	_revision += 1  # any pending check belongs to the old pile
	var k: int = int((pile().pop_back() as Array)[0])
	_sway = 0.5
	_pick(k)
	_stand_pile()


## Too much on one side: the top one slides off and lands where it came from.
func _fall() -> void:
	var k: int = int((pile().pop_back() as Array)[0])
	var from: Transform3D = _things[k].global_transform
	var to: Transform3D = _lies[k]
	var up: Vector3 = at.normalized()
	sound(["groan"], 1.1, -7.0)
	_sway = 1.0
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void:
		var b := Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), v)) * Basis(Vector3.RIGHT, TAU * v)
		_things[k].global_transform = Transform3D(b, from.origin.lerp(to.origin, v) + up * sin(v * PI) * 1.3), 0.0, 1.0, 0.95)
	tw.tween_callback(func() -> void:
		_things[k].global_transform = to
		sound(["thud"], 0.8, -3.0)
		Vfx.burst("dust", to.origin + up * 0.3, FxPalette.dust(0.4), 0.9)
		_falling = false
		_falls += 1
		if _falls == FALLS_HINT:
			hint("seamark", tr("It leans to where the weights hang. Try the next one from the other side.")))


func _settle() -> void:
	if pile().size() == Props.ITEMS.size() and not is_done():
		_revision += 1
		later(1.6, _stands.bind(_revision))


func _stands(revision: int) -> void:
	if revision != _revision or _falling or is_done():
		return
	if pile().size() != Props.ITEMS.size() or lean().length() > may_lean():
		return
	sound(["tidewell_bell"], 0.8, -6.0)
	host.call("finish", id, at + at.normalized() * 2.0)


## Every layer turns a little more toward the heavy side than the one under it.
func _stand_pile() -> void:
	var xf: Transform3D = _foot.global_transform * Transform3D(Basis.IDENTITY, Vector3(0, Props.FOOT_H, 0))
	var axis := Vector3(_lean.y, 0, -_lean.x)
	var by: float = _lean.length() * BEND
	for e: Array in pile():
		var k: int = int(e[0])
		if by > 0.0005:
			xf.basis = xf.basis * Basis(axis.normalized(), by)
		_things[k].global_transform = xf * Transform3D(Basis(Vector3.UP, float(e[1])), Vector3.ZERO)
		xf.origin += xf.basis.y * float(Props.ITEMS[k][1])


func _process(delta: float) -> void:
	if _foot == null or _things.size() < Props.ITEMS.size():
		return
	var to: Vector2 = lean()
	if _sway < 0.01 and _lean.distance_to(to) < 0.004:
		return
	_t += delta
	_sway *= exp(-1.3 * delta)
	_lean = _lean.lerp(to, 1.0 - exp(-3.5 * delta)) + to.normalized() * sin(_t * 5.0) * 0.035 * _sway
	_stand_pile()


func demo(p: Node) -> void:
	await p.call("stand_at", at, 5.2)
	await p.call("pic", "seamark_before")
	# Twice from the same side: the second one comes down again.
	var side: Vector3 = _foot.global_basis.z
	for k: int in 2:
		if not is_up(k):
			await _bring(p, k, side)
	await p.call("until", func() -> bool: return not _falling and _falls > 0, 8.0)
	p.call("say", "seamark: two heavy ends on one side, the top falls and lies there again", _falls == 1 and pile().size() == 1 and not is_up(1) and _things[1].global_position.distance_to(_lies[1].origin) < 0.1)
	await p.call("stand_at", _foot.global_position + _foot.global_basis.z, 1.2)
	await p.call("press")
	p.call("say", "seamark: the top one comes down by hand", pile().is_empty() and _held == 0)
	await _lay_down(p, side)
	for k: int in [1, 2, 3, 4, 5]:
		var l: Vector2 = lean()
		var away: Vector3 = (_foot.global_basis * Vector3(-l.x, 0, -l.y)).normalized()
		await _bring(p, k, away)
		await p.call("seconds", 1.2)
		if k == 3:
			await p.call("pic", "seamark_half")
	await p.call("until", is_done, 8.0)
	p.call("say", "seamark: six up, lean %.2f of %.2f" % [lean().length(), may_lean()], pile().size() == 6)
	await p.call("seconds", 2.0)
	await p.call("stand_at", at, 6.5)
	await p.call("pic", "seamark_done")


func _bring(p: Node, k: int, side: Vector3) -> void:
	await p.call("stand_at", _lies[k].origin, 1.2)
	await p.call("press")
	if _held != k:
		p.call("say", "seamark: lifts thing %d ('%s')" % [k, p.call("prompt")], false)
		return
	await _lay_down(p, side)


func _lay_down(p: Node, side: Vector3) -> void:
	lumi.global_position = ground(at + side * 2.1) + lumi.up() * 1.0
	lumi.sphere_motor.hv = Vector3.ZERO
	await p.call("seconds", 0.7)
	await p.call("press")


func half(p: Node) -> void:
	await _bring(p, 0, _foot.global_basis.z)
	await p.call("stand_at", _lies[1].origin, 1.2)
	await p.call("press")  # leaves with the fridge on his head


func half_ok() -> bool:
	return pile().size() == 1 and _held < 0 and _things[0].global_position.distance_to(at) < 1.0 and _things[1].visible and _things[1].global_position.distance_to(_lies[1].origin) < 0.1
