extends RefCounted
## [F060] One state machine for what Juno knows: the earned signal level, whether Lumi is linked
## or travelling, the bases that relay (F056), the ground ever seen, and the work orders given.
## Domain code only: no drawing, no input, no save keys. Not wired into the game yet
## (docs/fable/F060.md "Integration").
##
## Two kinds of state are kept strictly apart:
## - earned, which only ever grows: the signal level, the hexes ever seen with what was last seen
##   on them, every accepted order and the furthest stage it was seen to reach;
## - live, which comes and goes: where Lumi is, whether he is linked, a test radius, the mask.
## Shrinking the live side (a smaller test radius, Lumi leaving, a base going dark) can never
## remove or roll back anything earned.
##
## The world is only ever read through two callables, and only for hexes in the live mask at that
## moment: work.call(cell) -> bool (is there work on it) and stage.call(order_id) -> String (how
## far an order has got). A hex never seen has no entry anywhere, so nothing can show it.
##
## Events (apply): {"type": "earn", "level": n} | {"type": "test_radius", "m": metres or -1}
## | {"type": "depart"} | {"type": "arrive", "dir": Vector3} | {"type": "move", "dir": Vector3}
## | {"type": "bases", "bases": Array} | {"type": "orders", "orders": [{"id", "cell"}...]}
## | {"type": "tick"}.

const SignalMask := preload("res://systems/fable/f051/signal_mask.gd")
const SignalNetwork := preload("res://systems/fable/f056/signal_network.gd")

const LINKED := "linked"          # Lumi is on the planet and carries the signal
const TRAVELLING := "travelling"  # in flight or on another planet: only the bases relay

const STAGES: Array[String] = ["queued", "working", "done"]

var net: SignalNetwork
var conn: String = LINKED
var lumi_dir: Vector3 = Vector3.ZERO
var earned_level: int = 0
## -1: off. Otherwise no source reaches further than this (tests and tuning only).
var test_radius_m: float = -1.0
var bases: Array = []
## Hexes ever in signal -> whether work was there when last seen.
var remembered: Dictionary = {}
## Order id -> {"cell": int, "stage": String (last seen), "contact": bool}.
var orders: Dictionary = {}

var _mask: SignalMask
var _stale: bool = true


func _init(p_net: SignalNetwork) -> void:
	net = p_net


## The mask now. Sources: Lumi while linked, and the live bases, each cut to the test radius.
func live_mask() -> SignalMask:
	if _stale or _mask == null:
		_stale = false
		var cap: float = test_radius_m if test_radius_m >= 0.0 else INF
		var lumi: Vector3 = lumi_dir if conn == LINKED else Vector3.ZERO
		_mask = SignalMask.new(net.grid, net.lumi_m)
		if lumi.length_squared() > 1e-12:
			_mask.add_source(lumi, minf(net.lumi_reach_m(earned_level), cap))
		for i: int in net.solve(bases, lumi, earned_level)["live"]:
			var b: Dictionary = bases[i]
			_mask.add_source(b["dir"], minf(net.relay_reach_m(int(b.get("level", 1))), cap), int(b.get("cell", -1)))
	return _mask


static func _rank(stage_name: String) -> int:
	return STAGES.find(stage_name)


## Reads the world inside the live mask and nowhere else.
func _look(work: Callable, stage: Callable) -> void:
	var m: SignalMask = live_mask()
	for c: int in m.cells():
		remembered[c] = bool(work.call(c))
	var ids: Array = orders.keys()
	ids.sort()
	for id: Variant in ids:
		var o: Dictionary = orders[id]
		o["contact"] = m.sees_cell(int(o["cell"]))
		if o["contact"]:
			var now: int = _rank(str(stage.call(id)))
			if now > _rank(str(o["stage"])):  # an order is never seen to go backwards
				o["stage"] = STAGES[now]


## Applies one event. Returns {"ok": bool, "reason": String, "accepted": [ids], "rejected": {id: reason}}.
func apply(event: Dictionary, work: Callable, stage: Callable) -> Dictionary:
	var out := {"ok": true, "reason": "", "accepted": [], "rejected": {}}
	match str(event.get("type", "")):
		"earn":
			var level: int = clampi(int(event.get("level", 0)), 0, net.lumi_m.size() - 1)
			if level <= earned_level:
				out["ok"] = false
				out["reason"] = "not_higher"  # a level is earned once and never handed back
			else:
				earned_level = level
				_stale = true
		"test_radius":
			var m: float = float(event.get("m", -1.0))
			test_radius_m = m if is_finite(m) and m >= 0.0 else -1.0
			_stale = true
		"depart":
			if conn == TRAVELLING:
				out["ok"] = false
				out["reason"] = "already_travelling"
			else:
				conn = TRAVELLING
				_stale = true
		"arrive", "move":
			var d: Variant = event.get("dir")
			if not (d is Vector3) or (d as Vector3).length_squared() < 1e-12 or not (d as Vector3).is_finite():
				out["ok"] = false
				out["reason"] = "no_place"
			elif str(event["type"]) == "move" and conn != LINKED:
				out["ok"] = false
				out["reason"] = "travelling"  # only an arrival ends a trip
			else:
				lumi_dir = (d as Vector3).normalized()
				conn = LINKED
				_stale = true
		"bases":
			var list: Variant = event.get("bases")
			if list is Array:
				bases = (list as Array).duplicate(true)
				_stale = true
			else:
				out["ok"] = false
				out["reason"] = "no_bases"
		"orders":
			_look(work, stage)  # judge the batch on what is seen now
			_orders(event.get("orders", []), out)
		"tick":
			pass
		_:
			out["ok"] = false
			out["reason"] = "unknown_event"
	_look(work, stage)
	return out


## A batch given in one go. Judged in id order, so the outcome never depends on list order:
## of two orders for the same hex the smaller id wins and the other is told "taken".
func _orders(batch: Variant, out: Dictionary) -> void:
	if not (batch is Array):
		return
	var list: Array = []
	for o: Variant in batch:
		if o is Dictionary and (o as Dictionary).has("id") and (o as Dictionary).has("cell"):
			list.append(o)
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["id"]) < str(b["id"]))
	var taken: Dictionary = {}
	for id: Variant in orders:
		if str(orders[id]["stage"]) != "done":
			taken[int(orders[id]["cell"])] = true
	var m: SignalMask = live_mask()
	for o: Dictionary in list:
		var id: Variant = o["id"]
		var c: int = int(o["cell"])
		if orders.has(id) or (out["accepted"] as Array).has(id) or (out["rejected"] as Dictionary).has(id):
			out["rejected"][id] = "duplicate_id"
		elif not m.sees_cell(c):
			out["rejected"][id] = "no_signal"  # the same answer whether or not work is hidden there
		elif not bool(remembered.get(c, false)):
			out["rejected"][id] = "no_work"
		elif taken.has(c):
			out["rejected"][id] = "taken"
		else:
			taken[c] = true
			orders[id] = {"cell": c, "stage": "queued", "contact": true}
			(out["accepted"] as Array).append(id)


## Everything a screen may show, and nothing else: live hexes with what is on them now, hexes
## seen before with what was last seen (marked not live), and the orders.
func report() -> Dictionary:
	var m: SignalMask = live_mask()
	var cells: Dictionary = {}
	var keys: Array = remembered.keys()
	keys.sort()
	for c: Variant in keys:
		cells[c] = {"work": remembered[c], "live": m.sees_cell(int(c))}
	var list: Dictionary = {}
	var ids: Array = orders.keys()
	ids.sort()
	for id: Variant in ids:
		list[id] = (orders[id] as Dictionary).duplicate()
	return {"conn": conn, "level": earned_level, "test_radius_m": test_radius_m, "cells": cells, "orders": list}


## Plain data for a save, and back. Live state is rebuilt from it; nothing earned is derived.
func to_dict() -> Dictionary:
	return {"conn": conn, "lumi": [lumi_dir.x, lumi_dir.y, lumi_dir.z], "level": earned_level, "test_radius_m": test_radius_m,
		"bases": bases.duplicate(true), "remembered": remembered.duplicate(), "orders": orders.duplicate(true)}


func from_dict(d: Dictionary) -> void:
	conn = TRAVELLING if str(d.get("conn", LINKED)) == TRAVELLING else LINKED
	var l: Array = d.get("lumi", [0.0, 0.0, 0.0])
	lumi_dir = Vector3(float(l[0]), float(l[1]), float(l[2])) if l.size() == 3 else Vector3.ZERO
	earned_level = clampi(int(d.get("level", 0)), 0, net.lumi_m.size() - 1)
	test_radius_m = float(d.get("test_radius_m", -1.0))
	bases = (d.get("bases", []) as Array).duplicate(true)
	remembered = (d.get("remembered", {}) as Dictionary).duplicate()
	orders = (d.get("orders", {}) as Dictionary).duplicate(true)
	_stale = true
