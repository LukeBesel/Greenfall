extends GutTest
## The frame of Rime's side things (planet/planets/rime/fun/): every piece loads, sets up and stays
## silent until something happens. Each piece has its own test beside it (test_rime_fun_<id>.gd).

const Fun := preload("res://planet/planets/rime/fun/fun.gd")
const Outskirts := preload("res://planet/planets/rime/rime_outskirts.gd")


func test_every_listed_piece_loads_and_sets_up() -> void:
	var fun: Node3D = Fun.new()
	fun.call("setup", {"hubs": [Vector3.UP]}, null)
	for id: String in Fun.PIECES:
		assert_true(fun.get("pieces").has(id), "the piece %s is there" % id)
	assert_eq(fun.call("startable"), [], "nothing starts before the world is up")
	fun.free()


func test_a_piece_reads_and_keeps_its_own_state() -> void:
	var piece: Node3D = preload("res://planet/planets/rime/fun/piece.gd").new()
	piece.call("setup", "test_piece", {"hubs": [Vector3(0, 2, 0)]}, null)
	assert_eq(piece.get("hubs")[0], Vector3.UP, "bases are unit directions")
	piece.call("open_in", piece, {"met": 2.0})
	assert_eq(int(piece.get("state")["met"]), 2)
	piece.call("keep")
	assert_eq(int(GameState.flags["rime_fun_test_piece"]["met"]), 2)
	GameState.flags.erase("rime_fun_test_piece")
	piece.free()


class Passing extends "res://planet/planets/rime/fun/piece.gd":
	var began: int = 0
	func _init() -> void:
		event = true
		ready_ = true
	func quiet() -> bool:
		return false
	func can_start() -> bool:
		return true
	func start() -> bool:
		began += 1
		return true


func test_passing_pieces_take_turns() -> void:
	var fun: Node3D = Fun.new()
	var two: Array[Node3D] = [Passing.new(), Passing.new()]
	for i: int in 2:
		var id: String = "p%d" % i
		fun.get("pieces")[id] = two[i]
		fun.add_child(two[i])
		two[i].connect("ended", fun.get("_on_ended").bind(id))
	fun.call("_process", 100.0)
	assert_eq(fun.get("passing"), "", "quiet at first")
	fun.call("_process", 200.0)
	assert_eq(fun.get("passing"), "p0")
	fun.call("_process", 9999.0)
	assert_eq(int(two[1].get("began")), 0, "one at a time")
	two[0].emit_signal("ended", true)
	fun.call("_process", 10.0)
	assert_eq(fun.get("passing"), "", "and some minutes apart")
	fun.call("_process", 9999.0)
	assert_eq(fun.get("passing"), "p1", "then the other one")
	fun.free()
