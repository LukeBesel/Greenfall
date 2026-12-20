extends GutTest
## O115 (Opus queue, release resilience): Unicode, combining characters, punctuation and long
## player / profile / robot names through the real name cleaners, the real save writer
## (SaveManager.write_dict / read_save), New Game -> Continue (CradleMode.reset_all ->
## load_profile -> ProfileSlots.summary / read_continue_save) and WREN's real story substitution
## (Wren.say -> String.format). Report: docs/opus/O115.md. Seeded corpus: SEED below.
##
## Tests named test_defect_* assert that a defect REPRODUCES on base 6762a034; they flip red
## when the proposed production diff in docs/opus/O115.md is applied (then delete / invert them).

const SEED: int = 115
const CASES: int = 3000
const O115Names := preload("res://systems/opus/o115/o115_names.gd")

## Hand-picked names: every class the brief names, plus a few platform-input oddities.
var CORPUS: Dictionary = {
	"ascii_punct": "Mira's farm, #2 (100%) & co.",
	"format_tokens": "%s %d {name} {robot} %%",
	"bbcode": "[b]Lu[/b] [url=x]mi[/url]",
	"nfc": "Amélie",
	"nfd": "Ame\u0301lie",
	"hangul_jamo": "\u1112\u1161\u11AB\u1100\u1173\u11AF",
	"devanagari": "नमस्ते दुनिया",
	"thai": "สวัสดีชาวโลก",
	"arabic_rtl": "مرحبا بالعالم",
	"hebrew_mixed": "שלום Lumi 42",
	"cjk": "緑の惑星を育てる人",
	"emoji_zwj": "👩‍🚀 Ada 👨‍👩‍👧‍👦",
	"flags": "🇫🇷🇩🇪🇯🇵🇧🇷",
	"skin_tone": "👋🏽 Hi",
	"keycap": "1️⃣2️⃣3️⃣",
	"astral": "𝔊𝔯𝔢𝔢𝔫𝔣𝔞𝔩𝔩 𐐷",
	"zero_width": "Lu\u200Bmi\u200D\u2060",
	"bidi_override": "abc\u202Elivé",
	"nbsp_edges": "\u00A0 Lumi \u3000",
	"exactly_24": "abcdefghijklmnopqrstuvwx",
	"cluster_at_24": "abcdefghijklmnopqrstuvw" + "e\u0301" + "z",
	"flag_at_24": "abcdefghijklmnopqrstuvw" + "🇫🇷",
	"zwj_at_24": "abcdefghijklmnopqrst" + "👨‍👩‍👧‍👦",
	"long_cjk": "緑".repeat(80),
	"long_ascii": "x".repeat(500),
}

var _keep: Array


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled,
		CradleMode.profile.duplicate(true), CradleMode.persist, CradleMode.path_override,
		GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world, GameState.districts]
	SaveManager.dev_dir = "opus_115"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	SaveManager.slot = 0
	SaveManager.enabled = true
	CradleMode.profile = CradleMode.default_profile()
	ProfileSlots.dev_summaries = {}
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.profile = _keep[4]
	CradleMode.persist = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.flags = _keep[7]
	GameState.stats = _keep[8]
	GameState.world = _keep[9]
	GameState.districts = _keep[10]
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _cp(s: String) -> String:
	var out: PackedStringArray = []
	for i: int in s.length():
		out.append("%X" % s.unicode_at(i))
	return " ".join(out)


# --- 1. The profile name cleaner (ProfileSlots.clean_name), property search --------------------

func test_clean_name_invariants_over_seeded_corpus() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
	var inputs: Array[String] = []
	for k: String in CORPUS:
		inputs.append(CORPUS[k])
	for i: int in CASES:
		inputs.append(O115Names.random_name(rng))
	var bad: Array[String] = []
	var emptied: Array[String] = []
	for s: String in inputs:
		var c := ProfileSlots.clean_name(s)
		var why := O115Names.name_violation(s, c, ProfileSlots.NAME_MAX, ProfileSlots.clean_name)
		if why != "":
			bad.append("%s: [%s] -> [%s]" % [why, _cp(s), _cp(c)])
		elif c == "" and O115Names.has_visible(s):
			emptied.append(_cp(s))
	gut.p("clean_name: %d inputs (seed %d), %d invariant violations, %d visible names cleaned to empty" % [inputs.size(), SEED, bad.size(), emptied.size()])
	for line: String in bad.slice(0, 5):
		gut.p("  " + line)
	assert_eq(bad.size(), 0, "no control/line separator, <= NAME_MAX, idempotent, cut only at a grapheme boundary")
	gut.p("  emptied (expected: only names whose FIRST grapheme cluster exceeds NAME_MAX code points): %d" % emptied.size())


func test_defect_one_oversized_cluster_erases_a_visible_name() -> void:
	# Minimal counterexample: one letter with 24 combining marks (25 code points, 1 grapheme).
	var s := "Z" + "\u0301".repeat(ProfileSlots.NAME_MAX)
	assert_eq(ProfileSlots.clean_name(s), "", "REPRODUCES on base: a visible name becomes empty")
	assert_false(ProfileSlots.rename(2, s), "REPRODUCES: rename silently refused")
	# ui/profile_picker.gd _limit_name replaces the field text with clean_name(value) once it is
	# longer than NAME_MAX: typing / pasting such a name wipes the whole field.
	var entry := LineEdit.new()
	add_child_autofree(entry)
	ProfilePicker._limit_name(entry)
	entry.text = "Ana " + s
	entry.text_changed.emit(entry.text)  # what a keystroke / paste emits (insert_text_at_caret does not)
	assert_eq(entry.text, "Ana", "REPRODUCES: the field drops the whole cluster the player just typed")
	entry.text = s
	entry.text_changed.emit(entry.text)
	assert_eq(entry.text, "", "REPRODUCES: a field holding only that name is wiped")
	assert_eq(O115Names.clean_text(s, ProfileSlots.NAME_MAX), s.left(ProfileSlots.NAME_MAX), "proposed: keep a visible, shortened cluster")


func test_cleaned_names_never_split_a_grapheme() -> void:
	assert_eq(ProfileSlots.clean_name(CORPUS["cluster_at_24"]), "abcdefghijklmnopqrstuvw", "accent never orphaned")
	assert_eq(ProfileSlots.clean_name(CORPUS["flag_at_24"]), "abcdefghijklmnopqrstuvw", "flag pair never split")
	assert_eq(ProfileSlots.clean_name(CORPUS["zwj_at_24"]), "abcdefghijklmnopqrst", "joined emoji never split")
	assert_eq(ProfileSlots.clean_name(CORPUS["exactly_24"]), CORPUS["exactly_24"])
	assert_eq(ProfileSlots.clean_name(CORPUS["nfd"]), CORPUS["nfd"], "NFD kept byte-for-byte (no silent NFC)")
	assert_eq(ProfileSlots.clean_name(CORPUS["format_tokens"]), CORPUS["format_tokens"])


# --- 2. New Game -> save -> restart -> Continue, every corpus name -----------------------------

func test_every_corpus_name_survives_new_game_and_continue() -> void:
	var n := 0
	for k: String in CORPUS:
		var want := ProfileSlots.clean_name(CORPUS[k])
		if want == "":
			continue
		CradleMode.profile = CradleMode.default_profile()
		CradleMode.profile.erase("name")
		assert_true(CradleMode.reset_all(CORPUS[k]), "%s: New Game writes the profile" % k)
		assert_true(SaveManager.save_game(false), "%s: first autosave" % k)
		# Restart: nothing in memory, read everything back like the title screen / Continue.
		CradleMode.profile = {}
		CradleMode.load_profile()
		assert_eq(str(CradleMode.profile.get("name", "")), want, "%s: profile.save round trip [%s]" % [k, _cp(want)])
		assert_eq(str(ProfileSlots.summary(1)["name"]), want, "%s: title card" % k)
		assert_eq(ProfileSlots.display_name(CradleMode.profile, 1), want, "%s: Continue sub-line name" % k)
		assert_false(CradleMode.read_continue_save().is_empty(), "%s: Continue has a world" % k)
		# Rename an inactive profile to the raw (uncleaned) input and read it from its file.
		assert_true(ProfileSlots.rename(2, CORPUS[k]), "%s: rename profile 2" % k)
		assert_eq(str(ProfileSlots.summary(2)["name"]), want, "%s: renamed inactive profile" % k)
		n += 1
	gut.p("Continue round trips: %d corpus names" % n)
	assert_eq(n, CORPUS.size())


func test_seeded_names_survive_the_real_save_writer() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED + 1
	var path := SaveManager.profile_dir(3).path_join("o115_probe.save")
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var mism := 0
	for i: int in 400:
		var s := O115Names.random_name(rng)
		assert_true(SaveManager.write_dict(path, {"name": s, "i": i}))
		var back := SaveManager.read_save(path)
		if str(back.get("name", "")) != s or int(back.get("i", -1)) != i:
			mism += 1
			if mism <= 3:
				gut.p("  mismatch [%s] -> [%s]" % [_cp(s), _cp(str(back.get("name", "")))])
	assert_eq(mism, 0, "400 seeded raw names (seed %d) round-trip exactly through write_dict/read_save" % (SEED + 1))


# --- 3. Names already on disk are never re-cleaned (older builds, hand edits, cloud) ----------

func test_defect_loaded_profile_names_are_shown_raw() -> void:
	var cases: Dictionary = {
		# key: [value on disk, shown on base (reproduced), shown with the proposed fix]
		"json_null": [null, "<null>", "Profile 1"],
		"number": [7.0, "7.0", "Profile 1"],
		"old_build_cr": ["An\ra", "An\ra", "An a"],
		"line_sep": ["Ana\u2028Bo", "Ana\u2028Bo", "Ana Bo"],
		"huge": ["y".repeat(5000), "y".repeat(5000), "y".repeat(24)],
	}
	for k: String in cases:
		var d := CradleMode.default_profile()
		d["name"] = cases[k][0]
		assert_true(SaveManager.write_dict(CradleMode.profile_path(), d))
		CradleMode.profile = {}
		CradleMode.load_profile()
		var shown := ProfileSlots.display_name(CradleMode.profile, 1)
		assert_true(shown == cases[k][1], "%s: REPRODUCES on base (shown raw on the title / Continue): %d chars [%s]" % [k, shown.length(), _cp(shown.left(8))])
		var fixed := O115Names.display_name_fixed(d, 1)
		assert_true(fixed == cases[k][2], "%s: proposed from_dict + display_name: [%s]" % [k, _cp(fixed.left(8))])


# --- 4. Robot names (RobotBuilder.rename) -------------------------------------------------------

func _bot(rname: String) -> Robot:
	var r := Robot.new()
	r.type_id = "scoopie"
	r.robot_name = rname
	add_child_autofree(r)
	return r


func test_defect_robot_rename_splits_graphemes_and_keeps_controls() -> void:
	var w := GameState.world
	GameState.world = {}
	var r := _bot("Tester-01")
	var cases: Dictionary = {
		# input: base result (reproduced)
		"accent_at_16": ["abcdefghijklmno" + "e\u0301", "abcdefghijklmnoe"],
		"flag_at_16": ["abcdefghijklmno" + "🇫🇷", "abcdefghijklmno" + "🇫"],
		"zwj_at_16": ["abcdefghijklm" + "👨‍👩‍👧", "abcdefghijklm" + "👨‍👩"],
		"newline": ["Bo\nBo", "Bo\nBo"],
		"tab": ["Bo\tBo", "Bo\tBo"],
	}
	for k: String in cases:
		r.robot_name = "Tester-01"
		assert_eq(RobotBuilder.rename(null, r, cases[k][0]), "", k)
		assert_eq(r.robot_name, cases[k][1], "%s: REPRODUCES on base [%s]" % [k, _cp(r.robot_name)])
		var fixed := O115Names.clean_robot_name(cases[k][0])
		assert_eq(O115Names.name_violation(cases[k][0], fixed, RobotBuilder_NAME_MAX, O115Names.clean_robot_name), "", "%s: proposed cleaner" % k)
	# LineEdit (the builder's rename field) accepts a pasted newline / tab as typed text.
	var le := LineEdit.new()
	add_child_autofree(le)
	le.insert_text_at_caret("Bo\nBo\t")
	assert_eq(le.text, "Bo\nBo\t", "LineEdit itself does not strip controls (headless, insert_text_at_caret)")
	GameState.world = w

const RobotBuilder_NAME_MAX: int = 16


func test_robot_names_visually_equal_are_distinct_keys() -> void:
	# NFC vs NFD: two robots can carry names that render identically. Orders keep working
	# (exact-string keys), but find_robot / "already called" never sees the clash.
	var f := Fleet.new()
	add_child_autofree(f)
	assert_ne("Amélie", "Ame\u0301lie")
	assert_null(f.find_robot("Ame\u0301lie"))
	gut.p("NFC/NFD look-alike robot names are accepted as different (cosmetic, no accounting key).")
	pass_test("documented")


# --- 5. Story substitution with a user-chosen robot name (real Wren.say) ----------------------

func test_defect_robot_name_tokens_are_expanded_by_story_lines() -> void:
	var lines: Dictionary = Economy.read_json("res://data/events.json")["wren"]
	var w := Wren.new()
	autofree(w)
	w.lines = {"event_robot_hiccup": lines["event_robot_hiccup"]}
	var expect: Dictionary = {
		"Bo{animal}": "Bo",           # REPRODUCES: a later key expands inside the inserted name
		"{name}": "{name}",           # earlier key: kept literally (order-dependent)
		"%s 100% [b]x[/b]": "%s 100% [b]x[/b]",
		"Ame\u0301lie 👩‍🚀": "Ame\u0301lie 👩‍🚀",
	}
	for nm: String in expect:
		GameState.flags = {}
		w._queue.clear()
		w.say("event_robot_hiccup", 1.0, true, {"robot": nm, "animal": ""}, 1)
		assert_eq(w._queue.size(), 1, nm)
		var text: String = str(w._queue[0]["text"]) if not w._queue.is_empty() else ""
		assert_true(text.begins_with(expect[nm] + " "), "[%s] -> [%s]" % [nm, text])
		var safe := O115Names.format_once(tr(str(lines["event_robot_hiccup"][1][0])), {"name": "Lumi", "robot": nm, "animal": ""})
		assert_true(safe.begins_with(nm + " "), "proposed single-pass format keeps [%s]: [%s]" % [nm, safe])
