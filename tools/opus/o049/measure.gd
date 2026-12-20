extends GutTest
## O049 sweep. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o049/measure.gd -gexit
## Env: O049_SEEDS (8), O049_FIRST (1), O049_POLICIES (off,help,ignore,leave), O049_LIMIT_S (7200),
## O049_REPAIRED=1 bridge already repaired, O049_LUMI_EAST=1 Lumi starts on the east bank, O049_SPEED Lumi m/s (4.6 walking), O049_LOG=1 one line per call.

const Probe := preload("res://tools/opus/o049/rescue_probe.gd")


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func test_measure() -> void:
	var seeds := int(env("O049_SEEDS", "8"))
	var first := int(env("O049_FIRST", "1"))
	var limit := float(env("O049_LIMIT_S", "7200"))
	for s: int in range(first, first + seeds):
		for pol: String in env("O049_POLICIES", "off,help,ignore,leave").split(","):
			var p := Probe.new()
			var t0 := Time.get_ticks_msec()
			p.build(self, s, pol)
			p.run(limit)
			var row := p.row()
			row["seed"] = s
			row["ms"] = Time.get_ticks_msec() - t0
			print("O049ROW ", JSON.stringify(row))
			if env("O049_LOG", "0") == "1":
				for k: Dictionary in p.calls:
					print("O049C ", s, " ", pol, " ", JSON.stringify(k))
			p.finish()
	assert_true(true)
