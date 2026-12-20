## [O111] Copied unchanged from fable/verdance-F158-e263ed9 (SHA 48100ae3), tools/fable/f157/trace_reducer.gd,
## which is not on base 6762a034. Credit: F157 (Claude Fable 5.2). Only this header differs.
extends RefCounted
## [F157] Shrinks a trace that makes two runs of a simulation disagree, without letting the
## disagreement turn into a different one. Deterministic: no random choices, the same input
## always gives the same output and the same number of oracle calls.
##
## A trace is an Array of events (any Variants; Dictionaries here). The oracle takes a trace and
## returns the signature of the FIRST difference between the two runs ("" when they agree). A
## candidate is kept only when its signature equals the original's, so the reduced trace still
## fails first on the same event, not on some later or unrelated one.
##
## Three passes, repeated until none of them changes the trace:
##   1. chunks: delta debugging (ddmin). Remove halves, quarters ... single events.
##   2. merge: join neighbours the caller says can be joined (two waits into one).
##   3. shrink: make one event smaller through the caller's list of smaller versions.
## The result is 1-minimal for removal: taking out any single event loses the signature.

var oracle: Callable            ## func(trace: Array) -> String
var merge: Callable             ## optional func(a, b) -> Variant (null: cannot be joined)
var smaller: Callable           ## optional func(event) -> Array of smaller events, smallest first
var max_calls: int = 4000
var calls: int = 0
var cache_hits: int = 0
var target: String = ""
var history: Array[String] = []
var _seen: Dictionary = {}


func reduce(trace: Array) -> Array:
	calls = 0
	cache_hits = 0
	_seen.clear()
	history.clear()
	target = _ask(trace)
	if target == "":
		return trace
	var best: Array = trace.duplicate(true)
	history.append("start: %d events, first difference %s" % [best.size(), target])
	var changed := true
	while changed and calls < max_calls:
		changed = false
		for pass_name: String in ["chunks", "merge", "shrink"]:
			var before: String = var_to_str(best)
			match pass_name:
				"chunks": best = _chunks(best)
				"merge": best = _merge(best)
				"shrink": best = _shrink(best)
			if var_to_str(best) != before:
				changed = true
				history.append("%s: %d events after %d runs" % [pass_name, best.size(), calls])
	return best


func holds(trace: Array) -> bool:
	return _ask(trace) == target


func _ask(trace: Array) -> String:
	var key: String = var_to_str(trace)
	if _seen.has(key):
		cache_hits += 1
		return _seen[key]
	calls += 1
	var got: String = oracle.call(trace.duplicate(true))
	_seen[key] = got
	return got


func _chunks(trace: Array) -> Array:
	var n: int = 2
	while trace.size() >= 2 and calls < max_calls:
		var size: int = int(ceil(float(trace.size()) / float(n)))
		var reduced := false
		# Keep one chunk, then drop one chunk, in order: the first that holds wins.
		for keep_one: bool in [true, false]:
			var i: int = 0
			while i < trace.size() and not reduced:
				var part: Array = trace.slice(i, i + size) if keep_one else trace.slice(0, i) + trace.slice(i + size)
				if not part.is_empty() and part.size() < trace.size() and holds(part):
					trace = part
					n = 2 if keep_one else maxi(n - 1, 2)
					reduced = true
				i += size
			if reduced:
				break
		if not reduced:
			if n >= trace.size():
				break
			n = mini(trace.size(), n * 2)
	if trace.size() == 1 and holds([]):
		return []
	return trace


func _merge(trace: Array) -> Array:
	if not merge.is_valid():
		return trace
	var i: int = 0
	while i < trace.size() - 1 and calls < max_calls:
		var joined: Variant = merge.call(trace[i], trace[i + 1])
		if joined != null:
			var cand: Array = trace.slice(0, i) + [joined] + trace.slice(i + 2)
			if holds(cand):
				trace = cand
				continue
		i += 1
	return trace


func _shrink(trace: Array) -> Array:
	if not smaller.is_valid():
		return trace
	for i: int in trace.size():
		var again := true
		while again and calls < max_calls:
			again = false
			for option: Variant in smaller.call(trace[i]):
				var cand: Array = trace.duplicate(true)
				cand[i] = option
				if holds(cand):
					trace = cand
					again = true
					break
	return trace
