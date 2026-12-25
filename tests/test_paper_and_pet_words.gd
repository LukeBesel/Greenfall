extends GutTest
## The headings over the lost cat's posters, the time capsule and the builders' clipboard, and the coats of
## the pets in the Locker, stayed English in every language.

const LANGS: Array[String] = ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const POSTER: String = "A   P O S T E R   ·   %d  O F  %d"
const CAPSULE: String = "T I M E   C A P S U L E   ·   L E T T E R"
const CLIPBOARD: String = "A   C L I P B O A R D   ·   N O T E S"
const NEW_WORDS: String = "res://tools/words/new/"


class Paper extends Node:
	var shown: Array[Dictionary] = []

	func show_doc(doc: Dictionary) -> void:
		shown.append(doc)


class Yard extends Node:
	var patch: Node3D
	var doc_view: Paper = Paper.new()

	func _init() -> void:
		add_child(doc_view)


var _flags: Dictionary
var _stats: Dictionary
var _locale: String
var _override: String
var _german: Translation


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}
	_locale = TranslationServer.get_locale()
	_override = Settings.locale_override
	# The language files are filled at the merge. Until then these three stand in for them.
	_german = Translation.new()
	_german.locale = "de"
	_german.add_message(POSTER, "Plakat %d von %d")
	_german.add_message(CAPSULE, "Zeitkapsel")
	_german.add_message(CLIPBOARD, "Klemmbrett")


func after_each() -> void:
	TranslationServer.remove_translation(_german)
	Settings.locale_override = _override
	Settings.apply_language()
	TranslationServer.set_locale(_locale)
	GameState.flags = _flags
	GameState.stats = _stats


## The heading of the paper that opens when Lumi uses this curiosity.
func _heading(id: String, part: int = 0) -> String:
	var yard := Yard.new()
	add_child_autofree(yard)
	var eggs := EasterEggs.new()
	add_child_autofree(eggs)
	eggs.set_process(false)
	eggs.world = yard
	var def: Dictionary = {}
	for d: Dictionary in Economy.read_json("res://data/eggs.json")["eggs"]:
		if str(d["id"]) == id:
			def = d.duplicate(true)
	def["reward"] = {}
	eggs.defs[id] = def
	var n := Node3D.new()
	eggs.add_child(n)
	eggs._use({"id": id, "def": def, "node": n, "kind": str(def["kind"]), "part": part, "final": false})
	assert_eq(yard.doc_view.shown.size(), 1, "%s opens a paper" % id)
	return str(yard.doc_view.shown[0].get("header", "")) if not yard.doc_view.shown.is_empty() else ""


func test_headings_over_papers_are_in_the_players_language() -> void:
	TranslationServer.add_translation(_german)
	TranslationServer.set_locale("de")
	var numbered := RegEx.create_from_string("^A   P O S T E R|O F")
	var poster := _heading("lost_cat", 1)
	assert_null(numbered.search(poster), "no English left: %s" % poster)
	assert_string_contains(poster, "2")
	assert_ne(_heading("time_capsule"), CAPSULE)
	var other := ""
	for d: Dictionary in Economy.read_json("res://data/eggs.json")["eggs"]:
		if d.has("doc") and str(d["kind"]) != "time_capsule":
			other = str(d["id"])
	assert_ne(other, "", "the builders' notes are a paper too")
	assert_ne(_heading(other), CLIPBOARD)
	TranslationServer.set_locale("en")
	assert_eq(_heading("lost_cat"), POSTER % [1, 3], "English stays as it was")
	assert_eq(_heading("time_capsule"), CAPSULE)


## In the language file, or in a file whose words go in there at the merge (docs/LOCALIZATION.md).
func test_every_heading_and_coat_has_its_words() -> void:
	var fresh: Dictionary = {}
	for f: String in DirAccess.get_files_at(NEW_WORDS):
		if f.ends_with(".json"):
			fresh.merge(Economy.read_json(NEW_WORDS + f))
	var texts: Array = [POSTER, CAPSULE, CLIPBOARD]
	texts.append_array(preload("res://fauna/trail_cat.gd").COATS)
	for l: String in LANGS:
		var book: Translation = load("res://locale/%s.po" % l)
		Settings.locale_override = l
		Settings.apply_language()
		for text: String in texts:
			var out := str(book.get_message(text))
			if out == "":
				out = str((fresh.get(text, {}) as Dictionary).get(l, ""))
			assert_ne(out, "", "%s: %s" % [l, text])
			assert_eq(out.count("%d"), text.count("%d"), "%s: %s keeps its numbers" % [l, text])
			for i: int in out.length():
				assert_true(out[i] == " " or UITheme.font().has_char(out.unicode_at(i)), "%s: the font has %s" % [l, out[i]])


## tools/extract_strings.py takes a const table only from a line with this mark.
func test_the_coats_are_marked_for_the_translators() -> void:
	for line: String in FileAccess.get_file_as_string("res://fauna/trail_cat.gd").split("\n"):
		if line.begins_with("const COATS"):
			assert_string_contains(line, "# l10n")
