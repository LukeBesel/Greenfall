extends GutTest
## [bughunt] The green milestones and the Seed Ark run on every planet, but their messages named
## Verdance everywhere: on Rime "Seed Ark wave 2 planted across Verdance", "Verdance Bloom · +21.5K
## ice" and "25 Thriving hexes anywhere on Verdance."

var _keep: Array
var _said: Array[String] = []


func before_each() -> void:
	_keep = [GameState.flags, GameState.stats, GameState.currencies, PlanetCfg.current, TranslationServer.get_locale()]
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}
	DevHooks.args["open-planets"] = true
	EventBus.toast.connect(_hear)


func after_each() -> void:
	EventBus.toast.disconnect(_hear)
	DevHooks.args.erase("open-planets")
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	GameState.currencies = _keep[2]
	PlanetCfg.current = _keep[3]
	TranslationServer.set_locale(_keep[4])


func _hear(text: String, kind: String) -> void:
	if kind == "story":
		_said.append(text)


## Everything the milestones and one finished wave say on `planet`.
func _all(planet: String) -> String:
	_said.clear()
	PlanetCfg.current = planet
	var bloom: Bloom = autofree(Bloom.new())
	for ms: Dictionary in Bloom.milestones():
		if ms.get("finale", false):
			GameState.flags["bloom_finale_seen"] = true  # the message only, no film
		bloom._celebrate(str(ms["id"]))
	bloom._wave_notice = true
	bloom._report_waves()
	assert_gt(_said.size(), Bloom.milestones().size())
	return "\n".join(_said)


func test_each_planet_reads_its_own_name() -> void:
	for lang: String in ["en", "de", "ja"]:
		TranslationServer.set_locale(lang)
		for planet: String in PlanetCfg.ids():
			var text := _all(planet)
			assert_string_contains(text, PlanetCfg.name_of(planet))
			if planet != "verdance":
				assert_false(text.contains("Verdance"), "%s, %s: %s" % [planet, lang, text])
