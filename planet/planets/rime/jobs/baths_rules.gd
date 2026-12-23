extends RefCounted
## The three baths' sums, without the world (baths.gd draws them; tests/test_rime_job_baths.gd checks them).
## Every bath has a hot tap and a cold one, each open 0 to `max` clicks. One click of hot makes the bath one
## mark warmer and one mark fuller, one of cold one mark cooler and one fuller. The last bath's hot tap has
## no pipe of its own: each click takes one mark of water out of the bath it `draws` from.

const HOT: int = 0
const COLD: int = 1
const MARKS: int = 8  # both gauges read 0 to 8

var pools: Array
var most: int
var taps: Array = []  # [[hot, cold], ..]
var clicks: Array[int] = []  # turned so far at each bath, for the hints


func _init(step: Dictionary) -> void:
	pools = step["pools"]
	most = int(step["max"])
	for p: Dictionary in pools:
		taps.append(_ints(p["start"]))
		clicks.append(0)


static func _ints(v: Array) -> Array:
	return [int(v[0]), int(v[1])]


## What a save held (its whole numbers come back as floats). With nothing saved, a finished bath stands right.
func read_state(saved: Dictionary, finished: Array) -> void:
	for k: int in pools.size():
		if not finished.has(false):
			taps[k] = answer(k)
		elif saved.get("taps") is Array and (saved["taps"] as Array).size() == pools.size():
			taps[k] = _ints(saved["taps"][k])
		elif finished[k]:
			taps[k] = _ints(pools[k].get("first", pools[k]["answer"]))  # right before the last bath draws from it
		if saved.get("clicks") is Array and k < (saved["clicks"] as Array).size():
			clicks[k] = int(saved["clicks"][k])


func write_state(saved: Dictionary) -> void:
	saved["taps"] = taps.duplicate(true)
	saved["clicks"] = clicks.duplicate()


## Turns a tap one click; false at its end.
func turn(k: int, tap: int, by: int) -> bool:
	var to: int = int(taps[k][tap]) + by
	if to < 0 or to > most:
		return false
	taps[k][tap] = to
	clicks[k] += 1
	return true


func heat(k: int) -> int:
	return int(pools[k]["base"][0]) + int(taps[k][HOT]) - int(taps[k][COLD])


func water(k: int) -> int:
	return int(pools[k]["base"][1]) + int(taps[k][HOT]) + int(taps[k][COLD]) - drawn(k)


## What the other baths take out of this one.
func drawn(k: int) -> int:
	var out: int = 0
	for n: int in pools.size():
		if int(pools[n].get("draws", -1)) == k:
			out += int(taps[n][HOT])
	return out


func want_heat(k: int) -> int:
	return int(pools[k]["want"][0])


func want_water(k: int) -> int:
	return int(pools[k]["want"][1])


func right(k: int) -> bool:
	return heat(k) == want_heat(k) and water(k) == want_water(k)


## Whether bath k counts as finished now: the last one only while the one it draws from is right as well.
func ready(k: int) -> bool:
	var from: int = int(pools[k].get("draws", -1))
	return right(k) and (from < 0 or right(from))


## The clicks that make every bath right at once.
func answer(k: int) -> Array:
	return _ints(pools[k]["answer"])


## The next right click at bath k: [tap, +1 or -1], [] when its gauges are both green. It reckons with what is
## drawn from it at this moment.
func next_click(k: int) -> Array:
	for h: int in most + 1:
		for c: int in most + 1:
			if int(pools[k]["base"][0]) + h - c == want_heat(k) and int(pools[k]["base"][1]) + h + c - drawn(k) == want_water(k):
				if h != int(taps[k][HOT]):
					return [HOT, signi(h - int(taps[k][HOT]))]
				if c != int(taps[k][COLD]):
					return [COLD, signi(c - int(taps[k][COLD]))]
	return []


## How much help is due at bath k: 0 none, 1 a thought, 2 the answer.
func help(k: int) -> int:
	var after: Array = pools[k]["help"]
	return 2 if clicks[k] >= int(after[1]) else (1 if clicks[k] >= int(after[0]) else 0)
