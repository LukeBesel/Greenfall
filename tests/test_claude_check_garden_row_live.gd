extends GutTest
## CHECK-verdance-garden_row-live (issue #98): Garden Row woken with real E, then its Locker bought
## with real E at its spot. The Locker, the last machine bought, never enters the base's robot
## obstacle map: at its centre `_inside_building` was false with 7 circles in faryard9, while the
## Workbench and Bot Bay, bought 0.4+ s apart before the wake, were covered (log:
## docs/qa/claude/CHECK-verdance-garden_row-live_logs/live.txt).
##
## Why: FarYard.build() calls _block(i) while the new machine is at scale (1, 0.05, 1) for its rise;
## SphereObstacles drops boxes under MIN_H 0.9 m. A machine gets into the map only when a LATER
## build (or a load / yard rebuild) runs _block after its rise, so the last one bought stays out.
## Same cause as CHECK-verdance-gantry_works-live (tests/test_claude_check_gantry_works_live.gd);
## this test plays the order a player uses: the bench, a pause, then the Locker.
##
## Real FarYard._stand() and FarYard.build(); the crew fixture of tests/test_sphere_crew.gd; bare
## SliceOrbit / OrbitCrews holders. Expected to FAIL at c11b84d9 on the Locker assert only.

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
func _yard(ids: Array) -> Dictionary:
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
	fy._roots[9] = root
	var models: Dictionary = {}
	for id: String in ids:
		var spot: Array = FarYard.SPOTS[id]
		var holder := Node3D.new()
		root.add_child(holder)
		holder.transform = Transform3D(Basis(Vector3.UP, float(spot[1])), spot[0])
		fy._stand(9, id, holder)
		models[id] = fy._models["9:%s" % id]
	return {"crew": crew, "fy": fy, "models": models, "surface": surface}


## Is the machine's centre inside a circle of the crew's "faryard9" obstacles?
func _covered(w: Dictionary, id: String) -> bool:
	var crew: SphereCrew = w["crew"]
	var at: Vector3 = (w["surface"] as SphereSurface).up_at(((w["models"] as Dictionary)[id] as Node3D).global_position)
	for ob: Array in (crew._site_obs.get("faryard9", []) as Array):
		if at.angle_to(ob[0]) * crew.surface.radius < float(ob[1]):
			return true
	return false


## The rise is a 0.5 s TRANS_BACK tween (it overshoots past 1.0 before it settles).
func _wait_rise(_w: Dictionary) -> void:
	await get_tree().create_timer(0.8).timeout
	await get_tree().process_frame


func test_the_earlier_machine_is_covered_but_the_last_one_bought_is_not() -> void:
	var w: Dictionary = _yard(["bench", "locker"])
	var fy: FarYard = w["fy"]
	assert_true(fy.build(9, "bench", true), "the Workbench is built")
	await get_tree().create_timer(0.8).timeout  # its 0.5 s rise is over
	assert_true(fy.build(9, "locker", true), "then the Locker")
	await get_tree().create_timer(0.8).timeout
	assert_true(_covered(w, "bench"), "the Workbench got into the map when the Locker's build ran _block")
	assert_true(_covered(w, "locker"), "the Locker, bought last, is in the robots' map (circles in faryard9: %d)" % (w["crew"] as SphereCrew)._site_obs.get("faryard9", []).size())
