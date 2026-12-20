extends GutTest
## O063 · Tidewell exit -> Rime chart -> actual launch. Separates the chart notification (Tidewell's
## exit beat: WREN's leave toast "The harbour can manage now. We have the chart for Rime.", the home
## meters) from launch readiness (Mk VI drive, Salt and Parts, SystemMap.launch_blocker) on the real
## production predicates: HomewardDirector.record_survey / _pump / _exit_beat, Homeward.charted /
## discovered / drive_blocker / buy_drive / travel_to_planet, SystemMap.launch_blocker,
## Objectives._onward_flight, StoryArc.given / meter. The profile stays in memory (persist off).
## Fixture: the Tidewell survey share is set with Homeward.hud_override (no globe is built).

const TIDE := 2
const RIME := 3
const LEAVE_LINE := "The harbour can manage now. We have the chart for Rime."

var _keep: Array
var _profile: Dictionary
var _save: Dictionary
var _slot: int
var _said: Array[String] = []


class StoryBag extends Node:
	var wren: Wren
	var doc_view: Node
	var goals: Goals
	var field: Dictionary
	var objectives: Objectives
	var orbit: SliceOrbit
	var launching := false


func _listen(t: String, _kind: String) -> void:
	_said.append(t)


func before_each() -> void:
	_keep = [CradleMode.persist, Homeward.hud_override, Subtitles.current, GameState._income_log.duplicate(), PlanetCfg.current]
	_profile = CradleMode.profile.duplicate(true)
	_save = GameState.to_dict()
	_slot = SaveManager.slot
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState._income_log = []
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	Homeward.hud_override = -1.0
	Subtitles.current = null
	_said.clear()
	EventBus.toast.connect(_listen)


func after_each() -> void:
	EventBus.toast.disconnect(_listen)
	CradleMode.profile = _profile
	GameState.from_dict(_save)
	SaveManager.slot = _slot
	CradleMode.persist = _keep[0]
	Homeward.hud_override = _keep[1]
	Subtitles.current = _keep[2]
	GameState._income_log = _keep[3]
	PlanetCfg.current = _keep[4]


## Verdance (world 0), Ochre and Tidewell visited, Mk V owned, both earlier exit beats played.
## Lumi stands on Tidewell with the given live survey share and an empty Salt wallet.
func _at_tidewell(share: float) -> void:
	Homeward.make_planet_world(1)
	Homeward.make_planet_world(TIDE)
	CradleMode.profile["current"] = Homeward.world_of(TIDE)
	CradleMode.apply_current()
	PlanetCfg.current = "tidewell"
	Homeward.state()["drive"] = 5
	(Homeward.state()["pct"] as Dictionary)["verdance"] = 0.15
	(Homeward.state()["pct"] as Dictionary)["ochre"] = 0.15
	Homeward.mark_beat(StoryArc.exit_beat(0))
	Homeward.mark_beat(StoryArc.exit_beat(1))
	Homeward.hud_override = share


func _director(launching: bool = false) -> HomewardDirector:
	var bag: StoryBag = autofree(StoryBag.new())
	bag.wren = autofree(Wren.new())
	bag.launching = launching
	var d: HomewardDirector = autofree(HomewardDirector.new())
	d.world = bag
	return d


func _fund(cubes: float, parts: float) -> void:
	GameState.currencies = {"cubes": BigNum.from_float(cubes), "parts": BigNum.from_float(parts)}


func _cash() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func _heard_chart() -> bool:
	return tr(LEAVE_LINE) in _said


func test_rime_launch_data_is_what_the_trace_assumes() -> void:
	assert_eq(str(Homeward.planet_def(TIDE)["id"]), "tidewell")
	assert_eq(str(Homeward.planet_def(RIME)["id"]), "rime")
	assert_almost_eq(Homeward.leave_pct(TIDE), 0.15, 1e-9, "Tidewell leave gate")
	assert_eq(str(Homeward.leave_def(TIDE)["toast"]), LEAVE_LINE)
	assert_eq(int(Homeward.planet_def(RIME)["nav"]), 6, "Rime needs Mk VI")
	assert_true(Homeward.planet_open(RIME), "Rime is open on this base")
	var d6 := Homeward.drive_def(6)
	assert_eq(d6.get("requires_planet_pct"), [2.0, 0.15])
	assert_eq(d6.get("cost"), {"cubes": 1200000.0, "parts": 500.0})


## Main path. One survey below the gate: nothing. At the gate: the chart beat plays (toast + meters)
## while launch is still refused for the drive. One Salt short: refused, nothing spent. Exact price:
## bought, the card says Fly to Rime, the map clears, and the flight creates Rime's world.
func test_chart_beat_and_launch_readiness_are_separate_steps() -> void:
	_at_tidewell(0.1499)
	var d := _director()
	d.record_survey(0.1499)
	assert_false(Homeward.leave_ready(TIDE))
	assert_false(Homeward.charted(RIME, Homeward.pct_list()))
	assert_false(Homeward.discovered(RIME))
	assert_eq(SystemMap.launch_blocker(null, RIME), tr("Not discovered yet"))
	assert_ne(Homeward.drive_blocker(), "", "Mk VI waits for the Tidewell gate")
	assert_false(_heard_chart(), "no chart line below the gate")
	assert_false(Homeward.beat_done(StoryArc.exit_beat(TIDE)))
	var before := StoryArc.meter()

	Homeward.hud_override = 0.15
	d.record_survey(0.15)
	assert_true(_heard_chart(), "the chart notification plays at the gate: %s" % str(_said))
	assert_true(Homeward.beat_done(StoryArc.exit_beat(TIDE)))
	assert_eq(StoryArc.meter(), before + StoryArc.gives(TIDE), "Tidewell's fuel and power are in")
	assert_true(Homeward.charted(RIME, Homeward.pct_list()))
	assert_true(Homeward.discovered(RIME))
	# Charted is not launchable: the drive is the separate, priced step.
	var need_drive := tr("Needs the %s drive") % tr(str(Homeward.drive_def(6)["name"]))
	assert_eq(SystemMap.launch_blocker(null, RIME), need_drive)
	assert_true(Objectives._onward_flight().is_empty(), "no 'Fly to Rime' card before the drive")
	assert_ne(Homeward.drive_blocker(), "", "an empty Salt wallet cannot buy Mk VI")
	_fund(1199999.0, 500.0)
	assert_ne(Homeward.drive_blocker(), "")
	assert_false(Homeward.buy_drive())
	assert_eq(_cash(), Vector2(1199999.0, 500.0), "a refusal spends nothing")
	_fund(1200000.0, 499.0)
	assert_false(Homeward.buy_drive(), "one Part short")
	_fund(1200000.0, 500.0)
	assert_eq(Homeward.drive_blocker(), "")
	assert_true(Homeward.buy_drive())
	assert_eq(_cash(), Vector2.ZERO, "exactly 1,200,000 Salt and 500 Parts deducted")
	assert_eq(Homeward.drive(), 6)
	assert_eq(SystemMap.launch_blocker(null, RIME), "", "launch ready once the drive is in")
	var card := Objectives._onward_flight()
	assert_eq(int(card.get("_onward", -1)), RIME)
	assert_eq(str(card.get("text", "")), tr("Fly to %s") % Homeward.planet_name(RIME))
	assert_true(Homeward.first_launch_allowed(RIME))
	# The actual hand-off after lift-off (no scene change without a tree).
	_said.clear()
	assert_true(Homeward.travel_to_planet(RIME, null))
	assert_eq(Homeward.current_planet(), RIME)
	assert_gt(Homeward.world_of(RIME), -1)
	assert_eq(int(GameState.flags.get("home_arrived_planet", -1)), RIME)
	assert_true(bool(GameState.flags.get("arrived_from_rocket", false)))
	assert_eq(Homeward.drive(), 6, "the drive stays with the profile")
	assert_true(StoryArc.given(TIDE), "Tidewell's gift survives the flight")


## Reported: the launch API's last gate trusts the UI. Off the first Verdance route,
## first_launch_allowed (the only check in OrbitSites.launch_planet and travel_to_planet) ignores
## the drive and chart. Every shipped caller checks SystemMap.launch_blocker first; dev hooks do not.
func test_first_launch_allowed_does_not_recheck_the_drive_off_verdance() -> void:
	_at_tidewell(0.0)
	assert_ne(SystemMap.launch_blocker(null, RIME), "", "the map refuses Rime at 0% with Mk V")
	assert_true(Homeward.first_launch_allowed(RIME), "the hand-off check does not")


## D1. The chart beat is queued at boarding (OrbitSites._begin_launch records the last cells while
## "launching" is already set, so _pump waits) and dies with the scene. On the next planet nothing
## replays it, yet Rime is charted, the Mk VI sells and the map clears: Lumi can launch to Rime with
## no chart notification and without Tidewell's fuel and power. Back on Tidewell after Rime the stale
## "We have the chart for Rime" plays.
func test_d1_chart_beat_lost_at_boarding_while_rime_still_launches() -> void:
	_at_tidewell(0.149)
	var boarding := _director(true)
	Homeward.hud_override = 0.15
	boarding.record_survey(0.15)  # the pad checkpoint as the ascent starts
	assert_true(Homeward.stored_pct(TIDE) >= 0.15, "the boarding survey stored the gate")
	assert_false(_heard_chart(), "WREN is held while launching")
	assert_true("exit" in boarding._queue, "the beat waits in memory only")
	# The scene changes: the director and its queue are gone. Lumi lands on Verdance.
	CradleMode.profile["current"] = Homeward.world_of(0)
	CradleMode.apply_current()
	PlanetCfg.current = "verdance"
	Homeward.hud_override = 0.15
	_fund(1200000.0, 500.0)
	var home := _director()
	home.record_survey(0.15)
	for i: int in 3:
		home._pump()
	var owed := not Homeward.beat_done(StoryArc.exit_beat(TIDE))
	var silent := not _heard_chart()
	assert_true(Homeward.charted(RIME, Homeward.pct_list()), "Rime is charted from the stored share")
	assert_true(Homeward.discovered(RIME))
	assert_eq(Homeward.drive_blocker(), "", "Mk VI sells on Verdance")
	assert_true(Homeward.buy_drive())
	assert_eq(SystemMap.launch_blocker(null, RIME), "", "Rime launches from Verdance")
	# On base 6762a034 both of these hold (defect); with the O063 diff the beat plays on Verdance.
	if owed and silent:
		gut.p("[o063] D1 reproduced: Rime launch ready, Tidewell exit beat never played, meter %s" % StoryArc.meter_text())
		assert_false(StoryArc.given(TIDE), "Tidewell's fuel and power are missing at launch")
	else:
		gut.p("[o063] D1 fixed: the owed Tidewell exit played on Verdance: %s" % str(_said))
		assert_true(_heard_chart())
		assert_true(StoryArc.given(TIDE))
	var fixed := not (owed and silent)
	assert_true(Homeward.travel_to_planet(RIME, null))
	# Later: back to Tidewell (world record exists; the slot load is skipped in memory).
	_said.clear()
	CradleMode.profile["current"] = Homeward.world_of(TIDE)
	CradleMode.apply_current()
	PlanetCfg.current = "tidewell"
	Homeward.hud_override = 0.15
	var later := _director()
	later.record_survey(0.15)
	assert_true(StoryArc.given(TIDE), "the meters catch up eventually")
	if fixed:
		assert_false(_heard_chart(), "no second chart line after Rime")
	else:
		assert_true(_heard_chart(), "stale: 'We have the chart for Rime' after Rime was visited: %s" % str(_said))
	assert_gt(Homeward.world_of(RIME), -1)


## D1 variant without the launch race: Lumi left Tidewell below the gate and its crews' away work
## (planet_clean = save share + RemoteProgress estimate) crosses it. Fixture: the remote world's
## estimate is modelled by raising the stored share while Lumi stands on Verdance; the predicates
## read the same clean_share either way.
func test_d1_remote_gate_opens_launch_without_the_chart_beat() -> void:
	_at_tidewell(0.14)
	_director().record_survey(0.14)
	CradleMode.profile["current"] = Homeward.world_of(0)
	CradleMode.apply_current()
	PlanetCfg.current = "verdance"
	Homeward.hud_override = 0.15
	(Homeward.state()["pct"] as Dictionary)["tidewell"] = 0.15
	var d := _director()
	d.record_survey(0.15)
	for i: int in 3:
		d._pump()
	_fund(1200000.0, 500.0)
	assert_true(Homeward.buy_drive())
	assert_eq(SystemMap.launch_blocker(null, RIME), "")
	gut.p("[o063] remote gate: chart heard=%s, Tidewell given=%s, meter %s" % [_heard_chart(), StoryArc.given(TIDE), StoryArc.meter_text()])
	assert_eq(_heard_chart(), StoryArc.given(TIDE), "the meters and the chart line travel together")
	if not _heard_chart():
		gut.p("[o063] D1 (remote) reproduced: Rime launch ready from Verdance, no chart beat")
