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
