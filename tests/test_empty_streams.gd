extends GutTest
## A catalogue entry can survive a failed import. Give it no files so the real lazy loader
## returns the same empty list without requiring a broken asset in the project.

const Bank := preload("res://autoload/Audio.gd")
const ID: String = "test_absent_area_loop"

var _sounds: Dictionary
var _fetched: Dictionary
var _areas: Dictionary
var _read: bool


func before_each() -> void:
	_sounds = Audio._sounds
	_fetched = Audio._fetched
	_areas = AreaSounds._table
	_read = AreaSounds._read
	Audio._sounds = _sounds.duplicate()
	Audio._fetched = _fetched.duplicate()
	AreaSounds._table = _areas.duplicate()
	AreaSounds.table()[ID] = {"files": [], "loop": true, "gain_db": 0.0}


func after_each() -> void:
	Audio._sounds = _sounds
	Audio._fetched = _fetched
	AreaSounds._table = _areas
	AreaSounds._read = _read


func test_missing_area_loop_starts_no_player() -> void:
	var bank: Bank = autofree(Bank.new())
	assert_true(AreaSounds.is_loop(ID))
	bank.loop(ID, 1.0)
	assert_true(bank._fetched.has(ID))
	assert_false(bank._recorded_loops.has(ID))
	assert_false(bank._loop_players.has(ID))


func test_startup_skips_absent_and_empty_loops_and_keeps_a_generated_take() -> void:
	var bank: Bank = autofree(Bank.new())
	bank._register_recorded_loop("ice_slide")
	assert_false(bank._recorded_loops.has("ice_slide"))
	bank.override("lake_lap", [])
	bank._register_recorded_loop("lake_lap")
	assert_false(bank._recorded_loops.has("lake_lap"))
	var fallback := AudioStreamWAV.new()
	fallback.data = PackedByteArray([0, 0, 0, 0])
	bank.override("cradle_drive", [fallback])
	bank._register_recorded_loop("cradle_drive")
	assert_same(bank._recorded_loops["cradle_drive"], fallback)
	assert_eq(fallback.loop_mode, AudioStreamWAV.LOOP_FORWARD)


func test_empty_tv_recording_leaves_the_synthesized_bed_available() -> void:
	assert_true(Audio.has_sound(ID))
	assert_null(StorySfx.vision_recording(ID))
	assert_true(Audio._fetched.has(ID))
	assert_true(Audio.has_sound(ID), "the catalogue still lists it")
	assert_null(StorySfx.vision_recording(ID), "also on the next request")
	var replacement := AudioStreamWAV.new()
	replacement.data = PackedByteArray([0, 0, 0, 0])
	Audio.override(ID, [replacement])
	assert_same(StorySfx.vision_recording(ID), replacement)
	assert_eq(replacement.loop_mode, AudioStreamWAV.LOOP_FORWARD)
