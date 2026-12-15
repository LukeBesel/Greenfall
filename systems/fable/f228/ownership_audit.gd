extends RefCounted
## [F228] Checks that what the game keeps about songs is keyed by song id and never by anything
## a language can change. Pure checks on the real library (systems/tunes.gd); nothing is wired
## into the game.

const LOCALES: Array[String] = ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN", "pseudo"]


## Songs that show the same title in `locale` (translated): [[title, [ids]]]. Empty is good, but
## a collision is only a display matter as long as nothing is keyed by title.
## `planted` maps an English title to the text shown instead, to prove the check can fail.
static func title_collisions(locale: String, songs: Array, planted: Dictionary = {}) -> Array:
	var was: String = TranslationServer.get_locale()
	TranslationServer.set_locale(locale)
	var by_title: Dictionary = {}
	for s: Dictionary in songs:
		var english: String = str(s.get("title", s["id"]))
		var shown: String = str(planted.get(english, TranslationServer.translate(english))).strip_edges().to_lower()
		if not by_title.has(shown):
			by_title[shown] = []
		(by_title[shown] as Array).append(str(s["id"]))
	TranslationServer.set_locale(was)
	var out: Array = []
	for shown: String in by_title:
		if (by_title[shown] as Array).size() > 1:
			out.append([shown, by_title[shown]])
	return out


## Every string a player could read for a song or an artist, in every language.
static func display_strings(songs: Array, artists: Array) -> Dictionary:
	var out: Dictionary = {}
	var was: String = TranslationServer.get_locale()
	for locale: String in LOCALES:
		TranslationServer.set_locale(locale)
		for s: Dictionary in songs:
			_note(out, str(s.get("title", "")), str(s["id"]))
		for a: Dictionary in artists:
			_note(out, str(a.get("name", "")), str(a.get("id", "")))
	TranslationServer.set_locale(was)
	return out


static func _note(out: Dictionary, english: String, id: String) -> void:
	for text: String in [english, str(TranslationServer.translate(english))]:
		# A display string that is also its own id (or a bare lower-case word) proves nothing.
		if text.length() >= 4 and text != id and text != text.to_lower():
			out[text] = id


## Display strings found anywhere in a saved value (keys and values, any depth):
## [[path, string]]. Empty means the state holds ids only.
static func leaks(state: Variant, strings: Dictionary, path: String = "") -> Array:
	var out: Array = []
	if state is Dictionary:
		for k: Variant in state:
			if k is String and strings.has(k):
				out.append([path + "/" + str(k), k])
			out.append_array(leaks(state[k], strings, path + "/" + str(k)))
	elif state is Array:
		for i: int in (state as Array).size():
			out.append_array(leaks(state[i], strings, "%s[%d]" % [path, i]))
	elif state is String or state is StringName:
		var text: String = str(state)
		if strings.has(text):
			out.append([path, text])
		elif text.length() > 12:
			for shown: String in strings:
				if shown.length() >= 6 and text.contains(shown):
					out.append([path, shown])
					break
	return out


## Every song id a saved value mentions that the library does not know: [[path, id]]. `known`
## is a Dictionary used as a set. Looks where ids are kept: the songs block of the flags.
static func unknown_ids(songs_state: Dictionary, known: Dictionary) -> Array:
	var out: Array = []
	for key: String in ["found", "scratched"]:
		for id: Variant in songs_state.get(key, []):
			if not known.has(str(id)):
				out.append([key, str(id)])
	for key: String in ["plays", "pending"]:
		var d: Variant = songs_state.get(key, {})
		if d is Dictionary:
			for k: Variant in d:
				var id: String = str(k).trim_prefix("s:").trim_prefix("first:")
				if not known.has(id):
					out.append([key, str(k)])
	return out


## What Tunes.slug makes of dropped-in file names (the id of a song with no entry in
## data/songs.json): {"skipped": names with no id at all, "shadowed": [[kept, hidden, id]]}.
## Names are taken in the library's own order (sorted).
static func drop_in_ids(file_names: Array) -> Dictionary:
	var names: Array = file_names.duplicate()
	names.sort()
	var first: Dictionary = {}
	var out := {"ids": {}, "skipped": [], "shadowed": []}
	for n: String in names:
		var id: String = Tunes.slug(n)
		if id == "":
			(out.skipped as Array).append(n)
		elif first.has(id):
			(out.shadowed as Array).append([first[id], n, id])
		else:
			first[id] = n
			out.ids[id] = n
	return out
