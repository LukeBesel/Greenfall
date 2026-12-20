extends GutTest
## [C241] Timing of the harness itself (how long one settle and one poll take in fake gated mode).
const Lab := preload("res://tools/claude2/c241/lab.gd")


func test_time() -> void:
	var w: Dictionary = Lab.world(7, 97)
	var home: Vector3 = Lab.home_dir(w)
	for script: Script in [Lab.Probe, Lab.Budgeted]:
		var s: SphereStreamer = Lab.streamer(self, w, 1, script)
		var t: RefCounted = s.get("tally")
		var t0: int = Time.get_ticks_msec()
		Lab.clear_history(s, w, home)
		print("clear ms %d" % (Time.get_ticks_msec() - t0))
		for alt: float in [30.0, 400.0, 1400.0]:
			t0 = Time.get_ticks_msec()
			Lab.view(s, w, home, alt)
			var f: int = t.run_until_idle(s)
			print("alt %.0f settle frames %d ms %d | %s" % [alt, f, Time.get_ticks_msec() - t0, t.row()])
			t0 = Time.get_ticks_msec()
			for i: int in 5:
				Lab.view(s, w, Lab.orbit_dir(home, float(i) * 20.0 / w.grid.radius_m), alt)
				t.poll(s, 9)
			print("  5 polls ms %d" % (Time.get_ticks_msec() - t0))
		s.free()
	pass_test("timed")
