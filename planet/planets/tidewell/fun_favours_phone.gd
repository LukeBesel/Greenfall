extends "res://planet/planets/tidewell/fun_favours_play.gd"
## Far Rig: a telephone rings and nobody finds it. Somebody took it to pieces and hid them in the old
## lockers, chests and ovens round the place. It rings from where the next piece lies: loud is near,
## and the door there trembles a little. Three pieces found, the phone hangs on a post and rings;
## whoever picks it up hears the time. It stays, and can be picked up again.
## It rings often only while Lumi is about. From far away it is heard a few times and then lets him be.

const PropsB := preload("res://planet/planets/tidewell/fun_favours_props_b.gd")
const BOXES: int = 7
const PIECES: int = 3
const RING_S: float = 4.6
const RING_LONG_S: float = 2.6
const ABOUT_M: float = 30.0      # so near he is looking for it
const RING_FAR_S: float = 18.0
const FAR_RINGS: int = 10

var _boxes: Array[Node3D] = []
var _post: Node3D
var _next: float = 1.5
var _rung: float = 99.0
var _voice: AudioStreamPlayer3D
var _t: float = 0.0
var _heard: int = 0
var _answering: bool = false
var _unheeded: int = 0


func place_keys() -> Array[String]:
	var out: Array[String] = []
	out.assign(range(BOXES).map(func(k: int) -> String: return "box%d" % k))
	return out


## Whether the piece is in the box just opened. It is where it rang; and when fewer are left closed than
## pieces are missing, it was in this one, so that nobody can open them all and miss one.
static func is_in(opened_one: bool, still_closed: int, missing: int) -> bool:
	return opened_one or still_closed < missing


func opened(k: int) -> bool:
	return (st()["open"] as Array).any(func(v: Variant) -> bool: return int(v) == k)


func found() -> int:
	return int(st().get("found", 0))


func lay_out() -> void:
	if not st().get("open") is Array:
		st()["open"] = []
	if is_done() or found() >= PIECES:
		_put_phone()
	if is_done():
		return
	var here: Transform3D = facing(at, fun.pad(site))
	var taken: Array = host.call("taken_on", site)
	for k: int in BOXES:
		await StoryScene.frame(self)
		var xf: Transform3D = _box_place(here, k, taken)
		fun.make_room(xf.origin, 1.9)
		host.call("keep_bare", xf.origin, 1.3)
		var n: Node3D = put(PropsB.locker(k), xf)
		var s: Vector3 = PropsB.locker_size(k)
		Props.solid(n, s, Vector3(0, s.y * 0.5, 0))
		_boxes.append(n)
		if opened(k):
			(n.get_node("Door") as Node3D).rotation = PropsB.door_open(k)
		var foot := Node3D.new()
		n.add_child(foot)
		foot.position = Vector3(0, 0, s.z * 0.5 + 0.4)
		usable(foot, 1.8, func() -> String: return [tr("open the locker"), tr("open the sea chest"), tr("open the oven")][PropsB.locker_kind(k)], _open.bind(k), func() -> bool: return not opened(k) and found() < PIECES)
	if found() < PIECES and (_where() < 0 or opened(_where())):
		_hide_next(fun.pad(site))


## Round the place, each a good way from the others.
func _box_place(here: Transform3D, k: int, taken: Array) -> Transform3D:
	var key: String = "box%d" % k
	if st().get(key) is Array:
		var v: Array = st()[key]
		return facing(Vector3(v[0], v[1], v[2]), at)
	var best: Transform3D = beside(here, sin(k * 0.898) * 4.4, cos(k * 0.898) * 4.4)
	var best_m: float = 0.0
	for turn: int in 24:
		var a: float = TAU * k / BOXES + (turn % 6 - 2.5) * 0.13
		var m: float = 15.0 - 2.6 * floorf(turn / 6.0) - 4.0 * (k % 2)
		var p: Vector3 = beside(here, sin(a) * m, cos(a) * m).origin
		var fits: bool = is_open(p) and not taken.any(func(o: Vector3) -> bool: return o.distance_to(p) < 3.5) and (turn >= 12 or not bool(host.call("heap", p, 1.2)))
		for j: int in 6:
			var q: Vector3 = ground(p + (here.basis.x * cos(j * 1.05) + here.basis.z * sin(j * 1.05)) * 1.5)
			fits = fits and is_open(q) and absf(q.length() - p.length()) < 0.6
		if not fits:
			continue
		var room: float = 99.0
		for b: Node3D in _boxes:
			room = minf(room, b.global_position.distance_to(p))
		if minf(room, 7.0) > best_m:
			best_m = minf(room, 7.0)
			best = facing(p, at)
	st()[key] = [best.origin.x, best.origin.y, best.origin.z]
	return facing(best.origin, at)


## The next piece lies in a closed one far from where he is.
func _hide_next(from: Vector3) -> void:
	var best: int = -1
	var best_m: float = -1.0
	for k: int in BOXES:
		var m: float = _boxes[k].global_position.distance_to(from)
		if not opened(k) and m > best_m:
			best_m = m
			best = k
	st()["in"] = best


func _where() -> int:
	return int(st().get("in", -1))


func _open(k: int) -> void:
	(st()["open"] as Array).append(k)
	var door: Node3D = _boxes[k].get_node("Door") as Node3D
	door.rotation = Vector3.ZERO
	door.create_tween().tween_property(door, "rotation", PropsB.door_open(k), 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	sound(["tw_fun_door", "clunk"], 0.8, -5.0)
	_unheeded = 0
	if not is_in(k == _where(), BOXES - (st()["open"] as Array).size(), PIECES - found()):
		later(0.7, func() -> void: fun.call("note", _junk(k)))
		return
	_hush()
	var piece: Node3D = PropsB.phone_part(found())
	_boxes[k].add_child(piece)
	piece.position = PropsB.locker_inside(k)
	var piece_number: int = found() + 1
	st()["found"] = piece_number
	var up: Tween = piece.create_tween()
	up.tween_interval(0.6)
	up.tween_property(piece, "position", Vector3(0, PropsB.locker_size(k).y + 0.6, 0.6), 0.9).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	up.parallel().tween_property(piece, "rotation:y", TAU, 0.9)
	up.tween_interval(1.2)
	up.tween_property(piece, "scale", Vector3.ONE * 0.05, 0.3)
	up.tween_callback(piece.queue_free)
	later(0.7, func() -> void: sound(["ding"], 0.9 + 0.1 * piece_number, -6.0))
	later(1.2, func() -> void: fun.call("note", [tr("Only the bells of a telephone. The rest of it rings somewhere else. Without them, out of spite."), tr("The dial and the box. No receiver. So who is ringing?"), tr("The receiver. That is all of it. The phone can go up on its post.")][piece_number - 1]))
	_next = 3.4
	if found() >= PIECES:
		later(3.0, _put_phone)
	else:
		_hide_next(lumi.global_position)


func _junk(k: int) -> String:
	return [tr("Eleven left gloves. No telephone."), tr("A sail, folded very well. No telephone."), tr("A loaf of bread. It has gone to stone. No telephone."), tr("A sign that says LOCKER. No telephone."),
		tr("Another, smaller chest. It is locked. It doesn't ring."), tr("A birthday cake for somebody called Stern. No telephone."), tr("An umbrella. It opens by itself. It was tired of waiting.")][k]


func _put_phone() -> void:
	if is_instance_valid(_post):
		return
	_post = put(PropsB.phone(), facing(at, fun.pad(site)))
	Props.solid(_post, Vector3(0.4, 1.9, 0.3), Vector3(0, 0.95, 0))
	if not is_done():
		sound(["thud"], 1.2, -5.0)
		Vfx.burst("dust", at, FxPalette.dust(0.3), 0.6)
	usable(_post, 2.1, func() -> String: return tr("pick up the phone"), _pick_up, func() -> bool: return not _answering)


func _pick_up() -> void:
	_answering = true
	later(1.2, func() -> void: _answering = false)
	_hush()
	sound(["click"], 0.8, -4.0)
	var lines: Array = [tr("\"At the tone it will be four in the afternoon, on a Tuesday, eleven years ago. Please hold.\""), tr("\"Your call is important to us. We are out fishing.\""),
		tr("\"Today the tide comes in, then goes out.\""), tr("\"You have no new messages. You have one old one. It is a gull.\"")]
	later(0.4, func() -> void:
		sound(["beep"], 0.9, -9.0)
		fun.call("note", lines[_heard % lines.size()])
		_heard += 1)
	if not is_done():
		later(1.0, func() -> void: host.call("finish", id, _post.global_position + _post.global_basis.y))


# --- The ringing --------------------------------------------------------------------------------------------

func _hush() -> void:
	if is_instance_valid(_voice):
		_voice.stop()
		_voice.queue_free()
	_voice = null
	_rung = 99.0


func _process(delta: float) -> void:
	if is_done() or not stands:
		return
	_t += delta
	_rung += delta
	_next -= delta
	var from: Node3D = _post if is_instance_valid(_post) else (_boxes[_where()] if _where() >= 0 and found() < PIECES else null)
	if from == null:
		return
	if _next <= 0.0 and fun.near_m(at) < 70.0:
		var about: bool = fun.near_m(at) < ABOUT_M
		_next = RING_S if about else RING_FAR_S
		if about:
			_unheeded = 0
		if fun.at_ease() and _unheeded < FAR_RINGS:
			_ring(from)
			_unheeded += 0 if about else 1
	if from != _post and not opened(_where()):  # to be seen, too
		var shiver: float = 0.022 if _rung < RING_LONG_S else 0.0
		(from.get_node("Door") as Node3D).rotation = PropsB.door_open(_where()) * (absf(sin(_t * 31.0)) * shiver)


func _ring(from: Node3D) -> void:
	var takes: Array = Audio.streams_of("tw_fun_old_phone")
	if takes.is_empty():
		takes = Audio.streams_of("phone_ring")
	_rung = 0.0
	if takes.is_empty():
		return
	_hush()
	_rung = 0.0
	_voice = AudioStreamPlayer3D.new()
	_voice.stream = takes[0]
	_voice.unit_size = 3.2
	_voice.max_distance = 60.0
	_voice.volume_db = 2.0
	_voice.bus = SoundCfg.bus_of("phone_ring")
	from.add_child(_voice)
	_voice.position = Vector3(0, 1, 0)
	_voice.play()


func demo(p: Node) -> void:
	var near: float = 99.0
	for a: Node3D in _boxes:
		for b: Node3D in _boxes:
			if a != b:
				near = minf(near, a.global_position.distance_to(b.global_position))
	p.call("say", "phone: seven boxes, the nearest two %.1f m apart" % near, _boxes.size() == BOXES and near > 2.0)
	await p.call("stand_at", at, 7.0)
	await p.call("pic", "phone_before")
	p.call("say", "phone: it rings from box %d" % _where(), await p.call("until", func() -> bool: return is_instance_valid(_voice) and _voice.playing and _voice.get_parent() == _boxes[_where()], 12.0))
	var wrong: int = range(BOXES).filter(func(k: int) -> bool: return k != _where() and not opened(k))[0]
	var had: int = found()
	await _go_to(p, wrong)
	await p.call("press")
	await p.call("seconds", 1.0)
	await p.call("pic", "phone_wrong")
	p.call("say", "phone: nothing in box %d, it rings on" % wrong, opened(wrong) and found() == had)
	for k: int in range(had, PIECES):
		var was: int = _where()
		await _go_to(p, was)
		await p.call("press")
		await p.call("seconds", 1.7)
		await p.call("pic", "phone_piece%d" % k)
		p.call("say", "phone: piece %d was in box %d, now it rings elsewhere" % [k, was], found() == k + 1 and (k == 2 or _where() != was))
	await p.call("until", func() -> bool: return is_instance_valid(_post), 8.0)
	await p.call("stand_at", at, 1.6)
	await p.call("press")
	await p.call("until", is_done, 5.0)
	await p.call("stand_at", at, 3.4)
	await p.call("pic", "phone_done")
	await p.call("pic", "phone_close", _post.global_transform * Vector3(0, 1.4, 0.1), _post.global_transform * Vector3(0.7, 1.7, 1.9))


func _go_to(p: Node, k: int) -> void:
	lumi.global_position = _boxes[k].global_transform * Vector3(0, 0.9, PropsB.locker_size(k).z * 0.5 + 0.9)
	lumi.sphere_motor.hv = Vector3.ZERO
	p.call("look_at_", _boxes[k].global_position)
	await p.call("seconds", 0.7)


func half(p: Node) -> void:
	for _step: int in 2:
		await _go_to(p, _where())
		await p.call("press")
		await p.call("seconds", 3.5)


func half_ok() -> bool:
	return found() == 2 and (st()["open"] as Array).size() == 2 and _where() >= 0 and not opened(_where()) and range(BOXES).filter(func(k: int) -> bool: return (_boxes[k].get_node("Door") as Node3D).rotation.length() > 1.0).size() == 2
