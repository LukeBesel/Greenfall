extends GutTest
## No sentence in the data names a key by its letter: keys can be changed and a controller has none.
## A sentence says {interact}, and the card, the notes and the lessons put the player's own key there.

var _was: Array


func before_each() -> void:
	_was = [Settings.last_input_pad, Settings.glyph_style]


func after_each() -> void:
	Settings.last_input_pad = _was[0]
	Settings.glyph_style = _was[1]


func _files(dir: String) -> Array:
	var out: Array = []
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(d)))
	return out


## Every text in `v`, without the notes for writers ("_doc" and the like).
func _texts(v: Variant, out: Array) -> void:
	if v is String:
		out.append(v)
	elif v is Array:
		for e: Variant in v:
			_texts(e, out)
	elif v is Dictionary:
		for k: Variant in v:
			if not str(k).begins_with("_"):
				_texts(v[k], out)


func _key_letter() -> RegEx:
	return RegEx.create_from_string("\\b([Pp]ress|[Pp]ress of|[Hh]old|[Tt]ap|[Hh]it|down with) \\[?([A-Z]|Shift|Space|Tab|Esc|Ctrl|Enter|F\\d+)\\]?(?![\\w'])|\\b[A-Z] key\\b|WASD")


func test_no_sentence_in_the_data_names_a_key_by_its_letter() -> void:
	var re := _key_letter()
	for bad: String in ["Stand at the pool's edge and press E.", "Each press of E turns one.", "Put it down with E, or bring it.", "or hold [E]."]:
		assert_not_null(re.search(bad), "the search finds: %s" % bad)
	assert_null(re.search("Robots press Neat bales. Hold {interact}. Tap it."), "and nothing else")
	var files: Array = _files("res://data")
	assert_gt(files.size(), 20)
	var seen: int = 0
	for path: String in files:
		var all: Array = []
		_texts(JSON.parse_string(FileAccess.get_file_as_string(path)), all)
		seen += all.size()
		for t: String in all:
			if re.search(t) != null:
				fail_test("%s: %s" % [path, t])
	assert_gt(seen, 5000)


func test_the_parcel_cards_show_the_players_own_key() -> void:
	var want: Array = [["anvil_ice", "push_why"], ["rime_moss", "turn_why"], ["rime_moss", "free_why"],
		["tidewell_lens", "cloudy_why"], ["tidewell_lens", "turn_why"]]
	for row: Array in want:
		var def: Dictionary = WorldParcels.all().filter(func(d: Dictionary) -> bool: return str(d["id"]) == row[0])[0]
		var why: String = str(def[row[1]])
		assert_string_contains(why, "{interact}")
		if why.contains("%d"):
			why = why % 1  # as story/parcels/tidewell_lens.gd fills it
		for pad: bool in [false, true]:
			Settings.last_input_pad = pad
			Settings.glyph_style = PadGlyphs.Style.XBOX
			var shown: String = Objectives.texts({"id": "parcel", "_parcel": true, "text": "x", "desc": why})[1]
			assert_string_contains(shown, "[%s]" % ("A" if pad else Settings.glyph("interact")))
			assert_false(shown.contains("{"), shown)
