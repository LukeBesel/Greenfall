extends RefCounted
## [F051] The only door between the world and anything Juno shows or answers. Every question
## (what is there, how many, which is nearest, which way is it, what clumps together) is asked
## through here, and every answer is built from things in signal alone.
##
## The rule that makes this checkable: an answer may depend on the mask, on the view and on the
## things inside the mask. It may not depend on anything outside it. Two worlds that differ only
## out of signal must get the same answer to every question, byte for byte
## (tools/fable/f051/leak_probe.gd runs exactly that comparison).
##
## A thing is a Dictionary with "id" (anything stable; never a list position) and "dir" (where it
## is). Other keys ride along untouched. "cell" is used as a lookup hint when present.
##
## Things that follow from the rule and are easy to get wrong:
## - No list positions in an answer: "third of nine" tells how many are hidden.
## - Totals count seen things only. There is no "and 4 more out of range".
## - A clump's middle is the middle of its seen members; a hidden member cannot pull it.
## - A pointer to something outside the view exists only for things in signal.
## - "Nearest" is the nearest seen thing; when none is seen the answer is empty, not a distance.

const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")

var mask: SignalMask


func _init(p_mask: SignalMask) -> void:
	mask = p_mask


func _sees(item: Dictionary) -> bool:
	var d: Variant = item.get("dir")
	if not (d is Vector3):
		return false
	return mask.sees_dir(d, int(item.get("cell", -1)))


## The things in signal, in the order given, as copies.
func seen(items: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for it: Variant in items:
		if it is Dictionary and _sees(it):
			out.append((it as Dictionary).duplicate(true))
	return out


func count(items: Array) -> int:
	var n: int = 0
	for it: Variant in items:
		if it is Dictionary and _sees(it):
			n += 1
	return n


## Whether one thing may be shown. The same answer for "not there" and "there but hidden".
func shows(item: Dictionary) -> bool:
	return _sees(item)


static func _before(a: Dictionary, b: Dictionary) -> bool:
	return str(a.get("id")) < str(b.get("id"))


## The nearest seen thing to a place, within `max_m` along the ground. {} when there is none.
## Equal distances go to the smaller id, so the pick never depends on list order.
func nearest(items: Array, from: Vector3, max_m: float = INF) -> Dictionary:
	if from.length_squared() < 1e-12:
		return {}
	var f: Vector3 = from.normalized()
	var best: Dictionary = {}
	var bd: float = INF
	for it: Dictionary in seen(items):
		var d: float = mask.grid.great_circle_m(f, (it["dir"] as Vector3).normalized())
		if d > max_m:
			continue
		if d < bd or (d == bd and _before(it, best)):
			bd = d
			best = it
	if best.is_empty():
		return {}
	return {"item": best, "dist_m": bd}


## Pointers to seen things that lie outside the view: which way and how far from the focus.
## Bearing is radians clockwise from north at the focus (the planet's +Y pole).
func offscreen(items: Array, focus: Vector3, view_m: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if focus.length_squared() < 1e-12:
		return out
	var f: Vector3 = focus.normalized()
	for it: Dictionary in seen(items):
		var p: Vector3 = (it["dir"] as Vector3).normalized()
		var d: float = mask.grid.great_circle_m(f, p)
		if d <= view_m:
			continue
		out.append({"id": it["id"], "dist_m": d, "bearing": bearing(f, p)})
	return out


static func bearing(from: Vector3, to: Vector3) -> float:
	var north: Vector3 = Vector3.UP - from * from.dot(Vector3.UP)
	if north.length_squared() < 1e-10:
		north = Vector3.FORWARD - from * from.dot(Vector3.FORWARD)
	north = north.normalized()
	var east: Vector3 = north.cross(from).normalized()
	var t: Vector3 = to - from * from.dot(to)
	if t.length_squared() < 1e-14:
		return 0.0
	return atan2(t.dot(east), t.dot(north))


## Seen things merged into display clumps: a thing joins the first clump whose seed is within
## `merge_m`, taken in id order. Each clump is {ids, n, dir}; dir is the mean of its members.
func clusters(items: Array, merge_m: float) -> Array[Dictionary]:
	var live: Array[Dictionary] = seen(items)
	live.sort_custom(_before)
	var out: Array[Dictionary] = []
	var seeds: Array[Vector3] = []
	var sums: Array[Vector3] = []
	for it: Dictionary in live:
		var p: Vector3 = (it["dir"] as Vector3).normalized()
		var at: int = -1
		for k: int in seeds.size():
			if mask.grid.great_circle_m(seeds[k], p) <= merge_m:
				at = k
				break
		if at < 0:
			seeds.append(p)
			sums.append(p)
			out.append({"ids": [it["id"]], "n": 1})
		else:
			sums[at] += p
			(out[at]["ids"] as Array).append(it["id"])
			out[at]["n"] = int(out[at]["n"]) + 1
	for k: int in out.size():
		out[k]["dir"] = sums[k].normalized()
	return out


## Seen things inside the view only (what a zoomed-in screen lists). Zooming out to the whole
## planet returns seen(items) and nothing else.
func in_view(items: Array, focus: Vector3, view_m: float) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if focus.length_squared() < 1e-12:
		return out
	var f: Vector3 = focus.normalized()
	for it: Dictionary in seen(items):
		if mask.grid.great_circle_m(f, (it["dir"] as Vector3).normalized()) <= view_m:
			out.append(it)
	return out


## Cells of a set (a painted zone, a survey block) that may be drawn or counted.
func seen_cells(cells: Variant) -> PackedInt32Array:
	var out := PackedInt32Array()
	for c: int in cells:
		if mask.sees_cell(c):
			out.append(c)
	return out
