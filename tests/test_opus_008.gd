extends GutTest
## O008 · A return with no fast travel, no vehicle and an empty local wallet. The money half:
## on the state a first landing leaves (as test_opus_005), with every currency at 0 and no
## Hover Jets or sled, every earlier world must still be launchable (SystemMap.launch_blocker
## has no price) and the rocket's recharge must be a wait, not a price. The walking half (every
## hub and the rocket site joined to home by walkable land on all five planets) is the real-game
## probe tools/opus/o008/walk_probe.gd; see docs/opus/O008.md.
## Adapted from test_opus_005 (O005).
## Production predicates on the profile state a first landing leaves
## (Homeward.travel_to_planet's new world record, queue_rocket_arrival,
## prepare_new_world_state): every earlier world must be reachable at once
## (flight_blocker, launch_blocker without a world), the fresh world must not
## inherit a rocket recharge, and the unfinished world must stay reachable from
## every other world afterwards (no chart or drive regression). The real-flight
## half is tools/opus/o005/return_probe.gd (see docs/opus/O005.md).

var _profile: Dictionary
var _gs: Dictionary
var _persist: bool
var _planet: String
var _income: Array


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_gs = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	_persist = CradleMode.persist
	_planet = PlanetCfg.current
	CradleMode.persist = false
	Homeward.hud_override = -1.0


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.from_dict(_gs)
	GameState._income_log = _income
	CradleMode.persist = _persist
	PlanetCfg.current = _planet
	Homeward.hud_override = -1.0


## Each earlier planet just past its own gate (the least a player can leave with).
func _first_landing(k: int) -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	GameState.flags["rocket_ready_at"] = 1e12  # the world Lumi leaves had just flown: cells empty
	var s := Homeward.state()
	for j: int in k:
		s["pct"][str(Homeward.planet_def(j)["id"])] = Homeward.leave_pct(j)
	s["drive"] = int(Homeward.planet_def(k).get("nav", 0))
	for j: int in range(1, k):
		var w := Homeward.make_planet_world(j)
		w["slot"] = 100 + j
	# Same order as Homeward.travel_to_planet for an unvisited planet.
	var carry := CradleMode._carry_flags()
	carry["rocket_tier"] = 1
	Homeward.make_planet_world(k)
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	PlanetCfg.current = str(Homeward.planet_def(k)["id"])
	CradleMode.prepare_new_world_state(carry)
	Homeward.queue_rocket_arrival(k)
	Homeward.hud_override = 0.0


func _empty_wallet() -> void:
	for cid: String in Currencies.IDS:
		var have := GameState.get_currency(cid).to_float()
		if have > 0.0:
			GameState.spend_all({cid: have})
	GameState.upgrades.erase("hover_jets")


func test_an_empty_wallet_never_blocks_a_flight_home() -> void:
	var fails: Array[String] = []
	for k: int in range(1, Homeward.planets().size()):
		_first_landing(k)
		_empty_wallet()
		for cid: String in Currencies.IDS:
			assert_eq(GameState.get_currency(cid).to_float(), 0.0, "%s %s" % [Homeward.planet_name(k), cid])
		assert_eq(Economy.stat("hover_water"), 0.0)
		for j: int in k:
			var why := SystemMap.launch_blocker(null, j)
			if why != "":
				fails.append("%s -> %s with 0 money: %s" % [Homeward.planet_name(k), Homeward.planet_name(j), why])
		# A flown rocket recharges on the clock alone: no currency appears in the tier's terms.
		var t: Dictionary = RocketTiers.def()
		assert_false(t.has("recharge_cost"), "recharge is time only")
		RocketTiers.mark_launched()
		var left := RocketTiers.recharge_left()
		assert_almost_eq(left, float(t.get("recharge_s", 0.0)), 0.01)
		RocketTiers.now_override = float(GameState.stats.get("time_played", 0.0)) + left + 0.1
		assert_eq(RocketTiers.recharge_left(), 0.0, "%s: the wait ends with 0 money" % Homeward.planet_name(k))
		RocketTiers.now_override = -1.0
	gut.p("[O008] %d blocked flights home with an empty wallet" % fails.size())
	assert_eq(fails, [] as Array[String])
