extends RefCounted
## The rules of "The long night" (long_night.gd), without a picture: where the light goes on a board,
## what it wakes, and the next right move. Everything here is static and changes nothing but the `s` it
## is given, so tests and the test player use the same rules as the play.
##
## A board is an entry of long_night.json, in cells: x to the right, y towards the one who looks.
##   lamp   [x, y, dir]          the lantern
##   lenses {"at": [x, y], "dir"} on a turntable; "prism": true splits white light;
##          {"stand": i, "dir"}   one that is lifted from stand to stand
##   stands [[x, y]..]   walls [[x, y]..]   beds [[x, y, "white" | "green" | "violet"]..]
##   way    [{"melt": walls it melts, "set": [[lens, dir] | [lens, stand, dir]..]}..]  one way to do it
## A wall in the cell of a stand has frozen in what stands there. A plain ("white") bed takes any light.
## What changes: s = {"dirs": [dir..], "at": [stand of a loose lens, CARRIED, or 0..], "thaw": [walls]}.
## dir: 0 away from the one who looks (-y), then clockwise in eighths.

const DIRS: Array[Vector2i] = [Vector2i(0, -1), Vector2i(1, -1), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 1), Vector2i(-1, 1), Vector2i(-1, 0), Vector2i(-1, -1)]
const CARRIED: int = -1
const ICE_CELLS: float = 6.45  # no cell of a board lies further from the ice's middle


static func fresh(b: Dictionary) -> Dictionary:
	var s: Dictionary = {"dirs": [], "at": [], "thaw": []}
	put_back(b, s)
	return s


## The lenses go back to where they were. What has melted stays melted: more way for the light never
## makes a board harder.
static func put_back(b: Dictionary, s: Dictionary) -> void:
	s["dirs"] = (b["lenses"] as Array).map(func(l: Dictionary) -> int: return int(l["dir"]))
	s["at"] = (b["lenses"] as Array).map(func(l: Dictionary) -> int: return int(l.get("stand", 0)))


## A save gives whole numbers back as floats, and a list that holds 3.0 does not have(3).
static func whole(s: Dictionary) -> Dictionary:
	for k: String in ["dirs", "at", "thaw"]:
		s[k] = (s[k] as Array).map(func(v: Variant) -> int: return int(v))
	return s


static func moved(b: Dictionary, s: Dictionary) -> bool:
	var first: Dictionary = fresh(b)
	return first["dirs"] != s["dirs"] or first["at"] != s["at"]


static func cell(a: Array) -> Vector2i:
	return Vector2i(int(a[0]), int(a[1]))


static func loose(b: Dictionary, lens: int) -> bool:
	return (b["lenses"][lens] as Dictionary).has("stand")


static func carried(b: Dictionary, s: Dictionary) -> int:
	for i: int in (b["lenses"] as Array).size():
		if loose(b, i) and s["at"][i] == CARRIED:
			return i
	return -1


static func lens_on(b: Dictionary, s: Dictionary, stand: int) -> int:
	for i: int in (b["lenses"] as Array).size():
		if loose(b, i) and s["at"][i] == stand:
			return i
	return -1


## Whether a wall that still stands has frozen in this stand.
static func frozen(b: Dictionary, s: Dictionary, stand: int) -> bool:
	for w: int in (b["walls"] as Array).size():
		if cell(b["walls"][w]) == cell(b["stands"][stand]) and not (s["thaw"] as Array).has(w):
			return true
	return false


static func inside(b: Dictionary, c: Vector2i) -> bool:
	var r: Array = b["rect"]
	return c.x >= r[0] and c.y >= r[1] and c.x <= r[2] and c.y <= r[3] and Vector2(c).length() <= ICE_CELLS


## The light on the board as `s` stands: {"beams": [{"from", "to": Vector2i, "dir", "kind", "end":
## "lens" | "wall" | "lamp" | "out"}..] in the order the light runs, "lit": [beds], "walls": [walls it
## falls on], "lens": {lens: kind of light in it}}. thaw: the walls that are gone.
static func trace(b: Dictionary, s: Dictionary, thaw: Array = s["thaw"]) -> Dictionary:
	var things: Dictionary = {}  # cell -> [what, index]
	for i: int in (b["beds"] as Array).size():
		things[cell(b["beds"][i])] = ["bed", i]
	for i: int in (b["lenses"] as Array).size():
		if not loose(b, i):
			things[cell(b["lenses"][i]["at"])] = ["lens", i]
		elif s["at"][i] != CARRIED:
			things[cell(b["stands"][s["at"][i]])] = ["lens", i]
	for i: int in (b["walls"] as Array).size():
		if not thaw.has(i):
			things[cell(b["walls"][i])] = ["wall", i]
	var lamp: Vector2i = cell(b["lamp"])
	things[lamp] = ["lamp", 0]
	var out: Dictionary = {"beams": [], "lit": [], "walls": [], "lens": {}}
	var todo: Array = [[lamp, int(b["lamp"][2]), "white"]]
	var seen: Dictionary = {}
	while not todo.is_empty():
		var ray: Array = todo.pop_front()
		if seen.has(ray):
			continue
		seen[ray] = true
		var at: Vector2i = ray[0]
		var kind: String = ray[2]
		var end: String = ""
		while end == "":
			at += DIRS[ray[1]]
			if not inside(b, at):
				end = "out"
				break
			var hit: Array = things.get(at, ["", 0])
			match hit[0]:
				"bed":
					var want: String = b["beds"][hit[1]][2]
					if (want == "white" or want == kind) and not (out["lit"] as Array).has(hit[1]):
						(out["lit"] as Array).append(hit[1])
				"wall":
					if not (out["walls"] as Array).has(hit[1]):
						(out["walls"] as Array).append(hit[1])
					end = "wall"
				"lamp":
					end = "lamp"
				"lens":
					end = "lens"
					out["lens"][hit[1]] = kind
					var dir: int = s["dirs"][hit[1]]
					if not (b["lenses"][hit[1]] as Dictionary).get("prism", false):
						todo.append([at, dir, kind])
					else:
						if kind != "violet":  # light that is green already only has the green way out
							todo.append([at, posmod(dir - 1, 8), "green"])
						if kind != "green":
							todo.append([at, posmod(dir + 1, 8), "violet"])
		(out["beams"] as Array).append({"from": ray[0], "to": at, "dir": ray[1], "kind": kind, "end": end})
	return out


## Lets the light melt what it falls on, and what lies behind that. Returns the walls that went.
static func melt(b: Dictionary, s: Dictionary) -> Array:
	var gone: Array = []
	while true:
		var more: Array = trace(b, s)["walls"]
		if more.is_empty():
			return gone
		(s["thaw"] as Array).append_array(more)
		gone.append_array(more)
	return gone


static func solved(b: Dictionary, s: Dictionary) -> bool:
	return (trace(b, s)["lit"] as Array).size() == (b["beds"] as Array).size()


## The part of the stored way the board is at: the first whose ice still stands, else the last.
static func _stage(b: Dictionary, s: Dictionary) -> int:
	var way: Array = b["way"]
	for k: int in way.size():
		for w: Variant in way[k].get("melt", []):
			if not (s["thaw"] as Array).has(int(w)):
				return k
	return way.size() - 1


## How far a board is along its stored way; it grows when a lens comes right.
static func right_things(b: Dictionary, s: Dictionary) -> int:
	var k: int = _stage(b, s)
	var n: int = k * 100
	for q: Array in b["way"][k]["set"]:
		var i: int = int(q[0])
		if s["dirs"][i] == int(q[-1]) and (q.size() == 2 or s["at"][i] == int(q[1])):
			n += 1
	return n


## The next right move on the stored way, from wherever the lenses stand:
## {"do": "turn" | "lift" | "set", "lens", "stand", "dir"}; {} when nothing is left to do.
static func next_move(b: Dictionary, s: Dictionary) -> Dictionary:
	var set_: Array = b["way"][_stage(b, s)]["set"]
	var held: int = carried(b, s)
	if held >= 0:
		for q: Array in set_:
			if int(q[0]) == held:
				return {"do": "set", "lens": held, "stand": int(q[1]), "dir": int(q[2])}
		var home: Dictionary = b["lenses"][held]
		return {"do": "set", "lens": held, "stand": int(home["stand"]), "dir": int(home["dir"])}
	for q: Array in set_:
		var i: int = int(q[0])
		if q.size() == 3 and (s["at"][i] != int(q[1]) or s["dirs"][i] != int(q[2])):
			return {"do": "lift", "lens": i, "stand": s["at"][i], "dir": int(q[2])}
		if q.size() == 2 and s["dirs"][i] != int(q[1]):
			return {"do": "turn", "lens": i, "stand": -1, "dir": int(q[1])}
	return {}


## The nearest of the eight ways to a direction on the ice (x, z).
static func dir_of(v: Vector2) -> int:
	return posmod(roundi(atan2(v.x, -v.y) / (PI / 4.0)), 8)


## Where a beam that leaves the board ends, in cells: at a snow wall, the glasshouse or in the dark behind
## the ice. stops: [[x, y, x, y]..], straight lines.
static func runs_out(from: Vector2i, dir: int, stops: Array, far: float) -> Vector2:
	var at := Vector2(from)
	while at.length() < far:
		for l: Array in stops:
			if Geometry2D.get_closest_point_to_segment(at, Vector2(l[0], l[1]), Vector2(l[2], l[3])).distance_to(at) < 0.3:
				return at
		at += Vector2(DIRS[dir])
	return at
