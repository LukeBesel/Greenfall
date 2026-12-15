extends GutTest
## Audit (qa/codex-audit, a0707e10): how many bales one Haul Bug carries per trip. Speed past its
## calm top speed (6 m/s) turns into extra fork load (SphereRobotKinds.load_mult), and Mk tiers
## multiply speed, so the trip load grows with tier x speed upgrades x carry upgrades.
## Prints the table; the last assert documents the current ceiling (fails if it is capped later,
## which is the intended signal to update this audit).

func _limit(tier: int, speed_lv: int, carry_lv: int) -> int:
	return SphereRobotKinds.bale_limit("haulbug", tier, {"bot_haulbug_speed": speed_lv, "bot_haulbug_carry": carry_lv})


func test_haulbug_trip_load_table() -> void:
	var rows: PackedStringArray = []
	for tier: int in 4:
		for lv: Array in [[0, 0], [5, 2], [15, 5]]:
			rows.append("Mk %d speed L%d carry L%d -> %d bales/trip at %.1f m/s" % [tier + 1, lv[0], lv[1],
				_limit(tier, lv[0], lv[1]), SphereRobotKinds.speed("haulbug", tier, {"bot_haulbug_speed": lv[0]})])
	gut.p("\n".join(rows))
	assert_eq(_limit(0, 0, 0), 6, "Mk I, no upgrades: the documented 6 bales")
	assert_gt(_limit(3, 15, 5), 6 * 8, "Mk IV maxed carries more than 8x the base load per trip")
