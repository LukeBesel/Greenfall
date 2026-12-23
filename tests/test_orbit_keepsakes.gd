extends GutTest

var _old_profile: Dictionary
var _old_flags: Dictionary
var _old_persist: bool


func before_each() -> void:
	_old_profile = CradleMode.profile
	_old_persist = CradleMode.persist
	_old_flags = GameState.flags
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}


func after_each() -> void:
	CradleMode.profile = _old_profile
	CradleMode.persist = _old_persist
	GameState.flags = _old_flags


func test_the_map_keeps_a_single_record_for_the_earned_flight_and_return() -> void:
	var chart: SystemMap = autofree(SystemMap.new())
	var state := Homeward.state()
	state.pct["verdance"] = 0.16
	var available: Control = autofree(chart._planet_heading(0))
	assert_true(available is Label, "meeting the exit percentage alone earns no flight")
	state.beats.append(Homeward.ORBIT_LOG)
	var other: Control = autofree(chart._planet_heading(1))
	assert_true(other is Label)
	var flight: Control = chart._planet_heading(0)
	add_child_autofree(flight)
	var mark := flight.get_node_or_null("VerdanceEmblem") as SystemMap.OrbitEmblem
	assert_not_null(mark)
	if mark == null:
		return
	assert_true(mark.keepsake)
	assert_false(mark.restored)
	assert_lte(flight.get_combined_minimum_size().x, SystemMap.PANEL_W - 28, "title and emblem share one row")
	assert_lte(flight.get_combined_minimum_size().y, 32.0)
	state.pct["verdance"] = 1.0
	state.beats.append(Homeward.GREEN_LOG)
	var pending: Control = autofree(chart._planet_heading(0))
	assert_false(pending.get_node("VerdanceEmblem").restored, "let the restoration celebration bloom first")
	state.beats.append(Homeward.GREEN_SHOWN)
	CradleMode.profile = CradleMode.profile.duplicate(true)
	var full: Control = autofree(chart._planet_heading(0))
	assert_true(full.get_node("VerdanceEmblem").restored)
	assert_eq(full.get_child_count(), 2, "the leaf takes the place of the ship")
	assert_eq(Homeward.state().beats.size(), 3, "reading a record cannot award another one")


func test_the_codex_keeps_both_records_and_resets_the_art_between_entries() -> void:
	var book := CodexScreen.new()
	add_child_autofree(book)
	book._build_codex()
	var flight := Codex.entry("homeward:" + Homeward.ORBIT_LOG)
	var leaf := Codex.entry("homeward:" + Homeward.GREEN_LOG)
	assert_false(flight.is_empty())
	assert_false(leaf.is_empty())
	if flight.is_empty() or leaf.is_empty():
		return
	GameState.flags["codex"] = [flight.key]
	book._show_entry(flight)
	assert_true(book._d_mark.visible and not book._d_mark.restored)
	assert_false(book._d_icon.visible)
	book._show_entry(leaf)
	assert_false(book._d_mark.visible, "nothing revealed by a locked entry")
	assert_true(book._d_icon.visible and book._d_icon.kind == "lock")
	assert_false(book._d_art.visible, "not even its picture")
	GameState.flags.codex.append(leaf.key)
	book._show_entry(leaf)
	assert_true(book._d_mark.visible and book._d_mark.restored)
	assert_false(book._d_icon.visible)
	book._show_entry(flight)
	assert_true(book._d_mark.visible and not book._d_mark.restored)
	var other := Codex.shown().filter(func(e: Dictionary) -> bool: return e.cat != "homeward")
	GameState.flags.codex.append(other[0].key)
	book._show_entry(other[0])
	assert_true(book._d_art.visible, "its picture")
	assert_false(book._d_icon.visible, "in place of the icon")
	assert_false(book._d_mark.visible)
