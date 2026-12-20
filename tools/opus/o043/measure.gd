extends GutTest
## O043 sweep. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o043/measure.gd -gexit
## Env: O043_SEEDS (12), O043_FIRST (1), O043_NEAR (0|1|both), O043_AFTER_S (2400), O043_OPS (14),
## O043_MIX (goals|all), O043_ROWS=1 one line per run, O043_FIXED=1 systems/opus/o043/o043_crew.gd,, O043_LOG=1 print crossings, stalls and ops.

const Fuzz := preload("res://tools/opus/o043/bridge_fuzz.gd")

const MIXES := {
	"goals": {"paint_w": 3.0, "paint_e": 3.0, "one_w": 1.5, "one_e": 1.5, "erase": 1.5, "erase_all": 0.5, "count": 1.0, "shares": 1.0},
	"all": {"paint_w": 3.0, "paint_e": 3.0, "one_w": 1.5, "one_e": 1.5, "erase": 1.5, "erase_all": 0.5, "count": 1.0, "shares": 1.0,
		"hire": 1.0, "lumi": 1.0, "reload": 1.5},
}


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func test_measure() -> void:
	var seeds := int(env("O043_SEEDS", "12"))
	var first := int(env("O043_FIRST", "1"))
	var after := float(env("O043_AFTER_S", "6000"))
	var n_ops := int(env("O043_OPS", "14"))
	var near_mode := env("O043_NEAR", "0")
	var mix_name := env("O043_MIX", "all")
	var rows := env("O043_ROWS", "0") == "1"
	var log := env("O043_LOG", "0") == "1"
	var nears: Array = [false, true] if near_mode == "both" else [near_mode == "1"]
	var tot := {}
	for nr: bool in nears:
		for s: int in range(first, first + seeds):
			var r := RandomNumberGenerator.new()
			r.seed = s * 7919 + (1 if nr else 0)
			var cleaners := r.randi_range(1, 5)
			var haulers := r.randi_range(0, 2)
			var tier := r.randi_range(0, 3)
			var at := r.randf_range(90.0, 700.0)
			var f := Fuzz.new()
			var t0 := Time.get_ticks_msec()
			f.build(self, s, cleaners, haulers, tier, nr, 18, 18, env("O043_FIXED", "0") == "1")
			f.plan(n_ops, at, 400.0, MIXES[mix_name])
			var tr := env("O043_TRACE", "").split(":")
			if tr.size() == 4 and int(tr[0]) == s:
				f.trace_name = tr[1]
				f.trace_from = float(tr[2])
				f.trace_to = float(tr[3])
			f.run(after)
			var row := f.row()
			row["seed"] = s
			row["team"] = "%dc%dh mk%d" % [cleaners, haulers, tier + 1]
			row["ms"] = Time.get_ticks_msec() - t0
			if rows:
				print("O043ROW ", JSON.stringify(row))
			if log or row["cross_broken"] > 0 or row["cross_wet"] > 0 or row["stalled"]:
				for x: String in f.crossings_broken:
					print("O043X broken ", s, " ", x)
				for x: String in f.crossings_wet.slice(0, 6):
					print("O043X wet ", s, " ", x)
				for x: String in f.notes:
					print("O043N ", s, " ", x)
			if log or float(row["wet_max_s"]) > 0.0:
				for x: String in f.wet_events:
					print("O043W ", s, " ", x)
			if log or row["stalled"]:
					for x: String in f.op_log:
						print("O043OP ", s, " ", x)
			for x: String in f.trace:
				print("O043T ", s, " ", x)
			for k: String in ["cross_broken", "cross_wet", "cross_deck", "east_jobs"]:
				tot[k] = int(tot.get(k, 0)) + int(row[k])
			tot["runs"] = int(tot.get("runs", 0)) + 1
			tot["stalls"] = int(tot.get("stalls", 0)) + (1 if row["stalled"] else 0)
			tot["unfinished"] = int(tot.get("unfinished", 0)) + (1 if row["done_t"] < 0.0 else 0)
			tot["wet_max"] = maxf(float(tot.get("wet_max", 0.0)), float(row["wet_max_s"]))
			tot["nopath_after_max"] = maxf(float(tot.get("nopath_after_max", 0.0)), float(row["nopath_after"]))
			f.finish(self)
	print("O043SUM ", JSON.stringify(tot))
	assert_true(true)
