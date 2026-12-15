extends GutTest
## [audit] A Haul Bug's trip load: speed past the 6 m/s road cap turns into load only up to
## SphereRobotKinds.LOAD_CAP (2x the fork). Uncapped, a maxed Mk IV carried 73 bales a trip.

const SPEED := "bot_haulbug_speed"
const CARRY := "bot_haulbug_carry"


func _limit(tier: int, speed_lv: int, carry_lv: int) -> int:
	return SphereRobotKinds.bale_limit("haulbug", tier, {SPEED: speed_lv, CARRY: carry_lv})


func test_base_haul_bug_is_unchanged() -> void:
	assert_eq(_limit(0, 0, 0), 6, "Mk I, no upgrades: 6 bales")
	assert_almost_eq(SphereRobotKinds.load_mult("haulbug", 0, {SPEED: 0}), 1.0, 0.001)


func test_load_never_passes_twice_the_fork() -> void:
	for tier: int in Economy.robot_tiers.size():
		for sp: int in [0, 5, 10, 15]:
			for cl: int in [0, 2, 5]:
				var fork: float = Economy.robot_stat("haulbug", "carry", tier, 0.0, {SPEED: sp, CARRY: cl})
				var n := _limit(tier, sp, cl)
				assert_lte(n, int(fork * SphereRobotKinds.LOAD_CAP), "Mk %d speed %d carry %d: %d bales" % [tier + 1, sp, cl, n])
				assert_gte(n, int(fork), "never less than the fork holds")
	assert_lte(_limit(3, 15, 5), 6 * 8, "a maxed Mk IV is no longer 73 bales a trip")


func test_load_grows_with_speed_until_the_cap() -> void:
	var last := 0
	for sp: int in 16:
		var n := _limit(1, sp, 0)
		assert_gte(n, last, "speed L%d never lowers the load" % sp)
		last = n
	assert_almost_eq(SphereRobotKinds.load_mult("haulbug", 3, {SPEED: 15}), SphereRobotKinds.LOAD_CAP, 0.001)
