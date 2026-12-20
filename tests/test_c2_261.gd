extends GutTest
## Claude 2 block C261-C265 (Tidewell earned route). Fixtures beside the real-game harness in
## tools/claude2/c261 (see docs/claude2/C261.md). Profile in memory only; nothing is written.
## C264: what the game newly offers at 15, 20, 25, 30 (and 35) percent of Tidewell, with the
## pinned data and with an isolated 35% leave-gate fixture (data override in memory, restored).
## C265: the arrival kit is a one-time grant per world.

const TW := 2
const RIME := 3

var _keep: Array
var _profile: Dictionary
var _leave: Variant


func before_each() -> void:
	_keep = [GameState.currencies.duplicate(), GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world,
		GameState.districts, GameState.current_hub, SaveManager.slot]
	_profile = CradleMode.profile.duplicate(true)
	_leave = (Homeward.planet_def(TW)["leave"] as Dictionary).duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	DevHooks.args["open-planets"] = true


func after_each() -> void:
	(Homeward.cfg()["planets"] as Array)[TW]["leave"] = _leave
	DevHooks.args.erase("open-planets")
	Homeward.hud_override = -1.0
	CradleMode.profile = _profile
	GameState.currencies = _keep[0]
	GameState.flags = _keep[1]
	GameState.stats = _keep[2]
	GameState.world = _keep[3]
	GameState.districts = _keep[4]
	GameState.current_hub = _keep[5]
	SaveManager.slot = _keep[6]


## On Tidewell after an Mk V campaign (Ochre visited), with money for any drive.
func _on_tidewell() -> void:
	Homeward.state().drive = 5
	Homeward.state().seen = ["ochre", "tidewell"]
	(Homeward.state()["pct"] as Dictionary)["ochre"] = 0.15
	Homeward.make_planet_world(1)
	Homeward.make_planet_world(2)
	CradleMode.profile.current = 2
	GameState.add_currency("cubes", BigNum.from_float(5.0e6))
	GameState.add_currency("parts", BigNum.from_float(5000))


## The surface the player can act on at Tidewell share f: Rime map, Mk VI, tools, card steps, goals.
func _surface(f: float) -> Dictionary:
	Homeward.hud_override = f
	var got := Homeward.store_current(f)
	var steps: Array = []
	var goals: Array = []
	var chain: Dictionary = Economy.read_json("res://data/chains/tidewell.json")
	for s: Variant in chain.get("objectives", []):
		if s is Dictionary and str((s as Dictionary).get("type", "")) == "planet_pct" and f >= float(s["target"]) - 1e-9:
			steps.append(str(s["id"]))
	for g: Dictionary in chain.get("goals", []):
		if str(g.get("type", "")) == "planet_pct" and f >= float(g["target"]) - 1e-9:
			goals.append(str(g["id"]))
	return {
		"leave_ready": Homeward.leave_ready(TW),
		"rime_discovered": Homeward.discovered(RIME),
		"rime_charted": Homeward.charted(RIME, Homeward.pct_list()),
		"mk6_buildable": Homeward.drive_blocker() == "",
		"rime_reach_with_mk6": Homeward.reach_blocker(RIME, 6, Homeward.pct_list()) == "",
		"techs": Homeward.techs().duplicate(),
		"cap_ochre": snappedf(Homeward.cap_for(1), 0.001),
		"cap_verdance": snappedf(Homeward.cap_for(0), 0.001),
		"card_steps_done": steps,
		"goals_done": goals,
		"restored": got,
	}


func _trace(gate: float) -> Dictionary:
	if gate > 0.0:
		((Homeward.cfg()["planets"] as Array)[TW]["leave"] as Dictionary)["pct"] = gate
	_on_tidewell()
	var out := {}
	for f: float in [0.14, 0.15, 0.20, 0.25, 0.30, 0.35]:
		out[f] = _surface(f)
		gut.p("gate %.2f at %.2f: %s" % [Homeward.leave_pct(TW), f, JSON.stringify(out[f])])
	return out


## C264, pinned data: 15% opens Rime's chart and the Mk VI, 20% adds nothing, 25% the Tide Pump
## (raises Ochre's cap), 30% the optional goal. The tool is granted once.
func test_c264_actions_by_share_pinned() -> void:
	var t := _trace(0.0)
	assert_eq(Homeward.leave_pct(TW), 0.15, "pinned Tidewell gate")
	assert_false(t[0.14]["leave_ready"])
	assert_false(t[0.14]["mk6_buildable"], "Mk VI waits below 15%")
	assert_false(t[0.14]["rime_discovered"])
	for k: String in ["leave_ready", "rime_discovered", "rime_charted", "mk6_buildable", "rime_reach_with_mk6"]:
		assert_true(t[0.15][k], "15%: " + k)
	assert_true("tw_pct25" in t[0.15]["card_steps_done"], "the last card step (target 15%) completes at 15%")
	assert_eq(t[0.15]["techs"], [], "no tool at 15%")
	# 20%: nothing new at all on the pinned data.
	for k: String in t[0.20]:
		assert_eq(str(t[0.20][k]), str(t[0.15][k]), "20% adds nothing: " + k)
	assert_eq(t[0.25]["techs"], ["tide_pump"], "25%: the Tide Pump")
	assert_eq(t[0.25]["cap_ochre"], 0.9, "the Tide Pump lifts Ochre's cap from 75% to the next tool's 90%")
	assert_eq(t[0.20]["cap_ochre"], 0.75)
	assert_eq(t[0.30]["techs"], ["tide_pump"], "granted once")
	assert_true("tw_pct30" in t[0.30]["goals_done"], "30%: the optional goal (50K Salt, 300 Parts)")
	assert_false("tw_pct30" in t[0.25]["goals_done"])


## C264 with an isolated 35% leave gate (the local recovery gates, absent at the pinned base): the
## card's last story step still completes at 15% and says Rime opens there, while the map and the
## Mk VI wait until 35%. Discovery still comes at 15% (discover_at), so Rime shows but is shut.
func test_c264_actions_by_share_with_a_35_percent_gate_fixture() -> void:
	var t := _trace(0.35)
	assert_eq(Homeward.leave_pct(TW), 0.35)
	assert_true(t[0.15]["rime_discovered"], "Rime shows at 15% (discover_at 0.15 < gate)")
	for f: float in [0.15, 0.20, 0.25, 0.30]:
		assert_false(t[f]["leave_ready"], "%.2f below the fixture gate" % f)
		assert_false(t[f]["mk6_buildable"], "%.2f: Mk VI follows the leave gate, not requires_planet_pct 0.15" % f)
	assert_true(t[0.35]["leave_ready"])
	assert_true(t[0.35]["mk6_buildable"])
	# The mismatch an integration of a 35% gate must fix: tw_pct25 ("Clear the last few marked hexes
	# to open the way to Rime", target 0.15) is done at 15% while the way stays shut for 20 points.
	assert_true("tw_pct25" in t[0.15]["card_steps_done"])
	assert_false(t[0.15]["mk6_buildable"])
	assert_eq(t[0.25]["techs"], ["tide_pump"], "the tool stays at 25% under the fixture")


## C265: Rime's arrival kit is guarded by its world's own receipt: a repeat call grants nothing.
func test_c265_rime_kit_is_granted_once_per_world() -> void:
	_on_tidewell()
	GameState.currencies = {}
	Homeward.make_planet_world(RIME)
	CradleMode.profile.current = 3
	var kit := Homeward.apply_arrival(RIME)
	assert_eq(float(kit.get("cubes", 0)), 10000.0)
	assert_eq(GameState.get_currency("cubes").to_float(), 10000.0)
	assert_eq((GameState.flags.get("late_start_robots", []) as Array).size(), 7)
	assert_true(Homeward.apply_arrival(RIME).is_empty(), "a second arrival on the same world grants nothing")
	assert_eq(GameState.get_currency("cubes").to_float(), 10000.0)
	assert_eq(GameState.get_currency("parts").to_float(), 1000.0)
	assert_eq((GameState.flags.get("late_start_robots", []) as Array).size(), 7, "no second kit crew")
