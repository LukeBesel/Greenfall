extends GutTest
## F178 numbers. Not part of the suite:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f178/measure.gd -gexit

const Probe := preload("res://systems/fable/f178/island_probe.gd")


func test_measure() -> void:
	var g := Probe.new_grid()
	for out: int in [5, 9, 15]:
		for rule: String in ["base", "reach"]:
			var p := Probe.new()
			var crew := p.build(g, rule, 178)
			add_child(crew)
			p.add_island(out, 3)
			p.paint_across(4, 2)
			for k: int in 2:
				crew.spawn("scoopie", 0, p.shore[k], Probe.HUB)
			var shore_t := -1.0
			var usec := Time.get_ticks_usec()
			while p.t < 3600.0:
				p.step(5.0)
				if shore_t < 0.0 and p.dirty_in(p.shore) == 0:
					shore_t = p.t
			usec = Time.get_ticks_usec() - usec
			var cleaned := 0
			for c: int in g.cell_count():
				if crew.cells.state[c] != 5 and not crew.cells.is_dirty(c):
					cleaned += 1
			var idle: Array = []
			for u: Dictionary in crew.units:
				idle.append("%s/%s/called=%s" % [u["mode"], u["idle"], crew.is_called(u)])
			print("[f178] island %2d rings (%.0f m, region %.0f m) %-5s shore clean at %4.0f s, finished cues %s, paint left %d of %d, open order %s, island dirty %d, no-path %d, %d tiles cleaned, %s, %.1f s wall" % [
				out, g.distance_m(p.island[0], Probe.HUB), crew.region_m(), rule, shore_t, str(p.finished), p.paint_left(), p.stroke.size(), p.open_order(), p.dirty_in(p.island), p.no_path, cleaned, str(idle), usec / 1e6])
			remove_child(crew)
			crew.free()
	pass_test("measured")
