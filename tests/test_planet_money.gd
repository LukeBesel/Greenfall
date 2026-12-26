extends GutTest
## [planets-money] Each planet has its own money. Every planet is its own world save, so the
## "cubes" balance already is that planet's money; only what the player sees changes by planet
## (data/currencies.json "local", core/currencies.gd local_def): Verdance Cubes, Ochre Glass,
## Tidewell Salt, Rime Ice, Anvil Ingots. The id stays "cubes" everywhere.

const WANT: Dictionary = {
	"verdance": {"name": "Cubes", "short": "CUBES", "unit": "cubes", "icon": "cube", "color": "#39caff"},
	"ochre": {"name": "Glass", "short": "GLASS", "unit": "glass", "icon": "glass", "color": "#e3a857"},
	"tidewell": {"name": "Salt", "short": "SALT", "unit": "salt", "icon": "salt", "color": "#e2eef6"},
	"rime": {"name": "Ice", "short": "ICE", "unit": "ice", "icon": "ice", "color": "#a9d4ee"},
	"anvil": {"name": "Ingots", "short": "INGOTS", "unit": "ingots", "icon": "ingot", "color": "#b9a89a"},
}

var _format: int
var _locale: String
var _planet: String
var _profile: Dictionary


func before_each() -> void:
	_format = Settings.number_format
	_locale = TranslationServer.get_locale()
	_planet = PlanetCfg.current
	_profile = CradleMode.profile
	TranslationServer.set_locale("en")


func after_each() -> void:
	Settings.number_format = _format
	TranslationServer.set_locale(_locale)
	PlanetCfg.current = _planet
	CradleMode.profile = _profile


func test_each_planet_has_its_own_name_icon_and_colour() -> void:
	for pid: String in WANT:
		var w: Dictionary = WANT[pid]
		assert_eq(Currencies.local_name(pid), str(w["name"]), "%s name" % pid)
		assert_eq(Currencies.local_unit(pid), str(w["unit"]), "%s word" % pid)
		assert_eq(Currencies.local_icon(pid), str(w["icon"]), "%s icon" % pid)
		assert_eq(Currencies.local_color(pid), Color.html(str(w["color"])), "%s colour" % pid)
		assert_eq(str(Currencies.local_def(pid).get("short", "")), str(w["short"]), "%s short name" % pid)
		assert_ne(str(Currencies.local_def(pid).get("desc", "")), "", "%s has a desc" % pid)
		# The hook everything reads through (display_name, short_name, icon, CurrencyIcon.tint).
		PlanetCfg.current = pid
		assert_eq(Currencies.display_name("cubes"), str(w["name"]), "%s: display_name follows the planet" % pid)
		assert_eq(Currencies.short_name("cubes"), str(w["short"]), "%s: short_name follows the planet" % pid)
		assert_eq(Currencies.icon("cubes"), str(w["icon"]), "%s: icon follows the planet" % pid)
		assert_eq(CurrencyIcon.tint("cubes"), Color.html(str(w["color"])), "%s: the icon colour follows the planet" % pid)
		assert_eq(Currencies.local_is_cubes(), pid == "verdance")


func test_every_system_planet_is_covered_and_the_names_differ() -> void:
	var seen: Dictionary = {}
	for p: Dictionary in Homeward.planets():
		var pid: String = str(p.get("id", ""))
		assert_true(WANT.has(pid), "planet %s has a money in this test" % pid)
		var nm: String = Currencies.local_name(pid)
		assert_false(seen.has(nm), "%s's money is its own (%s)" % [pid, nm])
		seen[nm] = true


func test_every_planets_money_has_its_own_art() -> void:
	var seen: Dictionary = {}
	for pid: String in WANT:
		var kind: String = Currencies.local_icon(pid)
		assert_true(CurrencyIcon.ART.has(kind), "%s's money has a picture, not a line drawing" % pid)
		var tex: Texture2D = CurrencyIcon.ART[kind]["tex"]
		assert_false(seen.has(tex.resource_path), "%s's picture is its own" % pid)
		seen[tex.resource_path] = true
		assert_eq(tex.get_width(), tex.get_height(), "%s is square" % kind)
		assert_true(tex.get_image().has_mipmaps(), "%s stays clean at price size" % kind)
		assert_eq(tex.get_image().get_pixel(0, 0).a, 0.0, "%s has a clear background" % kind)


func test_a_save_slot_shows_its_own_planets_money() -> void:
	PlanetCfg.current = "ochre"
	var picker := ProfilePicker.new()
	var row := picker._wealth("Rimeport  ·  Bloom 4%  ·  1,200 ice  ·  3 Parts", "rime")
	var icons := row.get_children().filter(func(n: Node) -> bool: return n is CurrencyIcon)
	assert_eq(icons.size(), 2)
	assert_eq((icons[0] as CurrencyIcon).planet, "rime")
	assert_eq((icons[1] as CurrencyIcon).currency, "parts")
	row.free()
	picker.free()


func test_salt_reads_different_from_cubes_on_the_hud() -> void:
	var cube := Currencies.local_color("verdance")
	var salt := Currencies.local_color("tidewell")
	var parts := CurrencyIcon.tint("parts")
	assert_eq(parts, Color.html("#ff9478"))
	assert_gt(parts.r - parts.b, 0.5, "the gear's ember, including in a price")
	assert_gt(parts.g, 0.5, "far lighter than the red that means no")
	assert_gt(cube.b - cube.r, 0.6, "the blue core is more saturated than ice or salt")
	assert_gt(salt.r - cube.r, 0.5)
	assert_ne(CurrencyIcon.CUBE, CurrencyIcon.PARTS)
	assert_eq(CurrencyIcon.CUBE.resource_path, "res://assets/currency/cube.png")
	assert_eq(CurrencyIcon.PARTS.resource_path, "res://assets/currency/parts.png")
	assert_ne(Currencies.local_icon("tidewell"), Currencies.local_icon("verdance"))


func test_amount_text_uses_the_planet_word_and_plural() -> void:
	assert_eq(L10nFmt.amount("cubes", 12.0, false, "ochre"), "12 glass")
	assert_eq(L10nFmt.amount("cubes", 1.0, false, "ochre"), "1 glass")
	assert_eq(L10nFmt.amount("cubes", 3.0, false, "tidewell"), "3 salt")
	assert_eq(L10nFmt.amount("cubes", 7.0, true, "rime"), "+7 ice")
	assert_eq(L10nFmt.amount("cubes", 1.0, false, "anvil"), "1 ingot")
	assert_eq(L10nFmt.amount("cubes", 2.0, false, "anvil"), "2 ingots")
	assert_eq(L10nFmt.amount("cubes", 2.0, false, "verdance"), "2 cubes")
	assert_eq(L10nFmt.reward("cubes", 1, "anvil"), "+1 ingot")
	assert_eq(L10nFmt.reward("cubes", 5, "rime"), "+5 ice")
	assert_eq(Currencies.local_amount(40.0, "tidewell"), "40 salt")
	# The current planet: costs, balances and rewards in its money; parts and seeds unchanged.
	PlanetCfg.current = "ochre"
	assert_eq(Currencies.amount_text("cubes", 4.2), "5 glass", "costs round up")
	assert_eq(Currencies.cost_text({"cubes": 1500, "parts": 40}), "%s glass  ·  40 Parts" % Settings.fmt(BigNum.from_float(1500)))
	assert_eq(L10nFmt.rewards({"cubes": 25, "parts": 1}), "+25 glass  +1 Part")
	assert_eq(Homeward.cost_text({"cubes": 3}), "3 glass")
	PlanetCfg.current = "anvil"
	assert_eq(L10nFmt.amount("cubes", 1.0), "1 ingot")
	assert_eq(L10nFmt.reward("cubes", 2), "+2 ingots")


func test_small_balance_and_shortage_use_only_spendable_local_units() -> void:
	var old := GameState.currencies
	GameState.currencies = {"cubes": BigNum.from_float(0.99999)}
	for pid: String in WANT:
		PlanetCfg.current = pid
		var unit: String = WANT[pid].unit
		assert_eq(Currencies.local_amount(3.75, "", true), "+3 " + unit)
		assert_eq(Currencies.local_amount(0.99999), "0 " + unit)
		assert_eq(Currencies.amount_text("cubes", 3.00001), "4 " + unit)
		assert_eq(L10nFmt.amount("parts", 1.8, true), "+1 Part")
		assert_false(GameState.can_afford("cubes", BigNum.from_float(1.0)))
		assert_eq(Currencies.have_text(GameState.get_currency("cubes").to_float()), "0")
		assert_eq(Currencies.missing("cubes", 1.0), 1.0)
		assert_string_contains(ListDetail.need_text({"cubes": 1}), Currencies.amount_text("cubes", 1.0))
		assert_string_contains(ListDetail.short_text({"cubes": 1}), Currencies.amount_text("cubes", 1.0))
		var tooltip := ListDetail.tag_tip({"state": "ready", "name": "Test",
			"price": {"cubes": 1208001.0, "parts": 300.0}})
		assert_string_contains(tooltip, "1\u00a0208\u00a0001 " + unit)
		assert_string_contains(tooltip, "300 Parts")
	GameState.currencies = old


func test_rounded_corner_has_an_exact_workbench_number_for_each_side_of_a_price() -> void:
	Settings.number_format = BigNum.Format.SHORT
	assert_eq(Currencies.have_text(1199999.0), "1.19M")
	assert_eq(Currencies.have_text(1200000.0), "1.2M")
	assert_eq(Currencies.exact_text(1199999.99999), "1\u00a0199\u00a0999")
	assert_eq(Currencies.exact_text(1200000.0), "1\u00a0200\u00a0000")
	assert_eq(Currencies.price_units(1200000.00001), 1200001.0)
	assert_eq(Currencies.price_units(0.00001), 1.0)
	assert_eq(Currencies.have_units(99.99 + 0.01), 100.0)


func test_compact_boundaries_in_every_language_and_number_format() -> void:
	var rows := [
		[999.0, ["999", "999", "999"], ["999", "999", "999"]],
		[1000.0, ["1K", "1.0e3", "1.0e3"], ["1K", "1.0e3", "1.0e3"]],
		[999999.0, ["999.99K", "9.99e5", "999.99e3"], ["1M", "1.0e6", "1.0e6"]],
		[1.0e15, ["1Qa", "1.0e15", "1.0e15"], ["1Qa", "1.0e15", "1.0e15"]],
	]
	for locale: String in ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(locale)
		for fmt: int in [BigNum.Format.SHORT, BigNum.Format.SCIENTIFIC, BigNum.Format.ENGINEERING]:
			Settings.number_format = fmt
			for row: Array in rows:
				var value: float = row[0]
				var held: String = row[1][fmt]
				var due: String = row[2][fmt]
				assert_eq(Currencies.have_text(value), held, locale)
				assert_eq(CodexScreen._amount({"type": "cubes_earned"}, value), held, locale)
				assert_eq(Settings.fmt(BigNum.from_float(Currencies.display_price(value))), due, locale)
				assert_true(L10nFmt.amount("parts", value, true).contains(held), locale)
				for pid: String in WANT:
					PlanetCfg.current = pid
					assert_true(Currencies.cost_text({"cubes": value}).contains(due), locale + " " + pid)


func test_compact_numbers_do_not_disguise_a_refused_purchase() -> void:
	var old := GameState.currencies
	GameState.currencies = {}
	var pairs := [
		[1499.0, 1500.0],
		[1199999.0, 1200000.0],
		[1200000.0, 1200001.0],
		[1198000.0, 1199100.0],
		[1200000.0, 1200000.00001],
		[6.0e14 - 1.0, 6.0e14],
		[6.0e14, 6.0e14 + 1.0],
		[1.0e15, 1.0e15 + 10.0],
		[1.2e15 - 10.0, 1.2e15],
	]
	for fmt: int in [BigNum.Format.SHORT, BigNum.Format.SCIENTIFIC, BigNum.Format.ENGINEERING]:
		Settings.number_format = fmt
		for pair: Array in pairs:
			var balance: float = pair[0]
			var price: float = pair[1]
			GameState.currencies["cubes"] = BigNum.from_float(balance)
			assert_false(GameState.can_afford("cubes", BigNum.from_float(price)), str(pair))
			assert_lte(Currencies.display_balance(balance), balance, str(pair))
			assert_gte(Currencies.display_price(price), price, str(pair))
			assert_ne(Currencies.have_amount_text("cubes", true), Currencies.cost_text({"cubes": price}), str(pair))
			assert_ne(Currencies.exact_text(balance), Currencies.exact_text(Currencies.price_units(price)), str(pair))
	GameState.currencies = old


func test_a_shortfall_is_a_cost_and_a_payment_is_a_gain() -> void:
	Settings.number_format = BigNum.Format.SHORT
	var old := GameState.currencies
	GameState.currencies = {"parts": BigNum.zero()}
	assert_eq(Currencies.missing_text("parts", 1200001.0), "1.21M")
	assert_eq(Currencies.need_text({"parts": 1200001.0}), "You still need 1.21M Parts.")
	assert_eq(Currencies.need_text({"parts": 1200001.0}, true), "You still need 1\u00a0200\u00a0001 Parts.")
	assert_eq(L10nFmt.amount("parts", 1199999.0, true), "+1.19M Parts")
	assert_eq(Currencies.display_balance(1200000.0), 1200000.0)
	assert_eq(Currencies.display_price(1200000.0), 1200000.0)
	assert_eq(Currencies.exact_text(9.999e17), "999.9Qa")
	assert_eq(Currencies.have_text(1.0e300), Settings.fmt(BigNum.from_float(1.0e300)))
	assert_eq(Currencies.display_price(1.0e300), 1.0e300)
	GameState.currencies = old


func test_the_words_translate() -> void:
	TranslationServer.set_locale("de")
	assert_eq(L10nFmt.amount("cubes", 3.0, false, "anvil"), "3 Barren")
	assert_eq(Currencies.local_name("ochre"), "Glas")
	TranslationServer.set_locale("fr")
	assert_eq(L10nFmt.amount("cubes", 1.0, false, "anvil"), "1 lingot")
	assert_eq(L10nFmt.amount("cubes", 2.0, false, "anvil"), "2 lingots")
	assert_eq(Currencies.local_unit("rime"), "glace")
	for l: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
		TranslationServer.set_locale(l)
		for pid: String in ["ochre", "tidewell", "rime", "anvil"]:
			var en: String = str(WANT[pid]["name"])
			assert_ne(Currencies.local_name(pid), en, "%s translates %s" % [l, en])
			assert_ne(Currencies.local_unit(pid), str(WANT[pid]["unit"]), "%s translates the word %s" % [l, WANT[pid]["unit"]])
			assert_true(L10nFmt.amount("cubes", 5.0, false, pid).contains("5"), "%s %s amount" % [l, pid])


func test_falls_back_to_cubes_with_no_planet_or_profile() -> void:
	PlanetCfg.current = ""
	CradleMode.profile = {}
	assert_eq(Currencies.planet_id(), "verdance")
	assert_true(CradleMode.profile.is_empty(), "asking does not make a profile")
	assert_eq(Currencies.local_name(), "Cubes")
	assert_eq(Currencies.icon("cubes"), "cube")
	assert_eq(Currencies.amount_text("cubes", 3.0), "3 cubes")
	assert_eq(L10nFmt.reward("cubes", 1), "+1 cube")
	assert_eq(Currencies.local_name("testworld"), "Cubes", "a planet without its own money keeps Cubes")
	assert_eq(Currencies.local_name("no_such_planet"), "Cubes")
	assert_eq(Currencies.local_name("_doc"), "Cubes", "the data's doc key is not a planet")


func test_the_profile_world_names_the_planet() -> void:
	PlanetCfg.current = ""
	assert_eq(Currencies.world_planet({"planet": "rime"}), "rime")
	assert_eq(Currencies.world_planet({"planet": Homeward.planet_index("anvil")}), "anvil", "an int index is read too")
	assert_eq(Currencies.world_planet({"index": 0}), "verdance")
	assert_eq(Currencies.world_planet({"index": 3, "name": "Quinaris"}), "verdance", "Cradle Mode worlds use Cubes")
	CradleMode.profile = CradleMode.default_profile()
	(CradleMode.profile["worlds"] as Array).append({"index": 1, "seed": 5, "planet": "tidewell"})
	CradleMode.profile["current"] = (CradleMode.profile["worlds"] as Array).size() - 1
	assert_eq(Currencies.planet_id(), "tidewell", "no globe yet: the profile's current world")
	assert_eq(Currencies.local_name(), "Salt")
	PlanetCfg.current = "ochre"
	assert_eq(Currencies.planet_id(), "ochre", "the globe being played wins (--orbit-planet)")


func test_the_balance_id_stays_cubes() -> void:
	PlanetCfg.current = "ochre"
	assert_eq(Currencies.IDS, ["cubes", "parts"] as Array[String])  # [v13goals] no seeds on the main line
	assert_false(Currencies.is_currency("glass"))
	assert_eq(str(Currencies.def("cubes").get("id", "")), "cubes")
	assert_eq(str(Currencies.local_def("anvil").get("id", "")), "cubes")
	var before: float = GameState.get_currency("cubes").to_float()
	GameState.add_currency("cubes", BigNum.from_float(10.0))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), before + 10.0, 0.001, "Glass is paid into the cubes balance")
	GameState.spend("cubes", BigNum.from_float(10.0))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), before, 0.001)
	# Parts keep their own name on every planet.
	assert_eq(Currencies.display_name("parts"), "Parts")


func test_refusals_name_the_planet_money_and_still_read_as_not_enough() -> void:
	PlanetCfg.current = "rime"
	var lack: String = TranslationServer.translate("Not enough %s or Parts.") % Currencies.local_unit()
	assert_eq(lack, "Not enough ice or Parts.")
	assert_true(HubBuilds.not_enough(lack), "the bench still shows the cost for it")
	PlanetCfg.current = "verdance"
	assert_eq(TranslationServer.translate("Not enough %s") % Currencies.local_unit(), "Not enough cubes", "Verdance reads as before")
	assert_true(CrewTalk.away_text(3, 320.0).ends_with("earned 320 cubes."))
	PlanetCfg.current = "anvil"
	assert_true(CrewTalk.away_text(3, 320.0).ends_with("earned 320 ingots."), CrewTalk.away_text(3, 320.0))


func test_title_profile_line_uses_that_worlds_money() -> void:
	PlanetCfg.current = "ochre"  # a stale globe planet must not leak into another profile's line
	var prof: Dictionary = {"current": 1, "worlds": [{"index": 0, "name": "Verdance"}, {"index": 1, "name": "Rime", "planet": "rime"}]}
	var save: Dictionary = {"currencies": {"cubes": BigNum.from_float(1200.0).serialize()}}
	var s: Dictionary = ProfileSlots.summary_from(prof, save, 1)
	assert_eq(str(s["planet"]), "rime")
	assert_string_contains(ProfilePicker.summary_text(s)[1], " ice")


## Lucas, 22 Dec: the underline on the play screen's plates is Lumi's own light, never white.
func test_the_plates_take_lumis_light_and_never_white() -> void:
	var was: Variant = GameState.flags.get("lumi_style")
	var blue := PatchModel.glow_of("aurora")
	GameState.flags["lumi_style"] = LumiStyle.preset(Designs.current())
	assert_true(LumiStyle.hud_light().is_equal_approx(LumiStyle.col(LumiStyle.current(), "glow")), "the worn look's light")
	var pale := LumiStyle.preset(Designs.current())
	LumiStyle.set_value(pale, "glow", Color(0.97, 0.98, 1.0))
	GameState.flags["lumi_style"] = pale
	assert_true(LumiStyle.hud_light().is_equal_approx(blue), "a white light falls back to light blue")
	if was == null:
		GameState.flags.erase("lumi_style")
	else:
		GameState.flags["lumi_style"] = was
