extends GutTest
## O041_TRACE="mix,seed": every tick where a stroke starves, log once per 20 s who is spare and why.
const Fuzz := preload("res://tools/opus/o041/order_fuzz.gd")
const Measure := preload("res://tools/opus/o041/measure.gd")

func test_trace() -> void:
	var parts := OS.get_environment("O041_TRACE").split(",")
	var m := parts[0]
	var s := int(parts[1])
	var g := Fuzz.new_grid()
	var r := RandomNumberGenerator.new()
	r.seed = s * 104729 + m.hash()
	var team := Fuzz.random_team(r)
	var f := Fuzz.new()
	var crew := f.build(g, s * 31 + m.length(), team["team"], int(team["haulers"]), int(team["limit"]))
	add_child(crew)
	f.plan(12, 900.0, Measure.MIXES[m])
	var last := -100.0
	while f.t < 4000.0 and not f.finished():
		var before := {}
		for st: Dictionary in f.strokes:
			before[st] = float(st["starve"])
		f.tick()
		var starving := false
		for st: Dictionary in f.strokes:
			if float(st["starve"]) > float(before.get(st, 0.0)) and float(st["starve"]) > 100.0:
				starving = true
		if starving and f.t - last >= 20.0:
			last = f.t
			var z: Dictionary = crew.zones.get("clean", {})
			var line := "[st] t=%.0f open paint %s |" % [f.t, crew._open_paint(z)]
			for u: Dictionary in crew.units:
				if str(u.role) != "clean" or z.has(int(u.job)):
					continue
				line += " %s:%s job=%d called=%s sweep=%s stay=%s sweep_t=%s idle=%s carry=%d hop=%.1f" % [u.name, u.mode, int(u.job), u.get("called", false), u.has("sweep_near"), u.get("stay_at", -1), str(u.get("sweep_t", "-")), str(u.get("idle", "")), (u.carry as Array).size(), float(u.hopper)]
			print(line)
	pass_test("traced")
