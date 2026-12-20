extends GutTest
## O235 (Opus 5.5, base 6762a034): simultaneous final collectible and area rewards across a story
## interruption. Reconcile every payment against an independent ledger.
##
## On this base:
##  - Area rewards = Bloom milestones (systems/bloom.gd, data/bloom.json): Bloom.check pays every
##    newly met milestone in one call; the finale milestone ("verdance_bloom") is held while
##    Homeward.finale_closed() (the story interruption: the Cradle answer must come first) and is
##    paid by Bloom.check later or by Bloom.end_bloom where the game ends.
##  - Final collectible = the fourth Night Ferry relic (systems/field_relics.gd FieldRelics.reward,
##    Codex "relics:*"; "fare" pays 30 Parts) and the last Collection trinket of a source.
## Real calls: Bloom.check/_pay/end_bloom/is_done, FieldRelics.reward, Codex.unlock/is_unlocked,
## Collection.grant/unfound, GameState.to_dict/from_dict (+ SaveManager.migrate), JSON round trip.
## Fixture: bare GameState, measurements passed to Bloom.check directly (not measured from a
## globe), the interruption = the held_finale argument + a save/Continue in between (not a played
## cinematic). No human play.

const FieldRelics := preload("res://systems/field_relics.gd")

var _keep: Dictionary = {}


func before_each() -> void:
	_keep = {"cur": GameState.currencies.duplicate(true), "stats": GameState.stats.duplicate(true),
		"flags": GameState.flags.duplicate(true), "world": GameState.world.duplicate(true),
		"log": GameState._income_log.duplicate()}
	GameState.currencies = {"cubes": BigNum.from_float(1000.0), "parts": BigNum.from_float(10.0)}
	GameState.stats = {}
	GameState.flags = {}
	GameState._income_log.clear()


func after_each() -> void:
	GameState.currencies = _keep.cur
	GameState.stats = _keep.stats
	GameState.flags = _keep.flags
	GameState.world = _keep.world
	GameState._income_log.assign(_keep.log)


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _reward_of(id: String) -> float:
	for ms: Dictionary in Bloom.milestones():
		if str(ms.id) == id:
			return float(ms.get("reward", {}).get("cubes", 0.0))
	return 0.0


func _all_met() -> Dictionary:
	return {"thriving_hexes": 500, "thriving_districts": 12, "planet_pct": 6.0, "cradle_returned": 1}


func _continue() -> void:
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(SaveManager.migrate(d))


func _finale_id() -> String:
	for ms: Dictionary in Bloom.milestones():
		if bool(ms.get("finale", false)):
			return str(ms.id)
	return ""


## Every area milestone met in one beat while the finale is held, the last relic found in the
## same frame, a Continue during the interruption, then the finale released. One payment each.
func test_area_and_final_collectible_in_one_beat_across_the_interruption() -> void:
	var c0 := _cubes()
	var p0 := _parts()
	var finale := _finale_id()
	assert_ne(finale, "", "data: a finale milestone exists")
	gut.p("[O235] Homeward.ends_here()=%s finale_closed()=%s" % [Homeward.ends_here(), Homeward.finale_closed()])
	# Same frame: the area beat (finale held by the story) and the last relics.
	var got: Array[String] = Bloom.check(_all_met(), true)
	var relics: Array[String] = []
	for e: Dictionary in FieldRelics.catalog():
		if FieldRelics.reward(str(e.id)):
			relics.append(str(e.id))
	var ledger_cubes := 0.0
	for id: String in got:
		ledger_cubes += _reward_of(id)
	gut.p("[O235] beat 1 (finale held): paid %s = %.0f cubes; relics %s" % [got, ledger_cubes, relics])
	assert_false(finale in got, "the held finale milestone waits for the story")
	assert_eq(got.size(), Bloom.milestones().size() - 1, "every other met milestone pays now")
	assert_eq(relics.size(), 4)
	assert_almost_eq(_cubes() - c0, ledger_cubes, 0.001)
	assert_almost_eq(_parts() - p0, 30.0, 0.001, "the fare box pays once")
	# The story interruption: save and Continue while the finale is still held.
	_continue()
	assert_eq(Bloom.check(_all_met(), true), [] as Array[String], "nothing pays twice after Continue")
	for e: Dictionary in FieldRelics.catalog():
		assert_false(FieldRelics.reward(str(e.id)), "relic %s never pays twice" % e.id)
	assert_almost_eq(_cubes() - c0, ledger_cubes, 0.001)
	# The story releases the finale: it pays once, by whichever path comes first.
	var late: Array[String] = Bloom.check(_all_met(), false)
	if Homeward.ends_here():
		assert_eq(late, [] as Array[String], "where the game ends, end_bloom pays it")
		Bloom.end_bloom()
	else:
		assert_eq(late, [finale] as Array[String])
	ledger_cubes += _reward_of(finale)
	Bloom.end_bloom()  # the finale film ends after the check already paid: must not pay again
	_continue()
	assert_eq(Bloom.check(_all_met(), false), [] as Array[String])
	Bloom.end_bloom()
	assert_almost_eq(_cubes() - c0, ledger_cubes, 0.001, "cubes == sum of milestone rewards")
	assert_almost_eq(_parts() - p0, 30.0, 0.001)
	assert_true(Bloom.is_done(finale))
	assert_eq(Bloom.done_list().size(), Bloom.milestones().size())
	gut.p("[O235] reconciled: cubes +%.0f (ledger %.0f), parts +%.0f (ledger 30)" % [_cubes() - c0, ledger_cubes, _parts() - p0])


## The other order: the finale film ends first (end_bloom), the held check comes after.
func test_end_bloom_first_then_the_beat() -> void:
	var c0 := _cubes()
	var finale := _finale_id()
	Bloom.end_bloom()
	var got: Array[String] = Bloom.check(_all_met(), true)
	_continue()
	got.append_array(Bloom.check(_all_met(), false))
	var ledger := _reward_of(finale)
	for id: String in got:
		ledger += _reward_of(id)
	assert_false(finale in got, "already paid by end_bloom")
	assert_almost_eq(_cubes() - c0, ledger, 0.001)
	assert_eq(Bloom.done_list().size(), Bloom.milestones().size())


## An autosave gathered before the beat, the beat pays, the game stops before the next save:
## milestones, relics and both wallets roll back together and pay once on the replay.
func test_gather_before_the_beat_then_crash() -> void:
	var c0 := _cubes()
	var p0 := _parts()
	var snap: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	Bloom.check(_all_met(), true)
	for e: Dictionary in FieldRelics.catalog():
		FieldRelics.reward(str(e.id))
	GameState.from_dict(SaveManager.migrate(snap))
	assert_almost_eq(_cubes(), c0, 0.001)
	assert_almost_eq(_parts(), p0, 0.001)
	assert_eq(Bloom.done_list().size(), 0)
	assert_false(Codex.is_unlocked("relics:fare"))
	var got: Array[String] = Bloom.check(_all_met(), true)
	var paid := 0
	for e: Dictionary in FieldRelics.catalog():
		paid += 1 if FieldRelics.reward(str(e.id)) else 0
	var ledger := 0.0
	for id: String in got:
		ledger += _reward_of(id)
	assert_eq(paid, 4)
	assert_almost_eq(_cubes() - c0, ledger, 0.001)
	assert_almost_eq(_parts() - p0, 30.0, 0.001)


## The last trinket of a Collection source, claimed by two finders in one frame: one grant.
func test_last_trinket_of_a_source_granted_once() -> void:
	var src := ""
	for t: Dictionary in Collection.defs():
		if str(t.get("source", "")) != "":
			src = str(t.source)
			break
	assert_ne(src, "")
	var left := Collection.unfound(src)
	assert_gt(left.size(), 0)
	for i: int in left.size() - 1:
		assert_true(Collection.grant(left[i], true))
	var last := left[-1]
	var first := Collection.grant(last, true)
	var second := Collection.grant(last, true)
	assert_true(first)
	assert_false(second, "the second finder in the same frame gets nothing")
	assert_eq(Collection.unfound(src), [] as Array[String])
	assert_eq(int(GameState.stats.get("trinkets_found", 0)), left.size())
	assert_eq(Collection.roll(src, 0.5), "", "a complete source rolls nothing (callers pay their fallback)")
	_continue()
	assert_false(Collection.grant(last, true))


## Area rewards are booked as income (Bloom._pay -> add_currency): measured, see O234.
func test_bloom_reward_feeds_the_next_quote() -> void:
	GameState.stats["cubes_earned_total"] = BigNum.from_float(50000.0).serialize()
	GameState.stats["cubes_produced_total"] = BigNum.from_float(50000.0).serialize()
	var q0 := WorldEvents.progress_cubes(90.0)
	Bloom.check({"thriving_hexes": 25}, true)
	var q1 := WorldEvents.progress_cubes(90.0)
	gut.p("[O235] first_meadow (%.0f cubes) moves the 90 s request quote %.0f -> %.0f" % [_reward_of("first_meadow"), q0, q1])
	assert_gt(q1, q0, "RECORDED: same class as O234's goal rewards")
