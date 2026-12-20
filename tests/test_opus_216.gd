extends GutTest
## O216 (docs/opus/O216.md): Unicode profile names through Rename, Continue and the choice of
## profile copy (main, the .tmp of a write cut between its renames, the .bak). Real production
## calls: ProfileSlots.rename / summary / read_profile, CradleMode.reload_for_profile /
## read_continue_save, SaveManager.save_game / load_game, Homeward.travel_to_planet, and the
## rename dialog's own field (a real LineEdit + ProfilePicker._limit_name). Fixture: a real
## Verdance -> Ochre campaign in profile 2 (copied from tests/test_opus_125.gd), profile 1 active
## when the title reads or renames profile 2. Profile-file damage is a fixture.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const P := 2
const Q := 1

## Names that are hard for a text pipeline. Each is <= 24 code points so clean_name keeps it.
static func corpus() -> Array:
	var c := []
	c.append(["nfc", "Jos\u00e9 \u00c5sa"])
	c.append(["nfd", "Jose\u0301 A\u030asa"])
	c.append(["hangul_jamo", "\u1112\u1161\u11ab\u1100\u1173\u11af"])
	c.append(["cjk", "\u7eff\u8272\u7684\u661f\u7403"])
	c.append(["rtl_mixed", "\u05e9\u05dc\u05d5\u05dd Pilot \u0645\u0631\u062d\u0628\u0627"])
	c.append(["zwj_family", "Mom \U0001F469\u200D\U0001F469\u200D\U0001F467\u200D\U0001F466"])
	c.append(["flags_skin", "\U0001F1EB\U0001F1F7\U0001F1EF\U0001F1F5 \U0001F44B\U0001F3FD"])
	c.append(["devanagari", "\u0928\u092e\u0938\u094d\u0924\u0947"])
	c.append(["astral_math", "\U0001D4D6\U0001D4F2\U0001D4FB\U0001D4EA"])
	c.append(["format_chars", "%s {name} [b]x[/b] %d"])
	c.append(["exactly_24", "abcdefghijklmnopqrstuvw\u00e9"])
	c.append(["nfd_at_limit", "abcdefghijklmnopqrstuvwe\u0301"])  # 25 cp: the accented e must go whole
	return c

var _state: Dictionary
var _previous: Array


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_opus_216_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	GameState._income_log = []
	GameState._crew_sales = []


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	for n: int in [1, 2, 3]:
		var dir := SaveManager.profile_dir(n)
		if DirAccess.dir_exists_absolute(dir):
			for f: String in DirAccess.get_files_at(dir):
				DirAccess.remove_absolute(dir.path_join(f))
			DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _previous[0]
	SaveManager.profile_slot = _previous[1]
	SaveManager.slot = _previous[2]
	CradleMode.profile = _previous[3]
	CradleMode.persist = _previous[4]
	CradleMode.path_override = _previous[5]
	Economy.planet["name"] = _previous[6]
	Loader.active = _previous[7]
	Homeward.hud_override = _previous[8]
	for key: String in STATE:
		GameState.set(key, _state[key])
	Research.reload()


func _activate(n: int) -> void:
	SaveManager.finish_write()
	SaveManager.set_profile(n)
	CradleMode.profile = {}
	CradleMode.reload_for_profile()
	GameState.new_game()


func _pfile() -> String:
	return ProfileSlots.profile_file(P)


func _put(path: String, bytes: PackedByteArray) -> void:
	FileAccess.open(path, FileAccess.WRITE).store_buffer(bytes)


## Profile 2 named `first` (typed in the active profile's Rename): Verdance, then Ochre.
func _campaign(first: String) -> void:
	_activate(P)
	assert_true(ProfileSlots.rename(P, first), "active rename")
	GameState.add_currency("parts", BigNum.from_float(37.25))
	GameState.stats["time_played"] = 3600.0
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.travel_to_planet(1, null))
	GameState.stats["time_played"] = 1800.0
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())


func _cps(s: String) -> String:
	var out := PackedStringArray()
	for i in s.length():
		out.append("%X" % s.unicode_at(i))
	return " ".join(out)


## What the player sees and gets: title card name (profile 1 active), raw file name, Continue's
## profile name and Continue line, the DELETE / START OVER dialog title, world count and world.
func _observe() -> Dictionary:
	_activate(Q)
	var title := ProfileSlots.summary(P)
	var out := {"title": str(title["name"]), "title_worlds": int(title["worlds"]),
		"delete": TranslationServer.translate("DELETE %s?") % title["name"]}
	_activate(P)
	var saved := CradleMode.read_continue_save()
	out["continue_line"] = str(ProfileSlots.summary_from(CradleMode.profile, saved, P)["name"])
	out["continue"] = ProfileSlots.display_name(CradleMode.profile, P)
	out["worlds"] = CradleMode.worlds().size()
	out["world"] = CradleMode.world_name()
	out["loads"] = SaveManager.load_game()
	return out


## Every surface shows exactly `want`, code point for code point.
func _assert_everywhere(o: Dictionary, want: String, why: String) -> void:
	for k: String in ["title", "continue_line", "continue"]:
		assert_eq(_cps(str(o[k])), _cps(want), "%s: %s" % [why, k])
	assert_true(str(o["delete"]).contains(want), why + ": DELETE dialog names it")
	assert_eq(o["worlds"], 2, why + ": both worlds")
	assert_eq(o["title_worlds"], 2, why + ": title card worlds")
	assert_eq(o["world"], "Ochre", why + ": Continue world")
	assert_true(o["loads"], why + ": Continue loads")


func test_clean_name_keeps_every_corpus_name_and_cuts_only_whole_clusters() -> void:
	for row: Array in corpus():
		var got := ProfileSlots.clean_name(row[1])
		if row[0] == "nfd_at_limit":
			assert_eq(_cps(got), _cps("abcdefghijklmnopqrstuvw"), "the decomposed e is dropped whole")
		else:
			assert_eq(_cps(got), _cps(row[1]), row[0])


## Rename from another profile: the new name reaches the file, the title, Continue and the
## dialogs unchanged; the worlds stay.
func test_rename_from_the_title_round_trips(i: int = use_parameters(range(11))) -> void:
	var rows := corpus()
	var first: String = rows[(i + 1) % rows.size()][1]
	var second: String = rows[i][1]
	_campaign(first)
	_activate(Q)
	assert_true(ProfileSlots.rename(P, second))
	assert_eq(_cps(str(SaveManager.read_dict(_pfile()).get("name", ""))), _cps(second), "file")
	assert_eq(_cps(str(SaveManager.read_dict(_pfile() + ".bak").get("name", ""))), _cps(ProfileSlots.clean_name(first)), "the backup keeps the name before")
	_assert_everywhere(_observe(), ProfileSlots.clean_name(second), rows[i][0])


## Backup selection after a rename: the copy the game picks decides the name, the worlds and
## the Continue world together (never a new name over old worlds or the reverse).
##   garbage: main unreadable -> the .bak (old name, same worlds)
##   cut:     write cut between its renames (main already rotated to .bak, new copy left as .tmp) -> new name
##   shape:   main valid JSON with wrong types -> base reads it (O012 part 1 skips it)
func test_backup_selection_after_a_rename_keeps_name_and_worlds_together(c: Array = use_parameters([
		["garbage", 5], ["cut", 5], ["garbage", 1], ["cut", 1], ["garbage", 3], ["cut", 9]])) -> void:
	var rows := corpus()
	var first: String = rows[c[1]][1]
	var second: String = rows[(c[1] + 4) % rows.size()][1]
	_campaign(first)
	_activate(Q)
	assert_true(ProfileSlots.rename(P, second))
	var renamed := FileAccess.get_file_as_bytes(_pfile())
	var before := FileAccess.get_file_as_bytes(_pfile() + ".bak")
	for ext: String in ["", ".tmp", ".bak"]:
		DirAccess.remove_absolute(_pfile() + ext)
	match c[0]:
		"garbage":
			_put(_pfile(), "not a profile, not zstd either".to_utf8_buffer())
			_put(_pfile() + ".bak", before)
		"cut":
			_put(_pfile() + ".tmp", renamed)
			_put(_pfile() + ".bak", before)
	var o := _observe()
	_assert_everywhere(o, ProfileSlots.clean_name(first if c[0] == "garbage" else second), "%s/%s" % [c[0], rows[c[1]][0]])


## The Rename dialog: its field starts as the card's name (summary), _limit_name guards typing,
## and Save without an edit calls rename with that text. The stored name must not change.
func test_rename_dialog_saved_without_an_edit_changes_nothing(i: int = use_parameters(range(11))) -> void:
	var name: String = corpus()[i][1]
	_campaign(name)
	_activate(Q)
	var le := LineEdit.new()
	add_child_autofree(le)
	le.text = ProfileSlots.summary(P)["name"]
	ProfilePicker._limit_name(le)
	assert_true(ProfileSlots.rename(P, le.text))
	assert_eq(_cps(str(SaveManager.read_dict(_pfile()).get("name", ""))), _cps(ProfileSlots.clean_name(name)), corpus()[i][0])


## An unnamed profile's card says "Profile 2" (translated). The dialog pre-fills that label, so
## Save without typing stores the label as the profile's own name: it no longer follows the
## language and can no longer be told from a name the player chose. Asserted as it is on base.
func test_unnamed_profile_rename_dialog_stores_the_automatic_label() -> void:
	_activate(P)
	assert_true(SaveManager.save_game(false))
	assert_true(CradleMode.save_profile())
	assert_false(SaveManager.read_dict(_pfile()).has("name"), "no name yet")
	_activate(Q)
	var le := LineEdit.new()
	add_child_autofree(le)
	le.text = ProfileSlots.summary(P)["name"]
	ProfilePicker._limit_name(le)
	assert_eq(le.text, "Profile 2")
	assert_true(ProfileSlots.rename(P, le.text))
	assert_eq(str(SaveManager.read_dict(_pfile()).get("name", "")), "Profile 2",
		"REPRODUCES (low): the automatic label is written as the profile's name")


## Names a typed field can never hold but a cloud copy or a hand edit can: the profile must stay
## readable and keep its worlds.
func test_names_from_outside_the_game_never_cost_the_profile() -> void:
	_campaign("Pilot")
	var raw := SaveManager.read_dict(_pfile())
	# (1) a JSON \ud800 escape (lone surrogate): Godot's parser rejects the whole file.
	var text := JSON.stringify(raw).replace("\"name\":\"Pilot\"", "\"name\":\"A\\ud800B\"")
	assert_true(text.contains("\\ud800"))
	DirAccess.remove_absolute(_pfile())
	var f := FileAccess.open_compressed(_pfile(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_string(text)
	f = null
	_activate(Q)
	var title := ProfileSlots.summary(P)
	gut.p("lone-surrogate escape: title name=%s worlds=%d (the .bak is read)" % [title["name"], title["worlds"]])
	assert_eq(int(title["worlds"]), 2, "the backup still carries both worlds")
	assert_engine_error("error != Error::OK")  # Godot's JSON parser on the unpaired surrogate
	# (2) a name that is not a string at all
	raw["name"] = 7
	DirAccess.remove_absolute(_pfile())
	f = FileAccess.open_compressed(_pfile(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	f.store_string(JSON.stringify(raw))
	f = null
	_activate(Q)
	gut.p("numeric name shows as: %s" % ProfileSlots.summary(P)["name"])
	assert_eq(int(ProfileSlots.summary(P)["worlds"]), 2)
