extends GutTest
## [rime-yard] The start yard at Rime's Drill Camp: every machine on ground of its own, the camp round it.
## The real models are measured by --yard-spots --orbit-planet=rime (tools/yard_spots.gd).

const Spots := preload("res://tests/test_yard_spots.gd")

var _site: RimeHubSite


func before_each() -> void:
	var root := Node3D.new()
	add_child_autofree(root)
	_site = RimeHubSite.place("hub_camp", root, 0, 0.0, {"seed": 70883})  # the game's own layout


func _rect(r: Rect2) -> PackedVector2Array:
	return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])


func test_the_machines_stand_where_the_plan_says() -> void:
	var spots: Dictionary = _site.anchors()
	var plan: Dictionary = VerdanceSite.start_yard_plan("rime")
	for nm: String in plan:
		assert_true(spots.has(nm), nm)
		assert_eq(spots.get(nm), plan[nm], nm)
	assert_true(spots.has("rocket_pad"))


## Lumi (1.1 m) gets round every machine: no cabin, tank, lamp post or floe nearer than that.
func test_no_camp_wall_stands_at_a_machine() -> void:
	var walls: Array = _site._wall_outlines()
	assert_gt(walls.size(), 15, "the camp's walls were looked at")
	var grounds: Dictionary = {"rocket": Spots.ROCKET, "sled": Spots.SLED}
	for nm: String in Spots.GROUND:
		var at: Vector3 = VerdanceSite.START_YARD_ANCHORS[nm][0]
		grounds[nm] = Rect2((Spots.GROUND[nm] as Rect2).position + Vector2(at.x, at.z), (Spots.GROUND[nm] as Rect2).size)
	for nm: String in grounds:
		for w: Array in walls:
			assert_gt(RimeHubSite._gap(_rect(grounds[nm]), w[0]), 1.2, "%s and the wall at %s" % [nm, w[1]])


func test_the_museums_ground_is_free() -> void:
	var hall: PackedVector2Array = _rect(Museum.ground("rime"))
	for w: Array in _site._wall_outlines():
		assert_gt(RimeHubSite._gap(hall, w[0]), 1.2, "the wall at %s" % w[1])


## The heat duct over the way north has no wall: it must hang over everybody's head.
func test_the_duct_hangs_over_lumis_head() -> void:
	assert_gt(RimeHubSite.DUCT_M - 0.55, YardSpots.HEAD_M)
