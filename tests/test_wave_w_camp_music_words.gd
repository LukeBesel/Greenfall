extends GutTest
## The music page is built once with the world. Five of its words were only set then: after a change of
## language in the settings they stayed in the old one, next to a page in the new one.

var _locale: String
var _flags: Dictionary
var _stats: Dictionary
var _upgrades: Dictionary
var _picker: TunesPicker


func before_each() -> void:
	_locale = TranslationServer.get_locale()
	_flags = GameState.flags
	_stats = GameState.stats
	_upgrades = GameState.upgrades
	GameState.flags = {"songs": {"found": ["sunbaked", "harbor_lights", "pocket_orbit"], "first_cd": true}}
	GameState.stats = {}
	GameState.upgrades = {}
	TranslationServer.set_locale("de")
	_picker = TunesPicker.new()
	add_child_autofree(_picker)


func after_each() -> void:
	_picker.close()
	if Tunes.director():
		Tunes.director().set_radio("")
	TranslationServer.set_locale(_locale)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.upgrades = _upgrades
	# Audio releases the world's paused streams in its next process tick.
	await get_tree().process_frame
	await get_tree().process_frame


func _check(lang: String) -> void:
	TranslationServer.set_locale(lang)
	_picker.open()
	assert_true(_picker.is_open)
	await wait_process_frames(2)
	assert_eq(_picker._fits[0].text, tr("Forward"), lang)
	assert_eq(_picker._fits[1].text, tr("Backward"), lang)
	assert_eq(_picker._page_left.accessibility_name, tr("Previous"), lang)
	assert_eq(_picker._page_right.accessibility_name, tr("Next"), lang)
	assert_eq(_picker._volume.accessibility_name, tr("Music volume"), lang)
	_picker.close()


func test_the_music_page_follows_a_change_of_language() -> void:
	var german := tr("Forward")
	assert_ne(german, "Forward", "the German words are loaded")
	await _check("de")
	await _check("fr")
	assert_ne(tr("Forward"), german, "French has its own word")
	await _check("en")
