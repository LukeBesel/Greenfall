extends GutTest
## F067. An early rocket attempt with a missing component (tools/fable/f067/attempt_model.gd;
## docs/fable/F067.md). F067_FULL=1 searches all six main bases; the default drops Stack Works.

const Model := preload("res://tools/fable/f067/attempt_model.gd")

var _save: Dictionary
var _research: Dictionary
var _active: String
var _profile: Dictionary
var _persist: bool
var m: RefCounted


func before_each() -> void:
	_save = GameState.to_dict().duplicate(true)
	_research = Research.state().duplicate(true)
	_active = HubPlan.active_planet
	_profile = CradleMode.profile.duplicate(true)
	_persist = CradleMode.persist
	m = Model.new()


func after_each() -> void:
	m.free_nodes()
	GameState.from_dict(_save)
	var st := Research.state()
	st.clear()
	st.merge(_research)
	Research.reload()
	HubPlan.active_planet = _active
	HubPlan.reload()
	CradleMode.profile = _profile
	CradleMode.persist = _persist
	Homeward.hud_override = -1.0


func _search(name: String, legacy: bool) -> Dictionary:
	m.start_attempt("hub_fly_2", legacy)
	var t := Time.get_ticks_msec()
	var r: Dictionary = m.search(int(OS.get_environment("F067_MAX")) if OS.get_environment("F067_MAX") != "" else 200000)
	print("[f067] %s: %d states, %d edges, %d Continue checks, complete=%s, %d ms" % [name, r.states, r.edges, m.continue_checks, r.complete, Time.get_ticks_msec() - t])
	for f: Dictionary in r.faults:
		print("[f067]   FAULT %s <- %s" % [f.faults[0], " > ".join(f.trace)])
	print("[f067]   dead ends: %d%s" % [r.dead.size(), "" if r.dead.is_empty() else "  first: " + " > ".join(r.dead[0])])
	for o: String in r.outcomes:
		print("[f067]   end: %s x%d  e.g. %s" % [o, r.outcomes[o][0], " > ".join(r.outcomes[o][1])])
	for l: String in m.lessons:
		print("[f067]   gate line x%d: %s" % [m.lessons[l], l])
	return r


const ROUTE: Array[String] = ["walk:9", "restore", "rocket", "fly:7", "restore", "walk:8", "upgrade", "restore",
	"walk:2", "restore", "walk:4", "upgrade", "restore"]


func _step(a: String) -> void:
	m.act(a)
	m.tick()


func _to(count: int) -> void:
	m.start_attempt("hub_fly_2", false)
	m.tick()
	for i: int in count:
		_step(ROUTE[i])


## The shortest way to the open gate, one action at a time. At every stop the rocket cannot leave,
## the gate names the base that owes the next component, and Continue changes nothing.
func test_every_early_attempt_is_refused_and_names_the_next_base() -> void:
	m.start_attempt("hub_fly_2", false)
	m.tick()
	var named: Array[int] = []
	for i: int in ROUTE.size():
		assert_eq(m.audit(), [] as Array[String], "audit before %s" % ROUTE[i])
		assert_eq(m.continue_fault(), "", "Continue before %s" % ROUTE[i])
		var gate := Homeward.departure_blocker(0)
		assert_ne(gate, "", "the gate is shut before %s" % ROUTE[i])
		assert_false(Homeward.system_open(), "system map shut before %s" % ROUTE[i])
		assert_false(Homeward.first_launch_allowed(1), "no launch before %s" % ROUTE[i])
		if named.is_empty() or named[-1] != m.named_site(gate):
			named.append(m.named_site(gate))
		assert_true(m.actions().has(ROUTE[i]), "%s is offered" % ROUTE[i])
		_step(ROUTE[i])
	assert_eq(named, [9, 7, 8, 2, 4] as Array[int], "the gate walks the bases in story order")
	assert_eq(Homeward.departure_blocker(0), "", "all five fitted: the gate opens")
	assert_eq(m.audit(), [] as Array[String])
	for c: Dictionary in m.components():
		assert_false(c.missing, "site %d fitted" % int(c.site))


## Each component on its own: with the four others fitted and one withheld, the gate is shut and
## names that one base. (State set by hand from the finished game, then one component taken away.)
func test_one_missing_component_keeps_the_gate_shut() -> void:
	for site: int in [9, 7, 8, 2, 4]:
		_to(ROUTE.size())
		assert_eq(Homeward.departure_blocker(0), "")
		HubPlan.state(site)["woken"] = false
		GameState.flags.erase("hub_woken_%d" % site)
		assert_false(HubPlan.woken(site), "site %d put back to sleep" % site)
		var gate := Homeward.departure_blocker(0)
		assert_ne(gate, "", "site %d asleep: gate shut" % site)
		assert_eq(m.named_site(gate), site, "the gate names site %d: %s" % [site, gate])
		assert_false(Homeward.system_open())
		assert_ne(Homeward.drive_blocker(true), "")
		m.free_nodes()
		m = Model.new()


## The two states the audit calls a trap (a base awake while its component is not fitted) are seen
## by the audit when planted by hand. The search never reaches them.
func test_the_audit_sees_a_planted_trap() -> void:
	_to(5)  # Gantry Works awake, plates fitted
	assert_eq(m.audit(), [] as Array[String])
	GameState.flags["rocket_frame_bent"] = true
	assert_true(_has(m.audit(), "frame still bent"), "bent frame at an awake Gantry Works is reported")
	GameState.flags["rocket_frame_bent"] = false
	GameState.flags.erase("rocket_piece_plates")
	assert_true(_has(m.audit(), "without its piece"), "an awake base without its piece is reported")


func test_legacy_rocket_start() -> void:
	m.start_attempt("hub_fly_2", true)
	m.tick()
	assert_eq(m.audit(), [] as Array[String])
	assert_ne(Homeward.departure_blocker(0), "")
	assert_eq(m.continue_fault(), "")


## Bounded by default (F067_MAX states, 3,000 unless set); F067_FULL=1 runs all 67,920 states (15 min).
func test_search() -> void:
	var full := OS.get_environment("F067_FULL") == "1"
	m.start_attempt("hub_fly_2", false)
	var cap := 200000 if full else 3000
	if OS.get_environment("F067_MAX") != "":
		cap = int(OS.get_environment("F067_MAX"))
	var t := Time.get_ticks_msec()
	var r: Dictionary = m.search(cap)
	print("[f067] %d states, %d edges, %d Continue checks, complete=%s, %d ms" % [r.states, r.edges, m.continue_checks, r.complete, Time.get_ticks_msec() - t])
	for f: Dictionary in r.faults:
		print("[f067]   FAULT %s <- %s" % [f.faults[0], " > ".join(f.trace)])
	for o: String in r.outcomes:
		print("[f067]   end: %s x%d  e.g. %s" % [o, r.outcomes[o][0], " > ".join(r.outcomes[o][1])])
	for l: String in m.lessons:
		print("[f067]   gate line x%d: %s" % [m.lessons[l], l])
	assert_eq(r.faults.size(), 0, "no state lets the rocket leave early, loses the lesson or changes on Continue")
	assert_gt(m.continue_checks, 1000)
	if full:
		assert_true(r.complete)
		assert_eq(r.dead.size(), 0, "every state can still reach the open gate")
		assert_eq(r.states, 67920)
		assert_eq(r.outcomes.size(), 2)


func _has(list: Array[String], part: String) -> bool:
	for s: String in list:
		if s.contains(part):
			return true
	return false
