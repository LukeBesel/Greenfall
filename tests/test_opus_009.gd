extends GutTest
## O009 · Final requirements in every order. The Mk VII Homeward drive (data/homeward.json tier 7)
## needs every planet restored (requires_system 1.0), full fuel and power (StoryArc.full) and
## Verdance's Landing Yard. Here all 120 orders in which the five planets reach 100% are replayed
## on the production profile (Homeward.state pct, StoryArc.given / meter, Homeward.drive_blocker,
## buy_drive). The interrupted ending and the reload are the real-game probe tools/opus/o009.

var _profile: Dictionary
var _gs: Dictionary
var _persist: bool
var _planet: String


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_gs = GameState.to_dict()
	_persist = CradleMode.persist
	_planet = PlanetCfg.current
	CradleMode.persist = false


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.from_dict(_gs)
	CradleMode.persist = _persist
	PlanetCfg.current = _planet


func _perms(a: Array) -> Array:
	if a.size() <= 1:
		return [a]
	var out: Array = []
	for i: int in a.size():
		var rest := a.duplicate()
		var x: Variant = rest.pop_at(i)
		for p: Array in _perms(rest):
			out.append([x] + p)
	return out


## Every planet reached and its world made; Lumi back on Verdance; drive Mk VI; nothing restored.
func _campaign() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	PlanetCfg.current = "verdance"
	var s := Homeward.state()
	s["drive"] = 6
	for k: int in range(1, Homeward.planets().size()):
		var w := Homeward.make_planet_world(k)
		w["slot"] = 100 + k
	CradleMode.profile["current"] = 0
	for k: int in Homeward.planets().size():
		s["pct"][str(Homeward.planet_def(k)["id"])] = Homeward.leave_pct(k)


func test_all_planets_give_enough_fuel_and_power() -> void:
	var ids: Array = []
	for k: int in Homeward.planets().size():
		ids.append(str(Homeward.planet_def(k)["id"]))
	var m := StoryArc.meter_of(ids)
	gut.p("[O009] five planets give fuel %d, power %d; home needs %s" % [m.x, m.y, str(StoryArc.need())])
	assert_true(m.x >= StoryArc.need().x and m.y >= StoryArc.need().y)


func test_every_restoration_order_opens_the_homeward_drive() -> void:
	var bad: Array[String] = []
	var orders := _perms([0, 1, 2, 3, 4])
	for order: Array in orders:
		_campaign()
		var done: Array[int] = []
		for k: int in order:
			assert_ne(Homeward.drive_blocker(true), "", "Mk VII must wait: %s" % str(done))
			if Homeward.drive_blocker(true) == "":
				bad.append("%s: drive open with only %s restored" % [str(order), str(done)])
			# The hint must name a planet that still needs work.
			var nxt := StoryArc.next_unfinished()
			if nxt < 0 or Homeward.restored(nxt):
				bad.append("%s after %s: next_unfinished %d" % [str(order), str(done), nxt])
			Homeward.state()["pct"][str(Homeward.planet_def(k)["id"])] = 1.0
			done.append(k)
		if not StoryArc.full():
			bad.append("%s: meters %s not full with all five restored" % [str(order), str(StoryArc.meter())])
		var why := Homeward.drive_blocker(true)
		if why != "":
			bad.append("%s: drive still blocked: %s" % [str(order), why])
		elif not Homeward.buy_drive(true) or Homeward.drive() != 7:
			bad.append("%s: buy_drive failed" % str(order))
		if Homeward.drive_blocker(false) == "" and Homeward.drive() < 7:
			bad.append("%s: the drive can be built away from the Landing Yard" % str(order))
	gut.p("[O009] %d restoration orders replayed, %d faults" % [orders.size(), bad.size()])
	assert_eq(bad, [] as Array[String])
