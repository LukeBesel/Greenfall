extends GutTest
## O048 sweep. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o048/measure.gd -gexit
## Env: O048_SEEDS (30), O048_FIRST (1), O048_OPS (16), O048_SPAN_S (900), O048_LIMIT_S (1500),
## O048_STATES / O048_GOALS comma lists (default all), O048_ROWS=1 a line per run, O048_FAULTS=1, O048_VERBOSE=1.

const Probe := preload("res://tools/opus/o048/goal_probe.gd")


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


static func one(g: SphereGrid, s: int, n_ops: int, span: float, limit: float, parent: Node, states: Array, goals: Array, verbose := false) -> Probe:
	var r := RandomNumberGenerator.new()
	r.seed = s * 7919 + 48
	var p := Probe.new()
	p.verbose = verbose
	var crew := p.build(g, s * 131 + 7, Probe.random_team(r))
	parent.add_child(crew)
	p.plan(n_ops, span, states, goals)
	p.run(limit)
	return p


static func pct(a: Array, q: float) -> float:
	if a.is_empty():
		return 0.0
	var b := a.duplicate()
	b.sort()
	return float(b[clampi(int(ceil(q * b.size())) - 1, 0, b.size() - 1)])


func test_measure() -> void:
	var g := Probe.new_grid()
	var seeds := int(env("O048_SEEDS", "30"))
	var first := int(env("O048_FIRST", "1"))
	var n_ops := int(env("O048_OPS", "16"))
	var span := float(env("O048_SPAN_S", "900"))
	var limit := float(env("O048_LIMIT_S", "1500"))
	var states: Array = Probe.STATES if env("O048_STATES", "") == "" else Array(env("O048_STATES", "").split(","))
	var goals: Array = Probe.GOALS if env("O048_GOALS", "") == "" else Array(env("O048_GOALS", "").split(","))
	var kinds := {}
	var combos := {}
	var applied := 0
	var skipped := 0
	var bale_st: Array = []
	var fork_idle: Array = []
	var goal_st: Array = []
	var waits: Array = []
	var iw: Array = []
	var i_open := 0
	var i_age: Array = []
	var i_by := {}
	var gsc: Array = []
	var hw: Array = []
	var h_open: Array = []
	var h_by := {}
	var created := 0.0
	var paid := 0.0
	var faulty := 0
	var t0 := Time.get_ticks_msec()
	for s: int in range(first, first + seeds):
		var p := one(g, s, n_ops, span, limit, self, states, goals, OS.has_environment("O048_VERBOSE"))
		var sm := p.summary()
		applied += int(sm.applied)
		skipped += int(sm.skipped)
		for a: Dictionary in p.applied:
			var k := "%s/%s" % [a.state, a.goal]
			combos[k] = int(combos.get(k, 0)) + 1
		for k: String in sm.faults:
			kinds[k] = int(kinds.get(k, 0)) + int(sm.faults[k])
		if not (sm.faults as Dictionary).is_empty():
			faulty += 1
		bale_st.append(sm.max_bale_starve)
		fork_idle.append(sm.max_fork_idle)
		goal_st.append(sm.max_goal_starve)
		waits.append_array(p.goal_waits)
		iw.append_array(p.interrupted_waits)
		i_open += p.interrupted.size()
		gsc.append(p.max_goal_starve_called)
		hw.append_array(p.half_waits)
		for c: int in p.half_open:
			h_open.append(p.t - float(p.half_open[c].t))
			var hb := str(p.half_open[c].by)
			h_by[hb] = int(h_by.get(hb, 0)) + 1
		for c: int in p.interrupted:
			i_age.append(p.t - float(p.interrupted[c]))
			var k0 := str(p.interrupted_by.get(c, "?"))
			if not i_by.has(k0):
				i_by[k0] = [0, 0]
			i_by[k0][1] += 1
		for k1: String in p.interrupted_done_by:
			if not i_by.has(k1):
				i_by[k1] = [0, 0]
			i_by[k1][0] += int(p.interrupted_done_by[k1])
		created += float(sm.created_v)
		paid += float(sm.paid)
		if OS.has_environment("O048_ROWS"):
			print("[o048] seed %d %s" % [s, JSON.stringify(sm)])
		if OS.has_environment("O048_FAULTS"):
			for f: String in p.faults:
				print("[o048]   seed %d %s" % [s, f])
		p.crew.queue_free()
		await get_tree().process_frame
	print("[o048] runs %d applied %d skipped %d faulty runs %d faults %s" % [seeds, applied, skipped, faulty, JSON.stringify(kinds)])
	print("[o048] value created %.1f paid %.1f" % [created, paid])
	print("[o048] max bale starve per run: median %.1f p95 %.1f max %.1f" % [pct(bale_st, 0.5), pct(bale_st, 0.95), pct(bale_st, 1.0)])
	print("[o048] max loaded-fork idle per run: median %.1f p95 %.1f max %.1f" % [pct(fork_idle, 0.5), pct(fork_idle, 0.95), pct(fork_idle, 1.0)])
	print("[o048] max goal starve per run: median %.1f p95 %.1f max %.1f" % [pct(goal_st, 0.5), pct(goal_st, 0.95), pct(goal_st, 1.0)])
	print("[o048] goal wait to clean (n=%d): median %.1f p95 %.1f max %.1f" % [waits.size(), pct(waits, 0.5), pct(waits, 0.95), pct(waits, 1.0)])
	print("[o048] interrupted half-done hexes: finished %d (median %.1f p95 %.1f max %.1f s), still dirty at the end %d (age median %.1f max %.1f s)" % [iw.size(), pct(iw, 0.5), pct(iw, 0.95), pct(iw, 1.0), i_open, pct(i_age, 0.5), pct(i_age, 1.0)])
	print("[o048] half-done hexes nobody held: resumed %d (median %.1f p95 %.1f max %.1f s); still unheld at the end %d (age median %.1f p95 %.1f max %.1f s) by last change %s" % [hw.size(), pct(hw, 0.5), pct(hw, 0.95), pct(hw, 1.0), h_open.size(), pct(h_open, 0.5), pct(h_open, 0.95), pct(h_open, 1.0), JSON.stringify(h_by)])
	print("[o048] interrupted by goal [finished, still dirty]: %s" % JSON.stringify(i_by))
	print("[o048] max goal starve with a CALLED cleaner free, per run: median %.1f p95 %.1f max %.1f" % [pct(gsc, 0.5), pct(gsc, 0.95), pct(gsc, 1.0)])
	var keys := combos.keys()
	keys.sort()
	print("[o048] combos %s" % JSON.stringify(combos))
	print("[o048] wall %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	assert_true(true)
