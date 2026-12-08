extends GutTest
## Faults found in long headless autoplay soaks (--autoplay --soak, 8 Dec). Each test fails
## before its fix.

const R: float = 1840.0


## An input source that takes Lumi out of play inside his own tick, as a boarding does
## (HubHop: process_mode DISABLED, which takes his body out of the physics space at once).
class BoardingInput:
	extends FeelProbe.FeelInput
	var lumi: Patch
	var board: bool = false

	func update(_delta: float) -> void:
		if board and lumi != null:
			lumi.process_mode = Node.PROCESS_MODE_DISABLED


## Soak: 'ERROR: Parameter "space" is null. at: body_test_motion', from SphereMotor.step under
## Patch._physics_process, at every rocket launch the autoplay bot started. The bot is Lumi's
## input source: it boards the rocket inside input.update(), and the rest of that tick moved a
## body that was no longer in a physics space.
func test_lumi_does_not_move_in_the_tick_he_is_taken_out_of_play() -> void:
	var lumi := Patch.new()
	var inp := BoardingInput.new()
	inp.world_space = true
	inp.lumi = lumi
	lumi.input = inp
	lumi.enable_sphere(SphereSurface.new(R), null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)
	for k: int in 30:
		await get_tree().physics_frame
	inp.stick = Vector3(0.0, 0.0, -1.0)
	for k: int in 10:
		await get_tree().physics_frame
	assert_gt(lumi.sphere_motor.hv.length(), 0.5, "he walks while in play")
	var hv0: Vector3 = lumi.sphere_motor.hv
	var p0: Vector3 = lumi.global_position
	inp.board = true
	for k: int in 3:
		await get_tree().physics_frame
	assert_eq(lumi.process_mode, Node.PROCESS_MODE_DISABLED)
	assert_eq(lumi.sphere_motor.hv, hv0, "the motor did not step after the boarding")
	assert_eq(lumi.global_position, p0, "nor did he move")


# --- A Haul Bug's load at the conveyor's hopper ------------------------------------------------

var _g5: SphereGrid
var _t5: SphereTerrain


## A crew on a small globe with the conveyor built at its hub, and a Haul Bug by the hopper.
func _crew_at_a_conveyor() -> Dictionary:
	if _g5 == null:
		_g5 = SphereGrid.new()
		_g5.generate(5)
		_g5.radius_m = SphereGrid.radius_for(5, 10.0)
		_t5 = SphereTerrain.new(_g5, 7)
	var cells := SphereCells.new(_g5.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.refresh_all()
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	var up: Vector3 = _g5.centers[100]
	lumi.global_position = surface.ground(up)
	crew.focus = lumi
	var st := Stations.new()
	add_child_autofree(st)
	st.global_transform = Transform3D(SphereMath.basis_from_up_fwd(up, SphereMath.any_perpendicular(up)), surface.ground(up))
	Research.grant("conveyor")
	GameState.world["hub_level"] = 5
	assert_true(st.build("conveyor"), "the conveyor is built")
	st.conveyor.set_process(false)  # the belt takes nothing while the test looks
	var cubes: Array[JunkCube] = []
	crew.add_cube_fn = func(c: JunkCube) -> void:
		add_child_autofree(c)
		cubes.append(c)
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	(u["bot"] as Node3D).global_position = st.conveyor._g(st.conveyor.hopper_pos() + Vector3(1.6, 0.0, 0.0))
	return {"crew": crew, "unit": u, "conveyor": st.conveyor, "cubes": cubes}


func _unload(w: Dictionary, n: int) -> void:
	var u: Dictionary = w["unit"]
	for k: int in n:
		(u["carry"] as Array).append(10.0)
	u["drop"] = "conveyor"
	u["mode"] = "to_depot"
	(w["crew"] as SphereCrew)._arrive(u)


## Soak: '[bales] WARN 9 bales in the air (top 7.5 m); 9 bales on an E spot' on the home pad, again
## and again, with 'base 1: 43 waiting'. A Haul Bug stacked its whole load in one column on the
## hopper (0.7 m apart): the column fell over, the bales lay round the pad, the crew took them
## back and the Haul Bugs fetched and stacked them again.
func test_a_haul_bug_lays_its_load_on_the_hopper_pad_not_in_a_tower() -> void:
	var cur: Dictionary = GameState.currencies.duplicate()
	var flags: Dictionary = GameState.flags.duplicate(true)
	var world: Dictionary = GameState.world
	var ups: Dictionary = GameState.upgrades.duplicate()
	var stats: Dictionary = GameState.stats.duplicate(true)
	GameState.currencies = {}
	GameState.flags = {}
	GameState.world = {}
	GameState.upgrades = {}
	GameState.stats = {}
	GameState.add_currency("cubes", BigNum.from_float(1.0e7))
	GameState.add_currency("parts", BigNum.from_float(1.0e6))
	var w: Dictionary = _crew_at_a_conveyor()
	var crew: SphereCrew = w["crew"]
	var cv: Conveyor = w["conveyor"]
	var cubes: Array[JunkCube] = w["cubes"]
	var cashed0: float = crew.cashed
	_unload(w, 7)
	assert_between(cubes.size(), 1, 4, "the pad takes what lies on it side by side")
	for c: JunkCube in cubes:
		assert_true(cv.pad_contains(c.global_position), "a bale put down is on the hopper's pad (the belt takes it, the crew leaves it): %s" % str(cv._l(c.global_position)))
		assert_lt(cv._l(c.global_position).y, 1.3, "and not up in the air")
	for i: int in cubes.size():
		for j: int in range(i + 1, cubes.size()):
			assert_gt(cubes[i].global_position.distance_to(cubes[j].global_position), 0.66, "no bale inside another")
	assert_almost_eq(crew.cashed - cashed0, 10.0 * (7 - cubes.size()) * Hub.trade_mult(), 0.01, "the rest of the load is sold, none lost")
	assert_eq((w["unit"]["carry"] as Array).size(), 0, "the Haul Bug is empty")
	# The next load while those still lie there: nothing on top of them.
	var n1: int = cubes.size()
	_unload(w, 7)
	assert_eq(cubes.size(), n1, "a full pad takes no more")
	assert_almost_eq(crew.cashed - cashed0, 10.0 * (14 - n1) * Hub.trade_mult(), 0.01, "that load is sold")
	GameState.currencies = cur
	GameState.flags = flags
	GameState.world = world
	GameState.upgrades = ups
	GameState.stats = stats


# --- A bale on an island ------------------------------------------------------------------------

## Soak, 77 bot minutes on: '[crew] no path: Fuse-66 haul to_bale from cell 99758 ... to cell 25185
## (state 1 blocked false, 0 open nbrs)', again every few seconds from both home Haul Bugs, and
## '[soak] WARN robot ... (haulbug) stuck'. The bale lay on a land hex with lake on every side.
func test_haulbug_fetches_a_bale_on_an_island() -> void:
	if _g5 == null:
		_g5 = SphereGrid.new()
		_g5.generate(5)
		_g5.radius_m = SphereGrid.radius_for(5, 10.0)
		_t5 = SphereTerrain.new(_g5, 7)
	var cells := SphereCells.new(_g5.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.refresh_all()
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var ring3: PackedInt32Array = _g5.cells_around(100, 3)
	var isle: int = ring3[ring3.size() - 1]
	var lake: int = -1
	for c: int in _g5.neighbors(isle):
		cells.state[c] = 5
		lake = c
	assert_eq(cells.state[isle], 1, "the island is land")
	assert_false(crew.route(100, isle, "haul").is_empty(), "a route to a bale on the island (to the shore across from it)")
	assert_false(crew.route(isle, 100, "haul").is_empty(), "a route for a Haul Bug standing on the island")
	var shore: int = _g5.cell_at(crew._shore_of(lake))
	assert_ne(shore, isle, "a Skimmer's bale does not go on the island")
	assert_ne(cells.state[shore], 5, "it goes on land")
	assert_false(crew.route(100, shore, "haul").is_empty(), "where a Haul Bug can drive")
	crew._bale_seq += 1
	crew.bales.append({"id": crew._bale_seq, "cell": isle, "dir": _g5.centers[isle], "value": 50.0, "units": 12.0, "claimed": "", "info": SphereBales.bale_info(12.0), "raw": 50.0})
	crew.spawn("haulbug", 0, 100)
	var c0: float = crew.cashed
	crew.run_far(600.0, 1.0)
	assert_eq(crew.bales.size(), 0, "the bale on the island was fetched")
	assert_gt(crew.cashed, c0, "and sold")


# --- A Haul Bug that cannot get to its bale -------------------------------------------------------

## Soak: '[soak] WARN robot Rivet-42 (haulbug) stuck at cell 100362 mode to_bale' every minute for
## ten minutes. After a stall the Haul Bug dropped its bale and took the same one again at once.
func test_a_stalled_haul_bug_takes_another_bale() -> void:
	if _g5 == null:
		_g5 = SphereGrid.new()
		_g5.generate(5)
		_g5.radius_m = SphereGrid.radius_for(5, 10.0)
		_t5 = SphereTerrain.new(_g5, 7)
	var cells := SphereCells.new(_g5.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.refresh_all()
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var lumi := Node3D.new()
	add_child_autofree(lumi)
	lumi.global_position = surface.ground(_g5.centers[100])
	crew.focus = lumi
	var ring: PackedInt32Array = _g5.cells_around(100, 2)
	var near_cell: int = ring[1]
	var far_cell: int = ring[ring.size() - 1]
	for c: int in [near_cell, far_cell]:
		crew._bale_seq += 1
		crew.bales.append({"id": crew._bale_seq, "cell": c, "dir": _g5.centers[c], "value": 50.0, "units": 12.0, "claimed": "", "info": SphereBales.bale_info(12.0)})
	var near_id: int = int(crew.bales[0]["id"])
	var far_id: int = int(crew.bales[1]["id"])
	var u: Dictionary = crew.spawn("haulbug", 0, 100)
	assert_not_null(u["bot"], "a real Haul Bug, near Lumi")
	# The crew thinks, the Haul Bug's body never moves (as wedged against a wall).
	var first: int = -1
	var after: int = -1
	var t: float = 0.0
	while t < SphereCrew.STALL_S + 12.0 and after < 0:
		crew.tick(0.1)
		t += 0.1
		if str(u["mode"]) == "to_bale":
			if first < 0:
				first = int(u["bale"])
			elif t > SphereCrew.STALL_S + 4.0:
				after = int(u["bale"])
	assert_eq(first, near_id, "it goes for the nearest bale first")
	assert_eq(after, far_id, "after the stall it goes for the other bale, not the same one again")


# --- A bale Lumi left where no Haul Bug can get to it ------------------------------------------------

class BaleWorld extends Node3D:
	var _cubes_root: Node3D
	var depot: Node3D = null


## Soak: a Haul Bug stalled 10 m from a bale of Lumi's that lay in a nook between buildings (inside
## their keep-off circles on every side), dropped it and went for it again, for minutes. Such a
## bale stays Lumi's; one beside a single wall is still fetched.
func test_haulers_leave_a_bale_shut_in_by_buildings_to_lumi() -> void:
	if _g5 == null:
		_g5 = SphereGrid.new()
		_g5.generate(5)
		_g5.radius_m = SphereGrid.radius_for(5, 10.0)
		_t5 = SphereTerrain.new(_g5, 7)
	var cells := SphereCells.new(_g5.cell_count())
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	var w := BaleWorld.new()
	add_child_autofree(w)
	w._cubes_root = Node3D.new()
	w.add_child(w._cubes_root)
	var crew := SphereCrew.new()
	w.add_child(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.world = w
	crew.set_process(false)
	crew.bale_view.set_process(false)
	var lumi := Node3D.new()
	w.add_child(lumi)
	var d0: Vector3 = _g5.centers[100]
	lumi.global_position = surface.ground(d0)
	crew.focus = lumi
	crew.spawn("haulbug", 0, 100)
	var side: Vector3 = SphereMath.any_perpendicular(d0)
	# Two bales, 30 m apart: one in a ring of building circles (r 2 m, as the soak's: 1.3 to 4.9 m
	# round the bale), one 2.6 m from a single circle's centre (leaning on one wall).
	var nook: Vector3 = SphereMath.advance(d0, side, 15.0 / surface.radius)[0]
	var wall: Vector3 = SphereMath.advance(d0, -side, 15.0 / surface.radius)[0]
	var circles: Array = []
	for k: int in 8:
		var out: Vector3 = SphereMath.any_perpendicular(nook).rotated(nook, float(k) / 8.0 * TAU)
		circles.append([SphereMath.advance(nook, out, 2.6 / surface.radius)[0], 2.0])
	circles.append([SphereMath.advance(wall, SphereMath.any_perpendicular(wall), 2.6 / surface.radius)[0], 2.0])
	crew.swarm.obstacles = circles
	assert_false(crew.hauler_can_reach(nook), "no Haul Bug gets to the nook")
	assert_true(crew.hauler_can_reach(wall), "one gets to the bale by the wall")
	var cubes: Array[JunkCube] = []
	for at: Vector3 in [nook, wall]:
		var c := JunkCube.create(BigNum.from_float(40.0), SphereBales.bale_info(10.0))
		w._cubes_root.add_child(c)
		c.freeze = true
		c.global_position = surface.ground(at) + at * 0.3
		cubes.append(c)
	assert_eq(crew.bale_view.adopt_loose(5.0), 1, "the haulers take the one they can get to")
	assert_eq(cubes[0].get_parent(), w._cubes_root, "the bale in the nook stays Lumi's")
	assert_eq(cubes[1].get_parent(), crew.bale_view, "the bale by the wall is the crew's")
	assert_eq(crew.bales.size(), 1)


# --- A Skimmer's bale in the middle of a wide lake -------------------------------------------------

## Soak (reloaded at 90 bot minutes, 20 more played): '[crew] no path: Piston-50 haul to_bale ... to
## cell 100200 (state 5 blocked false, 0 open nbrs)' for four bales, again and again. A shore was
## looked for 4 hexes round a lake hex; the lake was wider, so the Skimmer's bale went on the water.
func test_a_skimmers_bale_reaches_the_shore_of_a_wide_lake() -> void:
	if _g5 == null:
		_g5 = SphereGrid.new()
		_g5.generate(5)
		_g5.radius_m = SphereGrid.radius_for(5, 10.0)
		_t5 = SphereTerrain.new(_g5, 7)
	var cells := SphereCells.new(_g5.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.refresh_all()
	var surface := SphereSurface.new(_g5.radius_m)
	surface.height_fn = _t5.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return _g5.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return _g5.centers[c]
	var crew := SphereCrew.new()
	crew.visuals = false
	add_child_autofree(crew)
	crew.setup(_g5, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = 100
	crew.depot_cell = 100
	var far: PackedInt32Array = _g5.cells_around(100, 12)
	var mid: int = far[far.size() - 1]
	for c: int in _g5.cells_around(mid, 6):  # a lake 13 hexes across
		cells.state[c] = 5
	assert_ne(cells.state[100], 5, "the hub is on land")
	var shore: int = _g5.cell_at(crew._shore_of(mid))
	assert_ne(cells.state[shore], 5, "the Skimmer's bale goes on land, not on the water")
	assert_false(crew.route(100, shore, "haul").is_empty(), "where a Haul Bug can drive")
	assert_false(crew.route(100, mid, "haul").is_empty(), "a bale left in the middle of the lake by an older save still has a route (to the shore)")
