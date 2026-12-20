extends GutTest
const Motor := preload("res://tools/opus/o059/motor_rates.gd")

func test_explore() -> void:
	for fixed: bool in [false, true]:
		var m := Motor.new()
		m.open(self, 1840.0, fixed)
		for h: float in [0.5, 0.6, 0.65, 0.7, 0.75, 0.8, 0.85]:
			m.add_crate(h)
			await get_tree().physics_frame
			await get_tree().physics_frame
			for hz: float in [15.0, 30.0, 60.0, 120.0]:
				var best := {}
				var ok_n := 0
				for i: int in 9:
					var r := m.crate_hop(1.0 / hz, 0.4 + 0.15 * i)
					if r["on_top"]:
						ok_n += 1
						best = r
				print("[o059c] fixed=%s h=%.2f hz=%d on_top_timings=%d/9 %s" % [fixed, h, int(hz), ok_n, JSON.stringify(best)])
		m.close()
	pass_test("explored")
