extends "res://tools/opus/o056/bench.gd"
## [O056] Where the painted-zone loop of CommandOverlay._draw spends its time (replica with counters,
## real _hex / in_signal / zone_cell_done), and whether a painted hex beyond the survey reach
## (command_height * 2.5 + 42 m) ever passes the on-screen test.

func test_bench() -> void:
	pass


func test_split() -> void:
	var home := _g.cell_at(Vector3(0.3, 0.8, 0.5).normalized())
	for n: int in [8000, 30000]:
		for h: float in [30.0, 70.0, 400.0, 1600.0]:
			var sc := _scene(_sites(home, 10), 10, 5, 4)
			_paint(sc, n, true)
			sc.cmd.cam.command_height = h
			_place(sc.camera, sc.crew.surface, _g.centers[home], h)
			await get_tree().process_frame
			sc.cmd.refresh_signal(1.0)
			var ov: TimedOverlay = sc.ov
			var cmd: TimedCommand = sc.cmd
			var crew: SphereCrew = sc.crew
			var reach := h * 2.5 + 42.0
			var lim := cos(reach / _g.radius_m)
			var f: Vector3 = _g.centers[home]
			var pad := Rect2(Vector2(-80, -80), ov.size + Vector2(160, 160))
			var t := Time.get_ticks_usec()
			var examined := 0
			var hexed := 0
			var drawn := 0
			var beyond := 0
			var t_hex := 0
			for c: int in crew.zones["clean"]:
				if not cmd.in_signal(c):
					continue
				if crew.zone_cell_done("clean", c):
					continue
				examined += 1
				var t1 := Time.get_ticks_usec()
				var poly: PackedVector2Array = ov._hex(sc.camera, crew.surface, c)
				t_hex += Time.get_ticks_usec() - t1
				hexed += 1
				if poly.size() < 3 or not pad.has_point(poly[0]):
					continue
				drawn += 1
				if _g.centers[c].dot(f) < lim:
					beyond += 1
			var total := Time.get_ticks_usec() - t
			_log("paint %d h %d m: examined %d, _hex %d (%.1f ms), on screen %d (cap 900), on screen beyond reach %d, loop %.1f ms (uncapped)" % [n, h, examined, hexed, t_hex / 1000.0, drawn, beyond, total / 1000.0])
	assert_true(true)
