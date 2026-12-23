extends RefCounted
## [tw-sea] The bigger things people built along Tidewell's shores, and what the sea left there
## (outskirts_plan.gd: mark, seamark, ribs, drift, fence, pots, marram, pontoon). Same rules as
## outskirts_meshes.gd: y = 0 is the ground or the waterline, +Z the front, one mesh per look and
## state. Walls are laid board by board and roofs are waved sheet; a far piece gets plain boxes.

const WOOD := "wood:#8a6b4c"
const WOOD_D := "wood:#5f4836"
const WOOD_GREY := "wood:#8d8478"
const LIME := "wood:#cdc6b4"
const TAR := "wood:#403b37"
const ROPE := "wood:#a08a60"
const STONE := "coral:#a19a8c"  # the kit's mottled living stone, in the grey of the island's own


static func X(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


static func _lite(b: KitMesh.Builder) -> bool:
	return b.has_meta("lite")


static func board(b: KitMesh.Builder, key: String, size: Vector3, t: Transform3D) -> void:
	b.add(key, KitMesh._prim("twsea_box_%s" % size, plain_box.bind(size)), t)


static func plain_box(size: Vector3) -> Array:
	var h: Vector3 = size * 0.5
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for axis: int in 3:
		for sgn: float in [-1.0, 1.0]:
			var nrm := Vector3.ZERO
			nrm[axis] = sgn
			var u := Vector3.ZERO
			u[(axis + 1) % 3] = 1.0
			var w: Vector3 = nrm.cross(u)
			var base: int = v.size()
			for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
				v.append((nrm + u * q.x + w * q.y) * h)
				n.append(nrm)
				c.append(Color(0.0, 1.0, 0.0))
				uv.append(Vector2(q.x * h[(axis + 1) % 3], q.y * h[(axis + 2) % 3]))
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
	return [v, n, c, uv, idx]


## A wall of upright boards, w wide and h high, its foot in the middle at t's origin, facing t's
## +Z. gone: share of boards missing (dark behind them); top: board ends follow this line,
## Callable(x) -> height, for a gable.
static func boards(b: KitMesh.Builder, key: String, w: float, h: float, t: Transform3D, gone: float = 0.0, top: Callable = Callable(), seed_: int = 0) -> void:
	if _lite(b):
		if top.is_valid():
			for k: int in 6:
				var x0: float = w * ((k + 0.5) / 6.0 - 0.5)
				board(b, key, Vector3(w / 6.0, float(top.call(x0)), 0.06), t * X(Vector3(x0, float(top.call(x0)) * 0.5, 0)))
		else:
			board(b, key, Vector3(w, h, 0.06), t * X(Vector3(0, h * 0.5, 0)))
		return
	var n: int = maxi(2, roundi(w / 0.21))
	var bw: float = w / n
	for k: int in n:
		var r: float = fposmod(sin((k + 1.7) * 12.9898 + seed_ * 3.1) * 43758.5453, 1.0)
		if r < gone:
			continue
		var x: float = w * ((k + 0.5) / n - 0.5)
		var hh: float = float(top.call(x)) if top.is_valid() else h
		var short: float = 0.35 * hh if gone > 0.0 and r > 0.93 else 0.0  # a board broken off half way
		board(b, key, Vector3(bw - 0.014, hh - short, 0.032 + 0.012 * r), t * X(Vector3(x, (hh - short) * 0.5 + short, 0.0), Vector3(0, 0, (r - 0.5) * (2.4 if gone > 0.0 else 0.5))))


## A sheet of waved iron, w across the waves and l down the slope, lying in t's XZ plane.
static func sheet(b: KitMesh.Builder, key: String, w: float, l: float, t: Transform3D) -> void:
	if _lite(b):
		board(b, key, Vector3(w, 0.04, l), t)
		return
	b.add(key, KitMesh._prim("twsea_sheet_%.2f_%.2f" % [w, l], _sheet.bind(w, l)), t)


static func _sheet(w: float, l: float) -> Array:
	var n: int = maxi(4, roundi(w / 0.0825))
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var amp: float = 0.024
	for side: float in [1.0, -1.0]:
		var base: int = v.size()
		for i: int in n + 1:
			var x: float = w * (float(i) / n - 0.5)
			var a: float = x / 0.247 * TAU
			var nrm: Vector3 = Vector3(sin(a) * amp * TAU / 0.247, 1.0, 0.0).normalized() * side
			for j: int in 3:
				v.append(Vector3(x, cos(a) * amp - (0.004 if side < 0.0 else 0.0), l * (0.5 * j - 0.5)))
				nn.append(nrm)
				c.append(Color(0.85 if j != 1 else 0.0, 1.0, 0.0))
				uv.append(Vector2(x, l * 0.5 * j))
		for i: int in n:
			for j: int in 2:
				var p: int = base + i * 3 + j
				if side > 0.0:
					idx.append_array([p, p + 3, p + 4, p, p + 4, p + 1])
				else:
					idx.append_array([p, p + 4, p + 3, p, p + 1, p + 4])
	return [v, nn, c, uv, idx]


## A pitched roof of waved iron over a w (ridge, along X) by d box whose eaves are at t's origin.
## holes: [slope 0 back 1 front, sheet number] left out, their rafters bare.
static func gable_roof(b: KitMesh.Builder, key: String, w: float, d: float, rise: float, t: Transform3D, holes: Array = [], over: float = 0.3) -> void:
	var run: float = d * 0.5 + over
	var sl: float = sqrt(run * run + rise * rise)
	var pitch: float = rad_to_deg(atan2(rise, run))
	var n: int = maxi(1, roundi((w + over * 2.0) / 1.0))
	var sw: float = (w + over * 2.0) / n
	for s: int in 2:
		var sg: float = -1.0 if s == 0 else 1.0
		var mid := Vector3(0, rise * 0.5, sg * run * 0.5)
		for k: int in n:
			var x: float = (w + over * 2.0) * ((k + 0.5) / n - 0.5)
			if [s, k] in holes:
				continue
			sheet(b, key, sw + 0.05, sl, t * X(mid + Vector3(x, 0.05 + 0.006 * (k % 2), 0), Vector3(sg * pitch, 0, 0)))
		for k: int in 4:
			b.box(WOOD_D, Vector3(0.07, 0.1, sl - 0.1), t * X(mid + Vector3(w * (k / 3.0 - 0.5), -0.03, 0), Vector3(sg * pitch, 0, 0)), 0.01)
	b.box(key, Vector3(w + over * 2.0 + 0.04, 0.05, 0.34), t * X(Vector3(0, rise + 0.075, 0)), 0.02)


static func gable_top(d: float, h: float, rise: float) -> Callable:
	return func(x: float) -> float: return h + rise * (1.0 - absf(x) / (d * 0.5)) * (d * 0.5) / (d * 0.5 + 0.3)


static func window(b: KitMesh.Builder, w: float, h: float, t: Transform3D, lit: bool, shut: bool = false) -> void:
	b.box("trim:warm" if lit else "paint:#23272a", Vector3(w, h, 0.03), t, 0.004)
	if shut:
		board(b, WOOD_GREY, Vector3(w + 0.3, 0.2, 0.03), t * X(Vector3(0, h * 0.2, 0.05), Vector3(0, 0, 11)))
		board(b, WOOD, Vector3(w + 0.26, 0.18, 0.03), t * X(Vector3(0, -h * 0.22, 0.05), Vector3(0, 0, -6)))
	for sx: float in [-1.0, 0.0, 1.0]:
		board(b, LIME, Vector3(0.06 if sx != 0.0 else 0.035, h + 0.1, 0.06), t * X(Vector3(sx * w * 0.5, 0, 0.01)))
	for sy: float in [-1.0, 1.0]:
		board(b, LIME, Vector3(w + 0.12, 0.06, 0.07), t * X(Vector3(0, sy * h * 0.5, 0.01)))


## A course of field stones: a low wall, for footings.
static func rubble(b: KitMesh.Builder, w: float, h: float, th: float, t: Transform3D) -> void:
	board(b, STONE, Vector3(w, h, th * 0.8), t * X(Vector3(0, h * 0.5, 0)))
	if _lite(b):
		return
	var rows: int = maxi(1, roundi(h / 0.32))
	var n: int = maxi(2, roundi(w / 0.52))
	for j: int in rows:
		for k: int in n:
			var x: float = w * ((k + 0.5 + 0.25 * (j % 2)) / n - 0.5)
			if x > w * 0.5 - 0.1:
				continue
			for sz: float in [1.0]:  # its outer face
				var s: float = 0.24 + 0.05 * ((k * 7 + j * 3) % 3)
				b.add(STONE, KitMesh.pebble((k + j) % 3), t * Transform3D(Basis(Vector3.UP, k * 1.3 + j).scaled(Vector3(s * 1.15, s * 0.95, s * 0.6)), Vector3(x, h * (j + 0.12) / rows, sz * th * 0.36)))


# --- Marks: one big thing per stretch of land ----------------------------------------------

static func mark(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	match variant:
		0: _salt_mill(b, restored)
		1: _daymark(b, restored)
		2: _net_loft(b, restored)
		3: _hull_house(b, restored)
		4: _water_tower(b, restored)
		5: _lookout(b, restored)


## The wind pump that filled the salt pans: a boarded tower, four lattice sails.
static func _salt_mill(b: KitMesh.Builder, restored: bool) -> void:
	var h: float = 9.2
	var r0: float = 2.7
	var r1: float = 1.55
	rubbl_ring(b, r0 + 0.25, 0.9)
	var sides: int = 8
	for k: int in sides:
		var a: float = TAU * (k + 0.5) / sides
		var w0: float = 2.0 * r0 * tan(PI / sides)
		var lean: float = rad_to_deg(atan2(r0 - r1, h))
		var c0: float = cos(PI / sides)
		var face: Transform3D = Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3(cos(a) * r0, 0.6, sin(a) * r0) ) * X(Vector3.ZERO, Vector3(-lean, 0, 0))
		var hh: float = h / cos(deg_to_rad(lean))
		var n: int = 1 if _lite(b) else 7
		for i: int in n:
			var gone: bool = not restored and (k * 5 + i * 3) % 13 == 0
			if gone:
				continue
			# Weatherboards: each course a little narrower than the one under it.
			var rows: int = 2 if _lite(b) else 6
			if i > 0 and not _lite(b):
				break
			for j: int in rows * (1 if _lite(b) else 3):
				var nr: int = rows * (1 if _lite(b) else 3)
				if not restored and (k * 7 + j * 5) % 23 == 0:
					continue
				var f: float = (j + 0.5) / nr
				board(b, TAR if (k + j) % 5 != 0 or restored else "wood:#5c554e", Vector3(w0 * lerpf(1.0, r1 / r0, f) + 0.03, hh / nr + 0.03, 0.05), face * X(Vector3(0, hh * f, 0), Vector3(2.5, 0, 0)))
		b.rod(LIME, Vector3(cos(a - PI / sides) * r0 / c0, 0.5, sin(a - PI / sides) * r0 / c0), Vector3(cos(a - PI / sides) * r1 / c0, h + 0.6, sin(a - PI / sides) * r1 / c0), 0.07, 5)
	b.cyl("paint:#22201e", r1 - 0.1, h - 0.4, X(Vector3(0, 0.6, 0)), 0.02, 8)
	# The cap, boat-shaped, and the door.
	var cap: Transform3D = X(Vector3(0, h + 0.6, 0))
	b.cyl(WOOD_D, r1 + 0.28, 0.2, cap, 0.03, 12)
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(r1 + 0.2, 0.2, 1), Vector3(r1 + 0.05, 0.75, 0), Vector3(r1 * 0.72, 1.35, 0), Vector3(r1 * 0.3, 1.75, 0), Vector3(0, 1.85, 0)]), 8 if _lite(b) else 14), cap)
	board(b, WOOD, Vector3(1.0, 2.0, 0.1), X(Vector3(0, 1.6, r0 - 0.03), Vector3(-7, 0, 0)))
	window(b, 0.5, 0.6, X(Vector3(0, 5.6, 2.16), Vector3(-7, 0, 0)), restored)
	# Sails on a windshaft toward +Z.
	var hub := Vector3(0, h + 1.35, r1 + 0.75)
	b.rod("dark_steel", Vector3(0, h + 1.25, 0), hub + Vector3(0, 0, 0.2), 0.14, 8)
	for k: int in 4:
		var t: Transform3D = Transform3D(Basis(Vector3.BACK, TAU * k / 4.0 + 0.35), hub)
		var len_m: float = 5.4
		if not restored and k == 1:
			len_m = 2.4  # snapped
		b.box(WOOD, Vector3(0.13, len_m, 0.13), t * X(Vector3(0, len_m * 0.5, 0)), 0.015)
		var bars: int = int(len_m / 0.52)
		for i: int in range(2, bars):
			if not restored and (i * 3 + k) % 7 == 0:
				continue
			board(b, WOOD_D, Vector3(1.25, 0.05, 0.04), t * X(Vector3(0.52, 0.52 * i, 0.05), Vector3(0, -12, 0)))
		if len_m > 3.0:
			for e: float in [0.45, 0.8, 1.13]:
				board(b, WOOD_D, Vector3(0.04, len_m - 1.1, 0.04), t * X(Vector3(e, len_m * 0.5 + 0.45, 0.07)))
			if restored:
				board(b, LIME, Vector3(1.0, len_m - 1.3, 0.015), t * X(Vector3(0.6, len_m * 0.5 + 0.5, 0.0), Vector3(0, -12, 0)))
			elif k == 2:
				board(b, LIME, Vector3(0.7, 1.7, 0.015), t * X(Vector3(0.7, 1.9, 0.0), Vector3(0, -12, 7)))
	if not restored:
		for i: int in 3:
			board(b, WOOD_D, Vector3(0.12, 2.6, 0.12), X(Vector3(1.6 + 0.4 * i, 0.12, 3.2), Vector3(86, 30 * i, 0)))


static func rubbl_ring(b: KitMesh.Builder, r: float, h: float) -> void:
	b.cyl(STONE, r, h + 1.6, X(Vector3(0, -1.6, 0)), 0.06, 10 if _lite(b) else 16)
	if _lite(b):
		return
	var n: int = int(TAU * r / 0.55)
	for j: int in 2:
		for k: int in n:
			var a: float = TAU * (k + 0.5 * j) / n
			var s: float = 0.26 + 0.05 * ((k * 5 + j) % 3)
			b.add(STONE, KitMesh.pebble((k + j) % 3), Transform3D(Basis(Vector3.UP, -a).scaled(Vector3(s * 0.55, s, s * 1.1)), Vector3(cos(a) * r, h * 0.45 * j - 0.02, sin(a) * r)))


## A daymark: a banded stone tower ships steered by, a ball cage at its head.
static func _daymark(b: KitMesh.Builder, restored: bool) -> void:
	var sides: int = 10 if _lite(b) else 20
	b.add(STONE, KitMesh.lathe(PackedVector3Array([Vector3(3.0, -2.0, 0), Vector3(2.9, 0.5, 1), Vector3(2.5, 0.7, 1), Vector3(2.45, 0.72, 0)]), sides), Transform3D.IDENTITY)
	var h: float = 11.0
	for k: int in 5:
		var y0: float = 0.6 + h * k / 5.0
		var y1: float = 0.6 + h * (k + 1) / 5.0
		var q0: float = lerpf(2.1, 1.25, k / 5.0)
		var q1: float = lerpf(2.1, 1.25, (k + 1) / 5.0)
		var col: String = ("paint:#d9d3c5" if k % 2 == 0 else "paint:#8c3d33") if restored else ("paint:#b9b3a6" if k % 2 == 0 else "paint:#7d4a40")
		b.add(col, KitMesh.lathe(PackedVector3Array([Vector3(q0, y0, 0), Vector3(q1, y1, 0)]), sides), Transform3D.IDENTITY)
		if not _lite(b):  # the stones' courses
			for j: int in 4:
				var f: float = (j + 0.5) / 4.0
				b.add(col, KitMesh.lathe(PackedVector3Array([Vector3(lerpf(q0, q1, f) + 0.004, lerpf(y0, y1, f) - 0.02, 0), Vector3(lerpf(q0, q1, f) + 0.026, lerpf(y0, y1, f), 1), Vector3(lerpf(q0, q1, f), lerpf(y0, y1, f) + 0.02, 0)]), sides), Transform3D.IDENTITY)
	b.cyl(STONE, 1.65, 0.3, X(Vector3(0, h + 0.55, 0)), 0.06, sides)
	b.box(WOOD_D, Vector3(0.95, 1.9, 0.16), X(Vector3(0, 1.6, 2.02), Vector3(-4.4, 0, 0)), 0.02)
	b.cyl("paint:#22201e", 0.3, 0.1, X(Vector3(0, 6.4, 1.62), Vector3(86, 0, 0)), 0.02, 10)
	var c := Vector3(0, h + 3.1, 0)
	var tilt: Transform3D = X(Vector3(0, h + 0.85, 0), Vector3.ZERO if restored else Vector3(9, 0, -13))
	b.rod("dark_steel", tilt * Vector3.ZERO, tilt * Vector3(0, 3.7, 0), 0.08, 6)
	c = tilt * Vector3(0, 2.2, 0)
	for k: int in 6:
		if not restored and k == 4:
			continue
		var pts := PackedVector3Array()
		for i: int in 9:
			var th: float = PI * i / 8.0
			pts.append(c + tilt.basis * Vector3(sin(th) * cos(TAU * k / 6.0), cos(th), sin(th) * sin(TAU * k / 6.0)) * 1.05)
		b.tube("rusty" if not restored else "paint:#8c3d33", pts, 0.035, 5)
	for e: float in [-0.45, 0.45]:
		var pts2 := PackedVector3Array()
		for i: int in 13:
			pts2.append(c + tilt.basis * Vector3(cos(TAU * i / 12.0) * 0.95, e, sin(TAU * i / 12.0) * 0.95))
		b.tube("rusty" if not restored else "paint:#8c3d33", pts2, 0.03, 5)
	if restored:
		b.cyl("trim:warm", 0.22, 0.4, X(c - Vector3(0, 0.2, 0)), 0.06, 10)


## A net loft: two floors of boards on stone footings, a hoist beam over the loft door, a stair.
static func _net_loft(b: KitMesh.Builder, restored: bool) -> void:
	var w: float = 6.6
	var d: float = 5.0
	var h: float = 4.9
	var rise: float = 2.1
	var y: float = 0.5
	var gone: float = 0.0 if restored else 0.09
	var wall: String = "wood:#a9574a" if restored else "wood:#8a5b4e"
	for s: Array in [[Vector3(0, -1.2, d * 0.5), w, 0.0], [Vector3(0, -1.2, -d * 0.5), w, 180.0], [Vector3(w * 0.5, -1.2, 0), d, 90.0], [Vector3(-w * 0.5, -1.2, 0), d, -90.0]]:
		rubble(b, s[1], 1.75, 0.4, X(s[0], Vector3(0, s[2], 0)))
	b.box("paint:#1d1b1a", Vector3(w - 0.16, h - 0.1, d - 0.16), X(Vector3(0, y + h * 0.5, 0)), 0.02)
	# The long walls carry the eaves; the ridge runs along X.
	boards(b, wall, w, h, X(Vector3(0, y, d * 0.5)), gone, Callable(), 1)
	boards(b, wall, w, h, X(Vector3(0, y, -d * 0.5), Vector3(0, 180, 0)), gone, Callable(), 2)
	boards(b, wall, d, h, X(Vector3(w * 0.5, y, 0), Vector3(0, 90, 0)), gone, gable_top(d, h, rise), 3)
	boards(b, wall, d, h, X(Vector3(-w * 0.5, y, 0), Vector3(0, -90, 0)), gone, gable_top(d, h, rise), 4)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box(LIME, Vector3(0.18, h + 0.1, 0.18), X(Vector3(sx * w * 0.5, y + h * 0.5, sz * d * 0.5)), 0.015)
	b.box(LIME, Vector3(w + 0.06, 0.16, 0.09), X(Vector3(0, y + 2.5, d * 0.5 + 0.02)), 0.015)
	gable_roof(b, "paint:#6f7a7c" if restored else "rusty", w, d, rise, X(Vector3(0, y + h, 0)), [] if restored else [[1, 2], [0, 4], [1, 5]])
	# Below: a wide net door; above: the loft door with its beam and block.
	for sx: float in [-1.0, 1.0]:
		var swing: float = 0.0 if restored else (34.0 if sx > 0.0 else 0.0)
		boards(b, "wood:#5d7f86" if restored else "wood:#6a7c7c", 1.1, 2.15, X(Vector3(-1.3 + sx * 0.57, y, d * 0.5 + 0.07 + swing * 0.012), Vector3(0, swing, 0)), 0.0, Callable(), 5)
	window(b, 0.9, 0.9, X(Vector3(1.6, y + 1.45, d * 0.5 + 0.06)), restored, not restored)
	window(b, 0.8, 0.8, X(Vector3(2.1, y + 3.7, d * 0.5 + 0.06)), restored)
	window(b, 0.8, 0.8, X(Vector3(-2.2, y + 3.7, d * 0.5 + 0.06)), restored, not restored)
	boards(b, "wood:#5d7f86" if restored else "wood:#6a7c7c", 1.2, 1.7, X(Vector3(0, y + 2.75, d * 0.5 + 0.07)), 0.0, Callable(), 6)
	b.box(WOOD_D, Vector3(0.16, 0.2, 2.2), X(Vector3(0, y + h - 0.1, d * 0.5 + 0.6)), 0.02)
	b.cyl("dark_steel", 0.13, 0.1, X(Vector3(0.05, y + h - 0.35, d * 0.5 + 1.5), Vector3(0, 0, 90)), 0.02, 8)
	b.rod(ROPE, Vector3(0, y + h - 0.45, d * 0.5 + 1.5), Vector3(0.05, y + (1.2 if restored else 2.4), d * 0.5 + 1.5), 0.02, 4)
	if restored:
		KitProps.crate(b, X(Vector3(0.05, y + 0.55, d * 0.5 + 1.5), Vector3(0, 20, 0)), Vector3(0.7, 0.5, 0.7), "wood:#a98a5c")
	# Stair up the gable end to a landing.
	var lx: float = w * 0.5 + 0.55
	b.box(WOOD, Vector3(1.1, 0.09, 1.2), X(Vector3(lx, y + 2.6, -d * 0.5 + 0.9)), 0.015)
	board(b, "wood:#5d7f86", Vector3(0.07, 1.9, 0.9), X(Vector3(w * 0.5 + 0.05, y + 3.6, -d * 0.5 + 0.9)))
	for k: int in 11:
		if not restored and k in [4, 7]:
			continue
		var f: float = (k + 0.5) / 11.0
		board(b, WOOD, Vector3(0.9, 0.05, 0.27), X(Vector3(lx, lerpf(0.0, y + 2.6, f), lerpf(d * 0.5 - 0.1, -d * 0.5 + 1.5, f))))
	for sx: float in [-0.45, 0.45]:
		b.rod(WOOD_D, Vector3(lx + sx, -0.2, d * 0.5), Vector3(lx + sx, y + 2.5, -d * 0.5 + 1.4), 0.06, 5)
		b.rod(WOOD_D, Vector3(lx + sx, -1.0, -d * 0.5 + 0.4), Vector3(lx + sx, y + 2.6, -d * 0.5 + 0.4), 0.07, 5)
	b.rod(WOOD, Vector3(lx + 0.5, 1.0, d * 0.5), Vector3(lx + 0.5, y + 3.5, -d * 0.5 + 1.4), 0.04, 5)
	b.cyl("paint:#22201e", 0.14, 2.0, X(Vector3(-2.0, y + h + 1.0, -0.8)), 0.02, 8)


## A boat too old for the sea, turned over on stone walls: somebody's house.
static func _hull_house(b: KitMesh.Builder, restored: bool) -> void:
	var len_m: float = 9.6
	var beam: float = 4.6
	for s: Array in [[Vector3(-1.75, -1.0, -0.5), 6.6, -90.0], [Vector3(1.75, -1.0, -0.5), 6.6, 90.0], [Vector3(0, -1.0, -3.7), 3.6, 180.0]]:
		rubble(b, s[1], 2.5, 0.45, X(s[0], Vector3(0, s[2], 0)))
	# The hull, plank by plank: strakes from gunwale (down) to keel (up).
	var n_st: int = 5 if _lite(b) else 11
	var n_z: int = 6 if _lite(b) else 14
	var key: String = "wood:#55707a" if restored else "wood:#6d7472"
	for side: float in [-1.0, 1.0]:
		for k: int in n_st:
			if not restored and side > 0.0 and k in [4, 5] and not _lite(b):
				continue
			b.add(key if k % 4 != 3 else ("wood:#b9b2a0" if k == 3 else key), KitMesh._prim("twsea_strake_%d_%d_%d_%.0f" % [k, n_st, n_z, side], _strake.bind(k, n_st, n_z, side, len_m, beam, 2.7)), X(Vector3(0, 1.45, 0)))
	b.box("paint:#1d1b1a", Vector3(3.2, 1.5, 6.0), X(Vector3(0, 1.6, -0.5)), 0.05)
	# Keel and stem.
	b.box(WOOD_D, Vector3(0.16, 0.26, 7.6), X(Vector3(0, 4.22, -0.7)), 0.02)
	# Front: a boarded end with a round-topped door.
	boards(b, LIME if restored else WOOD_GREY, 3.3, 1.9, X(Vector3(0, 0.1, 2.75)), 0.0 if restored else 0.1, func(x: float) -> float: return 1.75 + 1.5 * sqrt(maxf(0.0, 1.0 - pow(x / 1.9, 2.0))), 9)
	board(b, "wood:#a9574a" if restored else "wood:#6f5a52", Vector3(0.95, 1.9, 0.07), X(Vector3(-0.35, 1.0, 2.83)))
	window(b, 0.55, 0.55, X(Vector3(0.85, 1.55, 2.82)), restored)
	b.cyl("rusty" if not restored else "paint:#22201e", 0.13, 1.6, X(Vector3(0.5, 3.8, -2.2)), 0.02, 8)
	b.cyl("rusty" if not restored else "paint:#22201e", 0.22, 0.12, X(Vector3(0.5, 5.4, -2.2)), 0.03, 8)
	board(b, WOOD, Vector3(1.7, 0.08, 0.4), X(Vector3(1.0, 0.45, 3.25)))
	for sx: float in [0.35, 1.65]:
		board(b, WOOD_D, Vector3(0.1, 0.7, 0.34), X(Vector3(sx, 0.1, 3.25)))
	if restored:
		b.cyl("trim:warm", 0.08, 0.16, X(Vector3(-1.0, 2.2, 2.92)), 0.02, 8)


## One strake of an upturned hull: k of n from the gunwale (y 0) to the keel, along Z, a lap proud
## of the next one up.
static func _strake(k: int, n: int, nz: int, side: float, len_m: float, beam: float, depth: float) -> Array:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var at := func(f: float, u: float) -> Vector3:
		# f 0 gunwale .. 1 keel, u -1 stern .. 1 stem.
		var fine: float = pow(maxf(0.0, 1.0 - pow(maxf(u, 0.0), 2.6)), 0.75) * (1.0 - 0.22 * pow(maxf(-u, 0.0), 2.0))
		var a: float = f * PI * 0.5
		var x: float = beam * 0.5 * pow(cos(a), 0.62) * fine
		var y: float = depth * pow(sin(a), 0.9) * (1.0 - 0.16 * pow(absf(u), 3.0)) - 0.35 * u * u * (1.0 - f)
		return Vector3(x * side, y, u * len_m * 0.5)
	for i: int in nz + 1:
		var u: float = 2.0 * i / nz - 1.0
		var p0: Vector3 = at.call(float(k) / n, u)
		var p1: Vector3 = at.call((k + 1.22) / n if k < n - 1 else 1.0, u)
		var q: Vector3 = at.call((k + 0.5) / n, minf(u + 0.05, 1.0)) - at.call((k + 0.5) / n, maxf(u - 0.05, -1.0))
		var nrm: Vector3 = (p1 - p0).cross(q).normalized() * -side
		if nrm.is_zero_approx():
			nrm = Vector3.BACK
		if nrm.y < -0.2:
			nrm = -nrm
		p0 += nrm * 0.045
		for skin: float in [1.0, -1.0]:  # outside, then the inside a plank's thickness in
			for j: int in 2:
				v.append((p0 if j == 0 else p1) - (nrm * 0.03 if skin < 0.0 else Vector3.ZERO))
				nn.append(nrm * skin)
				c.append(Color(0.6 if j == 0 else 0.0, 1.0 if j == 0 else 0.72, 0.0))
				uv.append(Vector2(u, j))
	for i: int in nz:
		for skin: int in 2:
			var a: int = i * 4 + skin * 2
			var out: bool = (v[a + 1] - v[a]).cross(v[a + 5] - v[a]).dot(nn[a] + nn[a + 5]) < 0.0
			idx.append_array([a, a + 1, a + 5, a, a + 5, a + 4] if out else [a, a + 5, a + 1, a, a + 4, a + 5])
	return [v, nn, c, uv, idx]


## A water tower on timber legs beside a pump hut.
static func _water_tower(b: KitMesh.Builder, restored: bool) -> void:
	var deck: float = 6.2
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.rod(WOOD_D, Vector3(sx * 2.0, -1.5, sz * 2.0), Vector3(sx * 1.45, deck, sz * 1.45), 0.15, 7)
			b.box(STONE, Vector3(0.7, 1.4, 0.7), X(Vector3(sx * 1.95, -0.4, sz * 1.95)), 0.05)
	for lv: int in 2:
		var y0: float = 0.5 + 2.8 * lv
		var y1: float = y0 + 2.7
		var q0: float = lerpf(1.92, 1.45, y0 / deck)
		var q1: float = lerpf(1.92, 1.45, y1 / deck)
		for k: int in 4:
			var bs := Basis(Vector3.UP, PI * 0.5 * k)
			b.rod(WOOD, bs * Vector3(-q1, y1, q1), bs * Vector3(q1, y1, q1), 0.08, 5)
			if restored or (k + lv) % 3 != 1:
				b.rod(WOOD, bs * Vector3(-q0, y0, q0), bs * Vector3(q1, y1, q1), 0.055, 5)
			b.rod(WOOD, bs * Vector3(q0, y0, q0), bs * Vector3(-q1, y1, q1), 0.055, 5)
	for k: int in (3 if _lite(b) else 9):
		var n: int = 3 if _lite(b) else 9
		board(b, WOOD, Vector3(4.2 / n - 0.02, 0.09, 4.2), X(Vector3(4.2 * ((k + 0.5) / n - 0.5), deck + 0.05, 0)))
	# The tub: staves held by hoops, a cone of boards on it.
	var tub: Transform3D = X(Vector3(0, deck + 0.1, 0), Vector3.ZERO if restored else Vector3(0, 0, 2.5))
	var staves: int = 10 if _lite(b) else 26
	for k: int in staves:
		if not restored and k in [5, 6] and not _lite(b):
			continue
		var a: float = TAU * k / staves
		board(b, WOOD if k % 3 != 0 else WOOD_GREY, Vector3(TAU * 1.75 / staves - 0.01, 2.9, 0.09), tub * Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3(cos(a) * 1.75, 1.45, sin(a) * 1.75)))
	b.cyl("paint:#1d1b1a", 1.66, 2.8, tub, 0.02, 12)
	for y: float in [0.3, 1.0, 1.8, 2.6]:
		b.add("rusty", KitMesh.lathe(PackedVector3Array([Vector3(1.8, y - 0.045, 1), Vector3(1.835, y, 1), Vector3(1.8, y + 0.045, 1)]), 12 if _lite(b) else 26), tub)
	b.add("rusty" if not restored else "paint:#6f7a7c", KitMesh.lathe(PackedVector3Array([Vector3(2.1, 2.82, 1), Vector3(1.05, 3.55, 0), Vector3(0.12, 4.15, 0), Vector3(0, 4.2, 0)]), 8 if _lite(b) else 12), tub)
	b.rod("rusty", Vector3(0.3, -0.5, 0.3), Vector3(0.3, deck, 0.3), 0.1, 6)
	KitProps.ladder(b, X(Vector3(0, 0.0, 2.02), Vector3(-5, 0, 0)), deck + 0.2, "paint:#8c8478")
	if restored:
		b.cyl("trim:warm", 0.08, 0.16, X(Vector3(0, deck - 0.3, 1.7)), 0.02, 8)


## A lookout hut on tall legs over the shore, a flag mast on its roof.
static func _lookout(b: KitMesh.Builder, restored: bool) -> void:
	var fy: float = 5.4
	var lean: Transform3D = X(Vector3.ZERO, Vector3.ZERO if restored else Vector3(1.6, 0, 2.6))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.rod(WOOD_D, Vector3(sx * 1.95, -1.6, sz * 1.95), lean * Vector3(sx * 1.4, fy, sz * 1.4), 0.13, 7)
	for k: int in 4:
		var bs := Basis(Vector3.UP, PI * 0.5 * k)
		if not restored and k == 2:
			b.rod(WOOD, bs * Vector3(-1.8, 0.2, 2.4), bs * Vector3(1.6, 0.1, 3.0), 0.06, 5)
		else:
			b.rod(WOOD, bs * Vector3(-1.85, 0.5, 1.85), lean * (bs * Vector3(1.5, fy - 0.6, 1.5)), 0.06, 5)
		b.rod(WOOD, bs * Vector3(1.85, 0.5, 1.85), lean * (bs * Vector3(-1.5, fy - 0.6, 1.5)), 0.06, 5)
		b.rod(WOOD_D, lean * (bs * Vector3(-1.62, 2.9, 1.62)), lean * (bs * Vector3(1.62, 2.9, 1.62)), 0.07, 5)
	var n: int = 3 if _lite(b) else 14
	for k: int in n:
		board(b, WOOD, Vector3(3.9 / n - 0.015, 0.08, 3.9), lean * X(Vector3(3.9 * ((k + 0.5) / n - 0.5), fy, 0)))
	var wall: String = LIME if restored else "wood:#b3ac9c"
	var y: float = fy + 0.05
	for s: Array in [[Vector3(0, y, 0.95), 0.0], [Vector3(0, y, -1.35), 180.0], [Vector3(1.2, y, -0.2), 90.0], [Vector3(-1.2, y, -0.2), -90.0]]:
		var t: Transform3D = lean * X(s[0], Vector3(0, s[1], 0))
		var w: float = 2.4 if absf(float(s[1])) in [0.0, 180.0] else 2.3
		boards(b, wall, w, 1.0, t, 0.0 if restored else 0.07, Callable(), 11)
		board(b, wall, Vector3(w, 0.35, 0.05), t * X(Vector3(0, 2.0, 0)))
		for sx: float in [-1.0, 0.0, 1.0]:
			board(b, LIME, Vector3(0.09, 1.0, 0.08), t * X(Vector3(sx * (w * 0.5 - 0.05), 1.4, 0)))
		board(b, "trim:warm" if restored else "paint:#23272a", Vector3(w - 0.1, 0.8, 0.02), t * X(Vector3(0, 1.42, -0.03)))
	gable_roof(b, "paint:#8c3d33" if restored else "rusty", 2.6, 2.6, 0.85, lean * X(Vector3(0, y + 2.18, -0.2)), [] if restored else [[1, 0]], 0.3)
	for k: int in 4:
		var bs := Basis(Vector3.UP, PI * 0.5 * k)
		if not restored and k == 1:
			continue
		b.rod(WOOD_D, lean * (bs * Vector3(-1.9, fy + 0.95, 1.9)), lean * (bs * Vector3(1.9, fy + 0.95, 1.9)), 0.045, 5)
		b.rod(WOOD_D, lean * (bs * Vector3(1.9, fy, 1.9)), lean * (bs * Vector3(1.9, fy + 1.0, 1.9)), 0.06, 5)
	KitProps.ladder(b, X(Vector3(0.9, 0.0, 2.35), Vector3(-5, 0, 0)), fy + 0.6, "paint:#8c8478")
	b.rod("paint:#d9d3c5", lean * Vector3(-0.9, y + 2.2, -0.2), lean * Vector3(-0.9, y + 5.6, -0.2), 0.05, 6)
	if restored:
		board(b, "paint:#c9603a", Vector3(0.02, 0.6, 1.0), lean * X(Vector3(-0.9, y + 5.2, 0.35), Vector3(0, 8, 0)))


# --- Out on the water ----------------------------------------------------------------------

## A beacon on its own rock: 0 a small light tower, 1 a steel lattice mark.
static func seamark(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var sides: int = 9 if _lite(b) else 18
	b.add(STONE, KitMesh.lathe(PackedVector3Array([Vector3(3.6, -2.5, 0), Vector3(3.3, 0.3, 0), Vector3(3.0, 1.5, 1), Vector3(2.75, 1.7, 1), Vector3(0, 1.7, 0)]), sides), Transform3D.IDENTITY)
	if variant == 0:
		var h: float = 9.0
		for k: int in 3:
			var q0: float = lerpf(1.75, 1.2, k / 3.0)
			var q1: float = lerpf(1.75, 1.2, (k + 1) / 3.0)
			var col: String = ("paint:#ddd8cc" if k != 1 else "paint:#8c3d33") if restored else ("paint:#b5afa2" if k != 1 else "paint:#7d4a40")
			b.add(col, KitMesh.lathe(PackedVector3Array([Vector3(q0, 1.65 + h * k / 3.0, 0), Vector3(q1, 1.65 + h * (k + 1) / 3.0, 0)]), sides), Transform3D.IDENTITY)
		var y: float = 1.65 + h
		b.cyl("dark_steel", 1.75, 0.18, X(Vector3(0, y, 0)), 0.03, sides)
		b.cyl("paint:#22201e", 0.85, 0.5, X(Vector3(0, y + 0.18, 0)), 0.03, sides)
		b.cyl("trim:warm" if restored else "paint:#59646a", 0.7, 1.05, X(Vector3(0, y + 0.68, 0)), 0.02, 10)
		for k: int in 8:
			var a: float = TAU * k / 8.0
			b.rod("dark_steel", Vector3(cos(a) * 0.86, y + 0.6, sin(a) * 0.86), Vector3(cos(a) * 0.86, y + 1.75, sin(a) * 0.86), 0.045, 4)
			b.rod("dark_steel", Vector3(cos(a) * 1.65, y + 0.1, sin(a) * 1.65), Vector3(cos(a) * 1.65, y + 1.05, sin(a) * 1.65), 0.04, 4)
			if restored or k not in [2, 3]:
				var a2: float = TAU * (k + 1) / 8.0
				b.rod("dark_steel", Vector3(cos(a) * 1.65, y + 1.05, sin(a) * 1.65), Vector3(cos(a2) * 1.65, y + 1.05, sin(a2) * 1.65), 0.04, 4)
		b.add("paint:#8c3d33" if restored else "rusty", KitMesh.lathe(PackedVector3Array([Vector3(1.1, y + 1.72, 1), Vector3(0.95, y + 1.95, 1), Vector3(0.35, y + 2.5, 0), Vector3(0.12, y + 2.75, 0), Vector3(0, y + 3.0, 0)]), sides), Transform3D.IDENTITY)
		b.box(WOOD_D, Vector3(0.8, 1.7, 0.16), X(Vector3(0, 2.55, 1.66), Vector3(-3.5, 0, 0)), 0.02)
		for wy: float in [5.2, 8.0]:
			b.box("trim:warm" if restored else "paint:#23272a", Vector3(0.36, 0.55, 0.1), X(Vector3(0, wy, lerpf(1.75, 1.2, (wy - 1.65) / h)), Vector3(-3.5, 0, 0)), 0.02)
	else:
		var top: float = 9.4
		var key: String = "paint:#8c3d33" if restored else "rusty"
		for k: int in 4:
			var bs := Basis(Vector3.UP, PI * 0.5 * k)
			b.rod(key, bs * Vector3(1.7, 1.5, 1.7), bs * Vector3(0.4, top, 0.4), 0.11, 6)
			for lv: int in 3:
				var f0: float = lv / 3.0
				var f1: float = (lv + 1) / 3.0
				var q0: float = lerpf(1.7, 0.4, f0)
				var q1: float = lerpf(1.7, 0.4, f1)
				var y0: float = lerpf(1.5, top, f0)
				var y1: float = lerpf(1.5, top, f1)
				b.rod(key, bs * Vector3(-q1, y1, q1), bs * Vector3(q1, y1, q1), 0.06, 5)
				if restored or (k * 2 + lv) % 5 != 0:
					b.rod(key, bs * Vector3(-q0, y0, q0), bs * Vector3(q1, y1, q1), 0.05, 5)
				b.rod(key, bs * Vector3(q0, y0, q0), bs * Vector3(-q1, y1, q1), 0.05, 5)
		# Two cones, point to point: a mark any sailor reads from miles off.
		for s: float in [-1.0, 1.0]:
			b.add("paint:#22201e", KitMesh.lathe(PackedVector3Array([Vector3(0.05, 0, 0), Vector3(0.75, 1.15, 1), Vector3(0, 1.15, 0)]) if s > 0.0 else PackedVector3Array([Vector3(0, -1.15, 0), Vector3(0.75, -1.15, 1), Vector3(0.05, 0, 0)]), sides), X(Vector3(0, top + 1.35, 0), Vector3.ZERO if restored else Vector3(0, 0, 14)))
		b.rod(key, Vector3(0, top - 0.1, 0), Vector3(0, top + 2.8, 0), 0.06, 6)
		if restored:
			b.cyl("trim:warm", 0.12, 0.25, X(Vector3(0, top + 2.8, 0)), 0.03, 8)
	KitProps.ladder(b, X(Vector3(1.4, -0.6, 3.05), Vector3(-4, 24, 0)), 2.5, "rusty")


## Corran's silt line: a rusted pipe on pontoons, as far as it was ever finished.
static func pontoon(b: KitMesh.Builder, restored: bool) -> void:
	var hz: float = 7.5
	for k: int in 4:
		var z: float = -hz + 1.4 + 4.0 * k
		var roll: float = 0.0 if restored else 5.0 * ((k % 3) - 1)
		for sx: float in [-1.0, 1.0]:
			b.cyl("paint:#c98a2c" if restored else "paint:#96703a", 0.42, 2.1, X(Vector3(sx * 0.8, -0.05, z - 1.05), Vector3(90, 0, roll)), 0.1, 6 if _lite(b) else 12)
		b.box("dark_steel", Vector3(2.0, 0.12, 0.3), X(Vector3(0, 0.36, z), Vector3(0, 0, roll)), 0.02)
	var parts: Array = [[Vector3(0, 0.75, -hz), Vector3(0.0, 0.75, 0.9)], [Vector3(0.0, 0.75, 1.1), Vector3(0.0, 0.75, hz)]]
	if not restored:
		parts = [[Vector3(0, 0.75, -hz), Vector3(0.1, 0.7, 0.9)], [Vector3(0.25, 0.75, 1.4), Vector3(0.9, -0.5, hz + 0.6)]]
	for p: Array in parts:
		var a: Vector3 = p[0]
		var c: Vector3 = p[1]
		b.rod("rusty", a, c, 0.33, 7 if _lite(b) else 14)
		var way: Vector3 = (c - a).normalized()
		var n: int = 3
		for k: int in n + 1:
			b.rod("rusty", a.lerp(c, float(k) / n) - way * 0.07, a.lerp(c, float(k) / n) + way * 0.07, 0.47, 7 if _lite(b) else 14)
	b.rod("paint:#22201e", parts[0][0] - Vector3(0, 0, 0.02), parts[0][0] + Vector3(0, 0, 0.05), 0.27, 10)


# --- What the sea left ---------------------------------------------------------------------

## The ribs of a wooden ship in the sand.
static func ribs(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var n: int = 9 if variant == 0 else 7
	var len_m: float = 11.0 if variant == 0 else 8.4
	var key: String = WOOD_GREY
	var lean: Transform3D = X(Vector3(0, -0.35, 0), Vector3(0, 0, 9 if variant == 0 else -14))
	b.box(WOOD_D, Vector3(0.3, 0.34, len_m), lean * X(Vector3(0, 0.12, 0)), 0.03)
	for k: int in n:
		var u: float = 2.0 * k / (n - 1) - 1.0
		var fine: float = sqrt(maxf(0.08, 1.0 - pow(absf(u), 2.4)))
		var z: float = u * len_m * 0.46
		for side: float in [-1.0, 1.0]:
			var r: float = fposmod(sin(k * 7.3 + side * 2.1 + variant * 5.0) * 4375.85, 1.0)
			var reach: float = lerpf(0.55, 1.0, r)  # broken off at its own height
			if r < 0.1:
				continue
			var pts := PackedVector3Array()
			for i: int in 6:
				var f: float = i / 5.0 * reach
				var a: float = f * PI * 0.55
				pts.append(lean * Vector3(side * 2.0 * fine * pow(sin(a), 0.8), 0.2 + 3.1 * (1.0 - cos(a)) * (0.8 + 0.2 * absf(u)), z))
			for i: int in pts.size() - 1:
				var d: Vector3 = pts[i + 1] - pts[i]
				var bs: Basis = Basis.looking_at(d.normalized(), Vector3.BACK)
				board(b, key, Vector3(0.2 - 0.014 * i, 0.17 - 0.012 * i, d.length() + 0.05), Transform3D(bs, (pts[i] + pts[i + 1]) * 0.5))
	# A few planks still pinned to one side, one post at the stem.
	for k: int in 3:
		var y: float = 0.55 + 0.34 * k
		board(b, WOOD if k % 2 == 0 else key, Vector3(0.06, 0.28, len_m * (0.5 - 0.09 * k)), lean * X(Vector3(1.32 + 0.2 * k, y, -len_m * 0.12), Vector3(0, -2, -46 + 9 * k)))
	b.box(WOOD_D, Vector3(0.24, 2.9, 0.3), lean * X(Vector3(0, 1.3, len_m * 0.5 + 0.3), Vector3(17, 0, 0)), 0.03)
	if restored and not _lite(b):
		for k: int in 5:
			KitProps.bush(b, X(Vector3(-0.6 + 0.35 * (k % 3), 0.05, -2.6 + 1.3 * k)), 0.34)


## Driftwood on the tide line: a bleached trunk with its root plate, or a tangle of poles.
static func drift(b: KitMesh.Builder, variant: int, _restored: bool) -> void:
	var key: String = "wood:#a59c8e"
	if variant < 2:
		var l: float = 4.4 if variant == 0 else 3.0
		var r0: float = 0.27 if variant == 0 else 0.19
		var pts := PackedVector3Array()
		for i: int in 7:
			var f: float = i / 6.0
			pts.append(Vector3(sin(f * 3.4 + variant) * 0.28, r0 * 0.55 + 0.16 * sin(f * 4.0), l * (f - 0.5)))
		for i: int in 6:
			_limb(b, key, pts[i], pts[i + 1], r0 * (1.0 - 0.09 * i), r0 * (1.0 - 0.09 * (i + 1)))
		for k: int in 6:  # roots
			var a: float = TAU * k / 6.0 + 0.4
			var tip: Vector3 = pts[0] + Vector3(cos(a) * 0.75, maxf(sin(a) * 0.75, -0.2), -0.35 - 0.12 * (k % 2))
			_limb(b, key, pts[0], tip, r0 * 0.55, 0.03)
		_limb(b, key, pts[3], pts[3] + Vector3(0.6, 0.75, 0.5), 0.09, 0.03)
		_limb(b, key, pts[4], pts[4] + Vector3(-0.7, 0.35, 0.55), 0.08, 0.025)
	else:
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for k: int in 9:
			var a: float = rng.randf_range(-0.7, 0.7)
			var l2: float = rng.randf_range(1.2, 2.9)
			var c := Vector3(rng.randf_range(-0.6, 0.6), 0.07 + 0.09 * (k % 4), rng.randf_range(-0.7, 0.7))
			var d := Vector3(sin(a), rng.randf_range(-0.05, 0.08), cos(a)) * l2 * 0.5
			_limb(b, key if k % 3 != 0 else WOOD_GREY, c - d, c + d, rng.randf_range(0.05, 0.1), rng.randf_range(0.025, 0.05))
		board(b, "wood:#7f9296", Vector3(0.22, 0.04, 1.7), X(Vector3(0.3, 0.34, 0.1), Vector3(4, 38, 8)))
		b.cyl("paint:#c9603a", 0.17, 0.3, X(Vector3(-0.55, 0.12, 0.7), Vector3(70, 20, 0)), 0.07, 9)


static func _limb(b: KitMesh.Builder, key: String, a: Vector3, c: Vector3, r0: float, r1: float) -> void:
	var d: Vector3 = c - a
	b.add(key, KitMesh.lathe(PackedVector3Array([Vector3(r0, 0, 0), Vector3(r1, d.length(), 0), Vector3(0, d.length(), 0)]), 4 if _lite(b) else 7), KitMesh.look_y(a, d))


## A run of sand fence: split pales on two wires, half of it leaning or lying as a ruin.
static func fence(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var l: float = 8.0
	var n: int = 14 if _lite(b) else 40
	var lean_at := func(z: float) -> Vector3:
		if restored:
			return Vector3(0.04 * sin(z), 0, 0)
		var fall: float = smoothstep(0.2, 1.0, sin(z * 0.75 + variant * 2.2) * 0.5 + 0.5)
		return Vector3(0.95 * fall, -0.35 * fall, 0)
	for k: int in n:
		var r: float = fposmod(sin(k * 12.98 + variant * 4.0) * 43758.5, 1.0)
		if not restored and r < 0.18:
			continue
		var z: float = l * ((k + 0.5) / n - 0.5)
		var o: Vector3 = lean_at.call(z)
		var foot := Vector3(0.25 * sin(z * 0.6 + variant), -0.25, z)
		var top: Vector3 = foot + Vector3(o.x, 1.35 + o.y + 0.12 * r, 0.06 * (r - 0.5))
		var d: Vector3 = top - foot
		board(b, WOOD_GREY if r < 0.7 else WOOD, Vector3(0.05, d.length(), 0.018) if not _lite(b) else Vector3(0.09, d.length(), 0.03), KitMesh.look_y(foot, d) * Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, d.length() * 0.5, 0)))
	for k: int in 5:
		var z: float = l * (k / 4.0 - 0.5)
		var o: Vector3 = lean_at.call(z) * 0.5
		var foot := Vector3(0.25 * sin(z * 0.6 + variant) - 0.06, -0.5, z)
		b.rod(WOOD_D, foot, foot + Vector3(o.x, 2.05, 0), 0.05, 5)


## A stack of crab pots with a heap of net and a few floats.
static func pots(b: KitMesh.Builder, variant: int, restored: bool) -> void:
	var at: Array = [[-0.75, 0, 0.0, 4], [0.1, 0, 0.1, -8], [0.95, 0, -0.05, 12], [-0.35, 1, 0.05, -5], [0.55, 1, 0.0, 9]]
	if variant == 1:
		at = [[-0.5, 0, 0.0, 14], [0.45, 0, 0.25, -20], [0.0, 1, 0.1, 6]]
	for p: Array in at:
		var tip: Vector3 = Vector3(0, float(p[3]), 0)
		if not restored and int(p[1]) == 1 and float(p[0]) > 0.0:
			tip = Vector3(0, float(p[3]), 0)
			p = [1.75, 0, 0.55, 50]
		_pot(b, X(Vector3(p[0], 0.46 * float(p[1]) - 0.02, p[2]), tip), restored)
	# The heap of net: a low mound of loops.
	var net: String = "paint:#3f6f69" if restored else "paint:#59625c"
	var h := Vector3(-1.75 if variant == 0 else 1.6, 0, 0.35)
	b.add(net, KitMesh.lathe(PackedVector3Array([Vector3(0.72, -0.05, 0), Vector3(0.6, 0.18, 0), Vector3(0.36, 0.34, 0), Vector3(0, 0.4, 0)]), 9), X(h))
	if not _lite(b):
		for k: int in 9:
			var pts := PackedVector3Array()
			var a0: float = k * 0.7
			for i: int in 8:
				var a: float = a0 + i * 0.36
				var r: float = 0.66 - 0.05 * k + 0.05 * sin(i * 2.0 + k)
				pts.append(h + Vector3(cos(a) * r, 0.05 + 0.038 * k + 0.03 * sin(i * 1.7), sin(a) * r))
			b.tube(net if k % 3 != 0 else ROPE, pts, 0.022, 4)
	for k: int in 4:
		b.cyl("paint:#c9603a" if k % 2 == 0 else "paint:#cfc8b8", 0.1, 0.24, X(h + Vector3(0.3 * cos(k * 1.9), 0.28, 0.3 * sin(k * 1.9)), Vector3(70, 80.0 * k, 0)), 0.04, 8)


static func _pot(b: KitMesh.Builder, t: Transform3D, restored: bool) -> void:
	var w: float = 0.78
	var d: float = 0.5
	var h: float = 0.42
	if _lite(b):
		board(b, "wood:#4f4a42", Vector3(w, h, d), t * X(Vector3(0, h * 0.5, 0)))
		return
	for k: int in 5:
		board(b, WOOD if restored else WOOD_GREY, Vector3(w, 0.022, 0.065), t * X(Vector3(0, 0.02, d * (k / 4.0 - 0.5))))
	for k: int in 3:  # bent hoops
		var pts := PackedVector3Array()
		for i: int in 8:
			var a: float = PI * i / 7.0
			pts.append(t * Vector3(w * (k / 2.0 - 0.5) * 0.94, 0.03 + sin(a) * (h - 0.05), cos(a) * d * 0.5))
		b.tube(WOOD_D, pts, 0.018, 4)
	for k: int in 7:  # laths over the hoops
		var a: float = PI * (k + 0.5) / 7.0
		board(b, WOOD if k % 2 == 0 else WOOD_GREY, Vector3(w, 0.014, 0.045), t * X(Vector3(0, 0.035 + sin(a) * (h - 0.04), cos(a) * d * 0.5), Vector3(rad_to_deg(PI * 0.5 - a), 0, 0)))
	b.cyl("paint:#23272a", d * 0.36, w * 0.9, t * X(Vector3(w * 0.45, h * 0.42, 0), Vector3(0, 0, 90)), 0.02, 7)


## Marram: tall dune grass in loose clumps, straw as a ruin, green-gold once the land is clean.
static func marram(variant: int, restored: bool, far: bool) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4040 + variant
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var clumps: int = [10, 14, 7][variant % 3]
	for k: int in clumps:
		var o := Vector3(rng.randfn(0.0, 1.0), 0, rng.randfn(0.0, 0.8)).limit_length(2.6)
		var tall: float = rng.randf_range(0.65, 1.05)
		var blades: int = 9 if far else 26
		for j: int in blades:
			var a: float = rng.randf() * TAU
			var out := Vector3(cos(a), 0, sin(a))
			var root: Vector3 = o + out * rng.randf_range(0.0, 0.16)
			var h: float = tall * rng.randf_range(0.55, 1.1)
			var lean: Vector3 = out * h * rng.randf_range(0.3, 0.85) + Vector3(0.26, 0, 0.1) * h  # the wind's side
			var side: Vector3 = out.cross(Vector3.UP) * (0.03 if far else 0.015)
			var low := Color(0.26, 0.24, 0.13) if restored else Color(0.3, 0.26, 0.18)
			var tip: Color = (Color(0.47, 0.5, 0.24).lerp(Color(0.66, 0.6, 0.36), rng.randf()) if restored else Color(0.6, 0.53, 0.37).lerp(Color(0.48, 0.42, 0.32), rng.randf()))
			var mid: Vector3 = root + lean * 0.3 + Vector3(0, h * 0.62, 0)
			var end: Vector3 = root + lean + Vector3(0, h * 0.94, 0)
			var base: int = v.size()
			var nrm: Vector3 = (Vector3.UP * 1.3 + out * 0.5).normalized()
			v.append_array([root - side + Vector3(0, -0.06, 0), root + side + Vector3(0, -0.06, 0), mid - side * 0.8, mid + side * 0.8, end])
			for i: int in 5:
				n.append(nrm)
			c.append_array([low, low, low.lerp(tip, 0.6), low.lerp(tip, 0.6), tip])
			idx.append_array([base, base + 2, base + 1, base + 1, base + 2, base + 3, base + 2, base + 4, base + 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = c
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.surface_set_material(0, _grass())
	return m


static var _grass_mat: StandardMaterial3D


static func _grass() -> StandardMaterial3D:
	if _grass_mat == null:
		_grass_mat = StandardMaterial3D.new()
		_grass_mat.vertex_color_use_as_albedo = true
		_grass_mat.vertex_color_is_srgb = true
		_grass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_grass_mat.roughness = 0.9
		_grass_mat.metallic_specular = 0.2
	return _grass_mat
