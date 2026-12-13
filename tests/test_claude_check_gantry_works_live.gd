extends GutTest
## CHECK-verdance-gantry_works-live (issue #98): a far base's Workbench (and Locker) bought in play
## is missing from its robots' obstacle map until the yard is made again (a hop back or a load).
##
## FarYard.build() shows the machine at scale (1, 0.05, 1) and tweens it up ("it rises out of its
## marked spot"), and calls _block(i) in the same call. SphereObstacles.circles() drops a box whose
## height is under MIN_H (0.9 m): the bench's 1.0 m box is 0.05 m tall at that moment, the Locker's
## 2.2 m box 0.11 m. Nothing calls _block again when the tween ends, so the crew routes and parks
## through them. In play (tools/claude/check_steps.gd, Gantry Works live): a Haul Bug idled 0.26 m
## from the Gantry Works field bench's centre, inside its solid, and the robots' map had no circle
## there (the nearest edge 1.36 m off).
##
## The test drives the real FarYard.build() and _stand() with the crew fixture of
## tests/test_sphere_crew.gd; only the SliceOrbit / OrbitCrews holders are bare objects.
## Expected to FAIL at c11b84d9 (test_a_bench_built_in_play_is_an_obstacle_for_the_robots and the
## locker one); the control passes.

var _g5: SphereGrid
var _t5: SphereTerrain
var _orbit: Dictionary
var _flags: Dictionary
var _active: String


func before_all() -> void:
	_g5 = SphereGrid.new()
	_g5.generate(5)
	_g5.radius_m = SphereGrid.radius_for(5, 10.0)
	_t5 = SphereTerrain.new(_g5, 7)


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	_active = HubPlan.active_planet
	GameState.orbit = {"schema": 1}
	HubPlan.active_planet = "verdance"


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	HubPlan.active_planet = _active
	HubPlan.reload()


## A crew on the test globe, a FarYard holding one base's yard root at a cell, the spot's holder
## where FarYard._make puts it (site-local SPOTS position and yaw) and the machine stood by _stand.
func _yard(id: String) -> Dictionary:
	var cells := SphereCells.new(_g5.cell_count())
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
	var so := SliceOrbit.new()
	autofree(so)
	var oc := OrbitCrews.new()
	autofree(oc)
	oc.crew = crew
	so.crews = oc
	var fy := FarYard.new()
	fy.so = so
	var sm := SiteManager.new()  # empty: prefab(i) is null, so the bench's pad-light tween is a no-op
	autofree(sm)
	fy.sm = sm
	fy.planet = "verdance"
	add_child_autofree(fy)
	fy.set_process(false)
	var c: int = _g5.cells_around(100, 2)[10]
	var d: Vector3 = _g5.centers[c]
	var root := Node3D.new()
	root.set("size_m", 90.0)
	add_child_autofree(root)
	root.global_transform = Transform3D(SphereMath.basis_from_up_fwd(d, SphereMath.any_perpendicular(d)), surface.ground(d))
	fy._roots[7] = root
	var spot: Array = FarYard.SPOTS[id]
	var holder := Node3D.new()
	root.add_child(holder)
	holder.transform = Transform3D(Basis(Vector3.UP, float(spot[1])), spot[0])
	fy._stand(7, id, holder)
	var m: Node3D = fy._models["7:%s" % id]
	return {"crew": crew, "fy": fy, "model": m, "surface": surface}


## Is the machine's centre inside a circle of the crew's "faryard7" obstacles?
func _covered(w: Dictionary) -> bool:
	var crew: SphereCrew = w["crew"]
	var at: Vector3 = (w["surface"] as SphereSurface).up_at((w["model"] as Node3D).global_position)
	for ob: Array in (crew._site_obs.get("faryard7", []) as Array):
		if at.angle_to(ob[0]) * crew.surface.radius < float(ob[1]):
			return true
	return false


## The rise is a 0.5 s TRANS_BACK tween (it overshoots past 1.0 before it settles).
func _wait_rise(_w: Dictionary) -> void:
	await get_tree().create_timer(0.8).timeout
	await get_tree().process_frame


func test_a_bench_built_in_play_is_an_obstacle_for_the_robots() -> void:
	var w: Dictionary = _yard("bench")
	assert_true((w["fy"] as FarYard).build(7, "bench", true), "the bench is built")
	await _wait_rise(w)
	assert_almost_eq((w["model"] as Node3D).scale.y, 1.0, 0.01, "it has risen to full height")
	assert_true(_covered(w), "the robots' map has the built bench (circles round it: %d in faryard7)" % (w["crew"] as SphereCrew)._site_obs.get("faryard7", []).size())


func test_a_locker_built_in_play_is_an_obstacle_for_the_robots() -> void:
	var w: Dictionary = _yard("locker")
	assert_true((w["fy"] as FarYard).build(7, "locker", true), "the locker is built")
	await _wait_rise(w)
	assert_true(_covered(w), "the robots' map has the built locker (circles: %d in faryard7)" % (w["crew"] as SphereCrew)._site_obs.get("faryard7", []).size())


## Control: the same machine, its map made again once it stands at full height (what a load or a
## hop back does through FarYard._make): it is covered. So the geometry is right and only the
## moment of _block() is wrong.
func test_control_the_same_bench_is_covered_once_the_map_is_made_again() -> void:
	var w: Dictionary = _yard("bench")
	(w["fy"] as FarYard).build(7, "bench", true)
	await _wait_rise(w)
	(w["fy"] as FarYard)._block(7)
	assert_true(_covered(w), "covered once _block runs on the full-height bench")
