extends GutTest
## [C299] The unlocked random playlist (radio SHUFFLE) after a save's music library migrates to empty.
## Migration = Tunes.adopt_old_save (music_hooks.gd:111 on every world load) + Radio._restore_selection
## (systems/extras/radio.gd) bringing a saved "shuffle" selection back. Empty-library shapes:
##   A  pre-first-CD-rule save, never played (no songs flag, hexes 0)      -> first CD still to find, shuffle closed
##   B  pre-rule save that played but owned nothing                        -> first CD + old_start adopted, shuffle fills
##   C  post-rule save whose found[] holds only ids this build no longer has -> first_cd true, found() = bonus only
##   D  post-rule save, first CD found, found[] = [] (bonus track missing)   -> radio shuffle restored with an empty pool
## Director: silent Deck mock (test_scratched_cds.gd pattern, manual ticks, headless dummy audio).
## Evidence class: forced state + simulated playback through production code. Not a playthrough.

const Director := preload("res://audio/tunes_director.gd")


class Deck extends Director:
	pass


var _flags: Dictionary
var _stats: Dictionary
var _audio: Array
var _deck: Deck


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_audio = [Audio.music_enabled, Settings.master_volume, Settings.music_volume, Audio._duck, Audio._duck_until_us]
	Audio.music_enabled = true
	Settings.master_volume = 0.7
	Settings.music_volume = 0.55
	Audio._duck = 0.0
	Audio._duck_until_us = 0
	_deck = Deck.new()
	_deck.manual = true
	add_child_autofree(_deck)


func after_each() -> void:
	_deck.set_context("none")
	GameState.flags = _flags
	GameState.stats = _stats
	Audio.music_enabled = _audio[0]
	Settings.master_volume = _audio[1]
	Settings.music_volume = _audio[2]
	Audio._duck = _audio[3]
	Audio._duck_until_us = _audio[4]


func _migrate(flags: Dictionary, hexes: float) -> void:
	GameState.flags = flags
	GameState.stats = {"hexes_cleaned": hexes}
	Tunes.adopt_old_save()
	_deck.set_context("play")


## What the shuffle picks over many draws (production pick_any with a seeded rng).
func _draws(n: int = 200) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = 299
	var seen := {}
	var recent: Array = []
	for i: int in n:
		var id := Tunes.pick_any(recent, rng)
		seen[id] = int(seen.get(id, 0)) + 1
		recent.append(id)
	return seen


func test_c299_a_never_played_old_save_keeps_shuffle_closed() -> void:
	_migrate({}, 0.0)
	assert_false(Tunes.first_cd_found(), "A: first CD still to find")
	assert_true(Tunes.found().is_empty())
	assert_false(Tunes.radio_open(), "A: radio closed")
	assert_false(Tunes.can_play_anywhere(Tunes.SHUFFLE), "A: shuffle locked")
	assert_eq(Tunes.pick_any([], RandomNumberGenerator.new()), "", "A: empty pool picks nothing")


func test_c299_b_played_empty_old_save_adopts_the_start_songs_and_shuffles_them() -> void:
	_migrate({}, 5.0)
	assert_true(Tunes.first_cd_found(), "B: played save heard music")
	var old: Array = Tunes.first_cd_cfg().get("old_start", [])
	var have := Tunes.found()
	for id: Variant in old:
		if Tunes.has_file(str(id)):
			assert_has(have, str(id), "B: %s adopted" % id)
	var seen := _draws()
	assert_false(seen.has(""), "B: shuffle never comes up empty")
	for id: String in seen:
		assert_has(have, id, "B: shuffle only plays owned songs")
	assert_gt(seen.size(), 1, "B: more than one song in rotation")
	Tunes.adopt_old_save()
	assert_eq(Tunes.found(), have, "B: migration is idempotent (second load adds nothing)")


func test_c299_c_library_of_removed_ids_shuffles_only_real_files() -> void:
	_migrate({"songs": {"found": ["gone_song_1", "gone_song_2"], "first_cd": true}}, 9.0)
	var have := Tunes.found()
	assert_false("gone_song_1" in have, "C: unknown ids never surface")
	var bonus := str(Tunes.first_cd_cfg().get("bonus_track", ""))
	if Tunes.has_file(bonus):
		assert_eq(have, [bonus] as Array[String], "C: the first disc's bonus track is the whole library")
	var seen := _draws(50)
	for id: String in seen:
		assert_true(id == "" or Tunes.has_file(id), "C: no draw names a missing file (%s)" % id)
	assert_eq(seen.size(), 1, "C: a one-song library repeats that song (recent filter keeps >= 1)")
	assert_has((Tunes.st()["found"] as Array), "gone_song_1", "C: unknown ids stay in the save (no data dropped)")


func test_c299_d_restored_shuffle_with_an_empty_pool_is_silent_then_starts_on_the_next_cd() -> void:
	# found[] empty and first_cd true: what a library looks like when the bonus track has no file.
	_migrate({"songs": {"found": [], "first_cd": true}}, 9.0)
	(Tunes.st()["found"] as Array).clear()  # model the bonus file missing in this build
	assert_true(Tunes.found().is_empty(), "D: empty library")
	assert_false(Tunes.can_play_anywhere(Tunes.SHUFFLE), "D: shuffle not offered in menus")
	assert_false(Tunes.radio_open(), "D: radio says closed")
	# Radio._restore_selection takes a saved "shuffle" when first_cd_found (radio.gd: mode = saved).
	_deck.set_radio(Tunes.SHUFFLE, true)
	assert_eq(_deck.radio, Tunes.SHUFFLE, "D: the saved shuffle selection is restored even with nothing to play")
	for i: int in 5:
		_deck.tick(1.0)
	assert_eq(_deck.current(), "", "D: nothing plays, no error")
	assert_true(Tunes.grant("clean_sweep", true), "D: a CD is found")
	_deck.tick(0.5)
	assert_eq(_deck.current(), "clean_sweep", "D: the restored shuffle starts on the first owned song")
	_deck.set_radio(Tunes.OFF)
