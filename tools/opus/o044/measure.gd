extends GutTest
## O044 sweep. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o044/measure.gd -gexit
## Env: O044_SEEDS (12), O044_FIRST (1), O044_POLICIES (head,outward), O044_BAND (2), O044_LIMIT_S (5400),
## O044_LOG=1 print far picks,
## O044_REPAIRED=1 starts with the bridge repaired (both banks open), O044_LOCAL=1 sets wend_local_route (a new landing: Bellford's preferred-bank search runs until west_needed).

const Probe := preload("res://tools/opus/o044/early_probe.gd")


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func test_measure() -> void:
	var seeds := int(env("O044_SEEDS", "12"))
	var first := int(env("O044_FIRST", "1"))
	var limit := float(env("O044_LIMIT_S", "5400"))
	var band := int(env("O044_BAND", "2"))
	for s: int in range(first, first + seeds):
		for pol: String in env("O044_POLICIES", "head,outward").split(","):
			var p := Probe.new()
			var t0 := Time.get_ticks_msec()
			p.build(self, s, pol, band)
			p.run(limit)
			var row := p.row()
			row["seed"] = s
			row["band"] = band
			row["ms"] = Time.get_ticks_msec() - t0
			print("O044ROW ", JSON.stringify(row))
			if env("O044_LOG", "0") == "1":
				for x: String in p.picks_log:
					print("O044F ", s, " ", pol, " ", x)
			p.finish()
	assert_true(true)
