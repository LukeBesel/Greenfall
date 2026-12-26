extends GutTest
## Content contract only. The WREN queue and the rules for when a report
## can be spoken are covered separately in test_planet_news.gd.

const DATA := "res://data/planet_news.json"
const WORDS := "res://tools/words/new/astra-radio-more.json"
const WORLDS := ["verdance", "ochre", "tidewell", "rime", "anvil"]
const LANGS := ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]


func test_each_world_hears_six_short_reports_from_the_other_four() -> void:
	var planets: Dictionary = Economy.read_json(DATA).get("planets", {})
	var seen := {}
	var texts := {}
	assert_eq(planets.size(), WORLDS.size())
	for here: String in WORLDS:
		var reports: Array = planets.get(here, [])
		var sources := {}
		assert_eq(reports.size(), 6, here)
		for entry: Dictionary in reports:
			var source := str(entry.get("from", ""))
			var id := str(entry.get("id", ""))
			var line := str(entry.get("text", ""))
			assert_true(source in WORLDS and source != here, id)
			assert_true(id.begins_with("news_" + here + "_"), id)
			assert_false(seen.has(id), id)
			assert_false(texts.has(line), line)
			assert_true(line.contains(source.capitalize()), line)
			assert_true(line.length() > 0 and line.length() <= 70, line)
			sources[source] = true
			seen[id] = true
			texts[line] = true
		assert_eq(sources.size(), 4, here)


func test_every_report_has_six_translations_even_after_import() -> void:
	var planets: Dictionary = Economy.read_json(DATA).get("planets", {})
	var bank: Dictionary = Economy.read_json(WORDS) if FileAccess.file_exists(WORDS) else {}
	for lang: String in LANGS:
		var po: Translation = load("res://locale/%s.po" % lang)
		var count := 0
		for here: String in WORLDS:
			for entry: Dictionary in planets.get(here, []):
				var en := str(entry.get("text", ""))
				var translation := str(po.get_message(en))
				if translation.is_empty():
					translation = str((bank.get(en, {}) as Dictionary).get(lang, ""))
				assert_false(translation.strip_edges().is_empty(), "%s • %s" % [lang, en])
				count += 1
		assert_eq(count, 30, lang)
