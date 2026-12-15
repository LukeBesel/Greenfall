extends GutTest
## F149: the way home after leaving the service road. The road as a guide in both
## directions, and which base "home" means. The walk itself, against the real town and
## river, runs in the game: tools/fable/f149/home.tscn.

const Homeward := preload("res://systems/fable/f149/homeward.gd")
const WalkRoute := preload("res://systems/glim/glim_route.gd")
const Map := preload("res://tools/fable/f149/verdance_map.gd")
const HOME := 99758        # Landing Yard's tile in a new Verdance game
const GARDEN_ROW := 160941 # the road's far end (read from the running game by the probe)

var map: RefCounted
var terrain: SphereTerrain
var entry: Vector3
var length_m: float


func before_all() -> void:
	map = Map.new()
	map.build()
	terrain = SphereTerrain.new(map.grid, 4471)
	var road: Dictionary = JourneyGround.cfg()["second"]
	terrain.service_road(map.grid.centers[HOME], map.grid.centers[GARDEN_ROW], float(road["road_clear_m"]), float(road["road_inset_m"]))
	var half := acos(terrain.service_limit)
	entry = terrain.service_mid.rotated(terrain.service_normal, -half)
	length_m = 2.0 * half * terrain.R


func after_all() -> void:
	map.free_map()


func _on_road(frac: float, side_m: float = 0.0) -> Vector3:
	var on := entry.rotated(terrain.service_normal, frac * length_m / terrain.R)
	return terrain.ground((on + terrain.service_normal * (side_m / terrain.R)).normalized())


func _pad(cell: int) -> Vector3:
	return terrain.ground(map.grid.centers[cell])


func test_the_road_is_the_games_own() -> void:
	assert_eq(map.start, HOME)
	assert_gt(terrain.service_clear_m, 0.0)
	assert_almost_eq(length_m, 1799.0, 5.0, "the 1.8 km lane the running game reports (half arc 899.5 m)")
	assert_true(terrain.on_service_road(_on_road(0.5)))
	assert_false(terrain.on_service_road(_on_road(0.5, 60.0)))


func test_outbound_it_is_the_live_aim_and_homeward_the_live_code_has_none() -> void:
	var live := WalkRoute.new()
	live.terrain = terrain
	var none_home := 0
	for f: float in [0.1, 0.25, 0.4, 0.5, 0.6, 0.75, 0.9]:
		var at := _on_road(f)
		var out_live: Vector3 = live.road_turn(at, _pad(GARDEN_ROW))
		var out_mine: Vector3 = Homeward.road_aim(terrain, at, _pad(GARDEN_ROW))
		if f * length_m + 105.0 <= length_m:
			assert_almost_eq(out_mine.distance_to(out_live), 0.0, 0.05, "same aim as the live code at %.0f%%" % (f * 100.0))
		else:
			assert_ne(out_mine, Vector3.ZERO)  # the live aim runs on past the road's end; this one stops at it
		none_home += int(live.road_turn(at, _pad(HOME)) == Vector3.ZERO)
		var home_mine: Vector3 = Homeward.road_aim(terrain, at, _pad(HOME))
		assert_ne(home_mine, Vector3.ZERO, "a road aim toward home at %.0f%%" % (f * 100.0))
		assert_true(terrain.on_service_road(home_mine) or f * length_m <= 105.0, "and it lies on the road")
		var want := maxf(0.0, f * length_m - 105.0)
		assert_almost_eq(entry.angle_to(home_mine.normalized()) * terrain.R, want, 1.0, "105 m back along the road")
	assert_eq(none_home, 7, "the live road guide never answers on the way home (it is one-way)")


func test_off_the_road_it_aims_back_at_the_road_on_either_side() -> void:
	for f: float in [0.3, 0.5, 0.7]:
		for side: float in [-150.0, -60.0, 60.0, 150.0]:
			var at := _on_road(f, side)
			for dest: int in [HOME, GARDEN_ROW]:
				var aim: Vector3 = Homeward.road_aim(terrain, at, _pad(dest))
				assert_true(terrain.on_service_road(aim), "from %.0f m beside the road at %.0f%%" % [side, f * 100.0])
				var along := entry.signed_angle_to(aim.slide(terrain.service_normal).normalized(), terrain.service_normal) * terrain.R
				var want := f * length_m + (32.0 if dest == GARDEN_ROW else -32.0)
				assert_almost_eq(along, want, 2.0, "32 m ahead toward the goal")


func test_no_road_aim_when_the_road_is_no_help() -> void:
	var mid := _on_road(0.5)
	assert_eq(Homeward.road_aim(terrain, mid, _on_road(0.52)), Vector3.ZERO, "goal close by")
	assert_eq(Homeward.road_aim(terrain, _on_road(0.2), _on_road(0.6)), Vector3.ZERO, "goal in the middle of the road, not at an end")
	assert_eq(Homeward.road_aim(terrain, mid, _on_road(1.0, 900.0)), Vector3.ZERO, "goal far off to the side of the far end")
	var bare := SphereTerrain.new(map.grid, 4471)
	assert_eq(Homeward.road_aim(bare, mid, _pad(HOME)), Vector3.ZERO, "no road laid (an old save)")


func test_nearest_base_on_foot_flips_past_halfway_and_the_home_rule_does_not_flutter() -> void:
	var dry := func(c: int) -> bool: return map.state[c] != Map.WATER
	var bases := {HOME: 0, GARDEN_ROW: 9}
	var only_home := {HOME: 0}
	var out_shown: Array[int] = []
	var back_shown: Array[int] = []
	var nearest_line: Array[int] = []
	var worst_seen := 0
	var steps_home := {}
	var steps_far := {}
	var fracs: Array[float] = []
	for i: int in range(1, 20):
		fracs.append(i * 0.05)
	for f: float in fracs:
		var c: int = map.grid.cell_at(_on_road(f))
		var near: Dictionary = Homeward.nearest_base(map.grid, dry, c, bases)
		worst_seen = maxi(worst_seen, int(near["seen"]))
		nearest_line.append(int(near["base"]))
		steps_home[f] = int(Homeward.nearest_base(map.grid, dry, c, only_home)["steps"])
		steps_far[f] = int(Homeward.nearest_base(map.grid, dry, c, {GARDEN_ROW: 9})["steps"])
		assert_gt(int(steps_home[f]), 0, "the first yard can be walked to from %.0f%%" % (f * 100.0))
	# Walking out with the first yard as the last station, then back with Garden Row.
	for f: float in fracs:
		var near := 0 if int(steps_home[f]) <= int(steps_far[f]) else 9
		out_shown.append(Homeward.home_for(near, mini(int(steps_home[f]), int(steps_far[f])), 0, int(steps_home[f])))
		back_shown.append(Homeward.home_for(near, mini(int(steps_home[f]), int(steps_far[f])), 9, int(steps_far[f])))
	gut.p("F149 nearest base along the road (5%% steps): %s" % [nearest_line])
	gut.p("F149 home shown walking out (last station 0): %s" % [out_shown])
	gut.p("F149 home shown walking back (last station 9): %s; widest search %d tiles" % [back_shown, worst_seen])
	assert_eq(nearest_line[0], 0)
	assert_eq(nearest_line[-1], 9)
	var changes := func(a: Array[int]) -> int:
		var n := 0
		for i: int in range(1, a.size()):
			n += int(a[i] != a[i - 1])
		return n
	assert_eq(changes.call(nearest_line), 1, "nearest on foot changes once, about halfway")
	assert_eq(changes.call(out_shown), 1, "home changes once on the way out")
	assert_eq(changes.call(back_shown), 1, "and once on the way back")
	assert_gt(out_shown.find(9), nearest_line.find(9), "later than the bare nearest-base flip on the way out")
	assert_lt(back_shown.find(9), nearest_line.find(9), "and earlier on the way back: a band in between where neither walk flips")
	assert_lt(worst_seen, 12000, "the search stays bounded")
	# Cut off: a base that cannot be walked to is never chosen over one that can.
	assert_eq(Homeward.home_for(0, 40, 9, -1), 0)
	assert_eq(Homeward.home_for(-1, -1, 9, -1), 9, "nothing reachable: keep the last station")
	var island := func(_c: int) -> bool: return false
	assert_eq(int(Homeward.nearest_base(map.grid, island, map.grid.cell_at(_on_road(0.5)), bases)["base"]), -1)
