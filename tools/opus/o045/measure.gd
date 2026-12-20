extends GutTest
## O045 sweep. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o045/measure.gd -gexit
## Env: O045_SEEDS (8), O045_FIRST (1), O045_LIMIT_S (3600), O045_LOG=1 print notable picks and drops,
## O045_FIXED=1 runs systems/opus/o045/o045_crew.gd (closest water to its base first).

const Probe := preload("res://tools/opus/o045/coast_probe.gd")


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func test_measure() -> void:
	for s: int in range(int(env("O045_FIRST", "1")), int(env("O045_FIRST", "1")) + int(env("O045_SEEDS", "8"))):
		var p := Probe.new()
		var t0 := Time.get_ticks_msec()
		p.build(self, s, env("O045_FIXED", "0") == "1")
		p.run(float(env("O045_LIMIT_S", "3600")))
		var row := p.row()
		row["seed"] = s
		row["ms"] = Time.get_ticks_msec() - t0
		print("O045ROW ", JSON.stringify(row))
		if env("O045_LOG", "0") == "1":
			for x: String in p.log_lines:
				print("O045L ", s, " ", x)
		p.finish()
	assert_true(true)
