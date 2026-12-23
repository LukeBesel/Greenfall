extends RefCounted
## Frozen moments that stand on the ground, out of doors (ice_moment.gd). all() lists them by name.

const Moment := preload("res://planet/planets/rime/fun/ice_moment.gd")


static func all() -> Dictionary:
	return {"snowball": Snowball, "washing": Washing, "football": Football, "letterbox": Letterbox, "snowman": Snowman,
		"paint": Paint, "skis": Skis, "hat": Hat, "bath": Bath, "deckchair": Deckchair, "swing": Swing}


# --- A snowball, and a tin on a fence ------------------------------------------------------------------

class Snowball extends Moment:
	const HIT := 0.42
	const Z := -0.34
	var _ball: Node3D
	var _splat: Node3D
	var _tin: Node3D
	var _board: Node3D

	func build() -> void:
		half = Vector3(1.38, 0.88, 0.92)
		length = 3.6
		solids = [[Vector3(0, 0.55, Z), Vector3(2.5, 1.1, 0.16)]]
		cues = [[HIT, "ri_snowball_fence", "thud", 1.5, -7.0], [2.35, "", "tick", 0.8, -15.0], [2.72, "ri_tin_fall", "clink", 0.9, -7.0]]
		part("fence", func(b: Bits) -> void:
			for y: float in [0.34, 0.80]:
				b.box("wood:#8e9aa0", Vector3(2.5, 0.075, 0.04), Vector3(0, y, Z - 0.05))
			for i: int in 9:
				if i != 4:
					_picket(b, Vector3((i - 4) * 0.27, 0, Z), 1.05 + 0.03 * sin(i * 2.2))
			for x: float in [-1.22, 1.22]:
				b.box("wood:#7b878d", Vector3(0.11, 1.2, 0.11), Vector3(x, 0.55, Z - 0.09))
				b.ball("soft#eef4fa", 0.09, Vector3(x, 1.16, Z - 0.09), Vector3(1, 0.5, 1), 12)
			# The ammunition: a small, serious heap.
			for l: Array in [[0, 0, 0], [1, 0, 0], [2, 0, 0], [0.5, 0, 1], [1.5, 0, 1], [1, 0, 2], [0.5, 1, 0.4], [1.5, 1, 0.4], [1, 1, 1.3], [1, 2, 0.7]]:
				b.ball("soft#eef4fa", 0.092, Vector3(0.62 + float(l[0]) * 0.175, 0.085 + float(l[1]) * 0.145, 0.22 + float(l[2]) * 0.155), Vector3(1, 0.96, 1), 14))
		_board = part("picket", func(b: Bits) -> void: _picket(b, Vector3.ZERO, 1.12))
		_tin = part("tin", func(b: Bits) -> void:
			b.turned(STEEL, [Vector2(0, 0), Vector2(0.066, 0), Vector2(0.07, 0.008), Vector2(0.066, 0.016), Vector2(0.066, 0.194), Vector2(0.07, 0.202), Vector2(0.066, 0.21), Vector2(0.06, 0.2), Vector2(0, 0.2)])
			b.turned("gloss#c5402f", [Vector2(0.0665, 0.03), Vector2(0.068, 0.034), Vector2(0.068, 0.176), Vector2(0.0665, 0.18)])
			b.turned("gloss#efe3c8", [Vector2(0.0675, 0.075), Vector2(0.069, 0.078), Vector2(0.069, 0.132), Vector2(0.0675, 0.135)]))
		_ball = part("snowball", func(b: Bits) -> void:
			b.ball("soft#f2f7fc", 0.105, Vector3.ZERO, Vector3(1.03, 0.97, 1.0))
			for i: int in 7:  # never quite round
				b.ball("soft#f2f7fc", 0.05, Vector3(cos(i * 2.1), sin(i * 1.7), sin(i * 2.9)).normalized() * 0.060, Vector3.ONE, 8))
		_splat = part("splat", func(b: Bits) -> void:
			b.ball("soft#f2f7fc", 0.12, Vector3.ZERO, Vector3(1.0, 1.05, 0.42), 14)
			for i: int in 26:  # thrown outward: big near the middle, crumbs at the edge
				var a: float = i * 2.399 + 0.6 * sin(i * 5.1)
				var far: float = fposmod(i * 0.618, 1.0)
				b.ball("soft#f2f7fc", lerpf(0.055, 0.012, far), Vector3(cos(a) * (0.075 + 0.12 * far), sin(a) * (0.08 + 0.13 * far), -0.008), Vector3(1.0 + 0.3 * absf(cos(a)), 1.0 + 0.3 * absf(sin(a)), 0.45), 8))

	static func _picket(b: Bits, at: Vector3, h: float) -> void:
		b.box("wood:#a8b4ba", Vector3(0.15, h, 0.035), at + Vector3(0, h * 0.5 + 0.03, 0))
		b.ball("soft#eef4fa", 0.07, at + Vector3(0, h + 0.03, 0), Vector3(1.1, 0.42, 0.55), 10)

	func pose(t: float) -> void:
		var k: float = ramp(t, 0.0, HIT)
		var spot := Vector3(0.02, 0.80, Z + 0.04)
		_ball.visible = t < HIT
		_ball.position = Vector3(0.10, 1.22, 0.62).lerp(spot, k) + Vector3(0, 0.12 * hop(t, 0.0, HIT) - 0.0, 0.06)
		_ball.basis = rot(-160.0 * k, 40.0 * k, 0)
		_splat.visible = t >= HIT
		_splat.position = spot + Vector3(0, -0.10 * ease_(t, HIT + 0.5, 3.4), -0.01)
		_splat.scale = Vector3.ONE * lerpf(0.55, 1.0, ramp(t, HIT, HIT + 0.07)) * Vector3(1.0, 1.0 + 0.18 * ease_(t, HIT + 0.5, 3.4), 1.0)
		var knock: float = ring(t, HIT, 6.0, 0.7)
		_board.position = Vector3(0, 0, Z)
		_board.basis = rot(-2.6 * knock if t >= HIT else 0.0)
		# A miss. Only the tin has not made up its mind yet.
		var tip: float = 9.0 * ring(t, HIT + 0.02, 2.1, 1.5) * (1.0 - ramp(t, 1.7, 2.0)) + 90.0 * fall(t, 2.0, 2.4)
		var d: float = ramp(t, 2.3, 2.72)
		var post := Vector3(0, 1.17, Z)
		_tin.position = post + Vector3(0.10 * d, -(post.y - 0.07) * d * d + 0.05 * hop(t, 2.72, 2.95), 0.07 * fall(t, 2.0, 2.4) + 0.42 * d)
		var roll: float = 1.0 - pow(1.0 - ramp(t, 2.72, 3.6), 2.0)
		_tin.position.x += 0.34 * roll
		_tin.basis = Basis(Vector3.BACK, -0.34 * roll / 0.07) * rot(tip + 360.0 * d)


# --- Washing day, wind from the west ----------------------------------------------------------------------

class Washing extends Moment:
	const Y := 1.78
	var _things: Array[Node3D] = []
	var _peg: Node3D
	const AT := [-1.12, -0.52, 0.28, 0.98]

	func build() -> void:
		half = Vector3(1.72, 1.06, 0.98)
		length = 4.6
		solids = [[Vector3(-1.52, 0.9, 0), Vector3(0.14, 1.9, 0.14)], [Vector3(1.52, 0.9, 0), Vector3(0.14, 1.9, 0.14)]]
		cues = [[0.15, "ri_washing_drop", "land", 0.8, -12.0], [2.55, "ri_peg_pop", "tick", 1.7, -9.0]]
		part("posts", func(b: Bits) -> void:
			for x: float in [-1.0, 1.0]:
				b.rod("wood:#8a7a66", Vector3(x * 1.52, 0, 0), Vector3(x * 1.52, 1.92, 0), 0.05)
				b.rod("wood:#8a7a66", Vector3(x * 1.52, 1.82, -0.26), Vector3(x * 1.52, 1.82, 0.26), 0.034)
				b.rod("wood:#8a7a66", Vector3(x * 1.52, 1.45, 0.0), Vector3(x * 1.52, 1.80, 0.2), 0.02)
				b.ball("soft#eef4fa", 0.07, Vector3(x * 1.52, 1.93, 0), Vector3(1, 0.5, 1), 12)
			for z: float in [-0.22, 0.0]:
				var pts := PackedVector3Array()
				for i: int in 17:
					var u: float = i / 16.0
					pts.append(Vector3(lerpf(-1.52, 1.52, u), 1.83 - 0.05 * sin(u * PI) - (0.0 if z == 0.0 else 0.01), z))
				b.tube("soft#d8d2c4", pts, 0.007, 6)
			for x: float in [-1.27, -0.97, -0.74, -0.30, 0.13, 0.76, 1.2]:
				_clip(b, Vector3(x, Y + 0.02, 0))
			# The basket, with one more sheet to go.
			b.turned("wood:#b08a5a", [Vector2(0, 0), Vector2(0.21, 0), Vector2(0.27, 0.24), Vector2(0.29, 0.26), Vector2(0.27, 0.27), Vector2(0.23, 0.14), Vector2(0, 0.13)], Vector3(-0.95, 0.0, -0.45))
			b.ball("soft#dfe7ea", 0.21, Vector3(-0.95, 0.2, -0.45), Vector3(1.05, 0.55, 1.0), 16)
			b.ball("soft#9cc3c9", 0.12, Vector3(-0.86, 0.27, -0.38), Vector3(1.2, 0.55, 1.0), 12))
		_peg = part("peg", func(b: Bits) -> void: _clip(b, Vector3.ZERO))
		var cloths: Array[Callable] = [
			func(b: Bits) -> void:  # a pair of socks
				for s: float in [-0.15, 0.15]:
					b.sheet("soft#c9862f", 3, 8, func(u: float, v: float) -> Vector3: return Vector3(s + (u - 0.5) * 0.12, -v * 0.36, 0.012 * sin(v * 7.0)))
					b.sheet("soft#c9862f", 5, 4, func(u: float, v: float) -> Vector3: return Vector3(s - 0.06 + u * 0.23, -0.30 - v * 0.12 + 0.02 * u, 0.012 + 0.01 * u))
					b.sheet("soft#efe3c8", 3, 1, func(u: float, v: float) -> Vector3: return Vector3(s + (u - 0.5) * 0.126, -0.01 - v * 0.06, 0.004)),
			func(b: Bits) -> void: _shirt(b, "soft#e8edf0", "soft#5b86a8"),
			func(b: Bits) -> void:  # long johns, red
				b.sheet("soft#b7352c", 8, 6, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * (0.46 + 0.05 * v), -v * 0.36, 0.025 * sin(u * 9.0 + v * 2.0)))
				for s: float in [-1.0, 1.0]:
					b.sheet("soft#b7352c", 5, 10, func(u: float, v: float) -> Vector3: return Vector3(s * (0.135 + 0.02 * v) + (u - 0.5) * (0.23 - 0.09 * v), -0.35 - v * 0.62, 0.025 * sin(u * 5.0 + v * 6.0 + s)))
					b.sheet("soft#efe3c8", 5, 1, func(u: float, v: float) -> Vector3: return Vector3(s * 0.155 + (u - 0.5) * 0.15, -0.95 - v * 0.05, 0.02 * sin(u * 5.0 + 6.0 + s)))
				for i: int in 3:
					b.ball("gloss#efe3c8", 0.012, Vector3(0, -0.06 - i * 0.09, 0.025 * sin(4.5) + 0.012), Vector3(1, 1, 0.5), 8),
			func(b: Bits) -> void:  # a towel
				for i: int in 7:
					b.sheet("soft#2f7f7a" if i % 2 == 0 else "soft#e6dfcd", 8, 2, func(u: float, v: float) -> Vector3:
						var w: float = (i + v) / 7.0
						return Vector3((u - 0.5) * 0.46, -w * 0.74, 0.03 * sin(u * 8.0 + w * 4.0))),
		]
		for i: int in 4:
			var hang: Node3D = pivot(Vector3(AT[i], Y, 0.0))
			part("cloth_%d" % i, cloths[i], hang)
			_things.append(hang)

	static func _clip(b: Bits, at: Vector3) -> void:
		b.box("wood:#d2ab70", Vector3(0.02, 0.09, 0.034), at, Vector3(0, 0, 3), 0.004)

	static func _shirt(b: Bits, c: String, stripe: String) -> void:
		for i: int in 9:
			b.sheet(stripe if i % 3 == 1 else c, 8, 2, func(u: float, v: float) -> Vector3:
				var w: float = (i + v) / 9.0
				return Vector3((u - 0.5) * lerpf(0.50, 0.56, w), -w * 0.72, 0.03 * sin(u * 8.0 + w * 3.0)))
		for s: float in [-1.0, 1.0]:
			# A sleeve: out from the shoulder and down, its armhole sewn to the shirt's side.
			for cuff: int in 2:
				b.sheet(c if cuff == 0 else stripe, 4, 7, func(u: float, v: float) -> Vector3:
					var w: float = v * 0.9 if cuff == 0 else 0.9 + v * 0.1
					var wide: float = lerpf(0.21, 0.13, w)
					var mid := Vector2(0.235 + 0.20 * w, -0.10 - 0.44 * w)
					var over := Vector2(lerpf(0.0, -0.91, w), lerpf(-1.0, -0.42, w)).normalized()
					var q: Vector2 = mid + over * (u - 0.5) * wide
					return Vector3(s * q.x, q.y, lerpf(0.03 * sin((0.5 + s * 0.5) * 8.0 + 0.3), 0.05, w) + 0.012 * sin(w * 9.0)))
			b.sheet(stripe, 3, 2, func(u: float, v: float) -> Vector3: return Vector3(s * (0.02 + u * 0.09), 0.0 - v * 0.10 * (1.0 - u * 0.4), 0.034 + 0.01 * v))

	func pose(t: float) -> void:
		# The wind drops: everything that stood out stiff falls, swings, and hangs.
		for i: int in 4:
			var from: float = i * 0.10
			var u: float = maxf(t - from, 0.0)
			var stiff: float = [74.0, 66.0, 58.0, 70.0][i]
			var a: float = stiff * cos(u * (5.4 - i * 0.35)) * exp(-u * 1.55) * (1.0 - ramp(t, 3.6, 4.5))
			_things[i].basis = rot(-a)
		# One peg has had enough. The long johns stay up by the other one.
		var open: float = ramp(t, 2.55, 2.62)
		var drop: float = fall(t, 2.55, 2.95)
		var swing: float = 40.0 * drop + 10.0 * ring(t, 2.95, 1.0, 1.4) * ramp(t, 2.95, 3.0) - 10.0 * ramp(t, 2.95, 3.0) * (1.0 - ramp(t, 2.95, 3.6))
		var hold := Vector3(-0.15, 0.0, 0.0)
		_things[2].position = Vector3(AT[2], Y, 0.0) + hold
		_things[2].basis = rot(0, 0, -swing) * _things[2].basis
		(_things[2].get_child(0) as Node3D).position = -hold
		var f: float = ramp(t, 2.55, 3.15)
		_peg.position = Vector3(0.43 + 0.30 * f, lerpf(Y + 0.02, 0.012, f * f) + 0.16 * hop(t, 2.55, 3.15) * open, 0.42 * f)
		_peg.basis = rot(400.0 * f, 0, 90.0 * f)


# --- The football and the window ---------------------------------------------------------------------------

class Football extends Moment:
	const R := 0.2
	const WALL := -0.62
	const HIT := 0.32
	var _ball: Node3D

	func build() -> void:
		half = Vector3(1.42, 1.22, 1.12)
		length = 5.2
		solids = [[Vector3(0, 1.1, WALL - 0.12), Vector3(2.5, 2.2, 0.3)]]
		cues = [[HIT, "ri_ball_window", "thunk", 1.5, -8.0], [0.92, "ri_ball_bounce", "land", 1.2, -9.0], [1.42, "ri_ball_bounce", "land", 1.3, -14.0], [1.74, "ri_ball_bounce", "land", 1.4, -19.0]]
		part("wall", func(b: Bits) -> void:
			var z: float = WALL - 0.12
			# The end of a cabin: boards, a window with a cross of bars, a curtain, snow on the ledge.
			for i: int in 12:
				var y: float = 0.09 + i * 0.178
				for s: float in [-1.0, 1.0]:
					if y > 0.72 and y < 1.72:
						b.box("wood:#a5503a", Vector3(0.70, 0.17, 0.05), Vector3(s * 0.87, y, z + 0.05))
					elif s > 0.0:
						b.box("wood:#a5503a", Vector3(2.44, 0.17, 0.05), Vector3(0, y, z + 0.05))
			b.box("wood:#6d3a2c", Vector3(2.42, 2.12, 0.1), Vector3(0, 1.07, z - 0.05))
			for x: float in [-1.24, 1.24]:
				b.box("wood:#e8e0d0", Vector3(0.11, 2.2, 0.17), Vector3(x, 1.1, z + 0.02))
			b.box("wood:#e8e0d0", Vector3(2.66, 0.12, 0.26), Vector3(0, 2.2, z + 0.03))
			b.box("soft#eef4fa", Vector3(2.62, 0.12, 0.3), Vector3(0, 2.30, z + 0.02), Vector3.ZERO, 0.05)
			for s: float in [-1.0, 1.0]:
				b.box("wood:#e8e0d0", Vector3(0.09, 1.1, 0.12), Vector3(s * 0.52, 1.22, z + 0.06))
				b.box("wood:#e8e0d0", Vector3(1.13, 0.09, 0.12), Vector3(0, 1.22 + s * 0.52, z + 0.06))
			b.box("lit#e9b56a", Vector3(1.0, 1.0, 0.012), Vector3(0, 1.22, z + 0.005), Vector3.ZERO, 0.002)
			for s: float in [-1.0, 1.0]:
				b.sheet("soft#c9d9b0", 14, 6, func(u: float, v: float) -> Vector3: return Vector3(s * (0.49 - u * (0.20 + 0.09 * absf(v - 0.62))), 1.71 - v * 0.96, z + 0.03 + 0.012 * sin(u * 26.0)))
			b.sheet("soft#c9d9b0", 30, 2, func(u: float, v: float) -> Vector3: return Vector3((u - 0.5) * 0.98, 1.72 - v * 0.17, z + 0.045 + 0.012 * sin(u * 60.0)))
			b.box("wood:#e8e0d0", Vector3(0.035, 1.0, 0.03), Vector3(0, 1.22, z + 0.085))
			b.box("wood:#e8e0d0", Vector3(1.0, 0.035, 0.03), Vector3(0, 1.25, z + 0.085))
			b.box("wood:#e8e0d0", Vector3(1.26, 0.05, 0.24), Vector3(0, 0.66, z + 0.12))
			b.box("soft#eef4fa", Vector3(1.2, 0.05, 0.19), Vector3(0, 0.70, z + 0.13), Vector3.ZERO, 0.022)
			# Two sticks in the snow are a goal. The other way.
			for x: float in [-0.95, 0.72]:
				b.rod("wood:#7b6248", Vector3(x, 0, 0.92), Vector3(x + 0.03, 0.5, 0.94), 0.018))
		_ball = part("ball", _leather)

	static func _leather(b: Bits) -> void:
		# Twelve dark patches on a pale ball, on a sphere fine enough to hold their edges.
		var g: float = (1.0 + sqrt(5.0)) * 0.5
		var spots: Array[Vector3] = []
		for s: float in [-1.0, 1.0]:
			for q: float in [-g, g]:
				for v: Vector3 in [Vector3(0, s, q), Vector3(s, q, 0), Vector3(q, 0, s)]:
					spots.append(v.normalized())
		var prim: Array = KitMesh._lathe(KitMesh.arc(Vector2.ZERO, R, -90.0, 90.0, 44, 0.0), 72)
		b.add("gloss#eceae2", prim)
		var cols: PackedColorArray = b.b.surf["gloss"][2]
		for i: int in cols.size():
			var d: Vector3 = (prim[0][i] as Vector3).normalized()
			var best: float = -1.0
			var second: float = -1.0
			var home := Vector3.UP
			for p: Vector3 in spots:
				var c: float = d.dot(p)
				if c > best:
					second = best
					best = c
					home = p
				elif c > second:
					second = c
			# Five-sided: a corner of the patch points at each neighbour.
			var flat: Vector3 = d / best - home
			var side: float = 0.0
			for p: Vector3 in spots:
				if p.dot(home) > 0.4 and p.dot(home) < 0.5:
					side = maxf(side, -flat.dot((p - home * p.dot(home)).normalized()))
			var dark: float = 1.0 - smoothstep(0.285, 0.305, side)
			var stitch: float = (1.0 - smoothstep(0.008, 0.022, best - second)) * 0.35
			cols[i] = Color(0.90, 0.89, 0.85).lerp(Color(0.13, 0.13, 0.15), maxf(dark, stitch))
		b.b.surf["gloss"][2] = cols

	func pose(t: float) -> void:
		# So close. It touches the glass as if it only wanted to look in, drops, and rolls off.
		var pane: float = WALL - 0.02 + R
		var start := Vector3(0.12, 1.30, pane + 0.30)
		var z: float
		var y: float
		if t < HIT:
			z = lerpf(start.z, pane, ramp(t, 0.0, HIT))
			y = start.y - 0.03 * ramp(t, 0.0, HIT)
		else:
			z = lerpf(pane, 0.74, 1.0 - pow(1.0 - ramp(t, HIT, 4.9), 2.0))
			y = lerpf(start.y - 0.03, R, fall(t, HIT, 0.92)) + 0.30 * hop(t, 0.92, 1.42) + 0.12 * hop(t, 1.42, 1.74) + 0.04 * hop(t, 1.74, 1.94)
		var x: float = 0.12 - 0.44 * (1.0 - pow(1.0 - ramp(t, HIT, 4.9), 2.0))
		_ball.position = Vector3(x, y, z)
		var spin: float = (z - pane) / R if t >= HIT else 0.0
		_ball.basis = Basis(Vector3.BACK, -(x - 0.12) / R) * Basis(Vector3.RIGHT, spin) * rot(24.0, 31.0, 12.0)


# --- The letterbox that nobody emptied -------------------------------------------------------------------

class Letterbox extends Moment:
	const N := 9
	var _door: Node3D
	var _flag: Node3D
	var _post: Array[Node3D] = []
	var _parcel: Node3D

	func build() -> void:
		half = Vector3(0.86, 1.0, 0.98)
		length = 5.0
		solids = [[Vector3(0, 0.72, -0.2), Vector3(0.5, 1.5, 0.7)]]
		cues = [[0.12, "ri_letterbox_door", "clink", 0.7, -12.0], [0.5, "ri_letters_slide", "sweep", 1.7, -16.0], [2.9, "ri_parcel_thud", "thud", 1.2, -8.0], [4.1, "ri_letterbox_flag", "tick", 0.9, -10.0]]
		part("box", func(b: Bits) -> void:
			b.box("wood:#7b6248", Vector3(0.11, 1.1, 0.11), Vector3(0, 0.55, -0.22))
			b.box("wood:#7b6248", Vector3(0.09, 0.06, 0.62), Vector3(0, 1.07, -0.20))
			b.add("wood:#7b6248", KitMesh.bevel_box(Vector3(0.06, 0.36, 0.06), 0.01), KitMesh.xf(Vector3(0, 0.95, -0.06), Vector3(42, 0, 0)))
			# A tin tunnel with a flat floor, open in front.
			var red := "gloss#b8452f"
			for side: float in [0.0, 0.016]:
				b.sheet(red, 22, 1, func(u: float, v: float) -> Vector3:
					var w: float = 0.21 - side
					var q: float = u * (PI + 2.0 * 1.0)
					var p: Vector2
					if q < 1.0:
						p = Vector2(w, 0.18 * q)
					elif q > PI + 1.0:
						p = Vector2(-w, 0.18 * (PI + 2.0 - q))
					else:
						p = Vector2(cos(q - 1.0) * w, 0.18 + sin(q - 1.0) * w)
					return Vector3(p.x, 1.115 + p.y, lerpf(-0.56, 0.14, v)))
			b.box(red, Vector3(0.42, 0.02, 0.70), Vector3(0, 1.115, -0.21), Vector3.ZERO, 0.004)
			b.sheet(red, 14, 6, func(u: float, v: float) -> Vector3:
				var y: float = v * 0.39
				var w: float = 0.21 if y < 0.18 else sqrt(maxf(0.0, 0.0441 - (y - 0.18) * (y - 0.18)))
				return Vector3((u - 0.5) * 2.0 * w, 1.115 + y, -0.56))
			b.ball("soft#eef4fa", 0.2, Vector3(0, 1.47, -0.24), Vector3(0.95, 0.42, 1.62), 18)
			b.box("soft#2b2320", Vector3(0.36, 0.30, 0.01), Vector3(0, 1.27, -0.34), Vector3.ZERO, 0.002)
			# What still sits tight inside.
			for i: int in 5:
				_letter(b, Vector3(-0.02 + 0.03 * sin(i * 2.0), 1.135 + i * 0.022, -0.12), Vector3(-90, i * 7.0 - 12.0, 0), i))
		_door = part("door", func(b: Bits) -> void:
			b.sheet("gloss#b8452f", 14, 6, func(u: float, v: float) -> Vector3:
				var y: float = v * 0.39
				var w: float = 0.212 if y < 0.18 else sqrt(maxf(0.0, 0.045 - (y - 0.18) * (y - 0.18)))
				return Vector3((u - 0.5) * 2.0 * w, y, 0.0))
			b.ball(STEEL, 0.02, Vector3(0, 0.33, 0.015)))
		_door.position = Vector3(0, 1.115, 0.15)
		_flag = part("flag", func(b: Bits) -> void:
			b.box("gloss#e2ad3b", Vector3(0.012, 0.27, 0.028), Vector3(0, 0.12, 0), Vector3.ZERO, 0.003)
			b.box("gloss#e2ad3b", Vector3(0.012, 0.09, 0.14), Vector3(0, 0.22, 0.055), Vector3.ZERO, 0.003)
			b.ball(STEEL, 0.018, Vector3(0.006, 0, 0)))
		_flag.position = Vector3(0.226, 1.24, -0.12)
		for i: int in N:
			_post.append(part("letter_%d" % (i % 5), func(b: Bits) -> void: _letter(b, Vector3.ZERO, Vector3.ZERO, i)))
		_parcel = part("parcel", func(b: Bits) -> void:
			b.box("soft#b08a5a", Vector3(0.24, 0.17, 0.26), Vector3.ZERO, Vector3.ZERO, 0.008)
			b.box("soft#e8edf0", Vector3(0.245, 0.175, 0.012), Vector3(0, 0, 0.02), Vector3.ZERO, 0.002)
			b.box("soft#e8edf0", Vector3(0.012, 0.175, 0.265), Vector3(0.03, 0, 0), Vector3.ZERO, 0.002)
			b.box("soft#c23b2e", Vector3(0.05, 0.004, 0.04), Vector3(-0.08, 0.087, -0.09), Vector3.ZERO, 0.001))

	static func _letter(b: Bits, at: Vector3, deg: Vector3, i: int) -> void:
		var t: Transform3D = KitMesh.xf(at, deg)
		var c: String = ["soft#f3ecdc", "soft#dfe9ee", "soft#e9d2a6", "soft#f3ecdc", "soft#efcfc6"][i % 5]
		b.add(c, KitMesh.bevel_box(Vector3(0.27, 0.18, 0.010), 0.002), t)
		b.add("soft#c23b2e" if i % 2 == 0 else "soft#2f6f86", KitMesh.bevel_box(Vector3(0.036, 0.044, 0.004), 0.001), t * Transform3D(Basis(), Vector3(0.10, 0.055, 0.005)))
		for l: int in 3:
			b.add("soft#5a6470", KitMesh.bevel_box(Vector3(0.11 - l * 0.02, 0.006, 0.003), 0.0005), t * Transform3D(Basis(), Vector3(-0.02 - l * 0.01, -0.005 - l * 0.024, 0.0052)))
		b.add("soft#c9b48c", KitMesh.bevel_box(Vector3(0.19, 0.003, 0.002), 0.0005), t * Transform3D(rot(0, 0, 36), Vector3(-0.055, 0.03, -0.0055)))
		b.add("soft#c9b48c", KitMesh.bevel_box(Vector3(0.19, 0.003, 0.002), 0.0005), t * Transform3D(rot(0, 0, -36), Vector3(0.055, 0.03, -0.0055)))

	func pose(t: float) -> void:
		# The door gives. The post comes out as post does: a few, a few more, and then the parcel.
		_door.basis = rot(lerpf(58.0, 104.0, fall(t, 0.0, 0.16)) + 7.0 * ring(t, 0.16, 4.0, 0.6) * ramp(t, 0.16, 0.18))
		for i: int in N:
			var go: float = 0.15 + i * 0.15 + (0.45 if i > 4 else 0.0)
			var a: float = i * 2.4
			var from := Vector3(0.05 * sin(a), 1.17 + (N - 1 - i) * 0.026, 0.17 + 0.075 * (1.0 - i / 9.0))
			var lip := Vector3(from.x * 1.3, 1.10, 0.38)
			var lie := Vector3(0.30 * cos(a) * (0.5 + 0.05 * i), 0.012 + i * 0.009, 0.56 + 0.20 * sin(a * 1.3))
			var out: float = fall(t, go, go + 0.28)
			var down: float = ramp(t, go + 0.28, go + 0.85)
			var flutter: float = sin(down * TAU * 1.5 + i) * down * (1.0 - down)
			var p: Vector3 = from.lerp(lip, out)
			p = Vector3(lerpf(p.x, lie.x, down) + 0.30 * flutter, lerpf(p.y, lie.y, pow(down, 1.5)), lerpf(p.z, lie.z, down))
			_post[i].position = p
			_post[i].basis = rot(0, (a * 40.0) * down, 0) * rot(-90.0 + 34.0 * out * (1.0 - down) + 60.0 * flutter, 0, 50.0 * flutter)
		var o: float = ease_(t, 2.15, 2.55)
		var d: float = fall(t, 2.55, 2.9)
		_parcel.position = Vector3(0.0, 1.235, lerpf(-0.10, 0.27, o)).lerp(Vector3(-0.02, 0.17, 0.52), d) + Vector3(0, 0.03 * hop(t, 2.9, 3.05), 0)
		_parcel.basis = rot(16.0 * ramp(t, 2.45, 2.7) - 12.0 * ramp(t, 2.8, 2.95), 14.0 * d, 5.0 * d)
		_flag.basis = rot(lerpf(0.0, 90.0, fall(t, 3.75, 4.1)) - 9.0 * hop(t, 4.1, 4.3))


# --- A snowman who felt the cold ------------------------------------------------------------------------------

class Snowman extends Moment:
	var _head: Node3D
	var _body: Node3D
	var _hat: Node3D
	var _nose: Node3D
	var _glow: Array[Node3D] = []

	func build() -> void:
		half = Vector3(0.98, 1.12, 0.84)
		length = 5.6
		solids = [[Vector3(0, 0.6, 0), Vector3(0.9, 1.2, 0.85)]]
		cues = [[0.25, "ri_heater_on", "click", 0.9, -7.0], [2.4, "ri_snow_sag", "crunch", 0.7, -12.0], [3.35, "ri_carrot_drop", "tick", 0.7, -9.0], [4.7, "ri_heater_off", "click", 1.1, -8.0]]
		part("foot", func(b: Bits) -> void:
			b.ball("soft#f0f5fa", 0.46, Vector3(0, 0.34, 0), Vector3(1.04, 0.86, 1.0), 28)
			b.ball("soft#f0f5fa", 0.5, Vector3(0, 0.02, 0), Vector3(1.15, 0.22, 1.1), 24)
			# The lead goes to a socket somebody has stood in the snow for him.
			b.tube("gloss#23272c", PackedVector3Array([Vector3(0.30, 0.62, 0.20), Vector3(0.52, 0.30, 0.34), Vector3(0.56, 0.035, 0.42), Vector3(0.70, 0.03, 0.25), Vector3(0.72, 0.03, -0.05), Vector3(0.72, 0.20, -0.16), Vector3(0.72, 0.28, -0.22)]), 0.013, 8, 0.12)
			b.box("wood:#7b6248", Vector3(0.09, 0.44, 0.06), Vector3(0.72, 0.2, -0.29))
			b.box("gloss#efe3c8", Vector3(0.14, 0.14, 0.05), Vector3(0.72, 0.32, -0.245), Vector3.ZERO, 0.012)
			b.box("gloss#23272c", Vector3(0.05, 0.05, 0.05), Vector3(0.72, 0.31, -0.21), Vector3.ZERO, 0.01))
		_body = part("body", func(b: Bits) -> void:
			b.ball("soft#f0f5fa", 0.35, Vector3(0, 0.0, 0), Vector3(1.0, 0.92, 0.98), 26)
			for s: float in [-1.0, 1.0]:  # arms of twig
				b.tube("wood:#5d4632", PackedVector3Array([Vector3(s * 0.30, 0.05, 0.02), Vector3(s * 0.50, 0.12, 0.08), Vector3(s * 0.62, 0.28, 0.12)]), 0.018, 7)
				b.rod("wood:#5d4632", Vector3(s * 0.56, 0.20, 0.10), Vector3(s * 0.68, 0.22, 0.15), 0.010, 6)
				b.rod("wood:#5d4632", Vector3(s * 0.59, 0.25, 0.11), Vector3(s * 0.57, 0.36, 0.17), 0.009, 6)
			# The heater, worn high like a waistcoat: enamel dish, guard, two wires, a strap round the back.
			var o := Vector3(0, -0.02, 0.335)
			b.box("gloss#3e7a5e", Vector3(0.42, 0.32, 0.07), o, Vector3(-4, 0, 0), 0.03)
			b.box(STEEL, Vector3(0.35, 0.25, 0.02), o + Vector3(0, 0, 0.032), Vector3(-4, 0, 0), 0.008)
			for y: float in [-0.055, 0.055]:
				b.rod("gloss#e8dcc8", o + Vector3(-0.15, y, 0.06), o + Vector3(0.15, y, 0.06), 0.014)
			for i: int in 8:
				b.rod(STEEL, o + Vector3(-0.158 + i * 0.045, -0.125, 0.082), o + Vector3(-0.158 + i * 0.045, 0.125, 0.076), 0.004, 6)
			for y: float in [-0.125, 0.125]:
				b.rod(STEEL, o + Vector3(-0.17, y, 0.08), o + Vector3(0.17, y, 0.08), 0.006, 6)
			b.sheet("soft#6d5138", 26, 1, func(u: float, v: float) -> Vector3:
				var a: float = lerpf(0.62, TAU - 0.62, u) + PI * 0.5 - PI * 0.0
				var q := Vector3(cos(a) * 0.356, 0.03 - v * 0.05, sin(a) * 0.35)
				return q))
		_glow = [part("wires", func(b: Bits) -> void:
			for y: float in [-0.055, 0.055]:
				b.rod("lit#ff8a34", Vector3(-0.15, y - 0.02, 0.395), Vector3(0.15, y - 0.02, 0.395), 0.0155), _body)]
		_head = pivot(Vector3.ZERO, _body)
		part("head", func(b: Bits) -> void:
			b.ball("soft#f0f5fa", 0.25, Vector3(0, 0.20, 0), Vector3(1, 0.96, 1), 24)
			for s: float in [-1.0, 1.0]:
				b.ball("gloss#23211f", 0.028, Vector3(s * 0.085, 0.26, 0.222), Vector3(1, 1.15, 0.7), 10)
			for i: int in 5:
				var a: float = (i - 2) * 0.24
				b.ball("gloss#23211f", 0.017, Vector3(sin(a) * 0.17, 0.115 + absf(i - 2) * 0.012, 0.225 - absf(i - 2) * 0.012), Vector3(1, 1, 0.7), 8)
			# The scarf sits in the neck, one end down his front.
			b.add("soft#c5662f", KitMesh.lathe(PackedVector3Array([Vector3(0.19, -0.03, 0), Vector3(0.245, -0.025, 0), Vector3(0.27, 0.01, 0), Vector3(0.25, 0.05, 0), Vector3(0.19, 0.05, 0)]), 26))
			b.sheet("soft#c5662f", 4, 8, func(u: float, v: float) -> Vector3: return Vector3(-0.20 + (u - 0.5) * 0.12 - v * 0.05, 0.01 - v * 0.34, 0.20 + 0.135 * sin(v * 1.9) + 0.008 * sin(u * 9.0)))
			for i: int in 2:
				b.sheet("soft#efe3c8", 4, 1, func(u: float, v: float) -> Vector3:
					var w: float = 0.70 + i * 0.16 + v * 0.07
					return Vector3(-0.20 + (u - 0.5) * 0.122 - w * 0.05, 0.01 - w * 0.34, 0.204 + 0.135 * sin(w * 1.9) + 0.008 * sin(u * 9.0))), _head)
		_hat = part("hat", func(b: Bits) -> void:
			b.turned("soft#3a4656", [Vector2(0, 0), Vector2(0.30, 0), Vector2(0.31, 0.012), Vector2(0.29, 0.022), Vector2(0.19, 0.028), Vector2(0.175, 0.24), Vector2(0.15, 0.26), Vector2(0, 0.25)], Vector3.ZERO, Vector3.ZERO, 30)
			b.turned("soft#c5662f", [Vector2(0.188, 0.03), Vector2(0.194, 0.034), Vector2(0.190, 0.082), Vector2(0.183, 0.086)], Vector3.ZERO, Vector3.ZERO, 30), _head)
		_nose = part("carrot", func(b: Bits) -> void: b.turned("soft#e07a2a", [Vector2(0, 0), Vector2(0.033, 0.004), Vector2(0.036, 0.02), Vector2(0.022, 0.14), Vector2(0.006, 0.235), Vector2(0, 0.24)], Vector3.ZERO, Vector3(90, 0, 0), 12))

	func pose(t: float) -> void:
		# The heater comes on. He is warm at last, for as long as that is good for him; then it clicks off.
		var warm: float = ease_(t, 0.25, 0.9) * (1.0 - ease_(t, 4.7, 5.3))
		_glow[0].visible = warm > 0.02
		_glow[0].scale = Vector3(1.0, 1.0, lerpf(0.985, 1.0, warm))
		var sag: float = ease_(t, 1.3, 4.2)
		_body.position = Vector3(0.0, lerpf(0.86, 0.755, sag), 0.0)
		_body.basis = rot(4.0 * sag, 0, -3.0 * sag)
		_head.position = Vector3(0, lerpf(0.29, 0.22, sag), 0.03 * sag)
		_head.basis = rot(9.0 * sag, -8.0 * sag, -13.0 * sag)
		# The hat comes down over his eyes.
		var slip: float = fall(t, 2.4, 2.75)
		_hat.position = Vector3(0, lerpf(0.385, 0.315, slip), lerpf(-0.01, 0.045, slip))
		_hat.basis = rot(lerpf(-5.0, 17.0, slip), 0, lerpf(6.0, -5.0, slip))
		# And his nose has had enough.
		var on_face: Transform3D = _body.transform * _head.transform * Transform3D(rot(26.0 * ramp(t, 2.4, 3.0)), Vector3(0, 0.19, 0.225))
		var d: float = ramp(t, 3.0, 3.35)
		var lie := Vector3(0.10, 0.10, 0.62)
		_nose.transform = Transform3D(on_face.basis.orthonormalized().slerp(rot(-4.0, 58.0, 0), d), on_face.origin.lerp(Vector3(lie.x, 0, lie.z), d))
		_nose.position.y = lerpf(on_face.origin.y, 0.045, d * d) + 0.05 * hop(t, 3.35, 3.55)


# --- Half a wall, a ladder, a tin of paint ----------------------------------------------------------------------

class Paint extends Moment:
	var _tin: Node3D
	var _tongue: Node3D
	var _brush: Node3D
	var _drip: Node3D
	const TEAL := "gloss#1f8a8c"
	const HIT := 0.5

	func build() -> void:
		half = Vector3(1.28, 1.1, 0.88)
		length = 3.4
		solids = [[Vector3(0, 0.9, -0.55), Vector3(2.2, 1.8, 0.14)], [Vector3(0.62, 0.6, 0.0), Vector3(0.5, 1.2, 0.6)]]
		cues = [[HIT, "ri_paint_tin_land", "clunk", 1.2, -5.0], [HIT + 0.05, "", "pop", 0.6, -13.0], [1.72, "ri_brush_in_tin", "pop", 0.8, -7.0]]
		part("wall", func(b: Bits) -> void:
			for i: int in 9:
				b.box("wood:#b99b74", Vector3(0.238, 1.72, 0.05), Vector3((i - 4) * 0.243, 0.88, -0.56))
			for y: float in [0.35, 1.4]:
				b.box("wood:#8a7050", Vector3(2.2, 0.09, 0.05), Vector3(0, y, -0.61))
			b.box("soft#eef4fa", Vector3(2.2, 0.09, 0.13), Vector3(0, 1.77, -0.56), Vector3.ZERO, 0.04)
			# Painted so far: up and down strokes, the last ones thin.
			b.sheet(TEAL, 60, 2, func(u: float, v: float) -> Vector3:
				var x: float = lerpf(-1.09, 0.30, u)
				var hi: float = 1.66 + 0.035 * sin(x * 21.0) + 0.02 * sin(x * 55.0)
				var lo: float = 0.12 + 0.05 * sin(x * 17.0 + 1.0) + 0.03 * sin(x * 49.0) + 0.95 * smoothstep(-0.12, 0.30, x)
				return Vector3(x, lerpf(hi, lo, v), -0.530))
			b.sheet(TEAL, 10, 1, func(u: float, v: float) -> Vector3: return Vector3(0.36 + u * 0.13, lerpf(1.58 + 0.03 * sin(u * 9.0), 1.12 + 0.07 * sin(u * 7.0), v), -0.530))
			# The step ladder.
			for x: float in [-1.0, 1.0]:
				b.box("wood:#c9a878", Vector3(0.045, 1.28, 0.075), Vector3(0.62 + x * (0.22), 0.62, 0.02), Vector3(-14, 0, x * 2.5))
				b.box("wood:#a58a60", Vector3(0.035, 1.22, 0.045), Vector3(0.62 + x * (0.20), 0.60, -0.26), Vector3(12, 0, x * 2.0))
			for i: int in 4:
				b.box("wood:#c9a878", Vector3(0.44 - i * 0.02, 0.03, 0.12), Vector3(0.62, 0.24 + i * 0.27, 0.125 - i * 0.067))
			b.box("wood:#c9a878", Vector3(0.46, 0.035, 0.26), Vector3(0.62, 1.245, -0.13))
			# A dust sheet, with spots that say this is not the first tin.
			b.sheet("soft#ddd6c6", 26, 12, func(u: float, v: float) -> Vector3: return Vector3(lerpf(-1.0, 0.4, u), 0.018 + 0.014 * sin(u * 19.0) * sin(v * 11.0 + u * 5.0) + 0.008, lerpf(-0.42, 0.66, v + 0.03 * sin(u * 15.0))))
			for p: Vector3 in [Vector3(-0.7, 0.045, 0.1, ), Vector3(-0.5, 0.045, 0.43), Vector3(-0.82, 0.045, 0.4), Vector3(0.1, 0.045, 0.45)]:
				b.ball(TEAL, 0.032 + 0.012 * sin(p.x * 30.0), p, Vector3(1.2, 0.2, 1.0), 12))
		_tin = part("tin", func(b: Bits) -> void:
			b.turned(STEEL, [Vector2(0, 0), Vector2(0.125, 0), Vector2(0.13, 0.01), Vector2(0.125, 0.02), Vector2(0.125, 0.25), Vector2(0.132, 0.258), Vector2(0.126, 0.268), Vector2(0.11, 0.262), Vector2(0.112, 0.21), Vector2(0, 0.205)], Vector3.ZERO, Vector3.ZERO, 28)
			b.turned("gloss#efe3c8", [Vector2(0.1255, 0.05), Vector2(0.127, 0.054), Vector2(0.127, 0.205), Vector2(0.1255, 0.21)], Vector3.ZERO, Vector3.ZERO, 28)
			b.turned(TEAL, [Vector2(0.1265, 0.10), Vector2(0.128, 0.104), Vector2(0.128, 0.155), Vector2(0.1265, 0.16)], Vector3.ZERO, Vector3.ZERO, 28)
			b.cyl(TEAL, 0.113, 0.012, Vector3(0, 0.205, 0), Vector3.ZERO, 28)
			b.tube(STEEL, PackedVector3Array([Vector3(-0.128, 0.22, 0), Vector3(-0.13, 0.16, 0.09), Vector3(-0.06, 0.09, 0.155), Vector3(0.06, 0.09, 0.155), Vector3(0.13, 0.16, 0.09), Vector3(0.128, 0.22, 0)]), 0.005, 6)
			b.ball(TEAL, 0.03, Vector3(0.115, 0.23, -0.03), Vector3(0.45, 2.0, 0.8), 10))
		_tongue = part("tongue", func(b: Bits) -> void:
			b.turned(TEAL, [Vector2(0, 0), Vector2(0.108, 0), Vector2(0.085, 0.07), Vector2(0.05, 0.16), Vector2(0.04, 0.25), Vector2(0.056, 0.31), Vector2(0.045, 0.36), Vector2(0, 0.385)], Vector3.ZERO, Vector3.ZERO, 20)
			b.ball(TEAL, 0.034, Vector3(0.03, 0.47, 0.01), Vector3(1, 1.2, 1), 12)
			b.ball(TEAL, 0.02, Vector3(-0.03, 0.53, 0.0), Vector3(1, 1.2, 1), 10), _tin)
		_brush = part("brush", func(b: Bits) -> void:
			b.box("gloss#c5402f", Vector3(0.035, 0.20, 0.018), Vector3(0, 0.10, 0), Vector3.ZERO, 0.008)
			b.box(STEEL, Vector3(0.09, 0.05, 0.026), Vector3(0, -0.02, 0), Vector3.ZERO, 0.004)
			b.box("soft#3a2f26", Vector3(0.086, 0.05, 0.024), Vector3(0, -0.065, 0), Vector3.ZERO, 0.004)
			b.box(TEAL, Vector3(0.084, 0.055, 0.023), Vector3(0, -0.11, 0), Vector3.ZERO, 0.007))
		_drip = part("drip", func(b: Bits) -> void: b.ball(TEAL, 0.026, Vector3.ZERO, Vector3(1.1, 0.9, 1.1), 12))

	func pose(t: float) -> void:
		# Off the ladder, over once, and down on its feet with the paint back in it. Nobody will believe it.
		var k: float = ramp(t, 0.0, HIT)
		var spot := Vector3(-0.22, 0.035, 0.24)
		var from := Vector3(0.18, 0.98, 0.10)
		_tin.position = Vector3(lerpf(from.x, spot.x, k), lerpf(from.y, spot.y, k * k) + 0.05 * hop(t, HIT, HIT + 0.2), lerpf(from.z, spot.z, k))
		_tin.basis = rot(0, 25.0, lerpf(52.0, 0.0, ease_(t, 0.0, HIT * 0.95)) + 4.0 * ring(t, HIT, 5.0, 0.5) * ramp(t, HIT, HIT + 0.03))
		_tongue.position = Vector3(0, 0.20, 0)
		_tongue.scale = Vector3(1, lerpf(1.0, 0.02, ease_(t, 0.12, HIT + 0.05)), 1)
		_tongue.visible = t < HIT + 0.05
		# The brush takes its time.
		var f: float = ramp(t, 1.2, 1.72)
		var hang := Vector3(0.04, 1.52, 0.12)
		var into: Vector3 = spot + Vector3(0.035, 0.30, 0.0)
		_brush.position = Vector3(lerpf(hang.x, into.x, f), lerpf(hang.y - 0.02 * ramp(t, 0.6, 1.2), into.y, f * f), lerpf(hang.z, into.z, f)) if t < 1.72 else into + Vector3(0, 0.02 * hop(t, 1.72, 1.9), 0)
		_brush.basis = rot(lerpf(28.0, 0.0, f), 25.0, lerpf(-112.0, -374.0, f) + 14.0 + 0.0) if f < 1.0 else rot(0, 25.0, -14.0 + 14.0 + -13.0 * ease_(t, 1.72, 2.0))
		# One drop goes its own way.
		var d: float = ramp(t, 1.72, 2.12)
		_drip.visible = t >= 1.72
		_drip.position = into.lerp(Vector3(-0.44, 0.042, 0.56), d) + Vector3(0, 0.24 * hop(t, 1.72, 2.12), 0)
		_drip.scale = Vector3(lerpf(0.8, 1.6, ramp(t, 2.12, 2.2)), lerpf(1.0, 0.22, ramp(t, 2.12, 2.2)), lerpf(0.8, 1.4, ramp(t, 2.12, 2.2)))


# --- Six pairs of skis, and the first one has slipped ----------------------------------------------------------

class Skis extends Moment:
	const N := 6
	const STEP := 0.40
	var _pairs: Array[Node3D] = []

	func build() -> void:
		half = Vector3(1.62, 1.08, 0.66)
		length = 5.4
		solids = [[Vector3(0, 0.35, -0.22), Vector3(2.9, 0.8, 0.12)]]
		for i: int in N - 1:
			cues.append([_hit(i), "ri_ski_clack", "tick", 1.0 - i * 0.05, -7.0])
		part("rack", func(b: Bits) -> void:
			for x: float in [-1.42, 1.42]:
				b.box("wood:#7b6248", Vector3(0.09, 0.80, 0.09), Vector3(x, 0.38, -0.24))
				b.ball("soft#eef4fa", 0.07, Vector3(x, 0.79, -0.24), Vector3(1, 0.5, 1), 12)
			b.box("wood:#8a7050", Vector3(2.9, 0.08, 0.05), Vector3(0, 0.66, -0.24))
			b.box("wood:#8a7050", Vector3(2.9, 0.08, 0.05), Vector3(0, 0.26, -0.24))
			b.box("soft#eef4fa", Vector3(2.7, 0.035, 0.06), Vector3(0, 0.71, -0.24), Vector3.ZERO, 0.015))
		for i: int in N:
			var c: String = ["gloss#c5402f", "gloss#2f6f86", "gloss#e2ad3b", "gloss#3e7a5e", "gloss#c5662f", "gloss#e8edf0"][i]
			_pairs.append(part("ski_%d" % i, func(b: Bits) -> void:
				var h: float = 1.72 - 0.05 * (i % 3)
				for s: float in [-1.0, 1.0]:
					b.box(c, Vector3(0.018, h - 0.16, 0.095), Vector3(s * 0.022, (h - 0.16) * 0.5, s * 0.02), Vector3.ZERO, 0.006)
					b.box("gloss#2b2320", Vector3(0.0195, 0.05, 0.096), Vector3(s * 0.022, h * 0.70, s * 0.02), Vector3.ZERO, 0.004)
					b.sheet(c, 3, 7, func(u: float, v: float) -> Vector3: return Vector3(s * (0.022 + 0.085 * v * v), h - 0.165 + v * 0.17, s * 0.02 + (u - 0.5) * 0.094 * sqrt(1.0 - v * v * 0.9)))
					b.box(STEEL, Vector3(0.05, 0.12, 0.07), Vector3(s * 0.05, h * 0.42, s * 0.02), Vector3.ZERO, 0.008)
				b.box("soft#2b2320", Vector3(0.075, 0.035, 0.125), Vector3(0, h * 0.62, 0), Vector3.ZERO, 0.008)))

	const TALL := 1.66

	static func _hit(i: int) -> float:
		return 0.36 + i * 0.36

	## How far a pair leans when its tips rest on the next one, which leans `next` itself (radians).
	static func _rests(next: float) -> float:
		return next + asin(clampf((STEP - 0.05) * cos(next) / TALL, 0.0, 1.0))

	func pose(t: float) -> void:
		# Each waits for the one before. The last thinks it over, and stays; so the others lie on it.
		var push: float = _hit(N - 2)
		var next: float = deg_to_rad(8.0) * absf(sin((t - push) * 2.5)) * exp(-(t - push) * 1.1) * (1.0 - ramp(t, 4.2, 5.2)) if t > push else 0.0
		for i: int in range(N - 1, -1, -1):
			var a: float = next
			if i < N - 1:
				var from: float = _hit(i - 1) if i > 0 else -0.55
				var touch: float = _rests(0.0)
				var k: float = maxf(t - from, 0.0) / (_hit(i) - from)
				a = minf(touch * k * k, _rests(next))
			next = a
			_pairs[i].position = Vector3(-1.22 + i * STEP, 0.0, 0.0)
			_pairs[i].basis = Basis(Vector3.BACK, -a)


# --- A hat in the wind ----------------------------------------------------------------------------------------------

class Hat extends Moment:
	const HIT := 0.85
	var _hat: Node3D
	var _coat: Node3D
	var _stand: Node3D

	func build() -> void:
		half = Vector3(1.12, 1.14, 0.74)
		length = 4.6
		solids = [[Vector3(0.42, 0.9, 0), Vector3(0.36, 1.8, 0.36)]]
		cues = [[0.05, "ri_hat_flight", "whoosh", 1.7, -20.0], [HIT, "ri_hat_lands", "tick", 0.75, -9.0], [3.0, "ri_coat_slips", "sweep", 1.0, -11.0]]
		_stand = pivot(Vector3(0.42, 0, 0))
		part("stand", func(b: Bits) -> void:
			b.rod("wood:#8a5a3a", Vector3(0, 0.05, 0), Vector3(0, 1.72, 0), 0.032)
			b.ball("wood:#8a5a3a", 0.05, Vector3(0, 1.75, 0))
			b.turned("wood:#8a5a3a", [Vector2(0.02, 0.9), Vector2(0.045, 0.92), Vector2(0.05, 0.95), Vector2(0.045, 0.98), Vector2(0.02, 1.0)])
			for i: int in 4:
				var d := Vector3(cos(TAU * i / 4.0 + 0.4), 0, sin(TAU * i / 4.0 + 0.4))
				b.tube("wood:#8a5a3a", PackedVector3Array([Vector3(0, 0.30, 0) + d * 0.02, Vector3(0, 0.20, 0) + d * 0.18, Vector3(0, 0.03, 0) + d * 0.27]), 0.022, 8, 0.1)
				b.tube("wood:#8a5a3a", PackedVector3Array([Vector3(0, 1.45, 0) + d * 0.02, Vector3(0, 1.46, 0) + d * 0.15, Vector3(0, 1.58, 0) + d * 0.20]), 0.015, 8, 0.05)
				b.ball("wood:#8a5a3a", 0.024, Vector3(0, 1.59, 0) + d * 0.20, Vector3.ONE, 10)
			# The umbrella leaning in its corner.
			b.rod("soft#3a4656", Vector3(-0.22, 0.10, 0.10), Vector3(-0.10, 0.74, 0.05), 0.034)
			b.rod(STEEL, Vector3(-0.232, 0.03, 0.105), Vector3(-0.22, 0.10, 0.10), 0.009)
			b.tube("wood:#5d4632", PackedVector3Array([Vector3(-0.10, 0.74, 0.05), Vector3(-0.085, 0.86, 0.045), Vector3(-0.02, 0.88, 0.04), Vector3(-0.01, 0.81, 0.04)]), 0.013, 8, 0.04)
			# A scarf that stays where it was put.
			b.sheet("soft#e2ad3b", 5, 12, func(u: float, v: float) -> Vector3: return Vector3(-0.17 - 0.03 * sin(v * 3.0) + (u - 0.5) * 0.12, 1.50 - v * 0.74, -0.09 + 0.015 * sin(u * 8.0 + v * 4.0)))
			b.sheet("soft#e2ad3b", 5, 9, func(u: float, v: float) -> Vector3: return Vector3(-0.21 + (u - 0.5) * 0.11, 1.50 - v * 0.52, -0.14 + 0.012 * sin(u * 8.0 + v * 5.0))), _stand)
		_coat = part("coat", func(b: Bits) -> void:
			# Hangs by its collar: narrow shoulders, wide folds, two sleeves.
			b.sheet("soft#2f5f74", 36, 12, func(u: float, v: float) -> Vector3:
				var a: float = lerpf(-0.16, TAU + 0.10, u) + PI * 0.5
				var r: float = 0.012 * (1.0 - u) + lerpf(0.07, 0.17, smoothstep(0.0, 0.25, v)) + 0.07 * v + 0.022 * v * sin(a * 7.0)
				return Vector3(cos(a) * r * 1.15, -v * 0.92, sin(a) * r * 0.62))
			for s: float in [-1.0, 1.0]:
				b.tube("soft#2f5f74", PackedVector3Array([Vector3(s * 0.12, -0.10, 0), Vector3(s * 0.23, -0.24, 0.02), Vector3(s * 0.26, -0.50, 0.03), Vector3(s * 0.25, -0.66, 0.05)]), 0.062, 12, 0.1)
				b.tube("soft#d8c9a8", PackedVector3Array([Vector3(s * 0.25, -0.63, 0.047), Vector3(s * 0.25, -0.69, 0.053)]), 0.068, 12)
			b.add("soft#d8c9a8", KitMesh.lathe(PackedVector3Array([Vector3(0.06, -0.05, 0), Vector3(0.12, -0.05, 0), Vector3(0.135, -0.005, 0), Vector3(0.105, 0.035, 0), Vector3(0.07, 0.02, 0)]), 20), Transform3D(Basis.from_scale(Vector3(1.1, 1, 0.75)), Vector3.ZERO))
			for i: int in 4:
				b.ball("gloss#c9a24a", 0.017, Vector3(0.05, -0.20 - i * 0.15, 0.115 + i * 0.013), Vector3(1, 1, 0.5), 10))
		_hat = part("hat", func(b: Bits) -> void:
			b.turned("soft#7a3b34", [Vector2(0, 0), Vector2(0.12, 0.0), Vector2(0.235, -0.012), Vector2(0.25, 0.0), Vector2(0.24, 0.012), Vector2(0.135, 0.018), Vector2(0.125, 0.10), Vector2(0.105, 0.155), Vector2(0.06, 0.150), Vector2(0, 0.135)], Vector3.ZERO, Vector3.ZERO, 30)
			b.turned("soft#efe3c8", [Vector2(0.134, 0.02), Vector2(0.139, 0.024), Vector2(0.134, 0.058), Vector2(0.128, 0.062)], Vector3.ZERO, Vector3.ZERO, 30))

	func pose(t: float) -> void:
		# Once round the stand's top, and home. The coat, which had only been waiting for it, goes.
		var peg := Vector3(0.42, 1.735, 0.0)
		var k: float = ramp(t, 0.0, HIT)
		var sway: float = 2.4 * ring(t, HIT, 1.6, 1.4) * ramp(t, HIT, HIT + 0.05)
		_stand.basis = rot(0, 0, -sway)
		var spin: float = 520.0 * (1.0 - pow(1.0 - ramp(t, 0.0, 2.6), 2.0))
		var from := Vector3(-0.66, 1.62, 0.18)
		var at: Vector3 = from.lerp(peg, k) + Vector3(0, 0.24 * hop(t, 0.0, HIT), 0.10 * hop(t, 0.0, HIT))
		var wob: float = 15.0 * ring(t, HIT, 2.2, 1.5) * ramp(t, HIT, HIT + 0.03)
		_hat.position = at if t < HIT else _stand.transform * (peg - _stand.position) + Vector3(0, 0.008, 0)
		_hat.basis = rot(lerpf(-38.0, 0.0, k) + wob, 0, lerpf(-32.0, 7.0, k)) * rot(0, spin, 0)
		var s: float = fall(t, 2.5, 3.0)
		var crumple: float = ease_(t, 2.92, 3.4)
		_coat.position = Vector3(0.42 + 0.17, lerpf(1.52, 0.86, s) - 0.52 * crumple, 0.12 + 0.12 * s)
		_coat.scale = Vector3(1.0 + 0.5 * crumple, 1.0 - 0.64 * crumple, 1.0 + 0.9 * crumple)
		_coat.basis = rot(-6.0 * s + 34.0 * crumple, 24.0, -8.0 * s * (1.0 - crumple)) * Basis.from_scale(_coat.scale)


# --- A bath, foam and all -----------------------------------------------------------------------------------------------

class Bath extends Moment:
	const RIM := 0.70
	const N := 9
	var _bubbles: Array[Node3D] = []
	var _duck: Node3D
	static var _soap: StandardMaterial3D

	func build() -> void:
		half = Vector3(1.28, 0.98, 0.84)
		length = 5.2
		solids = [[Vector3(0, 0.36, 0), Vector3(1.9, 0.72, 0.95)]]
		for i: int in N:
			cues.append([_pop(i), "ri_bubble_pop", "pop", 1.5 + 0.09 * (i % 4), -17.0])
		cues.append([4.15, "ri_duck_squeak", "rubber_duck", 1.0, -8.0])
		part("tub", func(b: Bits) -> void:
			var long := Transform3D(Basis.from_scale(Vector3(1.95, 1, 1)), Vector3(0, 0.12, 0))
			b.add("gloss#eef0ee", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.28, 0.0, 0), Vector3(0.36, 0.06, 0), Vector3(0.42, 0.30, 0), Vector3(0.45, 0.54, 0)]), 40), long)
			b.add("gloss#fafaf6", KitMesh.lathe(PackedVector3Array([Vector3(0.45, 0.535, 0), Vector3(0.485, 0.54, 0), Vector3(0.495, 0.56, 0), Vector3(0.485, 0.582, 0), Vector3(0.45, 0.585, 0), Vector3(0.425, 0.56, 0), Vector3(0.40, 0.40, 0), Vector3(0, 0.40, 0)]), 40), long)
			b.add("gloss#2f6f86", KitMesh.lathe(PackedVector3Array([Vector3(0.421, 0.29, 0), Vector3(0.4255, 0.30, 0), Vector3(0.4395, 0.41, 0), Vector3(0.436, 0.42, 0)]), 40), long)
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					b.tube("gloss#c9a24a", PackedVector3Array([Vector3(x * 0.50, 0.20, z * 0.24), Vector3(x * 0.62, 0.15, z * 0.32), Vector3(x * 0.60, 0.05, z * 0.32), Vector3(x * 0.66, 0.02, z * 0.36)]), 0.035, 10, 0.05)
			# The tap, and a towel over the end.
			b.tube("gloss#c9a24a", PackedVector3Array([Vector3(-1.05, 0.0, 0), Vector3(-1.05, 0.98, 0), Vector3(-0.78, 0.98, 0), Vector3(-0.78, 0.88, 0)]), 0.026, 12, 0.08)
			for z: float in [-0.09, 0.09]:
				b.rod("gloss#c9a24a", Vector3(-1.05, 0.88, 0), Vector3(-1.05, 0.88, z), 0.018)
				b.ball("gloss#eef0ee", 0.034, Vector3(-1.05, 0.88, z * 1.15), Vector3(1, 1, 0.8), 12)
			b.sheet("soft#c5662f", 8, 16, func(u: float, v: float) -> Vector3:
				var s: float = (v - 0.42) * 0.95
				var side: float = signf(s)
				var over: float = clampf(absf(s) / 0.07, 0.0, 1.0)
				return Vector3(0.93 + side * 0.052 * over + 0.02 * absf(s) * side, RIM + 0.022 - maxf(absf(s) - 0.05, 0.0) - 0.012 * over, (u - 0.5) * 0.36 + 0.02 * sin(v * 5.0)))
			# Foam.
			var rng := RandomNumberGenerator.new()
			rng.seed = 7
			for i: int in 46:
				var a: float = i * 2.399
				var r: float = sqrt(i / 46.0)
				b.ball("soft#f7fafc", rng.randf_range(0.06, 0.115), Vector3(cos(a) * r * 0.74, 0.60 + 0.09 * (1.0 - r) + rng.randf_range(-0.015, 0.03), sin(a) * r * 0.35), Vector3.ONE, 12)
			# A mat, a brush on a stick, and a stool with the soap.
			b.box("soft#7fa7ae", Vector3(0.74, 0.022, 0.24), Vector3(0.05, 0.012, 0.62), Vector3(0, 3, 0), 0.008))
		_duck = part("duck", func(b: Bits) -> void:
			var y := "gloss#f0bd2f"
			b.ball(y, 0.12, Vector3(0, 0.05, 0), Vector3(1.25, 0.82, 1.0), 20)
			b.ball(y, 0.05, Vector3(-0.135, 0.10, 0), Vector3(1.0, 1.0, 0.8), 12)
			b.ball(y, 0.08, Vector3(0.085, 0.175, 0), Vector3.ONE, 18)
			for z: float in [-1.0, 1.0]:
				b.ball("gloss#1d1b1a", 0.012, Vector3(0.143, 0.198, z * 0.040), Vector3.ONE, 8)
				b.ball("gloss#e2a81f", 0.06, Vector3(-0.02, 0.07, z * 0.105), Vector3(1.2, 0.7, 0.4), 12)
			b.ball("gloss#e0672a", 0.034, Vector3(0.170, 0.168, 0), Vector3(1.2, 0.45, 1.15), 12))
		if _soap == null:
			_soap = StandardMaterial3D.new()
			_soap.resource_name = "rime_moment_soap"
			_soap.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			_soap.albedo_color = Color(0.86, 0.90, 1.0, 0.26)
			_soap.roughness = 0.05
			_soap.metallic_specular = 0.9
			_soap.emission_enabled = true
			_soap.emission = Color(0.10, 0.12, 0.16)
			_soap.rim_enabled = true
			_soap.rim = 1.0
			_soap.rim_tint = 0.2
		for i: int in N:
			var bub: MeshInstance3D = part("bubble", func(b: Bits) -> void: b.ball("soft#ffffff", 0.1, Vector3.ZERO, Vector3.ONE, 20))
			bub.material_override = _soap
			bub.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_bubbles.append(bub)

	static func _pop(i: int) -> float:
		return [0.9, 1.35, 1.55, 2.1, 2.3, 2.75, 3.05, 3.2, 3.75][i]

	func pose(t: float) -> void:
		# They rise a little further, and each has its moment. The last one is on the duck's head.
		for i: int in N:
			var a: float = i * 2.1
			var end: float = _pop(i)
			var up: float = 0.10 * minf(t, end)
			var at := Vector3(-0.55 + i * 0.145, 1.02 + 0.40 * absf(sin(a * 1.3)), 0.30 * sin(a))
			var r: float = 0.55 + 0.75 * fposmod(i * 0.618, 1.0)
			if i == N - 1:
				at = Vector3(0.385, 1.02, 0.02)
				up = 0.0
				r = 0.8
			_bubbles[i].visible = t < end
			_bubbles[i].position = at + Vector3(0.03 * sin(t * 1.3 + a) - 0.03 * sin(a), up, 0)
			_bubbles[i].scale = Vector3.ONE * r * (1.0 + 0.10 * ramp(t, end - 0.06, end))
		var bob: float = 0.03 * sin(maxf(t - 3.75, 0.0) * 6.0) * exp(-maxf(t - 3.75, 0.0) * 2.0)
		_duck.position = Vector3(0.30, 0.70 - bob, 0.02)
		_duck.basis = rot(0, lerpf(0.0, -62.0, ease_(t, 3.95, 4.5)), 0) * rot(0, 0, 90.0 * bob)


# --- Summer on Rime ---------------------------------------------------------------------------------------------------------

class Deckchair extends Moment:
	const CLAP := 1.62
	var _back: Node3D
	var _leg: Node3D
	var _cloth: Array[Node3D] = []
	var _shade: Node3D
	var _ribs: Array[Node3D] = []

	func build() -> void:
		half = Vector3(1.46, 1.16, 0.98)
		length = 4.4
		solids = [[Vector3(-0.35, 0.3, 0), Vector3(1.2, 0.6, 0.7)], [Vector3(0.68, 0.9, -0.2), Vector3(0.12, 1.8, 0.12)]]
		cues = [[1.0, "ri_deckchair_creak", "squeak", 0.6, -14.0], [CLAP, "ri_deckchair_clap", "clunk", 1.5, -4.0], [3.15, "ri_parasol_shut", "whoosh", 1.3, -13.0]]
		part("things", func(b: Bits) -> void:
			# A stool with a cold drink. Very cold.
			b.cyl("wood:#c9a878", 0.20, 0.035, Vector3(0.52, 0.42, 0.34))
			for k: int in 3:
				var a: float = TAU * k / 3.0 + 0.3
				b.rod("wood:#c9a878", Vector3(0.52 + cos(a) * 0.17, 0, 0.34 + sin(a) * 0.17), Vector3(0.52 + cos(a) * 0.11, 0.43, 0.34 + sin(a) * 0.11), 0.017)
			b.turned("gloss#f1b13a", [Vector2(0, 0), Vector2(0.045, 0), Vector2(0.058, 0.15), Vector2(0, 0.15)], Vector3(0.50, 0.458, 0.34))
			b.turned("gloss#dfeaf0", [Vector2(0.0585, 0.145), Vector2(0.061, 0.15), Vector2(0.063, 0.185), Vector2(0.059, 0.187)], Vector3(0.50, 0.458, 0.34))
			b.rod("gloss#c5402f", Vector3(0.49, 0.50, 0.34), Vector3(0.44, 0.74, 0.33), 0.007)
			b.turned("soft#e06a7a", [Vector2(0.075, 0), Vector2(0.04, 0.02), Vector2(0, 0.04)], Vector3(0.55, 0.69, 0.35), Vector3(0, 0, -22), 8)
			b.rod("wood:#c9a878", Vector3(0.52, 0.52, 0.345), Vector3(0.565, 0.73, 0.35), 0.004, 6)
			# Sun glasses, folded on a book; a towel on the snow.
			b.box("soft#2f6f86", Vector3(0.15, 0.03, 0.11), Vector3(0.60, 0.472, 0.26), Vector3(0, 28, 0), 0.004)
			b.box("soft#e2ad3b", Vector3(1.4, 0.018, 0.44), Vector3(-0.3, 0.012, 0.62), Vector3(0, -3, 0), 0.006)
			for i: int in 5:
				b.box("soft#efe3c8", Vector3(0.07, 0.020, 0.442), Vector3(-0.86 + i * 0.28, 0.0125, 0.62 + (-0.56 + i * 0.28) * 0.052), Vector3(0, -3, 0), 0.004)
			# The parasol's pole, in a foot of ice.
			b.cyl("soft#dfe9f0", 0.2, 0.12, Vector3(0.68, 0, -0.2))
			b.rod("wood:#e8e0d0", Vector3(0.68, 0.05, -0.2), Vector3(0.68, 2.10, -0.2), 0.024)
			b.ball("gloss#c9a24a", 0.035, Vector3(0.68, 2.12, -0.2)))
		_back = part("frame_back", func(b: Bits) -> void:
			for z: float in [-0.29, 0.29]:
				b.box("wood:#c9a878", Vector3(0.05, 1.46, 0.035), Vector3(0, 0.0, z))
			for y: float in [-0.70, 0.70]:
				b.rod("wood:#c9a878", Vector3(0, y, -0.29), Vector3(0, y, 0.29), 0.018))
		_leg = part("frame_leg", func(b: Bits) -> void:
			for z: float in [-0.245, 0.245]:
				b.box("wood:#b08f62", Vector3(0.05, 1.18, 0.035), Vector3(0, 0.0, z))
			for y: float in [-0.56, 0.56]:
				b.rod("wood:#b08f62", Vector3(0, y, -0.245), Vector3(0, y, 0.245), 0.018)
			b.ball(STEEL, 0.022, Vector3(0, 0.05, 0.265), Vector3(1, 1, 0.6), 10))
		# The canvas: twelve strips across, laid along its sag again and again as the chair folds.
		for i: int in 14:
			_cloth.append(part("strip", func(b: Bits) -> void:
				for s: int in 7:
					b.box("soft#c5402f" if s % 2 == 0 else "soft#f3ead8", Vector3(1.0, 0.012, 0.0645), Vector3(0, 0, (s - 3) * 0.064), Vector3.ZERO, 0.001)))
		_shade = pivot(Vector3(0.68, 2.02, -0.2))
		for i: int in 10:
			var rib: Node3D = pivot(Vector3.ZERO, _shade)
			rib.basis = rot(0, i * 36.0, 0)
			var leaf: Node3D = part("leaf_%d" % (i % 2), func(b: Bits) -> void:
				b.sheet("soft#c5402f" if i % 2 == 0 else "soft#f3ead8", 4, 5, func(u: float, v: float) -> Vector3:
					var a: float = (u - 0.5) * deg_to_rad(36.5)
					var r: float = 0.02 + v * 0.72
					return Vector3(cos(a) * r, 0.07 - 0.20 * v * v - 0.02 * v * (1.0 - 4.0 * (u - 0.5) * (u - 0.5)) * -1.0, sin(a) * r))
				b.sheet("soft#f3ead8", 4, 1, func(u: float, v: float) -> Vector3:
					var a: float = (u - 0.5) * deg_to_rad(36.5)
					return Vector3(cos(a) * 0.74, -0.13 - v * (0.05 + 0.02 * sin(u * PI)), sin(a) * 0.74)), rib)
			_ribs.append(leaf)

	func pose(t: float) -> void:
		# It was never really open. Then the parasol sees no point in it either.
		var shut: float = 0.10 * ease_(t, 0.9, 1.25) + 0.90 * fall(t, 1.25, CLAP)
		var bounce: float = 0.02 * hop(t, CLAP, CLAP + 0.16)
		var a: float = lerpf(56.0, 86.5, shut - bounce)      # the back's lean from upright
		var c: float = lerpf(-58.0, -90.0, shut - bounce)     # the legs' lean
		var cross := Vector3(-0.52, lerpf(0.40, 0.055, shut) + bounce, -0.02)
		_back.basis = rot(0, 0, a)
		_back.position = cross + _back.basis * Vector3(0, 0.10, 0)
		_back.position.y = maxf(_back.position.y, 0.03)
		_leg.basis = rot(0, 0, c)
		_leg.position = cross + _leg.basis * Vector3(0, -0.02, 0)
		var top: Vector3 = _back.transform * Vector3(0, 0.70, 0)
		var low: Vector3 = _leg.transform * Vector3(0, 0.56, 0)
		var sag: float = lerpf(0.20, 0.015, shut)
		var prev: Vector3 = top
		for i: int in 14:
			var u: float = (i + 1) / 14.0
			var next: Vector3 = top.lerp(low, u) - Vector3(0, sag * 4.0 * u * (1.0 - u), 0)
			var d: Vector3 = next - prev
			_cloth[i].transform = Transform3D(Basis(d, d.normalized().cross(Vector3.FORWARD).normalized() * -1.0, Vector3.BACK), (prev + next) * 0.5)
			prev = next
		var fold: float = fall(t, 2.75, 3.2) - 0.05 * hop(t, 3.2, 3.45)
		for r: Node3D in _ribs:
			r.basis = rot(0, 0, -74.0 * fold) * Basis.from_scale(Vector3(1.0, 1.0, lerpf(1.0, 0.34, fold)))
		_shade.position.y = 2.02 - 0.03 * fold


# --- Higher -----------------------------------------------------------------------------------------------------------------------

class Swing extends Moment:
	const TOP := 2.18
	const L := 1.72
	var _seat: Node3D
	var _snow: Node3D

	func build() -> void:
		half = Vector3(1.44, 1.26, 1.14)
		length = 8.4
		solids = [[Vector3(0, 1.0, -0.92), Vector3(1.1, 2.0, 0.14)], [Vector3(0, 1.0, 0.92), Vector3(1.1, 2.0, 0.14)]]
		for i: int in 5:
			cues.append([0.55 + i * 1.32, "ri_swing_creak", "squeak", 0.62 - 0.02 * i, -13.0 - i * 2.5])
		var side: Node3D = pivot(Vector3.ZERO)  # seen from the side: it is all in the arc
		side.basis = rot(0, 90, 0)
		part("frame", func(b: Bits) -> void:
			for x: float in [-1.0, 1.0]:
				for z: float in [-1.0, 1.0]:
					b.rod("gloss#3e7a8a", Vector3(x * 0.96, 0, z * 0.60), Vector3(x * 0.86, TOP, z * 0.02), 0.042)
				b.rod("gloss#3e7a8a", Vector3(x * 0.925, 0.72, -0.39), Vector3(x * 0.925, 0.72, 0.39), 0.026)
				b.ball("soft#eef4fa", 0.075, Vector3(x * 0.86, TOP + 0.045, 0), Vector3(1.2, 0.5, 1), 12)
			b.rod("gloss#e2ad3b", Vector3(-0.90, TOP, 0), Vector3(0.90, TOP, 0), 0.046)
			b.box("soft#eef4fa", Vector3(1.3, 0.05, 0.07), Vector3(0.0, TOP + 0.055, 0), Vector3.ZERO, 0.022)
			for x: float in [-0.27, 0.27]:
				b.rod(STEEL, Vector3(x, TOP - 0.02, 0), Vector3(x, TOP - 0.075, 0), 0.016), side)
		_seat = pivot(Vector3(0, TOP - 0.07, 0), side)
		part("seat", func(b: Bits) -> void:
			for x: float in [-0.27, 0.27]:
				for i: int in 26:  # chain, link by link
					b.add(STEEL, KitMesh.bevel_box(Vector3(0.026, 0.075, 0.010) if i % 2 == 0 else Vector3(0.010, 0.075, 0.026), 0.004), KitMesh.xf(Vector3(x, -0.03 - i * 0.0645, 0)))
				b.rod(STEEL, Vector3(x, -L + 0.05, 0), Vector3(x, -L - 0.02, 0), 0.014)
			b.box("wood:#b5482f", Vector3(0.66, 0.045, 0.24), Vector3(0, -L - 0.02, 0), Vector3.ZERO, 0.014)
			b.box("wood:#efe3c8", Vector3(0.10, 0.047, 0.242), Vector3(0, -L - 0.02, 0), Vector3.ZERO, 0.004), _seat)
		_snow = part("snow", func(b: Bits) -> void: b.ball("soft#f2f7fc", 0.13, Vector3.ZERO, Vector3(1.5, 0.42, 0.75), 16), side)

	func pose(t: float) -> void:
		# From as high as it went, down and through, a little less each time, until it has had enough.
		var w: float = 2.38
		var a: float = 49.0 * cos(t * w) * exp(-t * 0.36) * (1.0 - ease_(t, 6.6, 8.3))
		_seat.basis = rot(-a)
		# The snow on the seat rides along once, and gets off at the far end.
		var off: float = 1.18
		var on: Transform3D = _seat.transform * Transform3D(Basis(), Vector3(0.05, -L + 0.045, 0))
		if t < off:
			_snow.transform = on
			return
		var b0: float = 49.0 * cos(off * w) * exp(-off * 0.36)
		var start: Vector3 = Vector3(0, TOP - 0.07, 0) + rot(-b0) * Vector3(0.05, -L + 0.045, 0)
		var f: float = ramp(t, off, off + 0.5)
		_snow.position = Vector3(start.x, lerpf(start.y, 0.03, f * f), start.z + 0.04 * f)
		_snow.basis = rot(-b0 * (1.0 - f)) * Basis.from_scale(Vector3(lerpf(1.0, 1.25, ramp(t, off + 0.45, off + 0.55)), lerpf(1.0, 0.7, ramp(t, off + 0.45, off + 0.55)), lerpf(1.0, 1.4, ramp(t, off + 0.45, off + 0.55))))
