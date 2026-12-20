extends GutTest
## O151 trace: O151_TRACE="every,seed": every 60 s, where each cleaner works (ring from the hub),
## what it does, and whether any order is open. Shows why local ground waits while orders keep coming.
const Fuzz := preload("res://tools/opus/o151/order_fuzz.gd")

func test_trace() -> void:
	var parts := OS.get_environment("O151_TRACE").split(",")
	var every := float(parts[0])
	var s := int(parts[1])
	var g := Fuzz.new_grid()
	var r := RandomNumberGenerator.new()
	r.seed = s * 7919 + 151
	var team := Fuzz.random_team(r)
	var f := Fuzz.new()
	var crew := f.build(g, s * 31 + 151, team["team"], int(team["haulers"]), int(team["limit"]), OS.has_environment("O151_FIXED"))
	add_child(crew)
	for i: int in int(3600.0 / every):
		f.ops.append({"t": i * every + r.randf_range(0.0, every * 0.5), "kind": "far", "size": r.randi_range(1, 4), "r": r.randi()})
	var next := 0.0
	var open_s := 0.0
	var idle_far_s := 0.0
	while f.t < 3600.0:
		f.tick()
		var open := false
		for c: int in f.painted:
			if crew.cells.is_dirty(c):
				open = true
		if not open:
			open_s += Fuzz.STEP_S
		if f.t >= next:
			next += 300.0
			var line := "[tr] t=%.0f paint_open=%s local_dirty=%d |" % [f.t, open, f.local_dirty()]
			for u: Dictionary in crew.units:
				if str(u.role) != "clean":
					continue
				var at: int = crew.unit_cell(u)
				var job := int(u.job)
				line += " %s %s ring=%.1f job_ring=%s sweep=%s stay=%s" % [u.name, u.mode, g.distance_m(at, Fuzz.HUB) / 17.35, ("%.1f" % (g.distance_m(job, Fuzz.HUB) / 17.35)) if job >= 0 else "-", u.has("sweep_near"), u.get("stay_at", -1)]
			print(line)
	print("[tr] seconds with no order open: %.0f of 3600" % open_s)
	pass_test("traced")
