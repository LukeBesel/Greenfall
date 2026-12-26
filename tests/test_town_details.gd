extends GutTest
## Isolate the builders' choices with a few lots and real clearance checks.
## The full sites are exercised separately by the base look suites.

const StreetKit := preload("res://planet/sites/character/town_look.gd")
const LandingLook := preload("res://planet/sites/character/landing_yard.gd")
const GreenLook := preload("res://planet/sites/character/green_look.gd")
const SignalLook := preload("res://planet/sites/character/signal_heights.gd")
const DepotLook := preload("res://planet/sites/character/bus_depot.gd")
const FairLook := preload("res://planet/sites/character/fairground.gd")


class TinyTown extends BaseCharacter:
	var lots: Dictionary = {}
	var puddles: Array[Vector2] = []
	var inlet := 0.0

	func lot(key: Vector2i) -> Rect2:
		var rect := Rect2(Vector2(key) * 40.0 - Vector2(10, 10), Vector2(20, 20))
		lots[key] = {"rect": rect, "type": CityLayout.Block.BUILDINGS, "buildings": [{"height": 8}]}
		return rect

	func blocks() -> Dictionary:
		return lots

	func wet(x: float, z: float) -> bool:
		return Vector2(x, z) in puddles or (x >= 40.0 and absf(z) < inlet)


## All the other pavement has already been taken.
class ClockCorner extends BaseCharacter:
	func is_free(r: Rect2, margin: float = 1.0) -> bool:
		return r.size.is_equal_approx(Vector2.ONE) and super.is_free(r, margin)


func test_default_look_leaves_the_shared_town_alone() -> void:
	var yard: TinyTown = autofree(TinyTown.new())
	var street := yard.lot(Vector2i.UP)
	yard.keep_off(street)
	var original := yard.blocks().duplicate(true)
	var look := BaseLook.new()
	look.plan(yard)
	look.build(yard)
	look.set_state(yard, "repaired", 3)
	assert_eq_deep(yard.blocks(), original)
	assert_eq(yard.foot.size(), 1)
	assert_has(yard.foot, street)
	assert_eq(yard.get_child_count(), 0)


func test_the_clock_moves_across_the_north_lane_when_its_first_corner_is_taken() -> void:
	var yard: ClockCorner = autofree(ClockCorner.new())
	yard.keep_off(Rect2(8.7, -24.7, 1.0, 1.0))
	var landing := LandingLook.new()
	landing._main_street(yard, StreetKit.Batch.new(23), 1.0)
	assert_true(yard.solids.is_empty(), "no second clock south of the yard")
	landing._main_street(yard, StreetKit.Batch.new(23), -1.0)
	assert_eq(yard.solids.size(), 1)
	if yard.solids.size() == 1:
		var at: Vector3 = yard.solids[0][0]
		assert_true(at.is_equal_approx(Vector3(-9.2, 0, -24.2)))


func test_lamps_and_blossom_arrive_at_level_four_and_survive_repeated_state_changes() -> void:
	var yard: BaseCharacter = autofree(BaseCharacter.new())
	var garden := GreenLook.new()
	yard._builder = garden
	var lamp := OmniLight3D.new()
	var blossom := Node3D.new()
	var leaves := Node3D.new()
	var twigs := Node3D.new()
	for part: Node3D in [lamp, blossom, leaves, twigs]:
		yard.add_child(part)
	garden.lights.append(lamp)
	garden.bloom.append(blossom)
	garden.green.append(leaves)
	garden.dead.append(twigs)
	for level: int in [3, 4, 5, 2, 1]:
		yard.set_level(level)
		assert_eq(lamp.visible, level >= 4)
		assert_eq(blossom.visible, level >= 4)
		assert_eq(leaves.visible, level >= 2)
		assert_eq(twigs.visible, level == 1)


func test_observatory_skips_a_wet_centre_and_leaves_the_other_towers() -> void:
	var yard: TinyTown = autofree(TinyTown.new())
	var north := yard.lot(Vector2i.UP)
	yard.puddles.append(north.get_center())
	yard.lot(Vector2i.LEFT)
	yard.lot(Vector2i.RIGHT)
	var heights := SignalLook.new()
	heights.plan(yard)
	assert_eq(heights._obs, Vector2i.RIGHT)
	var chosen: Dictionary = yard.lots[Vector2i.RIGHT]
	assert_eq(chosen["type"], CityLayout.Block.VACANT)
	assert_true(chosen["buildings"].is_empty())
	assert_true(chosen.get("character", false))
	for key: Vector2i in [Vector2i.UP, Vector2i.LEFT]:
		assert_eq(yard.lots[key]["buildings"].size(), 1)


func test_depot_reserves_two_dry_parking_lots_in_camera_order() -> void:
	var yard: TinyTown = autofree(TinyTown.new())
	var wet_corner := yard.lot(Vector2i(1, -1))
	yard.puddles.append(wet_corner.end)
	yard.lot(Vector2i.RIGHT)
	yard.lot(Vector2i(-1, -1))
	var north := yard.lot(Vector2i.UP)
	var depot := DepotLook.new()
	depot.plan(yard)
	assert_eq(depot._garage, Vector2i.UP)
	assert_eq(depot._park, Vector2i(-1, -1))
	assert_true(depot._frame(north).basis.z.is_equal_approx(Vector3.BACK), "bays face the yard")
	for key: Vector2i in [Vector2i.UP, Vector2i(-1, -1)]:
		assert_eq(yard.lots[key]["type"], CityLayout.Block.PARKING)
		assert_true(yard.lots[key]["buildings"].is_empty())
		assert_true(yard.lots[key].get("character", false))
	for key: Vector2i in [Vector2i(1, -1), Vector2i.RIGHT]:
		assert_eq(yard.lots[key]["buildings"].size(), 1)


func test_pier_needs_water_under_both_edges_and_a_walkable_deck() -> void:
	var yard: TinyTown = autofree(TinyTown.new())
	var fair := FairLook.new()
	yard.inlet = 1.0
	assert_false(fair._pier(yard, StreetKit.Batch.new(17)), "only the centre line is wet")
	assert_true(yard.solids.is_empty())
	yard.inlet = 3.0
	assert_true(fair._pier(yard, StreetKit.Batch.new(17)))
	assert_eq(yard.solids.size(), 5, "four lamps and the deck")
	if yard.solids.size() == 5:
		var deck: Array = yard.solids.back()
		var at: Vector3 = deck[0]
		var size: Vector3 = deck[1]
		assert_true(at.is_equal_approx(Vector3(51, -0.4, 0)))
		assert_true(size.is_equal_approx(Vector3(3.2, 0.64, 24)))
		assert_almost_eq(at.y + size.y, 0.24, 0.0001)
