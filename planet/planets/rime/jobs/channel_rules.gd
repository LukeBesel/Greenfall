extends RefCounted
## The ice of Ferry Cut as plain geometry (channel.gd plays it): the basin round the ferry, its eight
## plates, which of them touch, and how a plate splits from the point where Lumi first lands. All of it is
## the same after a reload: nothing here is random without a seed. Points are (x, z) in the base's metres.

const HITS: int = 3
## The refrozen basin: from the foot of the slipway round the ferry's north side and her stern.
const OUTLINE: PackedVector2Array = [
	Vector2(16.5, 0.92), Vector2(15.5, -1.5), Vector2(16.3, -4.5), Vector2(19.0, -6.7), Vector2(23.5, -7.7), Vector2(28.5, -7.2),
	Vector2(32.4, -5.3), Vector2(35.2, -2.7), Vector2(36.7, -0.2), Vector2(37.0, 6.5), Vector2(30.6, 6.5), Vector2(30.6, 0.92)]
## Each plate's middle, whether it is thick, and what is frozen into it.
const PLATES: Array[Dictionary] = [
	{"at": Vector2(18.4, -1.4)}, {"at": Vector2(23.2, -1.2)}, {"at": Vector2(27.8, -1.5), "thick": true},
	{"at": Vector2(20.6, -5.2), "holds": "ring"}, {"at": Vector2(25.4, -5.4), "thick": true},
	{"at": Vector2(30.3, -4.7), "holds": "buoy"}, {"at": Vector2(33.6, -0.6)}, {"at": Vector2(33.8, 4.2), "thick": true}]
## The ice that grips the hull. It goes by itself when the eight are open.
const HULL: PackedVector2Array = [Vector2(15.9, 0.98), Vector2(30.55, 0.98), Vector2(30.55, 6.7), Vector2(15.9, 6.7)]
const GAP_M: float = 0.05
const TOUCH_M: float = 0.8  # of common edge: a corner is no neighbour
const RAYS: int = 7
const FAR_M: float = 12.0


static func thick(k: int) -> bool:
	return PLATES[k].get("thick", false)


## Thick ice only breaks beside open water.
static func can_crack(k: int, open: Array, touch: Array) -> bool:
	return not thick(k) or (touch[k] as Array).any(func(n: int) -> bool: return n in open)


## The plates' outlines.
static func plates() -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for k: int in PLATES.size():
		out.append(_ragged(_cell(k)))
	return out


## The basin's edge as it is seen.
static func shore() -> PackedVector2Array:
	return largest(Geometry2D.offset_polygon(_ragged(OUTLINE), GAP_M))


static func touching() -> Array:
	var cells: Array[PackedVector2Array] = []
	for k: int in PLATES.size():
		cells.append(_cell(k))
	var out: Array = []
	for k: int in cells.size():
		var near: Array[int] = []
		var wide: PackedVector2Array = Geometry2D.offset_polygon(cells[k], 0.1)[0]
		for n: int in cells.size():
			if n != k:
				var common: float = 0.0
				for part: PackedVector2Array in Geometry2D.intersect_polygons(wide, cells[n]):
					common += absf(area(part))
				if common > 0.1 * TOUCH_M:
					near.append(n)
		out.append(near)
	return out


## All of the basin that is nearer to plate k's middle than to any other's.
static func _cell(k: int) -> PackedVector2Array:
	var cell: PackedVector2Array = OUTLINE
	var a: Vector2 = PLATES[k]["at"]
	for n: int in PLATES.size():
		if n == k:
			continue
		var b: Vector2 = PLATES[n]["at"]
		var ahead: Vector2 = (a - b).normalized()
		var side: Vector2 = ahead.orthogonal()
		var mid: Vector2 = (a + b) * 0.5
		var half: PackedVector2Array = [mid + side * 60.0, mid - side * 60.0, mid - side * 60.0 + ahead * 60.0, mid + side * 60.0 + ahead * 60.0]
		cell = largest(Geometry2D.intersect_polygons(cell, half))
	return cell


## A frozen edge is no ruler's line. The shift depends on the place only, so two plates still fit.
static func _ragged(cell: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i: int in cell.size():
		var a: Vector2 = cell[i]
		var b: Vector2 = cell[(i + 1) % cell.size()]
		var n: int = maxi(1, roundi(a.distance_to(b) / 0.75))
		for j: int in n:
			var p: Vector2 = a.lerp(b, float(j) / n)
			out.append(p + Vector2(sin(p.y * 2.3 + p.x * 0.9) + sin(p.y * 5.1 - p.x * 3.7) * 0.6, sin(p.x * 2.1 - p.y * 0.7) + sin(p.x * 4.7 + p.y * 3.1) * 0.6) * 0.09)
	return largest(Geometry2D.offset_polygon(out, -GAP_M))


static func largest(parts: Array[PackedVector2Array]) -> PackedVector2Array:
	var best := PackedVector2Array()
	for p: PackedVector2Array in parts:
		if best.is_empty() or absf(area(p)) > absf(area(best)):
			best = p
	return best


static func area(p: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i: int in p.size():
		sum += p[i].cross(p[(i + 1) % p.size()])
	return sum * 0.5


static func middle(p: PackedVector2Array) -> Vector2:
	var sum := Vector2.ZERO
	var all: float = 0.0
	for i: int in p.size():
		var c: float = p[i].cross(p[(i + 1) % p.size()])
		sum += (p[i] + p[(i + 1) % p.size()]) * c
		all += c
	return sum / (3.0 * all) if absf(all) > 0.0001 else p[0]


## How plate `poly` splits when the first landing was at `hit`:
##   lines   [[stage 1..3, points]]: the cracks, each drawn from its first point on
##   pieces  the floes' outlines
static func split(poly: PackedVector2Array, hit: Vector2, seed_: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9100 + seed_ * 37
	var mid: Vector2 = middle(poly)
	var c: Vector2 = mid + (hit - mid).limit_length(1.0)  # from the very edge the floes would be splinters
	var turn: float = (hit - mid).angle() + PI * 0.5 if hit.distance_to(mid) > 0.3 else rng.randf() * TAU
	var rays: Array[PackedVector2Array] = []
	for i: int in RAYS:
		var way := Vector2.from_angle(turn + TAU * (i + (rng.randf() - 0.5) * 0.45) / RAYS)
		var ray := PackedVector2Array([c])
		var r: float = 0.0
		while r < FAR_M:
			r += [0.75, 0.6, 0.9][ray.size() - 1] if ray.size() < 4 else 0.9
			ray.append(c + way * r + way.orthogonal() * rng.randf_range(-0.2, 0.2) * minf(r, 1.2))
		rays.append(ray)
	var lines: Array = []
	if hit.distance_to(c) > 0.3:
		lines.append([1, _jag(hit, c, rng)])
	@warning_ignore("integer_division")
	var across: int = RAYS / 2
	var ring := PackedVector2Array()
	var knot := PackedInt32Array()  # where on each ray the middle floes end: never a round wheel
	for i: int in RAYS:
		knot.append(2 if rng.randf() < 0.55 else 3)
		lines.append([1 if i == 0 or i == across else 2, rays[i]])
		ring.append(rays[i][knot[i]])
		if i % 2 == 1:  # a side branch that goes nowhere
			var from: Vector2 = rays[i][knot[i] + 1]
			lines.append([2, _jag(from, from + (rays[i][knot[i] + 2] - from).rotated(0.9 if i % 4 == 1 else -0.9).normalized() * rng.randf_range(0.7, 1.3), rng)])
	for i: int in RAYS:
		lines.append([3, PackedVector2Array([ring[i], ring[(i + 1) % RAYS]])])
	# The floes: the middle in two halves along the first crack, and one between each two rays outside.
	var pieces: Array[PackedVector2Array] = []
	for half: Array in [[0, across], [across, RAYS]]:
		var core: PackedVector2Array = rays[half[0]].slice(0, knot[half[0]])
		for i: int in range(half[0], half[1] + 1):
			core.append(ring[i % RAYS])
		for j: int in range(knot[half[1] % RAYS] - 1, 0, -1):
			core.append(rays[half[1] % RAYS][j])
		_cut(core, poly, pieces)
	for i: int in RAYS:
		var a: PackedVector2Array = rays[i].slice(knot[i])
		var b: PackedVector2Array = rays[(i + 1) % RAYS].slice(knot[(i + 1) % RAYS])
		b.reverse()
		_cut(a + b, poly, pieces)
	for l: Array in lines:
		l[1] = _inside(l[1], poly)
	return {"lines": lines, "pieces": pieces}


## The small star a later landing leaves at p.
static func star(p: Vector2, poly: PackedVector2Array, seed_: int) -> Array[PackedVector2Array]:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4400 + seed_
	var out: Array[PackedVector2Array] = []
	var turn: float = rng.randf() * TAU
	for i: int in 5:
		var way := Vector2.from_angle(turn + TAU * (i + (rng.randf() - 0.5) * 0.6) / 5.0)
		out.append(_inside(_jag(p, p + way * rng.randf_range(0.6, 1.6), rng), poly))
	return out


static func _cut(piece: PackedVector2Array, poly: PackedVector2Array, into: Array[PackedVector2Array]) -> void:
	for part: PackedVector2Array in Geometry2D.intersect_polygons(piece, poly):
		if absf(area(part)) > 0.12 and into.size() < 12:
			into.append(part)


## The line as far as it stays on the plate.
static func _inside(line: PackedVector2Array, poly: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for part: PackedVector2Array in Geometry2D.intersect_polyline_with_polygon(line, poly):
		if part[0].distance_to(line[0]) > part[part.size() - 1].distance_to(line[0]):
			part.reverse()
		if out.is_empty() or part[0].distance_to(line[0]) < out[0].distance_to(line[0]):
			out = part
	return out


static func _jag(a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var out := PackedVector2Array([a])
	var n: int = maxi(2, roundi(a.distance_to(b) / 0.4))
	for i: int in range(1, n):
		out.append(a.lerp(b, float(i) / n) + (b - a).normalized().orthogonal() * rng.randf_range(-0.12, 0.12))
	out.append(b)
	return out
