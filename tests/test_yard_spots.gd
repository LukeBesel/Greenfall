extends GutTest
## The start yard's plan (VerdanceSite.START_YARD_ANCHORS): every machine on ground of its own, and
## the feeder, its belts and the recycler standing on the site's anchors (Stations.seat). The real
## models are measured in the real yard by --yard-spots (tools/yard_spots.gd), which can also stand Lumi
## inside each machine (--yard-spots-inside) and continue an old save (--yard-spots=loaded).

## What each machine covers round its anchor, site-local (measured with --yard-spots, all built).
const GROUND: Dictionary = {
	"bench": Rect2(-1.1, -2.4, 3.0, 4.3), "depot": Rect2(-1.7, -1.7, 3.4, 3.4), "bin": Rect2(-0.9, -0.9, 1.7, 1.7),
	"stations": Rect2(-1.0, -1.0, 2.3, 2.0), "recycler": Rect2(-1.1, -1.8, 2.3, 4.2), "nursery": Rect2(-2.5, -1.7, 5.0, 3.4),
	"locker": Rect2(-0.5, -0.8, 1.0, 1.6), "bot_bay": Rect2(-1.2, -1.6, 2.6, 3.2), "telescope": Rect2(-2.0, -2.4, 4.1, 5.0),
	"signal_tower": Rect2(-0.8, -0.7, 1.6, 1.4), "fabricator": Rect2(-2.4, -2.1, 4.8, 5.3), "generator": Rect2(-0.5, -0.9, 1.0, 1.8),
	"radio": Rect2(-0.4, -1.0, 0.78, 2.05), "camera_bot": Rect2(-0.4, -0.4, 0.8, 0.8), "composter": Rect2(-0.8, -0.8, 1.6, 1.6),
	"lamps_0": Rect2(-0.2, -0.2, 0.4, 0.4), "lamps_1": Rect2(-0.2, -0.2, 0.4, 0.4), "lamps_2": Rect2(-0.2, -0.2, 0.4, 0.4), "lamps_3": Rect2(-0.2, -0.2, 0.4, 0.4),
}
## The parked rocket on the pad, and the sled's place with its post (SledPost, from the pad).
const ROCKET := Rect2(-3.3, -9.9, 6.6, 6.6)
const SLED := Rect2(6.0, -6.0, 3.6, 3.0)


func _ground(nm: String) -> Rect2:
	var at: Vector3 = VerdanceSite.START_YARD_ANCHORS[nm][0]
	var r: Rect2 = GROUND[nm]
	return Rect2(r.position + Vector2(at.x, at.z), r.size)


func test_no_two_machines_share_ground() -> void:
	var all: Dictionary = {"rocket": ROCKET, "sled": SLED}
	for nm: String in GROUND:
		all[nm] = _ground(nm)
	var names: Array = all.keys()
	for i: int in names.size():
		for j: int in range(i + 1, names.size()):
			assert_false((all[names[i]] as Rect2).intersects(all[names[j]]), "%s and %s" % [names[i], names[j]])


func test_every_anchor_of_the_plan_has_a_size_here() -> void:
	for nm: String in VerdanceSite.START_YARD_ANCHORS:
		assert_true(GROUND.has(nm) or nm in ["pod", "shack"], "%s: add its ground to GROUND" % nm)


func test_the_stations_defaults_are_the_plan() -> void:
	var a: Dictionary = VerdanceSite.START_YARD_ANCHORS
	var dep := Transform3D(Basis(Vector3.UP, a["depot"][1]), a["depot"][0])
	var frame: Transform3D = dep * Transform3D(Basis(), -Stations.SCALE_POS)
	assert_almost_eq(frame * Stations.HOPPER_POS, a["stations"][0] as Vector3, Vector3.ONE * 0.01)
	assert_almost_eq(frame * Stations.RECYCLER_POS, a["recycler"][0] as Vector3, Vector3.ONE * 0.01)


func _stations() -> Stations:
	GameState.world.erase("stations")
	var s := Stations.new()
	add_child_autofree(s)
	s._spawn_conveyor()
	s._spawn_recycler()
	return s


func test_the_belts_reach_from_the_hopper_to_the_scale_and_the_recycler() -> void:
	var s := _stations()
	for spots: Array in [[Stations.HOPPER_POS, Stations.RECYCLER_POS], [Vector3(-5.0, 0, 1.0), Vector3(-9.0, 0, -1.0)], [Vector3(4.4, 0, -5.2), Vector3(8.4, 0, -6.0)]]:
		s.seat(spots[0], spots[1])
		var main: Conveyor.Line = s.conveyor.lines["depot"]
		var end: Vector3 = main.pts[-1]
		assert_lt(Vector2(end.x - Stations.SCALE_POS.x, end.z - Stations.SCALE_POS.z).length(), Depot.PAD_RADIUS, "the bale drops on the scale's plate")
		assert_lt(main.pts[0].distance_to(spots[0]), 1.2, "and starts at the pad")
		var up: Conveyor.Line = s.conveyor.lines["recycler"]
		assert_almost_eq(up.pts[-1], s.recycler.transform * Vector3(0, 1.45, 0.62), Vector3.ONE * 0.01, "over the recycler's throat")
		assert_true(s.conveyor.pad_contains(s.conveyor.to_global(spots[0])))


func test_moving_the_feeder_keeps_the_bales_on_its_belts() -> void:
	var s := _stations()
	for k: int in 2:
		var c := JunkCube.create(BigNum.from_float(20.0 + k), {"fill": 1.0, "volume": 12.0})
		assert_true(s.conveyor.restore_bale(c, {"belt_to": "depot", "belt_m": 1.0 + k}))
	s.seat(Vector3(7.0, 0, -0.8), Vector3(11.0, 0, -4.8))
	assert_eq(s.conveyor.held_dicts().size(), 2)
	assert_eq(s.conveyor.hopper_pos(), Vector3(7.0, 0, -0.8))


func test_a_bale_saved_far_along_the_old_longer_belt_still_reaches_the_scale() -> void:
	var s := _stations()
	var line: Conveyor.Line = s.conveyor.lines["depot"]
	var c := JunkCube.create(BigNum.from_float(20.0), {"fill": 1.0, "volume": 12.0})
	assert_true(s.conveyor.restore_bale(c, {"belt_to": "depot", "belt_m": line.total + 3.0}))
	assert_almost_eq(float(line.items[0]["s"]), line.total, 0.001)


func test_a_start_yard_with_a_scale_of_its_own_takes_the_feeder_along() -> void:
	var p := SitePrefab.new()
	autofree(p)
	p.start_yard = true
	p.content = Node3D.new()
	p.add_child(p.content)
	var own := OwnScale.new()
	p.content.add_child(own)
	p.anchors_root = Node3D.new()
	p.add_child(p.anchors_root)
	p._default_anchors()
	var frame: Transform3D = p.anchor_local("depot") * Transform3D(Basis(), -Stations.SCALE_POS)
	assert_almost_eq(p.anchor_local("stations").origin, frame * Stations.HOPPER_POS, Vector3.ONE * 0.01)
	assert_almost_eq(p.anchor_local("recycler").origin, frame * Stations.RECYCLER_POS, Vector3.ONE * 0.01)


func test_the_camp_yards_keep_the_spots_they_had() -> void:
	for planet: String in VerdanceSite.CAMP_YARDS:
		var plan: Dictionary = VerdanceSite.start_yard_plan(planet)
		assert_eq(plan["nursery"][0], Vector3(-7.5, 0, -5.5))
		assert_false(plan.has("recycler"), "it hangs off the scale")
		assert_eq(plan["depot"], VerdanceSite.START_YARD_ANCHORS["depot"])
	assert_eq(VerdanceSite.start_yard_plan("ochre"), VerdanceSite.START_YARD_ANCHORS)
	assert_eq(VerdanceSite.start_yard_plan("tidewell"), VerdanceSite.START_YARD_ANCHORS)


class OwnScale:
	extends Node3D
	func anchors() -> Dictionary:
		return {"depot": [Vector3(5, 0, 3), -PI * 0.5]}
