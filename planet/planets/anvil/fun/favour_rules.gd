extends RefCounted
## Small jobs left by the crews once the home light is on. Each has three
## handles. The same few whole numbers drive the props, prompts and save.

const QUARRY := 4
const CUT := 6
const SMELT := 8
const STACK := 9
const RAIN := 11
const FLUES := 14
const SITES: Array[int] = [QUARRY, CUT, SMELT, STACK, RAIN, FLUES]


static func start(i: int) -> Array:
	match i:
		QUARRY: return [0]          # stones in the weighing pan
		CUT: return [3, 2, 1, 0]   # lengths of the three barges, moored
		SMELT: return [0]           # cut, tied, watered
		STACK: return [17]          # quarter hours since twelve
		RAIN: return [0, 0]         # litres in the five and the three
		FLUES: return [2, 2, 1]     # soot on either side, damper open
	return []


## A load brings back floats. Always work on a fresh array so a prompt or
## a look at a move never changes a save.
static func read(i: int, saved: Dictionary) -> Array:
	var p: Array = start(i)
	var old: Variant = saved.get("work")
	if old is Array and old.size() == p.size():
		for j: int in p.size():
			p[j] = int(old[j])
	return p


static func solved(i: int, p: Array) -> bool:
	match i:
		QUARRY: return p[0] == 9
		CUT: return p[3] == 1
		SMELT: return p[0] == 3
		STACK: return p[0] == 24
		RAIN: return p[0] == 4
		FLUES: return p == [0, 0, 1]
	return false


static func advance(i: int, work: Array, k: int) -> Array:
	var p: Array = work.duplicate()
	if solved(i, p) or k < 0 or k > 2:
		return p
	match i:
		QUARRY:
			var total: int = p[0] + [2, -1, 5][k]
			if total >= 0 and total <= 10:
				p[0] = total
		CUT:
			if k == 1:
				if p[0] < p[1] and p[1] < p[2]:
					p[3] = 1
			else:
				var swap: int = p[k]
				p[k] = p[1]
				p[1] = swap
		SMELT:
			if k == [0, 2, 1][p[0]]:
				p[0] += 1
		STACK:
			p[0] = posmod(p[0] + [-1, 4, 1][k], 48)
		RAIN:
			match k:
				0: p[0] = 5
				1:
					var poured: int = mini(p[0], 3 - p[1])
					p[0] -= poured
					p[1] += poured
				2: p[1] = 0
		FLUES:
			if k == 1:
				p[2] = 1 - p[2]
			else:
				var side: int = 0 if k == 0 else 1
				if p[side] > 0:
					p[side] -= 1
					# An open damper lets the draught carry the soot across.
					if p[2] == 1:
						p[1 - side] += 1
	return p
