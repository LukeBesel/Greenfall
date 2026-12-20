extends GutTest
const Motor := preload("res://tools/opus/o059/motor_rates.gd")

func test_explore() -> void:
	var m := Motor.new()
	m.open(self, 1840.0, OS.has_environment("O059_FIXED"))
	var rates: Array = [15.0, 30.0, 60.0, 120.0]
	if OS.has_environment("O059_HZ"):
		rates = Array(OS.get_environment("O059_HZ").split(";")).map(func(x: String) -> float: return float(x))
	for hz: float in rates:
		var dt := 1.0 / hz
		for dist: float in [10.0, 60.0, 300.0]:
			for boost: bool in [false, true]:
				print("[o059m] hz=%d d=%d boost=%s %s" % [int(hz), int(dist), boost, JSON.stringify(m.reach(dist, 1.0, dt, boost))])
		for hs: float in [0.0, 1.0]:
			for walk: bool in [false, true]:
				print("[o059h] hz=%d hold=%.1f walk=%s %s" % [int(hz), hs, walk, JSON.stringify(m.hop(dt, hs, walk))])
	m.close()
	pass_test("explored")
