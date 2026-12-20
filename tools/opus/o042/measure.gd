extends GutTest
## O042 sweep. Not part of the suite:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o042/measure.gd -gexit
## Env: O042_SEEDS (12 per case), O042_ROWS=1, O042_LIMIT_S (240), O042_KINDS, O042_WHERE, O042_NEAR (both|near|far).

const Probe := preload("res://tools/opus/o042/build_probe.gd")


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func test_measure() -> void:
	var gt := Probe.new_grid()
	var seeds := int(env("O042_SEEDS", "12"))
	var limit := float(env("O042_LIMIT_S", "240"))
	var kinds := env("O042_KINDS", "cleaner,hauler,loaded").split(",")
	var wheres := env("O042_WHERE", "path,dest,on_bot").split(",")
	var nears: Array = [true, false]
	if env("O042_NEAR", "both") == "near":
		nears = [true]
	elif env("O042_NEAR", "both") == "far":
		nears = [false]
	for k: String in kinds:
		for w: String in wheres:
			for nr: bool in nears:
				var n := 0
				var done := 0
				var worst_in := 0.0
				var in_runs := 0
				var promote := 0
				var lost := 0.0
				var late: Array[float] = []
				var far_in := 0
				var stuck_in := 0
				var ctrl_in := 0
				var ctrl_n := 0
				for s: int in range(1, seeds + 1):
					var p := Probe.new()
					p.build(gt[0], gt[1], self, s * 7717 + k.hash() + w.hash(), k, nr, w, OS.has_environment("O042_FIXED"))
					var after := p.rng.randf_range(2.0, 12.0)
					p.run(limit, after)
					var r := p.row()
					n += 1
					if float(r["done_t"]) >= 0.0:
						done += 1
						late.append(float(r["done_t"]))
					if float(r["inside_s"]) > 0.5:
						in_runs += 1
					worst_in = maxf(worst_in, float(r["inside_s"]))
					if bool(r["promote_in"]):
						promote += 1
						if float(r["promote_out_s"]) < 0.0:
							stuck_in += 1
					if float(r["far_in_s"]) > 0.0:
						far_in += 1
					lost = maxf(lost, absf(float(r["lost_value"])))
					if OS.has_environment("O042_ROWS"):
						print("[o042row] seed %d %s" % [s, str(r)])
					if OS.has_environment("O042_CONTROL") and not p.circles.is_empty():
						var q := Probe.new()
						q.build(gt[0], gt[1], self, s * 7717 + k.hash() + w.hash(), k, nr, w, OS.has_environment("O042_FIXED"))
						q.preset = p.circles.duplicate(true)
						q.run(limit, 1e9)
						var rq := q.row()
						if float(rq["inside_s"]) > 0.5:
							ctrl_in += 1
						ctrl_n += 1
						q.world.free()
					p.world.free()
				late.sort()
				print("[o042] %s %s %s: done %d/%d (median %.1f s, max %.1f s) | body in a wall >0.5 s: %d runs, worst %.1f s | far record in a wall: %d | promoted inside: %d (still inside after 20 s: %d) | control (same buildings from the start) in a wall: %d/%d | value lost max %.2f" % [
					k, w, "near" if nr else "far", done, n, late[late.size() / 2] if not late.is_empty() else -1.0,
					late[-1] if not late.is_empty() else -1.0, in_runs, worst_in, far_in, promote, stuck_in, ctrl_in, ctrl_n, lost])
	pass_test("measured")
