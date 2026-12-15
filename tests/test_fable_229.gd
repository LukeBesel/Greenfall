extends GutTest


func test_early_consumption_and_transfer() -> void:
	var original := GameState.to_dict().duplicate(true)
	var baseline := {}
	for spend in [false, true]:
		GameState.new_game()
		Tunes.st()["first_cd"] = true
		Tunes.grant(Tunes.first_cd_id(), true)
		var candidates := Tunes.scratch_candidates("verdance")
		assert_false(candidates.is_empty())
		var before := Tunes.found()
		if spend:
			for id in candidates:
				Tunes.held().append(id)
				assert_true(Tunes.spend_scratched(id, false))
				assert_false(Tunes.spend_scratched(id, false))
				assert_false(Tunes.is_found(id))
		GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
		assert_eq(Tunes.found(), before)
		assert_true(Tunes.held().is_empty())
		for id in candidates:
			assert_eq(Tunes.play_count(id), int(spend))
			assert_false(id in Tunes.shuffle_pool())
			assert_true(Tunes.grant(id, true))
			assert_false(Tunes.grant(id, true))
		for id in Tunes.available():
			if not Tunes.is_secret(id):
				Tunes.grant(id, true)
		GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
		var report := {"permanent": Tunes.found(), "artists": Tunes.known_artists()}
		print("F229 spent=", spend, " previews=", candidates.size(), " playable=", Tunes.found_count(), "/", Tunes.listed().size(), " artists=", Tunes.known_artists().size(), "/", Tunes.listed_artists().size())
		if spend:
			assert_eq(report, baseline)
		else:
			baseline = report
		for id in candidates:
			assert_true(id in Tunes.shuffle_pool())

		# Supply the two quest receipts only after all regular masters are owned.
		for id in Tunes.available():
			if Tunes.is_secret(id):
				GameState.flags[str(Tunes.song(id).secret)] = true
		Tunes.collect_secret_cds(true)
		GameState.from_dict(JSON.parse_string(JSON.stringify(GameState.to_dict())))
		var unreachable := []
		for a: Dictionary in Tunes.listed_artists():
			if Tunes.listed_songs_by(a.id).is_empty():
				unreachable.append(a.id)
		print("F229 with receipts=", Tunes.found_count(), " known=", Tunes.known_artists().size(), " no files=", unreachable)
		assert_eq(Tunes.found_count(), Tunes.listed().size())
		assert_eq(Tunes.known_artists().size() + unreachable.size(), Tunes.listed_artists().size())
	GameState.from_dict(original)
