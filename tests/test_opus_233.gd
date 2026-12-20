extends GutTest
## O233 (Opus 5.5, base 6762a034): delayed delivery rewards when the credited planet changes
## before the reward or its toast arrives.
##
## Delayed rewards that exist on this base (bounded search, see docs/opus/O233.md):
##  1. The away-pay arrival line: RemoteProgress.arrive credits the landing planet at once,
##     scenes/slice_orbit.gd shows RemoteProgress.arrival_text(remote) from a 2.5 s SceneTreeTimer,
##     worded (planet name, money word) at toast time.
##  2. The crew's Clean-level reward: SliceOrbit.on_hex_clean pays the first-clean bonus at once and
##     leaves `pending_clean` in the dispatching yard's report; HexLevels pays the level reward (and
##     its stipend) on its next sample (HexLevels._process -> step), on whatever GameState holds.
## Real code: RemoteProgress.arrival_text, GameState.add_away_cubes/to_dict/from_dict, SliceOrbit
## .on_hex_clean/_on_hex_level, OrbitCrews.record_clean_level/take_return_report, HexLevels
## (persist/_load/step/_process), SphereCrew hub_log to_dict/from_dict, SceneTreeTimer + Node
## process modes (what LoadingScreen.goto / CradleMode._change_scene do to the old scene).
## Fixture: the headless yard of tests/test_unattended_base.gd (copied below), planet switch =
## GameState swapped to another world's dict while the old world's nodes are PROCESS_MODE_DISABLED
## (exactly CradleMode._change_scene), not a full scene change. No human play.

const HOME := 100
const AWAY := 3000

class ArrivalWorld:
	extends Node3D
	var field: SphereField
	var hex_levels := HexLevels.new()
	var garden := Garden.new()
	var patch: Patch

class SixBases extends SliceOrbit:
	var restored: Array[int] = []

	func on_hex_clean(hid: int, _quiet: bool = false, _report: Dictionary = {}, _by_lumi: bool = false) -> void:
		restored.append(hid)

class LandingTitle extends HubPurpose:
	func _ready() -> void:
		_build_ui()
		set_process(false)

	func _refresh() -> void:
		pass

var grid: SphereGrid
var terrain: SphereTerrain
var crew: SphereCrew
var lumi: Node3D
var flags: Dictionary
var currencies: Dictionary
var stats: Dictionary
var upgrades: Dictionary
var income: Array[Vector2]
var _orbit: Dictionary
var _profile: Dictionary


func before_all() -> void:
	grid = SphereGrid.new()
	grid.generate(5)
	grid.radius_m = SphereGrid.radius_for(5, 10.0)
	terrain = SphereTerrain.new(grid, 7)


func before_each() -> void:
	_orbit = GameState.orbit
	_profile = CradleMode.profile
	flags = GameState.flags
	currencies = GameState.currencies
	stats = GameState.stats
	upgrades = GameState.upgrades
	income = GameState._income_log
	GameState._income_log = []
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.flags = {}
	GameState.currencies = {"cubes": BigNum.from_float(100000), "parts": BigNum.from_float(10000)}
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _hint: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var cells := SphereCells.new(grid.cell_count())
	crew = SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(grid, cells, SphereField.new(grid, terrain, cells, 7), surface, SphereSwarm.new(surface))
	crew.hub_cell = HOME
	crew.depot_cell = HOME
	crew.hubs = PackedInt32Array([HOME, AWAY])
	lumi = Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(grid.centers[HOME])
	crew.focus = lumi


func after_each() -> void:
	GameState.orbit = _orbit
	CradleMode.profile = _profile
	GameState.flags = flags
	GameState.currencies = currencies
	GameState.stats = stats
	GameState.upgrades = upgrades
	GameState._income_log = income



func _wheel_yard(view: SubViewport = null) -> HubPurpose:
	GameState.orbit = {"hub_plan": {"1": {"woken": true}}}
	CradleMode.profile = {"current": 0, "worlds": [{"planet": "ochre"}]}
	var so: SliceOrbit = autofree(SliceOrbit.new() if view else SixBases.new())
	if view:
		so.w = autofree(Node3D.new())
	so.globe = autofree(OrbitPlanet.new())
	so.globe.grid = grid
	so.globe.cells = crew.cells
	so.globe.field = crew.field
	so.globe.terrain = terrain
	so.crews = autofree(OrbitCrews.new())
	so.crews.setup(so.globe)
	so.crews.crew = crew
	so.sites = autofree(OrbitSites.new())
	so.sites.so = so
	var sm := SiteManager.new()
	so.sites.add_child(sm)
	so.sites.sm = sm
	sm.cells = crew.cells
	sm.sites = [{"cell": HOME}, {"cell": AWAY}]
	sm.regions = [grid.cells_around(HOME, 2), grid.cells_around(AWAY, 2)]
	sm.levels = PackedInt32Array([1, 2])
	sm.built = PackedByteArray([1, 1])
	sm.nearest = 0
	var yard: HubPurpose = LandingTitle.new() if view else autofree(HubPurpose.new())
	yard.so = so
	yard.sites = so.sites
	yard.sm = sm
	yard.planet = "ochre"
	so.sites.purpose = yard
	if view:
		view.add_child(yard)
	crew.max_near = 0
	return yard


func _loaded_garden(levels: HexLevels = null) -> ArrivalWorld:
	var world := ArrivalWorld.new()
	autofree(world)
	if levels != null:
		world.hex_levels.free()
		world.hex_levels = levels
	world.field = crew.field
	world.add_child(world.hex_levels)
	world.hex_levels.world = world
	world.hex_levels.sparse = true
	world.hex_levels.celebrate = false
	world.hex_levels.setup()
	world.add_child(world.garden)
	world.garden.world = world
	return world


func _wallet() -> float:
	return GameState.get_currency("cubes").to_float()


func _switch_to(world_b: Dictionary) -> Dictionary:
	var a := {"currencies": GameState.currencies.duplicate(true), "orbit": GameState.orbit.duplicate(true),
		"stats": GameState.stats.duplicate(true), "flags": GameState.flags.duplicate(true)}
	GameState.currencies = world_b.currencies
	GameState.orbit = world_b.orbit
	GameState.stats = world_b.stats
	GameState.flags = world_b.flags
	return a


func _world_b() -> Dictionary:
	return {"currencies": {"cubes": BigNum.from_float(777.0), "parts": BigNum.from_float(10000)}, "orbit": {}, "stats": {}, "flags": {}}


## 1a. The arrival line is worded when the toast fires, not when the planet was paid.
func test_arrival_line_follows_the_planet_at_toast_time() -> void:
	var prev := [Economy.planet.get("name"), PlanetCfg.current]
	Economy.planet["name"] = "Ochre"
	PlanetCfg.current = "ochre"
	var w0 := _wallet()
	var remote := {"cubes": 320.0, "waiting_value": 0.0, "pct_gain": 0.0}
	GameState.add_away_cubes(320.0)
	assert_almost_eq(_wallet() - w0, 320.0, 0.001, "Ochre is paid at landing")
	var at_credit := RemoteProgress.arrival_text(remote)
	# World switch before the 2.5 s toast (Ochre -> Tidewell).
	var a := _switch_to(_world_b())
	Economy.planet["name"] = "Tidewell"
	PlanetCfg.current = "tidewell"
	var at_toast := RemoteProgress.arrival_text(remote)
	gut.p("[O233] credit-time line: %s" % at_credit)
	gut.p("[O233] toast-time line:  %s" % at_toast)
	assert_ne(at_credit, at_toast, "RECORDED: a late toast names the new planet and its money")
	assert_true(at_toast.contains("Tidewell"))
	assert_almost_eq(_wallet(), 777.0, 0.001, "money is not moved: Tidewell's wallet untouched")
	_switch_to(a)
	assert_almost_eq(_wallet() - w0, 320.0, 0.001)
	Economy.planet["name"] = prev[0]
	PlanetCfg.current = prev[1]


## 1b. Can the 2.5 s timer outlive the planet? CradleMode._change_scene / LoadingScreen.goto only
## DISABLE the old scene while the loader covers it; a SceneTreeTimer lambda still fires then.
## Once the old SliceOrbit is freed, the lambda's connection is gone.
func test_scene_tree_timer_lambda_vs_disabled_and_freed_owner() -> void:
	var fired := {"disabled": 0, "freed": 0, "guarded": 0}
	var owner_a := Node.new()
	add_child(owner_a)
	_bind_timer(owner_a, "disabled", fired)
	owner_a.process_mode = Node.PROCESS_MODE_DISABLED
	var owner_b := Node.new()
	add_child(owner_b)
	_bind_timer(owner_b, "freed", fired)
	owner_b.free()
	var owner_c := Node.new()
	add_child(owner_c)
	_bind_timer(owner_c, "guarded", fired, true)
	owner_c.process_mode = Node.PROCESS_MODE_DISABLED
	await wait_seconds(0.35)
	gut.p("[O233] timer fired: disabled owner %d, freed owner %d, guarded disabled owner %d" % [fired.disabled, fired.freed, fired.guarded])
	assert_eq(int(fired.disabled), 1, "RECORDED: a disabled (covered) old scene still toasts")
	assert_eq(int(fired.freed), 0, "a freed owner never toasts")
	assert_eq(int(fired.guarded), 0, "the proposed guard (can_process) drops it")
	owner_a.queue_free()
	owner_c.queue_free()


func _bind_timer(owner: Node, key: String, fired: Dictionary, guard := false) -> void:
	var helper := TimerOwner.new()
	helper.owner_node = owner
	helper.key = key
	helper.fired = fired
	helper.guard = guard
	owner.add_child(helper)
	helper.arm()


class TimerOwner extends Node:
	var owner_node: Node
	var key: String
	var fired: Dictionary
	var guard := false

	func arm() -> void:
		# The production shape: get_tree().create_timer(t).timeout.connect(lambda on this node).
		get_tree().create_timer(0.2).timeout.connect(func() -> void:
			if guard and not (is_inside_tree() and can_process()):
				return
			fired[key] = int(fired[key]) + 1)


## 2. Crew Clean-level reward still pending when the planet changes.
## The old world's HexLevels is disabled (as _change_scene does): nothing reaches the new wallet.
## Back on the first planet the reward is paid once, into its own wallet and its yard report.
func test_pending_clean_level_reward_across_a_planet_switch(read_on_return: bool = use_parameters([false, true])) -> void:
	var so := _wheel_yard(autofree(SubViewport.new())).so
	so.w = _loaded_garden()
	EventBus.hex_level_changed.connect(so._on_hex_level)
	var report := crew._hub_log(AWAY)
	SphereWork.write_cell(crew.cells, crew.field, HOME, 0.0)
	var before := _wallet()
	so.on_hex_clean(HOME, true, report)
	var immediate := _wallet()
	assert_true(report.has("pending_clean"))
	var levels_a := so.w.get("hex_levels") as HexLevels
	var reward := float(levels_a.level_def(1)["reward"]["cubes"])
	var sample := float(levels_a.cfg["sample_s"])
	# The travel save of planet A.
	GameState.orbit["hex_levels"] = levels_a.persist()
	var crew_a: Dictionary = JSON.parse_string(JSON.stringify(crew.to_dict()))
	# Switch: GameState is planet B, A's scene is disabled while the loader covers it.
	add_child(so.w)  # A's scene is live in the tree, its sampler on _process
	levels_a.set_process(true)
	assert_true(levels_a.is_processing() and levels_a.can_process(), "fixture: A's sampler runs")
	so.w.process_mode = Node.PROCESS_MODE_DISABLED
	assert_false(levels_a.can_process())
	var a := _switch_to(_world_b())
	await wait_frames(10)
	await wait_seconds(sample * 1.5)
	assert_almost_eq(_wallet(), 777.0, 0.001, "a disabled HexLevels pays nothing into planet B")
	remove_child(so.w)
	so.w.process_mode = Node.PROCESS_MODE_INHERIT
	# Return to A (its save, a fresh garden and crew restored from it).
	var b := _switch_to(a)
	crew.from_dict(crew_a)
	so.w = _loaded_garden()
	report = crew._hub_log(AWAY)
	if read_on_return:
		assert_ne(so.crews.take_return_report(AWAY), "")
	var levels := so.w.get("hex_levels") as HexLevels
	assert_eq(levels.level_of(HOME), 0)
	levels.set_process(false)
	levels.step(sample)
	var after := _wallet()
	var stipend := after - immediate - reward
	gut.p("[O233] back on A: +%.2f (reward %.2f, stipend %.2f); B wallet %.2f" % [after - immediate, reward, stipend, float(b.currencies.cubes.to_float())])
	assert_eq(levels.level_of(HOME), 1)
	assert_gte(after - immediate, reward - 0.001, "the level reward reaches planet A")
	assert_almost_eq(float(b.currencies.cubes.to_float()), 777.0, 0.001, "planet B never paid")
	assert_false(report.has("pending_clean"))
	if not read_on_return:
		assert_almost_eq(float(report["bonus"]), (immediate - before) + reward, 0.001, "the unread yard report includes it")
	levels.step(sample * 3.0)
	assert_eq(int(GameState.stats.get("hex_lvl_1", 0)), 1, "paid once")
	EventBus.hex_level_changed.disconnect(so._on_hex_level)


## 2b. Control for 2: had A's sampler still run on B's state (no process-mode guard), B would be paid
## A's Clean-level reward (and the sampler stipend). The old scene's process mode is the only guard.
func test_control_sampler_on_the_wrong_planet_pays_the_wrong_wallet() -> void:
	var so := _wheel_yard(autofree(SubViewport.new())).so
	so.w = _loaded_garden()
	EventBus.hex_level_changed.connect(so._on_hex_level)
	var report := crew._hub_log(AWAY)
	SphereWork.write_cell(crew.cells, crew.field, HOME, 0.0)
	so.on_hex_clean(HOME, true, report)
	var levels_a := so.w.get("hex_levels") as HexLevels
	var reward := float(levels_a.level_def(1)["reward"]["cubes"])
	add_child(so.w)  # A's scene live and NOT disabled
	levels_a.set_process(true)
	var a := _switch_to(_world_b())
	await wait_seconds(float(levels_a.cfg["sample_s"]) * 1.5)
	remove_child(so.w)
	var leak := _wallet() - 777.0
	gut.p("[O233] control: A's sampler run on B's state credits B %.2f (level reward %.2f)" % [leak, reward])
	assert_gte(leak, reward - 0.001, "RECORDED: an enabled old sampler would pay the new planet")
	_switch_to(a)
	EventBus.hex_level_changed.disconnect(so._on_hex_level)
