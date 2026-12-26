extends RefCounted
## The six bigger things on the way along the lamp roads, one inner class each (ochre_fun_roads.gd).

const Thing := preload("res://planet/planets/ochre/fun/ochre_fun_roads_thing.gd")
const P := preload("res://planet/planets/ochre/fun/ochre_fun_roads_props.gd")
const B := preload("res://planet/planets/ochre/fun/ochre_fun_roads_props_big.gd")


static func make(kind: String) -> Thing:
	match kind:
		"vending": return Vending.new()
		"game": return Game.new()
		"scales": return Scales.new()
		"door": return Door.new()
		"horn": return Horn.new()
		"skittles": return Skittles.new()
	return null


# --- A vending machine that has been waiting for a coin -----------------------------------------------

class Vending extends Thing:
	const COIN_AT := Vector3(0.62, 1.32, 0.46)
	const CANS: int = 5
	var _face: Label3D
	var _coin: Node3D
	var _string: Node3D
	var _busy: bool = false

	func make() -> void:
		add("vending", B.vending)
		add("vendingface", B.display, P.X(Vector3(0, 2.25, 0.42), Vector3(-6, 0, 1.2)))
		_face = P.text(self, "", P.X(Vector3(0, 2.25, 0.46), Vector3(-6, 0, 1.2)), 0.115, B.SCREEN, "semibold")
		_face.shaded = false
		_coin = Node3D.new()
		_coin.position = COIN_AT
		add_child(_coin)
		add("coin", B.coin, Transform3D.IDENTITY, _coin)
		_string = add("coinstring", _thread, P.X(Vector3(0.62, 2.04, 0.44)))
		solid(P.X(Vector3(0, 0, -0.05)), Vector3(1.3, 2.3, 0.95))
		for k: int in mini(got(), CANS):
			_stand_can(k)
		P.write(_face, words.vending_text(0 if got() < CANS else 6), 0.13, 1.0)
		if got() < CANS:
			use(Vector3(0.2, 0, 1.3), tr("%s   put the coin in"), _on_use)

	static func _thread(b: KitMesh.Builder) -> void:
		b.rod("paint:#d8d2c4", Vector3.ZERO, Vector3(0, -0.72, 0.02), 0.005, 3)

	## The cans Lumi has had stand in a row on the ground beside the machine.
	func _stand_can(k: int) -> void:
		add("can", B.can, P.X(Vector3(-0.95 - 0.15 * (k % 3), 0.09, 0.5 - 0.17 * k)))

	func near(_dt: float, at: Vector3) -> void:
		if at.length() < 9.0:
			found()

	func _on_use() -> void:
		if _busy or got() >= CANS:
			return
		_busy = true
		var n: int = got() + 1
		keep(n)
		found()
		var slot := Vector3(0.43, 1.25, 0.47)
		var t: Tween = create_tween()
		t.tween_property(_coin, "position", slot, 0.35).set_trans(Tween.TRANS_SINE)
		t.tween_property(_coin, "position:z", 0.4, 0.12)
		t.tween_callback(sound.bind("oc_coin", "ding", 1.5, -7.0, slot))
		t.tween_interval(0.5)
		t.tween_callback(func() -> void: P.write(_face, words.vending_text(n), 0.13, 1.0))
		t.tween_property(_coin, "position", slot, 0.2)  # out again, on its string
		t.tween_property(_coin, "position", COIN_AT, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_callback(sound.bind("oc_vend", "clunk", 0.8, -4.0, Vector3(0, 0.5, 0.4)))
		t.tween_callback(_can)
		t.tween_interval(1.6)
		t.tween_callback(func() -> void: _after(n))

	func _can() -> void:
		var c: MeshInstance3D = add("can", B.can, P.X(Vector3(-0.1, 0.5, 0.42), Vector3(0, 0, 90)))
		var k: int = got() - 1
		var t: Tween = c.create_tween()
		t.tween_property(c, "position", Vector3(-0.1, 0.42, 0.62), 0.3)
		t.tween_property(c, "position", Vector3(-0.3, 0.09, 0.95), 0.3).set_ease(Tween.EASE_IN)
		t.tween_property(c, "transform", P.X(Vector3(-0.95 - 0.15 * (k % 3), 0.09, 0.5 - 0.17 * k)), 0.8).set_trans(Tween.TRANS_SINE)

	func _after(n: int) -> void:
		_busy = false
		if n == 1:
			gift(20.0)
			talk("vend1", [{"juno": tr("It kept the light on for you.")}, {"lumi": tr("I don't even drink.")}])
		if n >= CANS:
			drop_uses()
			var t: Tween = create_tween()
			t.tween_interval(4.0)
			t.tween_callback(func() -> void: P.write(_face, words.vending_text(6), 0.13, 1.0))


# --- A game nobody is playing ---------------------------------------------------------------------------

class Game extends Thing:
	## [side, row, column] at the start.
	const START: Array[Array] = [[0, 7, 0], [0, 6, 3], [0, 7, 6], [0, 5, 6], [0, 4, 1], [1, 0, 1], [1, 1, 4], [1, 2, 7], [1, 0, 5], [1, 2, 1]]
	## Who moves where: [piece, row, column, piece taken or -1]. After the last one it starts again.
	const MOVES: Array[Array] = [[9, 3, 2, -1], [1, 5, 4, -1], [6, 2, 5, -1], [4, 2, 3, 9], [6, 3, 4, -1], [3, 4, 5, -1],
		[6, 5, 6, 3], [2, 6, 7, -1], [6, 6, 5, -1], [0, 6, 1, -1], [6, 7, 4, -1]]
	const HELP: int = 1  # the piece Lumi pushes when he can't help it
	var _men: Array[Node3D] = []
	var _t: float = 0.0
	var _helped: bool = false
	var _moved_unseen: bool = false
	var _near_once: bool = false
	var _note: Label3D
	var _crown: Node3D

	func make() -> void:
		add("lunchtable", B.table)
		var c: MeshInstance3D = add("gamecard", B.card, P.X(Vector3(0.05, B.TOP_Y, 0.66), Vector3(0, 8, 0)))
		_note = P.text(c, "", P.X(Vector3(0, 0.095, 0.03), Vector3(-14, 0, 0)), 0.075, P.INK, "bold", 0.38)
		for k: int in START.size():
			_men.append(add("man%d" % int(START[k][0]), B.piece.bind(int(START[k][0]))))
		_crown = add("man1", B.piece.bind(1))
		solid(P.X(Vector3.ZERO), Vector3(1.3, 0.75, 1.3))
		_lay()
		_say_card()
		_ready_use()

	func _ready_use() -> void:
		if _uses.is_empty():
			use(Vector3(0, 0, 1.0), tr("%s   help one side"), _help)

	func _say_card() -> void:
		var says: String = tr("GAME IN PROGRESS\nDON'T HELP") if part == null or not bool(part.state().get("helped", false)) else tr("WE SAID\nDON'T HELP")
		P.write(_note, says, 0.075, 0.38)

	## The board after `got()` moves.
	func _lay() -> void:
		var where: Array = board(got())
		var off: Array[int] = [0, 0]
		for k: int in _men.size():
			var side: int = START[k][0]
			var p: Vector3 = _square(where[k], side, off)
			_men[k].position = p
		_crown.visible = got() % (MOVES.size() + 1) == MOVES.size()
		_crown.position = _men[6].position + Vector3(0, 0.024, 0)

	func _square(at: Vector2i, side: int, off: Array[int]) -> Vector3:
		if at.x >= 0:
			return B.square(at.x, at.y)
		off[side] += 1
		return Vector3(-0.63 + 1.26 * side, B.TOP_Y, 0.02 + 0.11 * off[side])

	## Where every piece is after n moves; a taken one is at (-1, -1).
	static func board(n: int) -> Array:
		var out: Array = []
		for s: Array in START:
			out.append(Vector2i(int(s[1]), int(s[2])))
		for k: int in n % (MOVES.size() + 1):
			var m: Array = MOVES[k]
			out[int(m[0])] = Vector2i(int(m[1]), int(m[2]))
			if int(m[3]) >= 0:
				out[int(m[3])] = Vector2i(-1, -1)
		return out

	## A piece moves when nobody is looking: once a while, and only after Lumi has had a look at the board.
	func near(dt: float, at: Vector3) -> void:
		var d: float = at.length()
		if d < 7.0:
			found()
			if _moved_unseen and watched(Vector3(0, 0.8, 0)):
				_moved_unseen = false
				talk("game", [{"juno": tr("Did that one just move?")}, {"lumi": tr("I was looking at you.")}])
			_near_once = true
		if not _near_once or watched(Vector3(0, 0.8, 0)):
			_t = 0.0
			return
		_t += dt
		if _t > 2.5:
			_t = -20.0
			_move_unseen()

	func _move_unseen() -> void:
		_moved_unseen = true
		if _helped:  # what Lumi did is taken back
			_helped = false
			part.state()["helped"] = true
			_say_card()
			_ready_use()
		else:
			keep(got() + 1)
		_lay()
		sound("oc_piece", "click", 1.3, -12.0, Vector3(0, 0.8, 0))

	func _help() -> void:
		if _helped:
			return
		_helped = true
		drop_uses()
		found()
		var m: Node3D = _men[HELP]
		var to: Vector3 = m.position + Vector3(-B.SQ, 0, -B.SQ)
		var t: Tween = create_tween()
		t.tween_property(m, "position", (m.position + to) * 0.5 + Vector3(0, 0.12, 0), 0.25).set_trans(Tween.TRANS_SINE)
		t.tween_property(m, "position", to, 0.25).set_trans(Tween.TRANS_SINE)
		t.tween_callback(sound.bind("oc_piece", "click", 1.2, -7.0, Vector3(0, 0.8, 0)))


# --- A weighbridge that disagrees ------------------------------------------------------------------------

class Scales extends Thing:
	const WIDE: float = 1.38  # the slate, for the letters
	const READS: Array[float] = [0.82, 0.0, 0.31, 0.44, 0.97, 0.06]
	var _deck: Node3D
	var _needle: Node3D
	var _slate: Label3D
	var _v: float = 0.0
	var _speed: float = 0.0
	var _want: float = 0.0
	var _on: bool = false
	var _sat: float = 0.0
	var _told: bool = false

	func make() -> void:
		add("scales", B.scales)
		_deck = add("scalesdeck", B.deck)
		_needle = add("scalesneedle", B.needle, P.X(B.DIAL + Vector3(0, 0, 0.11)))
		_slate = P.text(self, tr("ONE AT A TIME\nTHAT MEANS YOU"), P.X(Vector3(0, 1.08, B.DIAL.z + 0.092)), 0.18, P.CHALK, "semibold")
		P.text(self, tr("TONNES"), P.X(B.DIAL + Vector3(0, -0.32, 0.1)), 0.13, P.INK)
		solid(P.X(Vector3(0, 0, B.DIAL.z - 0.05)), Vector3(1.7, 2.6, 0.3))
		_turn()
		set_process(false)

	func near(_dt: float, at: Vector3) -> void:
		set_process(at.length() < 26.0)

	func _turn() -> void:
		_needle.rotation.z = deg_to_rad(B.dial_deg(_v))

	func _process(delta: float) -> void:
		var at: Vector3 = lumi_at()
		var on: bool = absf(at.x) < B.DECK.x * 0.5 and absf(at.z) < B.DECK.y * 0.5 and at.y < 1.6
		if on != _on:
			_on = on
			_sat = 0.0
			sound("oc_scale_on" if on else "oc_scale_off", "clunk", 0.6 if on else 0.75, -6.0)
			if on:
				_told = false
				P.write(_slate, tr("HOLD STILL"), 0.18, WIDE)
				_speed += 2.6
			_want = READS[got() % READS.size()] if on else 0.0
		_deck.position.y = lerpf(_deck.position.y, -0.045 if on else 0.0, minf(1.0, delta * 9.0))
		# A tired spring: it swings well past and takes its time.
		_speed += (_want - _v) * 30.0 * delta - _speed * 2.4 * delta
		_v = clampf(_v + _speed * delta, -0.02, 1.02)
		_turn()
		if not on or _told:
			return
		_sat += delta
		if _sat > 1.9:
			_told = true
			found()
			var n: int = got() % READS.size()
			P.write(_slate, words.scales_text(n), 0.18, WIDE)
			keep(got() + 1)
			sound("oc_scale_bell", "ding", 0.8, -8.0, B.DIAL)
			if n == 0:
				gift(20.0)
				talk("scales0", [{"juno": tr("Forty-one tonnes.")}, {"lumi": tr("I had a big lunch hex.")}])
			elif n == 4:
				talk("scales4", [{"juno": tr("I float.")}])


# --- A door with nothing behind it -------------------------------------------------------------------------

class Door extends Thing:
	var _leaf: Node3D
	var _busy: bool = false
	var _open: bool = false

	func make() -> void:
		add("doorframe", B.door_frame)
		P.text(self, "7", P.X(Vector3(-0.58, 1.72, 0.124)), 0.19, P.INK)
		_leaf = add("doorleaf", B.door_leaf, P.X(Vector3(-0.49, 0, 0.0)))
		P.text(_leaf, tr("BACK IN\nFIVE MINUTES\nB SHIFT"), P.X(Vector3(B.DOOR_W * 0.5, 1.66, -0.05), Vector3(0, 180, 2)), 0.095, P.INK)
		_ask()

	func _ask() -> void:
		drop_uses()
		var words_: String = tr("%s   close it, sand gets in") if _open else (tr("%s   knock") if got() % 4 < 2 else tr("%s   open the door"))
		use(Vector3(0, 0, 1.2), words_, _on_use)

	func near(_dt: float, at: Vector3) -> void:
		if at.length() < 9.0:
			found()

	func _on_use() -> void:
		if _busy:
			return
		_busy = true
		var t: Tween = create_tween()
		if _open:
			_swing(t, 0.0)
			t.tween_callback(func() -> void: keep(got() + 1))
		elif got() % 4 == 0:
			_knock(t, [0.0, 0.28], 1.0)
			t.tween_interval(1.7)
			_knock(t, [0.0, 0.28], 0.72)  # from the other side
			t.tween_interval(0.9)
			t.tween_callback(talk.bind("door0", [{"juno": tr("There's no house.")}, {"lumi": tr("Somebody's in, though.")}]))
			t.tween_callback(func() -> void: keep(got() + 1))
		elif got() % 4 == 1:
			_knock(t, [0.0, 0.3, 0.15, 0.15, 0.3], 1.0)
			t.tween_interval(0.62)
			_knock(t, [0.0, 0.3], 0.72)
			t.tween_callback(gift.bind(20.0))
			t.tween_callback(func() -> void: keep(got() + 1))
		else:
			_swing(t, -1.9)
			t.tween_callback(talk.bind("door2", [{"lumi": tr("Just missed them.")}]))
			t.tween_callback(func() -> void: keep(got() + 1))
		t.tween_callback(set.bind("_busy", false))
		t.tween_callback(_ask)

	func _knock(t: Tween, gaps: Array, pitch: float) -> void:
		for g: float in gaps:
			if g > 0.0:
				t.tween_interval(g)
			t.tween_callback(sound.bind("oc_knock", "thunk", pitch, -5.0, Vector3(0, 1.2, 0)))
			t.tween_property(_leaf, "rotation:y", 0.012 if pitch > 0.9 else -0.012, 0.03)
			t.tween_property(_leaf, "rotation:y", 0.0, 0.05)

	func _swing(t: Tween, to: float) -> void:
		t.tween_callback(sound.bind("oc_door_creak", "groan", 1.8, -14.0, Vector3(0, 1.2, 0)))
		t.tween_property(_leaf, "rotation:y", to, 1.3).set_trans(Tween.TRANS_SINE)
		if to == 0.0:
			t.tween_callback(sound.bind("oc_door_shut", "thud", 1.2, -8.0, Vector3(0, 1.2, 0)))
		_open = to != 0.0


# --- A horn OH-7 can hear -------------------------------------------------------------------------------------

class Horn extends Thing:
	var _chain: Node3D
	var _busy: bool = false
	var _t: float = 0.0

	func make() -> void:
		add("horn", B.horn)
		_chain = add("hornchain", B.horn_chain, P.X(Vector3(0.86, 2.05, 0.0)))
		P.text(self, tr("TO THE TRUCK STOP\nONE: ON OUR WAY\nTWO: PUT COFFEE ON"), P.X(Vector3(-0.02, 1.42, 0.1), Vector3(0, 0, -1.5)), 0.135, P.INK, "bold", 0.98)
		use(Vector3(0.4, 0, 1.0), tr("%s   pull the chain"), _on_use)

	func near(dt: float, at: Vector3) -> void:
		if at.length() < 9.0:
			found()
		# After a few calls he does not wait for the next one: once, as Lumi comes by again.
		_t += dt
		if got() == 3 and at.length() < 16.0 and _t > 12.0 and not _busy:
			keep(4)
			_answer(1)
			talk("horn3", [{"lumi": tr("I didn't touch it.")}])

	func _on_use() -> void:
		if _busy:
			return
		_busy = true
		var n: int = got()
		keep(n + 1 if n < 3 else n)
		_t = 0.0
		var t: Tween = create_tween()
		t.tween_property(_chain, "position:y", 1.9, 0.12)
		t.tween_callback(sound.bind("oc_horn_near", "groan", 1.25, -3.0, Vector3(0, 2.3, 0)))
		t.tween_interval(0.5)
		t.tween_property(_chain, "position:y", 2.05, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.tween_interval(2.0)
		var times: int = [1, 2, 3][n % 3]
		for k: int in times:
			t.tween_callback(_answer.bind(times))
			t.tween_interval(1.3 if times == 1 else 0.75)
		t.tween_interval(0.6)
		t.tween_callback(_after.bind(n))
		t.tween_callback(set.bind("_busy", false))

	func _answer(times: int) -> void:
		var stop: Vector3 = part.all.land.terrain.ground(part.all.land.hub_dirs[5])
		var own: bool = Audio.has_sound("oc_horn_far")
		Audio.play_at("oc_horn_far" if own else "groan", global_position.lerp(stop, 0.12), (1.0 if times == 1 else 1.1) if own else 0.8, -4.0)

	func _after(n: int) -> void:
		match n:
			0:
				gift(20.0)
				talk("horn0", [{"juno": tr("Someone answered.")}, {"lumi": tr("He knows that horn.")}])
			1: talk("horn1", [{"juno": tr("Two. He wants coffee.")}])
			2: talk("horn2", [{"juno": tr("Three isn't on the sign.")}, {"lumi": tr("I think that one's hello.")}])


# --- Skittles, with one that won't fall ------------------------------------------------------------------------

class Skittles extends Thing:
	const WIDE: float = 0.92
	const PINS: int = 10
	var _pins: Array[Node3D] = []
	var _down := PackedByteArray()
	var _slate: Label3D
	var _late: float = 0.0

	func make() -> void:
		add("lane", B.lane)
		for k: int in PINS:
			_pins.append(add("pin", B.pin, P.X(B.pin_at(k), Vector3(0, 36.0 * k, 0))))
		_down.resize(PINS)
		_slate = P.text(self, "", P.X(Vector3(1.9, 1.38, 1.3)), 0.17, P.CHALK, "semibold")
		_score()
		set_process(false)

	func _score() -> void:
		var n: int = _down.count(1)
		P.write(_slate, words.skittle_text(n if n > 0 else -1), 0.18, WIDE)

	func near(dt: float, at: Vector3) -> void:
		var d: float = at.length()
		set_process(d < 12.0)
		var n: int = _down.count(1)
		var seen: bool = watched(Vector3(0, 0.4, -1.9))
		# The last one stands until nobody looks.
		if n == PINS - 1:
			_late = 0.0 if seen else _late + dt
			if _late > 1.5:
				_fall(_down.find(0), Vector3(0.4, 0, -1))
				sound("oc_pin", "thunk", 1.0, -5.0, Vector3(0, 0.3, -2.0))
				gift(25.0)
		elif n > 0 and d > 22.0 and not seen:  # and somebody sets them up again
			_down.fill(0)
			for k: int in PINS:
				_pins[k].transform = P.X(B.pin_at(k), Vector3(0, 36.0 * k, 0))
			_score()

	func _process(_delta: float) -> void:
		var at: Vector3 = lumi_at()
		if absf(at.y) > 1.5:
			return
		for k: int in PINS:
			if _down[k] == 0:
				var p: Vector3 = B.pin_at(k) - Vector3(at.x, 0, at.z)
				p.y = 0.0
				if p.length() < 0.72:
					_hit(k, p)

	func _hit(k: int, way: Vector3) -> void:
		if _down.count(1) >= PINS - 1:
			_wobble(k)
			return
		_fall(k, way)
		sound("oc_pin", "thunk", 1.1 + 0.05 * (k % 4), -5.0, _pins[k].position)
		# It takes the ones behind it along.
		for o: int in PINS:
			var gap: Vector3 = B.pin_at(o) - B.pin_at(k)
			if _down[o] == 0 and gap.length() < 0.66 and gap.normalized().dot(way.normalized()) > 0.55:
				get_tree().create_timer(0.13).timeout.connect(_knocked.bind(o, gap))

	func _knocked(o: int, way: Vector3) -> void:
		if _down[o] == 0:
			_hit(o, way)

	func _fall(k: int, way: Vector3) -> void:
		_down[k] = 1
		found()
		var pin: Node3D = _pins[k]
		var axis: Vector3 = Vector3.UP.cross(way.normalized()).normalized()
		if axis.length() < 0.5:
			axis = Vector3.RIGHT
		var from: Basis = pin.basis
		var at: Vector3 = pin.position
		var t: Tween = pin.create_tween()
		t.tween_method(func(a: float) -> void: pin.transform = Transform3D(Basis(axis, a) * from, at + way.normalized() * a * 0.2 + Vector3(0, a * 0.055, 0)),
			0.0, PI * 0.5, 0.45).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_score()
		if _down.count(1) == PINS - 1:
			talk("skittles9", [{"juno": tr("One left.")}, {"lumi": tr("It's proud. Leave it.")}])

	func _wobble(k: int) -> void:
		var pin: Node3D = _pins[k]
		if pin.has_meta("busy"):
			return
		pin.set_meta("busy", true)
		sound("oc_pin", "thunk", 1.5, -10.0, pin.position)
		var t: Tween = pin.create_tween()
		for a: float in [0.3, -0.24, 0.16, -0.1, 0.05, 0.0]:
			t.tween_property(pin, "rotation:x", a, 0.17).set_trans(Tween.TRANS_SINE)
		t.tween_callback(pin.remove_meta.bind("busy"))
