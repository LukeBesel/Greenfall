extends GutTest
## O049 reach scan over every hub of the real planet. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o049/scan.gd -gexit
## Env: O049_LIM (286, a 16-ring yard), O049_SPEED (4.6), O049_REACT (10), O049_HUBS (all).

const Fixture := preload("res://tools/opus/o049/bank_fixture.gd")
const Scan := preload("res://tools/opus/o049/reach_scan.gd")


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func test_scan() -> void:
	var flags := GameState.flags
	GameState.flags = {}
	var fx := Fixture.new()
	fx.build(self)
	var crew := fx.crew(self)
	var s := Scan.new()
	s.crew = crew
	s.speed = float(env("O049_SPEED", "4.6"))
	s.react = float(env("O049_REACT", "10"))
	var lim := float(env("O049_LIM", "286"))
	var hubs: Array = Array(fx.globe.planet.hubs)
	var n := int(env("O049_HUBS", str(hubs.size())))
	for i: int in mini(n, hubs.size()):
		var passes: Array = [false, true] if i == 0 else [false]
		for fixed: bool in passes:
			if i == 0:
				GameState.flags[Bellford.FLAG_FIXED] = fixed
				fx.town.bridge.set_fixed(fixed, false)
			s.deck = fixed
			var t0 := Time.get_ticks_msec()
			var r := s.scan_hub(int(hubs[i]), lim)
			r["index"] = i
			r["bridge"] = fixed
			r["ms"] = Time.get_ticks_msec() - t0
			print("O049SCAN ", JSON.stringify(r))
	crew.free()
	fx.free_all()
	GameState.flags = flags
	assert_true(true)
