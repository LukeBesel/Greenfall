extends GutTest
## C316-C320 (Claude 2, release evidence audit) · C317: replay of O135's drive-receipt fix.
##
## O135 (opus/O135-6762a034 @739d6d9a): a drive paid on a world whose newest slot file is then
## damaged loads slot.bak (before the payment) while the profile keeps the drive: drive + price.
## Its proposed diff re-charges the price on load when the world lacks the payment token.
## This file re-runs the repro independently and adds counterexamples aimed at the FIX itself
## (a re-charge on load is risky: it must never charge a world that already paid, never charge
## twice, never drive a balance negative).
##
## Harness: the isolated SaveManager.dev_dir folder of tests/test_campaign_parts.gd, copied from
## tests/test_opus_135.gd (_files_up/_files_down) with credit. Real production calls only:
## Homeward.buy_drive -> _pay_drive -> SaveManager.save_game, SaveManager.load_game (+ .bak
## fallback), CradleMode.reload_for_profile, GameState.new_game. Forced state (fixture), not play.
##
## Expected outcome on 6762a034: test_fallback_* FAIL (the defect), all others PASS.
## With O135's diff applied: all PASS. tools/claude2/c316/c317.sh runs both.

const STATE := ["currencies", "upgrades", "stats", "flags", "world", "parts", "districts", "current_hub",
	"planet_state", "orbit", "flat_world", "created_unix", "saved_unix", "reload_in_memory", "_income_log", "_crew_sales", "_clock"]

var _prev: Array


func before_each() -> void:
	SaveManager.finish_write()
	var st := {}
	for key: String in STATE:
		st[key] = GameState.get(key)
	_prev = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile,
		CradleMode.persist, CradleMode.path_override, Loader.active, Homeward.hud_override, st]
	SaveManager.dev_dir = "test_c2_316_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	CradleMode.path_override = ""
	CradleMode.persist = true
	Loader.active = false
	GameState._income_log = []
	GameState._crew_sales = []
	SaveManager.set_profile(1)
	CradleMode.reload_for_profile()
	GameState.new_game()
	PlanetCfg.current = "verdance"
	Homeward.hud_override = Homeward.leave_pct(0)


func after_each() -> void:
	SaveManager.finish_write()
	var root := SaveManager.root_dir()
	var dir := SaveManager.profile_dir(1)
	if DirAccess.dir_exists_absolute(dir):
		for f: String in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root.path_join(SaveManager.PROFILES_CFG))
	DirAccess.remove_absolute(root)
	SaveManager.dev_dir = _prev[0]
	SaveManager.profile_slot = _prev[1]
	SaveManager.slot = _prev[2]
	CradleMode.profile = _prev[3]
	CradleMode.persist = _prev[4]
	CradleMode.path_override = _prev[5]
	Loader.active = _prev[6]
	Homeward.hud_override = _prev[7]
	for key: String in STATE:
		GameState.set(key, _prev[8][key])
	Research.reload()


func _cubes() -> float:
	return GameState.get_currency("cubes").to_float()


func _parts() -> float:
	return GameState.get_currency("parts").to_float()


func _fund(extra_cubes: float, extra_parts: float) -> Dictionary:
	var cost: Dictionary = Homeward.next_drive()["cost"]
	GameState.add_currency("cubes", BigNum.from_float(float(cost.cubes) + extra_cubes))
	GameState.add_currency("parts", BigNum.from_float(float(cost.parts) + extra_parts))
	return cost


func _damage_newest() -> void:
	SaveManager.finish_write()
	var f := FileAccess.open(SaveManager.slot_path(), FileAccess.WRITE)
	f.store_string("not a save")
	f = null


func _continue() -> void:
	SaveManager.finish_write()
	CradleMode.reload_for_profile()
	GameState.new_game()
	assert_true(SaveManager.load_game(), "Continue loads a world")


func _line(tag: String) -> String:
	return "[c317] %s drive %d cubes %.0f parts %.0f token %s" % [tag, Homeward.drive(), _cubes(), _parts(), GameState.flags.has("drive_payment")]


# --- The defect (fails on 6762a034, passes with O135's diff) -----------------------------------

## O135 minimal repro, re-implemented: autosave, buy Mk V, newest slot damaged, Continue.
func test_fallback_after_payment_does_not_refund_the_drive() -> void:
	_fund(100.0, 7.0)
	assert_true(SaveManager.save_game(false), "ordinary autosave before the purchase")
	assert_true(Homeward.buy_drive())
	var paid := [_cubes(), _parts()]
	_damage_newest()
	_continue()
	gut.p(_line("fallback once (paid at %.0f/%.0f)" % paid))
	assert_eq(Homeward.drive(), 5, "the profile keeps the drive")
	assert_true(_cubes() <= paid[0] + 0.5 and _parts() <= paid[1] + 0.5, "the price is not handed back")


## Continue twice after the fallback with no save between: still exactly one charge, never two.
func test_fallback_then_second_continue_charges_once() -> void:
	_fund(100.0, 7.0)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.buy_drive())
	var paid := [_cubes(), _parts()]
	_damage_newest()
	_continue()
	var first := [_cubes(), _parts()]
	_continue()
	gut.p(_line("fallback, then Continue again (first %.0f/%.0f)" % first))
	assert_eq([_cubes(), _parts()], first, "a second Continue gives the same wallet")
	assert_true(_cubes() <= paid[0] + 0.5 and _parts() <= paid[1] + 0.5, "the price is not handed back")


# --- Counterexamples against the fix (must pass on base AND with the diff) ---------------------

## Control: buy, Continue with intact files. No re-charge.
func test_intact_continue_after_payment_charges_nothing_more() -> void:
	_fund(100.0, 7.0)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.buy_drive())
	var paid := [_cubes(), _parts()]
	_continue()
	gut.p(_line("intact Continue (paid at %.0f/%.0f)" % paid))
	assert_eq(Homeward.drive(), 5)
	assert_almost_eq(_cubes(), paid[0], 0.5, "no second charge in cubes")
	assert_almost_eq(_parts(), paid[1], 0.5, "no second charge in Parts")


## An autosave after the payment rotates the paid state into .bak; damage the newest file then.
## The backup already paid: nothing may be charged again.
func test_backup_written_after_payment_is_not_charged_again() -> void:
	_fund(100.0, 7.0)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.buy_drive())
	GameState.add_currency("cubes", BigNum.from_float(40.0))
	assert_true(SaveManager.save_game(false), "autosave after the purchase (paid state goes to .bak next)")
	GameState.add_currency("cubes", BigNum.from_float(60.0))
	assert_true(SaveManager.save_game(false), "second autosave: .bak = post-payment +40")
	var paid := [_cubes(), _parts()]
	_damage_newest()
	_continue()
	gut.p(_line("post-payment .bak (newest %.0f/%.0f)" % paid))
	assert_eq(Homeward.drive(), 5)
	assert_true(GameState.flags.has("drive_payment"), "the loaded backup holds the payment token")
	assert_almost_eq(_cubes(), paid[0] - 60.0, 0.5, "backup wallet exactly, no re-charge")
	assert_almost_eq(_parts(), paid[1], 0.5)


## After a fallback, play on and autosave twice, then Continue intact: no further charge.
func test_settled_world_saved_and_reloaded_is_stable() -> void:
	_fund(100.0, 7.0)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.buy_drive())
	_damage_newest()
	_continue()
	var settled := [_cubes(), _parts()]
	assert_true(SaveManager.save_game(false))
	assert_true(SaveManager.save_game(false))
	_continue()
	gut.p(_line("settled, saved twice, Continue (settled %.0f/%.0f)" % settled))
	assert_almost_eq(_cubes(), settled[0], 0.5, "a saved world is never charged again")
	assert_almost_eq(_parts(), settled[1], 0.5)


## The backup predates most of the funds (earned after the last autosave). The re-charge is
## clamped: balances never go negative.
func test_poor_backup_never_goes_negative() -> void:
	GameState.add_currency("cubes", BigNum.from_float(50.0))
	GameState.add_currency("parts", BigNum.from_float(2.0))
	assert_true(SaveManager.save_game(false), "autosave holding 50 cubes / 2 Parts")
	_fund(0.0, 0.0)
	assert_true(Homeward.buy_drive())
	_damage_newest()
	_continue()
	gut.p(_line("poor backup (50/2 at the autosave)"))
	assert_eq(Homeward.drive(), 5)
	assert_true(_cubes() >= 0.0 and _parts() >= 0.0, "no negative balance")
	assert_true(_cubes() <= 50.5 and _parts() <= 2.5, "never more than the backup held")


## Two purchases back to back (Mk V then Mk VI), newest damaged: .bak holds the Mk V payment,
## the receipt names Mk VI. Exactly the Mk VI price is owed, Mk V is not charged twice.
func test_two_drives_back_to_back_charges_only_the_last() -> void:
	_fund(100.0, 7.0)
	assert_true(SaveManager.save_game(false))
	assert_true(Homeward.buy_drive())
	var after_v := [_cubes(), _parts()]
	var cost6: Dictionary = _fund(0.0, 0.0)
	assert_true(SaveManager.save_game(false), "autosave between the two purchases: .bak holds Mk V paid, Mk VI funded")
	# Mk VI is gated on Ochre progress (requires_planet_pct [2, 0.15]); the fixture is on Verdance, so
	# run buy_drive's own tail past the gate (forced state): same _pay_drive -> save_game path.
	assert_true(Homeward._pay_drive(6, cost6), "Mk VI paid")
	Homeward.state()["drive"] = 6
	Homeward.mirror_stats()
	Homeward.save()
	var paid := [_cubes(), _parts()]
	_damage_newest()
	_continue()
	gut.p(_line("two drives (after V %.0f/%.0f, after VI %.0f/%.0f, VI cost %s)" % [after_v[0], after_v[1], paid[0], paid[1], cost6]))
	assert_eq(Homeward.drive(), 6)
	assert_true(_cubes() <= paid[0] + 0.5 and _parts() <= paid[1] + 0.5, "the Mk VI price is not handed back")
	assert_true(_cubes() >= paid[0] - 0.5 and _parts() >= paid[1] - 0.5, "Mk V is not charged a second time")
