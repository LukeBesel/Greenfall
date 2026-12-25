extends GutTest
## The Codex in other languages: no English left where the .po files hold a translation.
## The real screen is built locked and unlocked, every tab and entry is walked, and every visible
## Label, RichTextLabel and Button text is checked whole and piece by piece.

const LANGS: Array[String] = ["de", "ja"]

var _flags: Dictionary
var _was_enabled: bool
var _locale: String
var _said: Array[Dictionary]


func before_all() -> void:
	_was_enabled = SaveManager.enabled
	SaveManager.enabled = false
	_locale = TranslationServer.get_locale()
	_flags = GameState.flags.duplicate(true)
	# "Said lately" repeats lines as they were said. What earlier tests said in English is no leftover.
	_said = SaidLately.lines.duplicate(true)
	SaidLately.lines.clear()


func after_each() -> void:
	TranslationServer.set_locale(_locale)
	GameState.flags = _flags.duplicate(true)


func after_all() -> void:
	TranslationServer.set_locale(_locale)
	GameState.flags = _flags
	SaveManager.enabled = _was_enabled
	SaidLately.lines = _said


func _unlock_all() -> void:
	var keys: Array = []
	for e: Dictionary in Codex.entries():
		keys.append(e["key"])
	GameState.flags["codex"] = keys
	var vis: Array = []
	for v: Dictionary in VisionTvs.visions():
		vis.append(str(v["id"]))
	GameState.flags["visions_found"] = vis
	for e: Dictionary in Codex.egg_defs():
		GameState.flags["egg_" + str(e["id"])] = true
	var ach: Dictionary = {}
	for a: Dictionary in Achievements.defs():
		ach[a["id"]] = 1766000000.0
	GameState.flags["achievements"] = ach
	var tr_ids: Array = []
	for t: Dictionary in Collection.defs():
		tr_ids.append(str(t["id"]))
	GameState.flags["trinkets"] = tr_ids


func _texts(n: Node, out: Dictionary) -> void:
	if n is Control and not (n as Control).visible:
		return
	if n is Label or n is Button or n is RichTextLabel:
		var t: String = str(n.get("text"))
		if t.strip_edges() != "":
			out[t] = true
	for c: Node in n.get_children():
		_texts(c, out)


func _buttons(n: Node, out: Array) -> void:
	if n is Button:
		out.append(n)
	for c: Node in n.get_children():
		_buttons(c, out)


func _walk(unlocked: bool) -> Dictionary:
	if unlocked:
		_unlock_all()
	var book := CodexScreen.new()
	add_child_autofree(book)
	await get_tree().process_frame
	var out: Dictionary = {}
	for t: Dictionary in CodexScreen.TABS:
		book.open_screen(str(t["id"]))
		await get_tree().process_frame
		_texts(book, out)
		var bs: Array = []
		_buttons(book.get("_body"), bs)
		for b: Button in bs:
			if not is_instance_valid(b):
				continue
			b.focus_entered.emit()
			_texts(book.get("_body"), out)
	book.close_screen()
	return out


## English that the language's .po file translates: the whole text, or one glued-on piece of it.
func _leftovers(texts: Dictionary) -> Array[String]:
	var bad: Array[String] = []
	var split := RegEx.create_from_string("\\s*[·:：\\n]\\s*|\\s{2,}|^[★◆?]\\s+")
	var latin := RegEx.create_from_string("[A-Za-z]{3}")
	for t: String in texts:
		var pieces: Array = [t]
		pieces.append_array(Array(split.sub(t, "\u0001", true).split("\u0001", false)))
		for p: String in pieces:
			p = p.strip_edges()
			if latin.search(p) == null:
				continue
			for cand: String in [p, p + ": %s", p.capitalize(), p.capitalize() + ": %s"]:
				var got: String = TranslationServer.translate(cand)
				if got != cand and got.to_lower() != p.to_lower():
					bad.append("'%s' (piece '%s' has the translation '%s')" % [t.left(60), p.left(40), got.left(40)])
					break
	return bad


func test_a_locked_entry_says_hint_in_the_players_language() -> void:
	var want: Dictionary = {"de": "Tipp: ", "ja": "ヒント："}
	for l: String in LANGS:
		GameState.flags = _flags.duplicate(true)
		GameState.flags["codex"] = []
		TranslationServer.set_locale(l)
		var book := CodexScreen.new()
		add_child_autofree(book)
		book.open_screen("codex")
		book._show_entry(Codex.entry("junk:glass"))
		var hint: String = book._d_desc.text
		assert_false(hint.contains("Hint"), "%s: '%s' has no English 'Hint'" % [l, hint])
		assert_true(hint.begins_with(str(want[l])), "%s: '%s' starts with '%s'" % [l, hint, want[l]])
		book.close_screen()


func test_no_english_is_left_on_any_tab_locked_or_unlocked() -> void:
	for l: String in LANGS:
		for unlocked: bool in [false, true]:
			GameState.flags = _flags.duplicate(true)
			TranslationServer.set_locale(l)
			var texts: Dictionary = await _walk(unlocked)
			assert_gt(texts.size(), 300, "%s: the walk read the screen" % l)
			var bad := _leftovers(texts)
			assert_eq(bad.size(), 0, "%s %s: %d English leftovers, e.g. %s" % [l, "unlocked" if unlocked else "locked", bad.size(), str(bad.slice(0, 3))])


## The entry list is cached: it must not keep the language it was first read in.
func test_entries_follow_a_language_change() -> void:
	var src: String = str(Economy.junk_types["glass"].get("name", "glass"))
	GameState.flags["codex"] = ["junk:glass"]
	for l: String in ["de", "ja", "en"]:
		TranslationServer.set_locale(l)
		var book := CodexScreen.new()
		add_child_autofree(book)
		book.open_screen("codex")
		book._show_entry(Codex.entry("junk:glass"))
		assert_eq(book._d_name.text, TranslationServer.translate(src), "%s: the glass page's name" % l)
		book.close_screen()


## German nouns keep their capital, and Lumi is a name.
func test_a_trinket_hint_keeps_the_sources_capitals() -> void:
	for l: String in ["en", "de"]:
		TranslationServer.set_locale(l)
		var hint: String = CodexScreen._trinket_hint({"source": "lumi_level"})
		assert_string_contains(hint, Collection.source_name("lumi_level"))
