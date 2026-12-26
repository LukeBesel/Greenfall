extends RefCounted
## Engine Nine's railway as numbers: tracks, points, the wagons on them and how the engine drives. No
## nodes and no world, so tests, the chapter (engine_nine.gd) and the test player all use the same one.
##
## PLACES. A place is a track and the metres along it. A join leaves its track ("from", at "at", for who
## moves in "dir") for an end of another track ("to", "to_end" 0 or 1). Joins with the same from, at and
## dir are one set of points; more than one of them at a track's end is a turntable. `points` says the way
## of each id: 0 straight on, 1 the join. Joins that share one id count 1, 2, 3 in the order they came.
## Where the track goes no further than the points and none is chosen, the rails end there.
## A vehicle is only its middle: the points under it are locked, so both its ends follow from that.
##
## DRIVING. speed > 0 is the way the engine faces. The throttle asks for a share of the top speed the
## caller passes; let go and it rolls out. The other way brakes, stops, waits a moment and then backs.
## It eases off by itself before an end, a gate or a wagon, so nothing is ever hit hard, but a wagon
## touched faster than COUPLE_V only clanks: let go of the throttle, then a soft push couples.
## A wagon left too close to points blocks their other ways ("foul"): go in to it and push it further.
##
## THE YARD. The engine faces the main line; every siding must branch off BEHIND it. Then no wagon can
## ever get in front of it, and each order can be made from each state: it can always fetch the wagons
## one siding after another. It needs three sidings that hold every wagon past the fouling part
## (`clear_of`), and ROOM metres of free track ahead of the first points (keep the gate further off).
## START is how the chapter begins (first = nearest the points; one row is coupled):
##     A  water, soil          the two that are the wrong way round
##     B  saplings, glass      right as they are, but last
##     C  empty                for the swap
## Asked for: soil, water, saplings, glass from the engine back. Shortest: fetch water from A, leave it
## in C, fetch soil, fetch water, fetch both from B: five trips. At 3 m/s the test player needs 2
## minutes in the yard of rail_land.gd and 3 in the longer one of the unit test. A person has to find
## out the order, sets the points and drives a trip too many: meant for 3 to 5 minutes.
##
## route_for() gives the test player its moves, play() turns the first of them into a throttle.

const ENGINE: String = "engine"
const START: Dictionary = {"A": ["water", "soil"], "B": ["saplings", "glass"], "C": []}
const ORDER: Array[String] = ["soil", "water", "saplings", "glass"]
const ENGINE_LEN: float = 8.0
const WAGON_LEN: float = 6.4
const BOGIE: float = 0.3          # each bogie's distance from the middle, as a share of the length
const ROOM: float = 45.0

const TOP_ALONE: float = 13.0     # what limits["max"] is without one
const TOP_TRAIN: float = 11.0
const COUPLE_V: float = 1.6       # m/s: softer couples, faster clanks
const PULL: float = 1.7           # m/s2 of the engine alone
const BRAKE: float = 2.4
const ROLL: float = 0.42          # it rolls out with this, and a little more the faster it is
const ENGINE_MASS: float = 3.0    # in wagons
const EASE: float = 2.6           # throttle per second
const DWELL: float = 0.4          # s at a stand before it goes the other way
const ASSIST: float = 1.2         # m/s2: eases off before what stands in the way
const END_V: float = 0.5
const TOUCH_V: float = 2.7
const HILL: float = 3.0           # m/s2 on a slope of 1: far less than real, it must stay calm
const SUB: float = 1.0 / 30.0

const APART: float = 3.2          # middles of two tracks: closer than this, two wagons touch
const EPS: float = 0.02
const FAR: float = 1.0e9
const SPARE: float = 1.0          # m the moves of route_for keep past points
const REACH: float = 250.0        # points this far ahead of the engine still belong to its yard

var R: float = 1.0
var tracks: Dictionary = {}       # id -> {"p": PackedVector3Array, "s": PackedFloat64Array}
var points: Dictionary = {}       # join id -> way (read it; change it with set_points)
var vehicles: Array[Dictionary] = []
var gates: Dictionary = {}        # id -> {"track", "m", "open"}
var speed: float = 0.0
var route_ok: bool = false        # the last route_for found a way (no moves and true: already there)

var _sw: Array[Dictionary] = []   # {"from","at","dir","through","way","clear","legs": [{"id","to","end","side","x"}]}
var _on: Dictionary = {}          # track -> Array of indices into _sw
var _ends: Dictionary = {}        # "track:end" -> [index, way]
var _veh: Dictionary = {}         # id -> its vehicle
var _trains: Array[Array] = []    # ids from the front back; the engine always faces its train's front
var _flip: Dictionary = {}        # id -> it faces its train's rear
var _span: Dictionary = {}        # id -> {"on": [[track, lo, hi]..], "sw": {index: true}}, made when asked
var _throttle: float = 0.0
var _hold: float = 0.0
var _went: float = 0.0
var _clanked: bool = false


# --- The tracks -------------------------------------------------------------------------------------

func setup(track_points: Dictionary, joins: Array, radius: float) -> void:
	R = radius
	for t: String in track_points:
		var p := PackedVector3Array(track_points[t])
		var s := PackedFloat64Array()
		var sum: float = 0.0
		for i: int in p.size():
			if i > 0:
				sum += p[i].distance_to(p[i - 1])
			s.append(sum)
		tracks[t] = {"p": p, "s": s}
		_on[t] = []
	for j: Dictionary in joins:
		_add_join(j)
	for sw: Dictionary in _sw:
		_measure(sw)
	_publish()


func _add_join(j: Dictionary) -> void:
	var from: String = str(j["from"])
	var dir: int = 1 if float(j.get("dir", 1)) > 0.0 else -1
	var at: float = clampf(float(j["at"]), 0.0, length(from))
	if at < 0.1:
		at = 0.0
	elif at > length(from) - 0.1:
		at = length(from)
	var found: int = -1
	for i: int in _on[from]:
		if int(_sw[i]["dir"]) == dir and absf(float(_sw[i]["at"]) - at) < 0.1:
			found = i
	if found < 0:
		found = _sw.size()
		var through: bool = at < length(from) if dir > 0 else at > 0.0
		_sw.append({"from": from, "at": at, "dir": dir, "through": through, "way": 0 if through else 1, "clear": 0.0, "legs": []})
		(_on[from] as Array).append(found)
	var legs: Array = _sw[found]["legs"]
	var end: int = int(j.get("to_end", 0))
	legs.append({"id": str(j["id"]), "to": str(j["to"]), "end": end, "side": str(j.get("side", "")), "x": 0.0})
	_ends["%s:%d" % [j["to"], end]] = [found, legs.size()]


## How far past the points two ways are still too close, and which way lies left of which.
func _measure(sw: Dictionary) -> void:
	var ways: Array[int] = _ways(sw)
	var f: Transform3D = frame(str(sw["from"]), float(sw["at"]))
	for w: int in ways:
		if w > 0:
			var leg: Dictionary = sw["legs"][w - 1]
			var off: Vector3 = (_leg_pos(sw, w, 14.0) - f.origin) * f.basis
			leg["x"] = atan2(off.x * int(sw["dir"]), -off.z * int(sw["dir"]))
			if ways.size() == 2 and ways[0] == 0 and str(leg["side"]) != "":
				leg["x"] = -1.0 if str(leg["side"]) == "left" else 1.0
	var clear: float = 0.0
	for a: int in ways.size():
		for b: int in range(a + 1, ways.size()):
			var most: float = minf(_leg_len(sw, ways[a]), _leg_len(sw, ways[b]))
			var s: float = 0.0
			while s < most and _leg_pos(sw, ways[a], s).distance_to(_leg_pos(sw, ways[b], s)) < APART:
				s += 0.5
			clear = maxf(clear, s)
	sw["clear"] = clear


func _ways(sw: Dictionary) -> Array[int]:
	var out: Array[int] = []
	if bool(sw["through"]):
		out.append(0)
	for k: int in (sw["legs"] as Array).size():
		out.append(k + 1)
	return out


func _leg_len(sw: Dictionary, way: int) -> float:
	if way > 0:
		return length(str(sw["legs"][way - 1]["to"]))
	return length(str(sw["from"])) - float(sw["at"]) if int(sw["dir"]) > 0 else float(sw["at"])


func _leg_pos(sw: Dictionary, way: int, s: float) -> Vector3:
	var leg: Array = _leg_from(sw, way)
	return pos(str(leg[0]), float(leg[1]) + s * int(leg[2]))


func length(track: String) -> float:
	var s: PackedFloat64Array = tracks[track]["s"]
	return s[s.size() - 1] if not s.is_empty() else 0.0


func pos(track: String, m: float) -> Vector3:
	var p: PackedVector3Array = tracks[track]["p"]
	var s: PackedFloat64Array = tracks[track]["s"]
	var i: int = clampi(s.bsearch(m, false) - 1, 0, p.size() - 2)
	return p[i].lerp(p[i + 1], clampf((m - s[i]) / maxf(s[i + 1] - s[i], 1.0e-6), 0.0, 1.0))


## Up is away from the planet, -Z along the track with the metres. Turns evenly between the points.
func frame(track: String, m: float) -> Transform3D:
	var o: Vector3 = pos(track, m)
	return _look(o, pos(track, m + 2.0) - pos(track, m - 2.0), o)


static func _look(o: Vector3, fwd: Vector3, up: Vector3) -> Transform3D:
	var f: Vector3 = fwd.normalized()
	var x: Vector3 = f.cross(up).normalized()
	return Transform3D(Basis(x, x.cross(f), -f), o)


## How far past these points a wagon must stand to leave their other ways free.
func clear_of(id: String) -> float:
	var at: Array = _find(id)
	return float(_sw[int(at[0])]["clear"]) if not at.is_empty() else 0.0


# --- Points -----------------------------------------------------------------------------------------

func _find(id: String) -> Array:
	for i: int in _sw.size():
		var legs: Array = _sw[i]["legs"]
		for k: int in legs.size():
			if str(legs[k]["id"]) == id:
				return [i, k + 1]
	return []


func _shared(sw: Dictionary) -> bool:
	var legs: Array = sw["legs"]
	return legs.size() > 1 and str(legs[0]["id"]) == str(legs[1]["id"])


func _publish() -> void:
	for sw: Dictionary in _sw:
		var legs: Array = sw["legs"]
		for k: int in legs.size():
			points[str(legs[k]["id"])] = int(sw["way"]) if _shared(sw) else int(int(sw["way"]) == k + 1)


## Chooses the way (bool or number, see the header). False when they can't be thrown: under a vehicle.
func set_points(id: String, way: Variant) -> bool:
	var at: Array = _find(id)
	if at.is_empty():
		return false
	var sw: Dictionary = _sw[int(at[0])]
	var w: int = int(way)
	if not _shared(sw) and w != 0:
		w = int(at[1])
	elif not _shared(sw) and int(sw["way"]) != int(at[1]):
		return true  # another join is chosen there: this one is off already
	return _throw(int(at[0]), w)


func _throw(i: int, way: int) -> bool:
	var sw: Dictionary = _sw[i]
	if way < 0 or way > (sw["legs"] as Array).size():
		return false
	if way == int(sw["way"]):
		return true
	if _locked(i):
		return false
	sw["way"] = way
	_publish()
	return true


## A vehicle stands or rolls over them.
func points_locked(id: String) -> bool:
	var at: Array = _find(id)
	return not at.is_empty() and _locked(int(at[0]))


func _locked(i: int) -> bool:
	for v: Dictionary in vehicles:
		if (_spans(str(v["id"]))["sw"] as Dictionary).has(i):
			return true
	return false


## The next points the train meets with a choice: ahead 1 for the way the engine faces, -1 behind it.
## {"id", "m_away" from the first coupler, "way", "ways", "side" of the way chosen now, "track", "at"}.
func next_points(ahead: int = 1) -> Dictionary:
	var i: int = _next_facing(ahead)
	if i < 0:
		return {}
	var sw: Dictionary = _sw[i]
	var way: int = int(sw["way"])
	var leg: Dictionary = sw["legs"][maxi(way - 1, 0)]
	var x: float = float(leg["x"]) if way > 0 else 0.0
	return {"id": str(leg["id"]), "m_away": _facing_gap, "way": way, "ways": _ways(sw).size(),
			"side": "straight" if absf(x) < 0.02 else ("left" if x < 0.0 else "right"), "track": str(sw["from"]), "at": float(sw["at"])}


## A and D: the next points one way further to the left (-1) or right (1). True when they moved.
func turn_points(ahead: int, side: int) -> bool:
	var i: int = _next_facing(ahead)
	if i < 0:
		return false
	var sw: Dictionary = _sw[i]
	var ways: Array[int] = _ways(sw)
	ways.sort_custom(func(a: int, b: int) -> bool: return _way_x(sw, a) < _way_x(sw, b))
	var now: int = ways.find(int(sw["way"]))
	var to: int = clampi(now + signi(side), 0, ways.size() - 1)
	return to != now and _throw(i, ways[to])


func _way_x(sw: Dictionary, way: int) -> float:
	return float(sw["legs"][way - 1]["x"]) if way > 0 else 0.0


var _facing_gap: float = 0.0

func _next_facing(ahead: int) -> int:
	if not _veh.has(ENGINE):
		return -1
	var c: Dictionary = _tip(train_of(ENGINE), ahead)
	_facing_gap = 0.0
	for guard: int in 64:
		var n: Array = _next(c)
		_facing_gap += float(n[0])
		if int(n[1]) < 0:
			return -1
		if int(n[2]) < 0 and _ways(_sw[int(n[1])]).size() > 1:
			return int(n[1])
		if not _cross(c, n, {}):
			return -1
	return -1


# --- Walking along the rails ------------------------------------------------------------------------
# A walker is {"t": track, "m": metres, "d": 1 or -1, "skip": points just passed}.

## What the walker meets next: [metres to it, points or -1, way]. Way -1: it chooses there; 0 and up: it
## comes out of that way.
func _next(c: Dictionary) -> Array:
	var t: String = c["t"]
	var m: float = c["m"]
	var d: int = c["d"]
	var best: Array = [FAR, -1, 0]
	for i: int in _on[t]:
		if i == int(c["skip"]):
			continue
		var gap: float = (float(_sw[i]["at"]) - m) * d
		if gap >= 0.0 and gap < float(best[0]):
			if int(_sw[i]["dir"]) == d:
				best = [gap, i, -1]
			elif bool(_sw[i]["through"]):
				best = [gap, i, 0]
	if int(best[1]) < 0:
		var end: int = 1 if d > 0 else 0
		best[0] = maxf(length(t) - m, 0.0) if d > 0 else maxf(m, 0.0)
		var key: String = "%s:%d" % [t, end]
		if _ends.has(key):
			best[1] = _ends[key][0]
			best[2] = _ends[key][1]
	return best


## Puts the walker past what _next found. `ways` (points -> way) goes before the way they are set now.
## False where the rails end.
func _cross(c: Dictionary, n: Array, ways: Dictionary) -> bool:
	var i: int = n[1]
	if i < 0:
		return false
	var sw: Dictionary = _sw[i]
	var way: int = int(n[2])
	if way < 0:
		way = int(ways.get(i, sw["way"]))
		if way == 0 and not bool(sw["through"]):
			return false
		if way > 0:
			var leg: Dictionary = sw["legs"][way - 1]
			c["t"] = str(leg["to"])
			c["d"] = 1 if int(leg["end"]) == 0 else -1
			c["m"] = 0.0 if int(leg["end"]) == 0 else length(str(leg["to"]))
			c["skip"] = -1
			return true
		c["d"] = int(sw["dir"])
	else:
		c["d"] = -int(sw["dir"])
	c["t"] = str(sw["from"])
	c["m"] = float(sw["at"])
	c["skip"] = i
	return true


## Moves the walker. Returns the points passed as [points, way it came out of or -1, metres to them].
func _walk(c: Dictionary, dist: float, ways: Dictionary = {}) -> Array:
	var passed: Array = []
	var gone: float = 0.0
	for guard: int in 256:
		var n: Array = _next(c)
		var gap: float = n[0]
		if gone + gap >= dist or int(n[1]) < 0:
			c["m"] = clampf(float(c["m"]) + minf(dist - gone, gap) * int(c["d"]), 0.0, length(str(c["t"])))
			break
		gone += gap
		if not _cross(c, n, ways):
			c["m"] = float(c["m"]) + gap * int(c["d"])
			break
		passed.append([n[1], n[2], gone])
	return passed


func _walker(track: String, m: float, d: int) -> Dictionary:
	return {"t": track, "m": m, "d": d, "skip": -1}


# --- Vehicles ---------------------------------------------------------------------------------------

## Stands a vehicle there, its middle at m; rev: it faces against the metres.
func add_vehicle(id: String, len_m: float, track: String, m: float, rev: bool = false) -> void:
	var v: Dictionary = {"id": id, "len": len_m, "track": track, "m": m, "rev": rev}
	vehicles.append(v)
	_veh[id] = v
	_flip[id] = false
	_trains.append([id])
	_span.clear()


## A coupled row on a track, the first one's end `depth` metres from that end of the track (0 or 1).
func add_row(ids: Array, track: String, end: int, depth: float, len_m: float = WAGON_LEN) -> void:
	for i: int in ids.size():
		var s: float = depth + len_m * (i + 0.5)
		add_vehicle(str(ids[i]), len_m, track, s if end == 0 else length(track) - s, end == 0)
		if i > 0:
			couple(str(ids[i - 1]), str(ids[i]))


func vehicle(id: String) -> Dictionary:
	return _veh.get(id, {})


## Everything coupled to it, from the front back as the engine faces.
func train_of(id: String) -> Array:
	for tr: Array in _trains:
		if tr.has(id):
			return tr
	return []


## The wagons behind the engine, the nearest first. ahead 1: those in front of it.
func wagons(ahead: int = -1) -> Array:
	var tr: Array = train_of(ENGINE)
	var at: int = tr.find(ENGINE)
	if ahead < 0:
		return tr.slice(at + 1)
	var out: Array = tr.slice(0, maxi(at, 0))
	out.reverse()
	return out


## How many wagons from the engine back stand as asked. All of them, with no other in the train: made up.
func made(order: Array) -> int:
	var have: Array = wagons()
	var n: int = 0
	while n < mini(have.size(), order.size()) and str(have[n]) == str(order[n]):
		n += 1
	return n


func train_length(id: String = ENGINE) -> float:
	return _len_of(train_of(id))


func _len_of(ids: Array) -> float:
	var sum: float = 0.0
	for id: String in ids:
		sum += float(_veh[id]["len"])
	return sum


## A walker at one end of a vehicle, looking away from it. side 1: its own front.
func _end_of(id: String, side: int) -> Dictionary:
	var v: Dictionary = _veh[id]
	var c: Dictionary = _walker(str(v["track"]), float(v["m"]), side * (-1 if bool(v["rev"]) else 1))
	_walk(c, float(v["len"]) * 0.5)
	return c


## A walker at a train's front (1) or rear (-1).
func _tip(tr: Array, side: int) -> Dictionary:
	var id: String = tr[0] if side > 0 else tr[tr.size() - 1]
	return _end_of(id, -side if bool(_flip[id]) else side)


## The rails a vehicle covers and the points under it.
func _spans(id: String) -> Dictionary:
	if _span.has(id):
		return _span[id]
	var v: Dictionary = _veh[id]
	var on: Array = []
	var sws: Dictionary = {}
	for d: int in [1, -1]:
		var c: Dictionary = _walker(str(v["track"]), float(v["m"]), d)
		var left: float = float(v["len"]) * 0.5
		for guard: int in 16:
			var n: Array = _next(c)
			var part: float = minf(left, n[0])
			var m: float = c["m"]
			on.append([c["t"], minf(m, m + part * int(c["d"])), maxf(m, m + part * int(c["d"]))])
			left -= part
			if left <= 1.0e-6 or not _cross(c, n, {}):
				break
			sws[int(n[1])] = true
	var out: Dictionary = {"on": on, "sw": sws}
	_span[id] = out
	return out


## Its place on the planet: origin between the bogies at rail top, -Z the way it faces.
func vehicle_xf(id: String) -> Transform3D:
	var v: Dictionary = _veh[id]
	var ends: Array[Vector3] = []
	for side: int in [1, -1]:
		var c: Dictionary = _walker(str(v["track"]), float(v["m"]), side * (-1 if bool(v["rev"]) else 1))
		_walk(c, float(v["len"]) * BOGIE)
		ends.append(pos(str(c["t"]), float(c["m"])))
	var mid: Vector3 = (ends[0] + ends[1]) * 0.5
	return _look(mid, ends[0] - ends[1], mid)


## Couples two vehicles whose ends meet.
func couple(a: String, b: String) -> bool:
	var ta: Array = train_of(a)
	var tb: Array = train_of(b)
	if ta.is_empty() or tb.is_empty() or ta == tb:
		return false
	if tb.has(ENGINE):
		var swap: Array = ta
		ta = tb
		tb = swap
	for side: int in [-1, 1]:
		for other: int in [1, -1]:
			var p: Dictionary = _tip(ta, side)
			var q: Dictionary = _tip(tb, other)
			var near: Array = [ta[0] if side > 0 else ta[ta.size() - 1], tb[0] if other > 0 else tb[tb.size() - 1]]
			if near.has(a) and near.has(b) and pos(str(p["t"]), float(p["m"])).distance_to(pos(str(q["t"]), float(q["m"]))) < 0.05:
				_join_trains(ta, tb, side, other)
				return true
	return false


func _join_trains(ta: Array, tb: Array, side: int, other: int) -> void:
	if side == other:  # they stand head to head: the second row counts the other way round now
		tb.reverse()
		for id: String in tb:
			_flip[id] = not bool(_flip[id])
	var row: Array = tb + ta if side > 0 else ta + tb
	_trains.erase(ta)
	_trains.erase(tb)
	_trains.append(row)


## Lets go between two neighbours. Only at a stand (false otherwise): a wagon never rolls by itself.
func uncouple(a: String, b: String) -> bool:
	var tr: Array = train_of(a)
	var i: int = mini(tr.find(a), tr.find(b))
	if i < 0 or absi(tr.find(a) - tr.find(b)) != 1 or (tr.has(ENGINE) and absf(speed) > 0.3):
		return false
	_trains.erase(tr)
	_trains.append(tr.slice(0, i + 1))
	_trains.append(tr.slice(i + 1))
	if tr.has(ENGINE):
		halt()
		_clanked = true  # a throttle still held doesn't take it straight back
	return true


func halt() -> void:
	speed = 0.0
	_throttle = 0.0
	_hold = 0.0


## Moves a whole train along the rails, forward (+) or back. No checks: step() has made them.
func _shift(tr: Array, dist: float) -> void:
	var way: int = 1 if dist >= 0.0 else -1
	for id: String in tr:
		var v: Dictionary = _veh[id]
		var face: int = way * (-1 if bool(_flip[id]) else 1)  # 1: it moves the way it faces
		var c: Dictionary = _walker(str(v["track"]), float(v["m"]), face * (-1 if bool(v["rev"]) else 1))
		_walk(c, absf(dist))
		v["track"] = c["t"]
		v["m"] = c["m"]
		v["rev"] = int(c["d"]) * face < 0
	for id: String in tr:
		_span.erase(id)


# --- What stands in the way -------------------------------------------------------------------------

func add_gate(id: String, track: String, m: float, open: bool = false) -> void:
	gates[id] = {"track": track, "m": m, "open": open}


func set_gate(id: String, open: bool) -> void:
	gates[id]["open"] = open


## Free metres ahead of a walker: {"gap", "kind": "" | "end" | "gate" | "vehicle" | "foul", "id"}.
## own: ids that don't count. The walker is used up.
func _scan(c: Dictionary, reach: float, own: Array, ways: Dictionary = {}) -> Dictionary:
	var gone: float = 0.0
	var began: Dictionary = _just_past(c, own)
	if not began.is_empty():
		reach = minf(reach, float(began["gap"]))
	var open_end: Dictionary = {"gap": reach, "kind": "", "id": ""} if began.is_empty() else began
	for guard: int in 256:
		var n: Array = _next(c)
		var hit: Dictionary = _on_piece(c, float(n[0]), own)
		var i: int = n[1]
		if i >= 0 and int(n[2]) >= 0:  # out of one way of the points: is another one blocked?
			var foul: String = _fouls(i, int(n[2]), own)
			var stop: float = float(n[0]) - float(_sw[i]["clear"])
			# a nose already beside it came in from the points and may go out again
			if foul != "" and stop > -EPS and stop < float(hit["gap"]):
				hit = {"gap": maxf(stop, 0.0), "kind": "foul", "id": foul}
		if str(hit["kind"]) != "":
			hit["gap"] = gone + float(hit["gap"])
			return hit if float(hit["gap"]) < reach else open_end
		gone += float(n[0])
		if gone >= reach:
			break
		if not _cross(c, n, ways):
			return {"gap": gone, "kind": "end", "id": ""}
		if int(n[2]) < 0:
			var way: int = int(ways.get(i, _sw[i]["way"]))
			var foul: String = _fouls(i, way, own)
			if foul != "":
				var room: float = maxf(_foul_depth - 1.0, 0.0)
				var inner: Dictionary = _on_piece(c, room, own)
				if str(inner["kind"]) == "":
					inner = {"gap": room, "kind": "foul", "id": foul}
				inner["gap"] = gone + float(inner["gap"])
				return inner if float(inner["gap"]) < reach else open_end
	return open_end


## A nose that is past points already, but not clear of them, still has the other way's wagon beside it.
func _just_past(c: Dictionary, own: Array) -> Dictionary:
	var best: Dictionary = {}
	for i: int in _sw.size():
		for w: int in _ways(_sw[i]):
			var leg: Array = _leg_from(_sw[i], w)
			var deep: float = (float(c["m"]) - float(leg[1])) * int(leg[2])
			if str(leg[0]) != str(c["t"]) or int(leg[2]) != int(c["d"]) or deep <= 0.0 or deep >= float(_sw[i]["clear"]):
				continue
			var foul: String = _fouls(i, w, own)
			var gap: float = maxf(_foul_depth - 1.0 - deep, 0.0)
			if foul != "" and (best.is_empty() or gap < float(best["gap"])):
				best = {"gap": gap, "kind": "foul", "id": foul}
	return best


## Where a way begins: [track, metres, 1 or -1 as they run away from the points].
func _leg_from(sw: Dictionary, way: int) -> Array:
	if way == 0:
		return [sw["from"], sw["at"], sw["dir"]]
	var leg: Dictionary = sw["legs"][way - 1]
	return [leg["to"], 0.0, 1] if int(leg["end"]) == 0 else [leg["to"], length(str(leg["to"])), -1]


func _on_piece(c: Dictionary, most: float, own: Array) -> Dictionary:
	var t: String = c["t"]
	var m: float = c["m"]
	var d: int = c["d"]
	var best: Dictionary = {"gap": FAR, "kind": "", "id": ""}
	for g: String in gates:
		if not bool(gates[g]["open"]) and str(gates[g]["track"]) == t:
			var gap: float = (float(gates[g]["m"]) - m) * d
			if gap > -EPS and gap <= most and gap < float(best["gap"]):
				best = {"gap": maxf(gap, 0.0), "kind": "gate", "id": g}
	for v: Dictionary in vehicles:
		var id: String = v["id"]
		if own.has(id):
			continue
		for s: Array in _spans(id)["on"]:
			if str(s[0]) != t:
				continue
			var near: float = (float(s[1]) - m) if d > 0 else (m - float(s[2]))
			var far: float = (float(s[2]) - m) if d > 0 else (m - float(s[1]))
			if far > EPS and near <= most and near < float(best["gap"]):
				best = {"gap": maxf(near, 0.0), "kind": "vehicle", "id": id}
	return best


var _foul_depth: float = 0.0

## The vehicle that stands on another way of these points, too close to them ("" none).
func _fouls(i: int, way: int, own: Array) -> String:
	var sw: Dictionary = _sw[i]
	var clear: float = sw["clear"]
	var who: String = ""
	_foul_depth = clear
	for w: int in _ways(sw):
		if w == way:
			continue
		var leg: Array = _leg_from(sw, w)
		var t: String = leg[0]
		var zero: float = leg[1]
		var d: int = leg[2]
		for v: Dictionary in vehicles:
			if own.has(v["id"]):
				continue
			for s: Array in _spans(str(v["id"]))["on"]:
				if str(s[0]) == t:
					var a: float = (float(s[1]) - zero) * d
					var b: float = (float(s[2]) - zero) * d
					if maxf(a, b) > EPS and minf(a, b) < _foul_depth - EPS:
						_foul_depth = maxf(minf(a, b), 0.0)
						who = str(v["id"])
	return who


## Points every 2 m along the way ahead (1) or behind (-1) from the first coupler, to what stops it.
func path_ahead(metres: float, ahead: int = 1) -> PackedVector3Array:
	var tr: Array = train_of(ENGINE)
	var out := PackedVector3Array()
	var most: float = float(_scan(_tip(tr, ahead), metres, tr)["gap"])
	var c: Dictionary = _tip(tr, ahead)
	var gone: float = 0.0
	while true:
		out.append(pos(str(c["t"]), float(c["m"])))
		if gone >= most:
			return out
		var part: float = minf(2.0, most - gone)
		_walk(c, part)
		gone += part
	return out


# --- Driving ----------------------------------------------------------------------------------------

## limits: "max" m/s now (13 alone, 11 with a train, 3 in the yard), "gates" more closed ones as
## [{"track", "m"}..], "couple" m/s, "hill" 0..1 how much slopes count.
## Events: {"kind": "touch", "a", "b", "speed", "coupled"}, {"kind": "end", "speed", "why": "end" | "gate" |
## "foul", "id"}, {"kind": "points", "id", "way"} when the train itself pushed them over.
func step(throttle: float, limits: Dictionary, delta: float) -> Array:
	var events: Array = []
	if not _veh.has(ENGINE) or delta <= 0.0:
		return events
	var extra: Array = limits.get("gates", [])
	for i: int in extra.size():
		gates["_%d" % i] = {"track": str(extra[i]["track"]), "m": float(extra[i]["m"]), "open": false}
	var n: int = clampi(ceili(delta / SUB - 0.001), 1, 1800)
	for i: int in n:
		_sub(clampf(throttle, -1.0, 1.0), limits, minf(delta / n, SUB), events)
	for i: int in extra.size():
		gates.erase("_%d" % i)
	return events


func _sub(throttle: float, limits: Dictionary, dt: float, events: Array) -> void:
	var tr: Array = train_of(ENGINE)
	var top: float = float(limits.get("max", TOP_TRAIN if tr.size() > 1 else TOP_ALONE))
	if absf(throttle) < 0.05:
		throttle = 0.0
	if throttle == 0.0 or throttle * _went < 0.0:
		_clanked = false
	_accelerate(throttle, top, tr.size() - 1, float(limits.get("hill", 1.0)) * _slope(tr), dt)
	if speed == 0.0:
		return
	var way: int = 1 if speed > 0.0 else -1
	_went = way
	var hit: Dictionary = _scan(_tip(tr, way), speed * speed / (2.0 * ASSIST) + 4.0, tr)
	var gap: float = hit["gap"]
	var kind: String = hit["kind"]
	if kind != "":  # ease off before it gets there
		var least: float = TOUCH_V if kind == "vehicle" else END_V
		var most: float = sqrt(least * least + 2.0 * ASSIST * gap)
		if absf(speed) > most:
			speed = way * maxf(most, absf(speed) - 4.0 * dt)
	var go: float = minf(absf(speed) * dt, gap)
	if go > 0.0:
		for p: Array in _walk(_tip(tr, way), go):
			if int(p[1]) >= 0 and int(_sw[int(p[0])]["way"]) != int(p[1]) and _throw(int(p[0]), int(p[1])):
				var legs: Array = _sw[int(p[0])]["legs"]
				var id: String = str(legs[maxi(int(p[1]) - 1, 0)]["id"])
				events.append({"kind": "points", "id": id, "way": int(points[id])})
		_shift(tr, go * way)
	if kind == "" or absf(speed) * dt < gap:
		return
	var v: float = absf(speed)
	if kind != "vehicle":
		speed = 0.0
		if v > 0.12:
			events.append({"kind": "end", "speed": v, "why": kind, "id": str(hit["id"])})
		return
	var id: String = hit["id"]
	var barred: bool = way > 0 and limits.has("nose") and not (limits["nose"] as Array).has(id)
	_touch(tr, way, id, v, -1.0 if barred else float(limits.get("couple", COUPLE_V)), events)


func _touch(tr: Array, way: int, id: String, v: float, soft: float, events: Array) -> void:
	var mine: String = tr[0] if way > 0 else tr[tr.size() - 1]
	if v > soft or _clanked:
		speed = 0.0
		if v > 0.12:
			events.append({"kind": "touch", "a": mine, "b": id, "speed": v, "coupled": false, "barred": soft < 0.0})
		_clanked = true
		return
	var theirs: Array = train_of(id)
	var done: bool = couple(mine, id)
	speed *= (ENGINE_MASS + tr.size()) / (ENGINE_MASS + tr.size() + theirs.size()) if done else 0.0
	events.append({"kind": "touch", "a": mine, "b": id, "speed": v, "coupled": done})


func _accelerate(throttle: float, top: float, n: int, hill: float, dt: float) -> void:
	var weight: float = ENGINE_MASS / (ENGINE_MASS + 0.8 * n)
	_throttle = move_toward(_throttle, throttle, EASE * dt)
	if throttle * _throttle < 0.0:
		_throttle = 0.0
	if speed == 0.0:
		_hold = maxf(_hold - dt, 0.0)
		if throttle == 0.0 or (_hold > 0.0 and throttle * _went < 0.0):
			_throttle = 0.0
			return
	var way: float = signf(speed) if speed != 0.0 else signf(throttle)
	var v: float = absf(speed)
	var roll: float = (ROLL + 0.03 * v) * sqrt(weight)
	var slope: float = clampf(-hill * way * HILL, -roll * 0.7, roll * 0.7)  # it always comes to rest
	if throttle * way > 0.0:
		var want: float = top * absf(throttle)
		if v <= want:
			# the last bit comes slowly, as with everything heavy
			var a: float = PULL * weight * absf(_throttle) * clampf((want - v) / 2.0, 0.12, 1.0)
			v = minf(v + maxf(a + slope, 0.05) * dt, want)
		else:
			v = maxf(v - (1.2 if v > top else roll) * dt, want)
	elif throttle * way < 0.0:
		v -= maxf(BRAKE * sqrt(weight) * absf(_throttle), roll) * dt
	else:
		v += (slope - roll) * dt
		if v > top:
			v = maxf(v - 1.2 * dt, top)
	if v <= 0.0:
		speed = 0.0
		_hold = DWELL
		_throttle = 0.0
	else:
		speed = v * way


## Metres up per metre along the train, forward.
func _slope(tr: Array) -> float:
	var a: Dictionary = _tip(tr, 1)
	var b: Dictionary = _tip(tr, -1)
	return (pos(str(a["t"]), float(a["m"])).length() - pos(str(b["t"]), float(b["m"])).length()) / maxf(_len_of(tr), 1.0)


# --- Saving -----------------------------------------------------------------------------------------

func to_state() -> Dictionary:
	var rows: Array = []
	for tr: Array in _trains:
		var row: Array = []
		for id: String in tr:
			var v: Dictionary = _veh[id]
			row.append({"id": id, "len": v["len"], "track": v["track"], "m": _snap(str(v["track"]), float(v["m"])), "rev": v["rev"], "flip": _flip[id]})
		rows.append(row)
	var open: Dictionary = {}
	for g: String in gates:
		open[g] = gates[g]["open"]
	return {"trains": rows, "points": points.duplicate(), "gates": open}


## A middle a hair past the points, as a save rounds it, would be on the wrong way: it is at them.
func _snap(track: String, m: float) -> float:
	for i: int in _on[track]:
		if absf(float(_sw[i]["at"]) - m) < 0.002:
			return _sw[i]["at"]
	return m


## No vehicle left on the rails.
func clear() -> void:
	vehicles.clear()
	_veh.clear()
	_flip.clear()
	_trains.clear()
	_span.clear()
	halt()
	_went = 0.0
	_clanked = false


## Everything where it was, standing. False (and nothing changed) when it doesn't fit these tracks.
func from_state(d: Dictionary) -> bool:
	var rows: Array = d.get("trains", [])
	if rows.is_empty():
		return false
	for row: Array in rows:
		for v: Dictionary in row:
			if not tracks.has(str(v["track"])):
				return false
	clear()
	var ways: Dictionary = d.get("points", {})
	for sw: Dictionary in _sw:
		var legs: Array = sw["legs"]
		var way: int = 0
		for k: int in legs.size():
			var saved: int = int(ways.get(str(legs[k]["id"]), points[str(legs[k]["id"])]))
			if saved != 0:
				way = clampi(saved, 0, legs.size()) if _shared(sw) else k + 1
		sw["way"] = way
	_publish()
	var open: Dictionary = d.get("gates", {})
	for g: String in open:
		if gates.has(g):
			gates[g]["open"] = bool(open[g])
	for row: Array in rows:
		var ids: Array = []
		for v: Dictionary in row:
			var id: String = str(v["id"])
			var t: String = str(v["track"])
			add_vehicle(id, float(v["len"]), t, _snap(t, clampf(float(v["m"]), 0.0, length(t))), bool(v["rev"]))
			_flip[id] = bool(v["flip"])
			ids.append(id)
			_trains.pop_back()
		_trains.append(ids)
	return true



# --- The moves for the test player ------------------------------------------------------------------

## What to do, in order, so that the wagons of `order` stand behind the engine (nearest first, none in
## front, no other between) and then vehicle `who` of the train stands at goal_m of goal_track. An empty
## order leaves the train as it is, an empty track lets it end where it is. side 1: wagons in front instead.
## Moves: {"do": "go", "dir": 1 | -1, "points": {id: way}, "who", "track", "m", "touch": id or "", "metres"}
## (drive that way until `who` is at m, or until it couples to `touch`) and {"do": "uncouple", "a", "b"}.
## Each has "train", the engine's train as it must be when the move begins. No moves: look at route_ok,
## false = there is no way.
func route_for(order: Array, goal_track: String = "", goal_m: float = 0.0, who: String = ENGINE, side: int = -1) -> Array:
	var g: RefCounted = _ghost()
	var moves: Array = []
	route_ok = order.is_empty() or bool(g.call("_shunt", order, {}, side, moves))
	if route_ok and goal_track != "":
		route_ok = bool(g.call("_drive", who, goal_track, goal_m, moves))
	return moves if route_ok else []


## The same for wagons that have to be left on a track each: {wagon: track}. The tracks must branch off
## on that side of the engine.
func route_put(places: Dictionary, side: int = -1) -> Array:
	var moves: Array = []
	route_ok = bool(_ghost().call("_shunt", [], places, side, moves))
	return moves if route_ok else []


## What the controls should do now for one move: {"done", "throttle" -1..1, "points": {id: way} still to
## throw, "turn": -1 | 1 for the next points one way left or right, "uncouple": [a, b] or [], "again"}.
## again: the train is not the one the move is for (it rolled on into one more wagon): ask route_for anew.
func play(move: Dictionary, top: float) -> Dictionary:
	var out: Dictionary = {"done": false, "throttle": 0.0, "points": {}, "turn": 0, "uncouple": [], "again": false}
	if str(move["do"]) == "uncouple":
		var tr: Array = train_of(str(move["a"]))
		out["done"] = not tr.has(str(move["b"]))
		if absf(speed) > 0.05:
			out["throttle"] = -0.5 * signf(speed)
		elif not bool(out["done"]):
			out["again"] = move["train"] != train_of(ENGINE)
			out["uncouple"] = [] if out["again"] else [move["a"], move["b"]]
		return out
	var touch: String = move["touch"]
	if touch != "" and train_of(ENGINE).has(touch):
		out["done"] = true
		return out
	if move["train"] != train_of(ENGINE):
		out["again"] = true
		return out
	if _clanked and speed == 0.0:
		return out  # hands off the throttle first, or it doesn't couple
	var ways: Dictionary = {}
	for id: String in move["points"]:
		var at: Array = _find(id)
		var want: int = int(move["points"][id])
		var way: int = want if _shared(_sw[int(at[0])]) or want == 0 else int(at[1])
		ways[int(at[0])] = way
		if int(_sw[int(at[0])]["way"]) != way and not _locked(int(at[0])):
			out["points"][id] = want
	var dir: int = move["dir"]
	var gap: float = _gap_to(str(move["who"]), dir, str(move["track"]), float(move["m"]), ways, 9000.0)
	if gap < 0.0 and touch == "":  # a little too far
		gap = _gap_to(str(move["who"]), -dir, str(move["track"]), float(move["m"]), ways, 200.0)
		dir = -dir
	if touch == "" and gap >= 0.0 and gap < 0.3:
		out["done"] = absf(speed) < 0.02
		out["throttle"] = 0.0 if absf(speed) < 0.02 else -0.6 * signf(speed)
		return out
	var want_v: float = sqrt(1.4 * maxf(gap, 0.0)) if touch == "" else sqrt(0.8 + 1.2 * maxf(gap, 0.0))
	var next: int = _next_facing(dir)
	if next >= 0 and ways.has(next) and int(ways[next]) != int(_sw[next]["way"]):
		out["turn"] = 1 if _way_x(_sw[next], int(ways[next])) > _way_x(_sw[next], int(_sw[next]["way"])) else -1
		want_v = minf(want_v, sqrt(1.2 * maxf(_facing_gap - 1.5, 0.0)))
	want_v = minf(want_v, top)
	if speed * dir < 0.0 or (speed == 0.0 and want_v > 0.0) or absf(speed) <= want_v:
		out["throttle"] = dir * clampf(want_v / top, 0.1, 1.0) if want_v > 0.05 else 0.0
	elif absf(speed) > want_v + 0.2:
		out["throttle"] = -0.6 * dir
	return out


## Metres until the middle of `who` is there when the train goes that way (-1: not on the way).
func _gap_to(who: String, dir: int, track: String, m: float, ways: Dictionary, most: float) -> float:
	var v: Dictionary = _veh[who]
	var face: int = dir * (-1 if bool(_flip[who]) else 1)
	var c: Dictionary = _walker(str(v["track"]), float(v["m"]), face * (-1 if bool(v["rev"]) else 1))
	var gone: float = 0.0
	while gone < most:
		var n: Array = _next(c)
		var here: float = (m - float(c["m"])) * int(c["d"])
		if str(c["t"]) == track and here >= -0.001 and here <= float(n[0]) + 0.001:
			return gone + maxf(here, 0.0)
		gone += float(n[0])
		if not _cross(c, n, ways):
			break
	return -1.0


## A copy to try the moves on.
func _ghost() -> RefCounted:
	var g: RefCounted = (get_script() as GDScript).new()
	g.set("R", R)
	g.set("tracks", tracks)
	g.set("_on", _on)
	g.set("_ends", _ends)
	g.set("_sw", _sw.duplicate(true))
	g.set("points", points.duplicate())
	g.set("gates", gates.duplicate(true))
	g.call("from_state", to_state())
	return g


# --- Shunting ---------------------------------------------------------------------------------------
# Seen from the engine the yard is a tree: sections of rail between points, every siding a leaf. A trip
# into a siding puts its row behind the train's; then the train is cut anywhere and the engine leaves with
# the first part. So a state is only who stands in which row, and a plain search finds the fewest trips.
# Rows on the way, or too close to points, block what lies behind them and are fetched whole first.

func _shunt(order: Array, places: Dictionary, side: int, moves: Array) -> bool:
	if not order.is_empty() and not wagons(-side).is_empty():
		return false  # a wagon on the engine's other side can't get past it
	var yard: Dictionary = _yard(side)
	if yard.is_empty():
		return false
	var trips: Array = _trips(yard, order, places, side)
	if trips.size() == 1 and int(trips[0][0]) < 0:
		return false
	for trip: Array in trips:
		if not _trip(yard["secs"][int(trip[0])], int(trip[1]), side, moves):
			return false
	return true


## The sections behind (side -1) the engine and the rows that stand on them.
func _yard(side: int) -> Dictionary:
	var tr: Array = train_of(ENGINE)
	var free: float = float(_scan(_tip(tr, -side), 4000.0, tr)["gap"])
	var root: Dictionary = _tip(tr, -side)
	var ahead: float = 0.0
	for p: Array in _walk(_tip(tr, -side), minf(free, REACH)):
		if int(p[1]) >= 0:  # it stands inside the yard: begin where the last siding joins
			ahead = float(p[2])
			var sw: Dictionary = _sw[int(p[0])]
			root = _walker(str(sw["from"]), float(sw["at"]), -int(sw["dir"]))
			root["skip"] = int(p[0])
	var back: float = minf(5.0, free - ahead) - 0.2  # never quite at a gate its nose touches
	if back > 0.0:
		_walk(root, back)
	root["d"] = -int(root["d"])
	if back < 0.0:
		_walk(root, -back)
	root["skip"] = -1
	var secs: Array = []
	_grow(secs, root, {}, 0.0, [], [])
	var room: float = FAR
	if not bool(secs[0]["leaf"]):
		room = float(secs[0]["end"]) + free - ahead - back
	for other: Array in _trains:
		if other != tr:
			_place_row(secs, other)
	for sec: Dictionary in secs:
		(sec["rows"] as Array).sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	return {"secs": secs, "room": room}


func _grow(secs: Array, c: Dictionary, ways: Dictionary, s: float, segs: Array, forks: Array) -> void:
	var me: int = secs.size()
	var sec: Dictionary = {"ways": ways, "segs": segs.duplicate(), "own": segs.size(), "forks": forks, "leaf": true, "end": s, "rows": [], "safe": 0.0}
	secs.append(sec)
	for f: Array in forks:
		sec["safe"] = maxf(float(sec["safe"]), float(f[1]) + float(_sw[int(f[0])]["clear"]) + SPARE)
	for guard: int in 64:
		var n: Array = _next(c)
		var part: float = n[0]
		var shut: Dictionary = _on_piece(c, part, _veh.keys())
		if str(shut["kind"]) == "gate":
			part = shut["gap"]
		(sec["segs"] as Array).append([c["t"], c["m"], c["d"], part, s])
		s += part
		sec["end"] = s
		var i: int = n[1]
		if str(shut["kind"]) == "gate" or i < 0 or s > 6000.0 or secs.size() > 48 or ways.has(i):
			return
		var choice: Array[int] = _ways(_sw[i])
		if int(n[2]) >= 0 or choice.size() < 2:
			if not _cross(c, n, {}):
				return
			continue
		sec["leaf"] = false
		for w: int in choice:
			var on: Dictionary = c.duplicate()
			var chosen: Dictionary = ways.duplicate()
			chosen[i] = w
			_cross(on, n, chosen)
			_grow(secs, on, chosen, s, sec["segs"], forks + [[i, s, me]])
		return


## Metres from the yard's root to a place on a section's way (-1: not on it).
static func _along(segs: Array, from: int, track: String, m: float) -> float:
	for k: int in range(from, segs.size()):
		var g: Array = segs[k]
		var x: float = (m - float(g[1])) * int(g[2])
		if str(g[0]) == track and x > -EPS and x < float(g[3]) + EPS:
			return float(g[4]) + clampf(x, 0.0, float(g[3]))
	return -1.0


func _place_row(secs: Array, row: Array) -> void:
	for k: int in secs.size():
		var sec: Dictionary = secs[k]
		var near: float = FAR
		var first: String = ""
		for id: String in row:
			for s: Array in _spans(id)["on"]:
				if float(s[2]) - float(s[1]) < EPS:
					continue
				var mid: float = _along(sec["segs"], int(sec["own"]), str(s[0]), (float(s[1]) + float(s[2])) * 0.5)
				for m: float in [float(s[1]), float(s[2])]:
					var at: float = _along(sec["segs"], int(sec["own"]), str(s[0]), m)
					if mid >= 0.0 and at >= 0.0 and at < near:
						near = at
						first = id
		if first == "":
			continue
		var ids: Array = row.duplicate()
		if first != str(ids[0]):
			ids.reverse()
		var owner: int = k
		for f: Array in sec["forks"]:
			if near < float(f[1]) + float(_sw[int(f[0])]["clear"]):
				owner = int(f[2])  # it blocks these points: it counts as standing before them
				break
		(secs[owner]["rows"] as Array).append([near, ids, k])
		return


## The trips as [section, wagons to leave with]. [[-1, 0]] when there is no way.
func _trips(yard: Dictionary, order: Array, places: Dictionary, side: int) -> Array:
	var secs: Array = yard["secs"]
	var names: Array = []       # a wagon is one letter in the search
	var spots: Array = []       # [section to go to, holds, blocked by.., track, leaf]
	var state: Array = [_letters(names, wagons(side))]
	var empty: Array = []
	var index: Dictionary = {}
	for k: int in secs.size():
		var sec: Dictionary = secs[k]
		var hold: float = float(sec["end"]) - float(sec["safe"])
		var track: String = (sec["segs"] as Array)[-1][0]
		var rows: Array = sec["rows"]
		if rows.is_empty() and not (bool(sec["leaf"]) and hold >= WAGON_LEN):
			continue
		var text: String = ""
		for row: Array in rows:
			text += _letters(names, row[1])
		if rows.is_empty() and not places.values().has(track):
			empty.append([float(sec["safe"]), k])
			continue
		index[k] = spots.size()
		spots.append([k, hold, k, track, bool(sec["leaf"])])
		state.append(text)
	empty.sort()
	for e: Array in empty.slice(0, maxi(3, 5 - spots.size())):
		var sec: Dictionary = secs[int(e[1])]
		index[int(e[1])] = spots.size()
		spots.append([int(e[1]), float(sec["end"]) - float(sec["safe"]), int(e[1]), str((sec["segs"] as Array)[-1][0]), true])
		state.append("")
	var blocks: Array = []
	for spot: Array in spots:
		var by: Array[int] = []
		for f: Array in secs[int(spot[2])]["forks"]:
			if index.has(int(f[2])):
				by.append(int(index[int(f[2])]) + 1)
		blocks.append(by)
	for id: Variant in (order if places.is_empty() else places.keys()):
		if not names.has(str(id)):
			return [[-1, 0]]
	# Only leaf tracks can satisfy _placed. Reject a missing destination before trying wagon orders.
	for track: Variant in places.values():
		if not spots.any(func(spot: Array) -> bool: return bool(spot[4]) and str(spot[3]) == str(track)):
			return [[-1, 0]]
	var goal: String = _letters(names, order)
	var room: float = float(yard["room"]) - ENGINE_LEN - _len_of(wagons(-side)) - SPARE - 0.5
	var from: Dictionary = {"|".join(PackedStringArray(state)): []}
	var line: Array = [state]
	var at: int = 0
	while at < line.size():
		var now: Array = line[at]
		at += 1
		var key: String = "|".join(PackedStringArray(now))
		if (places.is_empty() and str(now[0]) == goal) or (not places.is_empty() and _placed(now, spots, names, places)):
			var trips: Array = []
			while not (from[key] as Array).is_empty():
				var spot: Array = spots[int(from[key][1])]
				var cut: int = from[key][2]
				if bool(spot[4]):
					trips.push_front([spot[0], cut])
				else:  # each row may hang over another way: one by one, the nearest first
					var rows: Array = secs[int(spot[2])]["rows"].duplicate()
					rows.reverse()
					for row: Array in rows:
						trips.push_front([row[2], cut])
						cut -= (row[1] as Array).size()
				key = from[key][0]
			return trips
		for j: int in spots.size():
			var free: bool = true
			for b: int in blocks[j]:
				free = free and str(now[b]) == ""
			if not free:
				continue
			var mine: int = str(now[0]).length()
			var all: String = str(now[0]) + str(now[j + 1])
			for cut: int in range(0 if bool(spots[j][4]) else all.length(), all.length() + 1):
				var rest: String = all.substr(cut)
				if cut == mine or _length_of(names, rest) > float(spots[j][1]) or _length_of(names, all.left(cut)) > room:
					continue
				var then: Array = now.duplicate()
				then[0] = all.left(cut)
				then[j + 1] = rest
				var next: String = "|".join(PackedStringArray(then))
				if not from.has(next):
					from[next] = [key, j, cut]
					line.append(then)
	return [[-1, 0]]


static func _letters(names: Array, ids: Array) -> String:
	var out: String = ""
	for id: Variant in ids:
		if not names.has(str(id)):
			names.append(str(id))
		out += char(97 + names.find(str(id)))
	return out


func _length_of(names: Array, text: String) -> float:
	var sum: float = 0.0
	for i: int in text.length():
		sum += float(_veh[names[text.unicode_at(i) - 97]]["len"])
	return sum


func _placed(now: Array, spots: Array, names: Array, places: Dictionary) -> bool:
	for id: String in places:
		var there: bool = false
		for j: int in spots.size():
			if str(spots[j][3]) == str(places[id]) and bool(spots[j][4]):
				there = there or str(now[j + 1]).contains(_letters(names, [id]))
		if not there:
			return false
	return true


## One trip as moves, tried out on this copy: out of where it is, in to the section, cut, stand.
func _trip(sec: Dictionary, keep: int, side: int, moves: Array) -> bool:
	var tr: Array = train_of(ENGINE)
	var tip: Dictionary = _tip(tr, side)
	if _along(sec["segs"], 0, str(tip["t"]), float(tip["m"])) < 0.0:
		tip["d"] = -int(tip["d"])
		tip["skip"] = -1
		var out: float = 0.0
		var found: bool = false
		for guard: int in 32:
			var n: Array = _next(tip)
			out += float(n[0])
			if not _cross(tip, n, {}):
				break
			if _along(sec["segs"], 0, str(tip["t"]), float(tip["m"])) >= 0.0:
				found = true
				break
		out += SPARE
		if not found or float(_scan(_tip(tr, -side), out + 1.0, tr)["gap"]) < out:
			return false
		_go(-side, out, {}, "", moves)
	for guard: int in 16:
		var row: Array = wagons(side)
		if row.size() == keep:
			return true  # the last one may hang over into another section
		tr = train_of(ENGINE)
		tip = _tip(tr, side)
		var at: float = _along(sec["segs"], 0, str(tip["t"]), float(tip["m"]))
		if at < 0.0:
			return false
		var more: float = FAR
		if row.size() > keep:
			var rest: Array = row.slice(keep)
			more = float(sec["safe"]) + 0.5 - (at - _len_of(rest))
			if more < 0.01:  # not 0: it may be a rounding error short of the place
				return _cut(row, keep, moves)
		var ways: Dictionary = {}
		for f: Array in sec["forks"]:
			if float(f[1]) >= at - EPS:
				if not _throw(int(f[0]), int(sec["ways"][int(f[0])])):
					return false
				_name_way(int(f[0]), int(sec["ways"][int(f[0])]), ways)
		var hit: Dictionary = _scan(_tip(tr, side), minf(more + 1.0, 9000.0), tr)
		if str(hit["kind"]) == "vehicle" and float(hit["gap"]) <= more:
			_go(side, float(hit["gap"]), ways, str(hit["id"]), moves)
		elif more < FAR and float(hit["gap"]) >= more - 0.6:
			_go(side, minf(more, float(hit["gap"])), ways, "", moves)
			if more > float(hit["gap"]):
				return _cut(row, keep, moves)
		else:
			return false
	return false


func _cut(row: Array, keep: int, moves: Array) -> bool:
	var a: String = str(row[keep - 1]) if keep > 0 else ENGINE
	moves.append({"do": "uncouple", "a": a, "b": str(row[keep]), "train": train_of(ENGINE).duplicate()})
	return uncouple(a, str(row[keep]))


func _name_way(i: int, way: int, into: Dictionary) -> void:
	var legs: Array = _sw[i]["legs"]
	if way > 0:
		into[str(legs[way - 1]["id"])] = way if _shared(_sw[i]) else 1
		return
	for leg: Dictionary in legs:
		into[str(leg["id"])] = 0


## Writes down a drive and does it on this copy.
func _go(dir: int, dist: float, ways: Dictionary, touch: String, moves: Array, who: String = ENGINE) -> void:
	var tr: Array = train_of(ENGINE)
	for p: Array in _walk(_tip(tr, dir), dist):
		if int(p[1]) >= 0:
			_throw(int(p[0]), int(p[1]))
	var with: Array = tr.duplicate()
	_shift(tr, dist * dir)
	moves.append({"do": "go", "dir": dir, "points": ways, "who": who, "track": str(_veh[who]["track"]), "m": float(_veh[who]["m"]),
			"touch": touch, "metres": dist, "train": with})
	if touch != "":
		couple(str(tr[0] if dir > 0 else tr[tr.size() - 1]), touch)


# --- Driving to a place -----------------------------------------------------------------------------

## The shortest way there with the train as it is, turning back behind points where that helps.
func _drive(who: String, track: String, m: float, moves: Array) -> bool:
	if not train_of(ENGINE).has(who) or not tracks.has(track):
		return false
	var open: Array = [{"cost": 0.0, "state": to_state(), "moves": [], "there": false, "key": ""}]
	var seen: Dictionary = {}
	while not open.is_empty():
		var best: int = 0
		for i: int in open.size():
			if float(open[i]["cost"]) < float(open[best]["cost"]):
				best = i
		var node: Dictionary = open.pop_at(best)
		if bool(node["there"]):
			from_state(node["state"])
			moves.append_array(node["moves"])
			return true
		if seen.has(node["key"]):
			continue
		seen[node["key"]] = true
		for dir: int in [1, -1]:
			from_state(node["state"])
			var tr: Array = train_of(ENGINE)
			for run: Dictionary in _runs(_tip(tr, dir)):
				var ways: Dictionary = run["ways"]
				var free: float = float(_scan(_tip(tr, dir), float(run["gone"]) + 1.0, tr, ways)["gap"])
				var gap: float = _gap_to(who, dir, track, m, ways, 9000.0)
				if gap >= 0.0 and gap <= free + 0.05:
					_branch(open, node, dir, gap, ways, who, true, "")
				for x: Array in run["out"]:
					var far: float = float(x[2]) + _len_of(tr) + SPARE
					var key: String = "%d:%d:%d" % [x[0], x[1], dir]
					if far <= free and not seen.has(key):
						_branch(open, node, dir, far, ways, who, false, key)
	return false


func _branch(open: Array, node: Dictionary, dir: int, dist: float, ways: Dictionary, who: String, there: bool, key: String) -> void:
	from_state(node["state"])
	var named: Dictionary = {}
	for p: Array in _walk(_tip(train_of(ENGINE), dir), dist, ways):
		if int(p[1]) < 0:
			_throw(int(p[0]), int(ways[p[0]]))
			_name_way(int(p[0]), int(ways[p[0]]), named)
	var done: Array = (node["moves"] as Array).duplicate()
	_go(dir, dist, named, "", done, who)
	open.append({"cost": float(node["cost"]) + dist + 40.0, "state": to_state(), "moves": done, "there": there, "key": key})
	from_state(node["state"])


## Every way the rails lead from here: {"ways", "gone", "out": the points it comes out of}.
func _runs(c: Dictionary) -> Array:
	var out: Array = []
	var todo: Array = [{"c": c, "ways": {}, "gone": 0.0, "out": []}]
	while not todo.is_empty() and out.size() < 64:
		var run: Dictionary = todo.pop_back()
		var on: Dictionary = run["c"]
		var n: Array = _next(on)
		var i: int = n[1]
		run["gone"] = float(run["gone"]) + float(n[0])
		if i < 0 or float(run["gone"]) > 9000.0 or (run["ways"] as Dictionary).has(i):
			out.append(run)
		elif int(n[2]) >= 0:
			(run["out"] as Array).append([i, n[2], run["gone"]])
			_cross(on, n, {})
			todo.append(run)
		else:
			for w: int in _ways(_sw[i]):
				var fork: Dictionary = run.duplicate(true)
				fork["ways"][i] = w
				_cross(fork["c"], n, fork["ways"])
				todo.append(fork)
	return out
