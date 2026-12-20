extends GutTest
## O151: distant orders arriving continuously while the crew cleans locally. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o151/stream.gd -gexit
## Env: O151_SEEDS (12), O151_EVERY (comma list of seconds between orders, default "20,45,90"),
##      O151_SPAN_S (3600: orders keep coming this long), O151_LIMIT_S (5400), O151_FIXED=1 or O151_CREW=o041 the O041 crew, O151_CREW=aged the O151 prototype (O151_AGE_S bound),
##      O151_SIZE (max stroke size, 4), O151_ROWS=1 a line per run.
## Per run: every stroke is a "far" stroke (rings 6-8 from the hub); local ground (rings 1-3) is never painted.
## Reports order waits (p50/p95/max), the oldest order left unattended at any moment, orders still open
## at the end of the stream, and local cleanup: dirty local cells left after 15/30/60 min against a
## control run with no orders, and when the local area was first all clean.

const Fuzz := preload("res://tools/opus/o151/order_fuzz.gd")


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func _run(g: SphereGrid, s: int, every: float, span: float, limit: float, fixed: bool, orders: bool) -> Fuzz:
	var r := RandomNumberGenerator.new()
	r.seed = s * 7919 + 151
	var team := Fuzz.random_team(r)
	var f := Fuzz.new()
	var crew := f.build(g, s * 31 + 151, team["team"], int(team["haulers"]), int(team["limit"]), fixed)
	add_child(crew)
	var max_size := int(env("O151_SIZE", "4"))
	if orders:
		var n := int(span / every)
		for i: int in n:
			f.ops.append({"t": i * every + r.randf_range(0.0, every * 0.5), "kind": "far", "size": r.randi_range(1, max_size), "r": r.randi()})
	if orders:
		f.run(limit)
	else:
		f.run_for(limit)
	f.set_meta("team", team)
	return f


static func _at(f: Fuzz, t: float) -> int:
	var v := -1
	for p: Array in f.local_curve:
		if float(p[0]) <= t:
			v = int(p[1])
	return v


func test_stream() -> void:
	var g := Fuzz.new_grid()
	var seeds := int(env("O151_SEEDS", "12"))
	var span := float(env("O151_SPAN_S", "3600"))
	var limit := float(env("O151_LIMIT_S", "5400"))
	var fixed := OS.has_environment("O151_FIXED")
	for e: String in env("O151_EVERY", "20,45,90").split(","):
		var every := float(e)
		var waits: Array[float] = []
		var oldest: Array[float] = []
		var open_end := 0
		var strokes := 0
		var faults := 0
		var lag := {900.0: [], 1800.0: [], 3600.0: []}
		var done_o: Array[float] = []
		var done_c: Array[float] = []
		var overtaken: Array[float] = []
		var ok_waits: Array[float] = []
		var ok_over: Array[float] = []
		var ok_runs := 0
		var work_s := 0.0
		for s: int in range(1, seeds + 1):
			var c := _run(g, s, every, span, span, fixed, false)  # control: same crew, no orders
			var f := _run(g, s, every, span, limit, fixed, true)
			waits.append_array(f.waits)
			waits.append_array(f.open_waits())
			oldest.append(f.oldest_open)
			strokes += f.strokes.size()
			faults += f.faults.size()
			for tt: float in lag:
				var a := _at(f, tt)
				var b := _at(c, tt)
				if a >= 0 and b >= 0:
					(lag[tt] as Array).append(float(a - b))
			done_o.append(f.local_done_t if f.local_done_t >= 0.0 else INF)
			done_c.append(c.local_done_t if c.local_done_t >= 0.0 else INF)
			for st: Dictionary in f.strokes:
				overtaken.append(float(st.get("overtaken", 0)))
			# A run "keeps up" when at most 2 orders are waiting as the stream ends (not saturated).
			var backlog := 0
			for st: Dictionary in f.strokes:
				if float(st["t"]) < span and (float(st["attended"]) < 0.0 or float(st["attended"]) > span):
					backlog += 1
			if backlog <= 2:
				ok_runs += 1
				for st: Dictionary in f.strokes:
					ok_over.append(float(st.get("overtaken", 0)))
					var a := float(st["attended"])
					ok_waits.append((a if a >= 0.0 else f.t) - float(st["t"]))
			if OS.has_environment("O151_FAULTS"):
				for line: String in f.faults.slice(0, 4):
					print("[o151fault] every %.0f seed %d %s" % [every, s, line])
			var still := 0
			for st: Dictionary in f.strokes:
				if float(st["attended"]) < 0.0 and float(st["t"]) < span:
					still += 1
			open_end += still
			if OS.has_environment("O151_ROWS"):
				var ot := 0
				for st: Dictionary in f.strokes:
					ot = maxi(ot, int(st.get("overtaken", 0)))
				print("[o151row] every %.0f seed %d team %s strokes %d overtaken max %d oldest %.0f local@15/30/60 %d/%d/%d vs %d/%d/%d done %.0f vs %.0f faults %d" % [every, s, str(f.get_meta("team")), f.strokes.size(), ot, f.oldest_open, _at(f, 900), _at(f, 1800), _at(f, 3600), _at(c, 900), _at(c, 1800), _at(c, 3600), f.local_done_t, c.local_done_t, f.faults.size()])
			f.crew.free()
			c.crew.free()
		waits.sort()
		oldest.sort()
		overtaken.sort()
		ok_waits.sort()
		ok_over.sort()
		print("[o151] %s every %.0f s: runs %d strokes %d faults %d | wait p50 %.0f p95 %.0f max %.0f | oldest open per run p50 %.0f max %.0f | unattended at end %d | times overtaken by newer orders p50 %.0f p95 %.0f max %.0f | extra dirty local cells vs no orders @15m %s @30m %s @60m %s | local all clean p50 %s vs %s || runs that keep up (backlog <= 2 at stream end): %d, wait p50 %.0f p95 %.0f max %.0f, overtaken p95 %.0f max %.0f" % [
			OS.get_environment("O151_CREW") if OS.has_environment("O151_CREW") else ("o041" if fixed else "base"), every, seeds, strokes, faults, _q(waits, 0.5), _q(waits, 0.95), _q(waits, 1.0), _q(oldest, 0.5), _q(oldest, 1.0), open_end, _q(overtaken, 0.5), _q(overtaken, 0.95), _q(overtaken, 1.0),
			_stat(lag[900.0]), _stat(lag[1800.0]), _stat(lag[3600.0]), _med(done_o), _med(done_c), ok_runs, _q(ok_waits, 0.5), _q(ok_waits, 0.95), _q(ok_waits, 1.0), _q(ok_over, 0.95), _q(ok_over, 1.0)])
	pass_test("measured")


static func _q(a: Array[float], q: float) -> float:
	if a.is_empty():
		return 0.0
	return a[clampi(int(ceil(q * a.size())) - 1, 0, a.size() - 1)]


static func _stat(a: Array) -> String:
	if a.is_empty():
		return "-"
	var b: Array = a.duplicate()
	b.sort()
	return "p50 %+.0f max %+.0f" % [b[b.size() / 2], b[-1]]


static func _med(a: Array[float]) -> String:
	var b := a.duplicate()
	b.sort()
	var m: float = b[b.size() / 2]
	return "never" if is_inf(m) else "%.0f s" % m
