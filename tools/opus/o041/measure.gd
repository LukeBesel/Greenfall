extends GutTest
## O041 sweep. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o041/measure.gd -gexit
## Env: O041_SEEDS (default 40), O041_FIRST (1), O041_MIX (all|paint|edit|reload), O041_LIMIT_S (4000),
## O041_FIXED=1 runs systems/opus/o041/o041_crew.gd, O041_BOUND=S its sweep bound, O041_OPS (12), O041_SPAN_S (900), O041_ROWS=1 one line per run, O041_FAULTS=1 print faults.

const Fuzz := preload("res://tools/opus/o041/order_fuzz.gd")

const MIXES := {
	"paint": {"disjoint": 3.0, "touching": 3.0, "overlap": 3.0},
	"edit": {"disjoint": 3.0, "touching": 3.0, "overlap": 3.0, "erase": 1.5, "erase_stroke": 1.0, "lumi": 1.5},
	"reload": {"disjoint": 3.0, "touching": 3.0, "overlap": 3.0, "erase": 1.0, "lumi": 1.5, "reload": 1.5},
}


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


static func one(g: SphereGrid, s: int, mix_name: String, n_ops: int, span: float, limit: float, parent: Node, fixed: bool = false) -> Fuzz:
	var r := RandomNumberGenerator.new()
	r.seed = s * 104729 + mix_name.hash()
	var team := Fuzz.random_team(r)
	var f := Fuzz.new()
	var crew := f.build(g, s * 31 + mix_name.length(), team["team"], int(team["haulers"]), int(team["limit"]), fixed)
	parent.add_child(crew)
	f.plan(n_ops, span, MIXES[mix_name])
	f.run(limit)
	f.set_meta("team", team)
	return f


func test_measure() -> void:
	var g := Fuzz.new_grid()
	var seeds := int(env("O041_SEEDS", "40"))
	var first := int(env("O041_FIRST", "1"))
	var limit := float(env("O041_LIMIT_S", "4000"))
	var n_ops := int(env("O041_OPS", "12"))
	var span := float(env("O041_SPAN_S", "900"))
	var mixes: Array = MIXES.keys() if env("O041_MIX", "all") == "all" else env("O041_MIX", "").split(",")
	for m: String in mixes:
		var runs := 0
		var faulty := 0
		var waits: Array[float] = []
		var sweep_waits: Array[float] = []
		var starves: Array[float] = []
		var offs: Array[float] = []
		var ends: Array[float] = []
		var loc_n := 0
		var loc_swept := 0
		var cues := 0
		var comps := 0
		for s: int in range(first, first + seeds):
			var f := one(g, s, m, n_ops, span, limit, self, OS.has_environment("O041_FIXED"))
			var sm := f.summary()
			runs += 1
			cues += int(sm["cues"])
			comps += int(sm["completions"])
			waits.append_array(f.waits)
			waits.append_array(f.open_waits())
			sweep_waits.append_array(f.waits_sweep)
			for st: Dictionary in f.strokes:
				starves.append(float(st["starve"]))
			offs.append(f.max_off_paint)
			ends.append(f.t)
			loc_n += int(sm["local"]["n"])
			loc_swept += int(sm["local"]["swept"])
			if not f.faults.is_empty():
				faulty += 1
			if OS.has_environment("O041_ROWS") or (not f.faults.is_empty() and OS.has_environment("O041_FAULTS")):
				print("[o041row] %s seed %d team %s %s" % [m, s, str(f.get_meta("team")), str(sm)])
			if OS.has_environment("O041_FAULTS"):
				for line: String in f.faults.slice(0, 6):
					print("[o041fault] %s seed %d %s" % [m, s, line])
			f.crew.free()
		waits.sort()
		sweep_waits.sort()
		starves.sort()
		offs.sort()
		ends.sort()
		print("[o041] %s runs %d faulty %d cues %d completions %d | wait n %d p50 %.1f p95 %.1f max %.1f | while-sweeping n %d p50 %.1f p95 %.1f max %.1f | starve(spare cleaner) p50 %.1f p95 %.1f max %.1f | off-paint per run p50 %.1f p95 %.1f max %.1f | run end p50 %.0f p95 %.0f | local %d/%d swept" % [
			m, runs, faulty, cues, comps, waits.size(), _q(waits, 0.5), _q(waits, 0.95), _q(waits, 1.0),
			sweep_waits.size(), _q(sweep_waits, 0.5), _q(sweep_waits, 0.95), _q(sweep_waits, 1.0), _q(starves, 0.5), _q(starves, 0.95), _q(starves, 1.0), _q(offs, 0.5), _q(offs, 0.95), _q(offs, 1.0), _q(ends, 0.5), _q(ends, 0.95), loc_swept, loc_n])
	pass_test("measured")


static func _q(a: Array[float], q: float) -> float:
	if a.is_empty():
		return 0.0
	return a[clampi(int(ceil(q * a.size())) - 1, 0, a.size() - 1)]
