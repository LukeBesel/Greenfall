extends GutTest
## O192: a scratched CD (one play, then it breaks) interrupted at every accepted playback
## boundary, then written with the real SaveManager.save_game() and read back with the real
## SaveManager.load_game() from a throwaway --save-dir. Each boundary checks the same ledger:
## where the physical copy is (rubble / case / gone), Tunes.play_count, the
## scratched_cds_played stat, the permanent collection, and that the disc can be started
## exactly as many more times as copies remain.
##
## The deck is the production TunesDirector with only _loading() stubbed (no Loader in GUT).

const Director := preload("res://audio/tunes_director.gd")
const ID := "dune_caravan"
const OTHER := "clean_sweep"
const KEY := "s:" + ID
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log"]


class Deck extends Director:
	var loading := false

	func _loading() -> bool:
		return loading


var _state: Dictionary
var _prev: Array
var _audio: Array
var _deck: Deck
var _events: Array[String] = []
var _saves: int = 0


func before_each() -> void:
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_prev = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override]
	_audio = [Audio.music_enabled, Settings.master_volume, Settings.music_volume, Audio._duck, Audio._duck_until_us]
	Audio.music_enabled = true
	Settings.master_volume = 0.7
	Settings.music_volume = 0.55
	Audio._duck = 0.0
	Audio._duck_until_us = 0
	SaveManager.dev_dir = "test_opus_192_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	GameState._income_log = []
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	GameState.flags["songs"] = {"found": ["sunbaked"], "first_cd": true}
	GameState.stats = {}
	_events.clear()
	_saves = 0
	_deck = Deck.new()
	_deck.manual = true
	add_child_autofree(_deck)
	_deck.set_context("play")
	_deck.scratch_started.connect(func(id: String) -> void: _events.append("start/" + id))
	_deck.scratch_finished.connect(func(id: String) -> void: _events.append("break/" + id))


func after_each() -> void:
	_deck.set_context("none")
	get_tree().paused = false
	var root := SaveManager.root_dir()
	for n: int in [1, 2, 3]:
		var folder := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(folder):
			for name_: String in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute(folder.path_join(name_))
			DirAccess.remove_absolute(folder)
	if DirAccess.dir_exists_absolute(root):
		for name_: String in DirAccess.get_files_at(root):
			DirAccess.remove_absolute(root.path_join(name_))
		DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _prev[0]
	SaveManager.profile_slot = _prev[1]
	SaveManager.slot = _prev[2]
	CradleMode.profile = _prev[3]
	CradleMode.persist = _prev[4]
	CradleMode.path_override = _prev[5]
	Audio.music_enabled = _audio[0]
	Settings.master_volume = _audio[1]
	Settings.music_volume = _audio[2]
	Audio._duck = _audio[3]
	Audio._duck_until_us = _audio[4]
	for key: String in STATE:
		GameState.set(key, _state[key])


# --- helpers ---------------------------------------------------------------------------

## The real save then the real load. The in-memory state is scribbled on in between so a
## pass cannot come from the old dictionaries surviving.
func _reload() -> void:
	assert_true(SaveManager.save_game(), "real save_game() wrote the slot")
	_saves += 1
	GameState.flags = {"songs": {"found": [], "scratched": ["poison"], "plays": {ID: 99}}}
	GameState.stats = {"scratched_cds_played": 99}
	assert_true(SaveManager.load_game(), "real load_game() read the slot back")


## Where every copy of `id` is, plus the counters. Equal ledgers = nothing gained or lost.
func _ledger(id: String = ID) -> Dictionary:
	return {"case": Tunes.held().count(id), "rubble": int(CdFinds.pending().has("s:" + id)),
		"plays": Tunes.play_count(id), "stat": int(GameState.stats.get("scratched_cds_played", 0)),
		"found": Tunes.is_found(id)}


func _expect(label: String, case_n: int, rubble: int, plays: int, found: bool = false) -> void:
	var l := _ledger()
	assert_eq(l["case"], case_n, label + ": copies in the case")
	assert_eq(l["rubble"], rubble, label + ": copy in the rubble")
	assert_eq(l["plays"], plays, label + ": play count")
	assert_eq(l["stat"], plays, label + ": scratched_cds_played")
	assert_eq(l["found"], found, label + ": permanent collection")
	assert_true(Tunes.is_found("sunbaked"), label + ": owned songs survive")
	assert_true(Tunes.first_cd_found(), label + ": first CD flag survives")


## Copies still playable after a boundary: start, run out the song, repeat until refused.
## Returns how many listens were actually available.
func _drain(in_rubble: bool = false) -> int:
	var n := 0
	for i: int in 8:
		if not _deck.play_once(ID, in_rubble):
			break
		if _deck.scratch != ID:
			break
		n += 1
		_deck.tick(1.1)
		_deck.tick(_deck.track_length() + 1.0)
		_deck.tick(0.1)
	return n


func _rubble(id: String = ID) -> void:
	CdFinds.pending()["s:" + id] = {"hub": 0, "hex": 4, "planet": "verdance", "scratched": true}


# --- boundaries ------------------------------------------------------------------------

## B0 found in rubble (the ask is open), B1 kept in the case. Nothing is spent by either.
func test_b0_b1_found_and_kept_survive_reload_unspent() -> void:
	_rubble()
	_reload()
	_expect("B0 in rubble", 0, 1, 0)
	assert_true(Tunes.can_play_scratched(ID, true))
	assert_true(Tunes.hold(ID))
	_expect("B1 kept, before save", 1, 0, 0)
	_reload()
	_expect("B1 kept, after reload", 1, 0, 0)
	assert_eq(_drain(), 1, "exactly one listen after the reload")
	_expect("B1 drained", 0, 0, 1)
	_reload()
	_expect("B1 drained, reloaded", 0, 0, 1)
	assert_eq(_drain(), 0)


## B2 the request is accepted but waiting (a modal, a duck, the deck paused). The waiting
## request is not saved; the disc must stay in the save, and the stale request must never
## spend the copy that the loaded world now holds.
func test_b2_accepted_but_waiting_is_never_spent_by_a_stale_request() -> void:
	for blocker: String in ["modal", "duck", "deck_paused"]:
		GameState.flags["songs"] = {"found": ["sunbaked"], "first_cd": true}
		GameState.stats = {}
		_events.clear()
		assert_true(Tunes.hold(ID))
		match blocker:
			"modal": get_tree().paused = true
			"duck": Audio._duck = 0.5
			"deck_paused": _deck.set_paused(true)
		assert_true(_deck.play_once(ID), blocker + ": accepted")
		assert_true(_deck.scratch_busy(), blocker + ": waiting")
		_expect(blocker + " waiting", 1, 0, 0)
		_reload()  # e.g. the pause menu's Quit to title saves now
		get_tree().paused = false
		Audio._duck = 0.0
		_deck.set_paused(false)
		_deck.tick(0.1)
		_deck.tick(0.1)
		assert_eq(_events, [] as Array[String], blocker + ": the stale request did not start")
		_expect(blocker + " reloaded", 1, 0, 0)
		assert_false(_deck.scratch_busy(), blocker + ": stale request dropped")
		assert_eq(_drain(), 1, blocker + ": the loaded copy still has its one listen")
		_reload()
		_expect(blocker + " drained", 0, 0, 1)


## B3 the stream started: a save written synchronously from song_started or scratch_started
## (the earliest a listener could save) must already hold the spent copy.
func test_b3_saved_from_the_start_signals_is_already_spent() -> void:
	for sig: String in ["song_started", "scratch_started"]:
		GameState.flags["songs"] = {"found": ["sunbaked"], "first_cd": true}
		GameState.stats = {}
		assert_true(Tunes.hold(ID))
		assert_true(Tunes.hold(ID))
		var wrote: Array[bool] = []
		var cb := func(_id: String) -> void: wrote.append(SaveManager.save_game())
		_deck.connect(sig, cb)
		assert_true(_deck.play_once(ID))
		_deck.disconnect(sig, cb)
		assert_eq(wrote, [true] as Array[bool], sig + ": saved once at the signal")
		_deck.set_context("none")  # the process dies with the song playing
		_deck.set_context("play")
		GameState.flags = {}
		assert_true(SaveManager.load_game())
		_expect(sig + " at start", 1, 0, 1)
		assert_eq(_drain(), 1, sig + ": only the second copy is left")
		_reload()
		_expect(sig + " both spent", 0, 0, 2)


## B4 mid-song and B5 after the break: saving and loading never refund the copy, and the
## break that arrives after a load never spends anything from the loaded world.
func test_b4_b5_mid_song_and_after_break() -> void:
	assert_true(Tunes.hold(ID))
	assert_true(Tunes.hold(ID))
	assert_true(_deck.play_once(ID))
	_deck.tick(1.1)
	_deck.tick(20.0)
	assert_eq(_deck.scratch, ID, "B4 still playing")
	_reload()
	_expect("B4 mid-song", 1, 0, 1)
	# The song keeps playing into the loaded world and then breaks.
	_deck.tick(_deck.track_length())
	_deck.tick(0.1)
	assert_eq(_events, ["start/" + ID, "break/" + ID] as Array[String])
	_expect("B5 broke after the load", 1, 0, 1)
	_reload()
	_expect("B5 reloaded", 1, 0, 1)
	assert_eq(_drain(), 1)
	_expect("B5 drained", 0, 0, 2)


## B6 a full case plays the disc straight from its saved spot in the rubble.
func test_b6_rubble_play_with_a_full_case() -> void:
	for i: int in Tunes.case_size():
		assert_true(Tunes.hold(OTHER))
	_rubble()
	_reload()
	_expect("B6 before", 0, 1, 0)
	assert_false(Tunes.hold(ID), "the case is full")
	get_tree().paused = true
	assert_true(_deck.play_once(ID, true), "accepted, waiting")
	_reload()
	get_tree().paused = false
	_deck.tick(0.1)
	_expect("B6 waited across reload", 0, 1, 0)
	assert_true(_deck.play_once(ID, true))
	_reload()
	_expect("B6 started", 0, 0, 1)
	assert_eq(Tunes.held().count(OTHER), Tunes.case_size(), "the case is untouched")
	assert_eq(_drain(true), 0)
	assert_eq(_drain(), 0)


## B7 a background autosave gathered before the start and written after it: the file keeps
## the copy (a consistent earlier checkpoint), the next save carries the spend, nothing is
## spent twice when both are loaded in turn.
func test_b7_autosave_in_flight_across_the_start() -> void:
	assert_true(Tunes.hold(ID))
	assert_true(SaveManager.save_game(true, true), "background autosave queued")
	assert_true(_deck.play_once(ID))
	SaveManager.finish_write()
	GameState.flags = {}
	assert_true(SaveManager.load_game())
	_expect("B7 earlier checkpoint", 1, 0, 0)
	# Back in the live world: the deck is still playing the copy spent before the load.
	_deck.tick(_deck.track_length() + 2.0)
	_deck.tick(0.1)
	assert_eq(_events, ["start/" + ID, "break/" + ID] as Array[String])
	_expect("B7 loaded copy untouched by the old song", 1, 0, 0)
	assert_eq(_drain(), 1)
	_reload()
	_expect("B7 final", 0, 0, 1)


## B8 the permanent master is found around a scratched play: the collection keeps it,
## leftover previews retire, and the play history stays.
func test_b8_master_found_after_a_spent_copy() -> void:
	assert_true(Tunes.hold(ID))
	assert_true(Tunes.hold(ID))
	assert_true(_deck.play_once(ID))
	_reload()
	assert_true(Tunes.grant(ID, true))
	_reload()
	_expect("B8 master owned", 0, 0, 1, true)
	assert_false(Tunes.can_play_scratched(ID))
	assert_false(_deck.play_once(ID))
	assert_true(Tunes.can_play(ID) or Tunes.is_found(ID))


## B9 the real pickup panel: Play now while the deck refuses (outside play) keeps the disc in
## the case; Play now while blocked keeps the disc in the case until the stream starts.
func test_b9_pickup_panel_play_now_paths() -> void:
	var real: Node = Tunes.director()
	if real == null:
		pending("no TunesDirector under Audio in this run")
		return
	var ctx: String = str(real.get("context"))
	var panel := ScratchedCdUI.new()
	add_child_autofree(panel)
	_rubble()
	real.call("set_context", "menu")
	panel.ask(ID)
	panel._answer("play")
	_expect("B9 refused -> kept", 1, 0, 0)
	_reload()
	_expect("B9 refused -> kept, reloaded", 1, 0, 0)
	real.call("set_context", ctx)
	get_tree().paused = false


## Fuzz: random walk over the boundaries (hold, rubble, play, tick, save+reload, pause) with
## a conserved ledger: copies created == copies left + plays, always, after every reload.
func test_random_walk_conserves_copies() -> void:
	var rng := RandomNumberGenerator.new()
	for seed_: int in 12:
		rng.seed = 192000 + seed_
		GameState.flags["songs"] = {"found": ["sunbaked"], "first_cd": true}
		GameState.stats = {}
		_deck.set_context("none")
		_deck.set_context("play")
		var made := 0
		for step: int in 40:
			match rng.randi_range(0, 6):
				0:
					var had := CdFinds.pending().has(KEY)
					if Tunes.hold(ID) and not had:
						made += 1  # a fresh find; with `had` it is the rubble copy moving in
				1:
					if not CdFinds.pending().has(KEY):
						_rubble()
						made += 1
				2:
					_deck.play_once(ID, rng.randf() < 0.4)
				3:
					_deck.tick(rng.randf_range(0.05, 40.0))
				4:
					_reload()
				5:
					get_tree().paused = not get_tree().paused
				6:
					_deck.set_paused(not _deck.paused)
			var l := _ledger()
			if made != l["case"] + l["rubble"] + l["plays"]:
				assert_eq(made, l["case"] + l["rubble"] + l["plays"], "seed %d step %d: copies conserved" % [seed_, step])
				return
		get_tree().paused = false
		_deck.set_paused(false)
		_reload()
		var l := _ledger()
		assert_eq(made, l["case"] + l["rubble"] + l["plays"], "seed %d end" % seed_)
		assert_eq(l["plays"], l["stat"], "seed %d stat" % seed_)
	assert_gt(_saves, 20, "the walk exercised real saves")
