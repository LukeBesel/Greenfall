extends GutTest

func test_same_display_title() -> void:
	var original := [GameState.flags,GameState.stats,TranslationServer.get_locale()]
	GameState.stats = {}
	GameState.flags = {}
	var ids := []
	for song in Tunes.songs():
		if not Tunes.is_found(song.id) and not Tunes.is_secret(song.id):
			ids.append(song.id)
			if ids.size() == 2: break
	assert_eq(ids.size(),2)
	var copies := {}
	for id in ids:
		copies[id] = Tunes.song(id).duplicate(true)
	for order in [ids,[ids[1],ids[0]]]:
		GameState.flags = {}
		for locale in ["en","es","ja","fr","ar"]:
			TranslationServer.set_locale(locale)
			var label: String = {"en":"Sea","es":"Mar","ja":"海","fr":"Mer","ar":"بحر"}[locale]
			for id in ids:
				Tunes.song(id)["title"] = label
			assert_eq(Tunes.song(ids[0]).title,Tunes.song(ids[1]).title)
			for id in order:
				assert_eq(Tunes.grant(id,true),locale=="en")
				GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
				assert_true(Tunes.is_found(id))
				assert_eq(GameState.flags.songs.found.count(id),1)
				assert_false(GameState.flags.songs.found.has(label))
				if locale=="en" and id==order[0]: assert_false(Tunes.is_found(order[1]))
	for id in ids:
		Tunes.song(id).clear()
		Tunes.song(id).merge(copies[id])
	GameState.flags = original[0]
	GameState.stats = original[1]
	TranslationServer.set_locale(original[2])
