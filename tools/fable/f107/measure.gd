extends GutTest
## F107 numbers. Not part of the suite:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f107/measure.gd -gexit
## Environment: F107_SEEDS (default 20), F107_ROWS=1 for a line per run.

const Probe := preload("res://tools/fable/f107/inject_probe.gd")
const Base := preload("res://tools/fable/f106/wait_probe.gd")
const Stats := preload("res://tools/fable/f106/stats.gd")
const OFFSETS: Array[int] = [1, 2, 24, 60, 600, 3000]


static func layout_for(kind: String, s: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = s * 104729 + kind.hash()
	var l := Base.random_layout(rng, kind == "mixed", false)
	l["islands"] = []
	l["near"] = mini(int(l["near"]), (l["crew"] as Array).size())
	return l


func test_measure() -> void:
	var g := Base.new_grid()
	var seeds := int(OS.get_environment("F107_SEEDS")) if OS.has_environment("F107_SEEDS") else 20
	for kind: String in ["same", "mixed"]:
		for off: int in OFFSETS:
			for pol: String in ["head", "select"]:
				var claim: Array[float] = []
				var arrive: Array[float] = []
				var done: Array[float] = []
				var extra: Array[float] = []
				var fin := 0
				var leftst := 0
				var dropped := 0
				var started := 0
				var back := 0
				var cleaners := 0
				var over := 0
				var n := 0
				for s: int in range(1, seeds + 1):
					var layout := layout_for(kind, s)
					var p := Probe.new()
					var crew := p.build(g, pol, s, layout)
					add_child(crew)
					var rng := RandomNumberGenerator.new()
					rng.seed = s * 31 + off
					if p.run(off, rng.randi_range(2, 8), rng.randi_range(1, 3), rng):
						n += 1
						claim.append(p.claim_s)
						arrive.append(p.arrive_s)
						done.append(p.done_s)
						extra.append(p.answer_extra_s)
						if p.policy:
							fin += p.policy.finished_first
							leftst += p.policy.left_started
						dropped += p.dropped
						started += p.dropped_started
						back += p.went_back
						cleaners += (layout["crew"] as Array).size()
						if p.claim_s > p.promised_s + 2.0 * Probe.FRAME + 0.25:
							over += 1
						if OS.has_environment("F107_ROWS"):
							print("[f107row] %s off %d seed %d %s crew %d order %s claim %.3f arrive %.1f done %.1f dropped %d started %d back %d answer %s extra %.1f promised %.1f" % [
								kind, off, s, pol, (layout["crew"] as Array).size(), str(p.order), p.claim_s, p.arrive_s, p.done_s,
								p.dropped, p.dropped_started, p.went_back, p.answer_state, p.answer_extra_s, p.promised_s])
					crew.free()
				print("[f107] %s +%d frames %s: runs %d | order to answerer under way s: p50 %.3f p95 %.3f max %.3f | to first scoop s: p50 %.1f p95 %.1f | order done s: p50 %.0f p95 %.0f | cleaners that dropped their tile %d of %d (started tiles %d, walked back %d) | answerer's extra travel s: p50 %.1f p95 %.1f max %.1f | answerers that finished a started tile first %d, left one %d | later than promised %d" % [
					kind, off, pol, n, Stats.pct(claim, 0.5), Stats.pct(claim, 0.95), Stats.pct(claim, 1.0), Stats.pct(arrive, 0.5), Stats.pct(arrive, 0.95),
					Stats.pct(done, 0.5), Stats.pct(done, 0.95), dropped, cleaners, started, back,
					Stats.pct(extra, 0.5), Stats.pct(extra, 0.95), Stats.pct(extra, 1.0), fin, leftst, over])
	pass_test("measured")
