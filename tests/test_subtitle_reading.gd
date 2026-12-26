extends GutTest
## Reading time at full opacity. The radio owns one clock per page. A whole Juno
## bubble, including its appearance, has one clock for the entire translated line.

const LANGS := ["en", "de", "es", "fr", "ja", "pt_BR", "zh_CN"]
const STAYS := [1.0, 1.5, 2.0]


class Chat extends Banter:
	var bot: GlimBot

	func _juno() -> GlimBot:
		return bot

	func play_free() -> bool:
		return true


var _old: Array
var _chat: Chat
var _bar: Subtitles


func before_each() -> void:
	_old = [Settings.subtitle_hold, Settings.subtitles_enabled, Subtitles.current, Subtitles.chat_up,
			SaidLately.lines, GameState.flags, Loader.active]
	Settings.subtitles_enabled = true
	Subtitles.chat_up = false
	SaidLately.lines = []
	GameState.flags = {}
	Loader.active = false


func after_each() -> void:
	if is_instance_valid(_chat):
		_chat.free()
	if is_instance_valid(_bar):
		_bar.free()
	Settings.subtitle_hold = _old[0]
	Settings.subtitles_enabled = _old[1]
	Subtitles.current = _old[2]
	Subtitles.chat_up = _old[3]
	SaidLately.lines = _old[4]
	GameState.flags = _old[5]
	Loader.active = _old[6]


func test_long_words_wrapped_text_and_glitch_markup() -> void:
	for n: int in [23, 60, 80, 84, 85, 102, 103, 129, 200]:
		var raw := "x".repeat(n)
		var marked := "[glitch]" + raw + "[/glitch]"
		var expected := maxf(maxf(2.5, 1.2 + n * 0.055), n / 15.0)
		for stay: float in STAYS:
			assert_almost_eq(Subtitles.duration_for(marked, stay), expected * stay, 0.0001)
		assert_gte(Banter.read_s(raw) - ThoughtBubble.FADE_S + 0.0001, n / 15.0)
	assert_almost_eq(Banter.read_s("And?"), 1.9, 0.0001)
	assert_almost_eq(Banter.read_s("氷".repeat(30)), 4.8, 0.0001)
	var full := Wren.fill("Lumi… {robot}!\n[glitch]Wait.[/glitch]", {"robot": "e\u0301".repeat(72)})
	var total := 0.0
	for page: String in Subtitles.chunks(full):
		var size := Subtitles.plain(page).length()
		assert_lte(size, 80)
		assert_gte(Subtitles.duration_for(page), size / 15.0)
		total += Subtitles.duration_for(page) + Subtitles.FADE_S * 2.0 + Subtitles.GAP_S
	assert_almost_eq(Subtitles.total_time(full), total, 0.0001)


func test_clean_marks_and_wren_pools_in_each_language(lang: String = use_parameters(LANGS)) -> void:
	var book: Translation
	if lang != "en":
		book = load("res://locale/%s.po" % lang)
		assert_not_null(book, lang)
		if book == null:
			return
	var short := PackedStringArray()
	var bubbles := 0
	for planet: String in ["ochre", "tidewell", "rime", "anvil"]:
		for mark: Dictionary in PlanetFiles.read(planet, "marks.json")["marks"]:
			if not mark.has("juno"):
				continue
			var text := str(book.get_message(mark["juno"])) if book else str(mark["juno"])
			if text == "" or Banter.read_s(text) - ThoughtBubble.FADE_S + 0.0001 < text.length() / 15.0:
				short.append(str(mark["id"]))
			bubbles += 1
	var spoken := 0
	var pools := Economy.read_json("res://data/wren_lines.json")
	for trigger: String in pools:
		if not pools[trigger] is Array:
			continue
		for pool: Array in pools[trigger]:
			for line: String in pool:
				var words := str(book.get_message(line)) if book else line
				var filled := Wren.fill(words, {"name": "Lumi", "robot": "R".repeat(24), "n": 123})
				if filled == "":
					short.append(trigger)
				for page: String in Subtitles.chunks(filled):
					if Subtitles.duration_for(page) + 0.0001 < Subtitles.plain(page).length() / 15.0:
						short.append(trigger)
				spoken += 1
	assert_gt(bubbles, 0, lang)
	assert_gt(spoken, 0, lang)
	assert_eq(short.size(), 0, lang + " " + ", ".join(short))


func _open_radio() -> void:
	_bar = Subtitles.new()
	add_child(_bar)
	_bar.set_process(false)


func test_a_real_bubble_keeps_the_setting_after_its_fade(stay: float = use_parameters(STAYS)) -> void:
	Settings.subtitle_hold = stay
	_open_radio()
	_chat = Chat.new()
	_chat.bot = GlimBot.new()
	_chat.add_child(_chat.bot)
	add_child(_chat)
	_chat.set_process(false)
	var book: Translation = load("res://locale/de.po")
	var words := ""
	for mark: Dictionary in PlanetFiles.read("rime", "marks.json")["marks"]:
		if mark["id"] == "kettle_garden":
			words = str(book.get_message(mark["juno"]))
	assert_ne(words, "")
	_chat.play({"id": "mark_kettle_garden", "guest": true, "beats": [{"juno": words}]})
	assert_eq(_chat.bubble.text(), words)
	var minimum := words.length() / 15.0 + ThoughtBubble.FADE_S
	assert_gte(_chat._left + 0.0001, minimum * stay)
	_chat._play(minimum * stay - 0.001)
	assert_eq(_chat.bubble.text(), words)
	_chat._play(_chat._left + 0.002)
	assert_true(_chat.playing.is_empty())


func test_radio_fades_are_separate_from_both_speakers_reading_time() -> void:
	Settings.subtitle_hold = 1.5
	_open_radio()
	for speaker: String in ["wren", "glim"]:
		_bar.queue_line("The last light. ".repeat(10), speaker)
		assert_false(_bar._queue.is_empty())
		assert_eq(_bar._phase, 1)
		_bar._process(Subtitles.FADE_S)
		assert_eq(_bar._phase, 2)
		assert_almost_eq(_bar._pt, 0.0, 0.0001)
		var hold := Subtitles.duration_for(_bar._chars) * 1.5
		assert_almost_eq(_bar._hold, hold, 0.0001)
		_bar._process(hold - 0.001)
		assert_eq(_bar._phase, 2)
		_bar._process(0.002)
		assert_eq(_bar._phase, 3)
		_bar.clear()
