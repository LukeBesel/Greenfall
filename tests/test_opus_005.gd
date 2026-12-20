extends GutTest
## O005 · Returning immediately after each first landing, before any repair.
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


func test_every_earlier_world_is_reachable_right_after_each_first_landing() -> void:
	var fails: Array[String] = []
	for k: int in range(1, Homeward.planets().size()):
		_first_landing(k)
		assert_eq(Homeward.current_planet(), k)
		assert_eq(RocketTiers.recharge_left(), 0.0, "%s: no recharge carried in" % Homeward.planet_name(k))
		assert_true(RocketTiers.can_refit(), "%s: the landed rocket counts as built" % Homeward.planet_name(k))
		var line: Array[String] = []
		for j: int in Homeward.planets().size():
			if j == k:
				continue
			var why := SystemMap.launch_blocker(null, j)
			line.append("%s=%s" % [Homeward.planet_def(j)["id"], "ok" if why == "" else why])
			if j < k and why != "":
				fails.append("%s -> %s: %s" % [Homeward.planet_name(k), Homeward.planet_name(j), why])
		gut.p("[O005] first landing on %s, HUD 0%%: %s" % [Homeward.planet_name(k), ", ".join(line)])
	assert_eq(fails, [] as Array[String])


## The world left unfinished (0% after a first landing) stays reachable from
## every other visited world, so leaving at once never strands it.
func test_the_unfinished_world_stays_reachable_from_every_other_world() -> void:
	var fails: Array[String] = []
	for k: int in range(1, Homeward.planets().size()):
		_first_landing(k)
		var wk := Homeward.world_of(k)
		for j: int in k:
			# Fly to j (visited): only the current index changes, as switch_world does.
			CradleMode.profile["current"] = Homeward.world_of(j)
			Homeward.hud_override = Homeward.leave_pct(j)
			var why := SystemMap.launch_blocker(null, k)
			if why != "":
				fails.append("%s from %s: %s" % [Homeward.planet_name(k), Homeward.planet_name(j), why])
		CradleMode.profile["current"] = wk
	gut.p("[O005] %d stranded routes" % fails.size())
	assert_eq(fails, [] as Array[String])
