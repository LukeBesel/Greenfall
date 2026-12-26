extends GutTest
## Lumi looks for a bale to pick up several times a frame. Late in the game hundreds lie about: those far
## out of reach are passed over at once, and the bale he finds is the same as with a look at every one.

class Yard extends Node3D:
	var interactables: Interactables
	var objectives: Objectives
	var field = null
	var view = null
	var events = null
	var litter = null
	var depot = null

	func near_bench() -> bool:
		return false

	func bench_pos() -> Vector3:
		return Vector3.FORWARD * 20.0

	func try_interact(_player: Patch) -> void:
		pass

	func interact_prompt(_player: Patch) -> String:
		return ""

	func add_cube(cube: JunkCube) -> void:
		add_child(cube)

	func salvage_materials(_kind: String, _volume: float) -> void:
		pass


class Looker extends Patch:
	var looked: int = 0

	func _pickup_score(c: JunkCube) -> float:
		looked += 1
		return super(c)


var yard: Yard
var player: Looker


func before_each() -> void:
	yard = Yard.new()
	add_child_autofree(yard)
	player = Looker.new()
	player.world = yard
	player.input = FeelProbe.FeelInput.new()
	yard.add_child(player)
	player.set_physics_process(false)


func _bale(at: Vector3) -> JunkCube:
	var bale := JunkCube.create(BigNum.from_float(16.0), {})
	yard.add_cube(bale)
	bale.position = at
	return bale


func test_bales_far_out_of_reach_are_not_weighed() -> void:
	for i: int in 60:
		_bale(Vector3.FORWARD.rotated(Vector3.UP, i * 0.7) * (6.0 + i))
	player.looked = 0
	assert_null(player.nearest_loose_cube())
	assert_eq(player.looked, 0, "nothing in reach: nothing to weigh")
	var near := _bale(Vector3(0.3, 0.3, -1.0))
	assert_same(player.nearest_loose_cube(), near)
	assert_eq(player.looked, 1, "only the bale beside him")


func test_he_finds_the_same_bale_as_a_look_at_every_one() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 24
	var bales: Array[JunkCube] = []
	for i: int in 4:
		bales.append(_bale(Vector3.ZERO))
	var found: int = 0
	for turn: int in 80:
		player.rotation.y = rng.randf_range(-PI, PI)
		for b: JunkCube in bales:  # high and low ones too: height counts half
			b.position = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).normalized() * rng.randf_range(1.5, 6.0)
		var want: JunkCube = null
		var least: float = Patch.PICKUP_RANGE
		for b: JunkCube in bales:
			var score: float = player._pickup_score(b)
			if score < least:
				least = score
				want = b
		found += 1 if want else 0
		assert_same(player.nearest_loose_cube(), want, "turn %d" % turn)
	assert_gt(found, 5, "bales in reach were among them")
	assert_lt(found, 80, "and turns with none")
