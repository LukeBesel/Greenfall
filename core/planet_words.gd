class_name PlanetWords
## Verdance's sentences on the other planets. Most of the game's text was written for Verdance: "cubes",
## its meadows, its name. data/planet_words.json holds what such a sentence says elsewhere ("all", then the
## planet's own block). While the globe is one of those planets the loaded translation answers with the
## planet's sentence, so every tr() of it is right and no screen needs a branch of its own.
## PlanetCfg.use_planet and Settings.apply_language call apply(); Verdance gets its own text back.

const PATH: String = "res://data/planet_words.json"

static var _data: Dictionary = {}
static var _changed: Dictionary = {}  # Translation -> {source: what the file says ("" = nothing)}
static var _english: Translation  # English has no file of its own


## Verdance's sentence -> this planet's ({} on Verdance and off any planet).
static func table(planet: String) -> Dictionary:
	if _data.is_empty():
		_data = Economy.read_json(PATH)
	if planet == "" or planet == "verdance":
		return {}
	var out: Dictionary = (_data.get("all", {}) as Dictionary).duplicate()
	out.merge(_data.get(planet, {}) as Dictionary, true)
	return out


static func apply(planet: String = PlanetCfg.current) -> void:
	_undo()
	var words: Dictionary = table(planet)
	if words.is_empty():
		return
	_english = Translation.new()
	_english.locale = "en"
	for source: String in words:
		_english.add_message(source, words[source])
	for locale: String in TranslationServer.get_loaded_locales():
		var t: Translation = TranslationServer.get_translation_object(locale)
		if t == null or t.locale == "en":
			continue
		var was: Dictionary = {}
		for source: String in words:
			var said: String = t.get_message(words[source])
			if said != "":  # not translated yet: the language keeps Verdance's sentence
				was[source] = str(t.get_message(source))
				t.add_message(source, said)
		_changed[t] = was
	TranslationServer.add_translation(_english)


static func _undo() -> void:
	if _english:
		TranslationServer.remove_translation(_english)
		_english = null
	for t: Translation in _changed:
		for source: String in _changed[t]:
			t.add_message(source, _changed[t][source])
	_changed.clear()
