extends RefCounted
## [F110] Probe. The real SphereCrew on the real Bellford ground (planet seed 4471, the carved
## Wend, both banks, the bridge), far records. The bridge starts broken. One urgent painted order
## lies on the east bank; ordinary unpainted debris lies on the west bank by the pad. The bridge is
## repaired at `repair_at`. Measures what the cleaners do while the order cannot be reached, what
## the waiting costs in searches, and how long after the repair the order is taken up.
##
## Policies: "head" the crew as it is; "recall_all" and "recall_free" are the two modes of
## systems/fable/f110/bridge_recall.gd.

const Fixture := preload("res://tools/fable/f110/bank_fixture.gd")
const Recall := preload("res://systems/fable/f110/bridge_recall.gd")
const STEP_S := 0.5


## The crew with its searches counted. Behaviour unchanged.
class CountingCrew extends SphereCrew:
	var searches: int = 0
	var search_usec: int = 0
	var find_jobs: int = 0

	func _free_target(from: int, hub: int, lim: float, role: String, zone: Dictionary = {}, avoid: Dictionary = {}, bank_goal: bool = false, assigning: bool = false) -> int:
		searches += 1
		var t0: int = Time.get_ticks_usec()
		var r: int = super(from, hub, lim, role, zone, avoid, bank_goal, assigning)
		search_usec += Time.get_ticks_usec() - t0
		return r

	func _find_job(u: Dictionary) -> bool:
		find_jobs += 1
		return super(u)


var fx: Fixture
var crew: CountingCrew
var policy_name := "head"
var policy: Recall
var order: Array[int] = []
var west_work: Array[int] = []
var t := 0.0
var repair_at := 300.0
var repaired := false
# While broken:
var broken_work_s := 0.0  # cleaner-seconds on reachable west tiles
var broken_idle_s := 0.0  # cleaner-seconds with no job
var broken_east_claims := 0  # samples of a cleaner holding an east tile while the bridge is down
var broken_searches := 0
var broken_find_jobs := 0
var broken_search_ms := 0.0
var west_cleaned_broken := 0
var idle_words := {}
# After the repair:
var first_claim_s := -1.0  # repair -> a cleaner holds an order tile
var first_work_s := -1.0  # repair -> a cleaner is working one
var all_on_order_s := -1.0  # repair -> every cleaner holds an order tile (or the order needs fewer)
var order_done_s := -1.0
var west_done_s := -1.0
var at_repair := {}  # mode -> cleaners in it at the repair
var dropped_at_repair := 0  # west tiles left half done because of the repair
var after_idle_s := 0.0  # cleaner-seconds idle after the repair while the order had free tiles
var after_searches := 0
var cleaned_at_repair := 0  # tiles finished anywhere when the bridge is repaired
var cleaned_at_order_done := 0  # tiles finished anywhere when the order closes (order included)
var _cleaned := 0
var interrupted_work := 0  # cleaners taken off a tile they were already working at the repair
var _job_at_repair := {}
var _mode_at_repair := {}
var _flags_before: Dictionary


func build(parent: Node, p_policy: String, rng_seed: int) -> void:
	seed(rng_seed)
	policy_name = p_policy
	_flags_before = GameState.flags
	GameState.flags = {}
	fx = Fixture.new()
	fx.build(parent)
	crew = fx.crew(parent, CountingCrew) as CountingCrew
	crew.cell_cleaned.connect(func(_c: int) -> void: _cleaned += 1)
	if p_policy.begins_with("recall_"):
		policy = Recall.new().attach(crew) as Recall
		policy.mode = p_policy.trim_prefix("recall_")
	elif p_policy == "park_off":
		policy = Recall.new().attach(crew) as Recall
		policy.park_s = 0.0


func finish() -> void:
	crew.free()
	fx.free_all()
	GameState.flags = _flags_before


## order_n painted dirty tiles on the east bank (nearest the pad first, from `order_skip`), west_n
## unpainted dirty tiles on the west bank within 230 m, `cleaners` Scoopies and `haulers` Haul
## Bugs at the pad.
func lay_out(order_n: int, west_n: int, cleaners: int, haulers: int, tier: int = 0, order_skip: int = 0, junk: float = 0.6) -> void:
	# The ground comes fully dirty. west_n < 0 keeps it so (ordinary work everywhere on the west
	# bank); otherwise everything the home crew could reach is clean except the order and west_n
	# tiles. (A tile set clean does not turn dirty again, so the order is chosen first.)
	var east: Array[int] = fx.bank_cells(true)
	for i: int in order_n:
		order.append(east[order_skip + i])
	var west: Array[int] = fx.bank_cells(false)
	var k: int = 0
	if west_n >= 0:
		for c: int in west:
			if k >= west_n:
				break
			if crew.grid.distance_m(c, fx.home) < 40.0 or crew.cells.has_flag(c, SphereCells.F_HUB):
				continue
			west_work.append(c)
			k += 1
		for c: int in crew.grid.cells_around(fx.home, 40):
			if not order.has(c) and not west_work.has(c):
				crew.cells.set_junk(c, 0.0)
	for c: int in order:
		crew.cells.set_junk(c, junk)
		crew.set_zone_cell("clean", c, true)
	for c: int in west_work:
		crew.cells.set_junk(c, junk)
	for i: int in cleaners:
		crew.spawn("scoopie", tier, fx.home, fx.home, "", "clean")
	for i: int in haulers:
		crew.spawn("haulbug", tier, fx.home, fx.home)


func _cleaners() -> Array:
	return crew.units.filter(func(u: Dictionary) -> bool: return str(u["role"]) == "clean")


func repair() -> void:
	for u: Dictionary in _cleaners():
		var m: String = str(u["mode"]) if int(u["job"]) >= 0 else "idle"
		at_repair[m] = int(at_repair.get(m, 0)) + 1
		_job_at_repair[int(u["slot"])] = int(u["job"])
		_mode_at_repair[int(u["slot"])] = str(u["mode"])
	broken_searches = crew.searches
	cleaned_at_repair = _cleaned
	broken_find_jobs = crew.find_jobs
	broken_search_ms = crew.search_usec / 1000.0
	GameState.flags[Bellford.FLAG_FIXED] = true
	fx.town.bridge.set_fixed(true, false)
	repaired = true


func run(limit_s: float) -> void:
	while t < limit_s and (order_done_s < 0.0 or west_done_s < 0.0):
		tick()


func tick() -> void:
	if not repaired and t >= repair_at:
		repair()
	crew.tick(STEP_S)
	t += STEP_S
	if policy:
		policy.after_tick()
	_measure()


func _measure() -> void:
	var oset := {}
	for c: int in order:
		oset[c] = true
	var holding := 0
	var free_order := 0
	for c: int in order:
		if crew.cells.is_dirty(c) and not crew.is_claimed(c):
			free_order += 1
	var open_order := 0
	for c: int in order:
		if crew.cells.is_dirty(c):
			open_order += 1
	var cl: Array = _cleaners()
	for u: Dictionary in cl:
		var job: int = int(u["job"])
		if not repaired:
			if job < 0:
				broken_idle_s += STEP_S
				var w: String = str(u["idle"])
				idle_words[w] = float(idle_words.get(w, 0.0)) + STEP_S
			elif oset.has(job) or crew.crossing.east.has(job):
				broken_east_claims += 1
			elif str(u["mode"]) == "work":
				broken_work_s += STEP_S
			continue
		if oset.has(job):
			holding += 1
			if first_claim_s < 0.0:
				first_claim_s = t - repair_at
			if str(u["mode"]) == "work" and first_work_s < 0.0:
				first_work_s = t - repair_at
		elif job < 0 and free_order > 0:
			after_idle_s += STEP_S
		var was: int = int(_job_at_repair.get(int(u["slot"]), -1))
		if was >= 0 and job != was:
			if crew.cells.is_dirty(was) and not oset.has(was):
				dropped_at_repair += 1
				if str(_mode_at_repair.get(int(u["slot"]), "")) == "work":
					interrupted_work += 1
			_job_at_repair[int(u["slot"])] = -1
	if not repaired:
		return
	if all_on_order_s < 0.0 and holding >= mini(cl.size(), open_order) and holding > 0:
		all_on_order_s = t - repair_at
	if order_done_s < 0.0 and open_order == 0:
		order_done_s = t - repair_at
		after_searches = crew.searches - broken_searches
		cleaned_at_order_done = _cleaned
	if west_done_s < 0.0 and (west_work.is_empty() and order_done_s >= 0.0 or not west_work.is_empty()) and west_work.all(func(c: int) -> bool: return not crew.cells.is_dirty(c)):
		west_done_s = t - repair_at


func row() -> Dictionary:
	var n: float = maxf(1.0, _cleaners().size())
	return {"policy": policy_name, "cleaners": int(n),
		"broken_work_share": broken_work_s / (n * repair_at), "broken_idle_share": broken_idle_s / (n * repair_at),
		"broken_east_claims": broken_east_claims,
		"broken_find_jobs": broken_find_jobs, "broken_searches": broken_searches, "broken_search_ms": broken_search_ms,
		"idle_words": idle_words, "at_repair": at_repair, "dropped_at_repair": dropped_at_repair, "interrupted_work": interrupted_work,
		"first_claim_s": first_claim_s, "first_work_s": first_work_s, "all_on_order_s": all_on_order_s,
		"order_done_s": order_done_s, "west_done_s": west_done_s, "after_idle_s": after_idle_s,
		"cleaned_at_repair": cleaned_at_repair, "cleaned_at_order_done": cleaned_at_order_done,
		"recalls": policy.recalls if policy else 0, "parked": policy.parked if policy else 0}
