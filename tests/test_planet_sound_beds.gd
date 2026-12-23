extends GutTest
## [planet-sounds] Ochre, Tidewell, Rime and Anvil: their recorded beds (data/sound.json
## planets.<id>.ambience, files in audio/planets/<id>/). Every file named is there and loads, each
## planet has a ruined bed, a dirty and a green bed round Lumi, wildlife only on green ground, and the
## ground under his hover ring; calls and creaks stay rare. Verdance's bed is not touched.

const PLANETS: Array[String] = ["ochre", "tidewell", "rime", "anvil"]
const Beds := preload("res://audio/ambience.gd")


func _files(planet: String) -> Array[String]:
	var amb: Dictionary = SoundCfg.ambience(planet)
	var life: Dictionary = amb["life"]
	var out: Array[String] = []
	for lid: String in amb["loops"]:
		out.append(lid)
	for e: Array in amb["events"]:
		out.append(str(e[0]))
	for lid: String in life["loops"]:
		out.append(lid)
	for e: Array in life["events"]:
		out.append(str(e[0]))
	return out


func test_every_file_is_a_recording_of_that_planet_and_loads() -> void:
	for planet: String in PLANETS:
		var files: Array[String] = _files(planet)
		assert_gt(files.size(), 6, "%s has a full bed" % planet)
		for f: String in files:
			assert_true(f.begins_with("res://audio/planets/%s/" % planet), "%s: %s is its own recording" % [planet, f])
			assert_true(ResourceLoader.exists(f), "%s exists" % f)
			assert_true(load(f) is AudioStreamOggVorbis, "%s loads" % f)


func test_each_planet_has_dirty_green_and_ground_beds() -> void:
	for planet: String in PLANETS:
		var life: Dictionary = LifeAmbience.bed_of(planet)
		var kinds: Dictionary = {}
		for lid: String in life["loops"]:
			var d: Array = life["loops"][lid]
			kinds[str(d[1])] = true
			assert_between(float(d[0]), -40.0, -18.0, "%s %s is a quiet bed" % [planet, lid])
		assert_true(kinds.has("dirty"), "%s: a bed over junk" % planet)
		assert_true(kinds.has("green"), "%s: a bed over green ground" % planet)
		assert_true(kinds.has("moving") or kinds.has("moving_land"), "%s: the ground under Lumi" % planet)
	assert_true((LifeAmbience.bed_of("tidewell")["loops"] as Dictionary).values().any(func(d: Array) -> bool: return d[1] == "moving_water"), "Tidewell: the shallows too")


func test_wildlife_only_on_green_ground_and_rare() -> void:
	for planet: String in PLANETS:
		var la := LifeAmbience.new()
		add_child_autofree(la)
		la.set_process(false)
		la.configure(LifeAmbience.bed_of(planet))
		var back: Dictionary = la.read_back()
		assert_gte(float(back["floor"]), 120.0, "%s: no call twice in two minutes" % planet)
		assert_gt((back["events"] as Array).size(), 1, "%s has wildlife" % planet)
		for e: Dictionary in back["events"]:
			assert_true(str(e["when"]).begins_with("green"), "%s: %s comes back with the green" % [planet, e["snd"]])
			assert_gte((e["gap"] as Vector2).x, 120.0)
			assert_gte(float(e["min_gap"]), 120.0)
		var amb: Dictionary = SoundCfg.ambience(planet)
		assert_gte(float(amb["min_gap_s"]), 60.0)
		for e: Array in amb["events"]:
			assert_gte(float(e[1]), 90.0, "%s: %s is rare" % [planet, e[0]])
			assert_gt(float(e[6]), float(e[7]), "%s: %s belongs to the ruined world" % [planet, e[0]])


func test_the_bed_calms_as_the_planet_is_restored() -> void:
	var amb: Node = Audio._ambience
	for planet: String in PLANETS:
		Audio.set_planet_theme(planet)
		Audio.set_restoration(0.0)
		var ruined: float = 0.0
		for lid: String in amb.active_loops():
			assert_true(lid.begins_with("res://audio/planets/"), "%s plays a recording" % planet)
			assert_true((amb._loops[lid]["player"] as AudioStreamPlayer).stream is AudioStreamOggVorbis)
			assert_true(((amb._loops[lid]["player"] as AudioStreamPlayer).stream as AudioStreamOggVorbis).loop, "%s loops" % lid)
			ruined += float(amb._loops[lid]["w"])
		assert_gt(ruined, 0.0)
		Audio.set_restoration(1.0)
		var restored: float = 0.0
		for lid: String in amb.active_loops():
			restored += float(amb._loops[lid]["w"])
		assert_lt(restored, ruined * 0.8, "%s: less wind once restored" % planet)
	Audio.set_restoration(0.0)
	Audio.set_planet_theme("verdance")
	assert_eq(amb.active_loops().size(), 0, "Verdance keeps its own bed")
	var v: Dictionary = LifeAmbience.bed_of("verdance")
	assert_eq((v["loops"] as Dictionary).keys(), ["wind_dust", "leaves"], "Verdance's life bed is as it was")


func test_takes_and_travel() -> void:
	assert_eq(Beds.file_takes("res://audio/planets/rime/ice.ogg").size(), 5)
	assert_eq(Beds.file_takes("res://audio/planets/ochre/wren.ogg").size(), 1)
	assert_eq(LifeAmbience.travel_weight(0.0, Vector2(0.8, 4.5)), 0.0, "standing still is silent")
	assert_eq(LifeAmbience.travel_weight(6.0, Vector2(0.8, 4.5)), 1.0)
	assert_between(LifeAmbience.travel_weight(2.5, Vector2(0.8, 4.5)), 0.1, 0.9)
	assert_eq(LifeAmbience.moving_share("moving_water", false), 0.0)
	assert_eq(LifeAmbience.moving_share("moving_water", true), 1.0)
	assert_eq(LifeAmbience.moving_share("moving_land", true), 0.0)
	assert_eq(LifeAmbience.moving_share("moving", true), 1.0)
