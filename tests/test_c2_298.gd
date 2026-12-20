extends GutTest
## [C298] One-use (scratched) disc consumption across interrupted transitions, with REAL on-disk
## saves (throwaway SaveManager.dev_dir profile, as in test_c2_297) and a silent director mock
## (the Deck subclass of test_scratched_cds.gd: manual ticks, headless dummy audio, no world).
## test_scratched_cds.gd already proves the in-memory rules (spend at stream start, cancel keeps
## the disc, departure/loader never spend twice). This file adds the disk: for each interruption
## point, what does a reboot from the newest save hold?
##   waiting : request queued behind a loader/modal, save + kill  -> disc still held (nothing spent)
##   started : stream started, focus-out save during the crackle -> disc gone, play_count 1, no relisten
##   no-save : stream started, killed before any save            -> disc back (one extra listen, no loss)
##   rubble  : the same three points for a disc played from its saved rubble spot
##   transit : request carried through set_context("none") with a save in the gap -> still exactly one copy
## Evidence class: forced state + simulated playback through production paths (TunesDirector.play_once,
## Tunes.spend_scratched, SaveManager.save_game/load_game). Not a playthrough.

const Director := preload("res://audio/tunes_director.gd")
const ID := "dune_caravan"
const KEY := "s:" + ID
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log"]


class Deck extends Director:
	var loading := false

	func _loading() -> bool:
		return loading


var _state: Dictionary
var _previous: Array
var _audio: Array
var _deck: Deck


func before_each() -> void:
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override]
	_audio = [Audio.music_enabled, Settings.master_volume, Settings.music_volume, Audio._duck, Audio._duck_until_us]
	Audio.music_enabled = true
	Settings.master_volume = 0.7
	Settings.music_volume = 0.55
	Audio._duck = 0.0
	Audio._duck_until_us = 0
	SaveManager.dev_dir = "c2_298_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	GameState._income_log = []
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(Tunes.find_first_cd(), "first CD found (scratched discs need it)")
	_deck = Deck.new()
	_deck.manual = true
	add_child_autofree(_deck)
	_deck.set_context("play")


func after_each() -> void:
	if is_instance_valid(_deck):
		_deck.set_context("none")
	get_tree().paused = false
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	var folder := SaveManager.profile_dir(1)
	if DirAccess.dir_exists_absolute(folder):
		for name_: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(name_))
		DirAccess.remove_absolute(folder)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Audio.music_enabled = _audio[0]
	Settings.master_volume = _audio[1]
	Settings.music_volume = _audio[2]
	Audio._duck = _audio[3]
	Audio._duck_until_us = _audio[4]
	for key: String in STATE:
		GameState.set(key, _state[key])


## Kill the process (memory gone, the deck too) and boot from the newest file.
func _reboot() -> void:
	_deck.set_context("none")
	GameState.new_game()
	assert_true(SaveManager.load_game(), "reload from disk")
	_deck.set_context("play")


func _copies(in_rubble: bool) -> int:
	return int(CdFinds.pending().has(KEY)) if in_rubble else Tunes.held().count(ID)


func _put(in_rubble: bool) -> void:
	if in_rubble:
		CdFinds.pending()[KEY] = {"hex": 4, "hub": 0, "planet": "verdance", "scratched": true}
	else:
		assert_true(Tunes.hold(ID), "disc into the case")


func test_c298_waiting_request_saved_then_killed_keeps_the_disc() -> void:
	for in_rubble: bool in [false, true]:
		_put(in_rubble)
		var count0 := Tunes.play_count(ID)
		_deck.set_paused(true)  # a modal holds the first frame: the request waits
		assert_true(_deck.play_once(ID, in_rubble), "request accepted (rubble=%s)" % in_rubble)
		assert_eq(_copies(in_rubble), 1, "nothing spent while waiting")
		SaveManager._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
		_reboot()
		assert_eq(_copies(in_rubble), 1, "waiting+save+kill: the disc is still there (rubble=%s)" % in_rubble)
		assert_eq(Tunes.play_count(ID), count0, "no listen counted while waiting")
		assert_false(Tunes.is_found(ID), "a scratched disc never joins the collection")
		_deck.set_paused(false)
		assert_true(_deck.play_once(ID, in_rubble), "it can still be played after the reboot")
		assert_eq(_copies(in_rubble), 0, "and that listen spends it")
		_deck.set_radio(Tunes.OFF)


func test_c298_started_then_focus_out_save_spends_exactly_one_copy_on_disk() -> void:
	for in_rubble: bool in [false, true]:
		_put(in_rubble)
		if not in_rubble:
			_put(false)  # two copies in the case: exactly one may go
		var before := _copies(in_rubble)
		var count0 := Tunes.play_count(ID)
		assert_true(_deck.play_once(ID, in_rubble), "stream starts (rubble=%s)" % in_rubble)
		assert_eq(_deck.scratch, ID, "crackle playing")
		SaveManager._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)  # the toast/crackle is still on
		_reboot()
		assert_eq(_copies(in_rubble), before - 1, "started+save+kill: exactly one copy spent on disk (rubble=%s)" % in_rubble)
		assert_eq(Tunes.play_count(ID), count0 + 1, "one listen recorded")
		assert_eq(_deck.scratch, "", "nothing resumes the crackle after a reboot")
		if in_rubble:
			assert_false(_deck.play_once(ID, true), "no second listen from the same rubble spot")
		Tunes.held().clear()


func test_c298_started_then_killed_before_any_save_returns_the_disc() -> void:
	# No-loss direction: the disk never saw the spend, so the copy returns (one extra listen).
	for in_rubble: bool in [false, true]:
		_put(in_rubble)
		assert_true(SaveManager.save_game(false), "S0 holds the disc")
		assert_true(_deck.play_once(ID, in_rubble))
		assert_eq(_copies(in_rubble), 0, "spent in memory")
		_reboot()
		assert_eq(_copies(in_rubble), 1, "kill before save: disc back, never lost (rubble=%s)" % in_rubble)
		assert_eq(Tunes.play_count(ID), 0, "and the lost listen is not counted")
		if in_rubble:
			CdFinds.pending().erase(KEY)
		else:
			Tunes.held().clear()
		assert_true(SaveManager.save_game(false))


func test_c298_start_signal_listener_that_saves_writes_the_spent_state() -> void:
	# tunes_director.gd:657 spends before song_started because listeners may save synchronously.
	_put(false)
	var wrote: Array[bool] = []
	_deck.song_started.connect(func(_id: String) -> void: wrote.append(SaveManager.save_game(false)))
	assert_true(_deck.play_once(ID))
	assert_eq(wrote, [true] as Array[bool], "the listener saved during the start")
	_reboot()
	assert_eq(_copies(false), 0, "the save written inside the start signal already lacks the disc")
	assert_eq(Tunes.play_count(ID), 1)


func test_c298_departure_with_a_save_in_the_loader_gap_keeps_one_copy() -> void:
	_put(false)
	_deck.loading = true
	assert_true(_deck.play_once(ID), "request queued behind the loader")
	_deck.set_context("none")  # departure: the request is dropped, never spent
	assert_true(SaveManager.save_game(false), "the loader's save")
	_reboot()
	assert_eq(_copies(false), 1, "departure+save+kill: the copy is still in the case")
	_deck.loading = false
	assert_true(_deck.play_once(ID))
	_deck.tick(0.1)
	assert_eq(_copies(false), 0)
	assert_true(SaveManager.save_game(false))
	_reboot()
	assert_eq(_copies(false), 0, "after a real listen the copy stays spent")
	assert_false(_deck.play_once(ID), "no listen left")
