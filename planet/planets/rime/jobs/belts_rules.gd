extends RefCounted
## The rules of Melt Works' ice line without anything to look at (belts.gd): what a point does, where a
## block ends up, and what to do next. A table is a Dictionary:
##   turn   [J1, J2, J3]: J1 0 = back line, 1 = front line; J2 0 = clear, 1 = blue; J3 0 = blue, 1 = grey
##   feed   the loads still on the chute, the next one first: [[round, [kind, ..]], ..]
##   wait   [[kind, ..], [kind, ..]]: what stands at the gate of the back and of the front line
## Round 1: the gates stand open. From round 2 every block stops at its gate until Lumi opens it.
## Round 3: a rod joins J1 and J3, so turning one turns the other.

const KINDS: PackedStringArray = ["clear", "blue", "grey"]
const HOLDS: int = 2  # blocks on the line at once


static func gated(round_: int) -> bool:
	return round_ >= 2


static func linked(round_: int) -> bool:
	return round_ >= 3


## The points after Lumi turned one.
static func turned(turn: Array, k: int, round_: int) -> Array:
	var out: Array = [int(turn[0]), int(turn[1]), int(turn[2])]
	out[k] = 1 - out[k]
	if linked(round_) and k == 0:
		out[2] = 1 - out[0]
	elif linked(round_) and k == 2:
		out[0] = 1 - out[2]
	return out


## The hopper behind the gate of a line (0 back, 1 front), as the points stand.
static func hopper(turn: Array, line: int) -> String:
	return KINDS[int(turn[1])] if line == 0 else KINDS[1 + int(turn[2])]


## The loads left when the first `had` blocks are in. loads: the step's own list.
static func left_after(loads: Array, had: int) -> Array:
	var out: Array = []
	for load_: Dictionary in loads:
		var ice: Array = []
		for kind: String in load_["ice"]:
			had -= 1
			if had < 0:
				ice.append(kind)
		if not ice.is_empty():
			out.append([int(load_["round"]), ice])
	return out


static func round_of(feed: Array) -> int:
	var least: int = 99
	for load_: Array in feed:
		least = mini(least, int(load_[0]))
	return 1 if least == 99 else least


## Whether the lever sends the next load now.
static func can_feed(table: Dictionary, round_: int) -> bool:
	var feed: Array = table["feed"]
	if feed.is_empty() or int(feed[0][0]) > round_:
		return false
	var on_line: int = (table["wait"][0] as Array).size() + (table["wait"][1] as Array).size()
	return on_line + (feed[0][1] as Array).size() <= HOLDS


## The table after an action: ["turn", k], ["feed"] or ["gate", line].
static func after(table: Dictionary, act: Array, round_: int) -> Dictionary:
	var t: Dictionary = table.duplicate(true)
	match str(act[0]):
		"turn":
			t["turn"] = turned(t["turn"], int(act[1]), round_)
		"feed":
			var load_: Array = (t["feed"] as Array).pop_front()
			var line: int = int(t["turn"][0])
			for kind: String in load_[1]:
				(t["wait"][line] as Array).append(kind)
				if not gated(round_):
					_through(t, line, round_)
		"gate":
			_through(t, int(act[1]), round_)
	return t


static func _through(t: Dictionary, line: int, round_: int) -> void:
	var kind: String = (t["wait"][line] as Array).pop_front()
	if hopper(t["turn"], line) != kind:
		(t["feed"] as Array).push_front([round_, [kind]])


static func acts(table: Dictionary, round_: int) -> Array:
	var out: Array = []
	for line: int in 2:
		if not (table["wait"][line] as Array).is_empty():
			out.append(["gate", line])
	if can_feed(table, round_):
		out.append(["feed"])
	for k: int in 3:
		if k != 2 or not linked(round_):
			out.append(["turn", k])
	return out


static func blocks(table: Dictionary) -> int:
	var n: int = (table["wait"][0] as Array).size() + (table["wait"][1] as Array).size()
	for load_: Array in table["feed"]:
		n += (load_[1] as Array).size()
	return n


## The shortest way to get everything on the line and the next load where it belongs: the first thing to
## do for it, [] when there is nothing. Looks at that much only, so it is quick.
static func next_act(table: Dictionary, round_: int) -> Array:
	var way: Array = solve(table, round_)
	return [] if way.is_empty() else way[0]


static func solve(table: Dictionary, round_: int) -> Array:
	var t0: Dictionary = table.duplicate(true)
	var waits: bool = not (t0["wait"][0] as Array).is_empty() or not (t0["wait"][1] as Array).is_empty()
	t0["feed"] = (t0["feed"] as Array).slice(0, 0 if waits else 1)
	if blocks(t0) == 0:
		return []
	var seen: Dictionary = {str(t0): true}
	var open: Array = [[t0, []]]
	while not open.is_empty() and seen.size() < 4000:
		var at: Array = open.pop_front()
		for act: Array in acts(at[0], round_):
			var t: Dictionary = after(at[0], act, round_)
			var way: Array = (at[1] as Array) + [act]
			if blocks(t) == 0:
				return way
			if not seen.has(str(t)):
				seen[str(t)] = true
				open.append([t, way])
	return []
