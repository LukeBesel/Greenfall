extends GutTest
## O245 delivery sweep. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o245/measure.gd -gexit
## Env: O245_SEEDS (4), O245_FIRST (1), O245_LIMIT_S (3600), O245_BAYS (6), O245_LOG=1 one line per delivery.

const Probe := preload("res://tools/opus/o245/delivery_probe.gd")


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func test_measure() -> void:
	for s: int in range(int(env("O245_FIRST", "1")), int(env("O245_FIRST", "1")) + int(env("O245_SEEDS", "4"))):
		var p := Probe.new()
		var t0 := Time.get_ticks_msec()
		p.build(self, s, int(env("O245_BAYS", "6")))
		p.run(float(env("O245_LIMIT_S", "3600")))
		var row := p.row()
		row["seed"] = s
		row["ms"] = Time.get_ticks_msec() - t0
		print("O245ROW ", JSON.stringify(row))
		if env("O245_LOG", "0") == "1":
			for d: Dictionary in p.deliveries:
				print("O245D ", s, " ", JSON.stringify(d))
		p.finish()
	assert_true(true)
