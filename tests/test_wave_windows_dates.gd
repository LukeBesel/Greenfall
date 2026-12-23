extends GutTest
## A photo's time and an achievement's date are the player's own, like "last played" on the title: they
## were shown in UTC, so a photo taken at 20:00 in Berlin said 18:00, and an evening's achievement in
## America had the next day's date. (On a computer set to UTC there is no difference to see.)

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags


func test_a_photo_shows_the_time_on_the_players_clock() -> void:
	PhotoAlbum.st()["photos"] = [{"src": "", "thumb": "", "unix": Time.get_unix_time_from_system()}]
	var panel := ExtrasPanel.new()
	add_child_autofree(panel)
	panel.tab = "album"
	panel._album_photo = 0
	var clock: Array[String] = [Time.get_datetime_string_from_system(false, true)]
	PhotoAlbum.st()["photos"][0]["unix"] = Time.get_unix_time_from_system()
	panel._rebuild()
	clock.append(Time.get_datetime_string_from_system(false, true))  # the second may have changed
	var shown := _texts(panel).filter(func(t: String) -> bool: return t in clock)
	assert_eq(shown.size(), 1, "%s in %s" % [clock[0], _texts(panel)])


func test_an_achievement_has_the_players_date() -> void:
	var bias: int = Time.get_time_zone_from_system().get("bias", 0)
	var midnight: int = 20000 * 86400
	# Halfway between midnight here and midnight UTC: the two have different dates.
	GameState.flags["achievements"] = {"home_landed": float(midnight - bias * 30)}
	var book: CodexScreen = autofree(CodexScreen.new())
	var card: Button = autofree(book._achievement_card(Achievements.def("home_landed")))
	var day := Time.get_date_string_from_unix_time(midnight if bias >= 0 else midnight - 1)
	assert_true(_texts(card).any(func(t: String) -> bool: return t.ends_with(day)), "%s in %s" % [day, _texts(card)])


func _texts(n: Node) -> Array[String]:
	var out: Array[String] = []
	for l: Node in n.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return out
