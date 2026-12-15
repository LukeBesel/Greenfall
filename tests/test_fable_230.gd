extends GutTest

const Director := preload("res://audio/tunes_director.gd")


class Deck extends Director:
	var transit := false

	func _loading() -> bool:
		return transit


func test_library_retention_on_repeated_travel() -> void:
	var flags := GameState.flags
	var saved_stats := GameState.stats
	GameState.flags = {"songs": {"first_cd": true, "found": Tunes.available()}}
	GameState.stats = {}
	var deck := Deck.new()
	deck.manual = true
	add_child_autofree(deck)
	deck.rng.seed = 4471
	deck.set_context("play")
	var ids := Tunes.shuffle_pool()
	assert_gt(ids.size(), 2)
	var refs := {}
	var peak := 0
	var bytes := 0
	for cycle in 10:
		for id in ids:
			assert_true(deck._start(id, 1.5))
			var occupied := 0
			for p in deck._p:
				occupied += int(p.stream != null)
			peak = maxi(peak, occupied)
			deck.tick(0.08)
			if cycle == 0:
				refs[id] = weakref(Tunes._streams[id])
				bytes += Tunes._file_size(Tunes.path(id))
			else:
				assert_same(refs[id].get_ref(), Tunes._streams[id])
			await get_tree().process_frame
		deck.transit = true
		deck.tick(0.01)
		for p in deck._p:
			assert_null(p.stream)
		assert_eq(Tunes._streams.size(), ids.size())
		deck.transit = false
		deck.tick(0.01)
	Tunes.clear_cache()
	await get_tree().create_timer(0.5).timeout
	var remaining := 0
	for ref: WeakRef in refs.values():
		remaining += int(ref.get_ref() != null)
	print("F230 tracks=", ids.size(), " peak slots=", peak, " encoded_bytes=", bytes, " alive after clear=", remaining)
	assert_eq(peak, 2)
	GameState.flags = flags
	GameState.stats = saved_stats
