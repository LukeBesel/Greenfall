extends RefCounted
## Frozen moments that stand on a table or a crate (ice_moment.gd). all() lists them by name.

const Moment := preload("res://planet/planets/rime/fun/ice_moment.gd")


static func all() -> Dictionary:
	return {"breakfast": Breakfast, "chess": Chess, "cake": Cake, "alarm": Alarm, "radio": Wireless, "cards": Cards}


# --- The table is laid, the toast has just jumped ---------------------------------------------------------

class Breakfast extends Moment:
	const TOP := 0.82
	const PLATE := Vector3(0.22, TOP + 0.03, 0.26)
	var _a: Node3D
	var _b: Node3D
	var _lever: Node3D
	var _plate: Node3D

	func build() -> void:
		half = Vector3(1.12, 0.93, 0.88)
		length = 2.2
		solids = [[Vector3(0, 0.45, 0), Vector3(1.55, 0.9, 1.0)]]
		cues = [[0.42, "ri_toast_plate", "tick", 1.15, -7.0], [1.0, "ri_toaster_drop", "clunk", 1.35, -13.0]]
		part("table", func(b: Bits) -> void:
			b.table(1.5, 0.98, TOP, WOOD)
			# A checked cloth that hangs over the edges a little.
			for i: int in 9:
				for j: int in 6:
					var c: String = "soft#c23b2e" if (i + j) % 2 == 0 else "soft#efe6d6"
					if i % 2 == 1 and j % 2 == 1:
						c = "soft#d98a7c"
					b.box(c, Vector3(0.151, 0.012, 0.151), Vector3((i - 4) * 0.15, TOP + 0.004, (j - 2.5) * 0.15), Vector3.ZERO, 0.001)
			for s: float in [-1.0, 1.0]:
				b.sheet("soft#c23b2e", 18, 2, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 1.35, TOP + 0.008 - v * 0.17, s * (0.5 + 0.014 * sin(u * 31.0) * v)))
			# The toaster: a round-shouldered chrome box with two slots.
			b.box(STEEL, Vector3(0.50, 0.30, 0.27), Vector3(-0.36, TOP + 0.18, -0.12), Vector3.ZERO, 0.075)
			b.box("gloss#23272c", Vector3(0.52, 0.035, 0.29), Vector3(-0.36, TOP + 0.025, -0.12), Vector3.ZERO, 0.012)
			for z: float in [-0.055, 0.055]:
				b.box("gloss#15171a", Vector3(0.36, 0.012, 0.055), Vector3(-0.36, TOP + 0.327, -0.12 + z), Vector3.ZERO, 0.004)
			b.box("gloss#15171a", Vector3(0.012, 0.2, 0.025), Vector3(-0.108, TOP + 0.18, -0.12), Vector3.ZERO, 0.002)
			# A mug, an egg in its cup, a jar of jam with a spoon in it.
			b.turned("gloss#2f6f86", [Vector2(0, 0), Vector2(0.078, 0), Vector2(0.088, 0.012), Vector2(0.088, 0.17), Vector2(0.076, 0.172), Vector2(0.074, 0.14), Vector2(0, 0.14)], Vector3(0.55, TOP + 0.01, 0.12))
			b.tube("gloss#2f6f86", PackedVector3Array([Vector3(0.63, TOP + 0.145, 0.12), Vector3(0.70, TOP + 0.14, 0.12), Vector3(0.71, TOP + 0.07, 0.12), Vector3(0.63, TOP + 0.045, 0.12)]), 0.013, 8, 0.04)
			b.cyl("soft#3a2418", 0.074, 0.004, Vector3(0.55, TOP + 0.150, 0.12))
			b.turned("gloss#e9e2d2", [Vector2(0, 0), Vector2(0.055, 0), Vector2(0.03, 0.03), Vector2(0.03, 0.05), Vector2(0.06, 0.08), Vector2(0.062, 0.115), Vector2(0.0, 0.1)], Vector3(-0.14, TOP + 0.01, 0.32))
			b.ball("soft#e0b48c", 0.056, Vector3(-0.14, TOP + 0.135, 0.32), Vector3(1, 1.3, 1))
			b.turned("gloss#8f1f2b", [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.075, 0.02), Vector2(0.075, 0.14), Vector2(0.06, 0.16), Vector2(0, 0.16)], Vector3(0.33, TOP + 0.01, -0.26))
			b.turned("soft#efe6d6", [Vector2(0.076, 0.045), Vector2(0.077, 0.05), Vector2(0.077, 0.11), Vector2(0.076, 0.115)], Vector3(0.33, TOP + 0.01, -0.26))
			b.rod(STEEL, Vector3(0.32, TOP + 0.13, -0.26), Vector3(0.42, TOP + 0.33, -0.23), 0.009)
			b.box(STEEL, Vector3(0.022, 0.006, 0.24), Vector3(0.45, TOP + 0.016, 0.33), Vector3(0, 8, 0))
			b.box("gloss#23272c", Vector3(0.024, 0.014, 0.11), Vector3(0.462, TOP + 0.018, 0.43), Vector3(0, 8, 0)))
		_plate = part("plate", func(b: Bits) -> void:
			b.turned("gloss#f0ece2", [Vector2(0, 0), Vector2(0.11, 0), Vector2(0.19, 0.028), Vector2(0.192, 0.034), Vector2(0.12, 0.012), Vector2(0, 0.010)], Vector3.ZERO, Vector3.ZERO, 32)
			b.turned("gloss#2f6f86", [Vector2(0.166, 0.0275), Vector2(0.178, 0.0325)], Vector3.ZERO, Vector3.ZERO, 32))
		_plate.position = PLATE - Vector3(0, 0.017, 0)
		_lever = part("lever", func(b: Bits) -> void: b.box("gloss#c23b2e", Vector3(0.05, 0.03, 0.07), Vector3.ZERO, Vector3.ZERO, 0.01))
		_a = part("toast", _toast)
		_b = part("toast", _toast)

	static func _toast(b: Bits) -> void:
		b.box("soft#8a5426", Vector3(0.27, 0.21, 0.042), Vector3(0, -0.02, 0), Vector3.ZERO, 0.018)
		b.box("soft#8a5426", Vector3(0.30, 0.10, 0.042), Vector3(0, 0.085, 0), Vector3.ZERO, 0.02)
		b.box("soft#d59a55", Vector3(0.235, 0.20, 0.048), Vector3(0, -0.015, 0), Vector3.ZERO, 0.02)
		b.box("soft#d59a55", Vector3(0.265, 0.075, 0.048), Vector3(0, 0.083, 0), Vector3.ZERO, 0.02)

	func pose(t: float) -> void:
		# One sails over to the plate and lies down on it. The other falls back where it came from.
		var k: float = ramp(t, 0.0, 0.42)
		var from := Vector3(-0.20, TOP + 0.76, -0.02)
		var to: Vector3 = PLATE + Vector3(0, 0.022, 0)
		var flat: float = ring(t, 0.42, 5.0, 0.5)
		_a.position = Vector3(lerpf(from.x, to.x, k), lerpf(from.y, to.y, k * k) + 0.012 * absf(flat), lerpf(from.z, to.z, k))
		_a.basis = rot(lerpf(-28.0, -90.0, k) + 4.0 * flat, lerpf(14.0, 24.0, k), lerpf(24.0, 0.0, k))
		_plate.basis = rot(1.6 * flat, 0, 1.2 * flat)
		var d: float = fall(t, 0.62, 1.0)
		_b.position = Vector3(-0.36, lerpf(TOP + 0.55, TOP + 0.27, d) + 0.012 * hop(t, 1.0, 1.12), -0.175)
		_b.basis = rot(lerpf(-5.0, 0.0, d), 0.0, lerpf(-9.0, 0.0, d))
		_lever.position = Vector3(-0.085, lerpf(TOP + 0.25, TOP + 0.09, fall(t, 0.98, 1.1)), -0.12)


# --- One move from the end -----------------------------------------------------------------------------

class Chess extends Moment:
	const TOP := 0.66
	const S := 0.115
	var _queen: Node3D
	var _king: Node3D

	func build() -> void:
		half = Vector3(1.05, 0.80, 0.80)
		length = 4.2
		solids = [[Vector3(0, 0.33, 0), Vector3(1.05, 0.7, 1.0)], [Vector3(-0.82, 0.2, 0), Vector3(0.36, 0.42, 0.36)], [Vector3(0.82, 0.2, 0), Vector3(0.36, 0.42, 0.36)]]
		cues = [[0.5, "ri_chess_set", "tick", 0.85, -8.0], [2.35, "ri_chess_fall", "tick", 0.6, -5.0], [2.62, "", "tick", 0.7, -14.0]]
		part("board", func(b: Bits) -> void:
			b.crate(0.92, TOP - 0.03, 0.86, WOOD_DARK)
			b.box("wood:#5a3a26", Vector3(1.02, 0.045, 1.02), Vector3(0, TOP + 0.012, 0))
			for i: int in 8:
				for j: int in 8:
					b.box("gloss#e6d5b2" if (i + j) % 2 == 1 else "gloss#5b3b2a", Vector3(S - 0.002, 0.012, S - 0.002), _at(i, j) - Vector3(0, 0.002, 0), Vector3.ZERO, 0.001)
			for x: float in [-1.0, 1.0]:  # a stool each
				b.cyl(WOOD, 0.19, 0.05, Vector3(x * 0.82, 0.38, 0))
				b.cyl("soft#b4552f" if x < 0.0 else "soft#2f6f86", 0.175, 0.035, Vector3(x * 0.82, 0.43, 0))
				for k: int in 3:
					var a: float = TAU * k / 3.0 + 0.4
					b.rod(WOOD, Vector3(x * 0.82 + cos(a) * 0.17, 0.0, sin(a) * 0.17), Vector3(x * 0.82 + cos(a) * 0.1, 0.39, sin(a) * 0.1), 0.02)
			var w := "gloss#efe3c8"
			var k := "gloss#2b2320"
			_king_shape(b, w, _at(1, 6))
			_rook(b, w, _at(0, 1))
			_pawn(b, w, _at(2, 5))
			_pawn(b, w, _at(1, 4))
			_bishop(b, w, _at(3, 3))
			_pawn(b, k, _at(6, 1))
			_pawn(b, k, _at(5, 4))
			_rook(b, k, _at(4, 6))
			# Taken, and stood in a row beside the board.
			_pawn(b, k, Vector3(-0.44, TOP - 0.0, 0.0) + Vector3(-0.03, 0.035, -0.3))
			for i: int in 3:
				_pawn(b, w if i != 1 else w, Vector3(0.475, TOP + 0.035, 0.05 + i * 0.12)))
		_queen = part("queen", func(b: Bits) -> void:
			b.turned("gloss#efe3c8", [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.052, 0.02), Vector2(0.034, 0.04), Vector2(0.018, 0.09), Vector2(0.02, 0.15), Vector2(0.034, 0.165), Vector2(0.022, 0.175), Vector2(0.036, 0.215), Vector2(0.024, 0.222), Vector2(0, 0.228)])
			b.ball("gloss#efe3c8", 0.012, Vector3(0, 0.236, 0)))
		_king = part("king", func(b: Bits) -> void: _king_shape(b, "gloss#2b2320", Vector3.ZERO))

	static func _at(i: int, j: int) -> Vector3:
		return Vector3((i - 3.5) * S, TOP + 0.036, (j - 3.5) * S)

	static func _pawn(b: Bits, c: String, at: Vector3) -> void:
		b.turned(c, [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.041, 0.016), Vector2(0.026, 0.032), Vector2(0.014, 0.07), Vector2(0.026, 0.082), Vector2(0.014, 0.088)], at, Vector3.ZERO, 16)
		b.ball(c, 0.026, at + Vector3(0, 0.108, 0), Vector3.ONE, 14)

	static func _rook(b: Bits, c: String, at: Vector3) -> void:
		b.turned(c, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.046, 0.02), Vector2(0.03, 0.036), Vector2(0.024, 0.1), Vector2(0.036, 0.115), Vector2(0.036, 0.145), Vector2(0.022, 0.145), Vector2(0.022, 0.13), Vector2(0, 0.13)], at, Vector3.ZERO, 16)

	static func _bishop(b: Bits, c: String, at: Vector3) -> void:
		b.turned(c, [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.046, 0.018), Vector2(0.03, 0.034), Vector2(0.016, 0.09), Vector2(0.03, 0.118), Vector2(0.018, 0.124), Vector2(0.03, 0.15), Vector2(0.018, 0.182), Vector2(0, 0.195)], at, Vector3.ZERO, 16)

	static func _king_shape(b: Bits, c: String, at: Vector3) -> void:
		b.turned(c, [Vector2(0, 0), Vector2(0.052, 0), Vector2(0.054, 0.02), Vector2(0.036, 0.042), Vector2(0.02, 0.1), Vector2(0.022, 0.165), Vector2(0.038, 0.18), Vector2(0.024, 0.19), Vector2(0.038, 0.235), Vector2(0.02, 0.246), Vector2(0, 0.25)], at)
		b.box(c, Vector3(0.012, 0.05, 0.012), at + Vector3(0, 0.272, 0), Vector3.ZERO, 0.002)
		b.box(c, Vector3(0.036, 0.012, 0.012), at + Vector3(0, 0.276, 0), Vector3.ZERO, 0.002)

	func pose(t: float) -> void:
		# The queen is put down. The king thinks about it, and lies down.
		var k: float = ease_(t, 0.0, 0.5)
		_queen.position = _at(4, 2).lerp(_at(5, 1), k) + Vector3(0, 0.12 * (1.0 - k * k), 0)
		_queen.basis = rot(lerpf(10.0, 0.0, k), 0.0, lerpf(-14.0, 0.0, k))
		var way := Vector3(0.75, 0.0, 0.66).normalized()  # away from the queen, over the board
		var lean: float = 5.0 * ring(t, 1.35, 1.6, 0.9) * ramp(t, 1.35, 1.5) + 84.0 * fall(t, 1.95, 2.35) - 5.0 * hop(t, 2.35, 2.62)
		var down := Basis(Vector3.UP.cross(way).normalized(), deg_to_rad(lean))
		var roll: float = 0.75 * ease_(t, 2.5, 4.0)
		var home: Vector3 = _at(6, 0) + Vector3(-0.0, 0, 0.0)
		# Lying, he turns round his foot like a dropped pencil.
		_king.basis = Basis(Vector3.UP, -roll) * down
		_king.position = home + Vector3(0, 0.050 * sin(deg_to_rad(maxf(lean, 0.0))), 0)


# --- A wedge is missing, and stands on the plate beside it ---------------------------------------------

class Cake extends Moment:
	const TOP := 0.80
	var _slice: Node3D
	var _flames: Array[Node3D] = []
	var _puffs: Array[Node3D] = []

	func build() -> void:
		half = Vector3(1.0, 0.98, 0.90)
		length = 4.6
		solids = [[Vector3(0, 0.55, 0), Vector3(1.1, 1.1, 1.1)]]
		cues = [[1.05, "ri_cake_flop", "land", 1.3, -12.0]]
		for i: int in 6:
			cues.append([1.9 + i * 0.34, "ri_candle_out", "air_out", 1.5 + 0.06 * i, -24.0])
		part("table", func(b: Bits) -> void:
			b.cyl(WOOD, 0.10, 0.7, Vector3(0, 0.04, 0))
			b.turned(WOOD, [Vector2(0, 0), Vector2(0.33, 0), Vector2(0.33, 0.03), Vector2(0.12, 0.09), Vector2(0, 0.1)])
			b.cyl("soft#ece4d4", 0.66, 0.03, Vector3(0, TOP - 0.03, 0), Vector3.ZERO, 40)
			# The cloth hangs down in folds.
			b.sheet("soft#ece4d4", 96, 3, func(u: float, v: float) -> Vector3:
				var a: float = u * TAU
				var r: float = 0.655 + v * (0.035 + 0.035 * sin(a * 12.0))
				return Vector3(cos(a) * r, TOP - 0.005 - v * (0.26 + 0.05 * sin(a * 4.0)), sin(a) * r))
			b.sheet("soft#c9566a", 96, 1, func(u: float, v: float) -> Vector3:
				var a: float = u * TAU
				var w: float = 0.86 + v * 0.10
				var r: float = 0.66 + w * (0.035 + 0.035 * sin(a * 12.0))
				return Vector3(cos(a) * r, TOP - 0.005 - w * (0.26 + 0.05 * sin(a * 4.0)), sin(a) * r))
			# The stand and the cake: sponge, cream, sponge, and pink icing that ran a little.
			b.turned("gloss#e8edf0", [Vector2(0, 0), Vector2(0.13, 0), Vector2(0.04, 0.03), Vector2(0.04, 0.07), Vector2(0.34, 0.085), Vector2(0.345, 0.10), Vector2(0, 0.10)], Vector3(-0.13, TOP, -0.12), Vector3.ZERO, 36)
			var c := Bits.new()
			_layers(c, 0.29, 78.0, 390.0)
			_drops(c, 0.29, 84.0, 384.0)
			_graft(b, c, Vector3(-0.13, TOP + 0.10, -0.12))
			for i: int in 6:
				b.rod("gloss#5fa7b8" if i % 2 == 0 else "gloss#f1c24b", _candle(i), _candle(i) + Vector3(0, 0.13, 0), 0.011)
			b.turned("gloss#f0ece2", [Vector2(0, 0), Vector2(0.10, 0), Vector2(0.17, 0.02), Vector2(0.172, 0.026), Vector2(0.11, 0.01), Vector2(0, 0.008)], Vector3(0.33, TOP + 0.002, 0.27), Vector3.ZERO, 32)
			b.box(STEEL, Vector3(0.018, 0.006, 0.2), Vector3(0.06, TOP + 0.006, 0.42), Vector3(0, 70, 0))
			# Two parcels underneath.
			b.box("soft#2f6f86", Vector3(0.3, 0.2, 0.24), Vector3(0.62, 0.10, 0.52), Vector3(0, 24, 0), 0.006)
			b.box("soft#f1c24b", Vector3(0.306, 0.206, 0.035), Vector3(0.62, 0.10, 0.52), Vector3(0, 24, 0), 0.004)
			b.box("soft#f1c24b", Vector3(0.035, 0.206, 0.246), Vector3(0.62, 0.10, 0.52), Vector3(0, 24, 0), 0.004)
			b.box("soft#c9566a", Vector3(0.17, 0.14, 0.17), Vector3(0.30, 0.07, 0.66), Vector3(0, -15, 0), 0.006)
			b.box("soft#ece4d4", Vector3(0.176, 0.146, 0.03), Vector3(0.30, 0.07, 0.66), Vector3(0, -15, 0), 0.004))
		_slice = part("slice", func(b: Bits) -> void:
			var c := Bits.new()
			_layers(c, 0.29, 60.0, 108.0)
			_graft(b, c, Vector3(0.0, 0.0, -0.17)))
		for i: int in 6:
			_flames.append(part("flame", func(b: Bits) -> void:
				b.turned("lit#ffb545", [Vector2(0, 0), Vector2(0.014, 0.014), Vector2(0.017, 0.028), Vector2(0.009, 0.055), Vector2(0, 0.078)], Vector3.ZERO, Vector3.ZERO, 10)
				b.turned("lit#fff0c0", [Vector2(0, 0.002), Vector2(0.0145, 0.012), Vector2(0.0175, 0.022), Vector2(0.0, 0.034)], Vector3.ZERO, Vector3.ZERO, 10)))
			_puffs.append(part("puff", func(b: Bits) -> void: b.ball("soft#dfe6ec", 0.022, Vector3.ZERO, Vector3(1, 1.5, 1), 10)))

	static func _candle(i: int) -> Vector3:
		var a: float = deg_to_rad(112.0 + i * 48.0)
		return Vector3(-0.13 + cos(a) * 0.19, TOP + 0.10 + 0.262, -0.12 + sin(a) * 0.19)

	static func _layers(c: Bits, r: float, a: float, z: float) -> void:
		var y: float = 0.0
		for l: Array in [["soft#b9763c", 0.095], ["soft#f3e8d6", 0.022], ["soft#b9763c", 0.095]]:
			c.pie("soft#e79aa6", r, l[1], a, z, y, l[0])
			y += float(l[1])
		c.pie("soft#ef9fae", r + 0.012, 0.05, a, z, y - 0.0, "soft#ef9fae")

	static func _drops(c: Bits, r: float, a: float, z: float) -> void:
		for i: int in 17:
			var w: float = deg_to_rad(lerpf(a, z, i / 16.0))
			c.ball("soft#ef9fae", 0.024, Vector3(cos(w) * (r + 0.002), 0.205 - 0.03 * absf(sin(i * 2.4)), sin(w) * (r + 0.002)), Vector3(0.9, 1.9, 0.9), 10)
			c.ball("soft#fbf3ea", 0.03, Vector3(cos(w) * (r - 0.035), 0.265, sin(w) * (r - 0.035)), Vector3(1, 0.8, 1), 10)

	static func _graft(b: Bits, c: Bits, at: Vector3) -> void:
		for k: String in c.b.order:
			var s: Array = c.b.surf[k]
			var n: int = (b.b.surf[k][0] as PackedVector3Array).size() if b.b.surf.has(k) else 0
			b.b.add(k, [s[0], s[1], s[2], s[3], s[4]], Transform3D(Basis(), at))
			var cols: PackedColorArray = b.b.surf[k][2]
			for i: int in (s[2] as PackedColorArray).size():
				cols[n + i] = s[2][i]
			b.b.surf[k][2] = cols

	func pose(t: float) -> void:
		# No slice of cake has ever stayed upright on a plate. Then the candles give up, one by one.
		var lean: float = 8.0 + 6.0 * ease_(t, 0.2, 0.75) + 76.0 * fall(t, 0.7, 1.05) - 3.0 * hop(t, 1.05, 1.25)
		var foot := Vector3(0.33 - 0.06, TOP + 0.012, 0.27)
		_slice.basis = Basis(Vector3.UP, deg_to_rad(172.0)) * rot(0, 0, 0)
		var tip := Basis(Vector3(0.0, 0.0, 1.0), deg_to_rad(-lean))
		_slice.basis = tip * _slice.basis
		_slice.position = foot + Vector3(-0.02 + 0.02 * ramp(t, 0.7, 1.05), 0.085 * sin(deg_to_rad(lean)) * 1.0, 0.0)
		for i: int in 6:
			var out: float = 1.9 + i * 0.34
			var alive: float = 1.0 - ramp(t, out - 0.12, out)
			var live: float = ramp(t, 0.0, 0.3) * alive
			_flames[i].visible = alive > 0.0
			_flames[i].position = _candle(i) + Vector3(0, 0.128, 0)
			_flames[i].scale = Vector3.ONE * maxf(alive, 0.01) * Vector3(1.0, 1.0 + 0.16 * live * sin(t * 23.0 + i * 2.0), 1.0)
			var p: float = ramp(t, out, out + 0.8)
			_puffs[i].visible = p > 0.0 and p < 1.0
			_puffs[i].position = _candle(i) + Vector3(0.02 * sin(p * 7.0 + i), 0.15 + p * 0.28, 0)
			_puffs[i].scale = Vector3.ONE * maxf(1.0 - p, 0.01)


# --- Someone has thrown a slipper at the alarm clock ------------------------------------------------------

class Alarm extends Moment:
	const TOP := 0.74
	const HIT := 1.75
	var _clock: Node3D
	var _hammer: Node3D
	var _shoe: Node3D

	func build() -> void:
		half = Vector3(1.05, 0.95, 0.72)
		length = 3.4
		solids = [[Vector3(0.3, 0.37, -0.05), Vector3(0.85, 0.76, 0.62)]]
		cues = [[0.12, "ri_alarm_once", "phone_ring", 1.5, -9.0], [HIT, "ri_slipper_hit", "thunk", 1.2, -5.0], [HIT + 0.42, "ri_slipper_floor", "land", 1.1, -11.0]]
		part("night_table", func(b: Bits) -> void:
			var o := Vector3(0.3, 0, -0.05)
			b.box(WOOD, Vector3(0.82, 0.045, 0.6), o + Vector3(0, TOP - 0.022, 0))
			b.box(WOOD, Vector3(0.74, 0.44, 0.52), o + Vector3(0, TOP - 0.265, 0), Vector3.ZERO, 0.01)
			for d: float in [0.0, 1.0]:
				b.box("wood:#c09a6c", Vector3(0.66, 0.185, 0.02), o + Vector3(0, TOP - 0.16 - d * 0.205, 0.265), Vector3.ZERO, 0.008)
				b.ball("gloss#c9a24a", 0.02, o + Vector3(0, TOP - 0.16 - d * 0.205, 0.29))
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					b.rod(WOOD, o + Vector3(x * 0.32, 0.0, z * 0.21), o + Vector3(x * 0.31, 0.27, z * 0.2), 0.026)
			b.box("soft#d9d0bd", Vector3(0.5, 0.008, 0.36), o + Vector3(0, TOP + 0.004, 0.02), Vector3(0, 4, 0), 0.002)
			# A glass of water, a book with a marker in it.
			b.box("soft#2f6f86", Vector3(0.17, 0.035, 0.22), o + Vector3(0.27, TOP + 0.02, 0.08), Vector3(0, -14, 0), 0.004)
			b.box("soft#efe6d6", Vector3(0.16, 0.024, 0.212), o + Vector3(0.273, TOP + 0.02, 0.083), Vector3(0, -14, 0), 0.002)
			b.box("soft#c23b2e", Vector3(0.018, 0.004, 0.09), o + Vector3(0.24, TOP + 0.022, 0.21), Vector3(0, -14, 0), 0.001)
			# The rug, and the slipper that was not thrown.
			b.box("soft#9b4a3c", Vector3(0.86, 0.02, 0.5), Vector3(-0.42, 0.012, 0.28), Vector3(0, 6, 0), 0.006)
			b.box("soft#e2c9a0", Vector3(0.8, 0.022, 0.05), Vector3(-0.4, 0.0125, 0.12), Vector3(0, 6, 0), 0.004)
			b.box("soft#e2c9a0", Vector3(0.8, 0.022, 0.05), Vector3(-0.43, 0.0125, 0.44), Vector3(0, 6, 0), 0.004)
			_slipper(b, Vector3(-0.5, 0.022, 0.26), 12.0))
		_clock = part("clock", func(b: Bits) -> void:
			var red := "gloss#c5402f"
			b.add(red, KitMesh.bevel_cylinder(0.17, 0.12, 0.025, 36), KitMesh.xf(Vector3(0, 0.21, -0.06), Vector3(90, 0, 0)))
			b.add(STEEL, KitMesh.bevel_cylinder(0.178, 0.02, 0.008, 36), KitMesh.xf(Vector3(0, 0.21, 0.045), Vector3(90, 0, 0)))
			b.add("soft#f6efdd", KitMesh.bevel_cylinder(0.153, 0.006, 0.001, 36), KitMesh.xf(Vector3(0, 0.21, 0.062), Vector3(90, 0, 0)))
			for i: int in 12:
				var a: float = TAU * i / 12.0
				var big: bool = i % 3 == 0
				b.box("soft#2b2320", Vector3(0.012 if big else 0.007, 0.034 if big else 0.02, 0.004), Vector3(sin(a) * 0.125, 0.21 + cos(a) * 0.125, 0.070), Vector3(0, 0, -rad_to_deg(a)), 0.001)
			b.box("soft#2b2320", Vector3(0.014, 0.085, 0.004), Vector3(-0.036, 0.1905, 0.071), Vector3(0, 0, 118), 0.001)   # half past eight, near enough
			b.box("soft#2b2320", Vector3(0.010, 0.115, 0.004), Vector3(0.004, 0.155, 0.074), Vector3(0, 0, 176), 0.001)
			b.ball("gloss#c9a24a", 0.014, Vector3(0, 0.21, 0.072))
			for x: float in [-1.0, 1.0]:
				b.turned("gloss#d9b65c", [Vector2(0.078, 0), Vector2(0.076, 0.022), Vector2(0.055, 0.056), Vector2(0.02, 0.074), Vector2(0, 0.076)], Vector3(x * 0.098, 0.372, 0), Vector3(0, 0, -x * 28.0))
				b.rod(STEEL, Vector3(x * 0.075, 0.345, 0), Vector3(x * 0.10, 0.385, 0), 0.010)
				b.rod(STEEL, Vector3(x * 0.085, 0.09, 0.0), Vector3(x * 0.135, 0.0, 0.02), 0.014)
			b.tube(STEEL, PackedVector3Array([Vector3(-0.1, 0.40, -0.03), Vector3(-0.07, 0.50, -0.03), Vector3(0.07, 0.50, -0.03), Vector3(0.1, 0.40, -0.03)]), 0.010, 8, 0.05))
		_hammer = part("hammer", func(b: Bits) -> void:
			b.rod(STEEL, Vector3.ZERO, Vector3(0, 0.085, 0), 0.007)
			b.ball(STEEL, 0.02, Vector3(0, 0.09, 0)), _clock)
		_hammer.position = Vector3(0, 0.375, 0.0)
		_shoe = part("slipper", func(b: Bits) -> void: _slipper(b, Vector3(0, -0.05, 0), 90.0))

	static func _slipper(b: Bits, at: Vector3, yaw: float) -> void:
		var t := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at)
		b.add("soft#6d5138", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.07, 0, 0), Vector3(0.074, 0.012, 0), Vector3(0.07, 0.024, 0), Vector3(0, 0.024, 0)]), 24), t * Transform3D(Basis.from_scale(Vector3(1, 1, 2.1)), Vector3.ZERO))
		b.add("soft#3e7a5e", KitMesh.lathe(KitMesh.arc(Vector2.ZERO, 0.074, 0.0, 90.0, 6, 0.0), 24), t * Transform3D(Basis.from_scale(Vector3(1.02, 1.05, 1.15)), Vector3(0, 0.018, 0.066)))
		b.add("soft#f3ead8", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0.02, 0), Vector3(0.066, 0.045, 0), Vector3(0.072, 0.03, 0), Vector3(0.07, 0.018, 0)]), 24), t * Transform3D(Basis.from_scale(Vector3(1, 1, 1.3)), Vector3(0, 0.0, -0.055)))
		b.add("soft#f3ead8", KitMesh.lathe(KitMesh.arc(Vector2.ZERO, 0.024, -90.0, 90.0, 6, 0.0), 12), t * Transform3D(Basis(), Vector3(0, 0.10, 0.085)))

	func pose(t: float) -> void:
		var home := Vector3(0.2, TOP + 0.008, 0.0)
		# It rings (it was in the middle of it: off the table and crooked), once, until the slipper comes.
		var on: float = 1.0 - ramp(t, 1.25, 1.4) if t < 1.4 else 0.0
		var shake: float = on * sin(t * 58.0)
		var jump: float = lerpf(0.055, 0.0, fall(t, 0.0, 0.12)) + on * 0.012 * absf(sin(t * 29.0))
		var back: float = 84.0 * fall(t, HIT, HIT + 0.3) - 7.0 * hop(t, HIT + 0.3, HIT + 0.5)
		_clock.basis = rot(-back, 8.0 + 3.0 * shake * ramp(t, 0.05, 0.2), lerpf(9.0, 0.0, ramp(t, 0.0, 0.12)) + 1.6 * shake)
		_clock.position = home + Vector3(0.006 * shake, jump + 0.055 * sin(deg_to_rad(maxf(back, 0.0))), -0.02 * ramp(t, HIT, HIT + 0.3))
		_hammer.basis = rot(0, 0, lerpf(24.0, 0.0, ramp(t, 1.35, 1.5)) if t >= 1.35 else 24.0 * cos(t * 58.0))
		var k: float = ramp(t, 1.38, HIT)
		var from := Vector3(-0.66, 1.22, 0.36)
		var at: Vector3 = home + Vector3(-0.07, 0.25, 0.14)
		if t < HIT:
			_shoe.position = from.lerp(at, k) + Vector3(0, 0.10 * hop(t, 1.38, HIT), 0)
			_shoe.basis = rot(20.0 + 40.0 * k, 0.0, 38.0 - 250.0 * k)
		else:
			# Off the clock, over the table's edge, onto the rug beside the other one.
			var f: float = ramp(t, HIT, HIT + 0.42)
			var rug := Vector3(-0.27, 0.073, 0.34)
			_shoe.position = at.lerp(rug, f)
			_shoe.position.y = lerpf(at.y, rug.y, f * f) + 0.035 * hop(t, HIT + 0.42, HIT + 0.62)
			_shoe.basis = rot(lerpf(60.0, 0.0, f), lerpf(0.0, -58.0, f), lerpf(-212.0, -360.0, f))


# --- The tune hangs in the air ------------------------------------------------------------------------

class Wireless extends Moment:
	const TOP := 0.62
	const NOTES := 6
	var _notes: Array[Node3D] = []
	var _coil: Node3D
	var _aerial: Node3D
	var _dial: Node3D
	const LAND := [Vector3(0.36, 0.0, 0.70), Vector3(0.80, 0.0, 0.22), Vector3(-0.12, 0.0, 0.66), Vector3(0.76, 0.0, 0.66), Vector3(-0.62, 0.0, 0.62), Vector3(0.42, 0.0, 0.30)]

	func build() -> void:
		half = Vector3(1.12, 0.98, 0.86)
		length = 4.6
		solids = [[Vector3(-0.3, 0.55, -0.12), Vector3(0.95, 1.1, 0.7)]]
		cues = [[0.1, "ri_radio_bar", "radio", 1.0, -14.0]]
		for i: int in NOTES:
			cues.append([_down(i), "ri_note_%d" % (i + 1), "tick", [1.0, 1.125, 1.26, 1.5, 1.68, 2.0][i], -8.0])
		part("radio", func(b: Bits) -> void:
			b.crate(0.92, TOP - 0.03, 0.64, WOOD, Vector3(-0.3, 0, -0.12))
			var o := Vector3(-0.3, TOP + 0.20, -0.12)
			b.box("wood:#7c4a2a", Vector3(0.68, 0.38, 0.27), o, Vector3.ZERO, 0.06)
			b.box("gloss#e8dcc0", Vector3(0.60, 0.30, 0.02), o + Vector3(0, 0, 0.13), Vector3.ZERO, 0.008)
			b.box("soft#6d5138", Vector3(0.27, 0.25, 0.02), o + Vector3(-0.145, 0, 0.137), Vector3.ZERO, 0.008)
			for i: int in 7:
				b.box("gloss#c9a24a", Vector3(0.26, 0.009, 0.012), o + Vector3(-0.145, -0.105 + i * 0.035, 0.149), Vector3.ZERO, 0.002)
			b.box("lit#ffcf86", Vector3(0.24, 0.07, 0.012), o + Vector3(0.15, 0.075, 0.137), Vector3.ZERO, 0.004)
			for i: int in 9:
				b.box("soft#5b3b2a", Vector3(0.004, 0.022 if i % 2 == 0 else 0.013, 0.004), o + Vector3(0.05 + i * 0.025, 0.09, 0.144), Vector3.ZERO, 0.001)
			for x: float in [0.085, 0.215]:
				b.add("gloss#5b3b2a", KitMesh.bevel_cylinder(0.038, 0.035, 0.008, 20), KitMesh.xf(o + Vector3(x, -0.065, 0.135), Vector3(90, 0, 0)))
				b.box("gloss#e8dcc0", Vector3(0.006, 0.03, 0.004), o + Vector3(x, -0.053, 0.171), Vector3(0, 0, 20), 0.001)
			for x: float in [-1.0, 1.0]:
				b.box("gloss#23272c", Vector3(0.06, 0.02, 0.2), o + Vector3(x * 0.25, -0.198, 0)))
		_dial = part("needle", func(b: Bits) -> void: b.box("soft#c23b2e", Vector3(0.006, 0.062, 0.004), Vector3.ZERO, Vector3.ZERO, 0.001))
		_aerial = part("aerial", func(b: Bits) -> void:
			b.rod(STEEL, Vector3.ZERO, Vector3(0, 0.36, 0), 0.008)
			b.rod(STEEL, Vector3(0, 0.36, 0), Vector3(0, 0.62, 0), 0.005)
			b.ball(STEEL, 0.012, Vector3(0, 0.625, 0)))
		_aerial.position = Vector3(-0.58, TOP + 0.385, -0.17)
		# The coil: five fine lines, wound out of the loudspeaker like a spring.
		_coil = part("coil", func(b: Bits) -> void:
			for line: int in 3:
				var pts := PackedVector3Array()
				for i: int in 73:
					pts.append(_curl(i / 72.0) + Vector3(0, (line - 1) * 0.045, 0))
				b.tube("gloss#7fb6cf", pts, 0.006, 6))
		_coil.position = MOUTH
		for i: int in NOTES:
			_notes.append(part("note_%d" % (i % 2), func(b: Bits) -> void:
				var c := "gloss#e2ad3b"
				b.ball(c, 0.050, Vector3(0, 0, 0), Vector3(1.15, 0.8, 0.55), 16)
				b.rod(c, Vector3(0.05, 0.0, 0), Vector3(0.05, 0.22, 0), 0.010)
				if i % 2 == 0:
					b.box(c, Vector3(0.09, 0.026, 0.018), Vector3(0.09, 0.195, 0), Vector3(0, 0, -34), 0.006)
				else:
					b.ball(c, 0.050, Vector3(0.17, 0.03, 0), Vector3(1.15, 0.8, 0.55), 16)
					b.rod(c, Vector3(0.22, 0.03, 0), Vector3(0.22, 0.25, 0), 0.010)
					b.box(c, Vector3(0.19, 0.034, 0.02), Vector3(0.135, 0.232, 0), Vector3(0, 0, 10), 0.006)))

	const MOUTH := Vector3(-0.44, TOP + 0.20, 0.06)

	static func _curl(u: float) -> Vector3:
		var a: float = u * TAU * 2.4 + 1.2
		var r: float = 0.05 + 0.27 * u
		return Vector3(u * 1.05, 0.26 * u + sin(a) * r * 0.9 - sin(1.2) * 0.05, 0.12 + 0.18 * u + cos(a) * r * 0.55)

	static func _down(i: int) -> float:
		return 1.25 + i * 0.42 + (0.25 if i == NOTES - 1 else 0.0)

	func pose(t: float) -> void:
		# The last bar goes back into the loudspeaker, and the notes, left without it, drop one by one.
		var gone: float = ease_(t, 0.35, 1.15)
		_coil.visible = gone < 1.0
		_coil.scale = Vector3.ONE * maxf(1.0 - gone, 0.01)
		_dial.position = Vector3(-0.3 + 0.15 + lerpf(0.045, -0.03, ease_(t, 0.1, 0.5)), TOP + 0.275, 0.026)
		for i: int in NOTES:
			var at: Vector3 = MOUTH + _curl(0.30 + 0.70 * i / (NOTES - 1.0)) + Vector3(0, 0.02, 0)
			var end: float = _down(i)
			var k: float = ramp(t, end - 0.36, end)
			var lie: Vector3 = LAND[i] + Vector3(0, 0.032, 0)
			_notes[i].position = Vector3(lerpf(at.x, lie.x, k), lerpf(at.y, lie.y, k * k) + 0.07 * hop(t, end, end + 0.22), lerpf(at.z, lie.z, k))
			_notes[i].basis = rot(-88.0 * k + 14.0 * hop(t, end, end + 0.22), i * 53.0 * k, lerpf(-10.0 + i * 5.0, 0.0, k))
		_aerial.basis = rot(0, 0, lerpf(14.0, 46.0, ease_(t, 3.9, 4.4)))


# --- The last card --------------------------------------------------------------------------------------

class Cards extends Moment:
	const TOP := 0.66
	const W := 0.19
	const H := 0.27
	const DOWN := 2.05   # the second it all goes
	var _mm: MultiMesh
	var now: Array[Transform3D] = []  # where each card is
	var _stand: Array[Transform3D] = []
	var _lie: Array[Transform3D] = []
	var _when := PackedFloat32Array()

	func build() -> void:
		half = Vector3(0.90, 0.98, 0.74)
		length = 3.4
		solids = [[Vector3(0, 0.33, 0), Vector3(1.0, 0.7, 0.75)]]
		cues = [[0.4, "ri_card_place", "tick", 1.6, -14.0], [DOWN, "ri_cards_fall", "sweep", 1.4, -9.0]]
		part("crate", func(b: Bits) -> void:
			b.crate(0.98, TOP - 0.03, 0.72, WOOD)
			b.box("soft#2e5d49", Vector3(0.9, 0.008, 0.64), Vector3(0, TOP + 0.004, 0), Vector3.ZERO, 0.002)
			b.box("soft#7c4a2a", Vector3(0.15, 0.05, 0.10), Vector3(0.36, TOP + 0.03, 0.22), Vector3(0, 24, 0), 0.004))  # the empty box
		_mm = MultiMesh.new()
		_mm.transform_format = MultiMesh.TRANSFORM_3D
		shape("card", func(b: Bits) -> void:
			b.box("gloss#f6f1e4", Vector3(W, H, 0.007), Vector3.ZERO, Vector3.ZERO, 0.002)
			b.box("gloss#b43a34", Vector3(W - 0.03, H - 0.03, 0.002), Vector3(0, 0, -0.0035), Vector3.ZERO, 0.0005)
			b.box("gloss#e8b9ae", Vector3(W - 0.07, H - 0.07, 0.002), Vector3(0, 0, -0.0042), Vector3(0, 0, 0), 0.0005)
			for q: Vector3 in [Vector3(0, 0, 0), Vector3(-0.05, 0.08, 0), Vector3(0.05, -0.08, 0)]:
				b.box("gloss#b43a34", Vector3(0.034, 0.034, 0.002), q + Vector3(0, 0, 0.0038), Vector3(0, 0, 45), 0.0005),
			func(m: Mesh) -> void: _mm.mesh = m)
		var rise: float = H * cos(deg_to_rad(17.0))
		var half_w: float = H * 0.5 * sin(deg_to_rad(17.0))
		for floor_: int in 3:
			var pairs: int = 3 - floor_
			var y: float = TOP + 0.01 + floor_ * (rise + 0.012)
			for p: int in pairs:
				var x: float = (p - (pairs - 1) * 0.5) * 0.225
				for s: float in [-1.0, 1.0]:
					_stand.append(Transform3D(rot(0, 90, 0).rotated(Vector3.BACK, deg_to_rad(s * 17.0)), Vector3(x + s * half_w, y + rise * 0.5, 0)))
			for p: int in pairs - 1:
				_stand.append(Transform3D(rot(90, 0, 90), Vector3((p - (pairs - 2) * 0.5) * 0.235, y + rise + 0.006, 0)))
		_stand.append(Transform3D())  # the last one, still coming down
		var rng := RandomNumberGenerator.new()
		rng.seed = 52
		for i: int in _stand.size():
			var a: float = rng.randf() * TAU
			var r: float = 0.10 + 0.26 * sqrt(rng.randf())
			_lie.append(Transform3D(rot(90.0 if rng.randf() < 0.5 else -90.0, 0, 0).rotated(Vector3.UP, rng.randf() * TAU), Vector3(cos(a) * r * 1.15, TOP + 0.014 + i * 0.0035, sin(a) * r * 0.75)))
			_when.append(DOWN + 0.05 + 0.45 * (1.0 - _stand[i].origin.y / 1.6) * rng.randf_range(0.5, 1.1))
		_mm.instance_count = _stand.size()
		now.resize(_stand.size())
		var mi := MultiMeshInstance3D.new()
		mi.name = "Cards"
		mi.multimesh = _mm
		mi.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 2.2, 2))
		add_child(mi)

	func pose(t: float) -> void:
		var top: float = TOP + 0.01 + 3.0 * (H * cos(deg_to_rad(17.0)) + 0.012)
		var k: float = ease_(t, 0.0, 0.4)
		var last: int = _stand.size() - 1
		_stand[last] = Transform3D(rot(lerpf(76.0, 90.0, k), lerpf(16.0, 0.0, k), lerpf(74.0, 90.0, k)), Vector3(lerpf(0.05, 0.0, k), top + lerpf(0.10, -0.004, k), 0))
		_when[last] = DOWN
		for i: int in _stand.size():
			# It holds. It holds. It does not.
			var sway: float = 0.012 * sin((t - 1.2) * 9.0) * ease_(t, 1.2, DOWN) * (_stand[i].origin.y - TOP)
			var f: float = fall(t, _when[i], _when[i] + 0.62)
			var s: Transform3D = _stand[i]
			var l: Transform3D = _lie[i]
			var q: Quaternion = s.basis.get_rotation_quaternion().slerp(l.basis.get_rotation_quaternion(), f)
			var at: Vector3 = s.origin.lerp(l.origin, f) + Vector3(sway, 0, 0.09 * sin(i * 2.3) * f * (1.0 - f) * 4.0)
			now[i] = Transform3D(Basis(q), at)
			_mm.set_instance_transform(i, now[i])
