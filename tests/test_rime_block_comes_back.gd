extends GutTest
## The sliding blocks (planet/planets/rime/tales/hall.gd): a block taken back out of a melt hole stands on the
## board and can be seen, also when the bell rings while it still sinks. The rest of the chapter is held by
## tests/test_rime_hall.gd.

const Hall := preload("res://planet/planets/rime/tales/hall.gd")
const BOARD: int = 4        # its first push, piece 0 to the right, ends in a hole
const SUNK_S: float = 1.2   # longer than a block takes to sink


class Land extends Node3D:
	func is_settled() -> bool:
		return true
	func clear_disc(_dir: Vector3, _r: float) -> void:
		pass


class Card extends Objectives:
	func _ready() -> void:
		pass
	func _process(_delta: float) -> void:
		pass


class World extends Node3D:
	var patch: Node3D
	var objectives: Objectives
	var interactables: Interactables


var _old: Array
var hall: Hall


func before_each() -> void:
	_old = [GameState.flags, GameState.stats, PlanetCfg.current]
	GameState.flags = {}
	GameState.stats = {}
	_open()


func after_each() -> void:
	GameState.flags = _old[0]
	GameState.stats = _old[1]
	PlanetCfg.current = _old[2]


## The chapter in a bare world, with the board laid and Lumi beside it.
func _open() -> void:
	var world := World.new()
	add_child_autofree(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	world.objectives = Card.new()
	world.add_child(world.objectives)
	world.patch = Node3D.new()
	world.add_child(world.patch)
	var land := Land.new()
	world.add_child(land)
	var grid := SphereGrid.for_freq(40, 20.0)
	hall = Hall.new()
	hall.setup("hall", {"hubs": [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP], "grid": grid, "terrain": SphereTerrain.new(grid)}, land)
	hall.set_process(false)
	world.add_child(hall)
	world.patch.global_position = Vector3.UP * hall.terrain.R
	hall.open_in(world, {"ice": {"hall": [0.0, 1.0, 0.0, 26.0]}})
	hall._tend()
	GameState.stats["rime_hall_bell"] = 1
	for k: int in BOARD:
		GameState.stats[Hall.key_of(k)] = (hall.boards[k]["marks"] as Array).size()
	hall._tend()
	world.patch.global_position = hall._ice.at(Vector2(0, 24))
	_run()


## Lets the blocks come to rest. No frame passes, so a block that sinks has only begun to.
func _run(seconds: float = 4.0) -> void:
	for i: int in int(seconds * 20.0):
		hall._live(0.05)


func _push_into_the_hole() -> void:
	hall.push(0, 0)
	_run()
	assert_lt(int(hall.state["at"][0]), 0, "set-up: the block lies in the hole")


func _assert_it_stands_there(when: String) -> void:
	var node: Node3D = hall._blocks[0]["node"]
	assert_eq(hall.state["at"], hall.boards[BOARD]["start"], "the push is taken back, " + when)
	assert_true(node.visible, "the block can be seen, " + when)
	assert_almost_eq(node.position.y, 0.0, 0.05, "it stands on the ice, " + when)


func test_a_block_taken_back_while_it_sinks_can_be_seen() -> void:
	assert_eq(int(hall.state["board"]), BOARD, "set-up: the board is laid")
	_push_into_the_hole()
	hall._ring()
	_run()
	_assert_it_stands_there("at once")
	await wait_seconds(SUNK_S)
	_assert_it_stands_there("and when it would have sunk")


func test_it_still_sinks_out_of_sight_and_comes_back_later() -> void:
	_push_into_the_hole()
	hall._ring()
	_run()
	_push_into_the_hole()  # the second time it is left alone
	await wait_seconds(SUNK_S)
	assert_false((hall._blocks[0]["node"] as Node3D).visible, "a block left in the hole is gone from sight")
	hall._ring()
	_run()
	await wait_seconds(SUNK_S)
	_assert_it_stands_there("long after it sank")
