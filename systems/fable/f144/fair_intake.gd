extends "res://systems/fable/f141/intake_queue.gd"
## F144 prototype. Who goes first at the incinerator when a convoy of Haul Bugs and Lumi arrive
## together (on the F141 queue).
##
## `discipline`:
##   "fifo"          one line, in order of acceptance. A convoy that fills the queue makes
##                   Lumi stand behind all of it.
##   "manual_first"  Lumi's bales are admitted and burned before any robot's. Lumi never waits
##                   more than the bale in the chamber, but while he keeps throwing no robot
##                   bale burns at all: the oldest Haul Bug starves.
##   "reserved"      `reserve` places are kept for throws and `auto_reserve` for robots, and a
##                   throw may jump the line, but after `max_run` throws in a row one robot
##                   bale burns if any waits. Lumi's wait does not depend on the convoy and a
##                   robot bale is passed by at most `max_run` throws per turn, however long
##                   Lumi keeps throwing.

## Places kept for throws: robots may hold at most `capacity - reserve`.
var reserve: int = 1
## Places kept for robots: throws may hold at most `capacity - auto_reserve`. With 0 here a
## player who keeps throwing takes every place that frees (he stands at the mouth) and the
## convoy starves OUTSIDE the queue, whatever the burn order is (tests/test_fable_144.gd).
var auto_reserve: int = 2
var max_run: int = 2
var _run: int = 0


func has_room_for(source: String) -> bool:
	if not powered or occupancy() >= capacity:
		return false
	if discipline != "reserved":
		return true
	if source == MANUAL:
		return _inside(MANUAL) < capacity - auto_reserve
	return _inside(AUTO) < capacity - reserve


func _inside(source: String) -> int:
	var n: int = 1 if not burning.is_empty() and burning["source"] == source else 0
	for e: Dictionary in waiting:
		n += 1 if e["source"] == source else 0
	return n


func offer(bale: Dictionary, factor: float = 1.0) -> bool:
	var source: String = str(bale.get("source", MANUAL))
	if has_room_for(source) or occupancy() >= capacity or not powered:
		return super.offer(bale, factor)
	# Room in the queue, but only in places kept for the other kind: refuse (the F141 books
	# count it as any other refusal; the bale stays with its owner).
	var was: int = capacity
	capacity = occupancy()
	var ok: bool = super.offer(bale, factor)
	capacity = was
	return ok


func _first(source: String) -> int:
	for i: int in waiting.size():
		if waiting[i]["source"] == source:
			return i
	return -1


func _next_index() -> int:
	var m: int = _first(MANUAL)
	var a: int = _first(AUTO)
	var pick: int = 0
	match discipline:
		"manual_first":
			pick = m if m >= 0 else 0
		"reserved":
			if m >= 0 and (a < 0 or _run < max_run):
				pick = m
			elif a >= 0:
				pick = a
	_run = _run + 1 if waiting[pick]["source"] == MANUAL else 0
	return pick


func to_dict() -> Dictionary:
	var d: Dictionary = super.to_dict()
	d.merge({"reserve": reserve, "auto_reserve": auto_reserve, "max_run": max_run, "run": _run})
	return d


func from_dict(d: Dictionary) -> void:
	super.from_dict(d)
	reserve = int(d.get("reserve", 1))
	auto_reserve = int(d.get("auto_reserve", 2))
	max_run = int(d.get("max_run", 2))
	_run = int(d.get("run", 0))
