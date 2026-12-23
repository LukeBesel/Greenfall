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
