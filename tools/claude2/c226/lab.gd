extends SceneTree
## C226-C230 lab: prints every measurement the report cites.
## godot --headless --path . -s tools/claude2/c226/lab.gd -- [--part=226,227,228,229,230] [--seeds=N] [--ops=N]

var _seeds: int = 12
var _n: int = 60
var _parts: Array = ["226", "227", "228", "229", "230"]
var L: RefCounted
var H: Script
var P: PackedInt32Array


var _started: bool = false


func _initialize() -> void:
	pass


## The autoloads are ready from the first frame on (Economy's tables are empty in _initialize).
func _process(_delta: float) -> bool:
	if _started:
		return true
	_started = true
	_go()
	return true


func _go() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--seeds="):
			_seeds = int(a.get_slice("=", 1))
		elif a.begins_with("--ops="):
			_n = int(a.get_slice("=", 1))
		elif a.begins_with("--part="):
			_parts = Array(a.get_slice("=", 1).split(","))
	var lab_script: Script = load("res://systems/claude2/c226/replay_lab.gd")
	H = load("res://systems/claude2/c226/restore_replay.gd")
	if lab_script == null or H == null or not lab_script.can_instantiate():
		print("[c226] FATAL scripts did not load")
		quit(2)
		return
	L = lab_script.new(root)
	P = L.patch()
	for part: String in _parts:
		var t0: int = Time.get_ticks_msec()
		var r0: int = L.runs
		var o0: int = L.ops_run
		call("_p" + part)
		print("[c%s] done: %d worlds, %d ops, %d ms; largest junk difference seen so far %.4f of a cell" % [part, L.runs - r0, L.ops_run - o0, Time.get_ticks_msec() - t0, L.max_junk_delta])
	quit()


func _census(vs: PackedStringArray, into: Dictionary) -> void:
	for v: String in vs:
		var id: String = v.get_slice("|", 1)
		into[id] = int(into.get(id, 0)) + 1


func _p226() -> void:
	var census: Dictionary = {}
	var logs_bad: int = 0
	var first: Dictionary = {}
	for s: int in range(1, _seeds + 1):
		var ops: Array = L.gen(_n, s)
		for eager: bool in [false, true]:
			var r: Dictionary = L.run(ops, eager, s)
			var again: Dictionary = L.run(ops, eager, s)
			_census(r["violations"], census)
			if not (r["violations"] as PackedStringArray).is_empty():
				logs_bad += 1
			for v: String in r["violations"]:
				var id: String = v.get_slice("|", 1)
				if not first.has(id):
					first[id] = "seed %d %s: %s" % [s, "eager" if eager else "sparse", v]
			print("[c226] seed %d %s log %s same-twice %s violations %d cleaned %d units %.1f comp %s" % [s, "eager" if eager else "sparse",
				r["log"], str(r["log"] == again["log"] and r["comp"] == again["comp"]), (r["violations"] as PackedStringArray).size(), int(r["cleaned"]), float(r["units"]), str(r["comp"])])
			if s == 1 and not eager:
				for l: String in (r["lines"] as PackedStringArray).slice(0, 25):
					print("[c226]   " + l)
	var n8: int = 0
	for s: int in range(1, _seeds + 1):
		n8 += (L.run(L.gen(_n, s), false, s)["notes"] as PackedStringArray).size()
	print("[c226] N8 survey notes over %d sparse logs: %d" % [_seeds, n8])
	print("[c226] census over %d logs x %d ops: %s; logs with a violation %d" % [_seeds * 2, _n, str(census), logs_bad])
	for id: String in first:
		print("[c226] first %s: %s" % [id, first[id]])


func _p227() -> void:
	# Random contention logs, a save before every op.
	var tot_points: int = 0
	var tot_div: int = 0
	var by: Dictionary = {}
	for s: int in range(1, mini(_seeds, 6) + 1):
		var ops: Array = L.gen(mini(_n, 40), s)
		var sw: Dictionary = L.split_sweep(ops, s)
		tot_points += int(sw["points"])
		tot_div += int(sw["diverged"])
		for c: String in sw["by_comp"]:
			by[c] = int(by.get(c, 0)) + int(sw["by_comp"][c])
		var show: Array = (sw["bad"] as Array).slice(0, 4)
		print("[c227] seed %d: %d of %d split points diverge %s first %s" % [s, int(sw["diverged"]), int(sw["points"]), str(sw["by_comp"]), str(show)])
	print("[c227] random logs: %d of %d split points diverge, by component %s" % [tot_div, tot_points, str(by)])
	# The stage ladder: a save at every restoration stage.
	var lad: Array = L.ladder(P)
	var base: Dictionary = L.run(lad, false, 1, true)
	print("[c227] ladder %d ops: max level %d, violations %d, level ups %.0f, sprouted %.0f, cubes %s" % [lad.size(), int(base["max_level"]),
		(base["violations"] as PackedStringArray).size(), float(base["level_ups"]), float(base["sprouted"]), str(base["cubes"])])
	for v: String in (base["violations"] as PackedStringArray).slice(0, 5):
		print("[c227]   ladder violation " + v)
	var ks: Array = []
	for k: int in range(0, 233, 8):
		ks.append(k)
	for k: int in range(233, lad.size() + 1):
		ks.append(k)
	var div: Array = []
	var by2: Dictionary = {}
	var money: int = 0
	var cube_hist: Dictionary = {}
	var stip_hist: Dictionary = {}
	for k: int in ks:
		var r: Dictionary = L.run(L.with_split(lad, k), false, 1, false)
		var d: PackedStringArray = L.diff(base, r)
		if not d.is_empty():
			div.append([k, d])
			for c: String in d:
				by2[c] = int(by2.get(c, 0)) + 1
		cube_hist[str(r["cubes"])] = int(cube_hist.get(str(r["cubes"]), 0)) + 1
		stip_hist["%.0f" % float(r["stipend"])] = int(stip_hist.get("%.0f" % float(r["stipend"]), 0)) + 1
		if r["cubes"] != base["cubes"] or r["level_ups"] != base["level_ups"]:
			money += 1
			if money <= 5:
				print("[c227]   split %d: cubes %s vs %s, level ups %.0f vs %.0f, sprouted %.0f vs %.0f" % [k, str(r["cubes"]), str(base["cubes"]), float(r["level_ups"]), float(base["level_ups"]), float(r["sprouted"]), float(base["sprouted"])])
	print("[c227] ladder cubes by split point %s (unsplit %s); stipend cubes %s (unsplit %.0f)" % [str(cube_hist), str(base["cubes"]), str(stip_hist), float(base["stipend"])])
	print("[c227] ladder: %d of %d split points diverge, by component %s, reward differences %d; first %s" % [div.size(), ks.size(), str(by2), money, str(div.slice(0, 6))])


func _p228() -> void:
	# The same crew work on unmade and on made cells, then everything made at the end.
	for x: float in [0.3, 2.0, 9.0, 31.0, 130.0]:
		for kind: String in ["catch_up", "crew_far"]:
			var ops: Array = []
			var total: float = 17.0 * 63.0
			var steps: int = mini(ceili(total * 1.3 / x), 6000)
			for i: int in steps:
				ops.append(H.op(kind, P[1 + i % 17] if kind == "crew_far" else -1, x))
			var sp: Dictionary = L.run(ops, false, 1, false, true)
			var ea: Dictionary = L.run(ops, true, 1, false, true)
			print("[c228] %s x%.1f steps %d: sparse baled %.1f left %.1f cleaned %d | eager baled %.1f left %.1f cleaned %d | diff %s end-violations %d/%d" % [kind, x, steps,
				float(sp["units"]), float(sp["left"]), int(sp["cleaned"]), float(ea["units"]), float(ea["left"]), int(ea["cleaned"]), str(L.diff(sp, ea)),
				(sp["end"] as PackedStringArray).size(), (ea["end"] as PackedStringArray).size()])
	# Random contention logs in both modes.
	var differ: int = 0
	var by: Dictionary = {}
	for s: int in range(1, _seeds + 1):
		var ops: Array = L.gen(_n, s)
		var sp: Dictionary = L.run(ops, false, s, false, true)
		var ea: Dictionary = L.run(ops, true, s, false, true)
		var d: PackedStringArray = L.diff(sp, ea)
		if not d.is_empty():
			differ += 1
		for c: String in d:
			by[c] = int(by.get(c, 0)) + 1
		print("[c228] seed %d: diff %s cleaned %d/%d baled %.1f/%.1f left %.1f/%.1f" % [s, str(d), int(sp["cleaned"]), int(ea["cleaned"]), float(sp["units"]), float(ea["units"]), float(sp["left"]), float(ea["left"])])
	print("[c228] random logs: %d of %d differ sparse vs eager, by component %s" % [differ, _seeds, str(by)])
	# A half cleaned cell made late: does the made cell hold the same fraction?
	for left: float in [0.9, 0.5, 0.2, 0.06, 0.051]:
		var ops2: Array = [H.op("crew_far", P[1], (1.0 - left) * 63.0), H.op("mat", P[1])]
		var r: Dictionary = L.run(ops2, false, 1, true)
		print("[c228] far work to %.3f then made: %s | violations %s" % [left, (r["lines"] as PackedStringArray)[1], str(r["violations"])])


func _p229() -> void:
	var a1: int = P[1]
	var a2: int = P[2]
	var alpha: Array = [H.op("lumi_take", a1), H.op("lumi_bite", a1), H.op("crew_far", a1, 9.0), H.op("crew_far", a1, 63.0), H.op("crew_piece", a1),
		H.op("catch_up", -1, 40.0), H.op("mat", a1), H.op("crew_far", a2, 63.0), H.op("lumi_take", a2), H.op("grow", -1, 20.0), H.op("rain", -1, 1.0), H.op("split")]
	var kinds: Array = ["clean", "clean", "clean", "clean", "clean", "clean", "stream", "clean", "clean", "plant", "weather", "save"]
	var near_clean: Array = [H.op("mat", a1), H.op("crew_far", a1, 58.0)]
	var green: Array = [H.op("crew_far", a1, 63.0), H.op("crew_far", P[3 + 1], 63.0), H.op("grow", -1, 20.0), H.op("grow", -1, 20.0)]
	var prefixes: Dictionary = {"fresh": [], "nearly-clean": near_clean, "greening": green, "contended": L.gen(18, 5)}
	var classes: Dictionary = {}
	for pname: String in prefixes:
		var count: int = 0
		for i: int in alpha.size():
			for j: int in range(i + 1, alpha.size()):
				var d: PackedStringArray = L.commute(prefixes[pname], alpha[i], alpha[j], 1)
				var ck: String = "%s x %s" % [kinds[i], kinds[j]]
				if not classes.has(ck):
					classes[ck] = [0, 0, {}]
				classes[ck][0] = int(classes[ck][0]) + 1
				if not d.is_empty():
					count += 1
					classes[ck][1] = int(classes[ck][1]) + 1
					for c: String in d:
						classes[ck][2][c] = int(classes[ck][2].get(c, 0)) + 1
					print("[c229] %s: %s <> %s differ in %s" % [pname, H.op_text(alpha[i], P), H.op_text(alpha[j], P), str(d)])
		print("[c229] prefix %s: %d of %d pairs do not commute" % [pname, count, alpha.size() * (alpha.size() - 1) / 2])
	for ck: String in classes:
		print("[c229] class %s: %d of %d pairs differ %s" % [ck, int(classes[ck][1]), int(classes[ck][0]), str(classes[ck][2])])


## Extras: traces behind single findings.
func _px() -> void:
	# x1 the smallest garden divergence across a save, slot by slot.
	var g_ops: Array = [H.op("catch_up", -1, 130.0), H.op("grow", -1, 60.0), H.op("catch_up", -1, 130.0), H.op("grow", -1, 2.0), H.op("split"), H.op("grow", -1, 2.0), H.op("grow", -1, 20.0)]
	for with: bool in [false, true]:
		var w: RefCounted = H.new()
		w.check_each = false
		w.build(root, false, 1)
		for o: Dictionary in g_ops:
			if o["op"] == "split" and not with:
				continue
			w.apply(o)
			print("[cx1] %s after %s: %s" % ["split  " if with else "unsplit", H.op_text(o, P), w.garden_detail()])
		w.dispose()
	# x2 a cell worked by the crew while the near ring is laying it (O040 defect 1), in this harness.
	for case: Array in [[H.op("mat_begin", P[1]), H.op("crew_far", P[1], 63.0), H.op("mat", P[1])],
			[H.op("mat_begin", P[1]), H.op("crew_far", P[1], 31.0), H.op("mat", P[1])],
			[H.op("mat_begin", P[1]), H.op("catch_up", -1, 63.0), H.op("mat", P[1])],
			[H.op("mat_begin", P[1]), H.op("split"), H.op("mat", P[1])]]:
		var r: Dictionary = L.run(case, false, 1)
		print("[cx2] %s" % L.text(case, P))
		for l: String in r["lines"]:
			print("[cx2]   " + l)
		for v: String in r["violations"]:
			print("[cx2]   -> " + v)
	# x3 a save at the end of a log, and two saves in a row, change nothing.
	var same: int = 0
	var twice: int = 0
	var lake_only: int = 0
	for s: int in range(1, _seeds + 1):
		var ops: Array = L.gen(_n, s)
		var a: Dictionary = L.run(ops, false, s, false)
		var b: Dictionary = L.run(ops + [H.op("split")], false, s, false)
		var c: Dictionary = L.run(ops + [H.op("split"), H.op("split")], false, s, false)
		var d: PackedStringArray = L.diff(a, b)
		if d.is_empty():
			same += 1
		elif d == PackedStringArray(["clean"]):
			lake_only += 1
		else:
			print("[cx3] seed %d: a save at the end changes %s" % [s, str(d)])
		if L.diff(b, c).is_empty() and b["comp"]["pieces"] == c["comp"]["pieces"]:
			twice += 1
	print("[cx3] a save at the end of %d logs: %d unchanged, %d differ only in the lake count; a second save unchanged in %d" % [_seeds, same, lake_only, twice])
	# x4 the junk grain: largest difference in a cell's junk over every split point of the random logs.
	var worst: float = 0.0
	var over: int = 0
	var pts: int = 0
	for s: int in range(1, mini(_seeds, 6) + 1):
		var ops: Array = L.gen(mini(_n, 40), s)
		var base: Dictionary = L.run(ops, false, s, false)
		for k: int in range(0, ops.size() + 1):
			var jd: float = L.junk_delta(base, L.run(L.with_split(ops, k), false, s, false))
			worst = maxf(worst, jd)
			pts += 1
			if jd > 0.0101:
				over += 1
	print("[cx4] junk difference over %d split points: largest %.4f of a cell, %d above two pieces" % [pts, worst, over])


func _p230() -> void:
	# Smallest log per broken invariant, from the first seeds that break it.
	var found: Dictionary = {}
	for s: int in range(1, _seeds + 1):
		var ops: Array = L.gen(_n, s)
		for eager: bool in [false, true]:
			var r: Dictionary = L.run(ops, eager, s)
			for v: String in r["violations"]:
				var id: String = v.get_slice("|", 1)
				if not found.has(id):
					found[id] = [ops.slice(0, int(v.get_slice("|", 0)) + 1), eager, s, v]
	for id: String in found:
		var e: Array = found[id]
		var small: Array = L.ddmin(e[0], func(c: Array) -> bool: return L.breaks(c, id, e[1], e[2]))
		var r: Dictionary = L.run(small, e[1], e[2])
		print("[c230] %s minimal (%s, from %d ops, seed %d): %s" % [id, "eager" if e[1] else "sparse", (e[0] as Array).size(), int(e[2]), L.text(small, P)])
		for l: String in r["lines"]:
			print("[c230]   " + l)
		for v: String in r["violations"]:
			print("[c230]   -> " + v)
	if found.is_empty():
		print("[c230] no invariant broke in %d logs" % (_seeds * 2))
	# Smallest split divergence per component.
	var seen: Dictionary = {}
	for s: int in range(1, mini(_seeds, 6) + 1):
		var ops: Array = L.gen(mini(_n, 40), s)
		var sw: Dictionary = L.split_sweep(ops, s)
		for b: Array in sw["bad"]:
			for c: String in b[1]:
				if not seen.has(c):
					seen[c] = [L.with_split(ops, int(b[0])), s]
	for c: String in seen:
		var e: Array = seen[c]
		var pred := func(cand: Array) -> bool:
			var plain: Array = cand.filter(func(o: Dictionary) -> bool: return o["op"] != "split")
			if plain.size() == cand.size():
				return false
			return L.diff(L.run(plain, false, e[1], false), L.run(cand, false, e[1], false)).has(c)
		var small: Array = L.ddmin(e[0], pred)
		var plain: Array = small.filter(func(o: Dictionary) -> bool: return o["op"] != "split")
		var a: Dictionary = L.run(plain, false, e[1], true)
		var b: Dictionary = L.run(small, false, e[1], true)
		print("[c230] split divergence in %s minimal (seed %d): %s" % [c, int(e[1]), L.text(small, P)])
		print("[c230]   unsplit: " + str(a["final"]).replace("\n", " ; "))
		print("[c230]   split:   " + str(b["final"]).replace("\n", " ; "))
	# Hash breakdown of one reference log, twice.
	var ref: Array = L.gen(60, 3)
	var r1: Dictionary = L.run(ref, false, 3)
	var r2: Dictionary = L.run(ref, false, 3)
	var r3: Dictionary = L.run(ref, true, 3)
	print("[c230] reference log seed 3, 60 ops: log %s / %s (eager %s)" % [r1["log"], r2["log"], r3["log"]])
	print("[c230]   sparse  %s" % str(r1["comp"]))
	print("[c230]   again   %s" % str(r2["comp"]))
	print("[c230]   eager   %s" % str(r3["comp"]))
