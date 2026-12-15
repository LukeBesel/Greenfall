extends RefCounted
## [F064] A route scheduler: jobs that can only be done in certain places, jobs that wait for other
## jobs, and legs between places whose cost depends on what is done so far (a bridge repaired, a
## rocket built, a base listed). It finds the order with the least travel time, and it prices a
## given order (the goal card's) the same way, so the two can be compared leg by leg.
##
## Nothing here knows about Verdance: systems/fable/f064/six_bases.gd fills it from the game's data.
##
## places: names. jobs: [{id, at: Array[int], at_needs: {place: job id}, needs: Array[String],
## long: bool}]. `at` empty = wherever Lumi stands. at_needs: a place counts only once that job is
## done (a base's own bench stands once the base is awake). long: the job takes minutes, so a rocket
## that has to rest is ready again afterwards.
## leg: Callable(from, to, done: Dictionary, owed: float) -> {} when there is no way, else
## {s: seconds, mode: String, m: metres, wait: seconds of that spent waiting, owed: rest the next
## launch still has to wait out}.
## settle: Callable(done: Dictionary, owed: float) -> float, the rest owed after a job (an upgrade
## can shorten it).

var places: Array[String] = []
var jobs: Array[Dictionary] = []
var leg: Callable
var settle: Callable
var states := 0

var _index: Dictionary = {}


func setup() -> void:
	_index.clear()
	for i: int in jobs.size():
		_index[str(jobs[i].id)] = i


func _done_of(mask: int) -> Dictionary:
	var d: Dictionary = {}
	for i: int in jobs.size():
		if mask & (1 << i):
			d[str(jobs[i].id)] = true
	return d


func ready(job: Dictionary, done: Dictionary) -> bool:
	for n: String in job.get("needs", []):
		if not done.has(n):
			return false
	return true


## The places where `job` can be done now ([] with anywhere = true: wherever Lumi stands).
func spots(job: Dictionary, done: Dictionary) -> Array[int]:
	var out: Array[int] = []
	var gate: Dictionary = job.get("at_needs", {})
	for p: int in job.get("at", []):
		if not gate.has(p) or done.has(str(gate[p])):
			out.append(p)
	return out


func anywhere(job: Dictionary) -> bool:
	return (job.get("at", []) as Array).is_empty()


func _after_job(job: Dictionary, done: Dictionary, owed: float) -> float:
	var left := 0.0 if bool(job.get("long", false)) else owed
	return float(settle.call(done, left)) if settle.is_valid() else left


## The order with the least travel time from `start` that does every job.
## {ok, s, steps: [{job, place} or {from, to, mode, s, m, wait}]}
func best(start: int) -> Dictionary:
	setup()
	var full := (1 << jobs.size()) - 1
	var first := [0, start, 0.0]
	var cost: Dictionary = {_key(first): 0.0}
	var from: Dictionary = {}
	var heap: Array = [[0.0, first]]
	states = 0
	while not heap.is_empty():
		var top: Array = _pop(heap)
		var st: Array = top[1]
		var k := _key(st)
		if float(top[0]) > float(cost[k]) + 1e-9:
			continue
		states += 1
		var mask: int = st[0]
		var here: int = st[1]
		var owed: float = st[2]
		if mask == full:
			return {"ok": true, "s": float(top[0]), "steps": _unwind(from, k)}
		var done := _done_of(mask)
		var wanted: Dictionary = {}
		for i: int in jobs.size():
			if mask & (1 << i) or not ready(jobs[i], done):
				continue
			var at := spots(jobs[i], done)
			if anywhere(jobs[i]) or here in at:
				var after := done.duplicate()
				after[str(jobs[i].id)] = true
				_reach(heap, cost, from, k, [mask | (1 << i), here, _after_job(jobs[i], after, owed)], float(top[0]), {"job": str(jobs[i].id), "place": here})
			for p: int in at:
				if p != here:
					wanted[p] = true
		for p: int in wanted:
			var l: Dictionary = leg.call(here, p, done, owed)
			if l.is_empty():
				continue
			# A hair per leg, so that of two equal orders the one with fewer legs wins.
			_reach(heap, cost, from, k, [mask, p, float(l.get("owed", 0.0))], float(top[0]) + float(l.s) + 0.001,
				{"from": here, "to": p, "mode": str(l.mode), "s": float(l.s), "m": float(l.get("m", 0.0)), "wait": float(l.get("wait", 0.0))})
	return {"ok": false, "s": INF, "steps": []}


## Prices a given order of jobs: each is done where Lumi stands if it can be, else at the place
## that is quickest to reach. {ok, s, steps, why}
func follow(order: Array, start: int) -> Dictionary:
	setup()
	var done: Dictionary = {}
	var here := start
	var owed := 0.0
	var total := 0.0
	var steps: Array = []
	for id: Variant in order:
		if not _index.has(str(id)):
			return {"ok": false, "s": total, "steps": steps, "why": "no job %s" % id}
		var job: Dictionary = jobs[int(_index[str(id)])]
		if not ready(job, done):
			return {"ok": false, "s": total, "steps": steps, "why": "%s is not open yet" % id}
		var at := spots(job, done)
		if not anywhere(job) and here not in at:
			var pick: Dictionary = {}
			var to := -1
			for p: int in at:
				var l: Dictionary = leg.call(here, p, done, owed)
				if not l.is_empty() and (pick.is_empty() or float(l.s) < float(pick.s)):
					pick = l
					to = p
			if to < 0:
				return {"ok": false, "s": total, "steps": steps, "why": "no way to a place for %s" % id}
			steps.append({"from": here, "to": to, "mode": str(pick.mode), "s": float(pick.s), "m": float(pick.get("m", 0.0)), "wait": float(pick.get("wait", 0.0))})
			total += float(pick.s)
			owed = float(pick.get("owed", 0.0))
			here = to
		done[str(id)] = true
		owed = _after_job(job, done, owed)
		steps.append({"job": str(id), "place": here})
	return {"ok": done.size() == jobs.size(), "s": total, "steps": steps, "why": "" if done.size() == jobs.size() else "jobs left out"}


## What a route comes to. returns: arrivals at a place Lumi had already left.
func tally(steps: Array, start: int) -> Dictionary:
	var out := {"s": 0.0, "legs": 0, "walk_m": 0.0, "walk_s": 0.0, "flights": 0, "fly_s": 0.0, "wait_s": 0.0, "returns": 0, "trip": places[start]}
	var been: Dictionary = {start: true}
	for st: Dictionary in steps:
		if not st.has("to"):
			continue
		out.legs += 1
		out.s += float(st.s)
		if str(st.mode) == "walk":
			out.walk_m += float(st.m)
			out.walk_s += float(st.s)
		else:
			out.flights += 1
			out.fly_s += float(st.s) - float(st.wait)
			out.wait_s += float(st.wait)
		if been.has(int(st.to)):
			out.returns += 1
		been[int(st.to)] = true
		out.trip += " > " + places[int(st.to)]
	return out


## The jobs of a route in the order they were done.
func order_of(steps: Array) -> Array[String]:
	var out: Array[String] = []
	for st: Dictionary in steps:
		if st.has("job"):
			out.append(str(st.job))
	return out


func _key(st: Array) -> String:
	return "%d|%d|%d" % [int(st[0]), int(st[1]), roundi(float(st[2]))]


func _reach(heap: Array, cost: Dictionary, from: Dictionary, k: String, st: Array, c: float, step: Dictionary) -> void:
	var nk := _key(st)
	if cost.has(nk) and float(cost[nk]) <= c + 1e-9:
		return
	cost[nk] = c
	from[nk] = [k, step]
	_push(heap, [c, st])


func _unwind(from: Dictionary, k: String) -> Array:
	var steps: Array = []
	while from.has(k):
		steps.append((from[k] as Array)[1])
		k = str((from[k] as Array)[0])
	steps.reverse()
	return steps


func _push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var up := (i - 1) >> 1
		if float((heap[up] as Array)[0]) <= float((heap[i] as Array)[0]):
			break
		var t: Array = heap[up]
		heap[up] = heap[i]
		heap[i] = t
		i = up


func _pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var last: Array = heap.pop_back()
	if not heap.is_empty():
		heap[0] = last
		var i := 0
		while true:
			var a := i * 2 + 1
			var b := a + 1
			var m := i
			if a < heap.size() and float((heap[a] as Array)[0]) < float((heap[m] as Array)[0]):
				m = a
			if b < heap.size() and float((heap[b] as Array)[0]) < float((heap[m] as Array)[0]):
				m = b
			if m == i:
				break
			var t: Array = heap[m]
			heap[m] = heap[i]
			heap[i] = t
			i = m
	return top
