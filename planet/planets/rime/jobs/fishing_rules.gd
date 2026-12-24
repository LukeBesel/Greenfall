extends RefCounted
## The rules of the magnet fishing on Lantern Lake (fishing.gd), without the world: where the holes are,
## where the lost things lie under the ice, what a magnet feels at a hole. In the base's own metres (x, z).

## The first four are the ones in front of the huts (rime_bases.gd _lake), the rest are the job's own.
const HOLES: Array[Vector2] = [Vector2(18.06, -0.92), Vector2(24.47, -1.73), Vector2(22.05, 10.12), Vector2(31.29, 5.53),
	Vector2(14.2, 3.4), Vector2(16.4, 7.4), Vector2(24.8, 4.6), Vector2(29.4, -2.0), Vector2(27.0, 10.2)]
const START: int = 4      # the hole nearest to the shelf: every search begins about here
const SHUT: int = 6       # frozen over
const THINGS: int = 5     # kettle, skate, toolbox, lens, music box
const BETWEEN: int = 2    # the toolbox lies between two holes: either one will do
const LAST: int = 4       # the music box lies under the hole that froze over
const HOLDS_M: float = 3.0   # so near, the magnet has it
const MIDDLE_TRIES: int = 8  # at least, for the second, third and fourth together
const FADES_M: float = 9.5   # further off nothing stirs: the float lies still and leans nowhere


## What still lies in the lake and can be found now: one thing, one more, then two at once, then the last.
static func waiting(found: Array) -> Array[int]:
	for round_: Array in [[0], [1], [2, 3], [4]]:
		var left: Array[int] = []
		for k: int in round_:
			if not found.has(k):
				left.append(k)
		if not left.is_empty():
			return left
	return []


## Which of them the magnet feels at a hole: the nearest. -1 when nothing is left.
static func felt(hole: int, lies: Array[Vector2], left: Array[int]) -> int:
	var best: int = -1
	for k: int in left:
		if best < 0 or lies[k].distance_to(HOLES[hole]) < lies[best].distance_to(HOLES[hole]):
			best = k
	return best


static func holds(hole: int, at: Vector2) -> bool:
	return HOLES[hole].distance_to(at) <= HOLDS_M


## How hard it tugs there, 0 to 1.
static func tug(hole: int, at: Vector2) -> float:
	return clampf(1.0 - (HOLES[hole].distance_to(at) - HOLDS_M) / (FADES_M - HOLDS_M), 0.0, 1.0)


## Where each thing lies: the same for the same seed, and never harder or easier than fair() says.
static func lay(seed_: int) -> Array[Vector2]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var out: Array[Vector2] = []
	for attempt: int in 2000:
		out = _deal(rng)
		if fair(out):
			break
	return out


static func _deal(rng: RandomNumberGenerator) -> Array[Vector2]:
	var pairs: Array[Vector2i] = []
	for a: int in HOLES.size():
		for b: int in range(a + 1, HOLES.size()):
			if HOLES[a].distance_to(HOLES[b]) < HOLDS_M * 2.0 - 0.4 and not SHUT in [a, b] and not START in [a, b]:
				pairs.append(Vector2i(a, b))
	var pair: Vector2i = pairs[rng.randi() % pairs.size()]
	var free: Array[int] = []
	for h: int in HOLES.size():
		if not h in [START, SHUT, pair.x, pair.y]:
			free.append(h)
	var out: Array[Vector2] = []
	for k: int in THINGS:
		if k == BETWEEN:
			out.append((HOLES[pair.x] + HOLES[pair.y]) * 0.5)
			continue
		var h: int = SHUT if k == LAST else free.pop_at(rng.randi() % free.size())
		out.append(HOLES[h] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.1, 0.6))
	return out


static func fair(lies: Array[Vector2]) -> bool:
	if tug(START, lies[0]) <= 0.0:
		return false  # the first hole must show him how the float leans
	var found: Array = []
	var middle: int = 0
	while found.size() < THINGS:
		var t: Vector2i = tries(lies, found)
		if t.y < 2 or t.y > (2 if found.is_empty() else 4):
			return false
		middle += t.y if found.size() in [1, 2, 3] else 0
		found.append(t.x)
	return middle >= MIDDLE_TRIES


## A careful player's search for the next thing from the hole by the shelf: he reads where the line leans
## (to about a twelfth of a turn) and whether the float lies still, trembles or dips. A still float sends
## him to the nearest hole that is not near this one. Vector2i(thing, tries).
static func tries(lies: Array[Vector2], found: Array) -> Vector2i:
	var left: Array[int] = waiting(found)
	var seen: Array = []  # [hole, direction, metres as he guesses them]
	var at: int = START
	for n: int in range(1, HOLES.size() + 1):
		var k: int = felt(at, lies, left)
		if holds(at, lies[k]):
			return Vector2i(k, n)
		if tug(at, lies[k]) <= 0.0:
			seen.append([at])
			at = _guess(seen)
			continue
		var way: Vector2 = lies[k] - HOLES[at]
		var strong: float = tug(at, lies[k])
		seen.append([at, Vector2.from_angle(snappedf(way.angle(), TAU / 12.0)), 5.0 if strong > 0.5 else 8.0])
		at = _guess(seen)
	return Vector2i(-1, 99)


static func _guess(seen: Array) -> int:
	var best: int = 0
	var best_cost: float = INF
	for h: int in HOLES.size():
		var cost: float = 0.0
		for i: int in seen.size():
			var s: Array = seen[i]
			if int(s[0]) == h:
				cost = INF
				break
			var way: Vector2 = HOLES[h] - HOLES[s[0]]
			if s.size() == 1:  # nothing within reach of that one
				cost += 9.0 if way.length() < FADES_M - 1.0 else 0.0
				cost += way.length() * 0.05 if i == seen.size() - 1 else 0.0
				continue
			var off: float = absf((s[1] as Vector2).angle_to(way)) + absf(way.length() - float(s[2])) * 0.08
			cost += off * (1.0 if i == seen.size() - 1 else 0.35)
		if cost < best_cost:
			best_cost = cost
			best = h
	return best
