extends GutTest
## F106 numbers. Not part of the suite. Run on any commit that has the probe:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f106/measure.gd -gexit
## Environment: F106_SEEDS (default 24), F106_FIRST (default 1), F106_KIND (lone|same|mixed|all),
## F106_POLICIES (comma list), F106_LIMIT_S (default 5400), F106_ROWS=1 prints one line per run.

const Probe := preload("res://tools/fable/f106/wait_probe.gd")
const Stats := preload("res://tools/fable/f106/stats.gd")


func test_measure() -> void:
	var g := Probe.new_grid()
	var seeds := int(OS.get_environment("F106_SEEDS")) if OS.has_environment("F106_SEEDS") else 24
	var first := int(OS.get_environment("F106_FIRST")) if OS.has_environment("F106_FIRST") else 1
	var kind := OS.get_environment("F106_KIND") if OS.has_environment("F106_KIND") else "all"
	var limit := float(OS.get_environment("F106_LIMIT_S")) if OS.has_environment("F106_LIMIT_S") else 5400.0
	var policies := PackedStringArray(["sweep_all", "head", "orders_first", "bounded"])
	if OS.has_environment("F106_POLICIES"):
		policies = OS.get_environment("F106_POLICIES").split(",")
	var kinds := ["lone", "same", "mixed"] if kind == "all" else [kind]
	for k: String in kinds:
		var stats := {}
		for pol: String in policies:
			stats[pol] = Stats.new()
		for s: int in range(first, first + seeds):
			var rng := RandomNumberGenerator.new()
			rng.seed = s * 7919 + k.hash()
			var layout := Probe.random_layout(rng, k == "mixed", k == "lone")
			for pol: String in policies:
				var p := Probe.new()
				var crew := p.build(g, pol, s)
				add_child(crew)
				p.lay_out(layout)
				p.run(limit)
				var r := p.row()
				(stats[pol] as Stats).add(r, limit)
				if OS.has_environment("F106_ROWS"):
					print("[f106row] %s seed %d %s crew %d near %d islands %s close %.0f wait %s done %s near_clean %.0f transit %.0f/%.0f cells %d" % [
						k, s, pol, layout["crew"].size(), layout["near"], str(layout["islands"]), r["close_t"], str(r["wait"]), str(r["done"]),
						r["near_clean"], r["transit_to_orders_m"], r["transit_m"], r["cells"]])
				crew.free()
		for pol: String in policies:
			print("[f106] %s %s: %s" % [k, pol, (stats[pol] as Stats).line()])
	pass_test("measured")
