extends GutTest
## F124 numbers for the report. Not part of the suite:
## godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/fable/f124/measure.gd -gexit
## Per seed, round the start town (the home survey and both banks, plus the water among them):
## tiles by kind, floating trash out of Lumi's reach, and false green tiles after the home yard is
## cleaned by a crew and the outward greening runs for 150 minutes with Lumi standing on the bank.

const World := preload("res://systems/fable/f121/real_world.gd")
const Oracle := preload("res://systems/fable/f124/shore_oracle.gd")
const Scene := preload("res://tools/fable/f124/town_scene.gd")


func test_seeds() -> void:
	for seed_v: int in [4471, 7, 2025]:
		var w := World.build(self, true, seed_v)
		if w.town == null:
			print("[f124] seed %d: no river on this ground, skipped" % seed_v)
			w.free_all()
			continue
		var s := Scene.new(w)
		var c0 := Oracle.census(s.field, s.tiles)
		var sh := Oracle.shore(s.field, s.tiles)
		print("[f124] seed %d: %d tiles round the town: dry %d, aquatic %d, clear water %d, base ground %d; shore tiles: %d land, %d water" % [
			seed_v, s.tiles.size(), c0.dry, c0.aquatic, c0.water, c0.decor, sh.land.size(), sh.water.size()])
		for reach: float in [2.4, 4.4]:
			var fr := s.floating(reach)
			print("[f124]   floating trash at reach %.1f m: %d pieces on %d water tiles, %d out of reach from land (%.0f%%); water tiles that cannot be finished from land (over 5%% out of reach): %d" % [
				reach, fr.pieces, fr.tiles, fr.far, 100.0 * fr.far / maxf(1.0, fr.pieces), fr.stuck])
		s.crew_cleans_home()
		var c1 := Oracle.census(s.field, s.tiles)
		print("[f124]   after a crew cleans the home survey: green %d, false green %d" % [c1.green, c1.false_green])
		s.lumi_stands_on_bank(60.0)
		var restored := s.greening(150.0)
		var c2 := Oracle.census(s.field, s.tiles)
		var all_restored := Oracle.census(s.field, s.restored)
		print("[f124]   after 150 min of outward greening (%d tiles restored, %d of them round the town): green %d, false green %d (pieces %d, landmark %d, ledger %d); over every restored tile: false green %d of %d" % [
			restored, s.restored_in_tiles(), c2.green, c2.false_green, c2.pieces, c2.landmark, c2.ledger, all_restored.false_green, s.restored.size()])
		w.free_all()
	pass_test("measured")
