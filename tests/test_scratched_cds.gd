extends GutTest
## Scratched discs have one listen per physical copy. The inventory changes
## when the stream starts, even if the player leaves before the break sound.

const LockerItems := preload("res://systems/locker_items.gd")
const Director := preload("res://audio/tunes_director.gd")
const ID := "dune_caravan"
const KEY := "s:" + ID

class Deck extends Director:
	var loading := false

	func _loading() -> bool:
		return loading


class Yard extends Node3D:
	var patch: Node3D
	var settings_open := false

	func any_modal_open() -> bool:
		return settings_open


class Prompt extends Node:
	var asked: Array[String] = []

	func ask(id: String) -> void:
		asked.append(id)


var _flags: Dictionary
var _stats: Dictionary
var _enabled: bool
var _volume: Vector2
var _duck: float
var _duck_until: int
var _deck: Deck
var _events: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_enabled = Audio.music_enabled
	_volume = Vector2(Settings.master_volume, Settings.music_volume)
	_duck = Audio._duck
	_duck_until = Audio._duck_until_us
	Audio.music_enabled = true
	Settings.master_volume = 0.7
	Settings.music_volume = 0.55
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	GameState.flags = {"songs": {"found": ["sunbaked"], "first_cd": true}}
	GameState.stats = {}
	_events.clear()
	_deck = Deck.new()
	_deck.manual = true
	add_child_autofree(_deck)
	_deck.set_context("play")
	_deck.scratch_started.connect(func(id: String) -> void: _events.append("start/" + id))
	_deck.scratch_finished.connect(func(id: String) -> void: _events.append("break/" + id))


func after_each() -> void:
	_deck.set_context("none")
	Audio.music_enabled = _enabled
	Settings.master_volume = _volume.x
	Settings.music_volume = _volume.y
	Audio._duck = _duck
	Audio._duck_until_us = _duck_until
	GameState.flags = _flags
	GameState.stats = _stats


func test_first_cd_popup_only_claims_live_autoplay() -> void:
	var id := Tunes.first_cd_id()
	var headline := tr("New CD found, playing now!")
	_deck.loading = true
	assert_true(_deck.play_now(id))
	assert_false(headline in Tunes.first_cd_text(id, _deck), "waiting for the world")
	_deck.loading = false
	_deck.tick(0.1)
	var live := Tunes.first_cd_text(id, _deck)
	assert_true(live.begins_with(headline))
	assert_string_contains(live, Tunes.title(id))
	assert_string_contains(live, Tunes.artist_name(id))
	assert_false(headline in Tunes.first_cd_text(ID, _deck))
	assert_true(_deck.toggle_listening())
	assert_false(headline in Tunes.first_cd_text(id, _deck))
	assert_true(_deck.toggle_listening())
	Settings.music_volume = 0.0
	assert_false(headline in Tunes.first_cd_text(id, _deck))
	Settings.music_volume = 0.55
	assert_true(Tunes.hold(ID))
	assert_true(_deck.play_once(ID))
	assert_false(headline in Tunes.first_cd_text(id, _deck))
	assert_false(headline in Tunes.first_cd_text(ID, _deck))
	assert_false(_deck.play_once(ID))
	assert_false(Tunes.is_found(ID))


func test_the_first_start_signal_already_saves_the_spent_disc() -> void:
	assert_true(Tunes.hold(ID))
	var saves: Array[String] = []
	_deck.song_started.connect(func(_id: String) -> void: saves.append(JSON.stringify(GameState.flags)))
	assert_true(_deck.play_once(ID))
	assert_false(_deck.play_once(ID))
	_deck.set_radio(Tunes.OFF)
	assert_eq(_deck.current(), "")
	assert_false(_deck._crackle.playing)
	GameState.flags = JSON.parse_string(saves.front())
	assert_does_not_have(Tunes.held(), ID)
	assert_false(_deck.play_once(ID))
	assert_false(Tunes.is_found(ID))
	assert_eq(Tunes.play_count(ID), 1)
	assert_eq(int(GameState.stats["scratched_cds_played"]), 1)
	assert_eq(_events, ["start/" + ID, "break/" + ID] as Array[String])


func test_cancelled_and_blocked_requests_keep_the_disc() -> void:
	assert_false(_deck.play_once(ID), "no disc")
	assert_true(Tunes.hold(ID))
	Audio.music_enabled = false
	assert_false(_deck.play_once(ID))
	Audio.music_enabled = true
	Settings.music_volume = 0.0
	assert_false(_deck.play_once(ID))
	Settings.music_volume = 0.55
	Settings.master_volume = 0.0
	assert_false(_deck.play_once(ID))
	Settings.master_volume = 0.7
	get_tree().paused = true
	assert_true(_deck.play_once(ID))
	assert_has(Tunes.held(), ID, "a modal also blocks the very first frame")
	_deck.set_radio(Tunes.OFF)
	get_tree().paused = false
	Audio._duck = 0.5
	assert_true(_deck.play_once(ID))
	assert_false(_deck.play_once(ID))
	_deck.tick(1.0)
	assert_eq(_deck.scratch, "")
	_deck.set_radio(Tunes.OFF)
	Audio._duck = 0.0
	_deck.tick(1.0)
	assert_true(_events.is_empty())
	assert_has(Tunes.held(), ID)
	assert_eq(Tunes.play_count(ID), 0)
	_deck.set_paused(true)
	assert_true(_deck.play_once(ID))
	GameState.flags = GameState.flags.duplicate(true)
	_deck.set_paused(false)
	_deck.tick(1.0)
	assert_true(_events.is_empty(), "the queued choice cannot spend another world's copy")
	assert_has(Tunes.held(), ID)


func test_departure_and_loading_never_spend_a_second_copy() -> void:
	assert_true(Tunes.hold(ID))
	assert_true(Tunes.hold(ID))
	assert_true(_deck.play_once(ID))
	_deck.play_moment("launch")
	_deck.set_context("none")
	assert_eq(Tunes.held().count(ID), 1)
	assert_eq(_events.size(), 2)
	_deck.set_context("play")
	assert_true(_deck.play_once(ID))
	_deck.loading = true
	_deck.tick(0.1)
	_deck.tick(0.1)
	assert_true(Tunes.held().is_empty())
	assert_eq(Tunes.play_count(ID), 2)
	assert_eq(_events.size(), 4)
	assert_eq(_deck.current(), "")


func _travel_with_case() -> void:
	var source := Tunes.st()
	var profile := {"current": 0}
	LockerItems.archive(profile, GameState.flags)
	profile["current"] = 1
	GameState.flags = {}
	LockerItems.restore(profile, GameState.flags, GameState.stats)
	_deck.carry_case_request(source)
	_deck.tick(0.1)  # the scene change is deferred
	_deck.loading = true
	_deck.tick(0.1)
	_deck.set_radio("", true)  # the old yard goes away
	_deck.set_context("none")
	_deck.tick(0.1)
	_deck.set_context("play")
	_deck.set_radio("sunbaked", true)  # the destination's saved selection
	_deck.tick(0.1)
	_deck.loading = false


func test_one_listen_waits_through_departure_loader_and_approach() -> void:
	assert_true(Tunes.hold(ID))
	Audio._duck = 1.0
	assert_true(_deck.play_once(ID), "WREN has the floor")
	Subtitles.film_hold(true)
	Audio._duck = 0.0
	_deck.tick(4.0)
	Subtitles.film_hold(false)
	assert_has(Tunes.held(), ID, "the line ended during the climb")
	_travel_with_case()
	Subtitles.film_hold(true)
	_deck.tick(4.0)
	assert_true(_events.is_empty())
	assert_eq(Tunes.play_count(ID), 0)
	assert_has(Tunes.held(), ID)
	Subtitles.film_hold(false)
	_deck.tick(0.1)
	_deck.tick(0.1)
	assert_eq(_events, ["start/" + ID] as Array[String])
	assert_eq(_deck.current(), ID)
	assert_eq(Tunes.play_count(ID), 1)
	assert_true(Tunes.held().is_empty())


func test_a_skip_to_landing_still_allows_stop_or_another_song_before_spending() -> void:
	assert_true(Tunes.hold(ID))
	for choice: String in [Tunes.OFF, "sunbaked"]:
		Subtitles.film_hold(true)
		assert_true(_deck.play_once(ID))
		Subtitles.film_hold(false)
		_travel_with_case()
		_deck.set_radio(choice)
		_deck.tick(0.1)
		assert_eq(_deck.current(), "" if choice == Tunes.OFF else choice)
		assert_true(_events.is_empty())
		assert_has(Tunes.held(), ID)
		assert_eq(Tunes.play_count(ID), 0)


func test_a_flight_never_exchanges_a_local_rubble_find_for_a_case_disc() -> void:
	assert_true(Tunes.hold(ID))
	CdFinds.pending()[KEY] = {"hex": 4, "scratched": true}
	var old_find := CdFinds.pending()
	Subtitles.film_hold(true)
	assert_true(_deck.play_once(ID, true))
	Subtitles.film_hold(false)
	_travel_with_case()
	_deck.tick(0.1)
	assert_has(old_find, KEY)
	assert_has(Tunes.held(), ID)
	assert_true(_events.is_empty())


func test_live_player_allows_music_only_while_the_line_is_suspended_and_ducks_on_return() -> void:
	var old_bar := Subtitles.current
	var captions := Settings.subtitles_enabled
	Settings.subtitles_enabled = true
	var yard := Yard.new()
	add_child_autofree(yard)
	var bar := Subtitles.new()
	yard.add_child(bar)
	bar.set_process(false)
	var picker := TunesPicker.new()
	picker.world = yard
	yard.add_child(picker)
	assert_true(Tunes.hold(ID))
	bar.queue_line("Radio check", "wren")
	assert_true(_deck.play_once(ID))
	Audio._duck_until_us = 0
	_deck.tick(0.1)
	assert_true(bar.is_busy("wren"))
	assert_eq(Tunes.play_count(ID), 0, "the line still has the floor when the duck ends")
	picker.open()
	assert_true(picker.is_open)
	assert_false(bar.visible)
	Audio.duck(1.0)
	_deck.tick(0.1)
	assert_has(Tunes.held(), ID, "an audible transition still blocks a new song")
	Audio._duck_until_us = 0
	bar._process(8.0)
	_deck.tick(0.1)
	assert_eq(_deck.current(), ID, "the suspended caption cannot block the player forever")
	assert_eq(Tunes.play_count(ID), 1)
	assert_true(bar.is_busy("wren"), "the speaker still owns the line")
	picker.close()
	# Let the normal deferred modal close restore the line and free disc rows.
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(bar.visible)
	assert_gt(Audio._duck_until_us, Time.get_ticks_usec(), "resume the dip for the remaining line")
	_deck.tick(0.1)
	assert_eq(Tunes.play_count(ID), 1)
	Subtitles.current = old_bar
	Settings.subtitles_enabled = captions


func test_master_unlocked_during_a_wait_remains_owned_and_replayable() -> void:
	assert_true(Tunes.hold(ID))
	_deck.set_paused(true)
	assert_true(_deck.play_once(ID))
	assert_true(Tunes.grant(ID, true))
	_deck.set_paused(false)
	_deck.tick(0.1)
	assert_true(_events.is_empty())
	assert_true(Tunes.is_found(ID))
	assert_true(Tunes.held().is_empty())
	_deck.set_radio(ID)
	assert_eq(_deck.current(), ID)
	assert_false(_deck.play_once(ID))
	assert_true(Tunes.is_found(ID))


func test_full_case_plays_from_the_saved_find_without_an_extra_slot() -> void:
	for i: int in Tunes.case_size():
		assert_true(Tunes.hold("clean_sweep"))
	CdFinds.pending()[KEY] = {"hex": 4, "hub": 0, "planet": "verdance", "scratched": true}
	_deck.set_paused(true)
	assert_true(_deck.play_once(ID, true))
	_deck.set_radio(Tunes.OFF)
	assert_has(CdFinds.pending(), KEY)
	assert_eq(Tunes.held().size(), Tunes.case_size())
	_deck.set_paused(false)
	assert_true(_deck.play_once(ID, true))
	assert_eq(Tunes.held().size(), Tunes.case_size())
	assert_does_not_have(CdFinds.pending(), KEY)
	assert_eq(Tunes.play_count(ID), 1)


func test_a_disc_left_in_rubble_waits_until_lumi_walks_back() -> void:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.patch = Node3D.new()
	yard.add_child(yard.patch)
	var prompt := Prompt.new()
	prompt.name = "ScratchedCdUI"
	yard.add_child(prompt)
	var finds := CdFinds.new()
	finds.world = yard
	finds._first_done = true
	yard.add_child(finds)
	finds.set_process(false)
	CdFinds.pending()[KEY] = {"hex": 4, "scratched": true}
	var node := Node3D.new()
	finds.add_child(node)
	finds._discs[KEY] = node
	yard.settings_open = true
	finds._process(0.2)
	assert_true(prompt.asked.is_empty(), "no pickup choice over Juno settings")
	yard.settings_open = false
	finds._process(0.2)
	finds._process(0.2)
	assert_eq(prompt.asked.size(), 1)
	assert_has(CdFinds.pending(), KEY)
	yard.patch.position.x = 5.0
	finds._process(0.2)
	yard.patch.position.x = 0.0
	finds._process(0.2)
	assert_eq(prompt.asked.size(), 2)
	assert_true(Tunes.hold(ID))
	finds._process(0.2)
	assert_does_not_have(CdFinds.pending(), KEY)
	assert_false(finds._discs.has(KEY))


func test_pickup_panel_displays_the_disc_and_focuses_the_choice_that_keeps_it() -> void:
	var panel := ScratchedCdUI.new()
	add_child_autofree(panel)
	CdFinds.pending()[KEY] = {"hex": 4, "scratched": true}
	Glim.set_found()
	panel.ask(ID)
	assert_string_contains(panel._ask_text.text, "just once")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(panel._keep.has_focus())
	assert_eq(panel._title.text, tr(Tunes.title(ID)))
	assert_eq(panel._credit.text, Tunes.credit(ID))
	assert_false(panel._bio.text.is_empty())
	assert_true(bool((panel._disc.material as ShaderMaterial).get_shader_parameter("damaged")))
	assert_true(panel._ask.get_global_rect().encloses(panel._keep.get_global_rect()))
	assert_false(panel._bio.get_global_rect().intersects(panel._ask_text.get_global_rect()))
	panel._keep.pressed.emit()
	assert_false(get_tree().paused)
	assert_has(Tunes.held(), ID)
	assert_does_not_have(CdFinds.pending(), KEY)
	for i: int in Tunes.case_size() - 1:
		assert_true(Tunes.hold("clean_sweep"))
	Settings.music_volume = 0.0
	CdFinds.pending()["s:morning_shift"] = {"hex": 5, "scratched": true}
	panel.ask("morning_shift")
	await get_tree().process_frame
	await get_tree().process_frame
	assert_true(panel._leave.has_focus())
	assert_true(panel._play.disabled)
	assert_eq(panel._ask_text.text, "A scratched CD breaks after one play.")
	assert_true(panel._keep.disabled)
	assert_false(panel._keep.visible)
	assert_false(panel._case_hint.text.is_empty())
	panel._leave.pressed.emit()
	assert_false(get_tree().paused)
	assert_has(CdFinds.pending(), "s:morning_shift")
	await get_tree().process_frame
	await get_tree().process_frame
	Settings.music_volume = 0.55
	panel.ask("morning_shift")
	assert_string_contains(panel._ask_hint.text, "come back later")
	panel._leave.pressed.emit()


func test_playing_a_scratched_disc_does_not_repeat_the_destination_at_start() -> void:
	var panel := ScratchedCdUI.new()
	add_child_autofree(panel)
	var spoken: Array[String] = []
	var listen := func(t: String, _kind: String) -> void: spoken.append(t)
	EventBus.toast.connect(listen)
	panel._on_started(ID)
	assert_eq(spoken.size(), 1)
	assert_string_contains(spoken[0], Tunes.title(ID))
	panel._on_finished(ID)
	assert_eq(spoken.size(), 2)
	assert_string_contains(spoken[1], ScratchedCdUI.hint_text(ID))
	EventBus.toast.disconnect(listen)


func test_pause_and_resume_hold_the_current_copy_without_spending_another() -> void:
	assert_true(Tunes.hold(ID))
	assert_true(Tunes.hold(ID))
	assert_true(_deck.play_once(ID))
	_deck.tick(0.25)
	var playhead := _deck.position()
	assert_gt(playhead, 0.0)
	assert_true(_deck.toggle_listening())
	assert_true(_deck.listening_paused)
	assert_true(_deck.on_air(), "The paused deck must keep its resume control")
	_deck.tick(_deck.track_length() + 10.0)
	assert_eq(_deck.position(), playhead)
	assert_eq(_deck.current(), ID)
	assert_eq(_events, ["start/" + ID] as Array[String])
	assert_true(_deck.toggle_listening())
	_deck.tick(0.125)
	assert_gt(_deck.position(), playhead)
	assert_eq(Tunes.held().count(ID), 1)
	assert_eq(Tunes.play_count(ID), 1)
	assert_eq(_events, ["start/" + ID] as Array[String])
	_deck.set_context("none")
	assert_eq(_events, ["start/" + ID, "break/" + ID] as Array[String])
	assert_eq(Tunes.held().count(ID), 1)
