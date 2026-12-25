extends GutTest
## The radio on Verdance's landing deck: one CD somebody left in it, playable from the first minute,
## and stood beside the workbench by the first base upgrade.

const Quay := preload("res://planet/sites/quay_salvage.gd")

var _flags: Dictionary
var _world: Dictionary
var _hub: int
var _old_deck: Node


class Yard:
	extends Node3D
	var patch: Node3D
	var interactables: Interactables
	var at_bench: bool = false

	var bench := Vector3.ZERO

	func near_bench() -> bool:
		return at_bench

	func bench_pos() -> Vector3:
		return bench


func before_each() -> void:
	_flags = GameState.flags
	_world = GameState.world
	_hub = GameState.current_hub
	GameState.flags = {}
	GameState.world = {}
	GameState.current_hub = 0
	_old_deck = Tunes.director()
	_old_deck.set_context("play")
	_old_deck.set_radio("")


func after_each() -> void:
	_old_deck.set_radio("")
	_old_deck.set_context("none")
	_old_deck.set("radio_source", null)
	_old_deck.set("listener", null)
	GameState.flags = _flags
	GameState.world = _world
	GameState.current_hub = _hub


## A flat yard with Lumi `away` metres from the radio.
func _yard(away: float = 0.0) -> Radio:
	var y := Yard.new()
	add_child_autofree(y)
	y.patch = Node3D.new()
	y.add_child(y.patch)
	y.interactables = Interactables.new()
	y.add_child(y.interactables)
	var r := Radio.new()
	y.add_child(r)
	r.setup(y)
	y.patch.global_position = r._anchor.global_position + Vector3(away, 0, 0)
	return r


func test_the_disc_is_the_main_theme_and_not_the_first_cd() -> void:
	var id := Tunes.radio_disc()
	assert_eq(id, Tunes.main_id())
	assert_ne(id, Tunes.first_cd_id())
	assert_true(Treasures.cd_hidden("verdance", "old_town_at_rest"), "Old Town at Rest still waits at a base")


func test_a_new_game_plays_just_that_song_at_the_radio() -> void:
	var r := _yard()
	var id := Tunes.radio_disc()
	assert_true(r.starter)
	assert_true(r.visible, "it lies there from the start")
	assert_true(r.on_floor())
	assert_false(YardBuilds.built("radio"))
	assert_false(YardBuilds.listed("radio", 2), "nothing to buy")
	assert_true(Tunes.radio_disc_ready())
	assert_false(Tunes.can_play("clean_sweep"))
	assert_false(Tunes.can_play(Tunes.SHUFFLE))
	r._open_player()
	assert_eq(Radio.playing(), id)
	assert_eq(Tunes.radio_mode(), id)
	assert_false(Tunes.radio_open(), "playing it does not open the collection")
	assert_true(Radio.play(Tunes.OFF))
	assert_eq(Radio.playing(), "", "stopping it leaves the first CD's music free to start")


func test_on_the_deck_the_workbench_keeps_its_key() -> void:
	var r := _yard()
	var y := r.world as Yard
	assert_ne(y.interactables.prompt(y.patch.global_position), "")
	y.at_bench = true
	assert_eq(y.interactables.prompt(y.patch.global_position), "", "E fixes the bench")
	GameState.world["hub_level"] = 2
	r.set_built(true, false)
	# Beside the bench (2.8 m from it, as in the yard) it answers in front of itself, and not near the bench.
	var front := r._anchor.global_position
	y.bench = front + Vector3(0, 0, 2.8)
	assert_ne(y.interactables.prompt(front), "", "in front of the radio")
	y.patch.global_position = front + Vector3(0, 0, 1.0)  # 1.8 m from the bench, and nearer to the radio
	assert_eq(y.interactables.prompt(y.patch.global_position), "", "the bench keeps E close by")


func test_it_needs_lumi_beside_it() -> void:
	_yard(8.0)
	assert_false(Tunes.radio_disc_ready())
	assert_false(Radio.play(Tunes.radio_disc()))


func test_the_player_lists_only_the_disc_before_the_first_cd() -> void:
	_yard()
	var picker := TunesPicker.new()
	add_child_autofree(picker)
	assert_true(picker.can_open())
	picker.open()
	assert_eq(picker._list.get_child_count(), 1)
	assert_not_null(picker.row(Tunes.radio_disc()))
	picker.close()


func test_a_save_that_played_the_old_disc_gets_the_new_one() -> void:
	GameState.flags["radio"] = {"unlocked": [], "song": "old_town_at_rest"}
	var r := _yard()
	assert_eq(Radio.playing(), "")
	assert_eq(Tunes.radio_mode(), "")
	r._open_player()
	assert_eq(Radio.playing(), Tunes.radio_disc())


func test_a_found_old_town_at_rest_stays_on() -> void:
	GameState.flags["songs"] = {"found": [Tunes.first_cd_id(), "old_town_at_rest"], "first_cd": true}
	GameState.flags["radio"] = {"unlocked": [], "song": "old_town_at_rest"}
	_yard()
	assert_eq(Radio.playing(), "old_town_at_rest")


func test_the_first_cd_waits_for_five_minutes_of_play() -> void:
	var after := float(Tunes.first_cd_cfg()["after_s"])
	assert_between(after, 240.0, 300.0)
	assert_false(CdFinds.first_due())
	Tunes.st()["first_s"] = after - 1.0
	assert_false(CdFinds.first_due())
	Tunes.st()["first_s"] = after
	assert_true(CdFinds.first_due())


func test_the_first_upgrade_moves_it_and_old_saves_get_it_moved() -> void:
	var r := _yard()
	assert_false(r.is_tidy())
	GameState.world["hub_level"] = 2
	assert_true(YardBuilds.built("radio"))
	r.set_built(true, false)
	assert_true(r.is_tidy())
	assert_false(r.on_floor())
	var bought := _yard()
	assert_true(bought.is_tidy(), "a base already upgraded loads with it beside the workbench")


func test_a_saved_song_comes_back_on() -> void:
	GameState.flags["radio"] = {"unlocked": [], "song": Tunes.radio_disc()}
	_yard()
	assert_eq(Tunes.radio_mode(), Tunes.radio_disc())


func test_the_random_songs_take_over_once_lumi_is_far_away() -> void:
	var r := _yard()
	var id := Tunes.radio_disc()
	assert_true(Radio.play(id))
	(r.world as Yard).patch.global_position += Vector3(60, 0, 0)
	_old_deck._drive_radio({"id": "", "t": 0.0, "len": 0.0}, true, 4.0)
	assert_eq(Radio.playing(), id, "before the first CD it stays on for the way back")
	GameState.flags["songs"] = {"found": [Tunes.first_cd_id()], "first_cd": true}
	_old_deck._drive_radio({"id": "", "t": 0.0, "len": 0.0}, true, 4.0)
	assert_eq(Radio.playing(), "")


## A song picked at the player goes on unheard when Lumi walks off, and it kept the rewards' little tunes silent as well.
func test_a_song_out_of_earshot_leaves_the_rewards_their_tunes() -> void:
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	GameState.flags["songs"] = {"found": [Tunes.first_cd_id(), "morning_shift"], "first_cd": true}
	var r := _yard()
	assert_true(Radio.play("morning_shift"))
	await wait_process_frames(5)
	assert_eq(Tunes.now_playing(), "morning_shift")
	assert_false(Audio.can_sting(), "beside the player the song has the music")
	(r.world as Yard).patch.global_position += Vector3(60, 0, 0)
	await wait_process_frames(5)
	assert_eq(Tunes.now_playing(), "morning_shift", "it waits for him")
	assert_true(Audio.can_sting(), "60 m away it can't be heard")


func test_other_planets_still_buy_theirs() -> void:
	GameState.current_hub = 1
	var r := _yard()
	assert_false(r.starter)
	assert_false(r.visible)
	assert_true(YardBuilds.listed("radio", 2))


func test_the_radio_is_not_litter() -> void:
	var deck: Node3D = Quay.new()
	add_child_autofree(deck)
	for id: int in deck._pieces:
		assert_ne(Quay.SCRAPS[id][0], "wave_radio")
