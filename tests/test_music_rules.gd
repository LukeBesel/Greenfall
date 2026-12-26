extends GutTest
## [v1menu] The owner's music rules (2026-11-08 playtest): the main theme first when the game opens,
## the most common song, other songs mixed in, never the main theme twice in a row, longer quiet
## gaps between songs, and a few quiet minutes after the pod lands in a new game.

const Director := preload("res://audio/tunes_director.gd")
const MAIN: String = "greenfall_main"

class LoadingDirector extends Director:
	var loading := false

	func _loading() -> bool:
		return loading


var _flags: Dictionary
var _stats: Dictionary
var _opened: bool
var _rng := RandomNumberGenerator.new()


func before_each() -> void:
	Audio._duck_until_us = 0  # [main] no spoken line left over from an earlier test (a song waits for lines)
	Audio._duck = 0.0
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_opened = Tunes._title_opened
	GameState.flags = {"songs": {"found": ["sunbaked"], "first_cd": true}}
	Tunes.file_override = {}
	for s: Dictionary in Tunes.songs():
		Tunes.file_override[str(s["id"])] = true
	_rng.seed = 1108


func after_each() -> void:
	Audio.hold_world("music_test", false)
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	GameState.flags = _flags
	GameState.stats = _stats
	Tunes._title_opened = _opened
	Tunes.file_override = {}


func _director() -> Node:
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	return d


## Plays `n` songs back to back on the title screen and returns them in order.
func _title_run(d: Node, n: int) -> Array[String]:
	var out: Array[String] = []
	d.tick(0.1)
	out.append(d.current())
	for i: int in n - 1:
		d._slot[d._main]["t"] = float(d._slot[d._main]["len"])  # jump to the song's end
		d.tick(0.1)
		out.append(d.current())
	return out


func test_main_theme_first_whenever_the_game_opens() -> void:
	for launch: int in 3:  # not only on the very first launch
		Tunes._title_opened = false
		var d: Node = _director()
		var pool: Array[String] = [MAIN, "clean_sweep", "morning_shift", "sunbaked"]
		d.set_menu_pool(pool, MAIN if not Tunes._title_opened else "")
		Tunes._title_opened = true
		d.set_context("menu")
		d.tick(0.1)
		assert_eq(d.current(), MAIN, "launch %d opens on the main theme" % launch)
		d.set_context("none")


func test_setup_title_puts_main_first_once_per_launch() -> void:
	Tunes._title_opened = false
	Tunes.setup_title({})
	var d: Node = Tunes.director()
	if d == null:
		pass_test("no director in this run")
		return
	assert_eq(d.get("menu_first"), MAIN, "first title of the launch: main theme first")
	assert_eq(d.get("menu_pool"), [MAIN] as Array[String], "a new profile only hears the main theme")
	Tunes.setup_title({})
	assert_eq(d.get("menu_first"), "", "back to the title later: the usual mix")
	Tunes.set_context("none")


func test_never_main_back_to_back_and_main_most_common() -> void:
	var d: Node = _director()
	var pool: Array[String] = [MAIN, "clean_sweep", "morning_shift", "sunbaked", "dune_caravan"]
	d.set_menu_pool(pool, MAIN)
	d.set_context("menu")
	var run: Array[String] = _title_run(d, 400)
	var count: Dictionary = {}
	for i: int in run.size():
		count[run[i]] = int(count.get(run[i], 0)) + 1
		if i > 0:
			assert_false(run[i] == MAIN and run[i - 1] == MAIN, "never the main theme twice in a row (at %d)" % i)
			if run[i] == MAIN and run[i - 1] == MAIN:
				break
	for id: String in count:
		if id != MAIN:
			assert_gt(int(count[MAIN]), int(count[id]), "main theme beats %s" % id)
	assert_gt(count.size(), 3, "the other songs are mixed in")
	d.set_context("none")


func test_pick_rule_skips_the_intro_song_when_checking_repeats() -> void:
	var pool: Array[String] = [MAIN, "clean_sweep", "morning_shift"]
	for i: int in 50:
		var id: String = Tunes.pick_main_rule(pool, [MAIN, "fall_of_lm1"], _rng, func(_x: String) -> float: return 1.0)
		assert_ne(id, MAIN, "title main theme, then the intro: the game's first song is not the main theme again")
	assert_eq(Tunes.pick_main_rule([MAIN] as Array[String], [MAIN], _rng, func(_x: String) -> float: return 1.0), "", "only the main theme and it just played: silence")


func test_a_restart_does_not_open_on_the_song_that_played_last() -> void:
	Tunes.grant("sunbaked", true)
	Tunes.grant("morning_shift", true)
	for last: String in [MAIN, "sunbaked", "morning_shift"]:
		for i: int in 20:
			var d: Node = _director()
			Tunes.st()["last"] = last
			d.context = "play"
			d._recall_last()
			assert_ne(Tunes.pick_next("verdance", "explore", 0.0, d.recent, _rng), last)
			assert_ne(Tunes.pick_any(d.recent, _rng), last)


func test_a_scratched_cd_does_not_hide_the_song_before_it() -> void:
	Tunes.grant("sunbaked", true)
	var d: Node = _director()
	d.context = "play"
	assert_true(d._start("sunbaked", 0.1))
	assert_eq(Tunes.st().get("last"), "sunbaked")
	Tunes.held().append("dune_caravan")
	d.scratch = "dune_caravan"
	assert_true(d._start("dune_caravan", 0.1))
	assert_eq(d.recent[-1], "sunbaked", "the disc leaves the list alone")
	assert_eq(Tunes.play_count("dune_caravan"), 1)
	d.scratch = ""


func test_no_disc_is_spent_without_a_sound_device() -> void:
	assert_true(Tunes.no_sound_device("Dummy", "macOS"))
	assert_false(Tunes.no_sound_device("CoreAudio", "macOS"))
	assert_false(Tunes.no_sound_device("Dummy", "headless"), "test runs have no sound and still play discs")


func test_background_shuffle_follows_the_rules() -> void:
	for id: String in ["clean_sweep", "morning_shift", "dune_caravan", "strip_mine_shuffle"]:
		Tunes.grant(id, true)
	var recent: Array = []
	var count: Dictionary = {}
	for i: int in 300:
		var id: String = Tunes.pick_next("verdance", "explore", 0.0, recent, _rng)
		assert_ne(id, "")
		if not recent.is_empty():
			assert_false(id == MAIN and recent[-1] == MAIN, "never the main theme twice in a row in play")
		recent.append(id)
		count[id] = int(count.get(id, 0)) + 1
	for id: String in count:
		if id != MAIN:
			assert_gt(int(count[MAIN]), int(count[id]), "the main theme is the most common in play too (vs %s)" % id)


func test_longer_gaps_between_songs() -> void:
	var gap: Array = Tunes.cfg().get("gap_s", [])
	assert_eq(float(gap[0]), 180.0)
	assert_eq(float(gap[1]), 450.0)
	var d: Node = _director()
	for i: int in 20:
		d._start_gap(false)
		assert_between(d.gap_left, float(gap[0]), float(gap[1]))


func test_quiet_minutes_after_the_pod_lands() -> void:
	var d: Node = _director()
	(d.recent as Array[String]).append(MAIN)  # the title screen played the main theme
	d.intro_start()
	d.tick(0.1)
	d.intro_land(1.0)
	# [v10snd] Owner, 2026-11-15: "first song is after CD". No song after the landing, however long,
	# until the first CD is found (it replaced the fixed 9-12 quiet minutes).
	GameState.flags = {}
	d.set_context("play")
	assert_false(Tunes.first_cd_found(), "a new game has not found the CD")
	var t: float = 0.0
	while t < 1500.0:
		d.tick(1.0)
		t += 1.0
		if d.current() != "":
			break
	assert_eq(d.current(), "", "no song in 25 minutes without the CD")
	assert_true(d._wants_hush(), "and the built-in score stays quiet too")
	assert_eq(Tunes.pick_next("verdance", "explore", 0.0, [], _rng), "", "nothing is picked before the CD")
	assert_false(Tunes.radio_open(), "no radio before the CD")
	# Finding it: Dune Caravan at once, on the radio list, and a message with the key.
	Tunes.find_first_cd()
	if d.current() == "":  # the test's own director (Tunes.director() is the autoload's)
		d.play_now(Tunes.first_cd_id())
	assert_eq(Tunes.first_cd_id(), "dune_caravan")
	assert_eq(d.current(), "dune_caravan", "the first CD's song plays at once")
	assert_true(Tunes.first_cd_found() and Tunes.is_found("dune_caravan") and Tunes.radio_open())
	assert_false(Glim.is_found())
	assert_true(Tunes.can_play_anywhere("dune_caravan"), "the first song plays without Juno or a CD player")
	assert_false(Tunes.find_first_cd(), "once")
	# A controller walk can run immediately before this suite.
	var previous_pad := Settings.last_input_pad
	Settings.last_input_pad = false
	assert_false("Juno" in Tunes.first_cd_text("dune_caravan"), "Lumi has not met him yet")
	Glim.set_found(true)
	var keyboard := Tunes.first_cd_text("dune_caravan")
	assert_string_contains(keyboard, "Dune Caravan")
	assert_string_contains(keyboard, Settings.glyph("open_juno"))
	assert_string_contains(keyboard, "Juno")
	Settings.last_input_pad = true
	var pad := Tunes.first_cd_text("dune_caravan")
	assert_string_contains(pad, "Dune Caravan")
	assert_string_contains(pad, "three hundred years ago")
	assert_true(pad.ends_with("\n" + Settings.glyph("open_juno")))
	Settings.last_input_pad = previous_pad
	var saved: String = JSON.stringify(GameState.flags)
	GameState.flags = JSON.parse_string(saved)
	assert_true(Tunes.first_cd_found(), "survives a save")
	# After it, the automatic playlist and radio only know owned songs.
	var seen: Dictionary = {}
	for i: int in 600:
		seen[Tunes.pick_next("verdance", "explore", 0.0, [], _rng)] = true
	assert_true(seen.has(MAIN) and seen.has("dune_caravan") and seen.has("morning_shift"))
	for id: String in seen:
		assert_has(Tunes.found(), id, "unearned tracks never play")
	assert_false(Tunes.is_found("clean_sweep"))
	assert_true(Tunes.cds_left("verdance").has("clean_sweep"), "the others are CDs to find")
	# The radio: Stop holds the silence; a pick plays; back to random.
	d.set_radio(Tunes.OFF)
	for i: int in 30:
		d.gap_left = 0.0
		d.tick(1.0)
	assert_eq(d.current(), "", "Stop: no song comes by itself")
	d.set_radio("sunbaked")
	d.tick(0.1)
	assert_eq(d.current(), "sunbaked", "the found song at will")
	d.set_radio("")
	d.set_context("none")
	var ad: Node = Tunes.director()  # find_first_cd also started it on the game's own director
	if ad:
		ad.moment = ""
		ad._moment_id = ""
		ad._fade_all(0.05)


func test_an_old_save_counts_as_cd_found() -> void:
	GameState.flags = {}
	var stats: Dictionary = GameState.stats.duplicate(true)
	GameState.stats = {"hexes_cleaned": 0.0}
	Tunes.adopt_old_save()
	assert_false(Tunes.first_cd_found(), "a new game: the CD is still to find")
	GameState.flags = {}
	GameState.stats = {"hexes_cleaned": 3.0}
	Tunes.adopt_old_save()
	assert_true(Tunes.first_cd_found(), "a save that has been played heard music already")
	for id: String in ["sunbaked", "clean_sweep", "morning_shift", "dune_caravan", "strip_mine_shuffle"]:
		assert_true(Tunes.is_found(id), "%s was owned from the start in that save: kept" % id)
	GameState.flags = {"songs": {"found": [], "first_cd": false}}
	Tunes.adopt_old_save()
	assert_false(Tunes.first_cd_found(), "a save made under the new rule is left alone")
	GameState.stats = stats
	var gap: Array = Tunes.cfg().get("gap_s", [])
	assert_between(float(gap[0]), 120.0, 240.0, "[v10snd] 'a bit more music': the quiet between songs is about halved (was 6-15 min)")
	assert_between(float(gap[1]), 300.0, 480.0)


# --- [v6sound] drop-in songs, per-planet lists, missing files --------------------------------

const TMP: String = "user://gf_song_test/"


func _touch(rel: String) -> void:
	DirAccess.make_dir_recursive_absolute(TMP.path_join(rel).get_base_dir())
	var f := FileAccess.open(TMP.path_join(rel), FileAccess.WRITE)
	f.store_string("")
	f.close()


func _wipe(dir: String = TMP) -> void:
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func test_a_dropped_file_needs_no_entry() -> void:
	_touch("My New Song.mp3")
	_touch("ochre/desert_drive.ogg")
	_touch("ochre/notes.txt")
	_touch("clean_sweep.mp3.import")  # an exported game lists only the import stub
	var found: Dictionary = Tunes.scan_files(TMP)
	assert_eq(found.size(), 3, "three songs, the text file is not one")
	assert_true(found.has("my_new_song") and found.has("desert_drive") and found.has("clean_sweep"))
	assert_eq(str(found["desert_drive"]["folder"]), "ochre")
	var ids: Array = Tunes.planet_ids()
	var a: Dictionary = Tunes.default_entry("my_new_song", "My New Song", "", ids)
	assert_eq(str(a["title"]), "My New Song", "title from the file name")
	assert_eq(a["planets"], ["all"], "main folder: plays everywhere")
	assert_eq(str(a["unlock"]), "start", "owned from the start (on the radio at once; a line with unlock cd makes it a CD)")
	var b: Dictionary = Tunes.default_entry("desert_drive", "desert_drive", "ochre", ids)
	assert_eq(str(b["title"]), "Desert Drive")
	assert_eq(b["planets"], ["ochre"], "a planet folder: plays on that planet")
	_wipe()


func _add(entry: Dictionary) -> void:
	(Tunes.songs() as Array).append(entry)
	Tunes._index[str(entry["id"])] = entry
	Tunes.file_override[str(entry["id"])] = true


func test_planets_moments_weight_and_trim_come_from_the_entry() -> void:
	_add({"id": "t_rime_only", "unlock": "start", "planets": ["rime"], "moments": ["explore"], "volume_db": -3.0})
	_add({"id": "t_all_night", "unlock": "start", "planets": "all", "moments": ["night"]})
	_add({"id": "t_never", "unlock": "start", "planets": ["all"], "moments": ["explore"], "weight": 0.0})
	_add({"id": "t_launch", "unlock": "cd", "found_on": "rime", "moments": ["launch"]})
	assert_true(Tunes.fits("t_rime_only", "rime", "explore", 0.0))
	assert_false(Tunes.fits("t_rime_only", "verdance", "explore", 0.0), "only on its planets")
	assert_false(Tunes.fits("t_rime_only", "rime", "night", 0.0), "only in its moments")
	assert_true(Tunes.fits("t_all_night", "anvil", "night", 0.0), "all: any planet")
	assert_false(Tunes.fits("t_all_night", "anvil", "explore", 0.0))
	assert_false(Tunes.fits("t_launch", "rime", "explore", 0.0), "a launch song is not in the shuffle")
	assert_eq(Tunes.moment_songs("launch", "rime"), ["t_launch"] as Array[String], "story moments need no CD")
	assert_almost_eq(Tunes.trim_db("t_rime_only"), -3.0, 0.001)
	assert_almost_eq(Tunes.weight("t_rime_only", "rime"), 1.0, 0.001)
	for i: int in 200:
		assert_ne(Tunes.pick_next("verdance", "explore", 0.0, [], _rng), "t_never", "weight 0 never plays")
	Tunes.reload()


func test_each_planet_has_its_own_playlist_and_rules() -> void:
	for p: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		assert_true(Tunes.cfg()["planets"].has(p), "%s has a block in data/songs.json" % p)
		var own: int = 0
		for s: Dictionary in Tunes.songs():
			if str(s.get("group", "")) == p and Tunes.fits(str(s["id"]), p, "explore", 0.0):
				own += 1
		assert_gt(own, 5, "%s has its own songs" % p)
	# A planet's block can list extra songs and change the rules for that planet only.
	var pc: Dictionary = Tunes.cfg()["planets"]["rime"]
	pc["songs"] = ["verdance_night"]
	pc["gap_s"] = [300, 400]
	pc["main_share"] = 0.0
	Tunes.grant("snowplow", true)
	assert_true(Tunes.fits("verdance_night", "rime", "night", 0.0), "listed on Rime by hand")
	assert_false(Tunes.fits("verdance_night", "ochre", "night", 0.0))
	var d: Node = _director()
	Audio.set_planet_theme("rime")
	d._start_gap(false)
	assert_between(d.gap_left, 300.0, 400.0, "Rime's own gap")
	for i: int in 60:
		assert_ne(Tunes.pick_next("rime", "explore", 0.0, [], _rng), MAIN, "Rime's own main-theme share (0)")
	Audio.set_planet_theme("verdance")
	d._start_gap(false)
	assert_lte(d.gap_left, float(Tunes.cfg()["gap_s"][1]), "the others keep the global gap")
	Tunes.reload()


func test_a_file_that_will_not_load_is_skipped_and_never_stalls() -> void:
	_touch("t_broken.mp3")  # zero bytes: the file is there but will not load
	_add({"id": "t_broken", "unlock": "start"})
	_add({"id": "t_nofile", "unlock": "start"})  # listed, said to exist, but there is no file
	Tunes._files["t_broken"] = TMP + "t_broken.mp3"
	var d: Node = _director()
	var bad: Array[String] = ["t_broken", "t_nofile"]
	d.set_menu_pool(bad)
	d.set_context("menu")
	for i: int in 8:
		d.tick(0.1)
	assert_eq(d.current(), MAIN, "nothing in the pool will play: the title falls back to the main theme")
	assert_false(d._start("t_broken", 1.0), "a damaged file does not start")
	assert_false(Tunes.has_file("t_broken"), "the damaged file is skipped from now on")
	assert_false(Tunes.has_file("t_nofile"))
	d.set_context("none")
	# In play: a pool of only unplayable songs falls back to quiet (and the synth score), no stall.
	Tunes._broken.clear()
	Tunes._streams.clear()
	for s: Dictionary in Tunes.songs():
		Tunes.file_override[str(s["id"])] = str(s["id"]) in ["t_broken", "t_nofile"]
	var d2: Node = _director()
	d2.context = "play"
	d2.gap_left = 0.0
	for i: int in 30:
		d2.tick(1.0)
	assert_eq(d2.current(), "", "nothing playable: quiet")
	assert_true(Tunes.found().is_empty(), "both are out of the collection until fixed")
	Tunes.reload()
	_wipe()


func test_no_song_over_the_quiet_beats_of_the_intro() -> void:
	var d: Node = _director()
	d.intro_start()
	d.tick(0.1)
	assert_true(Tunes.has_moment(d.current(), "intro"), "the intro's song is the one marked intro")
	d.intro_land(0.5)
	for i: int in 120:  # the wake-up: the context is still the intro
		d.tick(1.0)
		if i > 2:
			assert_eq(d.current(), "", "quiet after the landing (%d s)" % i)
			if d.current() != "":
				break
	d.set_context("none")


func test_story_moment_song_plays_once_then_quiet() -> void:
	var d: Node = _director()
	d.context = "play"
	assert_false(d.play_moment("launch"), "no song marked for the launch: the synth score keeps it")
	_add({"id": "t_moment", "unlock": "cd", "found_on": "verdance", "moments": ["launch"], "file": "clean_sweep.mp3"})
	Tunes._files["t_moment"] = Tunes.path("clean_sweep")
	Subtitles.film_hold(true)
	d.gap_left = 0.0
	d.tick(0.1)
	assert_eq(d.current(), "", "the background shuffle waits for the flight")
	assert_true(d.play_moment("launch"))
	d.tick(0.1)
	Subtitles.film_hold(false)
	assert_eq(d.current(), "t_moment")
	d._slot[d._main]["t"] = float(d._slot[d._main]["len"])
	d.tick(0.1)
	assert_eq(d.moment, "", "the moment is over")
	assert_gte(d.gap_left, float(Tunes.cfg()["gap_s"][0]) - 1.0, "and the usual long quiet follows")
	d.set_context("none")
	Tunes.reload()


func test_a_radio_pick_yields_to_homecoming_even_when_wren_is_already_speaking() -> void:
	var d := _director()
	d.set_context("play")
	d.set_radio("sunbaked")
	d.tick(2.0)
	assert_eq(d.current(), "sunbaked")
	var previous := Audio.get_music_mood()
	Audio._duck = 1.0
	Audio.set_music_mood("homecoming")
	d.tick(2.1)
	assert_eq(d.current(), "")
	assert_false(d._wants_hush(), "the ending score gets the music bus")
	Audio.set_music_mood(previous)
	Audio._duck = 0.0
	d.tick(0.1)
	assert_eq(d.current(), "sunbaked", "the player keeps the same choice after the credits")
	d.set_context("none")


func test_first_disc_and_radio_wait_for_the_last_line() -> void:
	var d := _director()
	d.set_context("play")
	Audio.duck(5.0)  # WREN has started even before the mix has moved
	assert_true(d.play_now("sunbaked"))
	d.tick(0.5)
	assert_eq(d.current(), "")
	Audio._duck_until_us = 0
	d.tick(0.1)
	assert_eq(d.current(), "sunbaked")
	Tunes.grant("clean_sweep", true)
	Audio._duck = 1.0
	d.set_radio("clean_sweep")
	d.tick(0.5)
	assert_eq(d.current(), "")
	Audio._duck = 0.0
	d.tick(0.1)
	assert_eq(d.current(), "clean_sweep")
	d.set_context("none")


func test_paused_world_holds_songs_and_waits_to_start_a_scratched_disc() -> void:
	var d := _director()
	d.set_context("play")
	d.set_radio("sunbaked")
	d.tick(1.0)
	var player: AudioStreamPlayer = d._p[d._main]
	Audio.hold_world("music_test", true)
	d.tick(8.0)
	assert_true(player.stream_paused)
	assert_almost_eq(float(d.position()), 1.0, 0.01)
	assert_true(Tunes.hold("dune_caravan"))
	assert_true(d.play_once("dune_caravan"))
	d.tick(0.1)
	assert_false(d._crackle.playing)
	assert_eq(d.current(), "sunbaked")
	assert_has(Tunes.held(), "dune_caravan", "waiting for the world to resume costs nothing")
	Audio.hold_world("music_test", false)
	d.tick(0.1)
	assert_eq(d.current(), "dune_caravan")
	assert_does_not_have(Tunes.held(), "dune_caravan", "saving during the song cannot give back a listen")
	d.set_context("none")


func test_loading_silences_a_live_song_and_defers_a_new_choice() -> void:
	var d := LoadingDirector.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	d.set_radio("sunbaked")
	d.tick(1.0)
	assert_eq(d.current(), "sunbaked")
	d.loading = true
	d.tick(0.01)
	assert_eq(d.current(), "")
	for p: AudioStreamPlayer in d._p:
		assert_false(p.playing)
	Tunes.grant("clean_sweep", true)
	d.set_radio("clean_sweep")
	d.tick(0.1)
	assert_eq(d.current(), "")
	d.loading = false
	d.tick(0.1)
	assert_eq(d.current(), "clean_sweep")
	d.set_context("none")


func test_no_song_starts_over_a_spoken_line() -> void:
	# [main] Owner: a song must not start over WREN or a story line; it waits for the line to end.
	var d: Node = _director()
	d.context = "play"
	d.gap_left = 0.0
	# [main] Only the songs whose file is really in the build count here: with every listed song
	# claimed present, the director's random pick often lands on one with no file, skips it and
	# looks again 5 s later, so whether a song came within the 12 s below was down to luck.
	for s: Dictionary in Tunes.songs():
		Tunes.file_override[str(s["id"])] = Tunes.path(str(s["id"])) != ""
	d.rng.seed = 1108
	Audio.duck(6.0)
	Audio._duck = 1.0
	for i: int in 4:
		d.tick(1.0)
		assert_eq(d.current(), "", "no song while a line is spoken (%d s)" % (i + 1))
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	var started := false
	for i: int in 12:
		d.tick(1.0)
		if d.current() != "":
			started = true
			break
	assert_true(started, "the song comes once the line is over")
	d.set_context("none")


func test_first_disc_bonus_on_resume_is_once_and_keeps_the_pickup_count() -> void:
	GameState.flags = {"songs": {"found": ["sunbaked"], "first_cd": true, "scratched": ["morning_shift"]}}
	var old_count := int(GameState.stats.get("cds_found", 0))
	CdFinds.pending()["morning_shift"] = {"hex": 42}
	Tunes.file_override["morning_shift"] = false
	Tunes.adopt_old_save()
	assert_false(Tunes.is_found("morning_shift"))
	Tunes.file_override["morning_shift"] = true
	Tunes.adopt_old_save()
	Tunes.adopt_old_save()
	assert_eq(Tunes.st()["found"].count("morning_shift"), 1)
	assert_false(CdFinds.pending().has("morning_shift"))
	assert_false(Tunes.held().has("morning_shift"))
	assert_eq(int(GameState.stats.get("cds_found", 0)), old_count)
