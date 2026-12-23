extends RefCounted
## The rules of The last tracks (tracks.gd): who walked where, how each step lies, and what can be read
## from it. Everything comes from tracks.json, in metres on a field: x to the right, z towards the side
## one comes in from. Pure functions, no nodes.
##
## A print is [Vector3(x, z, angle), left foot, sole, depth 0..1, size]; at angle a the toes point to
## (sin a, cos a). A walker has a sole, a size, a stride and a depth; with a load the stride is shorter
## and the print is pressed harder, so today it stands higher; Inger also drags her left toe then.

const PATH: String = "res://planet/planets/rime/tales/tracks.json"
const FINE_M: float = 0.1
const AT_FLAG_M: float = 3.0    # a line that ends this near a flag leaves the field there
const HER: String = "inger"

static var _data: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _data


static func fields() -> Array:
	return data()["fields"]


static func v2(a: Array) -> Vector2:
	return Vector2(float(a[0]), float(a[1]))


## The points of a path, a soft curve through all of them, one every FINE_M.
static func curve(path: Array) -> PackedVector2Array:
	var p: Array = path.map(v2)
	var raw := PackedVector2Array()
	for i: int in p.size() - 1:
		var a: Vector2 = p[i]
		var b: Vector2 = p[i + 1]
		var before: Vector2 = p[i - 1] if i > 0 else a * 2.0 - b
		var after: Vector2 = p[i + 2] if i + 2 < p.size() else b * 2.0 - a
		var n: int = maxi(2, int(a.distance_to(b) / 0.05))
		for k: int in n:
			raw.append(a.cubic_interpolate(b, before, after, float(k) / n))
	raw.append(p[-1])
	var out := PackedVector2Array([raw[0]])
	var left: float = FINE_M
	for i: int in raw.size() - 1:
		var from: Vector2 = raw[i]
		var m: float = from.distance_to(raw[i + 1])
		while m >= left:
			from = from.move_toward(raw[i + 1], left)
			m -= left
			left = FINE_M
			out.append(from)
		left -= m
	return out


static func _at(line: PackedVector2Array, s: float) -> Vector2:
	var k: float = clampf(s / FINE_M, 0.0, line.size() - 1.001)
	return line[int(k)].lerp(line[int(k) + 1], k - int(k))


static func _way(line: PackedVector2Array, s: float) -> Vector2:
	return (_at(line, s + 0.3) - _at(line, s - 0.3)).normalized()


## Where line b crosses line a: [metres along a, metres along b] each.
static func crossings(a: PackedVector2Array, b: PackedVector2Array) -> Array:
	var out: Array = []
	for i: int in range(0, a.size() - 5, 5):
		for k: int in range(0, b.size() - 5, 5):
			if a[i].distance_squared_to(b[k]) < 1.0:
				var x: Variant = Geometry2D.segment_intersects_segment(a[i], a[i + 5], b[k], b[k + 5])
				if x is Vector2:
					out.append([i * FINE_M + a[i].distance_to(x), k * FINE_M + b[k].distance_to(x)])
	return out


## Where the feet come down along a line, metres from its start. On each of `ties` one does exactly:
## between two of them the stride gives a little.
static func footfalls(length: float, stride: float, ties: Array) -> PackedFloat32Array:
	var at := PackedFloat32Array()
	var marks: Array = ties.duplicate()
	marks.sort()
	if marks.is_empty():
		marks = [stride * 0.4]
	var s: float = marks[0]
	while s > stride:
		s -= stride
	while s < float(marks[0]) - 0.01:
		at.append(s)
		s += stride
	for i: int in marks.size():
		at.append(marks[i])
		if i + 1 < marks.size():
			var n: int = maxi(1, roundi((float(marks[i + 1]) - float(marks[i])) / stride))
			for k: int in range(1, n):
				at.append(lerpf(marks[i], marks[i + 1], float(k) / n))
	s = float(marks[-1]) + stride
	while s < length:
		at.append(s)
		s += stride
	return at


## All lines of a field: [{"who", "sole", "size", "stride", "depth", "curve", "prints", "ties": {print: how
## many prints lie under it, or -1 where another lies on it}}] in the order of its "lines".
static func lines(field: Dictionary) -> Array:
	var out: Array = []
	for l: Dictionary in field["lines"]:
		out.append({"who": l["who"], "load": bool(l.get("load", false)), "curve": curve(l["path"]), "ties": {}, "marks": []})
	for i: int in out.size():
		for under: Variant in (field["lines"][i] as Dictionary).get("over", []):
			for x: Array in crossings(out[int(under)]["curve"], out[i]["curve"]):
				(out[int(under)]["marks"] as Array).append([x[0], -1])
				(out[i]["marks"] as Array).append([x[1], 1])
	for i: int in out.size():
		_walk(out[i], field["lines"][i])
	return out


static func _walk(l: Dictionary, def: Dictionary) -> void:
	var who: Dictionary = data()["walkers"][l["who"]]
	var line: PackedVector2Array = l["curve"]
	l["sole"] = who["sole"]
	l["size"] = float(who["size"])
	l["stride"] = float(def.get("one", who["load_stride"] if l["load"] else who["stride"]))
	l["depth"] = float(who["load_depth"] if l["load"] else who["depth"])
	var ties: Array = (l["marks"] as Array).map(func(m: Array) -> float: return m[0])
	var gauge: float = float(who["gauge"])
	var prints: Array = []
	var left: bool = bool(def.get("left", true))
	for s: float in footfalls((line.size() - 1) * FINE_M, l["stride"], ties):
		var way: Vector2 = _way(line, s)
		var side: float = gauge * 0.5
		for m: Array in l["marks"]:
			if absf(float(m[0]) - s) < 0.01:
				side = 0.0  # square on the other one
				l["ties"][prints.size()] = m[1]
		if def.has("one"):  # pushing with one foot, beside the runner
			side = 0.95
			left = true
		var q: Vector2 = _at(line, s) + Vector2(way.y, -way.x) * side * (1.0 if left else -1.0)
		var turn: float = 0.12 * (1.0 if left else -1.0)  # toes a little out
		# With a load she drags her left toe: the ridge behind that foot tells which way she went.
		var drags: bool = left and l["load"] and bool(who.get("drags", false)) and not def.has("one")
		prints.append([Vector3(q.x, q.y, atan2(way.x, way.y) + turn), left, l["sole"] + ("_drag" if drags else ""), l["depth"], l["size"]])
		left = not left
	for p: Array in def.get("stands", []):  # both feet side by side, looking somewhere: [x, z, angle in degrees]
		var a: float = deg_to_rad(float(p[2]))
		for f: float in [1.0, -1.0]:
			var q: Vector2 = v2(p) + Vector2(cos(a), -sin(a)) * f * gauge * 0.6
			prints.append([Vector3(q.x, q.y, a), f > 0.0, l["sole"], l["depth"], l["size"]])
	l["prints"] = prints


## Her way through a field from where she comes in to where she leaves it, print by print:
## [Vector2 place, line, print]. What the hint and the test player go by.
static func her_way(field: Dictionary, all: Array) -> Array:
	var out: Array = []
	for part: Variant in field["way"]:
		if part is Array:  # no print of hers there: the sledge carries her
			for q: Vector2 in curve(part):
				if out.is_empty() or q.distance_to(out[-1][0]) > 1.4:
					out.append([q, -1, -1])
			continue
		var prints: Array = all[int(part)]["prints"]
		var stands: int = (field["lines"][int(part)].get("stands", []) as Array).size() * 2
		for k: int in prints.size() - stands:
			var at: Vector3 = prints[k][0]
			out.append([Vector2(at.x, at.y), int(part), k])
	return out


# --- What can be read ---------------------------------------------------------------------------------

## What stands in the snow at each flag, measured from the prints themselves: [[{"line", "sole", "size",
## "stride", "depth", "out": the toes point out of the field}]], one list a flag.
static func signs(field: Dictionary, all: Array) -> Array:
	var out: Array = []
	for f: Dictionary in field["flags"]:
		var at: Vector2 = v2(f["at"])
		var here: Array = []
		for i: int in all.size():
			var prints: Array = all[i]["prints"]
			var n: int = prints.size() - (field["lines"][i].get("stands", []) as Array).size() * 2
			for end: int in [0, n - 1]:
				var p: Vector3 = prints[end][0]
				if Vector2(p.x, p.y).distance_to(at) > AT_FLAG_M:
					continue
				var step: float = 0.0
				for k: int in range(1, 6):
					var a: Vector3 = prints[k if end == 0 else n - k][0]
					var b: Vector3 = prints[k - 1 if end == 0 else n - k - 1][0]
					step += Vector2(a.x - b.x, a.y - b.y).length() / 5.0
				here.append({"line": i, "sole": str(prints[end][2]).trim_suffix("_drag"), "size": prints[end][4], "stride": step, "depth": prints[end][3],
					"out": Vector2(sin(p.z), cos(p.z)).dot(at.normalized()) > 0.0})
		out.append(here)
	return out


## The flags she may have left by last, by the signs alone. `blind`: signs to pass over ("sole", "stride",
## "load", "toes", "newer"), for the test that each field really asks its question.
static func read(field: Dictionary, blind: Array = []) -> Array[int]:
	var all: Array = lines(field)
	var her: Dictionary = data()["walkers"][HER]
	var load_: bool = bool(field.get("load", false))
	var left: Array = []  # [flag, line]
	var at: Array = signs(field, all)
	for f: int in at.size():
		for s: Dictionary in at[f]:
			if not "sole" in blind and s["sole"] != her["sole"]:
				continue
			if not "stride" in blind and (absf(float(s["size"]) / float(her["size"]) - 1.0) > 0.12
					or minf(absf(float(s["stride"]) / float(her["stride"]) - 1.0), absf(float(s["stride"]) / float(her["load_stride"]) - 1.0)) > 0.12):
				continue
			if not "load" in blind and load_ and float(s["depth"]) < float(her["load_depth"]) - 0.05:
				continue
			if not "toes" in blind and not bool(s["out"]):
				continue
			left.append([f, s["line"]])
	if not "newer" in blind:
		var old: Array = []
		for one: Array in left:
			old.append_array((field["lines"][one[1]] as Dictionary).get("over", []).map(func(v: Variant) -> int: return int(v)))
		left = left.filter(func(one: Array) -> bool: return not int(one[1]) in old)
	var out: Array[int] = []
	for one: Array in left:
		if not int(one[0]) in out:
			out.append(one[0])
	return out


static func right_flag(field: Dictionary) -> int:
	for i: int in (field["flags"] as Array).size():
		if bool(field["flags"][i].get("right", false)):
			return i
	return -1


# --- Loose snow ----------------------------------------------------------------------------------------

## The loose snow on a field, one cell a metre: "1" lies there. Rows of `side` cells, the far row first.
static func side(field: Dictionary) -> int:
	return int(ceilf(float(field["r"]))) * 2


static func cell_at(field: Dictionary, q: Vector2) -> int:
	var n: int = side(field)
	@warning_ignore("integer_division")
	var c := Vector2i(floori(q.x) + n / 2, floori(q.y) + n / 2)
	return c.y * n + c.x if c.x >= 0 and c.y >= 0 and c.x < n and c.y < n else -1


static func cell_mid(field: Dictionary, c: int) -> Vector2:
	var n: int = side(field)
	@warning_ignore("integer_division")
	return Vector2(c % n - n / 2 + 0.5, c / n - n / 2 + 0.5)


## Where the powder lies at the start.
static func powder(field: Dictionary) -> PackedByteArray:
	var n: int = side(field)
	var out := PackedByteArray()
	out.resize(n * n)
	for c: int in n * n:
		var q: Vector2 = cell_mid(field, c)
		for d: Array in field.get("powder", []):
			if q.distance_to(v2(d)) < float(d[2]) and q.length() < float(field["r"]) - 0.6:
				out[c] = 1
	return out


## Blown cells as text for the save, four cells a letter, and back.
static func pack(blown: PackedByteArray) -> String:
	var out: String = ""
	for i: int in range(0, blown.size(), 4):
		var v: int = 0
		for k: int in 4:
			v |= int(i + k < blown.size() and blown[i + k] != 0) << k
		out += "%x" % v
	return out


static func unpack(text: String, n: int) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(n)
	for i: int in mini(n, text.length() * 4):
		@warning_ignore("integer_division")
		out[i] = (text[i / 4].hex_to_int() >> (i % 4)) & 1
	return out
