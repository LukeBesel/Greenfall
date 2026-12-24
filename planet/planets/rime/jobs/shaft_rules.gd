extends RefCounted
## The Borehole's lamp without the world (shaft.gd draws it, tests/test_rime_job_shaft.gd checks it). The
## lamp's light falls on the shaft's wall at depth `y` (metres down) and `turn` degrees to the side (0 is
## straight ahead, plus is right). A mark can be read once the light has rested on it for a moment. Half way
## down ice shuts the shaft: every lump of it has to be warmed by the light before the lamp gets through.

const NEAR_M: float = 1.15  # so close the light has to be, up and down
const NEAR_DEG: float = 13.0
const STILL_MS: float = 0.7

var step: Dictionary
var y: float = 0.0
var turn: float = 0.0
var vy: float = 0.0
var vt: float = 0.0
var ice: Array[float] = []  # how far each lump has melted, 0 to 1
var mark: int = -1  # the light is on this one
var caught: float = 0.0  # and has rested there so long: 1 can be read
var seen: Array[int] = []  # the small things found on the way
var idle: float = 0.0  # seconds at the lever since the last mark, for the hint
var moved: float = 0.0
var turned: float = 0.0


func _init(of: Dictionary) -> void:
	step = of
	y = float(step["start"])
	for a: Variant in step["ice"]["angles"]:
		ice.append(0.0)


## What a save held; its whole numbers come back as floats.
func read_state(saved: Dictionary, all_done: bool) -> void:
	y = clampf(float(saved.get("y", step["start"])), float(step["start"]), float(step["bottom"]))
	if all_done:
		y = float(step["bottom"])
	turn = clampf(float(saved.get("turn", 0.0)), -reach(), reach())
	var had: Variant = saved.get("ice")
	for k: int in ice.size():
		ice[k] = 1.0 if all_done else clampf(float((had as Array)[k]) if had is Array and k < (had as Array).size() else 0.0, 0.0, 1.0)
	if saved.get("seen") is Array:
		seen.assign((saved["seen"] as Array).map(func(v: Variant) -> int: return int(v)))
	idle = float(saved.get("idle", 0.0))


func write_state(saved: Dictionary) -> void:
	saved["y"] = snappedf(y, 0.01)
	saved["turn"] = snappedf(turn, 0.1)
	saved["ice"] = ice.map(func(v: float) -> float: return snappedf(v, 0.01))
	saved["seen"] = seen.duplicate()
	saved["idle"] = snappedf(idle, 0.1)


func reach() -> float:
	return float(step["reach_deg"])


func marks() -> Array:
	return step["marks"]


func open() -> bool:
	return ice.all(func(v: float) -> bool: return v >= 1.0)


func ice_top() -> float:
	return float(step["ice"]["at"])


## The deepest the light gets now.
func floor_y() -> float:
	return float(step["bottom"]) if open() or y > ice_top() else ice_top()


## One frame. keys: x turns the lamp right, y lets it down (-1 to 1 each). `read_`: the marks read so far.
## Gives back what happened: "caught", "ice" (a lump is gone), "open", "find <k>", "bump".
func tick(delta: float, keys: Vector2, read_: Array) -> PackedStringArray:
	var out: PackedStringArray = []
	idle += delta
	var want: float = keys.y * float(step["speed"])
	if absf(keys.y) < 0.05:  # let go near a mark: the winder settles with the light on it
		var by: int = _near(NEAR_M, reach() * 2.0)
		want = (float(marks()[by]["at"]) - y) * 1.6 if by >= 0 else 0.0
	vy = move_toward(vy, want, delta * float(step["speed"]) * (1.4 if absf(keys.y) > 0.05 else 2.6))
	var want_t: float = keys.x * float(step["turn_deg"])
	if absf(keys.x) < 0.05 and mark >= 0:
		want_t = (float(marks()[mark]["angle"]) - turn) * 1.6
	vt = move_toward(vt, want_t, delta * float(step["turn_deg"]) * 4.0)
	var low: float = floor_y()
	var was: float = y
	y += vy * delta
	if y <= float(step["start"]) or y >= low:
		if y >= low and vy > 1.5:
			out.append("bump")
		y = clampf(y, float(step["start"]), low)
		vy = 0.0
	moved += absf(y - was)
	was = turn
	turn = clampf(turn + vt * delta, -reach(), reach())
	if absf(turn) >= reach():
		vt = 0.0
	turned += absf(turn - was)
	_warm_ice(delta, out)
	var on: int = _near(NEAR_M, NEAR_DEG)
	if on != mark:
		mark = on
		caught = 0.0
	if mark >= 0 and caught < 1.0:
		var known: bool = mark in read_
		if absf(vy) < STILL_MS:
			caught = 1.0 if known else minf(caught + delta / float(marks()[mark]["rest_s"]), 1.0)
		else:
			caught = maxf(caught - delta, 0.0)
		if caught >= 1.0 and not known:
			out.append("caught")
	for k: int in (step["finds"] as Array).size():
		var f: Dictionary = step["finds"][k]
		if k not in seen and absf(float(f["at"]) - y) < 1.5 and absf(float(f["angle"]) - turn) < NEAR_DEG + 3.0:
			seen.append(k)
			out.append("find %d" % k)
	return out


func _warm_ice(delta: float, out: PackedStringArray) -> void:
	if open() or y < ice_top() - 2.2:
		return
	for k: int in ice.size():
		if ice[k] < 1.0 and absf(float(step["ice"]["angles"][k]) - turn) < 17.0:
			ice[k] = minf(ice[k] + delta / float(step["ice"]["melt_s"]), 1.0)
			if ice[k] >= 1.0:
				idle = 0.0
				out.append("open" if open() else "ice")


## The mark the light is on, within so many metres and degrees.
func _near(m: float, deg: float) -> int:
	for k: int in marks().size():
		if absf(float(marks()[k]["at"]) - y) < m and absf(float(marks()[k]["angle"]) - turn) < deg:
			return k
	return -1


## The first mark not read yet, from the top; -1 when there is none.
func next(read_: Array) -> int:
	for k: int in marks().size():
		if k not in read_:
			return k
	return -1


## Which of the step's helping lines the card shows: "keys" at first, "ice" at the ice, "hint" when the
## player has looked for a while without finding the next mark; "" the plain count.
func help(read_: Array) -> String:
	if read_.is_empty() and seen.is_empty() and (moved < 3.0 or turned < 20.0) and idle < float(step["hint_s"]):
		return "keys"
	var k: int = next(read_)
	if not open() and y > ice_top() - 3.0:
		return "ice"
	if k >= 0 and idle > float(step["hint_s"]):
		return "hint"
	return ""


## The keys a careful player would press now (the test player).
func steer(read_: Array) -> Vector2:
	var k: int = next(read_)
	if k < 0:
		return Vector2.ZERO
	var to := Vector2(float(marks()[k]["angle"]), float(marks()[k]["at"]))
	if not open() and to.y > ice_top():
		to.y = ice_top()
		if y > ice_top() - 1.0:
			for j: int in ice.size():
				if ice[j] < 1.0:
					to.x = float(step["ice"]["angles"][j])
					break
	return Vector2(clampf((to.x - turn) / 8.0, -1.0, 1.0), clampf((to.y - y) / 2.0, -1.0, 1.0))
