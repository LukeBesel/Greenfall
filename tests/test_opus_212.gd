extends GutTest
## O212: simultaneous keyboard (Enter) and controller (pad A) confirmation during a profile switch.
## Real ProfilePicker (ui/profile_picker.gd), real SaveManager profile folders (isolated dev_dir),
## real CradleMode.select_world / reset_all, real engine input (Input.parse_input_event). Events of
## one "frame" are parsed together and flushed once, as the OS hands them over in one batch.
## Ledgers: picker actions (counted by a thin subclass that calls super), `go` emits, the active
## profile, and an md5 per file of every profile folder.

const KEEP_DIR := "o212_profiles_test"
const Candidate := preload("res://systems/opus/o212/profile_picker_candidate.gd")

var _keep: Array
var _go: int = 0
var _three: bool = false


class Counting extends ProfilePicker:
	var calls: Dictionary = {}

	func _count(k: String) -> void:
		calls[k] = int(calls.get(k, 0)) + 1

	func _continue(n: int) -> void:
		_count("continue_%d" % n)
		super(n)

	func _continue_world(i: int) -> void:
		_count("continue_world")
		super(i)

	func _new(n: int, empty: bool) -> void:
		_count("new_%d" % n)
		super(n, empty)

	func _ask_name(n: int) -> void:
		_count("ask_name_%d" % n)
		super(n)

	func _delete(n: int) -> void:
		_count("delete_%d" % n)
		super(n)


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile.duplicate(true), CradleMode.persist,
		CradleMode.path_override, GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world, GameState.districts,
		GameState.currencies.duplicate(), Economy.planet.get("name", "Verdance"), GameState.reload_in_memory, Settings.last_input_pad]
	SaveManager.dev_dir = KEEP_DIR
	_wipe(SaveManager.root_dir())
	CradleMode.path_override = ""
	CradleMode.persist = true
	ProfileSlots.dev_summaries = {}
	_go = 0
	# Profiles 1 and 2 each have a played world (a slot save and a profile); profile 3 is empty.
	for n: int in [3, 2, 1]:
		SaveManager.set_profile(n)
		CradleMode.profile = CradleMode.default_profile()
		CradleMode.profile["name"] = "P%d" % n
		CradleMode.profile["starseeds"] = 10.0 * n
		GameState.flags = {"marker": "p%d" % n}
		GameState.stats = {}
		GameState.world = {}
		GameState.districts = {0: GameState.world}
		assert_true(CradleMode.save_profile())
		assert_true(SaveManager.write_dict(SaveManager.slot_path(0), GameState.to_dict()))
	CradleMode.reload_for_profile()  # profile 1 active, as the title loads it
	if not _three:
		SaveManager.delete_profile(3)  # profile 3 is empty unless a case asks for it


func after_each() -> void:
	_wipe(SaveManager.root_dir())
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	GameState.flags = _keep[6]
	GameState.stats = _keep[7]
	GameState.world = _keep[8]
	GameState.districts = _keep[9]
	GameState.currencies = _keep[10]
	Economy.planet["name"] = _keep[11]
	GameState.reload_in_memory = _keep[12]
	Settings.last_input_pad = _keep[13]
	SteamService.detach()


func _wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		_wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## Every file of every profile folder -> md5 (missing folder: empty).
func _disk() -> Dictionary:
	var out: Dictionary = {}
	for n: int in range(1, SaveManager.PROFILES + 1):
		var d: String = SaveManager.profile_dir(n)
		var files: Dictionary = {}
		if DirAccess.dir_exists_absolute(d):
			for f: String in DirAccess.get_files_at(d):
				files[f] = FileAccess.get_md5(d.path_join(f))
		out[n] = files
	return out


# --- input ---------------------------------------------------------------------------------------

func _ev(dev: String, down: bool) -> InputEvent:
	match dev:
		"E":
			var k := InputEventKey.new()
			k.keycode = KEY_ENTER
			k.physical_keycode = KEY_ENTER
			k.pressed = down
			return k
		"A", "B", "DOWN":
			var j := InputEventJoypadButton.new()
			j.button_index = {"A": JOY_BUTTON_A, "B": JOY_BUTTON_B, "DOWN": JOY_BUTTON_DPAD_DOWN}[dev]
			j.pressed = down
			return j
	return null


## A script like "E+ A+ | E- A-": events before a "|" arrive in the same frame.
func _play(script: String) -> void:
	for frame: String in script.split("|"):
		for tok: String in frame.strip_edges().split(" ", false):
			Input.parse_input_event(_ev(tok.left(tok.length() - 1), tok.ends_with("+")))
		Input.flush_buffered_events()
		await get_tree().process_frame
	for i: int in 3:
		await get_tree().process_frame


func _open_picker() -> Counting:
	var p := Counting.new()
	add_child_autofree(p)
	p.go.connect(func() -> void: _go += 1)
	await get_tree().process_frame
	p.open_picker()
	await get_tree().process_frame
	await get_tree().process_frame
	return p


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _focus_btn(p: ProfilePicker, row: int, col: int) -> Button:
	var b: Button = p._grid[row][col]
	b.grab_focus()
	await get_tree().process_frame
	return b


const ORDERS: Array[String] = [
	"E+",                     # control: keyboard alone
	"A+",                     # control: pad alone (A+ means a full tap below)
	"E+ A+ | E- A-",          # both down in one frame, both up in the next
	"E+ E- A+ A-",            # two complete taps in one frame (the second before any deferred focus)
	"A+ A- E+ E-",
	"E+ | A+ | E- | A-",      # overlapping, one event per frame
	"E+ E- | A+ A-",          # two taps one frame apart
]


func _full(order: String) -> String:
	if order == "E+":
		return "E+ | E-"
	if order == "A+":
		return "A+ | A-"
	return order


# --- cases ---------------------------------------------------------------------------------------

## Continue on another profile (the profile switch itself): every interleaving ends with profile 2
## active, its save intact, profile 1 untouched, and no more than the single-tap file changes.
func _profile_dict(n: int) -> Dictionary:
	return SaveManager.read_save(SaveManager.profile_dir(n).path_join(CradleMode.PROFILE_FILE))


## Keys whose values differ between two dictionaries (one level, plus locker.*).
static func _diff(a: Dictionary, b: Dictionary) -> Array:
	var out: Array = []
	for k: Variant in a.keys() + b.keys():
		if out.has(k) or k in ["saved_unix"]:
			continue
		if a.get(k) is Dictionary and b.get(k) is Dictionary and k == "locker":
			for kk: Variant in (a[k] as Dictionary).keys() + (b[k] as Dictionary).keys():
				if a[k].get(kk) != b[k].get(kk) and not out.has("locker.%s" % kk):
					out.append("locker.%s" % kk)
		elif a.get(k) != b.get(k):
			out.append(k)
	return out


func test_continue_other_profile_both_devices() -> void:
	var base_disk: Dictionary = {}
	var base_prof: Dictionary = {}
	for order: String in ORDERS:
		before_each()
		var d0 := _disk()
		var p := await _open_picker()
		var b := await _focus_btn(p, 1, 0)
		assert_eq(b.text, tr("Continue"))
		await _play(_full(order))
		var d1 := _disk()
		gut.p("[o212] continue P2 '%s': calls=%s go=%d active=%d" % [order, p.calls, _go, SaveManager.profile_slot])
		assert_eq(SaveManager.profile_slot, 2, "%s: profile 2 is active" % order)
		assert_eq(str(CradleMode.profile.get("name")), "P2", "%s: profile 2 is loaded" % order)
		assert_eq(d1[1], d0[1], "%s: profile 1's files are untouched" % order)
		assert_eq(d1[3], d0[3], "%s: profile 3 untouched" % order)
		assert_true(SaveManager.has_save(0), "%s: profile 2 keeps its world" % order)
		assert_true(SaveManager.load_game() and str(GameState.flags.get("marker")) == "p2", "%s: profile 2's world loads as itself" % order)
		assert_gte(_go, 1, "%s: the game starts" % order)
		var prof := _profile_dict(2)
		if order == "E+":
			base_disk = d1[2]
			base_prof = prof
		else:
			assert_eq((d1[2] as Dictionary).keys(), (base_disk as Dictionary).keys(), "%s: same files as one tap" % order)
			var diff: Array = _diff(base_prof, prof)
			gut.p("[o212]   profile 2 vs one tap: differs in %s (locker_revision %s -> %s)" % [diff,
				base_prof.get("locker", {}).get("locker_revision"), prof.get("locker", {}).get("locker_revision")])
			assert_true(diff.all(func(k: Variant) -> bool: return str(k) == "locker.locker_revision"), "%s: only the locker revision may differ from one tap" % order)
			assert_eq(int(p.calls.get("continue_world", 0)), _go, "%s: one go per world selection" % order)
		after_each()
		p.free()


## Delete (confirm Yes) on profile 2 with both devices: profile 2 is erased once, the others stay;
## the second confirm never reaches a new dialog's Yes.
func test_delete_confirm_both_devices() -> void:
	for order: String in ORDERS:
		before_each()
		var d0 := _disk()
		var p := await _open_picker()
		var row: Array = p._grid[1]
		var del_btn: Button = row[row.size() - 1]
		assert_eq(del_btn.text, tr("Delete"))
		del_btn.grab_focus()
		await get_tree().process_frame
		await _play(_full(order))  # opens the confirm (focus defaults to Cancel)
		var dialog_after_row: bool = p._dialog != null
		var deleted_early: bool = ProfileSlots.summary(2)["empty"]
		var yes: Button = null
		if p._dialog:
			for c: Node in p._dialog.find_children("*", "Button", true, false):
				if (c as Button).text == tr("Delete"):
					yes = c
		if yes == null:
			gut.p("[o212] delete P2 '%s': the second tap hit the dialog's default Cancel (dialog closed, nothing erased)" % order)
			assert_false(ProfileSlots.summary(2)["empty"], "%s: nothing erased" % order)
			assert_eq(int(p.calls.get("delete_2", 0)), 1, "%s: one row press" % order)
			after_each()
			p.free()
			continue
		yes.grab_focus()
		await get_tree().process_frame
		await _play(_full(order))
		var d1 := _disk()
		gut.p("[o212] delete P2 '%s': calls=%s dialog after row=%s deleted before Yes=%s" % [order, p.calls, dialog_after_row, deleted_early])
		assert_false(deleted_early, "%s: the row's press alone never deletes" % order)
		assert_true(ProfileSlots.summary(2)["empty"], "%s: profile 2 erased" % order)
		assert_eq(d1[1], d0[1], "%s: profile 1 untouched" % order)
		assert_eq(d1[3], d0[3], "%s: profile 3 untouched" % order)
		assert_eq(SaveManager.profile_slot, 1, "%s: the active profile is still 1" % order)
		assert_eq(_go, 0, "%s: no game starts" % order)
		after_each()
		p.free()


## Start over on profile 2 with both devices: only the confirm opens (Cancel focused); a second
## confirm on Cancel backs out. Nothing is erased until "Erase and start" and then Play.
func test_start_over_both_devices_never_erases_without_yes() -> void:
	for order: String in ORDERS:
		before_each()
		var d0 := _disk()
		var p := await _open_picker()
		var b := await _focus_btn(p, 1, 1)
		assert_eq(b.text, tr("Start over"))
		await _play(_full(order))
		# Both hands confirm again on whatever has the focus now (Cancel by default).
		var f: Control = _focus()
		var on: String = (f as Button).text if f is Button else str(f)
		await _play(_full(order))
		var d1 := _disk()
		gut.p("[o212] start over P2 '%s': calls=%s focus after first=%s dialog=%s" % [order, p.calls, on, p._dialog != null])
		assert_eq(d1, d0, "%s: no file changed" % order)
		assert_eq(int(p.calls.get("ask_name_2", 0)), 0, "%s: the name prompt never opened" % order)
		assert_eq(_go, 0, "%s: no game starts" % order)
		after_each()
		p.free()


## The name prompt's Play, fired by both devices: one new game, one go.
func test_new_game_play_both_devices() -> void:
	for order: String in ORDERS:
		before_each()
		var p := await _open_picker()
		var b := await _focus_btn(p, 2, 0)
		assert_eq(b.text, tr("Play"))
		await _play(_full(order))
		var play: Button = null
		if p._dialog:
			for c: Node in p._dialog.find_children("*", "Button", true, false):
				if (c as Button).text == tr("Play"):
					play = c
		assert_not_null(play, "%s: name prompt up" % order)
		if play == null:
			after_each()
			p.free()
			continue
		var d0 := _disk()
		play.grab_focus()
		await get_tree().process_frame
		await _play(_full(order))
		var d1 := _disk()
		gut.p("[o212] new game P3 '%s': calls=%s go=%d active=%d" % [order, p.calls, _go, SaveManager.profile_slot])
		assert_lte(int(p.calls.get("ask_name_3", 0)), 2, "%s: at most one prompt per tap" % order)
		assert_eq(p.find_children("PilotName", "LineEdit", true, false).filter(func(c: Node) -> bool: return not c.is_queued_for_deletion()).size(), 0 if _go == 1 else 1, "%s: no stray prompt left" % order)
		assert_eq(_go, 1, "%s: exactly one go" % order)
		assert_eq(SaveManager.profile_slot, 3)
		assert_eq(d1[1], d0[1], "%s: profile 1 untouched" % order)
		assert_eq(d1[2], d0[2], "%s: profile 2 untouched" % order)
		after_each()
		p.free()


## A second confirm after `go` (the title's 0.45 s fade): the picker still takes the pad. Enter
## continues profile 2, then within the fade the pad steps down to the empty profile 3 and presses
## A: its name prompt opens over the departing title (recorded on base).
func test_second_confirm_during_go_fade() -> void:
	var p := await _open_picker()
	await _focus_btn(p, 1, 0)
	await _play("E+ | E-")
	var after_first: int = SaveManager.profile_slot
	var go_first: int = _go
	# Within the fade (a few frames): pad down to profile 3's row and A.
	await _play("DOWN+ | DOWN- | A+ | A-")
	var f: Control = _focus()
	gut.p("[o212] after go: active=%d go=%d calls=%s focus=%s dialog=%s" % [SaveManager.profile_slot, _go, p.calls, (f as Button).text if f is Button else str(f), p._dialog != null])
	assert_eq(after_first, 2)
	assert_eq(go_first, 1)
	# The picker accepts input after go: profile 3's name prompt opens over the departing fade.
	assert_true(p.visible, "base: the picker stays up and live after go")
	p.free()


func _open_any(cand: bool) -> ProfilePicker:
	var p: ProfilePicker = Candidate.new() if cand else ProfilePicker.new()
	add_child_autofree(p)
	p.go.connect(func() -> void: _go += 1)
	await get_tree().process_frame
	p.open_picker()
	await get_tree().process_frame
	await get_tree().process_frame
	return p


## Base vs candidate: (a) two complete taps in one frame on Continue, (b) Continue P2 by Enter, then
## within the fade pad down + A on a played profile 3. Which profile is active at the end, and how
## many world selections (go) ran.
func test_candidate_locks_after_go() -> void:
	var res: Dictionary = {}
	for cand: bool in [false, true]:
		for case_: String in ["double", "switch"]:
			_three = true
			before_each()
			var d0 := _disk()
			var p := await _open_any(cand)
			(p._grid[1][0] as Button).grab_focus()
			await get_tree().process_frame
			if case_ == "double":
				await _play("E+ E- A+ A-")
			else:
				await _play("E+ | E-")
				await _play("DOWN+ | DOWN- | A+ | A-")
			var d1 := _disk()
			var key := "%s %s" % ["candidate" if cand else "base", case_]
			res[key] = [_go, SaveManager.profile_slot]
			gut.p("[o212] %s: go=%d active=%d profile3 files changed=%s" % [key, _go, SaveManager.profile_slot, d1[3] != d0[3]])
			assert_eq(d1[1], d0[1], "%s: profile 1 untouched" % key)
			if cand:
				assert_eq(_go, 1, "%s: one world selection" % key)
				assert_eq(SaveManager.profile_slot, 2, "%s: the chosen profile stays chosen" % key)
				assert_eq(d1[3], d0[3], "%s: profile 3 untouched" % key)
			after_each()
			_three = false
			p.free()
	gut.p("[o212] [go, active] per case: %s" % res)
	assert_eq(res["base double"], [2, 2], "base: the second hand runs Continue again (reproduction)")
	assert_eq(res["base switch"], [2, 3], "base: the pad switches to profile 3 under the fade (reproduction)")


## The candidate still works for one hand and reopens cleanly.
func test_candidate_single_tap_and_reopen() -> void:
	for dev: String in ["E", "A"]:
		before_each()
		var p := await _open_any(true)
		(p._grid[1][0] as Button).grab_focus()
		await get_tree().process_frame
		await _play("%s+ | %s-" % [dev, dev])
		assert_eq(_go, 1, "%s: one tap continues" % dev)
		assert_eq(SaveManager.profile_slot, 2)
		p.close_picker()
		p.open_picker()
		await get_tree().process_frame
		await get_tree().process_frame
		var f: Control = _focus()
		assert_true(f != null and p.is_ancestor_of(f), "%s: reopened picker takes the focus again" % dev)
		after_each()
		p.free()
