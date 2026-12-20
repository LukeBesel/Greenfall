extends "res://tools/opus/o056/bench.gd"
## [O056] Equivalence checks for the command-view query shortcuts (passes on the base and with the
## O056 diff): the mask's bitset answers like covers() on every cell, frame() returns exactly the
## cells the original walk returns (and again from its memo), and the view pyramid (diff only)
## never hides a painted hex the overlay's on-screen test would draw. Timing: tools/opus/o056/bench.gd.


func test_bench() -> void:
	pass


func test_shortcuts_answer_like_the_original_queries() -> void:
	var prev: Dictionary = GameState.flags.duplicate()
	var home := _g.cell_at(Vector3(0.3, 0.8, 0.5).normalized())
	var sc := _scene(_sites(home, 10), 10, 5, 4)
	_paint(sc, 3000, true)
	await get_tree().process_frame
	_check("whole planet in signal, 3000 painted", sc)
	var sc2 := _scene(_sites(home, 10), 6, 3, 2)
	await get_tree().process_frame
	_check("6 of 10 bases L3 tier 2", sc2)
	var sc3 := _scene(_sites(home, 1), 0, 1, 1)
	await get_tree().process_frame
	_check("Lumi alone tier 1", sc3)
	GameState.flags = prev
