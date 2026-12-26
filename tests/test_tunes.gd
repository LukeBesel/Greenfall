extends GutTest
## [tunes] The owner's songs: the library matches the Suno prompt list, start songs and CD unlocks
## (saved), missing files are skipped, the shuffle never repeats back to back and fits the moment,
## CDs drop per planet with a pity guarantee, and the director plays the title / intro songs.

const Director := preload("res://audio/tunes_director.gd")

var _flags: Dictionary
var _stats: Dictionary
var _rng := RandomNumberGenerator.new()


func before_each() -> void:
	DevHooks.args["close-planets"] = true  # [planets] these checks are the one-planet release's: every planet after Verdance shut
	Audio._duck_until_us = 0  # [main] no spoken line left over from an earlier test (a song waits for lines)
	Audio._duck = 0.0
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {"songs": {"found": [], "first_cd": true}}  # [v10snd] the first CD is found (tests/test_music_rules.gd plays the time before it)
	GameState.stats = {}
	Tunes.file_override = {}
	_rng.seed = 77
	_undo_verdance_loan()


func after_each() -> void:
	DevHooks.args.erase("close-planets")
	GameState.flags = _flags
	GameState.stats = _stats
	Tunes.file_override = {}
	Tunes.reload()


## [main] The shipped data lends Ochre's three songs to Verdance until Verdance has more of its own
## (owner playtest). These tests check the CD rules as designed, so they put the songs back as Ochre
## CDs. Most tests use three start songs to exercise a larger initial shuffle.
const LOANED: Array[String] = ["sunbaked", "strip_mine_shuffle", "dune_caravan"]


func _undo_verdance_loan() -> void:
	Tunes.reload()
	var c: Dictionary = Tunes.cfg()
	for s: Dictionary in c.get("songs", []):
		if str(s.get("id", "")) in LOANED:
			s["unlock"] = "cd"
		if str(s.get("id", "")) in ["clean_sweep", "morning_shift"]:
			s["unlock"] = "start"
	var v: Dictionary = (c.get("planets", {}) as Dictionary).get("verdance", {})
	v["songs"] = []
	v.erase("main_share")


func test_verdance_borrows_ochre_songs_for_now() -> void:
	Tunes.reload()
	_all_files()
	for id: String in ["clean_sweep", "morning_shift"] + LOANED:
		assert_does_not_have(Tunes.shuffle_pool(), id)
		Tunes.grant(id, true)
	var seen: Dictionary = {}
	for i: int in 3000:
		seen[Tunes.pick_next("verdance", "explore", 0.0, [], _rng)] = true
	for id: String in ["clean_sweep", "morning_shift", "greenfall_main"] + LOANED:
		assert_true(seen.has(id), "%s plays on Verdance once owned" % id)


func _all_files() -> void:
	for s: Dictionary in Tunes.songs():
		Tunes.file_override[str(s["id"])] = true


func test_library_matches_the_prompt_list() -> void:
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://docs/music/suno_prompts.json"))
	var titles: Array[String] = []
	for g: Dictionary in (d as Dictionary)["groups"]:
		for t: Array in g["tracks"]:
			titles.append(str(t[0]))
	# These local compositions were added after the prompt catalogue.
	titles.append_array(["Harbor Lights", "Pocket Orbit"])
	assert_eq(Tunes.songs().size(), titles.size(), "one entry per planned song")
	var ids: Dictionary = {}
	for s: Dictionary in Tunes.songs():
		assert_has(titles, str(s["title"]), "a planned song or one of the two original bonuses")
		assert_false(ids.has(s["id"]), "unique id")
		ids[s["id"]] = true
		assert_false(Tunes.artist(str(s["artist"])).is_empty(), "%s has an artist" % s["id"])
		if str(s["unlock"]) == "cd":
			assert_has(["verdance", "ochre", "tidewell", "rime", "anvil"], str(s["found_on"]))
			assert_eq(str(s["found_on"]), Tunes.artist_home(str(s["artist"])), "%s's CD is on its artist's home planet" % s["id"])
	for id: String in ["greenfall_main", "fall_of_lm1", "clean_sweep", "morning_shift", "sunbaked", "dune_caravan", "strip_mine_shuffle"]:
		assert_true(Tunes.has_file(id), "%s.mp3 is in the build" % id)
	assert_between(Tunes.artists().size(), 6, 14, "a small recurring roster")
	_all_files()  # Check the full catalogue independently of which tracks are installed.
	for a: Dictionary in Tunes.artists():
		var expected: Array[String] = []
		for song: Dictionary in Tunes.songs():
			if song["artist"] == a["id"]:
				expected.append(song["id"])
		assert_false(expected.is_empty(), "%s has a song" % a["id"])
		assert_eq(Tunes.songs_by(str(a["id"])), expected, "%s's credits" % a["id"])
		assert_ne(str(a.get("bio", "")), "", "%s has a bio" % a["id"])
		assert_false(str(a["bio"]).to_lower().contains("suno"), "no Suno in the game")


func test_start_songs_and_cd_unlocks_are_saved() -> void:
	_all_files()
	assert_true(Tunes.is_found("greenfall_main"))
	assert_true(Tunes.is_found("clean_sweep"))
	assert_true(Tunes.is_found("morning_shift"))
	assert_false(Tunes.is_found("sunbaked"), "the rest are CDs")
	assert_eq(Tunes.found().size(), 3)
	assert_true(Tunes.grant("sunbaked", true))
	assert_false(Tunes.grant("sunbaked", true), "once")
	# [one planet] Ochre is closed in this release: the band is credited by name alone.
	assert_eq(Tunes.toast_text("sunbaked"), "New CD: Sunbaked by Two Suns Tango Orchestra")
	DevHooks.args["open-planets"] = true
	var open_toast: String = Tunes.toast_text("sunbaked")
	DevHooks.args.erase("open-planets")
	assert_eq(open_toast, "New CD: Sunbaked by Two Suns Tango Orchestra, from Ochre")
	var saved: String = JSON.stringify(GameState.flags)
	GameState.flags = JSON.parse_string(saved)
	assert_true(Tunes.is_found("sunbaked"), "survives a save")
	assert_eq(Tunes.found_count(), 4)
	assert_has(Tunes.known_artists(), "two_suns", "the artist page opens with their first CD")


func test_missing_files_are_skipped() -> void:
	_all_files()
	Tunes.file_override["morning_shift"] = false
	Tunes.file_override["dune_caravan"] = false
	assert_does_not_have(Tunes.available(), "morning_shift")
	assert_does_not_have(Tunes.found(), "morning_shift", "an owned song without a file can't play")
	assert_does_not_have(Tunes.cds_left("ochre"), "dune_caravan", "no CD for a missing song")
	assert_has(Tunes.cds_left("ochre"), "sunbaked")
	for i: int in 200:
		assert_ne(Tunes.pick_next("verdance", "explore", 0.0, [], _rng), "morning_shift")
	assert_false(Tunes.play("dune_caravan"), "not owned and missing")


func test_shuffle_never_repeats_back_to_back() -> void:
	_all_files()
	for id: String in ["sunbaked", "sprout_step", "little_helpers"]:
		Tunes.grant(id, true)
	var recent: Array = []
	for i: int in 300:
		var id: String = Tunes.pick_next("verdance", "explore", 0.0, recent, _rng)
		assert_ne(id, "")
		if not recent.is_empty():
			assert_ne(id, str(recent[recent.size() - 1]), "never the same song twice in a row")
		recent.append(id)
	recent.clear()
	for i: int in 300:
		var id: String = Tunes.pick_any(recent, _rng)
		if not recent.is_empty():
			assert_ne(id, str(recent[recent.size() - 1]))
		recent.append(id)


func test_shuffle_fits_the_planet_and_moment() -> void:
	_all_files()
	for id: String in ["verdance_night", "verdance_in_bloom", "fall_of_lm1", "sunbaked"]:
		Tunes.grant(id, true)
	assert_false(Tunes.fits("verdance_night", "verdance", "explore", 0.0), "night songs only at night")
	assert_true(Tunes.fits("verdance_night", "verdance", "night", 0.0))
	assert_false(Tunes.fits("verdance_night", "ochre", "night", 0.0), "and only on their planet")
	assert_false(Tunes.fits("verdance_in_bloom", "verdance", "explore", 0.2), "restored songs wait for the green")
	assert_true(Tunes.fits("verdance_in_bloom", "verdance", "explore", 0.8))
	assert_false(Tunes.fits("fall_of_lm1", "verdance", "explore", 0.0), "the intro score is CD-player only")
	assert_true(Tunes.fits("greenfall_main", "rime", "explore", 0.0), "the main theme fits anywhere")
	var n: Dictionary = {}
	for i: int in 2000:
		var id: String = Tunes.pick_next("verdance", "explore", 0.0, [], _rng)
		n[id] = int(n.get(id, 0)) + 1
	assert_gt(int(n.get("clean_sweep", 0)), int(n.get("sunbaked", 0)) * 3, "home planet songs first")
	assert_gt(int(n.get("sunbaked", 0)), 0, "other planets' songs now and then")


func test_cds_drop_per_planet_with_a_guarantee() -> void:
	_all_files()
	GameState.stats["hexes_cleaned"] = 0.0
	assert_eq(CdFinds.roll("verdance", 0, 0.0, 0.0), "", "not in the first few hexes")
	GameState.stats["hexes_cleaned"] = 50.0
	var g: int = int(CdFinds.tuning().get("guarantee_hexes", 18))
	var got: String = ""
	for i: int in g:
		got = CdFinds.roll("ochre", 2, 0.999, 0.0)  # an unlucky roll every time
		if got != "":
			break
	assert_ne(got, "", "a CD within %d hexes, however unlucky" % g)
	assert_eq(Tunes.found_on(got), "ochre", "Ochre's CDs are found on Ochre")
	assert_eq(CdFinds.pity(), 0, "the counter resets")
	assert_lt(CdFinds.chance(0), 0.1, "rarer than a sure thing")
	CdFinds.pending()[got] = {"hub": 2, "hex": 5, "planet": "ochre"}
	assert_does_not_have(CdFinds.candidates("ochre", 2), got, "one copy lying in a district at a time")
	assert_true(CdFinds.take(got))
	assert_true(Tunes.is_found(got))
	assert_false(CdFinds.pending().has(got))
	for id: String in Tunes.cds_left("verdance"):
		Tunes.grant(id, true)
	for i: int in 40:
		assert_eq(CdFinds.roll("verdance", 0, 0.0, 0.0), "", "nothing left to find on Verdance")


func test_intact_cds_only_on_their_home_planet() -> void:
	_all_files()
	GameState.stats["hexes_cleaned"] = 50.0
	for planet: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		for i: int in 200:
			var id: String = CdFinds.roll(planet, 1, 0.0, _rng.randf())
			if id == "":
				break
			assert_eq(Tunes.home(id), planet, "%s turned up on %s" % [id, planet])
			CdFinds.take(id)
		for id: String in Tunes.cds_left(planet):  # [treasures] the rest lie hidden at this world's bases (one each)
			assert_gt(Treasures.cd_site(planet, id), -1, "%s left in %s's rubble" % [id, planet])
			Tunes.grant(id, true)
		assert_true(Tunes.cds_left(planet).is_empty(), "all of %s's CDs found there" % planet)
	assert_false(Tunes.is_found("harbor_lights"), "never in the rubble or a treasure cache")
	assert_false(Tunes.is_found("pocket_orbit"))
	GameState.flags["jukebox_encore"] = true
	GameState.flags["egg_lost_cat"] = true
	GameState.flags["race_oc_chase"] = true  # the two CDs won in races (data/races.json)
	GameState.flags["race_tw_grand"] = true
	Tunes.collect_secret_cds(true)
	assert_eq(Tunes.found().size(), Tunes.songs().size(), "every song unlocked for good")


func test_scratched_cd_plays_once_then_breaks() -> void:
	_all_files()
	GameState.stats["hexes_cleaned"] = 50.0
	var id: String = ""
	for i: int in 50:
		id = CdFinds.roll_scratched("rime", 1, 0.0, 0.0)
		if id != "":
			break
	assert_ne(id, "", "a scratched CD turns up")
	assert_false(Tunes.is_found(id), "only songs you don't own")
	assert_ne(Tunes.home(id), "rime", "other planets' songs first")
	assert_between(CdFinds.scratch_left("rime"), 4, 9, "5-10 per planet")
	assert_eq(ScratchedCdUI.ask_text("sunbaked"), "Sunbaked by Two Suns Tango Orchestra: it will only play once, then break. Play now?")
	assert_eq(ScratchedCdUI.hint_text("thaw"), "Find the intact CD on Rime to keep it.")
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	assert_true(Tunes.hold(id))
	var saved: String = JSON.stringify(GameState.flags)
	GameState.flags = JSON.parse_string(saved)
	assert_has(Tunes.held(), id, "held scratched CDs survive a save")
	var fin: Array = []
	d.scratch_finished.connect(func(x: String) -> void: fin.append(x))
	Tunes.file_override[id] = true
	assert_true(d.play_once(id))
	d.tick(0.1)
	assert_eq(d.current(), id, "plays now")
	assert_false(d.play_once(id), "one at a time")
	var len_s: float = float(d._slot[d._main]["len"])
	var t: float = 0.0
	while t < len_s + 5.0 and fin.is_empty():
		d.tick(0.25)
		t += 0.25
	assert_eq(fin, [id], "plays to the end once")
	assert_does_not_have(Tunes.held(), id, "then breaks")
	assert_eq(Tunes.play_count(id), 1, "the play is counted")
	assert_false(Tunes.is_found(id), "a teaser: it doesn't unlock the song")
	assert_false(Tunes.play_scratched(id), "gone")
	d.set_context("none")


func test_no_scratched_cd_for_owned_songs() -> void:
	_all_files()
	GameState.stats["hexes_cleaned"] = 50.0
	for s: Dictionary in Tunes.songs():
		Tunes.grant(str(s["id"]), true)
	for i: int in 100:
		assert_eq(CdFinds.roll_scratched("ochre", 1, 0.0, 0.0), "", "nothing left to tease: skipped")
	assert_gt(CdFinds.scratch_left("ochre"), 0, "the quota is kept")
	Tunes.st()["found"] = []
	for i: int in 3:
		Tunes.hold("sunbaked")
	assert_true(Tunes.case_full() or Tunes.held().size() == 3)
	Tunes.grant("sunbaked", true)
	assert_false(Tunes.hold("sunbaked"), "never hold a scratched copy of an owned song")


func test_director_plays_title_and_intro_songs() -> void:
	_all_files()
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("menu")
	d.tick(0.1)
	assert_eq(d.current(), "greenfall_main", "the main theme on the title screen")
	d.intro_start()
	d.tick(0.1)
	assert_eq(d.current(), "fall_of_lm1", "The Fall of LM-1 scores the intro")
	d.set_paused(true)
	var t0: float = d.position()
	d.tick(1.0)
	assert_eq(d.position(), t0, "holds still while the cinematic is paused")
	d.set_paused(false)
	d.intro_land(1.0)
	for i: int in 15:
		d.tick(0.1)
	assert_eq(d.current(), "", "faded out at the landing")
	d.set_context("none")


## The opening can be watched again while the first CD plays for the first time: the film's song faded out after 3 seconds.
func test_the_opening_watched_again_keeps_its_song() -> void:
	_all_files()
	Tunes.grant("sunbaked", true)
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	assert_true(d.play_now("sunbaked"))
	d.tick(0.1)
	d.intro_start()
	for i: int in 40:
		d.tick(0.1)
	assert_eq(d.current(), "fall_of_lm1")
	d.set_context("none")


func test_radio_keeps_playing_the_same_cd_when_selected_during_its_first_play() -> void:
	_all_files()
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	var starts: Array[String] = []
	d.song_started.connect(func(id: String) -> void: starts.append(id))
	assert_true(d.play_now("sunbaked"))
	d.tick(5.0)
	d.set_radio("sunbaked")
	d.tick(0.1)
	assert_eq(d.current(), "sunbaked")
	assert_almost_eq(d.position(), 5.1, 0.01, "selecting the first CD keeps its playhead")
	assert_eq(starts, ["sunbaked"], "only the original stream started")


func test_switching_away_from_the_first_cd_starts_the_replacement_once() -> void:
	_all_files()
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	var starts: Array[String] = []
	d.song_started.connect(func(id: String) -> void: starts.append(id))
	assert_true(d.play_now("sunbaked"))
	d.tick(1.0)
	d.set_radio("morning_shift")
	d.tick(0.1)
	d.tick(0.1)
	assert_eq(d.current(), "morning_shift")
	assert_almost_eq(d.position(), 0.2, 0.01)
	assert_eq(starts, ["sunbaked", "morning_shift"], "the old music cue does not stop the radio")


func test_radio_repeat_waits_for_the_track_end() -> void:
	_all_files()
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	d.set_radio("sunbaked")
	var slot: Dictionary = d._slot[d._main]
	var end: float = slot["len"]
	slot["t"] = end - 2.0
	d.tick(0.1)
	assert_almost_eq(d.position(), end - 1.9, 0.01, "the head does not start over the audible tail")
	d.tick(2.0)
	d.tick(0.1)
	assert_eq(d.current(), "sunbaked", "radio still repeats at the end")
	assert_almost_eq(d.position(), 0.1, 0.01)
	assert_eq(d._slot[1 - d._main]["id"], "", "only one copy is active")


func test_title_plays_random_songs_with_main_first() -> void:
	_all_files()
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.rng.seed = 20261112  # [main] a fixed shuffle: by chance 12 picks can alternate two songs (failed once in CI)
	var pool: Array[String] = ["greenfall_main", "sunbaked", "clean_sweep", "dune_caravan"]
	d.set_menu_pool(pool, "greenfall_main", 3.0)
	d.set_context("menu")
	d.tick(0.1)
	assert_eq(d.current(), "greenfall_main", "the main theme first on the very first launch")
	var seen: Dictionary = {}
	var last: String = d.current()
	for i: int in 12:
		d._slot[d._main]["t"] = float(d._slot[d._main]["len"])  # jump to the song's end
		d.tick(0.1)
		var now: String = d.current()
		assert_ne(now, last, "crossfades to another song")
		assert_has(pool, now)
		seen[now] = true
		last = now
	assert_gt(seen.size(), 2, "random songs")
	d.set_context("none")


func test_director_background_gaps_and_cd_player() -> void:
	_all_files()
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	d.gap_left = 0.5
	d.tick(0.1)
	assert_eq(d.current(), "", "starts with a quiet gap")
	for i: int in 10:
		d.tick(0.1)
	var first: String = d.current()
	assert_has(Tunes.found(), first, "then an owned song")
	d.set_radio(Tunes.SHUFFLE)
	d.tick(0.1)
	assert_ne(d.current(), "")
	d.set_radio("morning_shift")
	d.tick(0.1)
	assert_eq(d.current(), "morning_shift", "a pick plays at once")
	d.set_radio("")
	for i: int in 30:
		d.tick(0.1)
	assert_eq(d.current(), "", "off: back to the quiet between songs")
	assert_gt(d.gap_left, 0.0)
	d.set_context("none")


## Glass Dunes and Low Tide Lofi were CDs like any other before the races came.
func test_an_older_save_keeps_the_songs_that_became_prizes() -> void:
	_all_files()
	GameState.stats["hexes_cleaned"] = 50.0
	GameState.flags["songs"] = {"found": ["glass_dunes"], "first_cd": true, "scratched": ["low_tide_lofi", "sunbaked"]}
	Tunes.adopt_old_save()
	assert_true(Tunes.is_found("glass_dunes"), "found before: it stays, without a race won")
	assert_true("glass_dunes" in Tunes.found())
	assert_eq(Tunes.held(), ["sunbaked"], "a copy that cannot be played any more leaves its slot")
	assert_false(Tunes.is_found("low_tide_lofi"))
	assert_ne(Tunes.secret_hint("low_tide_lofi"), "", "and says how to win it")
	GameState.flags["race_tw_grand"] = true
	Tunes.collect_secret_cds(true)
	assert_true(Tunes.is_found("low_tide_lofi"))
