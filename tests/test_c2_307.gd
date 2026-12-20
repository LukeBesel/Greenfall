extends GutTest
## C307 (Claude 2): profile-name collisions under case and Unicode normalization.
## Save profiles live in numbered folders (p1..p3), so a name never picks a folder: the data side
## must stay separate whatever the names are, and the title-screen side (ProfilePicker shows
## summary.name.to_upper(); Start over / Delete confirm with summary.name) is where look-alike names
## meet. Real ProfileSlots / SaveManager / CradleMode calls in an isolated --save-dir root.

const Kit := preload("res://systems/claude2/c306/port_kit.gd")
const DEV: String = "c307_names"

var _keep: Array


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile.duplicate(true), CradleMode.persist,
		CradleMode.path_override, GameState.to_dict()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	ProfileSlots.dev_summaries = {}
	SaveManager.dev_dir = DEV
	Kit.wipe(SaveManager.root_dir())


func after_each() -> void:
	SaveManager.finish_write()
	Kit.wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	GameState.from_dict(_keep[6])
	SteamService.detach()


## Pairs a player can type that look alike on the title card. [label, a, b].
static func pairs() -> Array:
	return [
		["case", "zoe", "ZOE"],
		["case_mixed", "Zo\u00eb", "zO\u00cb"],
		["nfc_nfd", "Zo\u00eb", "Zoe\u0308"],
		["nfc_nfd_upper", "ZO\u00cb", "ZOE\u0308"],
		["fullwidth", "Zoe", "\uff3a\uff4f\uff45"],
		["ligature", "fin", "\ufb01n"],
		["sharp_s", "Stra\u00dfe", "STRASSE"],
		["dotless_i", "iris", "\u0131r\u0131s"],
		["cyrillic", "Ace", "\u0410\u0441\u0435"],
		["zwsp", "Zoe", "Zo\u200be"],
		["nbsp_edge", "Zoe", "Zoe\u00a0"],
		["default_label", "", "Profile 1"],
	]


## What the picker shows as a card's title for typed name `typed` in slot `n` (ui/profile_picker.gd:99).
static func card_title(typed: String, n: int) -> String:
	return ProfileSlots.display_name({"name": ProfileSlots.clean_name(typed)}, n).to_upper()


# --- Pure: which look-alike pairs survive clean_name and meet on the title card ------------------

func test_lookalike_pairs_after_clean_name() -> void:
	var rows: Array = []
	var same_title: Array = []
	for p: Array in pairs():
		var a: String = ProfileSlots.clean_name(p[1])
		var b: String = ProfileSlots.clean_name(p[2])
		var ta: String = card_title(p[1], 1)
		var tb: String = card_title(p[2], 2)
		rows.append("%s: clean %s|%s  title %s|%s  bytes_equal=%s titles_equal=%s" % [p[0], a.c_escape(), b.c_escape(), ta.c_escape(), tb.c_escape(), a == b, ta == tb])
		if ta == tb:
			same_title.append(p[0])
	for r: String in rows:
		gut.p("[c307] " + r)
	gut.p("[c307] identical card titles: %s" % str(same_title))
	# Godot strings keep code points: nothing folds case or normalizes, so every pair stays two names.
	for p: Array in pairs():
		if p[0] != "nbsp_edge" and p[0] != "default_label":
			assert_ne(ProfileSlots.clean_name(p[1]), ProfileSlots.clean_name(p[2]), "%s: stored names differ" % p[0])
	# The title card upper-cases, so plain case pairs print the same title on two cards.
	assert_has(same_title, "case", "REPRODUCES: 'zoe' and 'ZOE' give two cards titled ZOE")
	assert_has(same_title, "case_mixed", "REPRODUCES: 'Zoë' and 'zOË' give two cards titled ZOË")
	# A typed name equal to another slot's automatic label.
	assert_eq(card_title("", 1), card_title("Profile 1", 2), "REPRODUCES: slot 2 named 'Profile 1' shows the same title as an unnamed slot 1")
	# U+200B (format, Cf) survives clean_name: an invisible difference.
	assert_true(ProfileSlots.clean_name("Zo\u200be").contains("\u200b"), "REPRODUCES: zero-width space kept in a profile name")
	# U+00A0 at the edge: strip_edges only trims ASCII space and controls.
	gut.p("[c307] nbsp edge kept: %s" % ProfileSlots.clean_name("Zoe\u00a0").ends_with("\u00a0"))


func test_invisible_only_names_are_accepted_and_show_blank() -> void:
	var blanks: Dictionary = {"zwsp": "\u200b", "nbsp": "\u00a0", "ideographic": "\u3000", "zwj": "\u200d",
		"lrm": "\u200e", "word_joiner": "\u2060", "hangul_filler": "\u3164", "combining_only": "\u0308"}
	var accepted: Array = []
	for k: String in blanks:
		var c: String = ProfileSlots.clean_name(blanks[k])
		if c != "":
			accepted.append(k)
	gut.p("[c307] invisible-only names accepted by clean_name: %s" % str(accepted))
	assert_has(accepted, "zwsp", "REPRODUCES: a name of one zero-width space is accepted (card title looks empty, not 'Profile N')")
	assert_has(accepted, "nbsp", "REPRODUCES: a name of one no-break space is accepted")


# --- NAME_MAX counts code points: the same visible name keeps fewer letters in NFD --------------

func test_name_max_counts_code_points_not_letters() -> void:
	var nfc: String = "\u00dc".repeat(30)
	var nfd: String = "U\u0308".repeat(30)
	var a: String = ProfileSlots.clean_name(nfc)
	var b: String = ProfileSlots.clean_name(nfd)
	var re := RegEx.create_from_string(r"\X")
	var letters_a: int = re.search_all(a).size()
	var letters_b: int = re.search_all(b).size()
	gut.p("[c307] NAME_MAX %d: NFC keeps %d letters (%d code points), NFD keeps %d letters (%d code points)" % [ProfileSlots.NAME_MAX, letters_a, a.length(), letters_b, b.length()])
	assert_eq(letters_a, ProfileSlots.NAME_MAX)
	assert_eq(letters_b, ProfileSlots.NAME_MAX / 2, "REPRODUCES: a macOS (NFD) keyboard name keeps half as many letters")
	assert_false(b.ends_with("U"), "no split cluster at the limit")
	# A family emoji is 5 code points: four of them fill the limit.
	var fam: String = "\U01F468\u200D\U01F469\u200D\U01F467"
	var c: String = ProfileSlots.clean_name(fam.repeat(6))
	gut.p("[c307] family emoji x6 keeps %d clusters" % re.search_all(c).size())
	assert_eq(re.search_all(c).size(), 4)


# --- Real files: look-alike names on three profiles never mix their data -----------------------

func test_lookalike_names_keep_profiles_apart_on_disk() -> void:
	var names: Array = ["Zo\u00eb", "Zoe\u0308", "ZO\u00cb"]
	var cubes: Array = [11.0, 22.0, 33.0]
	for i: int in 3:
		var n: int = i + 1
		SaveManager.set_profile(n)
		SaveManager.slot = 0
		CradleMode.profile = CradleMode.default_profile()
		GameState.from_dict({})
		GameState.currencies["cubes"] = BigNum.new(cubes[i], 0)
		GameState.flags["c307_owner"] = n
		assert_true(SaveManager.save_game(false), "save p%d" % n)
		assert_true(ProfileSlots.rename(n, names[i]), "rename p%d (current)" % n)
	# Rename the non-current ones back and forth across each other's names (the off-profile path).
	assert_eq(SaveManager.profile_slot, 3)
	assert_true(ProfileSlots.rename(1, names[1]))
	assert_true(ProfileSlots.rename(2, names[0]))
	var titles: Array = []
	for n: int in [1, 2, 3]:
		var s: Dictionary = ProfileSlots.summary(n)
		titles.append(str(s["name"]).to_upper())
		assert_eq(int(s["cubes"]), int(cubes[n - 1]), "p%d card shows its own cubes" % n)
		var d: Dictionary = SaveManager.read_save(SaveManager.profile_dir(n).path_join("slot_0.save"))
		assert_eq(int(d["flags"]["c307_owner"]), n, "p%d slot holds its own save" % n)
	assert_eq(str(ProfileSlots.summary(1)["name"]), names[1], "p1 renamed off-profile")
	assert_eq(str(ProfileSlots.summary(2)["name"]), names[0], "p2 renamed off-profile")
	gut.p("[c307] three card titles: %s" % str(titles.map(func(t: String) -> String: return t.c_escape())))
	# p1 (NFD "ZOË") and p3 ("ZOË") print as the same glyphs; Godot's to_upper on the NFD form keeps
	# the combining mark after E, so the strings differ but render alike.
	assert_ne(titles[0], titles[2], "code points differ")
	var m: Dictionary = Kit.manifest(SaveManager.root_dir())
	gut.p("[c307] tree: %s" % str(m.keys()))
	for k: String in m.keys():
		assert_false(k.contains("\u00eb") or k.contains("\u0308") or k.to_lower().contains("zo"), "no file or folder is named after a profile name: %s" % k)
	# Deleting one look-alike profile leaves the other two whole.
	SaveManager.delete_profile(1)
	assert_true(bool(ProfileSlots.summary(1).get("empty")), "p1 erased")
	assert_eq(int(ProfileSlots.summary(2)["cubes"]), 22)
	assert_eq(int(ProfileSlots.summary(3)["cubes"]), 33)


# --- --save-dir names and Steam Cloud names under a case-insensitive key ------------------------

## The cloud names (SteamCloud.cloud_name) of every file a played tree holds, folded the way
## Steam Remote Storage and Windows/macOS default volumes treat names (case only; simulated).
func test_cloud_and_tree_names_unique_when_case_folded() -> void:
	for n: int in [1, 2, 3]:
		SaveManager.set_profile(n)
		CradleMode.profile = CradleMode.default_profile()
		GameState.from_dict({})
		for s: int in [0, 1]:
			SaveManager.slot = s
			assert_true(SaveManager.save_game(false))
			assert_true(SaveManager.save_game(false))  # .bak
		assert_true(CradleMode.save_profile())
	var m: Dictionary = Kit.manifest(SaveManager.root_dir())
	var folded: Dictionary = {}
	var cloud: Dictionary = {}
	for k: String in m:
		folded.get_or_add(k.to_lower(), []).append(k)
		var cn: String = SteamCloud.cloud_name(SaveManager.root_dir().path_join(k))
		if k.ends_with(".save"):
			cloud.get_or_add(cn.to_lower(), []).append(k)
	for k: String in folded:
		assert_eq((folded[k] as Array).size(), 1, "case-folded tree name unique: %s" % str(folded[k]))
	for k: String in cloud:
		assert_eq((cloud[k] as Array).size(), 1, "case-folded cloud name unique: %s" % str(cloud[k]))
		assert_eq(k, str(SteamCloud.cloud_name(SaveManager.root_dir().path_join(cloud[k][0]))), "cloud names are already lower case")
	gut.p("[c307] %d files, %d cloud .save names, all unique when case-folded" % [m.size(), cloud.size()])


func test_save_dir_names_differing_by_case_are_two_folders_here() -> void:
	# --save-dir=NAME is cleaned with validate_filename only (no case or Unicode folding).
	var a: String = "C307Run".validate_filename()
	var b: String = "c307run".validate_filename()
	assert_ne(a, b)
	SaveManager.dev_dir = a
	var ra: String = SaveManager.root_dir()
	SaveManager.dev_dir = b
	var rb: String = SaveManager.root_dir()
	DirAccess.make_dir_recursive_absolute(ra)
	var aliased: bool = DirAccess.dir_exists_absolute(rb)
	gut.p("[c307] %s and %s alias on this volume: %s (Linux ext4: no; simulated NTFS/APFS default: yes)" % [ra, rb, aliased])
	assert_false(aliased, "case-sensitive volume")
	Kit.wipe(ra)
	SaveManager.dev_dir = DEV


# --- Names that must survive any cleaning change (base and the proposed diff alike) ------------

func test_joiner_flag_and_script_names_survive_clean_name() -> void:
	var keep: Array = ["\U01F3F4\U0E0067\U0E0062\U0E0073\U0E0063\U0E0074\U0E007F",  # Scotland flag (tag characters, Cf)
		"\U01F469\u200D\U01F680",  # astronaut (ZWJ)
		"\u0645\u06CC\u200C\u062E\u0648\u0627\u0647\u0645",  # Persian with ZWNJ
		"Zo\u00eb", "Zoe\u0308", "\u65e5\u672c", "Ada Lumi", "!!", "\u2605"]
	for k: String in keep:
		assert_eq(ProfileSlots.clean_name(k), k, "kept as typed: %s" % k.c_escape())
