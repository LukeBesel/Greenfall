extends GutTest
## [intro2] The one subtitle line: the reading-time rule, one-line chunks, purposeful glitches.


func _rule(t: String) -> float:
	return maxf(2.5, Subtitles.plain(t).length() * 0.055 + 1.2)


func test_duration_rule() -> void:
	assert_almost_eq(Subtitles.duration_for(""), 2.5, 0.001)
	assert_almost_eq(Subtitles.duration_for("Short."), 2.5, 0.001)
	var long_line: String = "x".repeat(60)
	assert_almost_eq(Subtitles.duration_for(long_line), 60 * 0.055 + 1.2, 0.001)
	# Markup does not count as reading time.
	assert_almost_eq(Subtitles.duration_for("[glitch]" + long_line + "[/glitch]"), 60 * 0.055 + 1.2, 0.001)


func test_all_intro_lines_follow_the_rule() -> void:
	var lines: Dictionary = Intro.lines()
	assert_gt(lines.size(), 8)
	for key: String in lines:
		var text: String = str(lines[key][0])
		if lines[key].size() > 2:
			text = Intro.glitch_tail(text)
		var cs: PackedStringArray = Subtitles.chunks(text)
		assert_gt(cs.size(), 0, key)
		var total: float = 0.0
		var joined: String = ""
		for c: String in cs:
			var p: String = Subtitles.plain(c)
			assert_lte(p.length(), Subtitles.MAX_CHARS, "%s: chunk fits one line: %s" % [key, p])
			var d: float = Subtitles.duration_for(c)
			assert_gte(d, 2.5, key)
			assert_almost_eq(d, _rule(c), 0.001, "%s: 55 ms/char + 1.2 s" % key)
			total += d + Subtitles.FADE_S * 2.0 + Subtitles.GAP_S
			joined += p + " "
		# Nothing lost in the split, and the intro waits for the full time.
		assert_eq(joined.replace(" ", ""), Subtitles.plain(text).replace(" ", ""), key)
		assert_almost_eq(Subtitles.total_time(text), total, 0.001, key)
		assert_gte(Subtitles.total_time(text), _rule(text), key)


func test_chunks_split_at_sentences() -> void:
	var t: String = "Your core runs on green light, the glow living things give off. There's no green left down there. That's why you're fading."
	var cs: PackedStringArray = Subtitles.chunks(t)
	assert_eq(cs.size(), 2)
	assert_eq(cs[0], "Your core runs on green light, the glow living things give off.")
	assert_eq(Subtitles.chunks("Short line.").size(), 1)


func test_glitch_spans_stay_balanced_and_marked() -> void:
	var t: String = "This part reads clean. [glitch]and this part is a corrupted transmission that runs on and on past the line break[/glitch] back to clean."
	for c: String in Subtitles.chunks(t):
		assert_eq(c.count(Subtitles.GLITCH_OPEN), c.count(Subtitles.GLITCH_CLOSE), c)
	var gm: Array = Subtitles.glitch_mask("ok [glitch]bad[/glitch] ok [REDACTED]")
	assert_eq(gm[0], "ok bad ok [REDACTED]")
	var mask: Array = gm[1]
	assert_false(bool(mask[0]))
	assert_true(bool(mask[3]))
	assert_false(bool(mask[7]))
	assert_true(bool(mask[10]))
	assert_true(Intro.glitch_tail("Lumi— hold on— hold on—").ends_with("hold on—[/glitch]"))


func test_one_line_at_a_time() -> void:
	var s := Subtitles.new()
	add_child_autofree(s)
	await get_tree().process_frame
	s.queue_line("First line.", "wren")
	s.queue_line("Second line.", "")
	assert_eq(Subtitles.plain(s.current_text()), "First line.")
	assert_true(s.is_busy("wren"))
	s.show_now("Now.", "")
	assert_eq(s.current_text(), "Now.")
	assert_false(s.is_busy("wren"))
	s.clear()
	assert_false(s.is_busy())


func test_arrival_radio_waits_for_the_loading_screen_to_clear() -> void:
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	var previous := Loader.active
	Loader.active = true
	assert_false(bar.guide_ready())
	bar.queue_line("The bridge is open.", "wren")
	bar._process(10.0)
	assert_eq(bar.starts_total, 0)
	assert_true(bar.current_text().is_empty())
	Loader.active = false
	bar._process(0.1)
	assert_eq(bar.current_text(), "The bridge is open.")
	assert_eq(bar.starts_total, 1)
	Loader.active = previous


func test_only_reading_the_final_page_confirms_a_report() -> void:
	var bar: Subtitles = add_child_autofree(Subtitles.new())
	bar.set_process(false)
	var read := []
	var report := "Every window from the pier to the hill is glowing again. ".repeat(3).strip_edges()
	bar.show_line(report)
	assert_true(bar.on_read("wren", func() -> void: read.append("interrupted")))
	assert_false(bar.on_read("glim", func() -> void: read.append("wrong speaker")))
	bar.clear()
	bar.show_line("Lumi!")
	bar.show_line(report)
	for tick: int in 400:
		if bar.current_text() != "Lumi!" and not bar.current_text().is_empty():
			break
		bar._process(0.2)
	assert_true(read.is_empty(), "a different WREN line cannot finish the interrupted report")
	assert_false(bar._queue.is_empty(), "the report has more pages")
	assert_true(bar.on_read("wren", func() -> void: read.append("finished")))
	for tick: int in 400:
		if not bar.is_busy("wren"):
			break
		if not read.is_empty():
			fail_test("receipt before the end of the last page")
			break
		bar._process(0.2)
	assert_eq(read, ["finished"])


## [intro3] The crash ends with WREN's one brief (data/objectives.json), last words breaking up.
func test_intro_ends_with_the_brief() -> void:
	var lines: Dictionary = Intro.lines()
	for gone: String in ["wake", "green", "plan", "home"]:
		assert_false(lines.has(gone), "no second WREN speech at the crash: " + gone)
	var brief: Array = Intro.brief_lines()
	assert_gt(brief.size(), 0)
	var last: String = str(lines["brief_%d" % (brief.size() - 1)][0])
	assert_true(last.contains(Subtitles.GLITCH_OPEN), "the last words break up")
	var cs: PackedStringArray = Subtitles.chunks(last)
	var gm: Array = Subtitles.glitch_mask(cs[cs.size() - 1])
	assert_false(str(gm[0]).contains("[glitch]"), "markup never reaches the screen")
	assert_true((gm[1] as Array).has(true), "the tail is marked heavy")


## [a11y] Long chunks show on two balanced lines; short ones stay on one; nothing is lost.
func test_wrap_two_balanced_lines() -> void:
	assert_eq(Subtitles.wrap_two("Short line."), "Short line.")
	var t: String = "Your core runs on green light, the glow living things give off."
	var w: String = Subtitles.wrap_two(t)
	var lines: PackedStringArray = w.split("\n")
	assert_eq(lines.size(), 2)
	assert_eq(lines[0], "Your core runs on green light,", "breaks after the comma near the middle")
	assert_eq(w.replace("\n", " "), t)
	for i: int in 50:
		var s: String = " ".join(PackedStringArray(range(i % 7 + 9).map(func(k: int) -> String: return "word%d" % (k * (i + 1)))))
		for c: String in Subtitles.chunks(s):
			for line: String in Subtitles.wrap_two(c).split("\n"):
				assert_lte(line.length(), Subtitles.LINE_CHARS + 8, "near one subtitle line: " + line)
	var cjk: String = "这是一个很长的中文句子，用来测试字幕是否会被分成两行显示。"
	var cw: String = Subtitles.wrap_two(cjk)
	assert_eq(cw.split("\n").size(), 2)
	assert_eq(cw.replace("\n", ""), cjk, "a CJK break inserts, never drops a character")


## [a11y] Reading time never faster than about 15 characters a second; CJK gets longer per character.
func test_reading_speed() -> void:
	for n: int in range(1, Subtitles.MAX_CHARS + 1):
		var t: String = "x".repeat(n)
		assert_lte(n / Subtitles.duration_for(t), 15.0, "%d chars" % n)
	assert_gt(Subtitles.duration_for("这是一个很长的中文句子用来测试字幕时间"), Subtitles.duration_for("x".repeat(19)))
	assert_gte(Subtitles.duration_for("短"), Subtitles.MIN_S)


## [a11y] Reduced motion: redacted words are a steady block, the rest of the line as written.
func test_calm_text_is_steady() -> void:
	var gm: Array = Subtitles.glitch_mask("ok [glitch]bad[/glitch] ok")
	var a: String = Subtitles.calm_text(gm[0], gm[1])
	assert_eq(a, "ok ▒▒▒ ok")
	assert_eq(Subtitles.calm_text(gm[0], gm[1]), a, "the same every time")


## [a11y] Size presets grow with Subtitle size and with Text size.
func test_size_presets() -> void:
	var s0: int = Settings.subtitle_size
	var t0: float = Settings.text_scale
	var u0: float = Settings.ui_scale
	Settings.ui_scale = 1.0
	Settings.text_scale = 1.0
	var last: int = 0
	for i: int in Subtitles.SIZE_PRESETS.size():
		Settings.subtitle_size = i
		var sz: Array[int] = Subtitles.font_sizes()
		assert_gt(sz[1], last)
		assert_gte(sz[0], Settings.MIN_FONT_PX)
		last = sz[1]
	Settings.text_scale = 1.3
	assert_eq(Subtitles.font_sizes()[1], roundi(Subtitles.SIZE_PRESETS[-1][1] * 1.3))
	Settings.subtitle_size = s0
	Settings.text_scale = t0
	Settings.ui_scale = u0


## [GF-152] Heavy glitch only on redacted text: the marked span breaks up, the readable words never
## change, and every frame of it is as wide as the label allows for.
func test_heavy_glitch_only_inside_marked_spans() -> void:
	var gm: Array = Subtitles.glitch_mask("I will guide you [glitch]ho—[/glitch]")
	var chars: String = gm[0]
	var mask: Array = gm[1]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var broke: bool = false
	for k: int in 40:
		var f: String = Subtitles.noise_text(chars, mask, rng)
		assert_eq(f.length(), chars.length(), "one character for one character")
		assert_eq(f.substr(0, 17), "I will guide you ", "the readable words never scramble")
		for i: int in range(17, f.length()):
			assert_true(f[i] == chars[i] or Subtitles.HEAVY_NOISE.contains(f[i]), "a redacted letter is itself or static")
		if f != chars:
			broke = true
	assert_true(broke, "the redacted span does break up")
	var clean: Array = Subtitles.glitch_mask("Nothing grows in the trash. The Settlers sleep, and we wait.")
	assert_eq(Subtitles.noise_text(clean[0], clean[1], rng), clean[0], "a line with no marked span is never touched")
