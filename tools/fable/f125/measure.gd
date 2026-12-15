extends GutTest
## F125 numbers for the report. Not part of the suite (about 4 minutes):
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f125/measure.gd -gexit
## Lumi alone, at each Lift Strength, takes everything he can from every hex of both banks on the
## real ground: how many hexes finish, how many end stuck under the clean line, and how near the
## clean line the stuck ones stop.

const World := preload("res://systems/fable/f121/real_world.gd")
const Audit := preload("res://systems/fable/f125/lift_audit.gd")


func test_banks_by_lift() -> void:
	for lift: int in [0, 1, 2]:
		var w := World.build(self, true)
		var f: SphereField = w.globe.field
		var pad: int = int(w.sm.sites[0]["cell"])
		var home: Dictionary = {}
		for c: int in w.sm.regions[0]:
			home[c] = true
		var t0 := Time.get_ticks_msec()
		for bank: String in ["west", "east"]:
			var list: PackedInt32Array = w.town.west_cells if bank == "west" else w.town.east_cells
			var clean := 0
			var stuck := 0
			var stuck_home := 0
			var near := 0     # stuck at 90% or more: "it says 94%"
			var lowest := 1.0
			var nearest_m := INF
			var need1 := 0
			for h: int in list:
				var r := Audit.solo_clean(f, h, lift)
				if bool(r.clean):
					clean += 1
					continue
				if Audit.stuck(f, h, lift):
					stuck += 1
					if home.has(h):
						stuck_home += 1
					if float(r.removed) >= 0.9:
						near += 1
					lowest = minf(lowest, float(r.removed))
					nearest_m = minf(nearest_m, f.grid.distance_m(h, pad))
					if Audit.need(f, h, lift) == lift + 1:
						need1 += 1
			print("[f125] Lift %d, %s bank: %d of %d hexes finish (%.1f%%); %d stuck (%d of them in the home survey), %d stuck at 90%% or more, lowest stop %.0f%%, nearest stuck hex %.0f m from the pad, %d need only the next Lift level" % [
				lift, bank, clean, list.size(), 100.0 * clean / list.size(), stuck, stuck_home, near, lowest * 100.0, nearest_m, need1])
		print("[f125]   (%d s)" % ((Time.get_ticks_msec() - t0) / 1000))
		w.free_all()
	pass_test("measured")
