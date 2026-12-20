extends GutTest
## X011: O078's first-CD card flag ("card_due" in the saved Tunes state) against the save round trip.
## Needs tools/opus/x011/O078_fixed.diff applied (production code is not changed on this branch):
## without it the card tests are pending.
## - A find with no card (tools/extras_roundtrip.gd, old-save adoption, tests) must not leave the flag
##   in the save: otherwise Continue shows the card and erases it, and the loaded state differs.
## - A card queued while speech holds it must survive a save and show once on Continue (O078's repro).

const SAVE := "user://x011_roundtrip.save"

var _saved: Dictionary
var _planet: String
var _prev_bar: Subtitles


func before_each() -> void:
	_saved = GameState.to_dict()
	GameState.new_game()
	_planet = PlanetCfg.current
	PlanetCfg.current = "verdance"
	_prev_bar = Subtitles.current


func after_each() -> void:
	GameState.from_dict(_saved)
	PlanetCfg.current = _planet
	Subtitles.current = _prev_bar
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _reload() -> void:
	assert_true(SaveManager.write_dict(SAVE, GameState.to_dict()), "save written")
	var d: Dictionary = SaveManager.read_dict(SAVE)
	assert_false(d.is_empty(), "save read")
	GameState.from_dict(d)


func _finds() -> CdFinds:
	var f := CdFinds.new()
	add_child_autofree(f)
	f.set_process(false)
	return f


func _fixed() -> bool:
	return "card_due" in FileAccess.get_file_as_string("res://planet/cd_finds.gd")


func test_a_find_without_a_card_leaves_the_saved_songs_unchanged_over_a_reload() -> void:
	if Tunes.first_cd_id() == "":
		pending("no first CD file in this build")
		return
	assert_true(Tunes.find_first_cd())
	assert_false(Tunes.st().has("card_due"), "only a queued card marks the card as due")
	var before: String = JSON.stringify(JSON.parse_string(JSON.stringify(Tunes.st())))
	_reload()
	var f := _finds()
	f._place_first()  # what Continue runs once the world is up
	assert_null(f.get_node_or_null("FirstCdCard"), "no card from a find that never queued one")
	assert_eq(JSON.stringify(Tunes.st()), before, "the songs state round trips (save_roundtrip shared_extras)")


func test_a_card_held_by_speech_survives_a_save_and_shows_once() -> void:
	if Tunes.first_cd_id() == "":
		pending("no first CD file in this build")
		return
	if not _fixed():
		pending("O078 (fixed) not applied")
		return
	var bar := Subtitles.new()
	add_child_autofree(bar)
	bar.set_process(false)
	Subtitles.current = bar
	bar.queue_line("Still speaking.", "wren")
	var f := _finds()
	assert_true(Tunes.find_first_cd())
	f._show_card(Tunes.first_cd_text(Tunes.first_cd_id()))
	assert_true(bool(Tunes.st().get("card_due", false)), "queued and waiting: due")
	_reload()
	f.queue_free()
	bar.clear()
	var g := _finds()
	g._place_first()
	assert_not_null(g.get_node_or_null("FirstCdCard"), "the card comes back after Continue")
	if g._waiting_card != null:
		g._reveal_card()
	assert_false(Tunes.st().has("card_due"), "shown: no longer due")
	_reload()
	g.queue_free()
	var h := _finds()
	h._place_first()
	assert_null(h.get_node_or_null("FirstCdCard"), "never twice")
