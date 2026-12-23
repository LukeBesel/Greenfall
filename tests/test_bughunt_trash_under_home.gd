extends GutTest
## The home bases of planets 2 to 5 clear the trash that would lie under their buildings (and Rime's
## snow drifts) as they are built. The loading screen keeps the slice disabled, which takes its
## colliders out of the physics space, so the probe met nothing and cleared nothing on any of them.

class FakeGlobe:
	extends Node3D
	var grid: SphereGrid
	var terrain: SphereTerrain
	var cells: SphereCells
	var field: Variant = null
	var lumi: Node3D = null

var _planet: String


func before_each() -> void:
	_planet = PlanetCfg.current


func after_each() -> void:
	PlanetCfg.use_planet(_planet)


func test_no_trash_stays_under_a_home_base(pid: String = use_parameters(["rime", "ochre", "tidewell", "anvil"])) -> void:
	PlanetCfg.use_planet(pid)
	var g := FakeGlobe.new()
	g.grid = SphereGrid.for_hex_size(6, 10.0)
	g.terrain = SphereTerrain.new(g.grid, 7)
	g.cells = SphereCells.new(g.grid.cell_count())
	add_child_autofree(g)
	g.cells.state.fill(0)
	g.cells.junk.fill(1.0)
	var c0: int = 123
	var s: Dictionary = g.terrain.reserve_site(c0, 140.0, 20.0)
	assert_false(s.is_empty())
	for c: int in s["cells"]:  # as OrbitPlanet._clear_site: only the yard's core is clear
		if g.grid.distance_m(c, c0) < 22.0:
			g.cells.state[c] = 1
			g.cells.junk[c] = 0.0
	var sites: Array[Dictionary] = [s]
	var sm := SiteManager.new()
	g.add_child(sm)
	sm.setup(g, pid, sites)
	sm.set_process(false)
	g.process_mode = Node.PROCESS_MODE_DISABLED  # as slice.gd behind the loading screen
	var p: SitePrefab = sm.build_hub(0)
	for k: int in 3000:
		if sm.probed.get(0, false):
			break
		await get_tree().physics_frame
	assert_true(sm.probed.get(0, false), "the base was checked")
	assert_eq(p.process_mode, Node.PROCESS_MODE_INHERIT, "the base sleeps again with the slice")
	g.process_mode = Node.PROCESS_MODE_INHERIT
	await get_tree().physics_frame
	await get_tree().physics_frame
	var cleared: int = 0
	var left: int = 0
	for c: int in s["cells"]:
		if g.cells.is_dirty(c):
			var d: Vector3 = g.grid.centers[c]
			if sm._solid_above(p.get_world_3d().direct_space_state, p, g.terrain.ground(d), d):
				left += 1
		elif g.grid.distance_m(c, c0) >= 22.0:
			cleared += 1
	gut.p("%s: %d cells cleared under the home base" % [pid, cleared])
	assert_eq(left, 0, "%s: no trash hex has its middle under the base's solids" % pid)
	if pid != "tidewell":  # (its low decks stand on the yard's own core)
		assert_gt(cleared, 0, "%s: hexes under its buildings went clean" % pid)
