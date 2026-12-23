extends GutTest
## Bug hunt, scrap beetles (PR 183): what a kill does to the rest of the save.

const Beetles := preload("res://planet/sites/scrap_beetles.gd")
const Settlement := preload("res://systems/settlement.gd")
const TICK := 1.0 / 60.0

var _keep: Dictionary


class World extends Node3D:
	var hud: HUD
	func any_modal_open() -> bool:
		return false


class Hands extends InputSource:
	var enabled := true
	func scoop_held() -> bool:
		return false


func before_each() -> void:
	_keep = {"flags": GameState.flags, "stats": GameState.stats, "currencies": GameState.currencies, "log": GameState._income_log,
		"profile": CradleMode.profile, "slot": SaveManager.slot}
	GameState.flags = {}
	GameState.stats = GameState.stats.duplicate(true)
	GameState.currencies = GameState.currencies.duplicate(true)
	var log: Array[Vector2] = []
	GameState._income_log = log


func after_each() -> void:
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]
	GameState.currencies = _keep["currencies"]
	GameState._income_log = _keep["log"]
	CradleMode.profile = _keep["profile"]
	SaveManager.slot = _keep["slot"]


## A resting beetle on a small dry world with Lumi `gap` metres from it (as tests/test_scrap_beetles.gd).
func _scene(gap: float) -> Node3D:
	var bugs := Beetles.new()
	bugs.set_physics_process(false)
	var so: SliceOrbit = autofree(SliceOrbit.new())
	var world := World.new()
	add_child_autofree(world)
	so.w = world
	so.cam = autofree(SphereCam.new())
	so.cam.view = "follow"
	var globe: OrbitPlanet = autofree(OrbitPlanet.new())
	so.globe = globe
	globe.grid = SphereGrid.for_freq(32)
	globe.cells = SphereCells.new(globe.grid.cell_count())
	globe.terrain = SphereTerrain.new(globe.grid)
	globe.terrain.set_noise(0.0, 0.01, 0.0, 0.1)
	bugs.sites = autofree(OrbitSites.new())
	bugs.sites.so = so
	bugs.sites.sm = autofree(SiteManager.new())
	var lumi := Patch.new()
	lumi.input = Hands.new()
	add_child_autofree(lumi)
	lumi.set_physics_process(false)
	lumi.sphere = SphereSurface.new(globe.terrain.R)
	lumi.sphere_motor = SphereMotor.new(lumi.sphere)
	bugs.lumi = lumi
	add_child_autofree(bugs)
	var spot := globe.terrain.ground(globe.grid.centers[100])
	lumi.global_position = globe.terrain.ground((spot + SphereGrid.frame(spot.normalized()).x * gap).normalized())
	bugs._appear(100, spot)
	bugs._size = 1.0
	return bugs


## A kill is a find, like an egg or a Request: it is earned money, but it is not what the yard
## produces. Counted as production it read as a burst of income (100 cubes over the rate's shortest
## span of 10 s), and the next Request paid minutes of that made-up income.
func test_a_kill_is_not_production_income() -> void:
	var bugs := _scene(30.0)
	GameState.stats["cubes_earned_total"] = BigNum.from_float(500.0).serialize()
	GameState.stats["cubes_produced_total"] = BigNum.from_float(500.0).serialize()
	var request := WorldEvents.progress_cubes(90.0)
	var cubes := GameState.get_currency("cubes").to_float()
	for i: int in 2:
		bugs._impact(bugs.global_position)
	assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes, Beetles.reward(), 0.001, "it pays")
	assert_almost_eq(BigNum.from_serialized(GameState.stats["cubes_earned_total"]).to_float(), 500.0 + Beetles.reward(), 0.001, "and counts as earned")
	assert_eq(GameState.income_rate(), 0.0, "no income came in: the rate stays")
	assert_eq(GameState.production_earnings(), 500.0, "nothing was produced")
	assert_eq(WorldEvents.progress_cubes(90.0), request, "the next Request pays what it paid before the kill")


## Parts are shared by all planets of a campaign, cubes are the world's own. A kill pays cubes now,
## so an older world file (a .bak, a cloud copy, an older checkpoint) has neither the flag nor the
## cubes and its beetle must still be there to pay. The Parts receipt a kill used to write told
## that older world "already paid", and the cubes were gone with the beetle.
func test_an_older_world_file_keeps_its_unpaid_beetle() -> void:
	SaveManager.slot = 0
	CradleMode.profile = {"worlds": [{"slot": 0, "index": 0}, {"slot": 1, "index": 1, "planet": "ochre"}], "current": 0,
		"campaign_parts": {"rev": 3, "amount": [5.0, 0], "slots": [0, 1]}}
	assert_true(CradleMode.CampaignParts._active(), "the shared Parts wallet is in use")
	assert_true(Beetles.claim(GameState.flags, 173))
	# Later a Part is found: the profile's wallet moves on.
	CradleMode.profile["campaign_parts"]["rev"] = 4
	# The world file of before the kill is loaded: no flag, no cubes, an older wallet receipt.
	GameState.flags = {}
	Settlement.reconcile({"campaign_parts": {"rev": 3, "amount": [5.0, 0], "slots": [0, 1]}})
	assert_false(GameState.flags.has("scrap_beetle_173"), "its beetle was never paid in this world")
	assert_true(Beetles.claim(GameState.flags, 173), "so it can still pay")


## Garden Mode, the telescope, the rocket's panel and a repair take Lumi's keys without a film, a
## menu or a pause. A beetle that was after him kept walking up and bumping a Lumi who could not
## move or throw.
func test_it_waits_while_the_keys_are_taken_from_lumi() -> void:
	var bugs := _scene(6.0)
	for i: int in 90:
		bugs._physics_process(TICK)
	assert_eq(bugs.mood, Beetles.Mood.HUNT, "it is after him")
	var at: Vector3 = bugs.global_position
	var fill: float = bugs.lumi.compartment.fill
	(bugs.lumi.input as Hands).enabled = false
	for i: int in 60 * 8:
		bugs._physics_process(TICK)
	assert_eq(bugs.bumps, 0, "no bump while he cannot answer")
	assert_eq(bugs.global_position, at, "it stands where it was")
	assert_eq(bugs.lumi.compartment.fill, fill)
	(bugs.lumi.input as Hands).enabled = true
	for i: int in 60 * 8:
		bugs._physics_process(TICK)
	assert_gt(bugs.bumps, 0, "and carries on when he has his keys back")


## Saves of before the beetles (no flags at all) and of the days they paid Parts (the same three
## flags, read back from JSON so every number is a float): nothing is paid again, nothing is lost.
func test_older_saves_load_and_pay_nothing_twice() -> void:
	var bugs := _scene(9.0)
	var at: Vector3 = bugs.lumi.global_position
	for flags: Dictionary in [{}, {"scrap_beetle_100": true, "beetle_fight": {"cell": 100, "hits": 1},
			"beetle_spill": [["metal", 0.5, at.x, at.y, at.z], ["no_such_junk", 1.0, 0.0, 0.0, 0.0], "torn"]},
			{"beetle_fight": {"cell": 99999999, "hits": 7}}, {"beetle_fight": {"cell": 100, "hits": 7}}, {"beetle_fight": "torn", "beetle_spill": 3}]:
		GameState.flags = JSON.parse_string(JSON.stringify(flags))
		var cubes := GameState.get_currency("cubes").to_float()
		var parts := GameState.get_currency("parts").to_float()
		var again := Beetles.new()
		again.set_physics_process(false)
		again.sites = bugs.sites
		again.lumi = bugs.lumi
		add_child_autofree(again)
		again._wait = 999.0
		for i: int in 120:
			again._physics_process(TICK)
		var paid: bool = flags.has("scrap_beetle_100")
		assert_eq(again._spills.size(), 1 if paid else 0, "only real junk is laid out again")
		if flags.get("beetle_fight") is Dictionary and int(flags["beetle_fight"]["cell"]) == 100 and not paid:
			assert_eq(again.cell, 100, "an unpaid fight goes on")
			assert_eq(again.hits, 1, "one tin short of the kill at most")
			again._impact(again.global_position)
			assert_almost_eq(GameState.get_currency("cubes").to_float() - cubes, Beetles.reward(), 0.001)
		else:
			assert_eq(again.cell, -1, "no beetle comes back for %s" % str(flags.get("beetle_fight")))
			assert_eq(GameState.get_currency("cubes").to_float(), cubes)
		assert_eq(GameState.get_currency("parts").to_float(), parts, "never Parts")
		again._spills.clear()


func test_the_wait_for_the_next_beetle_survives_continue() -> void:
	var bugs := _scene(6.0)
	bugs._impact(bugs.global_position)
	bugs._impact(bugs.global_position)
	assert_eq(int(bugs.cell), -1, "two tins clear it")
	var left: float = bugs._wait
	assert_gte(left, float(Beetles._cfg()["wait_s"][0]), "the next one takes its time")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var again := _scene(6.0)
	assert_almost_eq(float(again._wait), left, 0.01, "Continue goes on with the same wait")
	GameState.flags.erase(Beetles.WAIT)
	var fresh := _scene(6.0)
	assert_eq(float(fresh._wait), Beetles.num("first_wait_s"), "a save without the wait starts as before")
	GameState.flags[Beetles.WAIT] = 3.0
	var soon := _scene(6.0)
	assert_eq(float(soon._wait), Beetles.num("first_wait_s"), "never right after loading")
