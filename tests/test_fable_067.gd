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


func test_probe() -> void:
	var r := _search("fresh globe", false)
	assert_true(r.complete)
