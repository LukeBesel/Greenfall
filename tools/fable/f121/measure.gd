extends GutTest
## F121 numbers for the report. Not part of the suite. Run on any commit:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f121/measure.gd -gexit
## Prints [f121] lines: every yard's count on both grounds, the seams, and what SiteManager.grow()
## restores on different clocks against the band its reach passed.

const World := preload("res://systems/fable/f121/real_world.gd")
const Ledger := preload("res://systems/fable/f121/recovery_ledger.gd")
const Growth := preload("res://systems/fable/f121/outward_growth.gd")


func test_layouts() -> void:
	for new_game: bool in [true, false]:
		var w := World.build(self, new_game)
		var led: Ledger = Ledger.of_game(w.sm, w.town)
		print("[f121] ground %s: planet %s, differences %s" % ["new game" if new_game else "before the river", w.sm.planet_counts(), led.reconcile(w.sm, w.town)])
		for id: String in led.ids():
			print("[f121]   %s %s" % [id, led.counts(id)])
		var seams := led.seams()
		for k: String in seams:
			print("[f121]   seam %s: %d hexes" % [k, (seams[k] as PackedInt32Array).size()])
		print("[f121]   hexes shared by two yards: %d" % led.seams(["yard"]).size())
		w.free_all()
	pass_test("measured")


func test_growth_clocks() -> void:
	var w := World.build(self, true)
	var led: Ledger = Ledger.of_game(w.sm, w.town)
	var pad: int = int(w.sm.sites[0]["cell"])
	var r_in: float = float(SiteManager.REGION_RINGS) * 17.3
	for c: int in w.sm.regions[0]:
		if w.globe.cells.is_dirty(c):
			w.globe.cells.set_junk(c, 0.0)
			w.globe.cells.set_state(c, 1)
	var banks: Dictionary = {}
	for c: int in w.town.west_cells + w.town.east_cells:
		banks[c] = true
	for reach: float in [240.0, 900.0]:
		var band := Growth.swept(w.globe.grid, w.globe.cells, pad, r_in, 0.0, reach, w.sm._region_of)
		var in_banks := 0
		for c: int in band:
			if banks.has(c):
				in_banks += 1
		print("[f121] band to %.0f m: %d hexes, %d of them bank hexes" % [reach, band.size(), in_banks])
	var snap_j := w.globe.cells.junk.duplicate()
	var snap_s := w.globe.cells.state.duplicate()
	for dt: float in [0.5, 2.0, 2.1, 5.0, 30.0]:
		w.globe.cells.junk = snap_j.duplicate()
		w.globe.cells.state = snap_s.duplicate()
		w.sm.growth_m[0] = 0.0
		var west0 := led.counts("section:west").x
		var east0 := led.counts("section:east").x
		var n := 0
		var t := 0.0
		while t < 150.0 * 60.0:  # 150 min at full thrive: the whole 900 m
			n += w.sm.grow(dt)
			t += dt
		print("[f121] grow() every %.1f s for 150 min: reach %.0f m, restored %d, west +%d, east +%d" % [dt, w.sm.growth_m[0], n, led.counts("section:west").x - west0, led.counts("section:east").x - east0])
	w.free_all()
	pass_test("measured")
