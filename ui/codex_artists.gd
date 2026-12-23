class_name CodexArtists
extends RefCounted
## [tunes] The Codex "Artists" page: the bands behind your CDs (data/songs.json artists). An
## artist shows up once you own one of their songs, with their genre, bio and the songs you have.


static func _t(s: String) -> String:
	return TranslationServer.translate(s)


static func build(book: CodexScreen, body: Control) -> Control:
	var panes: Array = CodexScreen.split(body)
	var list: VBoxContainer = panes[0]
	var dv: VBoxContainer = panes[1]
	var known: Array[String] = Tunes.known_artists()
	var listed: Array = Tunes.listed_artists()
	if known.size() < listed.size():
		CodexScreen.guide(list)
	dv.add_child(CollectIcon.new("disc", true, CodexScreen.COLLECT_COLOR, 64.0))
	var icon: CollectIcon = dv.get_child(0)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var genre: Label = UITheme.label("", 13, UITheme.MUTED)
	genre.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	dv.add_child(genre)
	var nm: Label = UITheme.label("", 22, UITheme.CREAM)
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD
	dv.add_child(nm)
	var bio: Label = CodexScreen._para(dv, 16, UITheme.CREAM)
	var tracks: Label = CodexScreen._para(dv, 14, UITheme.MUTED)
	var show := func(aid: String) -> void:
		var a: Dictionary = Tunes.artist(aid)
		var got: bool = aid in known
		var home_shown: bool = not OnePlanet.planet_closed(Tunes.artist_home(aid))  # [one planet]
		icon.found = got
		icon.queue_redraw()
		genre.text = (("%s  ·  %s" % [_t(str(a.get("genre", ""))), _t("From %s") % Tunes.planet_name(Tunes.artist_home(aid))]) if home_shown else _t(str(a.get("genre", "")))).to_upper() if got else ""
		genre.visible = genre.text != ""
		nm.text = _t(str(a.get("name", ""))) if got else _t("Not met yet")
		bio.text = _t(str(a.get("bio", ""))) if got else (_t("Find one of their CDs under the trash on %s.") % Tunes.planet_name(Tunes.artist_home(aid)))
		bio.add_theme_color_override("font_color", UITheme.CREAM if got else UITheme.MUTED)
		var have: PackedStringArray = []
		var total: int = 0
		for id: String in Tunes.listed_songs_by(aid):
			total += 1
			if Tunes.is_found(id):
				have.append(_t(Tunes.title(id)))
		tracks.text = (_t("Your CDs (%d / %d): %s") % [have.size(), total, ", ".join(have)]) if got else ""
	var rows: Array = CodexScreen.shelves(list)
	var first: Button = null
	var pick := ""
	for a: Dictionary in listed:
		var aid: String = str(a["id"])
		var got: bool = aid in known
		var b: Button = CodexScreen.tile(_t(str(a["name"]))) if got else CodexScreen.chip(CollectIcon.new("disc", false, UITheme.ICE, 24.0))
		book._wire(b, show.bind(aid))
		(rows[0 if got else 1] as Control).add_child(b)
		if first == null or got and not pick in known:
			first = b
			pick = aid
	CodexScreen.shelves_done(rows, 220.0)
	if first:
		book._choose(first)
		show.call(pick)
	return first
