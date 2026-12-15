extends GutTest
## F155 | Storage fails while the checkpoint after a reward is written, then the save is retried.
## Whatever Continue loads afterwards must be the checkpoint before the reward or the one after
## it, whole: never the mark without the pay, the pay without the mark, or Parts counted twice.
## Report: F155_REPORT=1. Real files in an isolated save folder.

const Fault := preload("res://tools/fable/f155/reward_fault.gd")
const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]
const CASES := ["one world", "second planet, Parts shared through the profile"]
## What happens right after the fault.
const AFTER := ["power lost, nothing more", "storage back, save again at once", "storage still failing, save again, then power lost"]

var _state: Dictionary
var _previous: Array
var _root: String


func before_each() -> void:
	SaveManager.finish_write()
	for key: String in STATE:
		_state[key] = GameState.get(key)
	_previous = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Economy.planet["name"], Loader.active, Homeward.hud_override]
	SaveManager.dev_dir = "test_fable_155_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	Homeward.hud_override = -1.0
	_root = SaveManager.root_dir()


func after_each() -> void:
	SaveManager.finish_write()
	Fault.wipe(_root)
	DirAccess.remove_absolute(_root)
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


## The checkpoint before the reward, saved twice so a backup exists. Returns the files.
func _build(case: int) -> Dictionary:
	Fault.wipe(_root)
	CradleMode.profile = {}
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	assert_true(ProfilePicker.start_new_game("Pilot"))
	GameState.add_currency("parts", BigNum.from_float(41.0))
	GameState.add_currency("cubes", BigNum.from_float(300.0))
	assert_true(SaveManager.save_game(false))
	if case == 1:
		assert_true(Homeward.travel_to_planet(1, null))
		GameState.add_currency("cubes", BigNum.from_float(120.0))
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	SaveManager.finish_write()
	return Fault.snapshot(_root)


func _expected_errors() -> void:
	var other := 0
	for e: Variant in get_errors():
		if e.contains_text("Parse JSON failed") or e.contains_text("could not be read") or e.contains_text("Could not open save for writing") \
				or e.contains_text("Failed to open") or e.contains_text("did not reach the disk"):
			e.handled = true
		else:
			other += 1
			gut.p("unexpected: " + e.to_s())
	assert_eq(other, 0, "errors other than the injected storage faults")


func _which(now: Dictionary, before: Dictionary, after: Dictionary) -> String:
	if now == before:
		return "before"
	if now == after:
		return "after"
	return "MIXED %s" % [now]


func test_every_fault_and_retry_leaves_a_whole_checkpoint() -> void:
	var mixed: Array[String] = []
	var table := {}
	var runs := 0
	for case: int in CASES.size():
		var base := _build(case)
		Fault.relaunch()
		assert_true(Fault.continue_game())
		var before := Fault.state()
		Fault.reward()
		var after := Fault.state()
		assert_ne(before, after)
		assert_almost_eq(float(after["cubes"]) - float(before["cubes"]), 1800.0, 0.01)
		assert_almost_eq(float(after["parts"]) - float(before["parts"]), 25.0, 0.01)
		for k: int in Fault.FAULTS.size():
			for then: int in AFTER.size():
				if then > 0 and not (k in Fault.STILL_RUNNING):
					continue  # the game is not running to try again
				Fault.restore(_root, base)
				Fault.relaunch()
				Fault.continue_game()
				Fault.reward()
				var answered := Fault.faulty_checkpoint(k)
				var retried := "-"
				if then == 1:
					Fault.clear_blocks()
					retried = str(SaveManager.save_game(false))
				elif then == 2:
					retried = str(SaveManager.save_game(false))
				Fault.clear_blocks()
				# Power back: what does Continue hold?
				Fault.relaunch()
				var loaded := Fault.continue_game()
				var first := _which(Fault.state(), before, after) if loaded else "NOTHING LOADS"
				# The next checkpoint and a second relaunch must hold the same.
				var saved_again := SaveManager.save_game(false)
				Fault.relaunch()
				Fault.continue_game()
				var second := _which(Fault.state(), before, after)
				# On the shared-Parts case the first planet must see the same Parts.
				var shared := "-"
				if case == 1:
					var here := float(GameState.get_currency("parts").to_float())
					CradleMode.select_world(0)
					SaveManager.load_game()
					shared = "same" if absf(GameState.get_currency("parts").to_float() - here) < 0.01 else "DIFFERENT %.2f vs %.2f" % [GameState.get_currency("parts").to_float(), here]
				runs += 1
				var row := "%s | %s | %s | save answered %s, retry %s | Continue holds %s | after next save %s (%s) | other planet's Parts %s" % [
					CASES[case], Fault.FAULTS[k], AFTER[then], answered, retried, first, second, saved_again, shared]
				table[row] = true
				if first.begins_with("MIXED") or first == "NOTHING LOADS" or second != first or shared.begins_with("DIFFERENT"):
					mixed.append(row)
				# A refused write that the game was told about must not have reached the disk.
				if k == 0 and then != 1 and first != "before":
					mixed.append("refused write but the reward is on disk: " + row)
				if then == 1 and first != "after":
					mixed.append("a retry that succeeded did not keep the reward: " + row)
	if OS.get_environment("F155_REPORT") != "":
		for row: String in table:
			print("F155 | ", row)
		print("F155 | %d runs | inconsistent: %d" % [runs, mixed.size()])
	for row: String in mixed:
		gut.p(row)
	assert_eq(mixed.size(), 0, "inconsistent checkpoints over %d runs" % runs)
	assert_gt(runs, 20)
	_expected_errors()
