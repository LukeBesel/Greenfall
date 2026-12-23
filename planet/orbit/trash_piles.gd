class_name TrashPiles
extends RefCounted
## Trash piles: which heap lies where, and how its pieces lie on each other.
## A pile IS part of a hex's own junk pieces, stacked (Lucas, 23 Dec 2026: "piles of individual
## pieces of trash to pick up"). Nothing is drawn that cannot be taken, and what a hex holds and pays
## never changes. stack() sets every piece down on the ones under it, so none hangs in the air; it
## runs again when a piece goes, and what lay on it comes down (SphereField.restack).
## Data: data/trash_piles.json.

const DATA: String = "res://data/trash_piles.json"
const CLEAR_M: float = 0.5  # free ground kept between a heap's foot and walls, kerbs and machines
const TRIES: int = 10
const GRID_M: float = 0.2     # the height map a heap is stacked on: one cell
const GRID_MAX: int = 56
const PRESS: float = 0.35      # the share of its thickness a piece adds to the heap: they bed into each other
const SINK_M: float = 0.02    # and it is pressed this far into what it lies on
const REST_K: float = 0.6     # a piece rests on the highest thing under this share of its footprint
const COVER_K: float = 0.9    # and carries what lands on this share of it
const SOLID_FROM_M: float = 0.12  # a heap is solid where it stands at least this high

static var _data: Dictionary = {}


class Pile:
	var cell: int
	var shape: Vector4       # x, z in the cell's frame, radius, height (HexField.hex_piles)
	var kind: String
	var size: String
	var id: int
	var total: int = 0       # pieces laid in it
	var left: float = 1.0    # share of them still there
	var reach: float = 0.0   # how far its pieces lie from its middle (m): what they fill, within shape.z
	var top: float = 0.0     # how high it stands now (m)
	var pids := PackedInt32Array()      # its pieces, in the order they were dropped on it (big ones first)
	var at := PackedVector2Array()      # where each lies, from the heap's middle (cell frame, m)
	var foot := PackedFloat32Array()    # half the width of each as it lies
	var thick := PackedFloat32Array()   # how high each is as it lies
	var n: int = 0                      # the height map: n x n cells over [-half, half]
	var half: float = 0.0
	var heights := PackedFloat32Array()
	var dirty: bool = false             # pieces went since it was stacked (SphereField.resettle)
	var shapes: Array = []              # per piece: its drawn shape on the map (HeapSettle.Shape), null until looked at
	var exact: bool = false             # stacked by the drawn shapes (HeapSettle), not by discs
	var spread: bool = false            # its pieces have slid to where they lie (HeapSettle.spread, once)
	var ex_n: int = 0                   # the map the shapes are laid on (HeapSettle.size)
	var ex_half: float = 0.0
	var outline := PackedVector3Array() # TrashPiles.hull of the map as it is, where a worker made it already

	func spec() -> Dictionary:
		return TrashPiles.kind_of(kind)

	## model -> how strongly the kind favours it ("fill").
	func favour() -> Dictionary:
		return TrashPiles.favour_of(kind)

	func size_spec() -> Dictionary:
		return TrashPiles.data()["sizes"][size]


static func data() -> Dictionary:
	if _data.is_empty():
		_data = Economy.read_json(DATA)
	return _data


static func kind_of(kind: String) -> Dictionary:
	return data()["kinds"][kind]


static var _favour: Dictionary = {}


static func favour_of(kind: String) -> Dictionary:
	if not _favour.has(kind):
		var out: Dictionary = {}
		for e: Array in kind_of(kind)["fill"]:
			out[str(e[0])] = float(e[1])
		_favour[kind] = out
	return _favour[kind]


## Height share (0..1) of a heap at dd (0 = middle, 1 = foot).
static func profile(dd: float, slope: float = 1.35) -> float:
	return pow(maxf(0.0, 1.0 - dd * dd), slope) if dd < 1.0 else 0.0


## Height in metres of pile p at a point of its cell's frame: the top of what is stacked there.
static func height_at(p: Pile, at: Vector2) -> float:
	return height_local(p, at - Vector2(p.shape.x, p.shape.y))


## The same from the heap's middle.
static func height_local(p: Pile, l: Vector2) -> float:
	if p.n == 0 or absf(l.x) >= p.half or absf(l.y) >= p.half:
		return 0.0
	var k: float = p.n / (2.0 * p.half)
	return p.heights[int((l.y + p.half) * k) * p.n + int((l.x + p.half) * k)]


## Sets the heap's pieces down one after another, each on the highest thing under its middle, and
## returns how high each one's underside comes to lie over the ground (m; 0 for one that is gone).
## on: 1 for each of its pieces (by place in `pids`) still in it. Fills the height map and `top`.
static func stack(p: Pile, on: PackedByteArray) -> PackedFloat32Array:
	var rest := PackedFloat32Array()
	rest.resize(p.pids.size())
	_clear(p)
	for i: int in p.pids.size():
		if on[i] == 1:
			rest[i] = maxf(0.0, _drop(p, i) - SINK_M)
	return rest


## A new heap: its pieces are dropped where `at` says and each slides down the heap so far while it
## lies steeper than `repose` (rise per metre), never further out than `limit` m. So the heap takes
## the shape loose things take, wide enough to hold them, and `at` and `reach` are where they ended.
static func lay(p: Pile, limit: float, repose: float) -> void:
	p.half = limit + 0.5
	_clear(p)
	p.reach = 0.0
	var n: int = p.n
	var half: float = p.half
	var k: float = n / (2.0 * half)
	var hs: PackedFloat32Array = p.heights  # shares the map until _drop writes (then read again)
	for i: int in p.pids.size():
		var c: Vector2 = p.at[i].limit_length(maxf(limit - p.foot[i], 0.1))
		var hop: float = maxf(p.foot[i], GRID_M)
		var far: float = maxf(limit - p.foot[i], 0.1)
		for t: int in SLIDES:
			# (height_local, written out: this loop is most of what building a heap costs)
			var here: float = hs[int((c.y + half) * k) * n + int((c.x + half) * k)] if absf(c.x) < half and absf(c.y) < half else 0.0
			var best: Vector2 = c
			var low: float = here - hop * repose
			for j: int in 8:
				var to: Vector2 = (c + Vector2.from_angle((j + 0.37 * i) * TAU / 8.0) * hop).limit_length(far)
				var h: float = hs[int((to.y + half) * k) * n + int((to.x + half) * k)] if absf(to.x) < half and absf(to.y) < half else 0.0
				if h < low:
					low = h
					best = to
			if best == c:
				break
			c = best
		p.at[i] = c
		hs = PackedFloat32Array()  # let go of it: _drop writes in place
		_drop(p, i)
		hs = p.heights
		p.reach = maxf(p.reach, c.length() + p.foot[i])


const SLIDES: int = 10


static func _clear(p: Pile) -> void:
	if p.half <= 0.0:
		p.half = p.reach + 0.5
	if not p.spread:
		p.spread_at = 0  # it was spreading on this map (HeapSettle.spread, a few pieces a frame): from the first piece again
	p.n = clampi(int(ceil(p.half * 2.0 / GRID_M)), 4, GRID_MAX)
	p.heights.resize(p.n * p.n)
	p.heights.fill(0.0)
	p.top = 0.0


## Piece i comes to lie: returns the height it lands on and raises the map under it.
static func _drop(p: Pile, i: int) -> float:
	var n: int = p.n
	var step: float = p.half * 2.0 / n
	var c: Vector2 = p.at[i]
	var wide: float = maxf(p.foot[i] * COVER_K, step * 0.5)
	var x0: int = clampi(int((c.x - wide + p.half) / step), 0, n - 1)
	var x1: int = clampi(int((c.x + wide + p.half) / step), 0, n - 1)
	var z0: int = clampi(int((c.y - wide + p.half) / step), 0, n - 1)
	var z1: int = clampi(int((c.y + wide + p.half) / step), 0, n - 1)
	var inner: float = maxf(p.foot[i] * REST_K, step * 0.75)
	var base: float = 0.0
	# Members into locals, and no copy of the map a piece (HeapSettle says why).
	var hs: PackedFloat32Array = p.heights
	p.heights = PackedFloat32Array()
	var half: float = p.half
	var in2: float = inner * inner
	for z: int in range(z0, z1 + 1):
		for x: int in range(x0, x1 + 1):
			var h: float = hs[z * n + x]
			if h > base and Vector2((x + 0.5) * step - half, (z + 0.5) * step - half).distance_squared_to(c) <= in2:
				base = h
	var up: float = base + p.thick[i] * PRESS
	var wide2: float = wide * wide
	for z: int in range(z0, z1 + 1):
		for x: int in range(x0, x1 + 1):
			var k: int = z * n + x
			if up > hs[k] and Vector2((x + 0.5) * step - half, (z + 0.5) * step - half).distance_squared_to(c) <= wide2:
				hs[k] = up
	p.heights = hs
	p.top = maxf(p.top, up)
	return base


## Which way and how steeply the heap rises at a point from its middle (m per m, toward higher).
static func rise(p: Pile, l: Vector2, span: float) -> Vector2:
	return Vector2(height_local(p, l + Vector2(span, 0)) - height_local(p, l - Vector2(span, 0)),
		height_local(p, l + Vector2(0, span)) - height_local(p, l - Vector2(0, span))) / (2.0 * span)


## The points of the heap's solid shape, from its middle (x, up, z): its top along `segs` spokes and
## the ground at their ends. Empty when no part of it stands SOLID_FROM_M high.
## Its rim is never higher than Lumi hops and its sides never steeper than he climbs (data "climb"),
## however the pieces lie: he always gets onto a heap with one hop and walks on up it.
static func hull(p: Pile, segs: int = 10) -> PackedVector3Array:
	var out := PackedVector3Array()
	if p.top < SOLID_FROM_M or p.n == 0:
		return out
	var step: float = p.half * 2.0 / p.n
	var foot := PackedVector2Array()
	for k: int in segs:
		var way: Vector2 = Vector2.from_angle(float(k) / segs * TAU)
		var far: float = 0.0
		var d: float = step * 0.5
		while d < p.half:
			if height_local(p, way * d) >= SOLID_FROM_M:
				far = d
			d += step
		if far <= 0.0:
			continue
		foot.append(way * far)
		for share: float in [0.3, 0.6, 0.85, 1.0]:
			var l: Vector2 = way * far * share
			out.append(Vector3(l.x, height_local(p, l), l.y))
	if foot.size() < 3:
		return PackedVector3Array()
	var peak: int = 0
	var most: float = -INF
	var hs: PackedFloat32Array = p.heights
	for k: int in hs.size():
		if hs[k] > most:
			most = hs[k]
			peak = k
	out.append(Vector3((peak % p.n + 0.5) * step - p.half, most, (peak / p.n + 0.5) * step - p.half))
	# How high it may stand this far in from its outline. (The body is the convex hull of these
	# points: held under this everywhere, for the limit itself bends inwards nowhere.)
	var climb: Dictionary = data().get("climb", {})
	var rim: float = float(climb.get("rim_m", 0.5))
	var rise_k: float = tan(deg_to_rad(float(climb.get("side_deg", 36.0))))
	var line: PackedVector2Array = Geometry2D.convex_hull(foot)
	for k: int in out.size():
		var l := Vector2(out[k].x, out[k].z)
		var inside: float = INF
		for e: int in line.size() - 1:
			inside = minf(inside, l.distance_to(Geometry2D.get_closest_point_to_segment(l, line[e], line[e + 1])))
		out[k].y = minf(out[k].y, rim + (inside if Geometry2D.is_point_in_polygon(l, line) else 0.0) * rise_k)
	for q: Vector2 in foot:
		out.append(Vector3(q.x, -0.3, q.y))
	return out


## The piles of a cell. free(Vector2, radius) -> bool: whether a heap of that radius fits there.
## start: only the small, light kinds (the hexes round the landing yard).
static func roll(cell: int, seed_value: int, room: float, start: bool, free: Callable) -> Array[Pile]:
	var d: Dictionary = data()
	var out: Array[Pile] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_value, cell, 6131])
	var huge: bool = not start and rng.randi() % int(d["huge_one_in"]) == 0
	if not huge and rng.randf() < float(d["empty_share"]):
		return out
	var count: int = 1 if huge or rng.randf() > float(d["second_share"]) else 2
	for k: int in count:
		var size: String = "huge" if huge else _weighted(rng, d["sizes"], func(_id: String) -> bool: return true)
		var kind: String = "landfill" if huge else _weighted(rng, d["kinds"], func(id: String) -> bool: return not start or bool(d["kinds"][id]["start"]))
		var order: Array[String] = ["huge", "large", "medium", "small"]
		var step: int = order.find(size)
		while step < order.size():  # no room for it: the next size down
			var sp: Dictionary = d["sizes"][order[step]]
			var r: float = rng.randf_range(sp["radius"][0], sp["radius"][1])
			var h: float = rng.randf_range(sp["height"][0], sp["height"][1])
			var at: Vector2 = _spot(rng, r, room, out, free)
			if at != Vector2.INF:
				var p := Pile.new()
				p.cell = cell
				p.kind = kind
				p.size = order[step]
				p.shape = Vector4(at.x, at.y, r, h)
				out.append(p)
				break
			step += 1
	return out


static func _spot(rng: RandomNumberGenerator, r: float, room: float, others: Array[Pile], free: Callable) -> Vector2:
	var reach: float = maxf(room - r, 0.0)
	for t: int in TRIES:
		var at: Vector2 = Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * reach
		var ok: bool = true
		for o: Pile in others:
			ok = ok and at.distance_to(Vector2(o.shape.x, o.shape.y)) > r + o.shape.z * 0.8
		if ok and bool(free.call(at, r + CLEAR_M)):
			return at
	return Vector2.INF


static func _weighted(rng: RandomNumberGenerator, table: Dictionary, allowed: Callable) -> String:
	var sum: float = 0.0
	for id: String in table:
		if bool(allowed.call(id)):
			sum += float(table[id]["weight"])
	var at: float = rng.randf() * sum
	for id: String in table:
		if bool(allowed.call(id)):
			at -= float(table[id]["weight"])
			if at < 0.0:
				return id
	return table.keys()[0]


## Which pile (index) a piece of this junk type joins, -1 for the ground.
static func join(rng: RandomNumberGenerator, piles: Array[Pile], type_id: String) -> int:
	for k: int in piles.size():
		var p: Pile = piles[k]
		if rng.randf() < float(p.size_spec()["share"]) * float(p.spec()["draws"].get(type_id, 1.0)):
			return k
	return -1
