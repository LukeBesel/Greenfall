extends GutTest
## F018: the 15% gate names its blockers one at a time. These pin the real rules the stress model
## (tools/fable/f018/gate_stress.py) books its "drive" and "cleanup" minutes against.

const HW := preload("res://systems/homeward.gd")


func _pcts(v: float) -> Array:
	var out: Array = []
	for k: int in HW.planets().size():
		out.append(v if k == 0 else 0.0)
	return out


func test_gate_numbers_the_model_assumes() -> void:
	assert_almost_eq(HW.leave_pct(0), 0.15, 0.0001, "Verdance opens Ochre at 15% clean")
	var d5: Dictionary = HW.drive_def(5)
	assert_eq(int(d5["cost"]["cubes"]), 1200000)
	assert_eq(int(d5["cost"]["parts"]), 300)
	assert_eq(int(d5["requires_planet_pct"][0]), 0)
	assert_almost_eq(float(d5["requires_planet_pct"][1]), 0.15, 0.0001)
	assert_eq(int(HW.planet_def(1).get("nav", 0)), 5, "Ochre needs the Mk V drive")


func test_percentage_alone_does_not_open_the_way() -> void:
	var why: String = HW.reach_blocker(1, 4, _pcts(0.15))
	assert_ne(why, "", "15% clean with a Mk IV drive is still blocked")
	assert_ne(why, HW.leave_text(0), "and the reason is the drive, not the clean share")


func test_drive_alone_does_not_open_the_way() -> void:
	var why: String = HW.reach_blocker(1, 5, _pcts(0.149))
	assert_eq(why, HW.leave_text(0), "a Mk V drive below 15% is blocked on the clean share")


func test_both_met_opens_ochre() -> void:
	assert_eq(HW.reach_blocker(1, 5, _pcts(0.15)), "")


func test_drive_reason_hides_the_clean_share_reason() -> void:
	# With neither met the player is told about the drive only. The clean share shows up as the
	# reason after the drive is bought, so the two waits are reported in sequence, never together.
	var neither: String = HW.reach_blocker(1, 4, _pcts(0.05))
	var drive_only: String = HW.reach_blocker(1, 4, _pcts(0.15))
	assert_eq(neither, drive_only)


func test_rule_is_pure() -> void:
	var before: Dictionary = GameState.to_dict()
	before.erase("saved_unix")
	HW.reach_blocker(1, 4, _pcts(0.05))
	HW.reach_blocker(1, 5, _pcts(0.2))
	var after: Dictionary = GameState.to_dict()
	after.erase("saved_unix")
	assert_eq(JSON.stringify(after), JSON.stringify(before))
