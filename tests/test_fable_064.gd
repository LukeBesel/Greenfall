extends GutTest
## [F064] The route scheduler for the first six bases: the goal card's order against the best order
## on the ground a new game makes, under the game's own link, supply and bench rules.
## F064_WIDE=1 also prints the tables and runs three more planet seeds.

const Scheduler := preload("res://systems/fable/f064/route_scheduler.gd")
const SixBases := preload("res://systems/fable/f064/six_bases.gd")
const SixGround := preload("res://tools/fable/f064/six_ground.gd")

var ground: SixGround
var open: Array = []
var closed: Array = []
var six: SixBases
var wide := false


func before_all() -> void:
	wide = OS.get_environment("F064_WIDE") == "1"
	ground = SixGround.new()
	ground.build()
	var t := _tables(ground)
	open = t[0]
	closed = t[1]
	six = SixBases.new()
	six.load_rules(open, closed)


func after_all() -> void:
	ground.free_all()


func _tables(g: SixGround) -> Array:
	var s := g.stops()
	var a: Array = []
	var b: Array = []
	for from: Dictionary in s:
		var ra: Array[float] = []
		var rb: Array[float] = []
		for to: Dictionary in s:
			ra.append(g.foot_m(int(from.cell), int(to.cell), true))
			rb.append(g.foot_m(int(from.cell), int(to.cell), false))
		a.append(ra)
		b.append(rb)
	return [a, b]


func test_the_card_covers_the_six_bases_in_plan_order() -> void:
	assert_eq(six.bases.size(), 6)
	assert_eq(six.place_names(), ["Landing Yard", "Garden Row", "Gantry Works", "Signal Heights", "Fairground", "Stack Works", "East bank"] as Array[String])
	assert_eq(six.rocket_place, 1, "the first rocket is built at Garden Row")
	var at := -1
	for order: int in range(2, 7):
		for id: String in ["hub_fly_%d" % order, "hub_wake_%d" % order]:
			var i := six.card.find(id)
			assert_gt(i, at, "%s follows on the card" % id)
			at = i
	var s := six.scheduler("any", "card")
	assert_eq(s.jobs.size(), six.card.size(), "every card step is a job the model knows")
	assert_eq(SixBases.tier_for(3), 1)
	assert_eq(SixBases.tier_for(4), 2, "Signal Heights waits for Mk II")
	assert_eq(SixBases.tier_for(5), 2)
	assert_eq(SixBases.tier_for(6), 3, "Stack Works waits for Mk III")


## The model's "the rocket lists this base" against HubPlan.listed and HubPlan.at_limit on real
## base records, at every step of the card.
func test_the_rocket_lists_the_same_bases_as_the_game() -> void:
	var orbit: Dictionary = GameState.orbit.duplicate(true)
	var flags: Dictionary = GameState.flags.duplicate(true)
	GameState.orbit.erase("hub_plan")
	GameState.flags.erase("rocket_tier")
	var done: Dictionary = {}
	var checked := 0
	for id: String in six.card:
		done[id] = true
		if id.begins_with("hub_fly_") or id.begins_with("hub_wake_"):
			var site := int(six.bases[int(id.get_slice("_", 2)) - 1].site)
			HubPlan.state(site)["seen"] = true
			if id.begins_with("hub_wake_"):
				HubPlan.state(site)["woken"] = true
		if id.begins_with("rocket_tier_"):
			GameState.flags["rocket_tier"] = int(id.get_slice("_", 2))
		if not done.has("shuttle"):
			continue
		for p: int in six.bases.size():
			var site := int(six.bases[p].site)
			var game := HubPlan.listed("verdance", site)
			if p > 0 and not HubPlan.seen(site) and not HubPlan.woken(site) and HubPlan.at_limit("verdance"):
				game = false
			assert_eq(six.listed(p, done), game, "after %s: %s" % [id, six.bases[p].id])
			checked += 1
	GameState.orbit = orbit
	GameState.flags = flags
	assert_eq(checked, 17 * 6)


func test_today_the_card_order_cannot_be_beaten() -> void:
	var r := six.compare("any", "card")
	assert_true(r.card_ok, r.card_why)
	assert_true(r.best_ok)
	assert_almost_eq(float(r.card.s), float(r.best.s), 0.01, "no order with less travel")
	assert_eq(int(r.card.returns), 0, "no base is visited twice")
	assert_eq(int(r.card.flights), 4)
	assert_eq(float(r.card.wait_s), 0.0, "the rocket is never waited for")
	assert_eq(str(r.card.trip), "Landing Yard > East bank > Garden Row > Gantry Works > Signal Heights > Fairground > Stack Works")
	assert_almost_eq(float(r.card.walk_m), float(open[0][6]) + float(open[6][1]), 0.5)
	assert_between(float(r.card.walk_m), 2800.0, 2950.0, "home, east bank, Garden Row on foot")
	# Past the yard on the way back is hardly longer than straight from the east bank.
	var by_yard := float(open[6][0]) + float(open[0][1]) - float(open[6][1])
	assert_between(by_yard, 0.0, 150.0, "metres more by the home yard: %.0f" % by_yard)
	if wide:
		print("F064 any/card ", r.card, " states ", r.states, " by the yard +", by_yard)


func test_prices_aside_nothing_is_saved_either() -> void:
	var r := six.compare("any", "free")
	assert_true(r.best_ok)
	assert_eq(int(r.best.returns), 0)
	assert_eq(int(r.best.flights), 4)
	assert_lt(float(r.card.s) - float(r.best.s), 2.5, "only a shorter countdown: %.1f s" % (float(r.card.s) - float(r.best.s)))


func test_upgrading_at_home_only_costs_three_returns_and_one_can_go() -> void:
	var r := six.compare("home", "card")
	assert_true(r.card_ok, r.card_why)
	assert_eq(int(r.card.returns), 3, "home after bases 3, 4 and 5")
	assert_eq(int(r.card.flights), 7)
	assert_almost_eq(float(r.card.wait_s), 210.0, 0.01, "150 s and 60 s of recharge with nothing to do at home")
	assert_eq(int(r.best.returns), 2, "base level 4 waits for the Mk III visit")
	assert_eq(int(r.best.flights), 6)
	assert_almost_eq(float(r.best.wait_s), 60.0, 0.01)
	assert_between(float(r.card.s) - float(r.best.s), 160.0, 165.0, "seconds saved: %.1f" % (float(r.card.s) - float(r.best.s)))
	var order: Array[String] = r.best_order
	assert_gt(order.find("base_4"), order.find("hub_wake_5"), "the scheduler moves base level 4 behind base 5")
	var any := six.compare("any", "card")
	assert_between(float(r.card.s) - float(any.card.s), 245.0, 255.0, "what a base's own bench saves on the card: %.1f s" % (float(r.card.s) - float(any.card.s)))
	if wide:
		print("F064 home/card card ", r.card)
		print("F064 home/card best ", r.best, " order ", r.best_order)
		var free := six.compare("home", "free")
		print("F064 home/free best ", free.best, " order ", free.best_order)


func test_the_west_bank_again_adds_a_short_way_round() -> void:
	var again := SixBases.new()
	again.west_again = true
	again.load_rules(open, closed)
	var r := again.compare("any", "card")
	assert_true(r.card_ok, r.card_why)
	assert_almost_eq(float(r.card.s), float(r.best.s), 0.01)
	var base := six.compare("any", "card")
	var more := float(r.card.walk_m) - float(base.card.walk_m)
	assert_between(more, 0.0, 150.0, "metres more on foot: %.0f" % more)
	assert_eq(int(r.card.returns), 1, "home once more, on the way")


## The search itself, against every order tried one by one on small made-up problems.
func test_the_search_equals_trying_every_order() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 64
	var cases := 0
	for n: int in 60:
		var s := Scheduler.new()
		s.places = ["a", "b", "c", "d"] as Array[String]
		var dist: Array = []
		for i: int in 4:
			var row: Array[float] = []
			for j: int in 4:
				row.append(0.0 if i == j else float(rng.randi_range(1, 20)))
			dist.append(row)
		var count := rng.randi_range(3, 6)
		for i: int in count:
			var at: Array[int] = []
			for p: int in 4:
				if rng.randf() < 0.4:
					at.append(p)
			var needs: Array[String] = []
			for j: int in i:
				if rng.randf() < 0.3:
					needs.append("j%d" % j)
			var gate := {}
			if at.size() > 1 and i > 0 and rng.randf() < 0.5:
				gate[at[0]] = "j0"
			s.jobs.append({"id": "j%d" % i, "at": at, "at_needs": gate, "needs": needs, "long": false})
		# A leg that gets shorter once the first job is done, like a bridge.
		s.leg = func(from: int, to: int, done: Dictionary, _owed: float) -> Dictionary:
			var d := float((dist[from] as Array)[to])
			return {"s": d * (0.5 if done.has("j0") else 1.0), "mode": "walk", "m": d, "owed": 0.0}
		var got: Dictionary = s.best(0)
		var want := _brute(s, 0)
		if is_inf(want):
			assert_false(got.ok, "case %d has no order" % n)
			continue
		cases += 1
		assert_true(got.ok)
		# best() adds a thousandth per leg to prefer fewer legs.
		assert_almost_eq(float(got.s), want, 0.05, "case %d" % n)
		var again: Dictionary = s.follow(s.order_of(got.steps), 0)
		assert_true(again.ok, "the best order can be followed")
	assert_gt(cases, 30)


func _brute(s: Scheduler, start: int) -> float:
	s.setup()
	return _try(s, {}, start, 0.0, INF)


## Every order, every allowed place, a straight leg each time (legs obey the triangle rule here
## only by chance, so a job's place may also be reached through another job's place: that is an
## order of its own).
func _try(s: Scheduler, done: Dictionary, here: int, cost: float, best: float) -> float:
	if done.size() == s.jobs.size():
		return minf(best, cost)
	if cost >= best:
		return best
	for job: Dictionary in s.jobs:
		if done.has(str(job.id)) or not s.ready(job, done):
			continue
		var at := s.spots(job, done)
		var places: Array[int] = []
		if s.anywhere(job):
			places.append(here)
		else:
			places.append_array(at)
		for p: int in places:
			var l: Dictionary = {"s": 0.0} if p == here else s.leg.call(here, p, done, 0.0)
			var after := done.duplicate()
			after[str(job.id)] = true
			best = _try(s, after, p, cost + float(l.s), best)
	return best


func test_an_order_the_rules_forbid_is_refused() -> void:
	var s := six.scheduler("any", "card")
	var bad: Array[String] = six.card.duplicate()
	bad.erase("rocket_tier_2")
	bad.append("rocket_tier_2")
	var r: Dictionary = s.follow(bad, 0)
	assert_false(r.ok)
	assert_string_contains(str(r.why), "hub_fly_4", "Signal Heights is not listed on a Mk I")
	var early: Array[String] = ["hub_fly_2"]
	assert_false(s.follow(early, 0).ok, "the walk waits for the banks")


func test_other_grounds_give_the_same_answer() -> void:
	if not wide:
		pass_test("F064_WIDE=1 runs three more planet seeds")
		return
	for planet_seed: int in [146, 25, 9001]:
		var g := SixGround.new()
		g.build(planet_seed)
		var t := _tables(g)
		var other := SixBases.new()
		other.load_rules(t[0], t[1])
		var any := other.compare("any", "card")
		var home := other.compare("home", "card")
		print("F064 seed %d any %s" % [planet_seed, any.card])
		print("F064 seed %d home card %s best %s" % [planet_seed, home.card, home.best])
		assert_almost_eq(float(any.card.s), float(any.best.s), 0.01)
		assert_eq(int(home.card.returns) - int(home.best.returns), 1)
		g.free_all()
