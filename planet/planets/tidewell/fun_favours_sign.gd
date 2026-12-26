extends "res://planet/planets/tidewell/fun_favours_play.gd"
## North Quay: a new sign for the quay. Take one of three stencils from the rack, dab it in one of
## four pots and print it in one of the board's three fields; print over it as often as you like.
## Three fields painted, the sign can be hung up, and it stays as the player made it.

const FIELDS: int = 3

var _here: Transform3D
var _sign: Node3D
var _rack: Node3D
var _prints: Array = [null, null, null]
var _held: int = -1      # the stencil in his hands
var _wet: int = -1       # the paint on it
var _raising: bool = false


func moment() -> bool:
	return _raising


func put_away() -> void:
	drop()
	if _held < 0:
		return
	_held = -1
	_wet = -1
	_dress_rack()


## [[stencil, paint] or []] for each field.
func fields() -> Array:
	if not st().get("fields") is Array:
		st()["fields"] = [[], [], []]
	return st()["fields"]


func full() -> bool:
	return fields().all(func(f: Array) -> bool: return f.size() == 2)


func lay_out() -> void:
	_here = facing(at, fun.pad(site))
	_put_sign(is_done())
	if is_done():
		return
	await StoryScene.frame(self)
	for k: int in FIELDS:
		var foot: Node3D = anchor(beside(_here, (k - 1) * 1.12, 0.05))
		usable(foot, 1.5, func() -> String: return tr("print %s here") % _picture(_held), _print.bind(k), func() -> bool: return _held >= 0 and _wet >= 0 and _free())
	var post: Node3D = anchor(beside(_here, 1.9, -0.6))
	usable(post, 1.9, func() -> String: return tr("hang up the sign"), _hang, func() -> bool: return full() and _held < 0 and _free())
	var rack_xf: Transform3D = beside(_here, -3.5, 1.2, 0.95)
	_rack = put(Node3D.new(), rack_xf)
	_dress_rack()
	for k: int in Props.SHAPES.size():
		var foot: Node3D = anchor(beside(rack_xf, (k - 1) * 1.2, 0.7))
		usable(foot, 1.3, _rack_words.bind(k), _take.bind(k), _free)
	await StoryScene.frame(self)
	var pots_xf: Transform3D = beside(_here, 3.5, 1.2, -0.95)
	put(Props.pots(), pots_xf)
	for k: int in Props.PAINTS.size():
		var foot: Node3D = anchor(beside(pots_xf, Props.pot_at(k).x, 0.7))
		usable(foot, 1.3, func() -> String: return _pot_words(k), _dab.bind(k), func() -> bool: return _held >= 0 and _wet != k and _free())


func _free() -> bool:
	return not _raising and not is_done()


func _put_sign(up: bool) -> void:
	if is_instance_valid(_sign):
		_sign.queue_free()
	_sign = put(Props.sign_board(up, HubPlan.hub_name("tidewell", site)), _here * Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.6)))
	for s: float in [-1.0, 1.0]:
		Props.solid(_sign, Vector3(0.22, 2.8, 0.22), Vector3(s * 1.5, 1.4, 0))
	for k: int in FIELDS:
		_prints[k] = null
		_show_print(k)


func _show_print(k: int) -> void:
	if _prints[k] != null:
		(_prints[k] as Node3D).queue_free()
		_prints[k] = null
	var f: Array = fields()[k]
	if f.size() < 2:
		return
	var n: Node3D = Props.print_of(int(f[0]), int(f[1]))
	var plank: Node3D = _sign.get_node("Plank") as Node3D
	plank.add_child(n)
	n.transform = Props.sign_xf(false).affine_inverse() * Props.field_xf(k, false)
	_prints[k] = n


func _picture(k: int) -> String:
	return "" if k < 0 else [tr("the whale"), tr("the boat"), tr("the tern")][k]


func _rack_words(k: int) -> String:
	if k == _held:
		return tr("put %s back") % _picture(k)
	return tr("take the stencil of %s") % _picture(k)


func _pot_words(k: int) -> String:
	return [tr("dab it in red"), tr("dab it in blue"), tr("dab it in yellow"), tr("dab it in white")][k]


func _take(k: int) -> void:
	_held = -1 if k == _held else k
	_wet = -1
	sound(["tw_fun_tin", "clink"], 0.8 if _held >= 0 else 0.65, -6.0)
	_dress_rack()
	_dress_hands()


func _dab(k: int) -> void:
	_wet = k
	sound(["tw_fun_dab", "pop"], 0.7, -6.0)
	_dress_hands()


func _dress_rack() -> void:
	for old: Node in _rack.get_children():
		old.queue_free()
	_rack.add_child(Props.stencil_rack(range(3).map(func(k: int) -> bool: return k != _held)))


func _dress_hands() -> void:
	drop()
	if _held < 0:
		return
	var n: Node3D = Props.stencil(_held, _wet)
	n.scale = Vector3.ONE * 0.8
	carry(n, 1.75)


## A stencil holds paint for one print.
func _print(k: int) -> void:
	fields()[k] = [_held, _wet]
	_wet = -1
	_dress_hands()
	_show_print(k)
	sound(["tw_fun_print", "thud"], 1.4, -8.0)
	var n: Node3D = _prints[k]
	n.scale = Vector3(1.0, 1.0, 1.0) * 0.94
	n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if full() and not bool(st().get("told", false)):
		st()["told"] = true
		hint("sign", tr("That is a sign. Put the stencil back and hang it up, or keep going. I would keep going."))


func _hang() -> void:
	_raising = true
	sound(["tw_fun_hoist", "servo"], 0.7, -5.0)
	var plank: Node3D = _sign.get_node("Plank") as Node3D
	var from: Transform3D = Props.sign_xf(false)
	var to: Transform3D = Props.sign_xf(true)
	var tw: Tween = create_tween()
	tw.tween_method(func(v: float) -> void: plank.transform = from.interpolate_with(to, v), 0.0, 1.0, 2.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void:
		sound(["thud"], 1.1, -5.0)
		Vfx.burst("dust", plank.global_position, FxPalette.dust(0.3), 0.6)
		var mid: Vector3 = plank.global_position
		_put_sign(true)
		_raising = false
		host.call("finish", id, mid))


func demo(p: Node) -> void:
	await p.call("stand_at", _here * Vector3(0, 0, 0.6), 2.6)
	await p.call("pic", "sign_before")
	var picks: Array = [[0, 1], [1, 0], [2, 2], [1, 3]]
	var to: Array = [0, 1, 2, 1]
	for i: int in picks.size():
		if _held != int(picks[i][0]):
			await _go(p, beside(beside(_here, -3.5, 1.2, 0.95), (int(picks[i][0]) - 1) * 1.2, 0.9).origin)
			await p.call("press")
		await _go(p, beside(beside(_here, 3.5, 1.2, -0.95), Props.pot_at(int(picks[i][1])).x, 0.9).origin)
		await p.call("press")
		if i == 0:
			await p.call("pic", "sign_stencil")
		p.call("say", "sign: stencil %d wet with paint %d" % picks[i], _held == int(picks[i][0]) and _wet == int(picks[i][1]))
		await _go(p, beside(_here, (int(to[i]) - 1) * 1.12, 0.2).origin)
		await p.call("press")
	p.call("say", "sign: three fields, the middle one painted over %s" % [fields()], full() and int(fields()[1][1]) == 3)
	p.call("say", "sign: not hung up with a stencil in hand", _held >= 0 and not str(p.call("prompt")).contains(tr("hang up the sign")))
	await _go(p, beside(beside(_here, -3.5, 1.2, 0.95), (_held - 1) * 1.2, 0.9).origin)
	await p.call("press")
	await _go(p, beside(_here, 1.9, -0.3).origin)
	await p.call("press")
	await p.call("until", is_done, 8.0)
	await p.call("seconds", 1.0)
	await p.call("stand_at", _here * Vector3(0, 0, -1.6), 5.0)
	await p.call("pic", "sign_done")


func _go(p: Node, to: Vector3) -> void:
	lumi.global_position = to + lumi.up() * 0.9
	lumi.sphere_motor.hv = Vector3.ZERO
	await p.call("seconds", 0.7)


func half(p: Node) -> void:
	await _go(p, beside(beside(_here, -3.5, 1.2, 0.95), 0.0, 0.9).origin)
	await p.call("press")
	await _go(p, beside(beside(_here, 3.5, 1.2, -0.95), Props.pot_at(2).x, 0.9).origin)
	await p.call("press")
	await _go(p, beside(_here, 0.0, 0.2).origin)
	await p.call("press")


func half_ok() -> bool:
	return fields()[1].size() == 2 and int(fields()[1][0]) == 1 and int(fields()[1][1]) == 2 and _prints[1] != null and _held < 0 and _wet < 0
