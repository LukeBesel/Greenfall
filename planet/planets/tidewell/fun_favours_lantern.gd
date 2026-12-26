extends "res://planet/planets/tidewell/fun_favours_play.gd"
## The Old Ferry Dock: a lamp throws the shadows of scrap on three turntables on a sail. From one
## side the scrap makes a picture. Lumi cranks the tables a step at a time until the shadow is one,
## then says what it is with one of three cards. It stays, and shows the whale from then on.
## The shadows are the things' own meshes pressed flat on the sail (fun_favours_props_b.gd).

const PropsB := preload("res://planet/planets/tidewell/fun_favours_props_b.gd")
const STEPS: int = 12
const START: Array = [5, 8, 3]
const TURN_S: float = 0.35
# Leave a walking lane in front of the pictures. The whale used to be
# almost the same distance away as the blue crank from the reading side.
const CRANKS: Array[Vector2] = [Vector2(-1.25, 1.75), Vector2(0, 1.75), Vector2(1.25, 1.75)]
const CARDS: Array[Vector2] = [Vector2(3.15, 1.15), Vector2(3.15, -0.1), Vector2(3.15, -1.35)]
const CRANK_M := 1.35
const CARD_M := 1.2

var _here: Transform3D
var _tiers: Array[Node3D] = []
var _shades: Array[Node3D] = []
var _cranks: Array[Node3D] = []
var _shown: Array[float] = [0.0, 0.0, 0.0]
var _root: Node3D
var _t: float = 0.0
var _seen: bool = false


func turns() -> Array:
	if not st().get("turns") is Array:
		st()["turns"] = START.duplicate()
	return st()["turns"]


## All from the front, or all from the back: a whale either way, looking left or right.
func is_picture() -> bool:
	var a: int = int(turns()[0])
	return a % 6 == 0 and int(turns()[1]) == a and int(turns()[2]) == a


func lay_out() -> void:
	_here = facing(at, fun.pad(site))
	_root = put(PropsB.theatre(), _here)
	Props.solid(_root, Vector3(4.2, 3.2, 0.2), Vector3(0, 1.6, PropsB.SAIL_Z - 0.1))
	Props.solid(_root, Vector3(0.8, 1.6, 0.8), Vector3(0, 0.8, 0))
	for k: int in 3:
		await StoryScene.frame(self)
		var t: Node3D = PropsB.tier(k)
		_root.add_child(t)
		t.position = Vector3(0, PropsB.TIER_Y[k], 0)
		_tiers.append(t)
		var s: Node3D = PropsB.shade(t)
		_root.add_child(s)
		_shades.append(s)
		_shown[k] = float(turns()[k])
		_turn_to(k, _shown[k])
	_seen = is_picture()
	if is_done():
		return
	for k: int in 3:
		var c: Node3D = put(PropsB.crank(k), beside(_here, CRANKS[k].x, CRANKS[k].y))
		_cranks.append(c)
		usable(c, CRANK_M, func() -> String: return [tr("turn the red table (one stud)"), tr("turn the yellow table (two studs)"), tr("turn the blue table (three studs)")][k], _crank.bind(k), func() -> bool: return not is_done())
	for k: int in 3:
		var card: Node3D = put(PropsB.card(k), beside(_here, CARDS[k].x, CARDS[k].y, -0.9))
		usable(card, CARD_M, func() -> String: return [tr("say it is a whale"), tr("say it is a teapot"), tr("say it is a boot")][k], _guess.bind(k), func() -> bool: return is_picture() and not is_done())


func _turn_to(k: int, step: float) -> void:
	_tiers[k].rotation.y = TAU * step / STEPS
	PropsB.set_shade(_shades[k], _tiers[k].transform)


func _crank(k: int) -> void:
	var to: int = (int(turns()[k]) + 1) % STEPS
	turns()[k] = to
	sound(["tw_fun_ratchet", "tick"], 0.8 + 0.12 * k, -4.0)
	(_cranks[k].get_node("Arm") as Node3D).create_tween().tween_property(_cranks[k].get_node("Arm"), "rotation:y", (_cranks[k].get_node("Arm") as Node3D).rotation.y + TAU / 3.0, TURN_S)
	if is_picture() and not _seen:
		_seen = true
		later(TURN_S + 0.4, func() -> void:
			if not is_picture() or is_done():
				return
			sound(["ding"], 0.9, -7.0)
			hint("lantern", tr("Oh. I know this one. Don't tell me. You tell them.")))
	_seen = is_picture()


func _guess(k: int) -> void:
	if is_done() or not is_picture():
		return
	if k == 0:
		sound(["tw_fun_claps", "sparkle"], 0.8, -7.0)
		host.call("finish", id, _here * Vector3(0, 2.6, PropsB.SAIL_Z))
		return
	sound(["clunk"], 0.8, -7.0)
	fun.call("note", tr("The ferry robots look at the sail again. A teapot that blows? They don't think so.") if k == 1 else tr("The ferry robots look at the sail again. They have found many boots. This isn't one."))


func _process(delta: float) -> void:
	_t += delta
	if not stands or fun.near_m(at) > 120.0:
		return
	for k: int in 3:
		var to: float = float(turns()[k])
		if is_done():  # the sea and the spout move a little
			to += sin(_t * (0.7 + 0.2 * k)) * (0.12 if k != 1 else 0.05)
		var off: float = wrapf(to - _shown[k], -STEPS * 0.5, STEPS * 0.5)
		if absf(off) > 0.001:
			_shown[k] = fposmod(_shown[k] + (clampf(off, -delta / TURN_S, delta / TURN_S) if absf(off) > 0.02 else off), STEPS)
			_turn_to(k, _shown[k])


func demo(p: Node) -> void:
	var eye: Vector3 = _here * Vector3(0.9, 2.3, 5.6)
	var mid: Vector3 = _here * Vector3(0, 1.6, -0.8)
	await p.call("stand_at", _here * Vector3(0, 0, 1.0), 4.6)
	await p.call("pic", "lantern_before")
	await p.call("pic", "lantern_heap", mid, eye)
	p.call("say", "lantern: a heap at first", not is_picture())
	for k: int in 3:
		lumi.global_position = _cranks[k].global_position + _here.basis.z * 0.9 + lumi.up() * 0.8
		lumi.sphere_motor.hv = Vector3.ZERO
		await p.call("seconds", 0.6)
		for n: int in STEPS:
			if int(turns()[k]) == 0:
				break
			await p.call("press")
			await p.call("seconds", 0.12)
	await p.call("seconds", 1.0)
	p.call("say", "lantern: cranked to the picture %s" % [turns()], is_picture())
	await p.call("pic", "lantern_whale", mid, eye)
	for k: int in [2, 0]:
		var c: Vector3 = beside(_here, CARDS[k].x, CARDS[k].y).origin
		await p.call("stand_at", c, 0.7, c - _here.basis.x)
		var expected: String = tr("say it is a boot") if k == 2 else tr("say it is a whale")
		p.call("say", "lantern: reading card %d (%s)" % [k, p.call("prompt")], str(p.call("prompt")).ends_with(expected))
		await p.call("press")
		if k == 2:
			p.call("say", "lantern: it is not a boot", not is_done())
	await p.call("until", is_done, 4.0)
	await p.call("stand_at", _here * Vector3(0, 0, -0.5), 6.0)
	await p.call("pic", "lantern_done")


func half(p: Node) -> void:
	lumi.global_position = _cranks[0].global_position + _here.basis.z * 0.9 + lumi.up() * 0.8
	await p.call("seconds", 0.6)
	await p.call("press")
	await p.call("seconds", 0.8)


func half_ok() -> bool:
	return int(turns()[0]) == int(START[0]) + 1 and absf(_shown[0] - 6.0) < 0.01
