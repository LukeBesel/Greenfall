extends GutTest
## O194 (docs/opus/O194.md): who owns music playback across "Quit to title" followed by a
## different profile. Real profile files (SaveManager.set_profile + CradleMode.reload_for_profile
## + load_game, fixture as tests/test_opus_018.gd), the real TunesDirector child of Audio (driven
## by hand: manual = true), real Tunes / Radio / Glim rules. The full title-to-game run is
## tools/opus/o194 (real boot, real slice, per-frame sampling).
##
## Profiles: A (1) owns sunbaked, morning_shift, neon_gutters, clean_sweep and Glim's Music
## upgrade; B (2) owns sunbaked and morning_shift and Glim's Music upgrade; C (3) is brand new.
##
## Tests marked "finding" pin what the base does today and say so. Each passes on the base and
## on the proposed fix (they check the fixed behaviour when the fix is present).

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const A_SONG := "neon_gutters"  # owned by A only
const MAIN := "greenfall_main"

var _state: Dictionary
var _previous: Array
var _td: Node
var _td_keep: Dictionary
var _opened: bool
var _sunbaked_moments: Variant


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_194_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []
	_opened = Tunes._title_opened
	Tunes._title_opened = true
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	Audio.set_music_mood("explore")
	_td = Tunes.director()
	_td_keep = {}
	for k: String in ["manual", "context", "radio", "recent", "_ending_played", "menu_pool", "menu_first", "radio_source", "listener"]:
		_td_keep[k] = _td.get(k)
	_td.set("manual", true)
	_td.set("recent", [] as Array[String])
	_sunbaked_moments = Tunes.song("sunbaked").get("moments")
	_seed(1, ["sunbaked", "morning_shift", A_SONG, "clean_sweep"], true)
	_seed(2, ["sunbaked", "morning_shift"], true)
	_seed(3, [], false)


func after_each() -> void:
	_td.call("set_context", "none")
	for i: int in (_td.get("_slot") as Array).size():
		_td.call("_clear_slot", i)
	for k: String in _td_keep:
		_td.set(k, _td_keep[k])
	if _sunbaked_moments == null:
		Tunes.song("sunbaked").erase("moments")
	else:
		Tunes.song("sunbaked")["moments"] = _sunbaked_moments
	Audio.set_music_mood("explore")
	Tunes._title_opened = _opened
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2, 3]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


# --- Helpers --------------------------------------------------------------------------------

func _seed(p: int, cds: Array, glim_music: bool) -> void:
	SaveManager.set_profile(p)
	CradleMode.reload_for_profile()
	GameState.new_game()
	GameState.flags["intro_done"] = true
	if not cds.is_empty():
		Tunes.st()["first_cd"] = true
		Tunes.st()["found"] = cds.duplicate()
	if glim_music:
		Glim.set_found(true)
		(Glim.st()["tiers"] as Dictionary)["music"] = 1
	assert_true(SaveManager.save_game(false), "profile %d saved" % p)


## ProfilePicker._use / Continue: the profile switch and its world load.
func _use(p: int) -> void:
	SaveManager.set_profile(p)
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game(), "profile %d loads" % p)


func _tick(seconds: float) -> void:
	var t := 0.0
	while t < seconds:
		_td.call("tick", 0.1)
		t += 0.1


## MusicHooks._exit_tree + Radio._exit_tree (Glim's Music: the radio mode is kept) +
## main_menu._ready (Tunes.setup_title with the profile's Continue save).
func _quit_to_title() -> void:
	SaveManager.save_game(false)
	_td.call("set_context", "none")
	if not Tunes.glim_music():
		_td.call("set_radio", "", true)
	Tunes.setup_title(CradleMode.read_continue_save())
	_tick(0.5)


## The loading screen's edge in TunesDirector.tick (manual directors never see Loader.busy):
## every slot is cleared and story cues dropped, then the world starts its first gap.
func _load_world() -> void:
	for i: int in (_td.get("_slot") as Array).size():
		_td.call("_clear_slot", i)
	_td.set("moment", "")
	_td.set("_moment_id", "")
	_td.call("set_context", "play")
	_td.call("_start_gap", true)


## Radio.setup's _restore_selection on the new world (the yard's deck).
func _yard_restore() -> void:
	var r := Radio.new()
	r.call("_restore_selection")
	r.free()


func _a_plays_its_song() -> void:
	_use(1)
	_load_world()
	assert_true(Tunes.play(A_SONG), "A owns %s and Glim plays it anywhere" % A_SONG)
	Radio.st()["song"] = A_SONG  # Radio.play's own bookkeeping
	_tick(2.0)
	assert_eq(_td.call("current"), A_SONG, "A hears its own song")


# --- Tests ----------------------------------------------------------------------------------

## The real path is safe: B's yard deck restores B's own selection before B's world plays,
## and B can neither hear nor pick A's song. A gets its selection back afterwards.
func test_b_never_hears_a_song_after_the_yard_restore_and_a_gets_its_song_back() -> void:
	_a_plays_its_song()
	_quit_to_title()
	_use(2)
	assert_false(Tunes.can_play(A_SONG), "B cannot pick A's song")
	assert_false(Tunes.is_found(A_SONG), "B does not own A's song")
	_load_world()
	_yard_restore()
	_tick(30.0)
	assert_eq(str(_td.get("radio")), "", "B's deck: B's saved selection (none)")
	assert_ne(_td.call("current"), A_SONG, "B never hears A's song")
	_quit_to_title()
	_use(1)
	_load_world()
	_yard_restore()
	_tick(2.0)
	assert_eq(str(_td.get("radio")), A_SONG, "A's selection comes back from A's save")
	assert_eq(_td.call("current"), A_SONG, "and plays again")
	assert_true(Tunes.is_found(A_SONG), "A still owns it")


## Finding 1: the director's radio mode is process state. With Glim's Music it survives the title
## and is only overwritten by the next yard's restore. Without that restore, the director plays
## A's song for B: _drive_radio starts `radio` with no ownership check.
func test_finding_radio_mode_survives_the_title_into_another_profile() -> void:
	_a_plays_its_song()
	_quit_to_title()
	var kept := str(_td.get("radio"))
	_use(2)
	_load_world()
	_tick(5.0)  # no yard restore (the world has not built its deck yet, or has none)
	var heard := str(_td.call("current"))
	if kept == "":
		assert_ne(heard, A_SONG, "fixed: the title clears the deck, B hears nothing of A's")
	else:
		assert_eq(kept, A_SONG, "base: the title keeps A's deck selection")
		assert_eq(heard, A_SONG, "base: without the yard restore B would hear A's song")
		gut.p("O194 finding 1 (base): director.radio=%s survives the title; only Radio._restore_selection protects B" % kept)


## Finding 2: the title keeps playing the outgoing profile's title song after a profile switch;
## setup_title only changes the pool, and set_context("menu") is a no-op while already on the title.
func test_finding_title_song_of_a_continues_after_picking_b() -> void:
	_use(1)
	Tunes.setup_title(CradleMode.read_continue_save())
	_td.call("_start", A_SONG, 0.1)  # one of A's title picks
	_tick(1.0)
	assert_eq(_td.call("current"), A_SONG)
	SaveManager.set_profile(3)  # ProfilePicker._use(3), then main_menu reloads itself
	CradleMode.reload_for_profile()
	Tunes.setup_title(CradleMode.read_continue_save())
	assert_eq(_td.get("menu_pool"), [MAIN] as Array[String], "C's title pool: only the main theme")
	_tick(3.0)
	var heard := str(_td.call("current"))
	if heard == A_SONG:
		gut.p("O194 finding 2 (base): A's title song keeps playing for C until it ends")
		pass_test("base keeps A's title song")
	else:
		assert_ne(heard, A_SONG, "fixed: C's title fades A's song out")


## Finding 3 (design question): a profile whose title pool is only the main theme gets a silent
## title (songs and the hushed synth score) whenever the shared recent list ends on the main
## theme, e.g. a new profile returning from its first session, or after A's title.
func test_finding_main_only_title_after_return_is_silent() -> void:
	_td.set("recent", [MAIN] as Array[String])
	_use(3)
	Tunes.setup_title(CradleMode.read_continue_save())
	_tick(10.0)
	var heard := str(_td.call("current"))
	if heard == "":
		assert_true(bool(_td.get("hush")), "base: the synth score is hushed too")
		gut.p("O194 finding 3 (base): main-only title after a return is silent")
	else:
		assert_eq(heard, MAIN, "fixed: the main theme plays again on the title")


## Finding 4: _ending_played is never reset. With a song marked "ending" (data allows it), the
## first profile to reach Homecoming hears it; another profile in the same process does not.
func test_finding_ending_song_plays_for_the_first_profile_only() -> void:
	(Tunes.song("sunbaked") as Dictionary)["moments"] = ["title", "explore", "night", "ending"]
	_use(1)
	_load_world()
	Audio.set_music_mood("homecoming")
	_tick(1.0)
	assert_eq(_td.call("current"), "sunbaked", "A's ending: the ending song")
	Audio.set_music_mood("explore")
	_quit_to_title()
	_use(2)
	_load_world()
	_tick(0.5)
	Audio.set_music_mood("homecoming")
	_tick(1.0)
	var heard := str(_td.call("current"))
	if heard == "sunbaked":
		assert_eq(heard, "sunbaked", "fixed: B's ending plays its song")
	else:
		assert_true(bool(_td.get("_ending_played")), "base: the flag from A's ending blocks B's")
		gut.p("O194 finding 4 (base): B's ending song suppressed by A's _ending_played")


## Note: the shared recent list also decides Tunes.note_play. A song A heard last is not counted
## when it is the first song B hears (recent[-1] == id). Play counts only, never ownership.
func test_note_play_after_a_switch() -> void:
	_use(1)
	_load_world()
	assert_true(Tunes.play("sunbaked"))
	_tick(1.0)
	_quit_to_title()
	_td.set("recent", ["sunbaked"] as Array[String])  # A's last song, before the title picks one
	_use(2)
	_load_world()
	assert_true(Tunes.play("sunbaked"), "B owns sunbaked and plays it anywhere")
	_tick(1.0)
	assert_eq(_td.call("current"), "sunbaked")
	var n := Tunes.play_count("sunbaked")
	assert_true(n in [0, 1], "B's count is 0 (base, carried recent) or 1")
	if n == 0:
		gut.p("O194 note (base): B's first sunbaked not counted, A heard it last")
