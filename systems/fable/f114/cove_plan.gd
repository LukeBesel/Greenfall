extends RefCounted
## F114 · Share several Skimmers between waters that do not join.
##
## The game sends each boat to the nearest free dirty lake hex. With two ponds and a river in one
## yard, boats drift between them: one leaves a half-done pond for a nearer hex across a bank, and
## a small far pond waits until everything nearer is done.
##
## This plan keeps one cove per boat until that cove is clean. A free boat joins the cove where
## its share of the remaining work, less the time to get there, is largest; a cove nobody serves
## is taken first once it has waited longer than WAIT_S.
##
## Isolated: the game does not call this. The caller owns the state (one instance per crew).
## docs/fable/F114.md has the measured comparison and the integration point.

const WAIT_S: float = 240.0

var coves: Array = []          # [{cells: {cell: true}, id: int}] components of dirty water in reach
var cove_of: Dictionary = {}   # cell -> cove index
var assigned: Dictionary = {}  # boat name -> cove index
var waiting: Dictionary = {}   # cove index -> seconds with dirty water and no boat
var _stamp: int = -1


## Connected dirty-or-clean water inside `reach` cells, split where no water joins them.
func survey(crew: SphereCrew, reach: PackedInt32Array) -> void:
	coves.clear()
	cove_of.clear()
	var inside := {}
	for c: int in reach:
		if crew.cells.state[c] == 5:
			inside[c] = true
	for c: int in reach:
		if not inside.has(c) or cove_of.has(c):
			continue
		var idx := coves.size()
		var body := {c: true}
		var front := PackedInt32Array([c])
		cove_of[c] = idx
		while not front.is_empty():
			var nxt := PackedInt32Array()
			for f: int in front:
				for n: int in crew.grid.neighbors(f):
					if inside.has(n) and not cove_of.has(n):
						cove_of[n] = idx
						body[n] = true
						nxt.append(n)
			front = nxt
		coves.append({"cells": body, "id": idx})
	# Names of boats that no longer exist are dropped by the caller's next choose().
	for k: Variant in assigned.keys():
		if int(assigned[k]) >= coves.size():
			assigned.erase(k)


func units_left(crew: SphereCrew, idx: int) -> float:
	var sum := 0.0
	for c: int in coves[idx]["cells"]:
		if crew.water_dirty(c):
			sum += crew.junk_left(c) * crew.units_per(c)
	return sum


func crew_on(idx: int, but: String = "") -> int:
	var n := 0
	for k: Variant in assigned:
		if int(assigned[k]) == idx and str(k) != but:
			n += 1
	return n


## Call once a second: how long each dirty cove has had no boat.
func age(crew: SphereCrew, dt: float) -> void:
	for i: int in coves.size():
		if units_left(crew, i) > 0.0 and crew_on(i) == 0:
			waiting[i] = float(waiting.get(i, 0.0)) + dt
		else:
			waiting.erase(i)


## The cove this boat should work now (-1: no dirty water anywhere in reach). Keeps its cove
## while that cove has free work.
func choose(crew: SphereCrew, boat: String, at: int, rate: float, speed: float) -> int:
	var cur := int(assigned.get(boat, -1))
	if cur >= 0 and cur < coves.size() and units_left(crew, cur) > 0.0:
		# A cove that has waited too long takes one boat from a cove that keeps another.
		if crew_on(cur, boat) >= 1:
			for i: int in coves.size():
				if float(waiting.get(i, 0.0)) >= WAIT_S and crew_on(i) == 0 and units_left(crew, i) > 0.0:
					assigned[boat] = i
					waiting.erase(i)
					return i
		return cur
	assigned.erase(boat)
	var best := -1
	var top := -INF
	for i: int in coves.size():
		var left := units_left(crew, i)
		if left <= 0.0:
			continue
		var near := INF
		for c: int in coves[i]["cells"]:
			if crew.water_dirty(c):
				near = minf(near, crew.grid.distance_m(at, c))
		var share_s := left / float(crew_on(i, boat) + 1) / maxf(rate, 0.001)
		var score := share_s - near / maxf(speed, 0.1)
		if float(waiting.get(i, 0.0)) >= WAIT_S:
			score += 1.0e6 - near  # overdue: the nearest free boat goes
		if score > top:
			top = score
			best = i
	if best >= 0:
		assigned[boat] = best
	return best
