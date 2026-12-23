extends GutTest
## A bird in reach never takes E from work: "scatter crumbs" gives way to every thing of the job.


class FakeShards:
	extends Node
	var here: int = -1
	func nearby(_p: Vector3) -> int:
		return here


class FakePress:
	extends Node
	var here: bool = false
	func near(_p: Vector3) -> bool:
		return here


class FakeWorld:
	extends Node3D
	var field: HexField
	var hub_index: int = 0
	var interactables: Interactables
	var composter: FakePress
	var shards: FakeShards
	var bench: bool = false
	func near_bench() -> bool:
		return bench


var _radius: float


func before_each() -> void:
	_radius = JunkCube.planet_radius
	JunkCube.planet_radius = 0.0


func after_each() -> void:
	JunkCube.planet_radius = _radius


func test_crumbs_give_way_to_work() -> void:
	var w := FakeWorld.new()
	w.field = HexField.new(1, 10.0, 3)
	w.interactables = Interactables.new()
	w.composter = FakePress.new()
	w.shards = FakeShards.new()
	for n: Node in [w.interactables, w.composter, w.shards]:
		w.add_child(n)
	add_child_autofree(w)
	var fa := Fauna.new()
	fa.world = w
	w.add_child(fa)
	fa.set_process(false)
	fa._setup_feeding()
	var bird := Fauna.Animal.new()
	bird.sp = "pigeon"
	bird.kind = "bird"
	bird.hex = 0
	bird.pos = Vector3(0.6, 0, 0)
	bird.target = bird.pos
	fa.animals.append(bird)
	fa._lumi_pos = Vector3.ZERO
	fa._feed_tick(1.0)
	assert_eq(fa._feed_target, bird, "the bird can be fed")
	var ia: Interactables = w.interactables
	assert_eq(ia.nearest(Vector3.ZERO).get("node"), fa._feed_anchor, "alone with the bird: crumbs")
	# What has no entry of its own is asked after the entries (SliceOrbit.try_interact).
	w.bench = true
	assert_eq(ia.nearest(Vector3.ZERO), {}, "at the workbench E is the bench's")
	w.bench = false
	w.composter.here = true
	assert_eq(ia.nearest(Vector3.ZERO), {}, "at the compost press E is the press's")
	w.composter.here = false
	w.shards.here = 0
	assert_eq(ia.nearest(Vector3.ZERO), {}, "at a memory shard E reads it")
	w.shards.here = -1
	assert_eq(ia.nearest(Vector3.ZERO).get("node"), fa._feed_anchor, "and crumbs again")
	# A build spot farther off than the bird keeps E.
	var spot := Node3D.new()
	w.add_child(spot)
	spot.position = Vector3(-2, 0, 0)
	ia.register(spot, 3.0, "E   Build here", func() -> void: pass)
	assert_eq(ia.nearest(Vector3.ZERO).get("node"), spot, "the build spot keeps E")
