extends RefCounted
## The running ideas of the last four lamp roads (see ochre_fun_roads_rows.gd).

const Thing := preload("res://planet/planets/ochre/fun/ochre_fun_roads_thing.gd")
const P := preload("res://planet/planets/ochre/fun/ochre_fun_roads_props.gd")


static func make(kind: String) -> Thing:
	match kind:
		"count": return Counter.new()
		"strip": return Strip.new()
		"rain": return Rain.new()
		"blank": return Blank.new()
	return null


# --- Slag Dunes to Bench Cut: Sam counts them twice -----------------------------------------------------

class Counter extends Thing:
	var _wheels: Array[Node3D] = []
	var _arm: Node3D
	var _flag: Node3D
	var _ready_again: bool = true

	func make() -> void:
		add("counter", P.counter.bind(i % 3))
		P.text(self, words.count_text(i), P.X(Vector3(0, 1.05, 0.036)), 0.17, P.CHALK, "semibold", 0.7)
		for k: int in 3:
			var w := Node3D.new()
			w.position = Vector3(-0.22 + 0.22 * k, 1.61, 0.05)
			add_child(w)
			add("digitwheel", P.digit_wheel, Transform3D.IDENTITY, w)
			for d: int in 10:  # ten figures round the rim; only the front one shows through the slot
				var a: float = TAU * d / 10.0
				var l: Label3D = P.text(w, str(d), Transform3D(Basis(Vector3.RIGHT, -a), Basis(Vector3.RIGHT, -a) * Vector3(0, 0, 0.134)), 0.1, P.INK)
				l.visibility_range_end = 40.0
				l.set_meta("turn", a)
			_wheels.append(w)
		_show(float(Plan.COUNTS[i % Plan.COUNTS.size()] + (1 if last and got() > 0 else 0)))
		_arm = add("feeler", P.feeler, P.X(Vector3(0.42, 1.72, 0.05), Vector3(0, -40, 0)))
		if last:
			_flag = add("lateflag", P.late_flag, P.X(Vector3(0.0, 1.86, -0.06), Vector3(0, 0, 0)))
			P.text(_flag, tr("LATE"), P.X(Vector3(0, 0.46, 0.019)), 0.22, P.CHALK)
			_flag.rotation.x = 0.0 if got() > 0 else -1.62

	func _show(n: float) -> void:
		var at: float = n
		for k: int in [2, 1, 0]:
			_wheels[k].rotation.x = TAU * fposmod(at, 10.0) / 10.0
			for l: Node in _wheels[k].get_children():  # those at the back are not drawn
				if l is Label3D:
					(l as Label3D).visible = cos(_wheels[k].rotation.x - float(l.get_meta("turn"))) > 0.3
			at = floorf(at / 10.0)

	func near(_dt: float, at: Vector3) -> void:
		if at.length() > 13.0:
			_ready_again = true
		elif at.length() < 9.0 and _ready_again and begin(3.4 if last and got() == 0 else 1.4):  # wherever on the road he drives
			_ready_again = false
			_tick()

	## Lumi brushed past. The old ones are full of dust and fall back; the one at the end is not.
	func _tick() -> void:
		found()
		var n: float = float(Plan.COUNTS[i % Plan.COUNTS.size()])
		_arm.create_tween().tween_property(_arm, "rotation:y", deg_to_rad(-40.0), 1.4).from(deg_to_rad(35.0)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		sound("oc_counter", "click", 0.8, -5.0, Vector3(0, 1.6, 0))
		if last and got() > 0:
			return
		var t: Tween = create_tween()
		if not last:
			t.tween_method(_show, n, n + 0.42, 0.25)
			t.tween_method(_show, n + 0.42, n, 0.5).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			if i == 5:
				t.tween_callback(talk.bind("count5", [{"juno": tr("How small?")}, {"lumi": tr("He doesn't say. He sounds fond of it.")}]))
			return
		keep(1)
		t.tween_method(_show, n, n + 1.0, 0.9).set_trans(Tween.TRANS_BACK)
		t.tween_interval(0.5)
		t.tween_property(_flag, "rotation:x", 0.0, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		t.parallel().tween_callback(sound.bind("oc_flag_up", "ding", 0.9, -8.0, Vector3(0, 2.2, 0)))
		t.tween_interval(0.8)
		t.tween_callback(talk.bind("count7", [{"juno": tr("Only by a few years.")}]))


# --- The depot to OH-7: a song in the road ---------------------------------------------------------------

class Strip extends Thing:
	const GAP_M: float = 1.7
	var _bars: Array[Node3D] = []
	var _was := PackedFloat32Array()
	var _played: int = 0

	func make() -> void:
		var t: String = words.strip_text(i)
		add("plate%d" % (1 if last else 0), P.plate.bind(2.0 if last else 1.3))
		P.text(self, t, P.X(Vector3(0, 1.22, 0.05)), 0.16, P.INK, "bold", 1.78 if last else 1.12)
		var song: Array = Plan.SONG[i % Plan.SONG.size()]
		var places: Array = spot.get("bars", [])
		for k: int in song.size():
			var note: int = song[k]
			var col: String = P.RIG if k % 2 == 0 else P.CREAM
			var bent: bool = i == 3 and note == 6
			var b: MeshInstance3D = add("bar%d%s%s" % [note, "y" if k % 2 == 0 else "w", "b" if bent else ""], P.bar.bind(2.5 - 0.055 * note, col, bent))
			if part != null and k < places.size():
				b.global_transform = _on_road(places[k])
			else:
				b.position = Vector3(0, 0, 2.0 + GAP_M * k)
			_bars.append(b)
			_was.append(0.0)
		set_process(false)

	## places[k] = [direction, the way on]: lies in the ruts of the road as it is drawn.
	func _on_road(place: Array) -> Transform3D:
		var xf: Transform3D = part.ground_xf(place[0], place[1])
		var r: Vector3 = part.all.land.mesh_ground((xf.origin + xf.basis.x * 2.2).normalized())
		var l: Vector3 = part.all.land.mesh_ground((xf.origin - xf.basis.x * 2.2).normalized())
		var x: Vector3 = (r - l).normalized()
		var mid: Vector3 = part.all.land.mesh_ground(place[0])
		# As high as OchreHinter._strip lays the road over a ridge, or the sand would swallow the bar.
		var lift: float = 0.08 + maxf(0.0, ((l + r) * 0.5 - mid).dot(xf.basis.y))
		return Transform3D(Basis(x, xf.basis.z.cross(x).normalized(), xf.basis.z).orthonormalized(), mid + xf.basis.y * lift)

	func near(_dt: float, at: Vector3) -> void:
		var on: bool = at.length() < 30.0
		if not on:
			_played = 0
			_was.fill(0.0)
		set_process(on)

	func _process(_delta: float) -> void:
		if part == null:
			return
		var lumi: Vector3 = part.all.land.focus.global_position
		for k: int in _bars.size():
			var q: Vector3 = _bars[k].global_transform.affine_inverse() * lumi
			var s: float = signf(q.z)
			if _was[k] != 0.0 and s != _was[k] and absf(q.x) < 3.1 and absf(q.z) < 1.2 and absf(q.y) < 1.4:
				_ring(k)
			_was[k] = s

	func _ring(k: int) -> void:
		var note: int = Plan.SONG[i % Plan.SONG.size()][k]
		sound("oc_road_bar", "chime", pow(2.0, (note - 5) / 12.0), -5.0, to_local(_bars[k].global_position))
		var b: Node3D = _bars[k]
		var y: Vector3 = b.position
		var t: Tween = b.create_tween()
		t.tween_property(b, "position", y - b.basis.y * 0.03, 0.05)
		t.tween_property(b, "position", y, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_played += 1
		if _played < _bars.size() - 1:
			return
		_played = -99
		found()
		if i == 3:
			talk("strip3", [{"lumi": tr("Sam's note. Definitely Sam's.")}])
		if last:
			var u: Tween = create_tween()
			u.tween_interval(1.5)
			u.tween_callback(_home)

	## The note the song has been waiting for, from the truck stop. While something else is on it waits a little more.
	func _home(tries: int = 8) -> void:
		if not begin(4.0):
			if tries > 0:
				create_tween().tween_callback(_home.bind(tries - 1)).set_delay(2.0)
			return
		var stop: Vector3 = part.all.land.terrain.ground(part.all.land.hub_dirs[5])
		var own: bool = Audio.has_sound("oc_horn_far")
		Audio.play_at("oc_horn_far" if own else "groan", global_position.lerp(stop, 0.15), 1.0 if own else 0.75, -5.0)
		if got() == 0:
			keep(1)
			talk("strip8", [{"juno": tr("He knew the last note.")}, {"lumi": tr("He's been holding it for years.")}])


# --- The Flats to Mirror Field: Sam waits for rain ---------------------------------------------------------

class Rain extends Thing:
	var _cloths: Array[Node3D] = []
	var _open: bool = false
	var _can: Node3D
	var _drops: CPUParticles3D
	var _busy: bool = false

	func make() -> void:
		add("gauge%d" % (i % 3), P.gauge.bind(i % 3))
		P.text(self, words.rain_text(i), P.X(Vector3(-0.45, 1.0, 0.106)), 0.15, P.CHALK, "semibold", 0.72)
		if i == 4:  # the cook's own
			_umbrella(Vector3(0.55, 0.62, -0.1), 4, 0.0)
			_umbrella(Vector3(1.4, 0.0, 0.1), 0, -9.0)
		elif i == 7:
			_umbrella(Vector3(0.62, 0.1, 0.2), 7, -74.0)  # given up, lying down
		elif not last:
			_umbrella(Vector3(0.55, 0.62, -0.1), i, 0.0)
		if i == 6:
			add("gaugebolt", _bolt, P.X(Vector3(-0.45, 1.45, 0.11), Vector3(0, 0, 14)))
		if not last:
			_set_open(0.0)
			return
		for k: int in 3:
			_umbrella([Vector3(0.55, 0.62, -0.1), Vector3(1.2, 0.0, -0.95), Vector3(1.5, 0.0, 0.7)][k], [0, 2, 3][k], [0.0, 7.0, -8.0][k])
		var level := MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.045
		c.bottom_radius = 0.045
		c.height = 0.05
		c.radial_segments = 10
		level.mesh = c
		level.material_override = P.water()
		level.position = Vector3(-0.45, 1.455, 0.11)
		add_child(level)
		add("star", _star, P.X(Vector3(-0.12, 1.23, 0.112), Vector3(0, 0, 10)))
		add("rainbeam", P.rain_beam)
		_can = add("wateringcan", P.watering_can, P.X(Vector3(1.45, 2.86, -0.5), Vector3(0, -50, 0)))
		_drops = CPUParticles3D.new()
		_drops.emitting = false
		_drops.amount = 60
		_drops.lifetime = 0.75
		_drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		_drops.emission_sphere_radius = 0.16
		_drops.direction = Vector3(0, -1, 0)
		_drops.spread = 16.0
		_drops.initial_velocity_min = 0.6
		_drops.initial_velocity_max = 1.4
		_drops.gravity = Vector3.ZERO  # set along the planet's own down in _pull
		var drop := CylinderMesh.new()
		drop.top_radius = 0.004
		drop.bottom_radius = 0.008
		drop.height = 0.07
		drop.radial_segments = 5
		drop.rings = 1
		drop.material = P.water()
		_drops.mesh = drop
		_drops.position = Vector3(1.15, 2.72, -0.12)
		_drops.local_coords = true
		add_child(_drops)
		_set_open(0.0)
		use(Vector3(1.4, 0, 0.7), tr("%s   pull for rain"), _pull, 3.4)

	static func _bolt(b: KitMesh.Builder) -> void:
		b.cyl("steel", 0.026, 0.018, P.X(Vector3(0, 0.1, 0)), 0.003, 6)
		b.cyl("steel", 0.013, 0.1, P.X(Vector3.ZERO), 0.002, 8)

	static func _star(b: KitMesh.Builder) -> void:
		for k: int in 5:
			var a: float = 72.0 * k
			b.box("paint:#e9b21a", Vector3(0.03, 0.09, 0.006), P.X(Vector3(-sin(deg_to_rad(a)), cos(deg_to_rad(a)), 0) * 0.045, Vector3(0, 0, a)), 0.0)

	func _umbrella(at: Vector3, look: int, lean: float) -> void:
		var stick: MeshInstance3D = add("umbrellastick", P.umbrella_stick, P.X(at, Vector3(lean * 0.4, 25.0 * look, lean)))
		_cloths.append(add("umbrella%d" % look, P.umbrella_cloth.bind(look), P.X(Vector3(0, 1.68, 0)), stick))

	func _set_open(k: float) -> void:
		for c: Node3D in _cloths:
			c.scale = Vector3(lerpf(0.13, 1.0, k), lerpf(1.9, 1.0, k), lerpf(0.13, 1.0, k))

	func near(_dt: float, at: Vector3) -> void:
		var d: float = at.length()
		if d < 12.0 and not _open and begin(3.0 if i == 7 else 1.0):
			_open = true
			found()
			var t: Tween = create_tween()
			if i == 7:  # this one takes some persuading
				t.tween_method(_set_open, 0.0, 0.35, 0.9)
				t.tween_method(_set_open, 0.35, 0.12, 1.2)
				t.tween_method(_set_open, 0.12, 0.8, 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			else:
				t.tween_method(_set_open, 0.0, 1.0, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			sound("oc_umbrella", "whoosh", 1.5, -13.0)
			if i == 0:
				talk("rain0", [{"juno": tr("It's very sunny, though.")}, {"lumi": tr("That's how you know it's ready.")}])
		elif d > 45.0 and _open:
			_open = false
			_set_open(0.0)

	func _pull() -> void:
		if _busy:
			return
		_busy = true
		begin(6.5)
		sound("oc_chain", "click", 0.7, -6.0)
		_drops.gravity = Vector3(0, -9.0, 0)
		var t: Tween = create_tween()
		t.tween_property(_can, "rotation:z", 0.75, 0.7).set_trans(Tween.TRANS_SINE)
		t.tween_callback(_drops.set_emitting.bind(true))
		t.tween_callback(sound.bind("oc_small_rain", "steam", 1.8, -19.0))
		t.tween_interval(4.2)
		t.tween_callback(_drops.set_emitting.bind(false))
		t.tween_property(_can, "rotation:z", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
		t.tween_callback(set.bind("_busy", false))
		if got() == 0:
			keep(1)
			t.tween_callback(talk.bind("rain8", [{"lumi": tr("Four millimetres. At least.")}]))


# --- Mirror Field to OH-7: the signs Sam never wrote ---------------------------------------------------------

class Blank extends Thing:
	## Lumi's pictures, a dab at a time: [colour, x, y, wide, high, turned, round].
	const SUN: Array[Array] = [["#e9a21a", -0.2, 0.0, 0.42, 0.42, 0.0, true], ["#d9541e", 0.36, -0.12, 0.24, 0.24, 0.0, true], ["#e9a21a", -0.2, 0.31, 0.05, 0.12, 0.0, false], ["#e9a21a", -0.51, 0.0, 0.12, 0.05, 0.0, false], ["#e9a21a", -0.42, 0.22, 0.05, 0.12, 45.0, false], ["#e9a21a", 0.02, 0.22, 0.05, 0.12, -45.0, false], ["#8a5a34", 0.0, -0.36, 1.2, 0.06, 1.0, false]]
	const LAMP: Array[Array] = [["#4a4640", -0.12, -0.08, 0.06, 0.74, 0.0, false], ["#4a4640", 0.05, 0.31, 0.36, 0.05, 4.0, false], ["#f0b83a", 0.2, 0.16, 0.24, 0.24, 0.0, true], ["#f6dc94", 0.2, 0.16, 0.12, 0.12, 0.0, true], ["#8a5a34", 0.0, -0.44, 1.1, 0.05, -1.0, false]]
	const TRUCK: Array[Array] = [["#d99a1c", -0.14, 0.06, 0.72, 0.28, 3.0, false], ["#d99a1c", 0.38, 0.02, 0.24, 0.36, 0.0, false], ["#7fb0a8", 0.41, 0.1, 0.13, 0.12, 0.0, false], ["#2a2420", -0.32, -0.2, 0.28, 0.28, 0.0, true], ["#2a2420", 0.3, -0.2, 0.28, 0.28, 0.0, true], ["#d8d2c4", -0.32, -0.2, 0.1, 0.1, 0.0, true], ["#d8d2c4", 0.3, -0.2, 0.1, 0.1, 0.0, true]]
	const FLOWER: Array[Array] = [["#5f8a45", 0.0, -0.2, 0.05, 0.46, 3.0, false], ["#5f8a45", 0.12, -0.24, 0.22, 0.08, 30.0, true], ["#e86a3a", 0.0, 0.29, 0.17, 0.17, 0.0, true], ["#e86a3a", 0.13, 0.19, 0.17, 0.17, 0.0, true], ["#e86a3a", 0.08, 0.04, 0.17, 0.17, 0.0, true], ["#e86a3a", -0.08, 0.04, 0.17, 0.17, 0.0, true], ["#e86a3a", -0.13, 0.19, 0.17, 0.17, 0.0, true], ["#f0c84a", 0.0, 0.15, 0.14, 0.14, 0.0, true]]
	const BOOT: Array[Array] = [["#6b4a2e", -0.1, 0.1, 0.24, 0.5, 0.0, false], ["#6b4a2e", 0.08, -0.14, 0.56, 0.2, 0.0, false], ["#6b4a2e", 0.32, -0.12, 0.2, 0.18, 0.0, true], ["#2a2420", 0.08, -0.27, 0.62, 0.06, 0.0, false], ["#d8d2c4", 0.0, 0.02, 0.14, 0.03, 14.0, false], ["#d8d2c4", 0.0, 0.12, 0.14, 0.03, 14.0, false]]
	const US: Array[Array] = [["#d8d2c4", -0.22, -0.12, 0.4, 0.36, 0.0, false], ["#2f7f7c", -0.22, -0.06, 0.28, 0.14, 0.0, false], ["#2a2420", -0.22, -0.34, 0.46, 0.1, 0.0, false], ["#f0b83a", 0.34, 0.16, 0.26, 0.26, 0.0, true], ["#2a2420", 0.34, 0.32, 0.14, 0.05, 0.0, false], ["#f6dc94", 0.34, 0.16, 0.12, 0.12, 0.0, true]]
	const PICTURES: Array[Array] = [SUN, BOOT, LAMP, FLOWER, TRUCK, US]
	const MIDDLE := Vector3(0, 1.66, 0.118)
	var _sheet: Node3D

	func make() -> void:
		add("blank%d" % (i % 2), P.blank_board.bind(i % 2))
		if last:
			P.text(self, tr("THIS ROAD WASN'T FINISHED.\nIF IT IS NOW, THAT WAS YOU.\nTHANKS. THE KETTLE IS IN\nTHE TRUCK.   S. OKAFOR"), P.X(MIDDLE), 0.18, P.INK, "bold", 1.6)
			if got() == 0:
				_sheet = add("dustsheet", P.dust_sheet, P.X(Vector3(0, 2.32, 0.2)))
				use(Vector3(0, 0, 0.9), tr("%s   pull the sheet off"), _pull)
			return
		add("pot%d" % (i % 3), P.paint_pot.bind(["paint:#e9a21a", "paint:#d9541e", "paint:#2f7f7c"][i % 3]), P.X(Vector3(1.05, 0.33, 0.35), Vector3(0, 40, 0)))
		if got() > 0:
			_paint(false)
		else:
			P.text(self, tr("text to follow"), P.X(Vector3(-0.45, 1.98, 0.112), Vector3(0, 0, -2)), 0.12, Color(0.3, 0.24, 0.18), "medium").name = "Pencil"
			use(Vector3(0, 0, 0.9), tr("%s   paint something"), _on_use)

	func near(_dt: float, at: Vector3) -> void:
		if at.length() < 9.0:
			found()
			if i == 0 and got() == 0:
				talk("blank0", [{"juno": tr("He never got this far.")}, {"lumi": tr("He left the brush, though.")}])

	func _paint(slow: bool) -> void:
		var pic: Array = PICTURES[i % PICTURES.size()]
		var t: Tween = create_tween() if slow else null
		for k: int in pic.size():
			var d: Array = pic[k]
			var size := Vector2(float(d[3]), float(d[4]))
			var m: MeshInstance3D = add("dab%d_%d" % [i, k], P.dab.bind(str(d[0]), size, bool(d[6])), P.X(MIDDLE + Vector3(float(d[1]), float(d[2]), 0.0025 * k), Vector3(0, 0, float(d[5]))))
			if slow:
				m.scale = Vector3(0.02, 0.6, 1)
				m.visible = false
				t.tween_callback(m.show)
				t.tween_callback(sound.bind("oc_brush", "thunk", 1.3 + 0.05 * k, -13.0))
				t.tween_property(m, "scale", Vector3.ONE, 0.32).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		if slow:
			match i:
				1: t.tween_callback(talk.bind("blank1", [{"juno": tr("Is that a map?")}, {"lumi": tr("It's a boot.")}, {"juno": tr("It's a very good boot.")}]))
				5: t.tween_callback(talk.bind("blank5", [{"juno": tr("I'm bigger than that.")}, {"lumi": tr("It's to scale.")}]))

	func _on_use() -> void:
		if got() > 0:
			return
		keep(1)
		drop_uses()
		begin(3.5)
		get_node("Pencil").queue_free()
		_paint(true)

	func _pull() -> void:
		if got() > 0:
			return
		keep(1)
		drop_uses()
		begin(3.0)
		found()
		sound("oc_sheet", "whoosh", 0.8, -7.0)
		var t: Tween = create_tween()
		t.tween_property(_sheet, "position", Vector3(0.5, 1.5, 0.7), 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(_sheet, "rotation", Vector3(-0.9, 0.3, -0.5), 0.7)
		t.tween_property(_sheet, "position", Vector3(0.6, 0.1, 1.0), 0.45).set_ease(Tween.EASE_IN)
		t.parallel().tween_property(_sheet, "scale", Vector3(1, 0.12, 1.6), 0.45)
		t.tween_interval(1.4)
		t.tween_callback(talk.bind("blank6", [{"juno": tr("He knew somebody would.")}]))
