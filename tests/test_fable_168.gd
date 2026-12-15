extends GutTest

const Ferry := preload("res://systems/field_relics.gd")


func test_creation_order_locale_and_ferry_keys() -> void:
	var old := TranslationServer.get_locale()
	var order := ["Ocean Walk.mp3", "Cloud Nine.ogg", "Wake.wav", "Wake.wav.import"]
	var grid := SphereGrid.for_freq(16)
	var baseline := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 168
	var traces := {}
	for trial in 24:
		TranslationServer.set_locale(["en", "de", "fr", "pt_BR"][trial % 4])
		var decimal := "1,25" if trial % 4 != 0 else "1.25"
		var folder := "user://f168_%s_%d_" % [Time.get_ticks_usec(), trial] + decimal
		assert_eq(DirAccess.make_dir_recursive_absolute(folder), OK)
		var files := order.duplicate()
		while not files.is_empty():
			var name: String = files.pop_at(rng.randi_range(0, files.size() - 1))
			var output := FileAccess.open(folder.path_join(name), FileAccess.WRITE)
			output.store_string("fixture")
			output.close()
		var keys := Tunes.scan_files(folder).keys()
		assert_eq(keys.size(), 3)
		var terrain := SphereTerrain.new(grid, 4471)
		var results := {}
		var catalog := Ferry.catalog()
		for i in catalog.size():
			var at := Ferry.spot(Vector3.UP, Vector3.RIGHT, grid.radius_m, i)
			var pt := terrain.ground(at.normalized())
			results[catalog[i].id] = [grid.cell_at(pt), pt]
		var sequence := {"keys": keys, "spots": results}
		if trial == 0:
			baseline = sequence
		assert_eq(sequence, baseline)
		traces[decimal] = true
		for name in order:
			DirAccess.remove_absolute(folder.path_join(name))
		DirAccess.remove_absolute(folder)
	print("F168 decimals=", traces.keys(), " rewards=", baseline.spots.keys())
	TranslationServer.set_locale(old)
