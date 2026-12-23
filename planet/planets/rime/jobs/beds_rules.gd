extends RefCounted
## The keeper's five beds (beds.gd): who may stand where by the diary, and when WREN helps. No world in here.
## A plant's "fits" (data/planets/rime/planet.json) lists the beds its own line in the diary leaves open.


## All ways to give each plant its own bed that agree with every line: [[bed of plant 0, bed of plant 1, ..], ..].
static func ways(plants: Array) -> Array:
	var out: Array = []
	_try(plants, [], out)
	return out


static func _try(plants: Array, so_far: Array, out: Array) -> void:
	if so_far.size() == plants.size():
		out.append(so_far.duplicate())
		return
	for b: Variant in plants[so_far.size()]["fits"]:
		if not so_far.has(int(b)):
			_try(plants, so_far + [int(b)], out)


## The state as it should be, whatever a save made of it: whole numbers, five places.
static func mend(state: Dictionary, count: int) -> void:
	state["hand"] = int(state.get("hand", -1))
	state["wrong"] = int(state.get("wrong", 0))
	state["read"] = bool(state.get("read", false))
	for key: String in ["where", "told"]:
		var had: Array = state.get(key, []) if state.get(key) is Array else []
		state[key] = had.map(func(v: Variant) -> int: return int(v))
	while (state["where"] as Array).size() < count:
		(state["where"] as Array).append(-1)


## The plant in this bed, -1 when it is empty.
static func in_bed(state: Dictionary, bed: int) -> int:
	return (state["where"] as Array).find(bed)


## The next plant still in the coat, going on from `after` (-1: none left there).
static func next_in_coat(state: Dictionary, after: int) -> int:
	var where: Array = state["where"]
	for step: int in range(1, where.size() + 1):
		var k: int = posmod(after + step, where.size())
		if int(where[k]) < 0 and k != int(state["hand"]):
			return k
	return -1


## Puts the plant in hand into the bed; one that stood there comes into the hand. True: it is the right bed.
static func plant(state: Dictionary, bed: int, right: Array) -> bool:
	var k: int = int(state["hand"])
	state["hand"] = in_bed(state, bed)
	if int(state["hand"]) >= 0:
		state["where"][int(state["hand"])] = -1
	state["where"][k] = bed
	if int(right[k]) == bed:
		return true
	state["wrong"] = int(state["wrong"]) + 1
	return false


## Whether WREN has something to say about plant k, just put wrong: the third time, then every second time.
static func hint_due(state: Dictionary, k: int) -> bool:
	var n: int = int(state["wrong"])
	return n >= 3 and (n - 3) % 2 == 0 and not (state["told"] as Array).has(k)
