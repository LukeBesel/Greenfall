extends RefCounted
## The switchboard of the night shift chapter (night_shift.gd), as numbers: pure, no scene. Each switch
## has one consumer. Lamps take the same current all the time; a motor pulls `start` for a moment and
## then runs on `run`. More than `limit` opens the main breaker; the switches stay as they were set.
## Closing the breaker again starts everything that is switched on at once.
##
## Nothing is timed: waiting only lets the motors settle. plan() is the shortest way to all of them
## running, from any setting of the switches.

const HOLD_S: float = 1.3         # a motor pulls its start this long, then eases off
const EASE_S: float = 2.2
const TRIP_S: float = 0.35        # over the limit this long: long enough to see the needle go there
const NEEDLE: float = 7.0         # how fast the needle follows, 1/s

var loads: Array = []             # {"id", "run", "start"}
var limit: float = 10.0
var on := PackedByteArray()
var breaker: bool = true
var needle: float = 0.0
var known: Dictionary = {}        # ids whose pull he has seen
var _since := PackedFloat64Array()
var _over: float = 0.0


func setup(p_loads: Array, p_limit: float) -> void:
	loads = p_loads
	limit = p_limit
	on.resize(loads.size())
	on.fill(0)
	_since.resize(loads.size())
	_since.fill(INF)
	breaker = true
	needle = 0.0
	_over = 0.0
	known.clear()


func flip(i: int) -> void:
	on[i] = 1 - on[i]
	_since[i] = 0.0
	if on[i] == 1 and breaker:
		known[str(loads[i]["id"])] = true


func reset() -> void:
	if breaker:
		return
	breaker = true
	_over = 0.0
	for i: int in loads.size():
		_since[i] = 0.0


func is_motor(i: int) -> bool:
	return float(loads[i]["start"]) > float(loads[i]["run"])


## What one consumer takes now.
func pull(i: int) -> float:
	if on[i] == 0 or not breaker:
		return 0.0
	var k: float = 1.0 - clampf((_since[i] - HOLD_S) / EASE_S, 0.0, 1.0)
	return lerpf(float(loads[i]["run"]), float(loads[i]["start"]), k * k * (3.0 - 2.0 * k))


func draw() -> float:
	var sum: float = 0.0
	for i: int in loads.size():
		sum += pull(i)
	return sum


## True in the moment the breaker opens.
func step(delta: float) -> bool:
	for i: int in loads.size():
		_since[i] += delta
	var now: float = draw()
	needle = lerpf(needle, now, 1.0 - exp(-NEEDLE * delta))
	_over = _over + delta if now > limit + 0.001 else 0.0
	if _over < TRIP_S:
		return false
	breaker = false
	_over = 0.0
	return true


## No motor is still starting.
func settled() -> bool:
	for i: int in loads.size():
		if on[i] == 1 and breaker and is_motor(i) and _since[i] < HOLD_S + EASE_S:
			return false
	return true


func running() -> int:
	return on.count(1) if breaker else 0


func all_run() -> bool:
	return running() == loads.size() and settled()


# --- The way there -------------------------------------------------------------------------------------------

func _mask() -> int:
	var m: int = 0
	for i: int in on.size():
		m |= on[i] << i
	return m


func _sum(mask: int, what: String) -> float:
	var s: float = 0.0
	for i: int in loads.size():
		if mask & (1 << i):
			s += float(loads[i][what])
	return s


## The switches to press, one after the other with the motors settled between: their numbers, -1 the breaker.
func plan() -> Array[int]:
	var all: int = (1 << loads.size()) - 1
	var shut: int = 1 << loads.size()  # the bit that says the breaker is closed
	var first: int = _mask() | (shut if breaker else 0)
	var from: Dictionary = {first: [-2, -2]}
	var todo: Array[int] = [first]
	while not todo.is_empty():
		var at: int = todo.pop_front()
		if at == all | shut:
			break
		var mask: int = at & all
		for i: int in range(-1, loads.size()):
			var to: int = at
			if i < 0:
				if at & shut or _sum(mask, "start") > limit:
					continue
				to = at | shut
			else:
				to = at ^ (1 << i)
				if to & (1 << i) and at & shut and _sum(mask, "run") + float(loads[i]["start"]) > limit:
					continue
			if not from.has(to):
				from[to] = [at, i]
				todo.append(to)
	var out: Array[int] = []
	var k: int = all | shut
	if not from.has(k):
		return out
	while k != first:
		out.append(int(from[k][1]))
		k = int(from[k][0])
	out.reverse()
	return out


func to_state() -> Dictionary:
	return {"on": Array(on), "breaker": breaker, "known": known.keys()}


## Everything that is on runs already: a load is no new start.
func from_state(d: Dictionary) -> void:
	var a: Array = d.get("on", [])
	if a.size() != loads.size():
		return
	for i: int in a.size():
		on[i] = 1 if int(a[i]) == 1 else 0
	breaker = bool(d.get("breaker", true))
	_since.fill(INF)
	for id: Variant in d.get("known", []):
		known[str(id)] = true
	needle = draw()
