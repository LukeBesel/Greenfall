extends RefCounted
## The rules of the sliding blocks in "The midwinter hall" (hall.gd), on plain arrays: no nodes, no clock.
##
## A board is a text map (hall.json "rows"), the far row first:
##   . smooth ice   # iron stake   ~ rough snow   o melt hole   x a mark   L a long block's mark (two)
##   K the keystone's mark   b block   l long block (two, side by side or one behind the other)   k keystone
## parse() makes it {"w", "h", "floor": kind of each cell, "marks": [{"cell", "kind"}], "kinds", "start"}.
##
## `at` says where the pieces are and is all there is to remember: one whole number a piece, its cell
## (a long one: the first of its two), or -1 - cell once it lies in the melt hole there and fills it.
## Lumi walks on free cells and all round the board, so `from` below is a cell of the walk grid, which
## has one more row and column on every side (walk_cell).

enum { ICE, STAKE, ROUGH, HOLE }
enum { PLAIN, LONG_X, LONG_Z, KEY }
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const FLOOR: Dictionary = {"#": STAKE, "~": ROUGH, "o": HOLE}


static func parse(rows: Array) -> Dictionary:
	var w: int = str(rows[0]).length()
	var floor_ := PackedInt32Array()
	var kinds := PackedInt32Array()
	var marks: Array = []
	var start: Array = []
	var all: String = "".join(rows)
	var seen: Dictionary = {}
	for c: int in all.length():
		floor_.append(int(FLOOR.get(all[c], ICE)))
		if seen.has(c):
			continue
		var kind: int = {"b": PLAIN, "x": PLAIN, "k": KEY, "K": KEY}.get(all[c], -1)
		if all[c] in ["l", "L"]:
			var along: bool = c % w < w - 1 and all[c + 1] == all[c]
			kind = LONG_X if along else LONG_Z
			seen[c + (1 if along else w)] = true
		if kind < 0:
			continue
		if all[c] in ["x", "K", "L"]:
			marks.append({"cell": c, "kind": kind})
		else:
			kinds.append(kind)
			start.append(c)
	return {"w": w, "h": rows.size(), "floor": floor_, "marks": marks, "kinds": kinds, "start": start}


## The cells a piece lies on; none for one that fills a hole.
static func cells_of(b: Dictionary, i: int, cell: int) -> PackedInt32Array:
	if cell < 0:
		return []
	match int(b["kinds"][i]):
		LONG_X: return [cell, cell + 1]
		LONG_Z: return [cell, cell + int(b["w"])]
	return [cell]


## Which piece lies on each cell, -1 for none.
static func occupied(b: Dictionary, at: Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(int(b["w"]) * int(b["h"]))
	out.fill(-1)
	for i: int in at.size():
		for c: int in cells_of(b, i, at[i]):
			out[c] = i
	return out


static func hole_open(b: Dictionary, at: Array, cell: int) -> bool:
	return int(b["floor"][cell]) == HOLE and not at.has(-1 - cell)


## Where piece `i` comes to rest when it is pushed that way: `at[i]` itself when it can't move.
static func slide(b: Dictionary, at: Array, i: int, dir: int, taken := PackedInt32Array()) -> int:
	var cell: int = at[i]
	if cell < 0:
		return cell
	if taken.is_empty():
		taken = occupied(b, at)
	var w: int = b["w"]
	var h: int = b["h"]
	var floor_: PackedInt32Array = b["floor"]
	var dx: int = DIRS[dir].x
	var dy: int = DIRS[dir].y
	var other: int = [0, 1, w, 0][int(b["kinds"][i])]  # from its first cell to its second
	while true:
		for c: int in ([cell, cell + other] if other > 0 else [cell]):
			var x: int = c % w + dx
			@warning_ignore("integer_division")
			var y: int = c / w + dy
			if x < 0 or y < 0 or x >= w or y >= h:
				return cell
			var n: int = y * w + x
			if floor_[n] == STAKE or (taken[n] >= 0 and taken[n] != i):
				return cell
		cell += dy * w + dx
		if other == 0 and floor_[cell] == HOLE and not at.has(-1 - cell):
			return -1 - cell
		if floor_[cell] == ROUGH or (other > 0 and floor_[cell + other] == ROUGH):
			return cell
	return cell


## Whether this mark holds a block of its own kind.
static func filled(b: Dictionary, at: Array, mark: Dictionary) -> bool:
	for i: int in at.size():
		if at[i] == int(mark["cell"]) and int(b["kinds"][i]) == int(mark["kind"]):
			return true
	return false


static func solved(b: Dictionary, at: Array) -> bool:
	return (b["marks"] as Array).all(func(m: Dictionary) -> bool: return filled(b, at, m))


# --- Where Lumi can walk ----------------------------------------------------------------------------

static func walk_cell(b: Dictionary, x: int, y: int) -> int:
	return (clampi(y, -1, int(b["h"])) + 1) * (int(b["w"]) + 2) + clampi(x, -1, int(b["w"])) + 1


## Column and row on the board of a walk cell; -1 and w or h are the way round it.
static func walk_xy(b: Dictionary, wc: int) -> Vector2i:
	@warning_ignore("integer_division")
	return Vector2i(wc % (int(b["w"]) + 2) - 1, wc / (int(b["w"]) + 2) - 1)


## Every walk cell he can reach from one, each with the cell he comes from. He does not fit between two
## blocks, nor past a corner between them, and goes round stakes and open holes.
static func reach(b: Dictionary, at: Array, from: int, taken := PackedInt32Array()) -> Dictionary:
	if taken.is_empty():
		taken = occupied(b, at)
	var w: int = b["w"]
	var h: int = b["h"]
	var floor_: PackedInt32Array = b["floor"]
	var ww: int = w + 2
	var out: Dictionary = {from: -1}
	var todo: Array[int] = [from]
	while not todo.is_empty():
		var c: int = todo.pop_front()
		var x: int = c % ww
		@warning_ignore("integer_division")
		var y: int = c / ww
		for d: Vector2i in DIRS:
			var nx: int = x + d.x
			var ny: int = y + d.y
			if nx < 0 or ny < 0 or nx >= ww or ny >= h + 2:
				continue
			var n: int = ny * ww + nx
			if out.has(n):
				continue
			if nx > 0 and ny > 0 and nx <= w and ny <= h:
				var q: int = (ny - 1) * w + nx - 1
				if taken[q] >= 0 or floor_[q] == STAKE or (floor_[q] == HOLE and not at.has(-1 - q)):
					continue
			out[n] = c
			todo.append(n)
	return out


## The walk cells to push piece `i` that way from (a long one has two when pushed on its side).
static func stands(b: Dictionary, at: Array, i: int, dir: int) -> PackedInt32Array:
	var own: PackedInt32Array = cells_of(b, i, at[i])
	var w: int = b["w"]
	var out := PackedInt32Array()
	for c: int in own:
		@warning_ignore("integer_division")
		var p := Vector2i(c % w, c / w) - DIRS[dir]
		if not own.has(p.y * w + p.x) or p.x < 0 or p.x >= w:
			out.append(walk_cell(b, p.x, p.y))
	return out


# --- The shortest way -------------------------------------------------------------------------------

## The fewest pushes that solve the board from here with Lumi on walk cell `from`: [[piece, dir]..], or
## null when there is no way. A big board takes seconds: hall.gd asks on a thread, and `box["stop"]`
## ends it early.
static func solve(b: Dictionary, at: Array, from: int, box: Dictionary = {}) -> Variant:
	var states: PackedInt64Array = [_pack(at)]
	var stood: PackedInt32Array = [from]
	var parent: PackedInt32Array = [-1]
	var moves: PackedInt32Array = [0]
	var met: Dictionary = {}   # position and where he stands: not put in line twice
	var seen: Dictionary = {}  # position and where he can walk: not looked at twice
	var k: int = 0
	while k < states.size():
		if box.has("stop"):
			return null
		var s: Array = _unpack(states[k], at.size())
		if solved(b, s):
			var way: Array = []
			while parent[k] >= 0:
				@warning_ignore("integer_division")
				way.push_front([moves[k] / 4, moves[k] % 4])
				k = parent[k]
			return way
		var taken: PackedInt32Array = occupied(b, s)
		var near: Dictionary = reach(b, s, stood[k], taken)
		var key: int = _key(b, s, 0 if near.has(0) else int(near.keys().min()))
		if not seen.has(key):
			seen[key] = true
			for i: int in s.size():
				for dir: int in 4:
					var to: int = slide(b, s, i, dir, taken)
					if to == s[i]:
						continue
					for st: int in stands(b, s, i, dir):
						if near.has(st):
							var was: int = s[i]
							s[i] = to
							var line: int = _key(b, s, st)
							if not met.has(line):
								met[line] = true
								states.append(_pack(s))
								stood.append(st)
								parent.append(k)
								moves.append(i * 4 + dir)
							s[i] = was
							break
		k += 1
	return null


static func _pack(at: Array) -> int:
	var out: int = 0
	for i: int in range(at.size() - 1, -1, -1):
		out = out * 128 + (at[i] if at[i] >= 0 else 63 - at[i])
	return out


static func _unpack(v: int, n: int) -> Array:
	var out: Array = []
	for i: int in n:
		var c: int = v % 128
		out.append(c if c < 64 else 63 - c)
		@warning_ignore("integer_division")
		v = v / 128
	return out


## One number for "the same position": plain blocks are all alike. lumi: his walk cell, or what stands
## for all the cells he can reach.
static func _key(b: Dictionary, at: Array, lumi: int) -> int:
	var plain: Array = []
	var key: int = 0
	for i: int in at.size():
		var v: int = at[i] if at[i] >= 0 else 63 - at[i]
		if int(b["kinds"][i]) == PLAIN:
			plain.append(v)
		else:
			key = key * 128 + v
	plain.sort()
	for v: int in plain:
		key = key * 128 + v
	return key * 128 + lumi
