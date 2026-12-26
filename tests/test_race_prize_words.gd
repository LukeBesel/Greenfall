extends GutTest
## Exercise the real finish methods and plates without building a course or a world.

const RacePlate := preload("res://planet/races/race_hud.gd")
const YardPlate := preload("res://planet/games/yard_hud.gd")
const Round := preload("res://planet/games/yard_game.gd")
const Rival := preload("res://planet/races/race_rival.gd")


class StillRival extends Rival:
	func cheer() -> void:
		pass


var _flags: Dictionary
var _stats: Dictionary
var _currencies: Dictionary
var _files: Dictionary
var _locale: String
var _pad: bool
var _held: bool
var _widest := 0.0
var _where := ""


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_currencies = GameState.currencies
	_files = Tunes.file_override
	_locale = TranslationServer.get_locale()
	_pad = Settings.last_input_pad
	_held = Subtitles.race_holds
	_widest = 0.0
	_where = ""


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _currencies
	Tunes.file_override = _files
	TranslationServer.set_locale(_locale)
	Settings.last_input_pad = _pad
	Subtitles.race_hold(_held)


func _reset() -> void:
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}
	Tunes.file_override = {}


func _width(label: Label, px: int) -> float:
	var font := label.get_theme_font("font")
	var longest := 0.0
	for line: String in label.text.split("\n"):
		longest = maxf(longest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x)
	return ceilf(longest)


func _check_row(hud: RacePlate, id: String) -> void:
	assert_true(hud._panel.visible, id)
	var row := hud._gate.get_parent() as HBoxContainer
	var pad := hud._panel.get_theme_stylebox("panel").get_minimum_size().x
	var fixed := pad + row.get_theme_constant("separation")
	# Largest text, then largest UI (which caps the additional text multiplier).
	for factor: float in [Settings.TEXT_SCALES[-1], 1.0]:
		var px := ReadableUI.size_for(RacePlate.LINE_PX, Settings.MIN_FONT_PX, factor)
		var logical := fixed + _width(hud._gate, px) + _width(hud._gap, px)
		var screen := logical * Access.HUD_TOTAL_MAX / factor
		if screen > _widest:
			_widest = screen
			_where = "%s at %d px" % [id, px]
		assert_lte(screen, 1280.0, "%s %.1f px" % [id, screen])


func _race(def: Dictionary, owned: bool) -> void:
	_reset()
	var id := str(def["id"])
	var prize: Dictionary = def["prize"]
	var expected: String
	var parts := int(prize.get("parts", 0))
	if prize.has("song"):
		var song := str(prize["song"])
		Tunes.file_override[song] = true
		Tunes.st()["first_cd"] = true
		if owned:
			Tunes.st()["found"] = [song]
			parts = int(prize["owned_parts"])
	if parts > 0:
		expected = tr("+%d Parts") % parts
	elif prize.has("song"):
		expected = tr("CD: %s") % Tunes.title(prize["song"])
	else:
		var hat := LumiStyle.option("head", prize["head"])
		expected = tr(str(hat["name"]))

	var r := Races.new()
	r.defs.append(def)
	r.hud = RacePlate.new()
	add_child(r.hud)
	r.hud.open(tr(str(def["name"])))
	var rival: StillRival
	if not Races.is_hunt(def):
		rival = StillRival.new()
		rival.name_ = Races.rival_name(def)
		r.add_child(rival)
	var light := Node3D.new()
	var guide := Node3D.new()
	r.add_child(light)
	r.add_child(guide)
	r.run = {"def": def, "rival": rival, "limit": def["rival_s"], "behind": def.get("behind_s", 0),
			"light": light, "guide": guide}
	Races.saved(id)["tries"] = 1 if owned else 2
	if rival != null and not owned:
		r._finish(float(def["rival_s"]) + float(r.run["behind"]) + 1.0)
		assert_false(Races.won(id), id)
		assert_false(r.hud._gap.text.contains(tr("You won: %s") % expected), id)

	r._finish(0.1)
	assert_true(Races.won(id), id)
	var bonus := "" if owned else "\n" + tr("Your best time")
	assert_eq(r.hud._gap.text, (tr("You won: %s") % expected) + bonus, id)
	assert_ne(r.hud._gate.text, "", id)
	_check_row(r.hud, id)
	if prize.has("song"):
		assert_true(Tunes.is_found(prize["song"]), id)
	if prize.has("head"):
		assert_has(GameState.flags["style_earned"], "head:%s" % prize["head"], id)
	Races.saved(id)["tries"] = 3
	r._finish(0.0)
	assert_eq(r.hud._gap.text, tr("Your best time"), id)
	assert_eq(roundi(GameState.get_currency(Currencies.PARTS).to_float()), parts, id)
	assert_eq(GameState.stats["races_won"], 1, id)
	r.hud.free()
	r.free()


func _play(yard: YardGames, def: Dictionary, points: int) -> void:
	yard.game = Round.new()
	yard.game.def = def
	yard.game.points = points
	yard.add_child(yard.game)
	yard._finish()


func _yard(def: Dictionary, together: bool, first_try: bool = false) -> void:
	_reset()
	var id := str(def["id"])
	var master := int(def["master"])
	var hat := LumiStyle.option("head", def["hat"])
	var hat_line: String = tr("You won: %s") % tr(str(hat["name"]))
	var yard := YardGames.new()
	yard.hud = YardPlate.new()
	add_child(yard.hud)
	yard.hud.open(tr(str(def["name"])))
	YardGames.saved(id)["tries"] = 1
	if not first_try:
		_play(yard, def, int(def["pass"]) - 1)
		assert_false(YardGames.won(id), id)
		assert_false(yard.hud._gap.text.contains(hat_line), id)
		YardGames.saved(id)["tries"] = 2
	_play(yard, def, master if together else int(def["pass"]))
	# A lucky hand and steady hands work by themselves: there is no button to name.
	var action: String = {"glide": "jump", "curve": "", "carry": ""}.get(def["perk"], "drop")
	assert_true(yard.hud._gate.text.contains(tr(str(def["unlock"]))), id)
	if action == "":
		assert_false(yard.hud._gate.text.contains("["), id)
	else:
		assert_true(yard.hud._gate.text.contains("[%s]" % Settings.glyph(action)), id)
	assert_false(yard.hud._gate.text.contains("{"), id)
	_check_row(yard.hud, id)
	if not together:
		assert_eq(yard.hud._gap.text, tr("Your best score"), id)
		_play(yard, def, master)
		assert_eq(yard.hud._gate.text, tr("Master score!"), id)
	var bonus := "" if first_try else "\n" + tr("Your best score")
	assert_eq(yard.hud._gap.text, hat_line + bonus, id)
	assert_has(GameState.flags["style_earned"], "head:%s" % def["hat"], id)
	_check_row(yard.hud, id)
	YardGames.saved(id)["tries"] = 4
	_play(yard, def, master + 1)
	assert_eq(yard.hud._gap.text, tr("Your best score"), id)
	assert_eq(yard.hud._gate.text, tr("Master score!"), id)
	assert_eq(GameState.stats["yard_games_won"], 1, id)
	yard.hud.free()
	(yard as Node).free()


func test_every_prize_on_the_result_including_the_owned_cd_substitute() -> void:
	for locale: String in ["en", "de"]:
		TranslationServer.set_locale(locale)
		if locale == "de":
			assert_ne(tr("Your best time"), "Your best time", "The German catalogue is active")
		Settings.last_input_pad = false
		_widest = 0.0
		assert_false(Races.all().is_empty())
		assert_false(YardGames.all().is_empty())
		for def: Dictionary in Races.all():
			_race(def, false)
			if (def["prize"] as Dictionary).has("song"):
				_race(def, true)
		for def: Dictionary in YardGames.all():
			_yard(def, true)
			_yard(def, false)
		assert_gt(_widest, 0.0)
		print("[prizes] %s, widest result row %.1f/1280 px, %s" % [locale, _widest, _where])


func test_moves_show_the_current_pad_binding() -> void:
	Settings.last_input_pad = true
	for def: Dictionary in YardGames.all():
		_yard(def, true, true)
