extends GutTest
## F123 numbers for the report. Not part of the suite:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f123/measure.gd -gexit
## Random clean/dirty patterns over one hex's 19-hex window on the real grid: of the patterns the
## game admits at each min_area tier, how many have the hex on ground one hex wide.

const World := preload("res://systems/fable/f121/real_world.gd")
const Habitat := preload("res://systems/fable/f123/habitat.gd")


func test_window_patterns() -> void:
	var w := World.build(self, true)
	var grid := w.globe.grid
	var centre: int = w.sm.regions[4][500]
	var window: PackedInt32Array = grid.cells_around(centre, 2)
	var wide: PackedInt32Array = grid.cells_around(centre, 4)
	var mask: Dictionary = {}
	var counted := func(_c: int) -> bool: return true
	var clean := func(c: int) -> bool: return mask.has(c)
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	for density: float in [0.4, 0.55, 0.7, 0.85]:
		var admitted := {0.3: 0, 0.5: 0, 0.7: 0}
		var thin := {0.3: 0, 0.5: 0, 0.7: 0}
		var n := 20000
		for _k: int in n:
			mask.clear()
			mask[centre] = true
			for c: int in wide:
				if c != centre and rng.randf() < density:
					mask[c] = true
			var g: float = FaunaRules.area_share(centre, grid.neighbors, counted, clean)
			if g <= 0.0:
				continue
			var roomy: bool = Habitat.roomy(centre, grid.neighbors, counted, clean)
			for t: float in [0.3, 0.5, 0.7]:
				if g >= t:
					admitted[t] += 1
					if not roomy:
						thin[t] += 1
		print("[f123] %d random patterns, %.0f%% of the land clean: admitted at 30/50/70%% = %d/%d/%d, of them on one-hex-wide ground %d/%d/%d" % [
			n, density * 100.0, admitted[0.3], admitted[0.5], admitted[0.7], thin[0.3], thin[0.5], thin[0.7]])
	assert_eq(window.size(), 19)
	w.free_all()
	pass_test("measured")
