extends GutTest
## Playback and the small in-world remote use the same player profile. (Juno's outfits moved to the Locker, 15 Dec.)
const MiniPlayer := preload("res://ui/now_playing.gd")
const Controls := preload("res://ui/record_controls.gd")
var _flags: Dictionary
var _stats: Dictionary
var _picker: TunesPicker


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.stats = {}
	GameState.flags = {
		"locker_owned": true,
		"glim": {"found":true,"tiers":{"music":1},"owned":["hats:cap_red","glows:rose"]},
		"songs": {"first_cd":true,"found":["sunbaked","harbor_lights","pocket_orbit"]},
	}
	_picker = TunesPicker.new()
	add_child_autofree(_picker)
	_picker.open()
	await get_tree().process_frame
	await get_tree().process_frame


func after_each() -> void:
	_picker.close()
	GameState.flags = _flags
	GameState.stats = _stats
	await get_tree().process_frame


func test_skip_tracks_wraps_in_shelf_order_and_respects_portability() -> void:
	var ids := Tunes.found()
	ids.erase("sunbaked")
	var first := "sunbaked"
	assert_eq(Tunes.adjacent(first,1), ids.front())
	assert_eq(Tunes.adjacent(first,-1), ids.back())
	assert_eq(Tunes.adjacent(ids.back(),1), first)
	assert_eq(Tunes.adjacent("",-1), "")
	assert_eq(Tunes.adjacent("dune_caravan",1), "")
	assert_eq(Tunes.adjacent(first,0), "")
	assert_true(Tunes.hold("dune_caravan"))
	assert_ne(Tunes.adjacent(first,1), "dune_caravan")
	Glim.st()["tiers"]["music"] = 0
	assert_eq(Tunes.adjacent(first,1), "")
	assert_eq(Tunes.adjacent(first,-1), "")


func test_keyboard_steps_never_eat_modified_shortcuts() -> void:
	var remote := Controls.new()
	add_child_autofree(remote)
	for key in [KEY_BRACKETLEFT, KEY_BACKSLASH, KEY_BRACKETRIGHT]:
		var k := InputEventKey.new()
		k.keycode = key
		k.pressed = true
		assert_eq(remote.key_step(k), [KEY_BRACKETLEFT, KEY_BACKSLASH, KEY_BRACKETRIGHT].find(key)-1)
		k.ctrl_pressed = true
		assert_eq(remote.key_step(k), 2)
		k.ctrl_pressed = false
		k.echo = true
		assert_eq(remote.key_step(k), 2)


func test_now_playing_and_core_have_independent_space() -> void:
	for view in [Vector2(960,540),Vector2(1280,720),Vector2(1920,1080),Vector2(854,480),Vector2(1024,768)]:
		var core := Rect2((view.x-Hotbar.LEVEL_W)*0.5,view.y-HudReadable.SAFE-90,Hotbar.LEVEL_W,90)
		for touch in [false,true]:
			var player := MiniPlayer.placement(view,touch)
			assert_true(Rect2(Vector2.ZERO,view).encloses(player))
			assert_false(core.intersects(player),"Player clear of core at %s"%view)


func test_reopening_a_spent_disc_offers_pause_without_a_replay_row() -> void:
	const ID := "dune_caravan"
	var deck := Tunes.director()
	var context: String = deck.context
	var manual: bool = deck.manual
	var previous_duck := Audio._duck
	var previous_deadline := Audio._duck_until_us
	var previous_pause: bool = deck.paused
	var enabled: bool = Audio.music_enabled
	var original_volume := Vector2(Settings.master_volume,Settings.music_volume)
	_picker.close()
	deck.manual = true
	deck.set_paused(false)
	Audio._duck_until_us = 0
	Audio._duck = 0.5
	Audio.music_enabled = true
	Settings.master_volume = 0.7
	Settings.music_volume = 0.55
	deck.set_context("play")
	assert_true(Tunes.hold(ID))
	assert_true(Tunes.play_scratched(ID))
	assert_true(ID in Tunes.held(),"Speech has the floor and the CD has not started.")
	_picker.open()
	assert_not_null(_picker.row(ID))
	Audio._duck = 0.0
	deck.tick(0.05)
	_picker._refresh_audio(false)
	assert_null(_picker.row(ID))
	assert_true(_picker._remote.visible)
	_picker.close()
	assert_eq(deck.current(),ID)
	_picker.open()
	await get_tree().process_frame
	assert_eq(_picker._selected,ID)
	assert_null(_picker.row(ID))
	assert_true(_picker._remote.is_visible_in_tree())
	assert_false(_picker._action.visible)
	assert_true(_picker._remote.activate(0))
	assert_true(deck.listening_paused)
	assert_false(_picker._remote.activate(1))
	_picker.close()
	_picker.open()
	assert_true(_picker._remote.activate(0))
	assert_false(deck.listening_paused)
	assert_false(Tunes.play_scratched(ID))
	assert_eq(Tunes.play_count(ID),1)
	deck.set_radio(Tunes.OFF)
	_picker._refresh_audio(true)
	assert_ne(_picker._selected,ID)
	assert_null(_picker.row(ID))
	_picker.close()
	deck.set_radio("")
	deck.set_context(context)
	deck.manual = manual
	deck.set_paused(previous_pause)
	Audio._duck_until_us = previous_deadline
	Audio._duck = previous_duck
	Audio.music_enabled = enabled
	Settings.master_volume = original_volume.x
	Settings.music_volume = original_volume.y


## Owner, 15 Dec: "Locker only." The receiver plays music; Juno's looks are the Locker's.
func test_the_receiver_has_no_outfit_pages() -> void:
	for slot: String in TunesPicker.PAGES:
		assert_false(_picker._tabs[slot].visible, "%s is not on the receiver" % slot)
	var shell := Glim.worn("shells")
	_picker._styles("shells")
	await get_tree().process_frame
	assert_false(_picker._look.visible, "no outfit page opens")
	assert_eq(Glim.worn("shells"), shell)
	assert_true(_picker.is_open)
	GlimDirector.register_cosmetics()
	assert_true(CosmeticTargets.has("glim"), "Juno's looks are a Locker section")
