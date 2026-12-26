extends GutTest
## Keep TideFun.gift and the wallet real. Capture only what the player reads on the board.

const Fun := preload("res://planet/planets/tidewell/fun.gd")
const Favours := preload("res://planet/planets/tidewell/fun_favours.gd")
const Words := preload("res://planet/planets/tidewell/fun_favours_words.gd")
const KEEP := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "unknown_keys", "created_unix", "saved_unix", "_income_log", "_crew_sales"]
const DRAWING := "A small robot with very long arms, in ink and boat paint. Under it, in careful letters, a thank you."


class Harbour extends "res://planet/planets/tidewell/fun.gd":
	var paper: String = ""
	var words: String = ""

	func page(_header: String, _title: String, body: String, kind: String = "letter") -> void:
		paper = kind
		words = body


var _keep: Dictionary = {}
var _planet: String
var _locale: String
var _sea: Harbour
var _board: Favours


func before_each() -> void:
	_planet = PlanetCfg.current
	_locale = TranslationServer.get_locale()
	for key: String in KEEP:
		_keep[key] = GameState.get(key)
	GameState._income_log = []
	GameState._crew_sales = []
	GameState.new_game()
	PlanetCfg.current = Fun.PLANET
	TranslationServer.set_locale("en")
	_sea = Harbour.new()
	_new_board()


func _new_board() -> void:
	_board = Favours.new()
	_board.fun = _sea
	_board.id = "favours"


func after_each() -> void:
	_board.free()
	_sea.free()
	for key: String in KEEP:
		GameState.set(key, _keep[key])
	PlanetCfg.current = _planet
	TranslationServer.set_locale(_locale)


func _reload() -> void:
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(saved)
	_board.free()
	_new_board()


func _complete(fav: String, expected: int) -> String:
	_board._open(fav)
	var salt: float = GameState.get_currency("cubes").to_float()
	var parts: float = GameState.get_currency("parts").to_float()
	_board.finish(fav, Vector3.UP * 1300.0)
	var received := roundi(GameState.get_currency("cubes").to_float() - salt)
	var count := roundi(GameState.get_currency("parts").to_float() - parts)
	assert_eq(received, expected, fav)
	assert_eq(count, 30, fav)
	var line: String = "Paid  +" + Currencies.exact_text(received) + " salt  +%d Parts" % count
	_board._read(fav)
	assert_eq(_sea.paper, "drawing")
	assert_eq(_sea.words, DRAWING + "\n\n" + line, fav)
	return _sea.words


func test_drawing_keeps_the_payment_after_a_save_and_a_change_of_income() -> void:
	GameState.flags[Fun.ANSWERED] = true
	var first := _complete("bottles", 40)  # minimum
	GameState.add_away_cubes(4629375.0)
	var second := _complete("crab", 12345)  # production, no recent income
	GameState.add_crew_sale(BigNum.from_float(120015.0))
	var third := _complete("seamark", 158313)  # the recent burst hits the cap
	_reload()
	GameState.add_away_cubes(8000000.0)
	var salt: float = GameState.get_currency("cubes").to_float()
	var parts: float = GameState.get_currency("parts").to_float()
	var drawings := {"bottles": first, "crab": second, "seamark": third}
	for fav: String in drawings:
		_board.cfg["plays"][fav]["parts"] = 99
		_board.cfg["plays"][fav]["gift_s"] = 90
		_board.finish(fav, Vector3.UP)
		_board._read(fav)
		assert_eq(_sea.words, drawings[fav], fav)
	assert_eq(GameState.get_currency("cubes").to_float(), salt)
	assert_eq(GameState.get_currency("parts").to_float(), parts)
	TranslationServer.set_locale("de")
	_board._read("crab")
	assert_true(_sea.words.ends_with("Bezahlt  +12\u00a0345 Salz  +30 Teile"), "translated on opening the drawing")


func test_no_payment_is_invented_for_an_unclaimed_note_or_old_drawing() -> void:
	_board.finish("pipe", Vector3.UP)
	GameState.flags[Fun.ANSWERED] = true
	_board.finish("pipe", Vector3.UP)
	_board._read("pipe")
	assert_eq(_sea.paper, "letter")
	assert_eq(_sea.words, str(Words.of("pipe")["body"]))
	assert_false(_board.state_of("pipe").has("paid"))
	_board.state_of("pipe")["done"] = true  # old save
	_reload()
	_board.finish("pipe", Vector3.UP)
	_board._read("pipe")
	assert_eq(_sea.paper, "drawing")
	assert_eq(_sea.words, DRAWING)
	assert_false(_board.state_of("pipe").has("paid"))
	for bad: Variant in [null, 30, {"parts": 30}, {"salt": 40, "parts": null}]:
		_board.state_of("pipe")["paid"] = bad
		_board._read("pipe")
		assert_eq(_sea.words, DRAWING)
	assert_true(GameState.get_currency("cubes").is_zero())
	assert_true(GameState.get_currency("parts").is_zero())
