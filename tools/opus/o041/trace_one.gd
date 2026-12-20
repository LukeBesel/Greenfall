extends GutTest
## Trace one O041 run: O041_TRACE="mix,seed,cell" prints the unit states each 60 s and what claim_dirty answers.
const Fuzz := preload("res://tools/opus/o041/order_fuzz.gd")
const Measure := preload("res://tools/opus/o041/measure.gd")

func test_trace() -> void:
	var parts := OS.get_environment("O041_TRACE").split(",")
	var m := parts[0]
	var s := int(parts[1])
	var cell := int(parts[2])
	var g := Fuzz.new_grid()
	var r := RandomNumberGenerator.new()
	r.seed = s * 104729 + m.hash()
	var team := Fuzz.random_team(r)
	var f := Fuzz.new()
	var crew := f.build(g, s * 31 + m.length(), team["team"], int(team["haulers"]), int(team["limit"]))
	add_child(crew)
	f.plan(12, 900.0, Measure.MIXES[m])
	print("[trace] ops ", f.ops)
	print("[trace] cell %d dist %.1f m from hub; lim %.1f" % [cell, g.distance_m(cell, Fuzz.HUB), (Fuzz.RINGS + 0.5) * 17.35])
	var next := 0.0
	while f.t < 4000.0:
		f.tick()
		if f.t >= next:
			next += 60.0
			var z: Dictionary = crew.zones.get("clean", {})
			var line := "[trace] t=%.0f painted %d has_cell %s dirty %s claimed %s skip %s |" % [f.t, z.size(), z.has(cell), crew.cells.is_dirty(cell), crew._claimed.get(cell, "-"), crew._skip.get(cell, "-")]
			for u: Dictionary in crew.units:
				line += " %s:%s job=%d cell=%d idle=%s called=%s sweep=%s stay=%s ord=%s" % [u.name, u.mode, int(u.job), crew.unit_cell(u), str(u.get("idle", "")), str(u.get("called", false)), u.has("sweep_near"), u.get("stay_at", -1), z.has(int(u.job))]
			print(line)
		if f.finished():
			break
	for st: Dictionary in f.strokes:
		print("[trace] stroke t=%.0f cells %s attended %.0f starve %.0f sweeping %s" % [st.t, str(st.cells), st.attended, st.starve, st.sweeping])
	pass_test("traced")
