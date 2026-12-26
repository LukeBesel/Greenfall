extends GutTest
## Tunes also indexes files dropped into a song folder. A tempo fallback
## keeps Lumi dancing even when an entry is missing.

func _missing(songs: Array, lines: Dictionary) -> Array[String]:
	var styles: Dictionary = LumiDance.cfg()["styles"]
	var missing: Array[String] = []
	for song: Dictionary in songs:
		var id := str(song["id"])
		var line: Variant = lines.get(id)
		if not line is Dictionary or not styles.get((line as Dictionary).get("style", "")) is Dictionary:
			missing.append(id)
	return missing


func test_each_song_including_drop_ins_has_its_own_dance() -> void:
	var lines: Dictionary = LumiDance.cfg()["songs"]
	var missing := _missing(Tunes.songs(), lines)
	assert_true(missing.is_empty(), "Give these songs a style in lumi_dances.json — %s" % [missing])
	for id: String in lines:
		assert_false(Tunes.song(id).is_empty(), "Dance without a song — %s" % id)


func test_a_new_song_needs_a_line_even_if_its_tempo_picks_a_style() -> void:
	var id := "test_new_drop_in"
	var songs: Array = [Tunes.default_entry(id, "Test New Drop In", "rime", Tunes.planet_ids())]
	var expected: Array[String] = [id]
	var lines := {}
	assert_eq(_missing(songs, lines), expected)
	lines[id] = {"style": "_doc"}
	assert_eq(_missing(songs, lines), expected, "A note about the styles has no steps")
	lines[id] = {"style": "groove"}
	assert_true(_missing(songs, lines).is_empty())
