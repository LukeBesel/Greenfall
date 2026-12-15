extends GutTest
## F108 search. Not part of the suite:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f108/measure.gd -gexit
## F108_TRACES (default 600), F108_LEN (default 30).

const Model := preload("res://tools/fable/f108/split_model.gd")


func _differs(g: SphereGrid, trace: Array, ledger: bool) -> bool:
	var m := Model.new()
	var crew := m.build(g, ledger)
	add_child(crew)
	var dirty := {}
	for c: int in g.cells_around(Model.HUB, 2):
		dirty[c] = true
	var got := m.run(trace)
	crew.free()
	return got != Model.expected(g, dirty, trace)


func test_search() -> void:
	var g := Model.new_grid()
	var n := int(OS.get_environment("F108_TRACES")) if OS.has_environment("F108_TRACES") else 600
	var length := int(OS.get_environment("F108_LEN")) if OS.has_environment("F108_LEN") else 30
	for mode: Array in [["base, no reload", false, false], ["base, with reload", false, true], ["ledger, with reload", true, true]]:
		var bad := 0
		var shortest: Array = []
		var kinds := {}
		for s: int in range(1, n + 1):
			var rng := RandomNumberGenerator.new()
			rng.seed = s
			var trace := Model.random_trace(g, rng, length, mode[2])
			if _differs(g, trace, mode[1]):
				bad += 1
				if bad <= 40:
					var small := Model.minimize(trace, func(t: Array) -> bool: return _differs(g, t, mode[1]))
					var shape := ""
					for ev: Array in small:
						shape += str(ev[0]) + (str(ev[1]) if str(ev[0]) == "reload" else "") + " "
					kinds[shape] = int(kinds.get(shape, 0)) + 1
					if shortest.is_empty() or small.size() < shortest.size():
						shortest = small
		print("[f108] %s: %d traces of %d events, %d differ from the model. Shortest: %s" % [mode[0], n, length, bad, str(shortest)])
		for shape: String in kinds:
			print("[f108]   shape x%d: %s" % [kinds[shape], shape])
	pass_test("searched")
