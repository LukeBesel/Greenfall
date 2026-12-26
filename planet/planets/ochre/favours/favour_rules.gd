extends RefCounted
## Ochre's shift notes. A move is one press and one checkpoint. No inventory,
## time, world object or random draw belongs to the work on the stands.
const MUGS := 2
const BAGS := 3
const LENSES := 4
const SPARE := 5
const BUTTONS := 6
const ROPES := 7
const JOBS := [MUGS, BAGS, LENSES, SPARE, BUTTONS, ROPES]
const GLASS := [[1, 2], [1, 3], [2, 4], [3, 4]]  # notches, front lens first


static func start(site: int) -> Array:
	match site:
		MUGS: return [0, 2, 3, 4]  # rinses in the can, dirty mugs on each rack
		BAGS: return [6, 0, 5, 1]  # twelve in all, one may be in hand
		LENSES: return [0, 0, 0, 0, -1]  # taken from each rack, selected rack
		SPARE: return [0, 0, 0, 0, -1]  # turns on each nut, which is opposite
		BUTTONS: return [0, 0, 0]  # buttons made, mould (empty, sand, fired), shards
		ROPES: return [0]  # the rope starts on peg 1
	return []


static func stands(site: int) -> int:
	return 5 if site == ROPES else 4


static func held(p: Array) -> bool:
	return p[0] + p[1] + p[2] + p[3] == 11


static func lens(p: Array, k: int) -> int:
	return 0 if p[k] == 2 else GLASS[k][p[k]]


static func tied(p: Array, a: int, b: int) -> bool:
	for i: int in range(1, p.size()):
		if (p[i - 1] == a and p[i] == b) or (p[i - 1] == b and p[i] == a):
			return true
	return false


static func done(site: int, p: Array) -> bool:
	match site:
		MUGS: return p[1] + p[2] + p[3] == 0
		BAGS: return p == [3, 3, 3, 3]
		LENSES, SPARE: return p == [2, 2, 2, 2, -1]
		BUTTONS: return p[0] == 3
		ROPES: return p.size() == 11
	return false


## Convert JSON whole numbers before any array access. Ignore a damaged row
## without changing another yard's work or writing anything back on a visit.
static func read(site: int, saved: Variant) -> Array:
	var first := start(site)
	if first.is_empty() or not saved is Array:
		return first
	if site == ROPES:
		if saved.is_empty() or saved.size() > 11:
			return first
	elif saved.size() != first.size():
		return first
	var p: Array = []
	for n: Variant in saved:
		if not (n is int or n is float) or not is_finite(float(n)) or n < -1 or n > 6 or floorf(float(n)) != n:
			return first
		p.append(int(n))
	if site not in [SPARE, LENSES] and p.min() < 0:
		return first
	match site:
		MUGS:
			if p[0] <= 3 and p[1] <= 2 and p[2] <= 3 and p[3] <= 4 and p[0] <= p[1] + p[2] + p[3]:
				return p
		BAGS:
			if held(p) or p[0] + p[1] + p[2] + p[3] == 12:
				return p
		LENSES, SPARE:
			var work := p.slice(0, 4)
			var pick: int = p[4]
			if work.min() < 0 or work.max() > 2 or pick > 3:
				return first
			if site == LENSES:
				# Lenses leave in matched pairs. No other move removes one.
				var odd := 0
				for k: int in 4:
					for i: int in p[k]:
						odd ^= 1 << int(GLASS[k][i])
				if odd == 0 and (pick < 0 or p[pick] != 2):
					return p
			else:
				if pick >= 0:
					work[pick] += 1
				if work[0] == work[2] and work[1] == work[3] and work.max() <= 2 and work.max() - work.min() <= 1:
					if pick < 0 or work[pick] == work.max():
						return p
		BUTTONS:
			if p == [3, 0, 0]:
				return p
			if p[0] < 3 and p[1] <= 2 and p[2] <= p[0] + 1:
				if p[1] == 1 or (p[1] == 0 and p[2] == 0) or (p[1] == 2 and p[2] == p[0] + 1):
					return p
		ROPES:
			if p[0] != 0 or p.max() > 4:
				return first
			for j: int in range(1, p.size()):
				if p[j] == p[j - 1] or tied(p.slice(0, j), p[j - 1], p[j]):
					return first
			return p
	return first


## Always leave the input intact. A blocked move can show the note again.
static func move(site: int, before: Array, k: int) -> Array:
	var p := before.duplicate()
	if site not in JOBS or k < 0 or k >= stands(site) or done(site, p):
		return p
	match site:
		MUGS:
			if k == 0 and p[0] == 0:
				p[0] = 3
			elif k > 0 and p[0] > 0 and p[k] > 0:
				p[0] -= 1
				p[k] -= 1
		BAGS:
			if held(p):
				if p[k] < 6:
					p[k] += 1
			elif p[k] > 0:
				p[k] -= 1
		LENSES:
			var pick: int = p[4]
			if p[k] < 2:
				if pick < 0 or pick == k:
					p[4] = k if pick < 0 else -1
				elif lens(p, pick) == lens(p, k):
					p[pick] += 1
					p[k] += 1
					p[4] = -1
		SPARE:
			if p[k] == p.slice(0, 4).min() and (p[4] == -1 or p[4] == k):
				p[k] += 1
				p[4] = (k + 2) % 4 if p[4] < 0 else -1
		BUTTONS:
			if k == 0 and p[1] == 0:
				p[1] = 1
			elif k == 1 and p[1] == 1 and p[2] < p[0] + 1:
				p[2] += 1
			elif k == 2 and p[1] == 1 and p[2] == p[0] + 1:
				p[1] = 2
			elif k == 3 and p[1] == 2:
				p = [p[0] + 1, 0, 0]
		ROPES:
			var last: int = p.back()
			if last == k:
				if p.size() > 1:
					p.pop_back()
			elif not tied(p, last, k):
				p.append(k)
	return p
