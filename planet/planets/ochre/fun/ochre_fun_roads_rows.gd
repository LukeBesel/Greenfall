extends RefCounted
## The running ideas of the first four lamp roads, one inner class each (ochre_fun_roads.gd; the list is in
## ochre_fun_roads_plan.gd, the other four in ochre_fun_roads_rows_far.gd). `i` is the place in the row; the last of each row is its small payoff.

const Thing := preload("res://planet/planets/ochre/fun/ochre_fun_roads_thing.gd")
const P := preload("res://planet/planets/ochre/fun/ochre_fun_roads_props.gd")
const NEAR_M: float = 24.0


static func make(kind: String) -> Thing:
	match kind:
		"sign": return Sign.new()
		"tap": return Tap.new()
		"hat": return Hat.new()
		"glove": return Glove.new()
	return null


# --- Depot to the Flats: Sam and the night shift argue about how many lamps are left ----------------

class Sign extends Thing:
	func make() -> void:
		add("sign%d" % i, P.sign_board.bind(i))
		var t: Array[String] = words.sign_text(i)
		P.text(self, t[0], P.X(Vector3(0, 1.97, 0.115)), 0.27, P.INK, "bold", 1.98)
		P.text(self, t[1], P.X(Vector3(0.05, 1.2, 0.106), Vector3(0, 0, P.sign_tilt(i))), 0.165 if last else 0.2, P.RUST, "semibold", 1.74)
		if not last:
			return
		add("ladder", P.ladder, P.X(Vector3(1.32, 0, -0.42), Vector3(-9, 0, 12)))
		add("potred", P.paint_pot.bind("paint:#992b1a"), P.X(Vector3(-1.2, 0, 0.3)))
		add("potteal", P.paint_pot.bind(P.DOOR), P.X(Vector3(-0.85, 0, 0.42), Vector3(0, 60, 0)))
		if got() > 0:
			_print()
		else:
			use(Vector3(0, 0, 0.8), tr("%s   sign it too"), _on_use)

	func _print() -> MeshInstance3D:
		return add("treads", P.tread_print, P.X(Vector3(0.84, 1.68, 0.118), Vector3(0, 0, -8)))

	func _on_use() -> void:
		if got() > 0:
			return
		keep(1)
		drop_uses()
		begin(1.0)
		var m: MeshInstance3D = _print()
		m.scale = Vector3(1, 0.05, 1)
		create_tween().tween_property(m, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_SINE)
		sound("oc_brush", "thunk", 1.2, -8.0)
		talk("signed", [{"juno": tr("That's your signature?")}, {"lumi": tr("I stayed inside the lines.")}])

	func near(_dt: float, at: Vector3) -> void:
		if at.length() < 9.0:
			found()


# --- The Flats to the spring: every tap says the next one works --------------------------------------

class Tap extends Thing:
	var _wheel: Node3D
	var _stream: Node3D
	var _busy: bool = false
	var _bottles: Array[Node3D] = []

	func make() -> void:
		add("tap%d" % i, P.tap_stand.bind(i))
		_wheel = add("tapwheel", P.tap_wheel, P.X(Vector3(0, 1.22, 0.02)))
		P.text(self, words.tap_text(i), P.X(Vector3(0, 1.62, -0.16), Vector3(0, 0, [-3, 2, 4, -2, 1, -4, 0][i % 7])), 0.15, P.INK, "bold", 0.78)
		_stream = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.016 if last else 0.006
		c.bottom_radius = 0.02 if last else 0.005
		c.height = 1.0
		c.radial_segments = 8
		c.rings = 1
		(_stream as MeshInstance3D).mesh = c
		(_stream as MeshInstance3D).material_override = P.water()
		P.slight(_stream as MeshInstance3D)
		add_child(_stream)
		_flow(1.0 if got() > 0 and i >= 5 else 0.0)
		if last:
			var s: MeshInstance3D = add("shelf", P.shelf, P.X(Vector3(1.75, 0, -0.1), Vector3(0, -12, 0)))
			var f := CylinderMesh.new()
			f.top_radius = 0.05
			f.bottom_radius = 0.047
			f.height = 0.16
			f.radial_segments = 10
			f.rings = 1
			for k: int in 12:
				@warning_ignore("integer_division")
				var up: int = k / 6
				add("bottle", P.bottle, P.X(Vector3(-0.8 + 0.32 * (k % 6), 0.475 + 0.5 * up, 0.04)), s)
				var fill := MeshInstance3D.new()
				fill.mesh = f
				fill.material_override = P.water()
				P.slight(fill)
				fill.position = Vector3(-0.8 + 0.32 * (k % 6), 0.56 + 0.5 * up, 0.04)
				fill.visible = got() > 0
				s.add_child(fill)
				_bottles.append(fill)
		if i == 4 and got() > 0:
			add("duck", P.duck, P.X(Vector3(0.36, 0, 0.42), Vector3(0, -70, 0)))
		if got() == 0:
			use(Vector3(0, 0, 0.6), tr("%s   turn the tap"), _on_use)

	func _flow(k: float) -> void:
		_stream.visible = k > 0.01
		var l: float = 0.86 * maxf(k, 0.01)
		_stream.scale = Vector3(1, l, 1)
		_stream.position = Vector3(0, 0.95 - l * 0.5, 0.205)

	func _on_use() -> void:
		if _busy or got() > 0:
			return
		_busy = true
		drop_uses()
		begin(6.0 if last else 4.5)
		keep(1)
		found()
		sound("oc_tap_turn", "servo", 0.8, -8.0)
		var t: Tween = create_tween()
		t.tween_property(_wheel, "rotation:y", 5.0, 0.7).set_trans(Tween.TRANS_SINE)
		match i:
			0:
				t.tween_callback(sound.bind("oc_pipe_groan", "groan", 1.3, -10.0))
				_shake(t)
				t.tween_callback(talk.bind("tap0", [{"lumi": tr("It's thinking about it.")}]))
			1:
				t.tween_callback(_puff)
			2:
				t.tween_interval(0.4)
				t.tween_callback(_drop.bind("bolt"))
			3:
				t.tween_interval(2.6)  # long enough to turn away
				t.tween_callback(_drop.bind("drop"))
				t.tween_interval(1.0)
				t.tween_callback(talk.bind("tap3", [{"juno": tr("That was a drop.")}, {"lumi": tr("Write it down.")}]))
			4:
				t.tween_callback(sound.bind("oc_pipe_groan", "groan", 1.5, -12.0))
				_shake(t)
				t.tween_callback(_drop.bind("duck"))
				t.tween_interval(1.2)
				t.tween_callback(talk.bind("tap4", [{"juno": tr("How long was he in there?")}, {"lumi": tr("Don't ask him now.")}]))
			5:
				t.tween_method(_flow, 0.0, 1.0, 0.8)
				t.tween_callback(sound.bind("oc_trickle", "steam", 1.7, -20.0))
			_:
				_shake(t)
				t.tween_method(_flow, 0.0, 1.0, 0.35)
				t.tween_callback(sound.bind("oc_water_run", "steam", 0.9, -14.0))
				t.tween_interval(0.5)
				for k: int in _bottles.size():
					t.tween_callback(_fill.bind(k))
					t.tween_interval(0.26)
				t.tween_callback(talk.bind("tap6", [{"lumi": tr("Every bottle, Sam.")}]))

	func _shake(t: Tween) -> void:
		for k: int in 8:
			t.tween_property(self, "rotation:z", rotation.z + (0.018 if k % 2 == 0 else -0.018), 0.07)
		t.tween_property(self, "rotation:z", rotation.z, 0.07)

	func _puff() -> void:
		Vfx.burst("dust", to_global(Vector3(0, 0.9, 0.3)), Color(0.8, 0.6, 0.42), 0.5)
		sound("oc_tap_cough", "whoosh", 1.4, -10.0)

	func _drop(what: String) -> void:
		var n: Node3D
		if what == "duck":
			n = add("duck", P.duck, P.X(Vector3(0, 0.9, 0.24)))
		else:
			n = add("tapbolt" if what == "bolt" else "tapdrop", _bolt if what == "bolt" else _bead, P.X(Vector3(0, 0.93, 0.21)))
		var t: Tween = n.create_tween()
		t.tween_property(n, "position:y", 0.12, 0.38).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		if what == "duck":  # he does not stay in the bucket
			t.tween_callback(sound.bind("rubber_duck", "rubber_duck", 1.0, -6.0))
			t.tween_property(n, "position", Vector3(0.3, 0.5, 0.38), 0.22).set_trans(Tween.TRANS_SINE)
			t.tween_property(n, "position", Vector3(0.36, 0.0, 0.42), 0.2).set_ease(Tween.EASE_IN)
			t.tween_property(n, "rotation:y", -1.2, 0.4)
		else:
			t.tween_callback(sound.bind("oc_bucket_" + what, "clunk" if what == "bolt" else "tick", 1.4, -7.0))
			t.tween_callback(n.queue_free)

	static func _bolt(b: KitMesh.Builder) -> void:
		b.cyl("steel", 0.03, 0.02, P.X(Vector3.ZERO), 0.004, 6)
		b.cyl("steel", 0.014, 0.08, P.X(Vector3(0, -0.07, 0)), 0.002, 8)

	static func _bead(b: KitMesh.Builder) -> void:
		b.cyl("paint:#5fa9b0", 0.012, 0.03, P.X(Vector3.ZERO), 0.01, 8)

	func _fill(k: int) -> void:
		var f: Node3D = _bottles[k]
		f.visible = true
		f.scale.y = 0.05
		f.create_tween().tween_property(f, "scale:y", 1.0, 0.3)
		sound("oc_bottle", "ding", 0.7 + 0.06 * k, -14.0)


# --- The spring to Slag Dunes: B shift's hats look round ----------------------------------------------

class Hat extends Thing:
	const ROWS: Array[Array] = [[0], [1], [4, 2], [3], [5, 0, 6], [2, 7], [1, 3, 5], [0, 1, 2, 3, 4, 5, 6, 7]]
	var _hats: Array[Node3D] = []
	var _n: int = 0
	var _bow: float = 0.0
	var _bowed: bool = false
	var _live: bool = false

	func make() -> void:
		var kinds: Array = ROWS[i % ROWS.size()]
		_n = 9 if last else kinds.size()
		add("hatposts%d" % _n, P.hat_posts.bind(_n))
		for k: int in kinds.size():
			_hat(int(kinds[k]), k)
		set_process(false)
		if not last:
			return
		if got() > 0:
			_hat(0, 8)
		else:
			var crate: MeshInstance3D = add("hatcrate", _crate, P.X(Vector3(2.15, 0, 0.5), Vector3(0, -20, 0)))
			var spare: MeshInstance3D = add("hat0", P.hat.bind(0), P.X(Vector3(0, 0.42, 0)), crate)
			use(Vector3(1.6, 0, 1.2), tr("%s   fill the last place"), _on_use.bind(spare), 3.6)

	static func _crate(b: KitMesh.Builder) -> void:
		KitProps.crate(b, P.X(Vector3.ZERO), Vector3(0.6, 0.42, 0.5), "paint:#c8743a")

	func _hat(kind: int, k: int) -> void:
		var h: MeshInstance3D = add("hat%d" % kind, P.hat.bind(kind), P.X(P.hat_at(_n, k), Vector3(0, 150.0 + 40.0 * k, 0)))
		_hats.append(h)

	func near(_dt: float, at: Vector3) -> void:
		_live = at.length() < NEAR_M
		set_process(_live)
		if at.length() < 9.0:
			found()
			if i == 0:
				talk("hat0", [{"juno": tr("They turn with the wind.")}, {"lumi": tr("There's no wind.")}])
			if last and got() > 0 and not _bowed and begin(3.0):
				_nod()

	## Whom each hat looks at: Lumi mostly. One of three watches his neighbour, and the last three see
	## something behind Lumi.
	func aim(k: int, at: Vector3) -> Vector3:
		if i == 4 and k == 1:
			return P.hat_at(_n, 2)
		if i == 6:
			return at + (at - P.hat_at(_n, k)).normalized() * 0.1 if at.length() > 8.0 else at.rotated(Vector3.UP, 1.1) * 3.0
		return at

	func _process(delta: float) -> void:
		var at: Vector3 = lumi_at()
		for k: int in _hats.size():
			var h: Node3D = _hats[k]
			var to: Vector3 = aim(k, at) - h.position
			var slow: float = 1.6 + 0.5 * float((k * 3 + i) % 4)
			h.rotation.y = lerp_angle(h.rotation.y, atan2(to.x, to.z), minf(1.0, delta * slow))
			h.rotation.x = 0.0
			if _bow > 0.0:
				var w: float = clampf(_bow * 1.6 - k * 0.22, 0.0, 1.0)
				h.rotation.x = sin(w * PI) * 0.42

	func _on_use(spare: Node3D) -> void:
		if got() > 0:
			return
		keep(1)
		drop_uses()
		begin(5.0)
		var from: Vector3 = to_local(spare.global_position)
		spare.queue_free()
		_hat(0, 8)
		var h: Node3D = _hats[_hats.size() - 1]
		var to: Vector3 = h.position
		h.position = from
		var t: Tween = create_tween()
		t.tween_property(h, "position", to + Vector3(0, 0.35, 0), 0.6).set_trans(Tween.TRANS_SINE)
		t.tween_property(h, "position", to, 0.18).set_ease(Tween.EASE_IN)
		t.tween_callback(sound.bind("oc_hat_on", "thunk", 1.1, -7.0, to))
		t.tween_interval(0.7)
		t.tween_callback(_nod)
		t.tween_interval(1.8)
		t.tween_callback(talk.bind("hat7", [{"juno": tr("B shift. All of them.")}, {"lumi": tr("One of them is a saucepan.")}]))

	func _nod() -> void:
		_bowed = true
		var t: Tween = create_tween()
		t.tween_property(self, "_bow", 1.9, 2.6).from(0.01)
		t.tween_property(self, "_bow", 0.0, 0.0)


# --- Slag Dunes to the wheel: lost gloves with opinions ------------------------------------------------

class Glove extends Thing:
	## Thumb and four fingers for each: open, pointing, pointing, thumb up, stop, high five.
	const CURLS: Array[Array] = [[0.1, 0.0, 0.0, 0.0, 0.1], [0.9, 0.0, 1.0, 1.0, 1.0], [0.9, 0.0, 1.0, 1.0, 1.0],
		[0.0, 1.0, 1.0, 1.0, 1.0], [0.2, 0.0, 0.0, 0.0, 0.0], [0.0, 0.0, 0.0, 0.0, 0.0]]
	const COLS: Array[String] = ["paint:#c8a05a", "paint:#a9764a", "paint:#7d8a4a", "paint:#c8743a", "paint:#5f7f8a", "paint:#c8a05a"]
	const HIGH: float = 1.35
	const SECS: Array[float] = [4.6, 0.8, 2.2, 0.8, 4.6, 0.0, 9.4]  # how long each is busy when Lumi comes
	var _hands: Array[Node3D] = []
	var _on: bool = false
	var _seen: bool = false
	var _t: float = 0.0
	var _beat: int = 0
	var _knocked: float = 0.0

	func make() -> void:
		set_process(false)
		if last:
			for k: int in 6:
				var x: float = -1.05 + 0.42 * k
				@warning_ignore("integer_division")
				var y: float = 1.0 + 0.28 * ((k / 2) % 2)
				add("glovestake%d" % int(y * 100.0), P.stake.bind(y), P.X(Vector3(x, 0, 0)))
				var h: MeshInstance3D = add("clap%d" % (k % 2), P.glove.bind(CURLS[4], COLS[(k % 2) * 3], 1.0), P.X(Vector3(x, y, 0), Vector3(0, 90.0 if k % 2 == 0 else -90.0, 0)))
				_hands.append(h)
			return
		add("glovestake%d" % int(HIGH * 100.0), P.stake.bind(HIGH))
		_hands.append(add("glove%d" % i, P.glove.bind(CURLS[i], COLS[i], 1.0), P.X(Vector3(0, HIGH, 0))))
		if i == 0:
			add("gloveplate", _tag)
			P.text(self, tr("GLOVES FOUND: 31\nALL LEFT"), P.X(Vector3(0, 0.88, 0.085)), 0.13, P.INK, "bold", 0.92)
		_pose(0.0)
		if i == 5:
			use(Vector3(0, 0, 0.7), tr("%s   high five"), _five)

	static func _tag(b: KitMesh.Builder) -> void:
		b.box(P.CREAM, Vector3(1.0, 0.36, 0.03), P.X(Vector3(0, 0.88, 0.06)), 0.008)

	## Pointing gloves lie on their side along the road; `k`: 0 at rest, 1 when it has noticed Lumi.
	func _pose(k: float) -> void:
		var h: Node3D = _hands[0]
		var on: float = float(spot.get("ahead", 1.0))  # the way on is to this side (+X or -X)
		match i:
			1: h.rotation = Vector3(0, 0, -on * PI * 0.5 * lerpf(0.5, 1.0, k))
			2: h.rotation = Vector3(0, PI * k, on * PI * 0.5)  # points back, then thinks better of it
			3: h.position.y = HIGH - 0.34 * (1.0 - k)
			4: h.rotation = Vector3(lerpf(1.2, 0.0, k), 0, 0)

	func near(_dt: float, at: Vector3) -> void:
		var d: float = at.length()
		if d < 9.0:
			found()
		if d < (13.0 if i != 4 else 10.0) and not _on and (i == 5 or begin(SECS[i])):
			_on = true
			_t = 0.0
			_beat = 0
			set_process(i == 0 or last)
			if i in [1, 2, 3, 4]:
				var t: Tween = create_tween()
				t.tween_interval(1.1 if i == 2 else 0.1)
				t.tween_method(_pose, 0.0, 1.0, 1.0 if i == 2 else 0.6).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				if i == 4 and not _seen:  # stop. Well, go on then.
					t.tween_interval(3.0)
					t.tween_method(_pose, 1.0, 0.0, 0.9).set_trans(Tween.TRANS_SINE)
				sound("oc_glove", "servo", 1.5, -16.0)
			if i == 2:
				talk("glove2", [{"juno": tr("Even the glove got lost.")}])
			_seen = true
		elif d > 34.0 and _on:
			_on = false
			set_process(false)
			if i in [1, 2, 3, 4]:
				_pose(0.0)

	func _process(delta: float) -> void:
		_t += delta
		if not last:
			_hands[0].rotation.z = sin(_t * 5.0) * 0.34 * clampf(4.5 - _t, 0.0, 1.0)
			set_process(_t < SECS[0])
			return
		# Applause: three pairs, none of them together, dying away one pair after the other.
		for pair: int in 3:
			var rate: float = [6.6, 5.4, 7.6][pair]
			var gone: float = clampf(5.0 + 1.6 * pair - _t, 0.0, 1.0)
			var s: float = absf(sin(_t * rate * 0.5 + pair)) * 0.13 * gone + (1.0 - gone) * 0.1
			for side: int in 2:
				var h: Node3D = _hands[pair * 2 + side]
				h.position.x = -0.84 + 0.84 * pair + (-1.0 if side == 0 else 1.0) * (0.085 + s)
		if int(_t * 5.4 / PI) != _beat and _t < 7.6:
			_beat = int(_t * 5.4 / PI)
			sound("oc_glove_clap", "thud", 1.7 + 0.1 * (_beat % 3), -17.0 - _t)
			if _beat == 4:
				talk("glove6", [{"lumi": tr("I only drove here.")}])
		set_process(_t < SECS[6])

	func _five() -> void:
		if _knocked > 0.0:
			return
		_knocked = 1.0
		begin(1.5)
		found()
		sound("oc_glove_clap", "thud", 1.5, -6.0, Vector3(0, HIGH, 0))
		var h: Node3D = _hands[0]
		var t: Tween = create_tween()
		t.tween_property(h, "rotation:x", -1.0, 0.09)
		t.tween_property(h, "rotation:x", 0.0, 1.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		t.tween_property(self, "_knocked", 0.0, 0.0)
		keep(got() + 1)
		if got() == 1:
			talk("glove5", [{"lumi": tr("Firm.")}])
