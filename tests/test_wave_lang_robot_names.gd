extends GutTest
## The Bot Bay's robot upgrades ("Haul Bug: Speed") are put together from two names when the game
## starts. After another language was picked in Settings they stayed in the old one until the next start.

const ID := "bot_haulbug_speed"

var _was: String


func before_each() -> void:
	_was = Settings.language


func after_each() -> void:
	_pick(_was)


func _pick(code: String) -> void:
	Settings.language = code
	Settings.apply_language()


func test_robot_upgrades_are_named_in_the_language_just_picked() -> void:
	for code: String in ["de", "fr", "ja", "en"]:
		_pick(code)
		var robot := tr(str(Economy.robots["haulbug"]["name"]))
		var want := "%s: %s" % [robot, tr("Speed")]
		assert_eq(str(Economy.upgrade_defs[ID]["name"]), want, code)
		assert_eq(str(BenchLists._upgrade_item(ID, "fleet")["name"]), want, "the row at the Bot Bay in %s" % code)
		assert_eq(BenchLists.upgrade_description(ID, 1.0), tr("Every %s you have.") % robot, "and the line under it")


func test_only_the_words_change() -> void:
	_pick("en")
	var before: Dictionary = (Economy.upgrade_defs[ID] as Dictionary).duplicate(true)
	_pick("de")
	assert_eq(str(Economy.upgrade_defs[ID]["name"]), "Haul Bug: Tempo")
	for key: String in before:
		if key != "name" and key != "desc":
			assert_eq(Economy.upgrade_defs[ID][key], before[key], key)
