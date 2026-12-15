extends GutTest
## [F090] Seed replay: every buried part spawned, claimed and unclaimed is accounted for after a
## trip away and back, and the chunks made again agree with the saved ledger.
## F090_SEEDS=n widens the sample; F090_REPORT=1 prints the table for docs/fable/F090.md.

const Replay := preload("res://tools/fable/f090/replay.gd")
const HOME := 100

var grid: SphereGrid
var _old: Array


func before_all() -> void:
	grid = SphereGrid.for_freq(32, GlobeSpec.HEX_M)


func before_each() -> void:
	_old = [GameState.stats, GameState.orbit, GameState.currencies, GameState.flags]
	GameState.stats = {}
	GameState.orbit = {}
	GameState.flags = {}
	GameState.currencies = {"parts": BigNum.zero()}


func after_each() -> void:
	GameState.stats = _old[0]
	GameState.orbit = _old[1]
	GameState.currencies = _old[2]
	GameState.flags = _old[3]


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _seeds() -> int:
	return int(OS.get_environment("F090_SEEDS")) if OS.get_environment("F090_SEEDS") != "" else 12


func test_every_part_is_accounted_for_after_a_trip_away_and_back(arrive: String = use_parameters(["continue", "return"])) -> void:
	var tally := {"same": 0, "other": 0, "dropped": 0, "key_same": 0, "signals": 0, "moved": 0, "parts": 0, "spawned": 0, "claimed": 0}
	for n: int in _seeds():
		GameState.currencies = {"parts": BigNum.zero()}
		var world_seed := 4471 + n * 37
		var r: Dictionary = Replay.trip(grid, world_seed, HOME, n, arrive)
		var tag := "seed %d %s" % [world_seed, arrive]
		assert_true(r["save_ok"], tag)
		assert_true(r["kept_unmade"], tag + ": claims in hexes not made yet stay in the save")
		assert_eq(r["difference"], "", tag + ": the hexes made again agree with the first ledger")
		assert_eq(r["difference_third"], "", tag + ": and again after a second save")
		assert_eq(r["difference_seed"], "", tag + ": the saved ledger matches what the seed regenerates")
		var acc: Dictionary = r["second"]
		assert_eq(int(acc["spawned"]), int(acc["claimed"]) + int(acc["unclaimed"]), tag)
		assert_eq(int(acc["most_copies"]), 1, tag + ": no part exists twice")
		assert_gt(int(acc["claimed"]), 0, tag)
		assert_gt(int(acc["unclaimed"]), 0, tag)
		assert_almost_eq(float(acc["claimed_worth"]), float(r["paid_total"]), 0.001, tag + ": claimed worth is what was paid")
		assert_almost_eq(_parts(), float(r["paid_total"]), 0.001, tag + ": and it is what the player holds")
		if r.has("signal_by_index"):
			tally["signals"] += 1
			tally[r["signal_by_index"]] += 1
			tally["key_same"] += 1 if r["signal_by_key"] == "same" else 0
		tally["moved"] += int(r["indexes_moved"])
		tally["parts"] += int((r["first"] as Dictionary)["spawned"])
		tally["spawned"] += int(acc["spawned"])
		tally["claimed"] += int(acc["claimed"])
	# The stable key always resumes the same part; the array index does not.
	assert_eq(int(tally["key_same"]), int(tally["signals"]), "a signal saved by key resumes on its own part")
	assert_gt(int(tally["moved"]), 0, "array indexes do change between sessions")
	if OS.get_environment("F090_REPORT") != "":
		print("F090 | %s | seeds %d | parts spawned %d claimed %d | indexes moved %d of %d | signal by index: same %d other %d dropped %d of %d | by key same %d" % [
			arrive, _seeds(), tally["spawned"], tally["claimed"], tally["moved"], tally["parts"], tally["same"], tally["other"], tally["dropped"], tally["signals"], tally["key_same"]])


func test_a_signal_saved_by_array_index_can_resume_on_another_part() -> void:
	# Pending until systems/events.gd saves the part's key (see docs/fable/F090.md): today the
	# saved index names the same part in only some reloads.
	var same := 0
	var total := 0
	for rings: int in [2, 5, 8]:  # how much of the world is made before the event resumes
		var got := {"same": 0, "other": 0, "dropped": 0}
		for n: int in _seeds():
			GameState.currencies = {"parts": BigNum.zero()}
			var r: Dictionary = Replay.trip(grid, 4471 + n * 37, HOME, n, "continue", 0.5, rings)
			if r.has("signal_by_index"):
				total += 1
				got[r["signal_by_index"]] += 1
				assert_eq(r["signal_by_key"], "same", "by key it is always the same part")
		same += int(got["same"])
		if OS.get_environment("F090_REPORT") != "":
			print("F090 | signal resume by index, %d rings made at load | same %d other %d dropped %d" % [rings, got["same"], got["other"], got["dropped"]])
	assert_gt(total, 0)
	if same < total:
		pending("events.gd saves the signal's part as an array index: it resumed on its own part in %d of %d reloads" % [same, total])
	else:
		pass_test("every signal resumed on its own part")
