class_name TrashPiles
extends RefCounted
## Trash piles: which heap lies where, its shape, and how it goes down as it is cleaned.
## A pile gathers part of a hex's own junk pieces (SphereField draws them as always, so what a hex
## holds and pays never changes) and is padded out by drawn-only pieces (TrashPileView).
## Data: data/trash_piles.json.

const DATA: String = "res://data/trash_piles.json"
const CLEAR_M: float = 0.5  # free ground kept between a heap's foot and walls, kerbs and machines
const TRIES: int = 10

static var _data: Dictionary = {}


class Pile:
	var cell: int
	var shape: Vector4       # x, z in the cell's frame, radius, height (HexField.hex_piles)
	var kind: String
	var size: String
	var id: int
	var total: int = 0       # pieces laid in it
	var left: float = 1.0    # share of them still there

	func spec() -> Dictionary:
		return TrashPiles.kind_of(kind)

	func size_spec() -> Dictionary:
		return TrashPiles.data()["sizes"][size]


static func data() -> Dictionary:
	if _data.is_empty():
		_data = Economy.read_json(DATA)
	return _data


static func kind_of(kind: String) -> Dictionary:
	return data()["kinds"][kind]


## Height share (0..1) of a heap at dd (0 = middle, 1 = foot).
static func profile(dd: float, slope: float = 1.35) -> float:
	return pow(maxf(0.0, 1.0 - dd * dd), slope) if dd < 1.0 else 0.0


## How tall a heap stands, and how far it reaches, with `left` of its pieces still there.
static func height_k(left: float) -> float:
	return 0.0 if left <= 0.0 else 0.1 + 0.9 * pow(left, 0.8)


static func radius_k(left: float) -> float:
	return 0.0 if left <= 0.0 else 0.5 + 0.5 * sqrt(left)


## Height in metres of pile p at a point of its cell's frame.
static func height_at(p: Pile, at: Vector2) -> float:
	var r: float = p.shape.z * radius_k(p.left)
	if r <= 0.0:
		return 0.0
	var dd: float = at.distance_to(Vector2(p.shape.x, p.shape.y)) / r
	return p.shape.w * height_k(p.left) * profile(dd, float(p.spec()["slope"]))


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
