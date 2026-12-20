extends GutTest
## O065 · Rime yard repairs before and after their neighbours.
## Fixture on production predicates: the profile state a first landing on Rime
## leaves (the same order as Homeward.travel_to_planet for an unvisited planet,
## as tests/test_opus_005.gd), then
##   1. every far base's chain and yard prices (local money only),
##   2. every order of {bench, locker, bot_bay, wake} at every far base, with the
##      neighbouring base (order +-1) woken before or after: an independent spend
##      ledger per sequence,
##   3. the home Drill Camp's yard builds over every reachable (level, built set),
##   4. the crew requests the arrival kit leaves at the home base.
## The real-game half is tools/opus/o065 (see docs/opus/O065.md).

const P := "rime"
const K := 3  # data/homeward.json planets[3]
const RICH := 1.0e7  # BigNum keeps few significant digits: 1e15 - 150 reads back as 1e15

var _profile: Dictionary
var _gs: Dictionary
var _persist: bool
var _planet: String
var _income: Array
var _active: String


func before_each() -> void:
	_profile = CradleMode.profile.duplicate(true)
	_gs = GameState.to_dict()
	_income = GameState._income_log.duplicate()
	_persist = CradleMode.persist
	_planet = PlanetCfg.current
	_active = HubPlan.active_planet
	CradleMode.persist = false
	Homeward.hud_override = -1.0


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.from_dict(_gs)
	GameState._income_log = _income
	CradleMode.persist = _persist
	PlanetCfg.current = _planet
	HubPlan.active_planet = _active
	Homeward.hud_override = -1.0


## A first landing on Rime, every earlier world left just past its gate.
func _land_on_rime() -> void:
	CradleMode.profile = CradleMode.default_profile()
	GameState.new_game()
	var s := Homeward.state()
	for j: int in K:
		s["pct"][str(Homeward.planet_def(j)["id"])] = Homeward.leave_pct(j)
	s["drive"] = int(Homeward.planet_def(K).get("nav", 0))
	for j: int in range(1, K):
		var w := Homeward.make_planet_world(j)
		w["slot"] = 100 + j
	var carry := CradleMode._carry_flags()
	carry["rocket_tier"] = 1
	Homeward.make_planet_world(K)
	CradleMode.profile["current"] = CradleMode.worlds().size() - 1
	PlanetCfg.current = P
	CradleMode.prepare_new_world_state(carry)
	Homeward.queue_rocket_arrival(K)
	HubPlan.active_planet = P
	SignalTower.migrate(null)  # what the first load does (scenes/slice_orbit.gd)


func _far_sites() -> Array[int]:
	var out: Array[int] = []
	for e: Dictionary in HubPlan.entries(P):
		if not HubPlan.is_home(P, int(e["site"])):
			out.append(int(e["site"]))
	return out


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


# --- 1 -------------------------------------------------------------------------------------------

func test_rime_far_bases_ask_only_for_local_money_and_reachable_steps() -> void:
	_land_on_rime()
	assert_eq(Homeward.current_planet(), K)
	var bad: Array[String] = []
	var lines: PackedStringArray = []
	for s: int in _far_sites():
		var does: Array = HubPlan.chain(P, s).map(func(d: Dictionary) -> String: return str(d["do"]))
		lines.append("%d:%s" % [s, "/".join(does)])
		for d: Dictionary in HubPlan.chain(P, s):
			match str(d["do"]):
				"build":
					if not FarYard.SPOTS.has(str(d.get("id", ""))):
						bad.append("site %d asks to build an unknown spot %s" % [s, str(d)])
				"robot", "outposts":
					bad.append("site %d asks for %s (no Bay or outpost is guaranteed on Rime)" % [s, str(d)])
	for id: String in FarYard.ORDER:
		var c: Dictionary = FarYard.cost(P, id)
		assert_false(c.is_empty(), "%s has a price on Rime" % id)
		for k: String in c:
			if not (k in ["cubes", "parts"]):
				bad.append("%s costs %s, not Ice or Parts" % [id, k])
	gut.p("[O065] Rime chains: %s" % ", ".join(lines))
	gut.p("[O065] Rime yard prices: bench %s, locker %s, bot_bay %s; arrival money Ice %.0f Parts %.0f" % [
		str(FarYard.cost(P, "bench")), str(FarYard.cost(P, "locker")), str(FarYard.cost(P, "bot_bay")), _money().x, _money().y])
	assert_eq(bad, [] as Array[String])


# --- 2 -------------------------------------------------------------------------------------------

## FarYard.build's payment and record (the instance method needs a scene):
## same gate (already built: no charge), same price, same record.
func _build(i: int, id: String) -> Vector2:
	if FarYard.is_built(i, id):
		return Vector2.ZERO
	var c: Dictionary = FarYard.cost(P, id)
	var before := _money()
	assert_true(GameState.spend_all(c), "can pay for %s" % id)
	FarYard.mark_built(i, id)
	return before - _money()


## HubPurpose.wake's payment and record, the chain's gate aside (the clean step is junk, not money).
func _wake(i: int) -> void:
	if HubPlan.woken(i):
		return
	assert_true(GameState.spend_all(HubPlan.wake_cost(P)))
	var st := HubPlan.state(i)
	st["seen"] = true
	HubPlan.wake(P, i)


func _neighbour(s: int) -> int:
	var order := int(HubPlan.entry(P, s)["order"])
	for e: Dictionary in HubPlan.entries(P):
		if int(e["order"]) == order + 1 and not HubPlan.is_home(P, int(e["site"])):
			return int(e["site"])
	for e: Dictionary in HubPlan.entries(P):
		if int(e["order"]) == order - 1 and not HubPlan.is_home(P, int(e["site"])):
			return int(e["site"])
	return -1


func _perms(a: Array) -> Array:
	if a.size() <= 1:
		return [a.duplicate()]
	var out: Array = []
	for i: int in a.size():
		var rest := a.duplicate()
		var x: Variant = rest.pop_at(i)
		for p: Array in _perms(rest):
			out.append([x] + p)
	return out


func test_every_yard_order_at_every_rime_base_costs_the_same() -> void:
	_land_on_rime()
	var fair := Vector2.ZERO
	for id: String in FarYard.ORDER:
		var c: Dictionary = FarYard.cost(P, id)
		fair += Vector2(float(c.get("cubes", 0.0)), float(c.get("parts", 0.0)))
	var seqs := 0
	var free_bench: Dictionary = {}  # site -> sequences in which the bench cost nothing
	var other: Array[String] = []
	var orders: Array = _perms(["bench", "locker", "bot_bay", "wake"])
	for s: int in _far_sites():
		var nb := _neighbour(s)
		for seq: Array in orders:
			for nb_first: bool in [true, false]:
				_land_on_rime()
				GameState.add_currency("cubes", BigNum.from_float(RICH))
				GameState.add_currency("parts", BigNum.from_float(RICH))
				if nb_first and nb >= 0:
					_wake(nb)
					_build(nb, "bench")
				var nb_state: String = var_to_str(HubPlan.peek(nb))
				var spent := Vector2.ZERO
				var wake_paid := Vector2.ZERO
				for step: String in seq:
					if step == "wake":
						var q: Dictionary = HubPlan.wake_cost(P)  # the price the prompt quotes and HubPurpose.wake spends
						wake_paid = Vector2(float(q.get("cubes", 0.0)), float(q.get("parts", 0.0)))
						_wake(s)
					else:
						spent += _build(s, step)
				if not nb_first and nb >= 0:
					_wake(nb)
				seqs += 1
				for id: String in FarYard.ORDER:
					if not FarYard.is_built(s, id):
						other.append("site %d %s: %s never stands" % [s, str(seq), id])
				if nb_first and var_to_str(HubPlan.peek(nb)) != nb_state:
					other.append("site %d %s: building here changed neighbour %d" % [s, str(seq), nb])
				var expect_wake: Dictionary = Hub.far_cost(1 if nb_first and nb >= 0 else 0)
				if not is_equal_approx(wake_paid.x, float(expect_wake.get("cubes", 0.0))) or not is_equal_approx(wake_paid.y, float(expect_wake.get("parts", 0.0))):
					other.append("site %d %s: wake paid %s, expected %s" % [s, str(seq), str(wake_paid), str(expect_wake)])
				if spent != fair:
					var gap := fair - spent
					if gap == Vector2(float(FarYard.cost(P, "bench").get("cubes", 0.0)), 0.0) and seq.find("wake") == 0:
						free_bench[s] = int(free_bench.get(s, 0)) + 1
					else:
						other.append("site %d %s nb_first=%s: yard cost %s, fair %s" % [s, str(seq), nb_first, str(spent), str(fair)])
	var n_free := 0
	for s: int in free_bench:
		n_free += int(free_bench[s])
	gut.p("[O065] %d sequences (15 bases x 24 orders x neighbour before/after). Yard bill fair %.0f Ice + %.0f Parts" % [seqs, fair.x, fair.y])
	gut.p("[O065] bench free (wake before any yard build) in %d sequences at %d bases" % [n_free, free_bench.size()])
	assert_eq(other, [] as Array[String], "no other order effect")
	# The defect, pinned: waking first stands the far workbench for free
	# (FarYard.is_built's pre-build-spot fallback). See docs/opus/O065.md F1.
	assert_eq(n_free, free_bench.size() * 12, "every wake-first order (6 of 24, x2 neighbour states) gets the bench free")


## F1 minimal repro: one base, wake then look at the bench spot.
func test_f1_wake_first_stands_the_far_bench_for_free() -> void:
	_land_on_rime()
	GameState.add_currency("cubes", BigNum.from_float(RICH))
	GameState.add_currency("parts", BigNum.from_float(RICH))
	_wake(1)
	var m := _money()
	assert_true(FarYard.is_built(1, "bench"), "F1: Thaw Springs' bench stands without being bought")
	assert_eq(_build(1, "bench"), Vector2.ZERO, "F1: and FarYard.build refuses (already built), charging nothing")
	assert_eq(_money(), m)
	# The same base, bench first: it costs its price.
	_land_on_rime()
	GameState.add_currency("cubes", BigNum.from_float(RICH))
	GameState.add_currency("parts", BigNum.from_float(RICH))
	assert_eq(_build(1, "bench"), Vector2(float(FarYard.cost(P, "bench")["cubes"]), 0.0))
	_wake(1)
	assert_true(FarYard.is_built(1, "bench"))


# --- 3 -------------------------------------------------------------------------------------------

const HOME_IDS: Array[String] = ["shack", "generator", "lamps", "composter", "radio", "locker", "camera_bot", "nursery", "bot_bay", "trash_bin"]


func _home_state(level: int, built: Array) -> void:
	GameState.world["hub_level"] = level
	var camp := YardBuilds.state()
	camp["built"] = {}
	for id: String in built:
		if id == "bot_bay":
			GameState.flags["bench_tier"] = 2
		elif id != "trash_bin":
			(camp["built"] as Dictionary)[id] = true
	if not ("bot_bay" in built):
		GameState.flags["bench_tier"] = 1


func _can_build_now(id: String) -> bool:
	if not HubBuilds.listed(null, id):
		return false
	var e: Dictionary = HubBuilds.entry(null, id)
	return str(e["reason"]) == ""


func test_home_yard_builds_never_close_after_a_neighbour_on_rime() -> void:
	_land_on_rime()
	GameState.stats["hexes_cleaned"] = 1.0  # the Bot Bay asks for one hex (data/workbench.json)
	GameState.add_currency("cubes", BigNum.from_float(RICH))
	GameState.add_currency("parts", BigNum.from_float(RICH))
	var bad: Array[String] = []
	var cats: PackedStringArray = []
	var never: PackedStringArray = []
	for id: String in HOME_IDS:
		if id == "trash_bin":
			continue
		var c: Dictionary = YardBuilds.def(id).get("cost", {})
		for k: String in c:
			if not (k in ["cubes", "parts"]):
				bad.append("%s costs %s" % [id, k])
	# Every (level, built set) of the once-builds; trash bin tiers aside.
	var once: Array[String] = ["shack", "generator", "lamps", "composter", "radio", "locker", "camera_bot", "nursery", "bot_bay"]
	var states := 0
	var ever: Dictionary = {}
	for level: int in range(1, 6):
		for mask: int in 1 << once.size():
			var built: Array = []
			for b: int in once.size():
				if mask & (1 << b):
					built.append(once[b])
			_home_state(level, built)
			states += 1
			for id: String in once:
				if id in built:
					continue
				var ok := _can_build_now(id)
				if ok:
					ever[id] = true
				# Monotone: buildable here => buildable after any neighbour is built, and after a level-up.
				if not ok:
					continue
				for other: String in once:
					if other == id or other in built:
						continue
					_home_state(level, built + [other])
					if not _can_build_now(id):
						bad.append("L%d %s: %s closes after %s" % [level, str(built), id, other])
				if level < 5:
					_home_state(level + 1, built)
					if not _can_build_now(id):
						bad.append("L%d %s: %s closes after the level-up" % [level, str(built), id])
				_home_state(level, built)
	for id: String in once:
		if not ever.has(id):
			_home_state(5, [])
			never.append("%s(listed %s, '%s')" % [id, str(HubBuilds.listed(null, id)), str(HubBuilds.entry(null, id)["reason"])])
	_home_state(1, [])
	for id: String in HOME_IDS:
		cats.append("%s=%s" % [id, "ok" if _can_build_now(id) else "'%s'%s" % [str(HubBuilds.entry(null, id)["reason"]), "" if HubBuilds.listed(null, id) else " (unlisted)"]])
	gut.p("[O065] Drill Camp at arrival (L1, bench repaired %s): %s" % [str(Camp.bench_ok()), ", ".join(cats)])
	gut.p("[O065] %d home (level, built) states; never buildable on Rime: %s" % [states, ", ".join(never) if not never.is_empty() else "none"])
	assert_eq(bad, [] as Array[String])


# --- 4 -------------------------------------------------------------------------------------------

## SphereFleet.crew_size counts the crew of the base Lumi is at; this stand-in
## gives the home base's roles, everything else is Fleet's own code.
class HomeFleet extends Fleet:
	var roles: Dictionary = {}
	var types: Dictionary = {}

	func crew_size(role_id: String) -> int:
		return int(roles.get(role_id, 0))

	func count(type_id: String) -> int:
		return int(types.get(type_id, 0))


class FakeWorld extends Node:
	var fleet: Fleet


func _kit_roles(k: int) -> Dictionary:
	var out: Dictionary = {}
	for t: Variant in Homeward.arrival_kit(k).get("robots", []):
		var role := SphereRobotKinds.role_of(str(t))
		out[role] = int(out.get(role, 0)) + 1
	return out


func test_arrival_kit_crew_against_the_home_cap() -> void:
	_land_on_rime()
	GameState.add_currency("cubes", BigNum.from_float(RICH))
	GameState.add_currency("parts", BigNum.from_float(RICH))
	var f: HomeFleet = autofree(HomeFleet.new())
	var report: PackedStringArray = []
	var misleading: Array[String] = []
	for k: int in range(1, Homeward.planets().size()):
		var pid := str(Homeward.planet_def(k)["id"])
		PlanetCfg.current = pid
		f.roles = _kit_roles(k)
		f.types = {}
		for t: Variant in Homeward.arrival_kit(k).get("robots", []):
			f.types[str(t)] = int(f.types.get(str(t), 0)) + 1
		var fw: FakeWorld = autofree(FakeWorld.new())
		fw.fleet = f
		var story := Research.check_story(fw)  # the kit's Haul Bugs bring their plans (haul_rig "owned")
		report.append("%s story unlocks on landing: %s; salvage_logic %s" % [pid, str(story), str(Research.has("salvage_logic"))])
		var native: Array[String] = PlanetRobots.types_for(pid)
		var probe: Array[String] = ["scoopie", "haulbug"]
		probe.append_array(native)
		for level: int in range(1, 6):
			GameState.world["hub_level"] = level
			var cap := Fleet.crew_cap_at(level)
			var row: PackedStringArray = []
			for t: String in probe:
				var why := f.build_block_reason(t)
				row.append("%s=%s" % [t, "ok" if why == "" else why])
				# Fleet's own comment: "No room" is for a maxed base. Below the
				# top level a base upgrade still raises the cap.
				if why == TranslationServer.translate("No room for more robots.") and level < 5 \
						and int(f.roles.get(Fleet.crew_of_type(t), 0)) < Fleet.crew_cap_at(5):
					misleading.append("%s L%d %s: '%s' (crew %d, cap %d, cap at L5 %d)" % [pid, level, t, why, int(f.roles.get(Fleet.crew_of_type(t), 0)), cap, Fleet.crew_cap_at(5)])
			report.append("%s L%d cap %d kit %s: %s" % [pid, level, cap, str(f.roles), ", ".join(row)])
	PlanetCfg.current = P
	for r: String in report:
		gut.p("[O065] " + r)
	gut.p("[O065] %d misleading 'No room' states" % misleading.size())
	for m: String in misleading:
		gut.p("[O065]   " + m)
	# F2 pinned: Rime level 1 tells the player the home crew can never grow.
	assert_true(misleading.any(func(m: String) -> bool: return m.begins_with("rime L1 scoopie")), "F2 reproduced on Rime")
