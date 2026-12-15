extends GutTest
## F125 follow-up table: how many hexes Lift I finishes for each ring radius.
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f125/band_measure.gd -gexit

const World := preload("res://systems/fable/f121/real_world.gd")
const Audit := preload("res://systems/fable/f125/lift_audit.gd")
const Band := preload("res://systems/fable/f125/lift_band.gd")


func test_ring_by_radius() -> void:
	for radius: float in [50.0, 60.0, 70.0, 80.0, 90.0, 100.0, 120.0, 150.0]:
		var w := World.build(self, true)
		var f: SphereField = w.globe.field
		var pad: int = int(w.sm.sites[0]["cell"])
		var ring := Band.cells(f, pad, radius)
		var west: Dictionary = {}
		for h: int in w.town.west_cells:
			west[h] = true
		var lift0 := 0
		for h: int in w.town.west_cells:
			if f.grid.distance_m(h, pad) <= 200.0:
				if f.materialized[h] == 0:
					f.materialize(h)
				if Pace.hex_clearable(f, h, 0):
					lift0 += 1
		var swapped := Band.apply(f, ring)
		var in_ring := 0
		var done1 := 0
		for h: int in w.town.west_cells:
			if f.grid.distance_m(h, pad) > 200.0:
				continue
			if ring.has(h):
				in_ring += 1
			if bool(Audit.solo_clean(f, h, 1).clean):
				done1 += 1
		print("[f125b] ring to %3.0f m: %3d ring hexes (%3d on the West Bank), %4d large pieces swapped; Lift 0 can finish %d, Lift I finishes %d West Bank hexes" % [
			radius, ring.size(), in_ring, swapped, lift0, done1])
		w.free_all()
	pass_test("measured")
