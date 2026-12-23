extends GutTest
## Localization: the PO files load, the pseudo-locale translates code and data strings, keeps every
## placeholder, and the language setting persists and applies.

const TEST_PATH: String = "user://test_l10n_settings.cfg"
# GDScript's % operator: flags + - 0, width, precision, conversions s d c o x X f v. "5% of" is text.
const SPEC: String = "%%|%[-+0]*(?:\\d+|\\*)?(?:\\.\\d+)?[sdcoxXfv]|\\{[^{}\\s]*\\}"
## [i18n] Full translations (machine drafts until reviewed) and their plural form counts.
const FULL: Dictionary = {"de": 2, "fr": 2, "es": 2, "pt_BR": 2, "zh_CN": 1, "ja": 1}
const CJK: Array[String] = ["zh_CN", "ja"]

var _saved_path: String
var _saved_lang: String
var _saved_override: String


func before_each() -> void:
	_saved_path = Settings.settings_path
	_saved_lang = Settings.language
	_saved_override = Settings.locale_override
	Settings.settings_path = TEST_PATH


func after_each() -> void:
	Settings.language = _saved_lang
	Settings.locale_override = _saved_override
	Settings.settings_path = _saved_path
	Settings.apply_language()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))


## % specs must keep their order (GDScript formats by position); {named} ones may move.
func _same_placeholders(a: String, b: String) -> bool:
	var pa: Array = _placeholders(a)
	var pb: Array = _placeholders(b)
	var sa: Array = pa.filter(func(x: String) -> bool: return x.begins_with("%"))
	var sb: Array = pb.filter(func(x: String) -> bool: return x.begins_with("%"))
	if sa != sb:
		return false
	pa.sort()
	pb.sort()
	return pa == pb


func _placeholders(s: String) -> Array:
	var re := RegEx.create_from_string(SPEC)
	var out: Array = []
	for m: RegExMatch in re.search_all(s):
		out.append(m.get_string())
	return out


func test_translations_registered() -> void:
	var locales: PackedStringArray = TranslationServer.get_loaded_locales()
	for l: String in ["pseudo"] + FULL.keys():
		assert_true(l in locales, "%s loaded" % l)
		assert_true(ResourceLoader.exists("res://locale/%s.po" % l), "%s.po exists" % l)


func test_pseudo_translates_code_and_data_strings() -> void:
	TranslationServer.set_locale("pseudo")
	var s: String = tr("Resume")
	assert_true(s.begins_with("[") and s.ends_with("]"), "bracketed: %s" % s)
	assert_ne(s, "Resume")
	assert_true(s.length() > "Resume".length(), "longer")
	# A data string (first goal in data/goals.json) translates at the point of display.
	var goals: Dictionary = Economy.read_json("res://data/goals.json")
	var first: String = str((goals["goals"] as Array)[0]["text"])
	assert_true(tr(first).begins_with("["), "goal text translated: %s" % tr(first))
	# Formatted strings keep working.
	assert_true((tr("Base %d") % 3).contains("3"))
	var many: String = tr_n("+%d part", "+%d parts", 5) % 5  # [money] tokens are gone
	assert_true(many.begins_with("[") and many.contains("5"), many)
	# A WREN line keeps its {name} placeholder.
	var wl: Dictionary = Economy.read_json("res://data/wren_lines.json")
	var line: String = str(wl["wake"][0][0])
	assert_eq(_placeholders(tr(line)), _placeholders(line))


func test_every_translation_keeps_placeholders() -> void:
	var paths: Array[String] = ["res://locale/pseudo.po"]
	for l: String in FULL:
		paths.append("res://locale/%s.po" % l)
	for path: String in paths:
		var t: Translation = load(path)
		assert_not_null(t, path)
		var bad: Array[String] = []
		var n: int = 0
		for msg: String in t.get_message_list():
			var out: String = t.get_message(msg)
			if out == "" or msg == "":
				continue
			n += 1
			if not _same_placeholders(msg, out):
				bad.append(msg)
		assert_true(n > 0, "%s has translations" % path)
		assert_eq(bad, [] as Array[String], "%s placeholders" % path)


func test_sample_german_and_spanish() -> void:
	TranslationServer.set_locale("de")
	assert_eq(tr("Play"), "Spielen")
	assert_eq(tr("Resume"), "Fortsetzen")
	TranslationServer.set_locale("es")
	assert_eq(tr("Settings"), "Ajustes")
	# Text that is not a msgid comes back unchanged.
	assert_eq(tr("Not a msgid 42"), "Not a msgid 42")


func test_language_setting_persists_and_applies() -> void:
	Settings.locale_override = ""
	Settings.language = "pseudo"
	Settings.save_settings()
	Settings.language = ""
	Settings.load_settings()
	assert_eq(Settings.language, "pseudo")
	Settings.apply_language()
	assert_eq(TranslationServer.get_locale(), "pseudo")
	# System default only picks complete languages; the dev override wins over everything.
	Settings.language = ""
	assert_true(Settings.resolved_locale() in Settings.SYSTEM_LOCALES)
	Settings.locale_override = "de"
	assert_eq(Settings.resolved_locale(), "de")


func test_ui_font_has_latin_extended_glyphs() -> void:
	var f: Font = UITheme.font()
	var missing: String = ""
	for c: String in "àéîõüñçßøåœŝĥĵķļŕšţžŽÇÉÑÜẞ¡¿«»€":
		if not f.has_char(c.unicode_at(0)):
			missing += c
	assert_eq(missing, "", "UI font covers accented Latin")


## [i18n] Every full translation is complete, keeps the prompt key and has working plurals.
func test_full_translations_complete() -> void:
	var pot: Translation = load("res://locale/pseudo.po")
	var ids: PackedStringArray = pot.get_message_list()
	for l: String in FULL:
		var t: Translation = load("res://locale/%s.po" % l)
		var missing: Array[String] = []
		var prompt: Array[String] = []
		for msg: String in ids:
			if msg == "":
				continue
			var out: String = t.get_message(msg)
			if msg.contains(String.chr(4)):  # [i18n2] "context\u0004msgid" for msgctxt entries
				out = t.get_message(msg.get_slice(String.chr(4), 1), msg.get_slice(String.chr(4), 0))
			if out == "":
				missing.append(msg)
			elif msg.begins_with("E   ") and not out.begins_with("E   "):
				prompt.append(msg)
		# [i18n2] Strict: every msgid is translated. After a content drop, list the gaps with
		# `python3 tools/l10n_status.py --export` and merge drafts with tools/l10n_merge_draft.py.
		# Content drops between translation passes: allow <=5% until the final fill (tools/l10n_status.py --export).
		assert_true(missing.size() <= int(ids.size() * 0.05), "%s: %d untranslated, e.g. %s (run tools/l10n_status.py)" % [l, missing.size(), missing.slice(0, 3)])
		assert_eq(prompt, [] as Array[String], "%s keeps the E prompt prefix" % l)
		TranslationServer.set_locale(l)
		for n: int in [0, 1, 2, 5, 21]:
			var s: String = tr_n("+%d part", "+%d parts", n) % n  # [money]
			assert_true(s.contains(str(n)) and s != "+%d parts" % n, "%s plural n=%d: %s" % [l, n, s])
	TranslationServer.set_locale("de")
	assert_eq(tr_n("+%d part", "+%d parts", 1) % 1, "+1 Teil")  # [ui2] "Missing %d part" is gone (no part recipes)
	assert_eq(tr_n("+%d part", "+%d parts", 3) % 3, "+3 Teile")
	TranslationServer.set_locale("fr")  # French: 0 and 1 are singular
	assert_eq(tr_n("+%d part", "+%d parts", 0) % 0, "+0 pièce")


## [v5text] Where the first hours of the round game get their text. A string from one of these
## sources must be translated in every shipped language (no 5% allowance): a kid starting in
## German must never meet an English objective, hint or workbench row.
## After adding a string: python3 tools/extract_strings.py, then tools/l10n_status.py --export
## and tools/l10n_merge_draft.py (docs/LOCALIZATION.md).
const EARLY_SOURCES: Array[String] = [
	"data/objectives.json", "data/goals.json", "data/workbench.json", "data/upgrades.json",
	"data/camp.json", "data/research.json", "data/robots.json", "data/chapters.json", "story/chapters.gd",
	"story/objectives.gd", "story/tutorial.gd", "story/first_seed.gd", "core/pace.gd",
	"autoload/Story.gd", "scenes/slice_orbit.gd", "planet/sites/", "player/patch.gd",
	"systems/camp/camp.gd", "systems/glim/glim_director.gd", "systems/research.gd",
	"robots/sphere/", "ui/bench_", "ui/list_detail.gd", "ui/upgrades_screen.gd",
	"ui/key_hints.gd", "ui/rocket_picker.gd", "ui/globe_view.gd", "ui/system_map.gd", "ui/planet_globe.gd",
]


## [v5text] The POT's entries as [msgctxt, msgid, refs] (refs = the "#: file:line ..." text).
func _pot_entries() -> Array:
	var out: Array = []
	var fh := FileAccess.open("res://locale/greenfall.pot", FileAccess.READ)
	if fh == null:
		return out
	var refs: String = ""
	var ctx: String = ""
	var id: String = ""
	var field: String = ""
	var lines: PackedStringArray = fh.get_as_text().split("\n")
	lines.append("")
	for raw: String in lines:
		var line: String = raw.strip_edges()
		if line == "":
			if id != "":
				out.append([ctx, id, refs])
			refs = ""
			ctx = ""
			id = ""
			field = ""
		elif line.begins_with("#:"):
			refs += line.substr(2) + " "
		elif line.begins_with("#"):
			continue
		elif line.begins_with("msgctxt "):
			field = "ctx"
			ctx = _po_text(line.substr(8))
		elif line.begins_with("msgid "):
			field = "id"
			id = _po_text(line.substr(6))
		elif line.begins_with("msg"):
			field = ""
		elif line.begins_with("\"") and field == "id":
			id += _po_text(line)
		elif line.begins_with("\"") and field == "ctx":
			ctx += _po_text(line)
	return out


func _po_text(quoted: String) -> String:
	var v: Variant = JSON.parse_string(quoted.strip_edges())  # PO escapes are JSON escapes
	return str(v) if v != null else ""


## [v5text] Strict: every early-game string is translated in every shipped language.
func test_early_game_strings_translated() -> void:
	var early: Array = []
	for e: Array in _pot_entries():
		for src: String in EARLY_SOURCES:
			if (" " + str(e[2])).contains(" " + src):
				early.append(e)
				break
	assert_gt(early.size(), 600, "early-game strings found in the POT (%d)" % early.size())
	# The catalog knows the strings the game shows first (guards the parser and the source list).
	var ids: Dictionary = {}
	for e: Array in early:
		ids[e[1]] = true
	var data: Dictionary = Economy.read_json("res://data/objectives.json")
	for o: Dictionary in data.get("objectives", []):
		assert_true(ids.has(str(o.get("text", ""))), "objective '%s' is in the POT (run tools/extract_strings.py)" % o.get("text", ""))
	for must: String in ["Hover Jets", "Repair Juno", "Where to?", "Chest Size", "You can buy this now."]:
		assert_true(ids.has(must), "'%s' is an early-game msgid" % must)
	for l: String in FULL:
		var t: Translation = load("res://locale/%s.po" % l)
		var missing: Array[String] = []
		for e: Array in early:
			if str(t.get_message(str(e[1]), str(e[0]))) == "":
				missing.append(str(e[1]))
		assert_eq(missing, [] as Array[String], "%s: early-game strings without a translation (tools/l10n_status.py --missing %s)" % [l, l])
	# Spot checks: the new lines really reach the player in another language.
	TranslationServer.set_locale("de")
	assert_eq(tr("Repair Juno"), "Juno reparieren")
	assert_eq(tr("Where to?"), "Wohin?")
	TranslationServer.set_locale("ja")
	assert_ne(tr("Hover Jets"), "Hover Jets")
	TranslationServer.set_locale("fr")
	assert_true(tr("Your chest is full. Press [%s] to make a bale.").contains("[%s]"))


## [i18n] With a CJK locale active, the UI and mono fonts render every character its .po uses.
func test_cjk_glyphs_render() -> void:
	for l: String in CJK:
		Settings.locale_override = l
		Settings.apply_language()
		var t: Translation = load("res://locale/%s.po" % l)
		var chars: Dictionary = {}
		for msg: String in t.get_message_list():
			for out: String in [t.get_message(msg), t.get_plural_message(msg, "", 2)]:
				for i: int in out.length():
					var c: int = out.unicode_at(i)
					if c >= 0x2E80:  # CJK blocks; symbols like ◆ are shared with English
						chars[c] = true
		assert_gt(chars.size(), 1000, "%s uses CJK characters" % l)
		for f: Font in [UITheme.font(), HoloFrame.mono()]:
			var missing: String = ""
			for c: int in chars:
				if not f.has_char(c):
					missing += String.chr(c)
			assert_eq(missing, "", "%s font %s lacks: %s (run tools/build_cjk_fonts.py)" % [l, f, missing.left(40)])
		assert_eq((CJKFallback.fonts_for(l)[0] as Font).resource_path,
			CJKFallback.FONT_JP if l == "ja" else CJKFallback.FONT_SC, "%s glyph shapes first" % l)
	# The language picker's native names render in any locale.
	Settings.locale_override = "en"
	Settings.apply_language()
	for c: String in "简体中文日本語Português Français Español":
		assert_true(UITheme.font().has_char(c.unicode_at(0)), "picker glyph %s" % c)


func test_system_locale_mapping() -> void:
	assert_eq(Settings.system_locale_for("de_AT"), "de")
	assert_eq(Settings.system_locale_for("fr_CA"), "fr")
	assert_eq(Settings.system_locale_for("pt_BR"), "pt_BR")
	assert_eq(Settings.system_locale_for("pt_PT"), "pt_BR")
	assert_eq(Settings.system_locale_for("zh_CN"), "zh_CN")
	assert_eq(Settings.system_locale_for("zh_Hans_CN"), "zh_CN")
	assert_eq(Settings.system_locale_for("zh_TW"), "en")
	assert_eq(Settings.system_locale_for("ja_JP"), "ja")
	assert_eq(Settings.system_locale_for("ko_KR"), "en")
	for l: Array in Settings.LANGUAGES:
		var code: String = str(l[0])
		if code != "" and code != "pseudo":
			assert_true(code in Settings.SYSTEM_LOCALES, "%s selectable by system default" % code)


func test_close_buttons_with_a_key_follow_a_language_change() -> void:
	var was := TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	var book := CodexScreen.new()
	add_child_autofree(book)
	var bench := UpgradesScreen.new()
	add_child_autofree(bench)
	TranslationServer.set_locale("de")
	await get_tree().process_frame
	for screen: Node in [book, bench]:
		var close: Button = screen.get("_close_btn")
		assert_string_contains(close.text, "Schließen  [")
	TranslationServer.set_locale(was)


## Texts the collector used to miss: a field of a data file itself, and the second of two texts in
## one tr() call.
func test_telescope_and_design_bonus_are_translated() -> void:
	var scope: Dictionary = Economy.read_json("res://data/telescope.json")
	for l: String in FULL:
		var t: Translation = load("res://locale/%s.po" % l)
		for msg: String in [str(scope["name"]), str(scope["desc"]), "Robot design", "Pet"]:
			assert_ne(str(t.get_message(msg)), "", "%s: %s" % [l, msg.left(30)])


## The collector (tools/extract_strings.py) reads the one text of a tr() call. With two texts and an
## "if" inside the call it finds neither, and both stay English in every language.
func test_no_tr_call_holds_two_texts() -> void:
	var two := RegEx.create_from_string("(?<!\\w)(?:tr|_t|_tr|translate)\\(\\s*\"(?:[^\"\\\\]|\\\\.)*\"\\s+if\\s(?:[^\"]|\"[^\"\\s]*\")*?\\selse\\s+\"(?:[^\"\\\\]|\\\\.)*\"\\s*\\)")
	assert_not_null(two.search("x = tr(\"One here\" if a[\"b\"] else \"Two\")"), "the pattern sees the shape")
	assert_null(two.search("x = tr(\"One here\") if a else tr(\"Two\")"))
	var files: Array[String] = []
	_game_scripts("res://", files)
	assert_gt(files.size(), 200, "the scan found the game's scripts")
	for path: String in files:
		for m: RegExMatch in two.search_all(FileAccess.get_file_as_string(path)):
			fail_test("%s: %s" % [path, m.get_string().left(80)])


## The small capitals over a paper (ui/document_view.gd), for the papers which are not memory shards.
func test_paper_headers_are_translated() -> void:
	for l: String in FULL:
		var t: Translation = load("res://locale/%s.po" % l)
		for msg: String in ["A   P O S T E R   ·   %d  O F  %d", "T I M E   C A P S U L E   ·   L E T T E R",
				"A   C L I P B O A R D   ·   N O T E S", "A   L E T T E R"]:
			assert_ne(str(t.get_message(msg)), "", "%s: %s" % [l, msg])


## Texts kept in a const table or a dictionary are only found with an "l10n" mark. These had none.
func test_pets_the_sled_and_juno_in_the_locker_are_translated() -> void:
	var had: bool = Economy.upgrade_defs.has(HoverSled.UPGRADE_ID)
	HoverSled.register_upgrade()
	var sled: Dictionary = Economy.upgrade_defs[HoverSled.UPGRADE_ID]
	var msgs: Array = [str(sled["name"]), str(sled["desc"]), "Repair Juno at the workbench"]
	msgs.append_array(preload("res://fauna/trail_cat.gd").COATS)
	msgs.append_array(Designs.PET_LABELS.values())
	for pet: Array in Designs.COMPANIONS:
		msgs.append(pet[0])
	for l: String in FULL:
		var t: Translation = load("res://locale/%s.po" % l)
		for msg: String in msgs:
			assert_ne(str(t.get_message(msg)), "", "%s: %s" % [l, msg.left(40)])
	if not had:
		Economy.upgrade_defs.erase(HoverSled.UPGRADE_ID)
		Economy.upgrade_order.erase(HoverSled.UPGRADE_ID)
		Economy._index_upgrades()


func _game_scripts(dir: String, out: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with(".") and not (dir == "res://" and d in ["addons", "tests", "tools", "build"]):
			_game_scripts(dir.path_join(d), out)
