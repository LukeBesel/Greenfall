extends GutTest
## X029 (Opus): what the Thermal Lance opens on the globe. Base 6762a034: nothing (its flag is read
## only by planet/frontiers.gd, flat-era). With the X029 diff (docs/opus/X029.md) Rime's Ferry Cut
## (site 13) waits for the study, and the Frozen Port's curiosities move there. The test reads which
## code it runs on (HubPlan.research_gate exists or not) and checks that side, so it passes on both.

const RIME := "rime"
const FERRY := 13

var _orbit: Dictionary
var _flags: Dictionary


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	GameState.orbit = {"schema": 1}
	GameState.flags = {}
	HubPlan.reload()


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	Research.reload()
	HubPlan.reload()


func _patched() -> bool:
	for m: Dictionary in (load("res://planet/sites/hub_plan.gd") as GDScript).get_script_method_list():
		if str(m["name"]) == "research_gate":
			return true
	return false


func _wake_main() -> void:
	for e: Dictionary in HubPlan.entries(RIME):
		var s := int(e["site"])
		if HubPlan.is_main(RIME, s) and not HubPlan.is_home(RIME, s):
			HubPlan.state(s)["woken"] = true


func _listed() -> Array:
	var out: Array = []
	for e: Dictionary in HubPlan.entries(RIME):
		if HubPlan.listed(RIME, int(e["site"])):
			out.append(int(e["site"]))
	out.sort()
	return out


func test_lance_data_chain() -> void:
	# The intended chain (docs/BALANCE.md "Return trips"): Heat Core -> Thermal Lance -> Frozen Port.
	assert_eq(str(Research.def("thermal_lance").get("requires_tech", "")), "heat_core")
	var fp: Dictionary = {}
	for k: Dictionary in Frontiers.kinds():
		if str(k.get("id", "")) == "frozen_port":
			fp = k
	assert_eq(str((fp.get("unlock", {}) as Dictionary).get("research", "")), "thermal_lance", "the Lance's only reader is the flat frontier unlock")
	assert_true(HubPlan.entry(RIME, FERRY).get("name") == "Ferry Cut")


func test_lance_opens_a_rime_place_only_when_patched() -> void:
	_wake_main()
	var before := _listed()
	Research.done_list().append("thermal_lance")
	var after := _listed()
	var opened: Array = after.filter(func(s: int) -> bool: return not before.has(s))
	if _patched():
		assert_false(before.has(FERRY), "Ferry Cut waits for the Thermal Lance")
		assert_eq(opened, [FERRY], "the Lance opens Ferry Cut")
		assert_eq(EggPropsLate.globe_frontier(RIME, FERRY), "frozen_port")
	else:
		assert_eq(opened, [], "base: the Lance opens nothing on the globe (X029 defect)")
		assert_true(before.has(FERRY))


func test_gate_never_takes_a_reached_place_away() -> void:
	_wake_main()
	HubPlan.state(FERRY)["seen"] = true
	assert_true(HubPlan.listed(RIME, FERRY), "a visited hub stays on the rocket")
	HubPlan.state(FERRY).erase("seen")
	HubPlan.state(FERRY)["woken"] = true
	assert_true(HubPlan.listed(RIME, FERRY))


func test_gate_does_not_block_the_main_path_or_next_site() -> void:
	for e: Dictionary in HubPlan.entries(RIME):
		if HubPlan.is_main(RIME, int(e["site"])):
			assert_eq(str(e.get("requires_research", "")), "", "no main-path hub waits for a study")
	_wake_main()
	for e: Dictionary in HubPlan.entries(RIME):
		var s := int(e["site"])
		if s != FERRY and not HubPlan.is_home(RIME, s):
			HubPlan.state(s)["woken"] = true
	# Only Ferry Cut is left: base points the card at it; patched, nothing until the Lance.
	assert_eq(HubPlan.next_site(RIME), -1 if _patched() else FERRY)
	Research.done_list().append("thermal_lance")
	assert_eq(HubPlan.next_site(RIME), FERRY)
