extends GutTest
## Later planets use the same optional line, with live activities from the nearest base.
## No scene build or elapsed clock. Use the actual cards, placements, race gates and job records.

const Asides := preload("res://story/asides.gd")
const RimeJobs := preload("res://planet/planets/rime/jobs/rime_jobs.gd")
const Beds := preload("res://planet/planets/rime/jobs/beds.gd")
const TideFavours := preload("res://planet/planets/tidewell/fun_favours.gd")
const RimeFavours := preload("res://planet/planets/rime/fun/favours.gd")
const AnvilFavours := preload("res://planet/planets/anvil/fun/favours.gd")
const WORLDS := ["ochre", "tidewell", "rime", "anvil"]


class Yard extends Node3D:
	var patch: Patch
	var field: SphereField
	var objectives: Objectives
	var orbit: SliceOrbit
	var music: MusicHooks


class Boards extends Races:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


class QuietMusic extends MusicHooks:
	func _ready() -> void:
		set_process(false)

	func _exit_tree() -> void:
		pass


class Discs extends CdFinds:
	func _ready() -> void:
		set_process(false)


class Evening extends TownEvenings:
	var interrupted := false

	func _planet_moment() -> bool:
		return interrupted


class Sea extends "res://planet/planets/tidewell/fun.gd":
	func _ready() -> void:
		set_process(false)


class Works extends AnvilFun:
	func _ready() -> void:
		set_process(false)


class Mail extends Node:
	var ready_ := true
	var boat := {"aboard": false}
	var delivered := 0

	func leg_now() -> int:
		return delivered

	func legs() -> int:
		return 3


class Host extends Node3D:
	var title := ""

	func aside() -> String:
		return title


var _was: Array
var _world: Yard
var _frame: HubFrame
var _purpose: HubPurpose
var _aside: Asides
var _goal: Dictionary
var _was_away: bool


func before_each() -> void:
	_was_away = InputGuard.away
	InputGuard.away = false
	_was = [GameState.flags, GameState.stats, GameState.orbit, PlanetCfg.current, Tunes.file_override, WindStorm.live, GameState.currencies]
	WindStorm.live = null
	GameState.flags = {"songs": {"first_cd": true, "found": []}}
	GameState.stats = {}
	GameState.orbit = {}
	Tunes.file_override = {}
	for song: Dictionary in Tunes.songs():
		Tunes.file_override[song["id"]] = true
	_aside = Asides.new()
	_world = Yard.new()
	add_child_autofree(_world)
	_world.patch = autofree(Patch.new())
	_world.objectives = autofree(Objectives.new())
	_world.objectives.chain = [{"id": "last"}]
	_world.objectives.step = 1
	_world.orbit = autofree(SliceOrbit.new())
	_world.orbit.sites = autofree(OrbitSites.new())
	_purpose = autofree(HubPurpose.new())
	_world.orbit.sites.purpose = _purpose
	var grid := SphereGrid.for_freq(4, 10.0)
	_world.field = SphereField.new(grid, SphereTerrain.new(grid, 17), SphereCells.new(grid.cell_count()), 17)
	_world.field.hex_hub[1] = 0
	_world.field.hex_water[1] = 0
	_world.field.hex_clean[1] = 1
	_frame = HubFrame.new()
	_frame.name = "HubFrame"
	_frame.set_process(false)
	_world.add_child(_frame)
	_world.orbit.hub_frame = _frame


func after_each() -> void:
	InputGuard.away = _was_away
	GameState.flags = _was[0]
	GameState.stats = _was[1]
	GameState.orbit = _was[2]
	PlanetCfg.current = _was[3]
	Tunes.file_override = _was[4]
	WindStorm.live = _was[5]
	GameState.currencies = _was[6]


func _visit(planet: String, site: int) -> void:
	PlanetCfg.current = planet
	_frame.hub = site
	_purpose.planet = planet
	_purpose.site = site
	HubPlan.state(site)["woken"] = true
	_goal = {}
	for d: Dictionary in PlanetSteps.goals([], planet):
		if d.get("type") == "planet_pct":
			_goal = d
			break
	assert_false(_goal.is_empty(), planet)


func _line() -> String:
	return _aside.line(_goal, _world)


func _prop(parent: Node, label: String = "") -> Node3D:
	var node := Node3D.new()
	if label != "":
		node.name = label
	parent.add_child(node)
	return node


func _place(d: Dictionary, finds: Treasures) -> Dictionary:
	finds.name = "CrewFinds" if finds is CrewFinds else "Treasures"
	finds.world = _world
	finds.planet = PlanetCfg.current
	finds.hub_index = _frame.hub
	finds.set_process(false)
	_frame.add_child(finds)
	var e := {"def": d, "id": d["id"], "node": _prop(finds), "hex": 1}
	finds.placed.append(e)
	return e


func test_only_the_real_percentage_cards_get_a_revealed_local_find(planet: String = use_parameters(WORLDS)) -> void:
	var d: Dictionary = Treasures.list(planet)[1]
	_visit(planet, int(d["site"]))
	var e := _place(d, Treasures.new())
	var title := tr(str(d["name"]))
	_world.field.hex_clean[1] = 0
	assert_eq(_line(), "", "still buried despite a visible prop")
	_world.field.hex_clean[1] = 1
	(e["node"] as Node3D).hide()
	assert_eq(_line(), "", "waiting for the reveal")
	(e["node"] as Node3D).show()
	for card: Dictionary in PlanetSteps.objectives([], planet) + PlanetSteps.goals([], planet):
		var line := _aside.line(card, _world)
		if card.get("type") == "planet_pct":
			assert_string_contains(line, title, str(card["id"]))
			assert_string_contains(line, HubPlan.hub_name(planet, _frame.hub))
		else:
			assert_eq(line, "", str(card.get("id", "")))
	e["taken"] = true
	assert_eq(_line(), "", "same poll as pickup")
	e["taken"] = false
	GameState.flags["treasures"] = [d["id"]]
	assert_eq(_line(), "", "loaded collection with an old prop")
	GameState.flags["treasures"] = []
	(e["node"] as Node3D).free()
	assert_eq(_line(), "", "removed before the host's next refresh")


func test_the_disc_really_lies_here_and_has_not_been_claimed(planet: String = use_parameters(WORLDS)) -> void:
	var discs := Treasures.cds(planet)
	assert_false(discs.is_empty(), planet)
	var d: Dictionary = discs[0]
	_visit(planet, int(d["site"]))
	assert_eq(_line(), "", "a slot alone is not a disc")
	_place(d, Treasures.new())
	GameState.flags["songs"]["first_cd"] = false
	assert_eq(_line(), "", "first CD still owed")
	GameState.flags["songs"]["first_cd"] = true
	assert_string_contains(_line(), Tunes.title(d["cd"]))
	_frame.hub = 0
	assert_eq(_line(), "", "a switch before the old props go")
	_frame.hub = int(d["site"])
	GameState.flags["songs"]["found"] = [d["cd"]]
	assert_eq(_line(), "")


func test_a_crew_find_and_a_rubble_disc_take_turns_only_while_both_are_here() -> void:
	_visit("rime", 1)
	var d: Dictionary = Treasures.crew("rime")[0]
	_place(d, CrewFinds.new())
	_world.music = QuietMusic.new()
	_world.add_child(_world.music)
	var discs := Discs.new()
	discs.name = "CdFinds"
	discs.world = _world
	_world.music.add_child(discs)
	var song := "aurora_drift"
	var spot := {"planet": "rime", "hub": 1.0, "hex": 1.0}
	Tunes.st()["pending"] = {song: spot}
	assert_string_contains(_line(), tr(d["name"]))
	discs._discs[song] = _prop(discs)
	assert_string_contains(Asides._later(_goal, _world, "rime", 0), tr(d["name"]))
	assert_string_contains(Asides._later(_goal, _world, "rime", 1), Tunes.title(song))
	GameState.stats["time_played"] = Asides.TURN_S - 1.0
	assert_string_contains(_line(), tr(d["name"]))
	assert_string_contains(_line(), tr(d["name"]))  # paused at the same play time
	InputGuard.away = true
	GameState.stats["time_played"] = 2.0 * Asides.TURN_S - 1.0
	assert_eq(_line(), "")
	InputGuard.away = false
	assert_string_contains(_line(), tr(d["name"]))
	GameState.stats["time_played"] = 2.0 * Asides.TURN_S
	assert_string_contains(_line(), Tunes.title(song))
	GameState.flags["treasures"] = [d["id"]]
	assert_string_contains(_line(), Tunes.title(song))
	spot["hub"] = 2.0
	assert_eq(_line(), "", "a still-loaded disc belongs to another base")
	spot["hub"] = 1.0
	Tunes.st()["pending"] = {}
	assert_eq(_line(), "", "collected loose disc")


func test_only_an_unfinished_evening_that_can_be_joined(planet: String = use_parameters(WORLDS)) -> void:
	var e := Evening.new()
	for entry: Dictionary in HubPlan.entries(planet):
		e.hub_index = int(entry["site"])
		e.def = TownEvenings.town(e.hub_index, planet)
		if not e.def.is_empty():
			break
	assert_false(e.def.is_empty(), planet)
	_visit(planet, e.hub_index)
	e.world = _world
	e.planet = planet
	e.name = "TownEvenings"
	e.set_process(false)
	_frame.add_child(e)
	TownEvenings.note(e.hub_index, 0.5, planet)
	assert_true(TownEvenings.waiting(e.hub_index))
	assert_eq(_line(), "", "due but not yet standing")
	e.party = _prop(e)
	e._anchor = _prop(e.party)
	assert_string_contains(_line(), tr(e.def["prompt"]).trim_prefix("E ").strip_edges())
	var storm: WindStorm = autofree(WindStorm.new())
	storm.weather = autofree(PlanetWeather.new())
	WindStorm.live = storm
	storm.weather.coming = "sand_drift"
	assert_eq(_line(), "", "a storm is on the way")
	storm.weather.coming = ""
	e.interrupted = true
	assert_eq(_line(), "")
	e.interrupted = false
	e.dance_t = 0.0
	assert_eq(_line(), "", "already joining in")
	e.dance_t = -1.0
	TownEvenings.state(e.hub_index)["done"] = true
	assert_eq(_line(), "", "the decoration can still be there")


func _board(id: String) -> Boards:
	var races := Boards.new()
	races.name = "Races"
	races.world = _world
	races.planet = PlanetCfg.current
	_world.add_child(races)
	for def: Dictionary in Races.all():
		if def["id"] == id:
			races.defs.append(def.duplicate(true))
			break
	assert_eq(races.defs.size(), 1, id)
	races._cells[id] = [1]
	races._stands[id] = _prop(races)
	_prop(races._stands[id], "Board")
	return races


func test_the_nearest_base_then_an_open_clear_race_and_no_stale_line() -> void:
	_visit("ochre", 1)
	var host := Host.new()
	host.name = "PlanetHub"
	_frame.add_child(host)
	var races := _board("oc_chase")
	assert_eq(_line(), "", "race base asleep")
	HubPlan.state(2)["woken"] = true
	_world.field.hex_clean[1] = 0
	assert_eq(_line(), "", "blocked course")
	_world.field.hex_clean[1] = 1
	assert_string_contains(_line(), tr("Sandstorm Run"))
	assert_string_contains(_line(), HubPlan.hub_name("ochre", 2))
	host.title = tr("A favour for the crew")
	assert_string_contains(_line(), HubPlan.hub_name("ochre", 1))
	assert_string_contains(_line(), host.title)
	var film := _prop(_world)
	film.add_to_group(StoryScene.FILMS)
	assert_eq(_line(), "", "the film wins immediately")
	film.free()
	races.run = {"id": "oc_chase"}
	assert_eq(_line(), "")
	races.run.clear()
	races._result_t = 1.0
	assert_eq(_line(), "")
	races._result_t = 0.0
	for key: String in ["_launch_work", "_survey_stop", "_visit", "_yard_clean"]:
		var job := _goal.duplicate()
		job[key] = true
		assert_eq(_aside.line(job, _world), "", key)
	host.title = ""
	assert_string_contains(_line(), tr("Sandstorm Run"))
	Races.saved("oc_chase")["won"] = true
	assert_eq(_line(), "")


func test_tidewell_races_require_delivered_mail_and_the_boat() -> void:
	_visit("tidewell", 0)
	var mail := Mail.new()
	mail.name = "MailRun"
	_world.add_child(mail)
	_board("tw_arches")
	_world.patch.set_meta("aboard", true)
	assert_eq(_line(), "")
	mail.delivered = mail.legs()
	assert_eq(_line(), "")
	mail.boat["aboard"] = true
	assert_string_contains(_line(), tr("Stone Arch Run"))
	_world.patch.remove_meta("aboard")
	assert_eq(_line(), "")


func test_tidewell_needs_the_answered_harbour_and_this_islands_board() -> void:
	_visit("tidewell", 6)
	var fun := Sea.new()
	fun.world = _world
	fun.lumi = _world.patch
	fun.purpose = _purpose
	fun._site = 6
	_world.add_child(fun)
	var part := TideFavours.new()
	part.name = "Favours"
	part.id = "favours"
	part.fun = fun
	fun.add_child(part)
	part._board = _prop(part)
	assert_eq(_line(), "")
	GameState.flags["tw_harbour_answered"] = true
	assert_string_contains(_line(), tr("A favour for the crew"))
	part._play = TideFavours.Play.new()
	part.add_child(part._play)
	part._play._load = _prop(part)
	assert_eq(_line(), "", "carrying a favour on the island")
	part._play.drop()
	fun._site = 1
	assert_eq(_line(), "", "the island changed between polls")
	fun._site = 6
	part.state_of("bottles")["done"] = true
	assert_eq(_line(), "")


func test_rime_needs_the_last_chapter_and_the_pennant() -> void:
	_visit("rime", 1)
	var part := RimeFavours.new()
	part.setup("favours", {}, null)
	_prop(_world, "RimeFun").add_child(part)
	part.set_process(false)
	part.open_in(_world)
	part._site = 1
	part._key = part._at(1)
	assert_eq(_line(), "")
	for i: int in 4:
		part._anchors.append(_prop(part))
	_world.objectives.step = 0
	assert_eq(_line(), "")
	_world.objectives.step = 1
	assert_string_contains(_line(), tr("A favour for the crew"))
	part._load = _prop(part)
	assert_eq(_line(), "", "already carrying the job")
	part._drop()
	part.state[part._key] = {"done": true}
	assert_eq(_line(), "")


func test_anvil_needs_the_home_light_and_a_standing_bench() -> void:
	_visit("anvil", 4)
	var fun := Works.new()
	fun.name = "AnvilFun"
	fun.world = _world
	fun.site = _frame.hub
	fun.purpose = _purpose
	_purpose.sm = autofree(SiteManager.new())
	_purpose.sm.prefabs.resize(fun.site + 1)
	var base: SitePrefab = autofree(SitePrefab.new())
	_purpose.sm.prefabs[fun.site] = base
	base.is_built = true
	_world.add_child(fun)
	var part := AnvilFavours.new()
	part.fun = fun
	part.world = _world
	fun.parts["favours"] = part
	fun.add_child(part)
	part.bench = _prop(part)
	assert_eq(_line(), "")
	GameState.stats["anvil_light_lit"] = 1
	assert_string_contains(_line(), tr("A favour for the crew"))
	base.is_built = false
	assert_eq(_line(), "")
	base.is_built = true
	AnvilFavours.record(4)["done"] = true
	assert_eq(_line(), "")


func test_verdance_polls_in_play_seconds_and_drops_a_hidden_gap_between_polls() -> void:
	PlanetCfg.current = "verdance"
	_goal = {"id": "pct_17"}
	_line()
	assert_eq(_aside._at, 0)
	GameState.stats["time_played"] = 1.0
	_line()
	assert_eq(_aside._at, 0)
	GameState.stats["time_played"] = 2.0
	_line()
	assert_eq(_aside._at, Asides.LOOK_MS)
	var epoch := InputGuard.focus_epoch
	InputGuard.focus_epoch += 1
	GameState.stats["time_played"] = 2.0 + Asides.TURN_S
	_line()
	InputGuard.focus_epoch = epoch
	assert_eq(_aside._at, Asides.LOOK_MS, "the card wasn't polled while away")


## A remote town stays in the site plan even while its prefab is unloaded.
func _plan(planet: String) -> void:
	var sm: SiteManager = autofree(SiteManager.new())
	sm.planet_id = planet
	for i: int in HubPlan.entries(planet).size():
		sm.sites.append({"cell": i})
	_world.orbit.sites.sm = sm
	_purpose.sm = sm


func _expected(planet: String, site: int) -> String:
	return tr("Optional: %s at %s") % [tr("A favour for the crew"), HubPlan.hub_name(planet, site)]


func test_distant_favour_waits_for_the_story_and_local_card_and_rechecks_completion() -> void:
	_visit("ochre", 1)
	_plan("ochre")
	HubPlan.state(2)["woken"] = true
	HubPlan.state(3)["woken"] = true
	GameState.flags["ochre_favour_2"] = [0, 0, 0, 0]
	_world.objectives.step = 0
	assert_eq(_line(), "", "a percentage story step is still story")
	_world.objectives.step = 1
	_goal["_home_route"] = true
	assert_eq(_line(), "", "a route takes priority too")
	_goal.erase("_home_route")
	var host := Host.new()
	host.name = "PlanetHub"
	_frame.add_child(host)
	host.title = tr("A favour for the crew")
	assert_eq(_line(), _expected("ochre", 1), "this yard first")
	host.title = ""
	host.add_to_group(&"town_favour_busy")
	assert_eq(_line(), "", "already working")
	host.remove_from_group(&"town_favour_busy")
	var before := GameState.flags.duplicate(true)
	assert_eq(_line(), _expected("ochre", 3), "the mugs at site 2 are finished")
	assert_eq_deep(GameState.flags, before)  # looking must not start the other job
	GameState.flags["ochre_favour_3"] = [3, 3, 3, 3]
	HubPlan.state(4)["woken"] = true
	assert_eq(_line(), "", "drop the old note without immediately naming another")


func test_distant_favour_has_one_short_turn_per_ten_foreground_minutes() -> void:
	_visit("ochre", 0)
	_plan("ochre")
	HubPlan.state(2)["woken"] = true
	assert_eq(_line(), _expected("ochre", 2))
	GameState.stats["time_played"] = 19.999
	assert_eq(_line(), _expected("ochre", 2))
	GameState.stats["time_played"] = 20.0
	assert_eq(_line(), "")
	InputGuard.away = true
	GameState.stats["time_played"] = 80.0
	assert_eq(_line(), "")
	InputGuard.away = false
	assert_eq(_line(), "")
	GameState.stats["time_played"] = 659.999
	assert_eq(_line(), "", "one millisecond too soon")
	GameState.stats["time_played"] = 660.0
	assert_eq(_line(), _expected("ochre", 2))
	_frame.hub = 2
	assert_eq(_line(), "", "that base is here now")
	_frame.hub = 0
	assert_eq(_line(), "", "interrupting a hint doesn't reset the cooldown")


func test_a_favour_needs_a_real_woken_yard_on_this_planet() -> void:
	_visit("ochre", 0)
	_plan("ochre")
	assert_eq(_line(), "", "all other bases asleep")
	HubPlan.state(7)["woken"] = true
	_purpose.sm.sites.pop_back()
	GameState.stats["time_played"] = 2.0
	assert_eq(_line(), "", "a stale wake without that site in the plan")
	_purpose.sm.sites.append({"cell": 7})
	GameState.stats["time_played"] = 4.0
	assert_eq(_line(), _expected("ochre", 7))


func test_a_distant_tidewell_note_follows_the_call_and_does_not_start_a_new_one() -> void:
	_visit("tidewell", 0)
	_plan("tidewell")
	var fun := Sea.new()
	fun.world = _world
	fun.lumi = _world.patch
	fun.purpose = _purpose
	fun._site = 0
	_world.add_child(fun)
	var part := TideFavours.new()
	part.name = "Favours"
	part.id = "favours"
	part.fun = fun
	fun.add_child(part)
	HubPlan.state(1)["woken"] = true
	HubPlan.state(6)["woken"] = true
	assert_eq(_line(), "", "no calls before the harbour answers")
	GameState.flags["tw_harbour_answered"] = true
	part._open("bottles")
	var before := GameState.flags.duplicate(true)
	assert_eq(_line(), _expected("tidewell", 6), "bottles before the nearer unasked sign")
	assert_eq_deep(GameState.flags, before)
	part.state_of("bottles")["done"] = true
	assert_eq(_line(), "")


func test_distant_rime_note_uses_the_live_table() -> void:
	_visit("rime", 0)
	_plan("rime")
	HubPlan.state(3)["woken"] = true
	var part := RimeFavours.new()
	part.setup("favours", {}, null)
	_prop(_world, "RimeFun").add_child(part)
	part.set_process(false)
	part.open_in(_world)
	assert_eq(_line(), _expected("rime", 3))
	part.state["lamps"] = {"done": true}
	assert_eq(_line(), "")


func test_distant_anvil_bench_waits_for_the_light() -> void:
	_visit("anvil", 0)
	_plan("anvil")
	HubPlan.state(4)["woken"] = true
	var fun := Works.new()
	fun.name = "AnvilFun"
	fun.world = _world
	fun.site = 0
	fun.purpose = _purpose
	_world.add_child(fun)
	var part := AnvilFavours.new()
	part.fun = fun
	part.world = _world
	fun.parts["favours"] = part
	fun.add_child(part)
	assert_eq(_line(), "")
	GameState.stats["anvil_light_lit"] = 1
	assert_eq(_line(), _expected("anvil", 4))
	AnvilFavours.record(4)["done"] = true
	assert_eq(_line(), "")


func test_verdance_has_a_distant_favour_after_the_games() -> void:
	PlanetCfg.current = "verdance"
	_frame.hub = 0
	_plan("verdance")
	_goal = {"id": "pct_17", "type": "planet_pct"}
	HubPlan.state(2)["woken"] = true
	assert_eq(_line(), _expected("verdance", 2))
	GameState.flags["verdance_favours"] = {"vf_piano": {"done": true}}
	assert_eq(_line(), "")


## The board stays on the home pad while Lumi visits a different yard.
func _drawing(planet: String) -> LateWorks:
	_visit(planet, 1)
	_plan(planet)
	var late := LateWorks.new()
	late.name = "LateWorks"
	late.world = _world
	_world.add_child(late)
	late.set_process(false)
	var first: Dictionary = LateWorks.defs(planet)[0]
	var id := str(first["id"])
	late.works[id] = {"def": first}
	late._boards[id] = _prop(late)
	GameState.flags[LateWorks.OPEN] = true
	GameState.flags[LateWorks.FLAG] = {"ice_run": 1} if planet == "rime" else {}
	GameState.currencies = {"cubes": BigNum.from_float(float(LateWorks.cost(id)["cubes"]))}
	return late


func test_first_project_only_at_the_real_price_and_before_stage_one(planet: String = use_parameters(WORLDS)) -> void:
	_drawing(planet)
	var first: Dictionary = LateWorks.defs(planet)[0]
	var id := str(first["id"])
	var amount := float(LateWorks.cost(id)["cubes"])
	var before := GameState.flags.duplicate(true)
	GameState.currencies["cubes"] = BigNum.from_float(amount - 1.0)
	assert_eq(_line(), "", "one short")
	GameState.currencies["cubes"] = BigNum.from_float(amount)
	GameState.stats["time_played"] = 2.0
	var build: String = tr("Build %s") % tr(first["name"])
	assert_eq(_line(), tr("Optional: %s at %s") % [build, HubPlan.hub_name(planet, 0)], planet)
	assert_eq_deep(GameState.flags, before)
	assert_true(GameState.can_afford_all(LateWorks.cost(id)), "still payable")
	GameState.currencies["cubes"] = BigNum.from_float(1.0e15)
	LateWorks.state()[id] = 1
	assert_eq(_line(), "", "bought during the hint, second stage affordable")
	_aside = Asides.new()
	assert_eq(_line(), "", "continue with stage one already built")


func test_rime_ice_run_does_not_hide_the_wheel_and_spending_retires_the_line() -> void:
	_drawing("rime")
	assert_eq(LateWorks.stage("ice_run"), 1, "the last chapter already built it")
	assert_string_contains(_line(), tr("The Winter Wheel"))
	GameState.currencies["cubes"] = BigNum.zero()
	assert_eq(_line(), "", "the wallet changed between polls")


func test_no_project_before_the_boards_open_or_during_a_purchase_film() -> void:
	var late := _drawing("tidewell")
	GameState.flags.erase(LateWorks.OPEN)
	GameState.flags.erase(LateWorks.FLAG)
	var before := GameState.flags.duplicate(true)
	assert_eq(_line(), "", "a stale board cannot open the works")
	assert_eq_deep(GameState.flags, before)
	GameState.flags[LateWorks.FLAG] = {}
	GameState.flags[LateWorks.OPEN] = true
	late._films.append({"id": "reef_hall", "stage": 1})
	assert_eq(_line(), "", "another purchase queued")
	late._films.clear()
	late.filming = true
	assert_eq(_line(), "")
	late.filming = false
	GameState.stats["time_played"] = 2.0
	assert_string_contains(_line(), tr("The Rain Tree"))


func test_project_takes_one_quiet_turn_then_a_distant_favour_can_return() -> void:
	var late := _drawing("ochre")
	_world.objectives.step = 0
	assert_eq(_line(), "", "still in the story")
	_world.objectives.step = 1
	var board: Node3D = late._boards["night_sun"]
	board.hide()
	assert_eq(_line(), "", "no drawing on the pad")
	board.show()
	GameState.stats["time_played"] = 2.0
	var host := Host.new()
	host.name = "PlanetHub"
	_frame.add_child(host)
	host.add_to_group(&"town_favour_busy")
	assert_eq(_line(), "", "working on a favour")
	host.remove_from_group(&"town_favour_busy")
	host.title = tr("A favour for the crew")
	assert_eq(_line(), _expected("ochre", 1), "this yard first")
	host.title = ""
	HubPlan.state(2)["woken"] = true
	assert_string_contains(_line(), tr("The Night Sun"))
	GameState.stats["time_played"] = 22.0
	assert_eq(_line(), "", "same brief slot as a distant favour")
	GameState.stats["time_played"] = 602.0
	assert_eq(_line(), _expected("ochre", 2), "one project reminder is enough")


## Use the live expanded chain so moving a chapter boundary cannot accidentally
## turn a chapter into a second chance to advertise an item.
func _rime_card(id: String) -> Dictionary:
	var story := _world.objectives
	story.world = _world
	if not story.revealed:
		story.chain = PlanetSteps.objectives([], "rime")
		story.revealed = true
	for i: int in story.chain.size():
		if story.chain[i].get("id") == id:
			story.step = i
			return story.chain[i]
	fail_test("Missing Rime card " + id)
	return {}


func test_rime_local_find_ends_with_the_visit(site: int = use_parameters([0, 1, 2, 3, 4])) -> void:
	_visit("rime", site)
	var ids := ["thermos", "mitten", "pocket_thermometer", "bite_bell", "knitted_tongs"]
	var d := Treasures.def(ids[site])
	assert_eq(int(d["site"]), site)
	var e := _place(d, Treasures.new())
	var want := tr("Optional: %s at %s") % [tr(d["name"]), HubPlan.hub_name("rime", site)]
	var row: Dictionary = {}
	for entry: Dictionary in PlanetFiles.read("rime", "leads.json")["leads"]:
		if entry.get("find") == d["id"]:
			row = entry
	assert_eq(int(row["site"]), site)
	for id: String in row["steps"]:
		var card := _rime_card(id)
		assert_false(card.has("trail"))
		assert_eq(_aside.line(card, _world), want, id)
	var departure := _rime_card("hub_fly_%d" % (site + 2))
	if site > 0:
		HubPlan.state(site)["woken"] = false
		assert_eq(_aside.line(departure, _world), "", "finish local work first")
		HubPlan.state(site)["woken"] = true
	_world.field.hex_clean[1] = 0
	assert_eq(_aside.line(departure, _world), "", "covered")
	_world.field.hex_clean[1] = 1
	(e["node"] as Node3D).hide()
	assert_eq(_aside.line(departure, _world), "", "no prop yet")
	(e["node"] as Node3D).show()
	assert_eq(_aside.line(departure, _world), want)
	e["taken"] = true
	assert_eq(_aside.line(departure, _world), "", "picked up")
	e["taken"] = false
	GameState.flags["treasures"] = [d["id"]]
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	_aside = Asides.new()
	assert_eq(_aside.line(departure, _world), "", "kept in a loaded save")
	GameState.flags.erase("treasures")
	assert_eq(_aside.line(departure, _world), want, "old save with no entry")
	_purpose.site = -1
	assert_eq(_aside.line(departure, _world), "", "leaving the yard")
	_purpose.site = site
	var next := _rime_card("hub_wake_%d" % (site + 2))
	assert_eq(_aside.line(next, _world), "")
	assert_eq(_aside.line(departure, _world), "", "stale card")


func test_rime_first_clean_and_tower_stay_quiet() -> void:
	_visit("rime", 0)
	_place(Treasures.def("thermos"), Treasures.new())
	for id: String in ["rime_camp", "tower"]:
		assert_eq(_aside.line(_rime_card(id), _world), "")


func test_rime_bell_waits_until_the_tracks_end() -> void:
	_visit("rime", 3)
	_place(Treasures.def("bite_bell"), Treasures.new())
	var quiet := 0
	for d: Dictionary in PlanetSteps.objectives([], "rime"):
		if d.has("trail"):
			assert_eq(_aside.line(_rime_card(d["id"]), _world), "")
			quiet += 1
	assert_gt(quiet, 0)
	var after := _rime_card("rime_recycle")
	assert_string_contains(_aside.line(after, _world), tr("Fishing Bell"))
	_world.patch.cine_hold = true
	assert_eq(_aside.line(after, _world), "")


func test_rime_invitation_does_not_move_the_next_flight() -> void:
	_visit("rime", 1)
	_plan("rime")
	GameState.orbit["rocket_owned"] = true
	GameState.flags["rocket_tier"] = 3
	var story := _world.objectives
	var card := _rime_card("hub_fly_3")
	var target := story.flight_destination(card)
	assert_eq(target, HubPlan.hub_name("rime", 2))
	assert_eq(_aside.line(card, _world), "")
	_place(Treasures.def("mitten"), Treasures.new())
	var route := story.chain.duplicate(true)
	var step := story.step
	var flags := GameState.flags.duplicate(true)
	var plan := GameState.orbit.duplicate(true)
	assert_string_contains(_aside.line(card, _world), tr("One Mitten"))
	assert_eq(story.flight_destination(card), target)
	assert_eq(story.step, step)
	assert_eq_deep(story.chain, route)
	assert_eq_deep(GameState.flags, flags)
	assert_eq_deep(GameState.orbit, plan)
	HubPlan.state(2)["seen"] = true
	assert_eq(story.flight_destination(card), "")
	assert_eq(story.value_of(card), story.target_of(card))


func test_rime_later_finds_use_the_site_in_the_save(site: int = use_parameters([5, 14, 15, 8])) -> void:
	_visit("rime", site)
	var ids := {5: "warm_drill_bit", 14: "cold_recorder", 15: "pipe_toast_rack", 8: "memo_spike"}
	var d := Treasures.def(ids[site])
	assert_eq(int(d["site"]), site)
	var e := _place(d, Treasures.new())
	var title := tr("Optional: %s at %s") % [tr(d["name"]), HubPlan.hub_name("rime", site)]
	var rows: Array = PlanetFiles.read("rime", "leads.json")["leads"]
	var hits := 0
	for row: Dictionary in rows:
		if row.get("find") != d["id"]:
			continue
		assert_eq(int(row["site"]), site)
		for id: String in row["steps"]:
			var card := _rime_card(id)
			assert_false(card.has("trail"))
			assert_eq(_aside.line(card, _world), title, id)
			_world.field.hex_clean[1] = 0
			assert_eq(_aside.line(card, _world), "")
			_world.field.hex_clean[1] = 1
			e["taken"] = true
			assert_eq(_aside.line(card, _world), "")
			e["taken"] = false
			GameState.flags["treasures"] = [d["id"]]
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
			_aside = Asides.new()
			assert_eq(_aside.line(card, _world), "")
			GameState.flags.erase("treasures")
			hits += 1
	assert_gt(hits, 0)


func test_rime_diary_needs_the_finished_bench_on_this_visit() -> void:
	_visit("rime", 6)
	var card := _rime_card("rime_research8")
	assert_eq(_aside.line(card, _world), "")
	var jobs := RimeJobs.new()
	jobs.set_process(false)
	_world.add_child(jobs)
	_purpose.jobs = jobs
	jobs._site = 6
	for step: Dictionary in HubPlan.chain("rime", 6):
		if step.get("id") == "beds":
			jobs._step = step
			break
	assert_false(jobs._step.is_empty())
	var beds := Beds.new()
	jobs.add_child(beds)
	jobs.game = beds
	beds.setup(jobs, _world, jobs._step)
	assert_eq(_aside.line(card, _world), "", "bench missing")
	beds._bench = _prop(beds)
	jobs._laying_out = true
	assert_eq(_aside.line(card, _world), "")
	jobs._laying_out = false
	var diary := tr(str(jobs._step["diary"]["prompt"]))
	assert_string_contains(_aside.line(card, _world), diary)
	assert_eq(_aside.line(_rime_card("rime_light_dawn"), _world), "")
	var next := _rime_card("hub_fly_8")
	assert_string_contains(_aside.line(next, _world), diary)
	beds._bench.hide()
	assert_eq(_aside.line(next, _world), "")
	beds._bench.show()
	jobs._site = -1
	assert_eq(_aside.line(next, _world), "")


func test_rime_flags_are_a_return_to_the_lake_and_need_a_clear_foot_course() -> void:
	_visit("rime", 13)
	var races := _board("rm_flags")
	var card := _rime_card("rime_plow5")
	HubPlan.state(3)["woken"] = true
	assert_eq(_aside.line(card, _world), "", "Ferry Cut is the wrong shore")
	_visit("rime", 3)
	assert_eq(_aside.line(_rime_card("rime_lake_voice"), _world), "")
	card = _rime_card("rime_plow5")
	_world.field.hex_clean[1] = 0
	assert_eq(_aside.line(card, _world), "", "one dirty hex")
	_world.field.hex_clean[1] = 1
	var course: Dictionary = races.defs[0]
	course["_left"] = 1
	assert_eq(_aside.line(card, _world), "", "board still blocked")
	course["_left"] = 0
	var title := tr("Optional: %s at %s") % [tr("Frost Flags"), HubPlan.hub_name("rime", 3)]
	assert_eq(_aside.line(card, _world), title)
	assert_false(GameState.flags.has("races"), "a look at the card does not create a result")
	var next := _rime_card("hub_fly_10")
	assert_eq(_aside.line(next, _world), title)
	var board: Node3D = races._stands["rm_flags"]
	board.hide()
	assert_eq(_aside.line(next, _world), "")
	board.show()
	Races.saved("rm_flags")["won"] = true
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	_aside = Asides.new()
	assert_eq(_aside.line(next, _world), "")
