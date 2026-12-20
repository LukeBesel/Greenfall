extends GutTest
## C295 (Claude 2, Optional companion rewards): missing or broken optional content never blocks a
## required objective. Fixture mirrors tests/test_story_arc.gd (ReturnYard/ReturnSurvey reused).

const Arc := preload("res://tests/test_story_arc.gd")
const Lab := preload("res://tools/claude2/c291/companion_lab.gd")
const Pets := preload("res://fauna/trail_cat.gd")

var _keep: Array = []
var _profile: Dictionary = {}


func before_each() -> void:
	_keep = [GameState.flags.duplicate(true), GameState.stats.duplicate(true), GameState.world, GameState.districts, GameState.current_hub,
		CradleMode.persist, Homeward.hud_override, Subtitles.current, GameState.currencies, GameState._income_log, PlanetCfg.current, SaveManager.dev_dir, SaveManager.slot]
	_profile = CradleMode.profile.duplicate(true)
	CradleMode.persist = false
	CradleMode.profile = CradleMode.default_profile()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState._income_log = []
	PlanetCfg.current = "verdance"
	GameState.world = {}
	GameState.districts = {0: GameState.world}
	GameState.current_hub = 0
	Homeward.hud_override = -1.0
	Subtitles.current = null


func after_each() -> void:
	CradleMode.profile = _profile
	GameState.flags = _keep[0]
	GameState.stats = _keep[1]
	GameState.world = _keep[2]
	GameState.districts = _keep[3]
	GameState.current_hub = _keep[4]
	CradleMode.persist = _keep[5]
	Homeward.hud_override = _keep[6]
	Subtitles.current = _keep[7]
	GameState.currencies = _keep[8]
	GameState._income_log = _keep[9]
	PlanetCfg.current = _keep[10]
	SaveManager.dev_dir = _keep[11]
	SaveManager.slot = _keep[12]


func _yard(share: float, pending: int) -> Arc.ReturnYard:
	var yard: Arc.ReturnYard = autofree(Arc.ReturnYard.new())
	yard.orbit = autofree(SliceOrbit.new())
	yard.orbit.sites = autofree(OrbitSites.new())
	var survey: Arc.ReturnSurvey = autofree(Arc.ReturnSurvey.new())
	survey.fraction = share
	yard.orbit.sites.sm = survey
	yard.goals = autofree(Goals.new())
	yard.goals.world = yard
	yard.goals.load_chain()
	for i in pending:
		yard.goals._done[yard.goals.chain[i].id] = true
	yard.orbit.layers = autofree(OrbitLayers.new())
	return yard


## Every goal after the first round trip (pet_cat, spot_deer, shards, radio, builder, eggs, decor,
## heirlooms, ...) is put first in line, one at a time, with every later goal also unfinished. The
## required restoration card must still come up and climb the full ladder to "Launch home".
func test_c295_any_pending_post_trip_goal_keeps_the_route_to_launch() -> void:
	Homeward.make_planet_world(1)
	Homeward.state().drive = 6
	for k: int in Homeward.planets().size():
		Homeward.mark_beat(StoryArc.exit_beat(k))
	var pct0: Dictionary = (Homeward.state().pct as Dictionary).duplicate(true)
	var probe := _yard(0.32, 0)
	var land := -1
	for i in probe.goals.chain.size():
		if probe.goals.chain[i].id == "home_land_1":
			land = i
	assert_gt(land, 0)
	var tried: Array[String] = []
	var blocked: Array[String] = []
	for g in range(land + 1, probe.goals.chain.size()):
		var gid: String = probe.goals.chain[g].id
		Homeward.state().pct = pct0.duplicate(true)
		Homeward.state().drive = 6
		GameState.flags = {"goals_done": ["home_land_1"]}
		var yard := _yard(0.32, g)
		var o: Objectives = autofree(Objectives.new())
		o.world = yard
		o.revealed = true
		Homeward.hud_override = 0.32
		o._refresh_route()
		var ladder: Array[String] = [str(o.current().get("id", ""))]
		for d: Dictionary in Homeward.planets():
			Homeward.state().pct[d.id] = 1.0
		yard.orbit.sites.sm.nearest = 0
		o._refresh_route()
		ladder.append(str(o.current().get("id", "")))
		Homeward.state().drive = 7
		o._refresh_route()
		ladder.append(str(o.current().get("id", "")))
		GameState.flags["home_last_seed"] = true
		o._refresh_route()
		ladder.append(str(o.current().get("id", "")))
		tried.append(gid)
		if ladder != ["home_restore", "home_drive_7", "home_last_seed", "home_launch"]:
			blocked.append("%s: %s" % [gid, str(ladder)])
		assert_false(yard.goals.is_done(g), "%s is preserved for free play" % gid)
	gut.p("C295 pending goals tried=%d %s" % [tried.size(), str(tried)])
	assert_eq(blocked, [] as Array[String])
	assert_has(tried, "pet_cat")
	assert_has(tried, "spot_deer")


## The required gates read the same with no optional content at all, with every companion reward,
## and with broken optional state from a damaged or older save (unknown pet, missing hat, bad wild
## cat record, bad Juno and looks-only values).
func test_c295_required_gates_ignore_optional_and_broken_companion_state() -> void:
	Homeward.make_planet_world(1)
	Homeward.state().drive = 6
	var base_flags := {"goals_done": ["home_land_1"]}
	var variants := {
		"none": {},
		"all_rewards": {"pet_friends": Array(Pets.NAMES), "trail_cat": 6, "cat_hat_6": "cap_red", "cat_styled": true,
			"fauna_cat": {"name": "Mittens", "coat": 1, "hub": 0}, "fauna_cat_named": true, "designs_looks_only": true,
			"trinkets": ["crumb_bag"], "glim": {"owned": ["hats:cap_red"], "found": true, "hats": "cap_red"}},
		"broken": {"pet_friends": ["Ghost", 7, null], "trail_cat": 99, "cat_hat_3": "deleted_hat", "fauna_cat": "Mittens",
			"designs_looks_only": "yes", "legacy_cats": "maybe", "glim": {"owned": "hats:cap_red", "tiers": [], "found": true}},
	}
	var rows := {}
	for name_: String in variants:
		GameState.flags = base_flags.duplicate(true)
		GameState.flags.merge((variants[name_] as Dictionary).duplicate(true), true)
		var row := []
		for k: int in Homeward.planets().size():
			row.append([k, SystemMap.launch_blocker(null, k), Homeward.leave_ready(k), Homeward.unlocked(k), Homeward.restored(k)])
		row.append(StoryArc.next_unfinished())
		row.append(StoryArc.can_revisit_verdance())
		row.append(Objectives.home_route(true, true))
		row.append(Objectives.home_route(false, true))
		rows[name_] = row
	assert_eq(rows["all_rewards"], rows["none"])
	assert_eq(rows["broken"], rows["none"])


## A save carrying broken optional companion state loads through the real SaveManager, the Locker
## merge and every companion accessor without a script error, and an ordinary companion action
## still works afterwards.
func test_c295_broken_optional_state_survives_real_save_load_and_travel() -> void:
	SaveManager.dev_dir = "c2_295_lab"
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())
	var lab := Lab.new()
	lab.start(2, false)
	GameState.flags.merge({"pet_friends": ["Ghost", "Pip"], "trail_cat": 99, "cat_hat_9": "deleted_hat",
		"fauna_cat": "Mittens", "designs_looks_only": false}, true)
	lab.save()
	lab.reload()
	lab.travel(1)
	lab.travel(0)
	assert_eq(lab.errors, [] as Array[String])
	assert_eq(Pets.chosen(), -1)
	assert_eq(Pets.current_hat(), "")
	assert_true(Pets.owned(9))
	Pets.select(9)
	assert_eq(Pets.chosen(), 9)
	assert_eq(Pets.current_hat(), "", "a hat that no longer exists is not shown")
	Pets.dress(Lab.HAT)
	assert_eq(Pets.current_hat(), Lab.HAT)
	assert_almost_eq(Designs.companion_mult("scoop_reach"), 1.03, 1e-9)
	var follower: Node3D = Pets.new()
	add_child_autofree(follower)
	follower.refresh()
	assert_true(follower.visible)
	for s in 4:
		SaveManager.delete_save(s)
