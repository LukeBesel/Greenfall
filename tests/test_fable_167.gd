extends GutTest
## [f167] Player names with accents, emoji and Windows device names through the real profile
## save (ProfileSlots.rename, CradleMode.reset_all, SaveManager.write_dict / read_save) and the
## title card (ProfileSlots.summary). docs/fable/F166.md (F167) has the table this prints.

const Guard := preload("res://systems/fable/f167/name_guard.gd")

var _keep: Array

## Every name the save folder may hold after any rename: none comes from the player.
const ALLOWED: Array[String] = ["profiles.cfg", "p1/", "p2/", "p2/profile.save", "p2/profile.save.bak"]

# [label, name]. Escapes keep this file plain ASCII.
var NAMES: Array = [
	["plain", "Mira"],
	["composed accents", "Zo\u00eb \u00c5ngstr\u00f6m"],
	["decomposed accents", "Zoe\u0308 A\u030angstro\u0308m"],
	["decomposed, cut inside the last letter", "abcdefghijklmnopqrstuvwe\u0301xyz"],
	["family emoji at the cut", "abcdefghijklmnopqrstuv\U01F468\u200d\U01F469\u200d\U01F467\u200d\U01F466"],
	["flag at the cut", "abcdefghijklmnopqrstuvw\U01F1E9\U01F1EA"],
	["skin tone at the cut", "abcdefghijklmnopqrstuvw\U01F44D\U01F3FD"],
	["emoji only", "\U01F331\U01F916\U01F680"],
	["device name", "CON"],
	["device name with extension", "nul.txt"],
	["device name COM1", "COM1"],
	["path climb", "..\\..\\Windows"],
	["slashes", "a/b\\c:d"],
	["stream", "save:evil"],
	["trailing dot", "Dad."],
	["format marks", "%s %d {0}"],
	["markup", "[b]Sol[/b]"],
	["right-to-left override", "Sol" + String.chr(0x202E) + "gnp.exe"],
	["zero width", "So" + String.chr(0x200B) + "l"],
	["line breaks", "So\r\nl\tx"],
	["long", "The quick brown fox jumps over the lazy dog again and again"],
	["CJK", "\u65e5\u672c\u8a9e\u306e\u540d\u524d"],
	["Arabic with marks", "\u0645\u064f\u062d\u064e\u0645\u0651\u064e\u062f"],
]


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile.duplicate(true), CradleMode.persist,
		CradleMode.path_override]
	SaveManager.dev_dir = "f167_test"
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	SaveManager.set_profile(1)
	CradleMode.profile = CradleMode.default_profile()
	ProfileSlots.dev_summaries = {}


func after_each() -> void:
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _hex(s: String) -> String:
	var out: PackedStringArray = []
	for i: int in s.length():
		out.append("%X" % s.unicode_at(i))
	return " ".join(out)


func _roots() -> PackedStringArray:
	return PackedStringArray([OS.get_user_data_dir(), OS.get_environment("HOME"), OS.get_environment("USERPROFILE")])


## Each name through a real rename of profile 2 (not the active one: a file write, then a fresh
## read from disk) and through the title card.
func test_names_round_trip_through_the_real_profile_save() -> void:
	for row: Array in NAMES:
		var typed: String = row[1]
		var want: String = ProfileSlots.clean_name(typed)
		assert_true(ProfileSlots.rename(2, typed), "%s: saved" % row[0])
		var on_disk: Dictionary = SaveManager.read_dict(ProfileSlots.profile_file(2))
		assert_eq(str(on_disk.get("name", "")), want, "%s: the file holds the cleaned name, code point for code point" % row[0])
		assert_eq(_hex(str(on_disk.get("name", ""))), _hex(want), "%s: no character changed form" % row[0])
		assert_eq(str(ProfileSlots.summary(2)["name"]), want, "%s: the title card shows it" % row[0])
		# The name stays inside the file: the save folder holds the same file names every time.
		var files: PackedStringArray = Guard.tree(SaveManager.root_dir())
		for f: String in files:
			assert_true(ALLOWED.has(f), "%s: %s is one of the fixed save file names" % [row[0], f])
		for f: String in files:
			assert_false(Guard.unsafe_as_file(f.trim_suffix("/").get_file()), "%s is a legal Windows file name" % f)
		assert_eq(Guard.machine_paths(on_disk, _roots()).size(), 0, "%s: no machine path in the profile file" % row[0])
		assert_eq(Guard.machine_paths(ProfileSlots.summary(2), _roots()).size(), 0, "%s: no machine path on the card" % row[0])


## The same through New Game on the active profile and a reload from disk.
func test_new_game_names_survive_reload() -> void:
	for row: Array in NAMES:
		var want: String = ProfileSlots.clean_name(row[1])
		assert_true(CradleMode.reset_all(row[1]), "%s: new game" % row[0])
		CradleMode.reload_for_profile()
		assert_eq(_hex(str(CradleMode.profile.get("name", ""))), _hex(want), "%s survives a reload" % row[0])
		assert_eq(ProfileSlots.display_name(CradleMode.profile, 1), want)
		assert_eq(Guard.machine_paths(CradleMode.profile, _roots()).size(), 0)


## What the live rule does to each name, against the proposed rule. Printed for the report.
func test_truncation_and_hidden_characters() -> void:
	var split: Array[String] = []
	var hidden: Array[String] = []
	for row: Array in NAMES:
		var typed: String = row[1]
		var live: String = ProfileSlots.clean_name(typed)
		var safe: String = Guard.safe_name(typed, ProfileSlots.NAME_MAX)
		var pre: String = typed.replace("\n", " ").replace("\t", " ").strip_edges()
		var cut: bool = Guard.cut_splits(pre, ProfileSlots.NAME_MAX)
		var hid: bool = false
		for i: int in live.length():
			hid = hid or Guard.hidden(live.unicode_at(i))
		if cut:
			split.append(row[0])
		if hid:
			hidden.append(row[0])
		gut.p("%-40s live %2d cp%s%s | safe %2d cp" % [row[0], live.length(), " SPLIT" if cut else "", " HIDDEN" if hid else "", safe.length()])
		# The proposed rule: never longer, never split, nothing hidden, stable on a second pass.
		assert_lte(safe.length(), ProfileSlots.NAME_MAX)
		assert_eq(Guard.safe_name(safe, ProfileSlots.NAME_MAX), safe, "%s: cleaning twice changes nothing" % row[0])
		for i: int in safe.length():
			assert_false(Guard.hidden(safe.unicode_at(i)), "%s: nothing hidden is kept" % row[0])
		if safe.length() > 0:
			assert_false(Guard.extends_previous(safe.unicode_at(0)), "%s: does not start with a loose mark" % row[0])
			assert_ne(safe.unicode_at(safe.length() - 1), Guard.ZWJ, "%s: does not end with a joiner" % row[0])
		if not cut and not hid:
			assert_eq(safe, live, "%s: a name the live rule handles well is unchanged" % row[0])
	gut.p("live rule splits a visible character in: %s" % ", ".join(split))
	gut.p("live rule keeps hidden characters in: %s" % ", ".join(hidden))
	assert_eq(split, ["decomposed, cut inside the last letter", "family emoji at the cut", "flag at the cut", "skin tone at the cut"] as Array[String])
	assert_eq(hidden, ["right-to-left override", "zero width", "line breaks"] as Array[String])


## The cluster rule against the engine's own text shaping, where it is available.
func test_clusters_agree_with_the_text_server() -> void:
	var ts := TextServerManager.get_primary_interface()
	if ts == null or not ts.has_method("string_get_character_breaks"):
		pass_test("no text server here")
		return
	var checked: int = 0
	for row: Array in NAMES:
		var s: String = row[1]
		var theirs: PackedInt32Array = ts.string_get_character_breaks(s)
		if theirs.is_empty():
			continue
		var mine: PackedInt32Array = Guard.clusters(s)
		var ends := PackedInt32Array()
		for i: int in range(1, mine.size()):
			ends.append(mine[i])
		ends.append(s.length())
		if theirs[0] == 0:
			ends.insert(0, 0)
		if row[0] in ["line breaks", "right-to-left override", "zero width"]:
			continue  # control characters: the two rules need not agree, and safe_name removes them
		assert_eq(Array(ends), Array(theirs), "%s: same visible characters as the engine" % row[0])
		checked += 1
	gut.p("%d names checked against %s" % [checked, ts.get_name()])
