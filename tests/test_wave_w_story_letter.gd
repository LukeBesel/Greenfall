extends GutTest
## The letter of a planet's full set (story/treasures.gd) opened 2.5 s after the last pickup, whatever
## was on screen by then: the pickup's own notice names Juno's button, so it came up over the page or
## the map just opened, and closing it took the pointer from them. It was also saved as opened before
## it was, so a game closed in those seconds never opened it. It waits for a free screen now.


class World extends Node:
	var doc_view: DocumentView
	var patch: Node3D
	var field: Node
	var orbit: Node
	var interactables: Interactables
	var screen := false
	func any_screen_open() -> bool:
		return screen or doc_view.is_open


var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}


func after_each() -> void:
	get_tree().paused = false
	GameState.flags = _flags
	GameState.stats = _stats


## Lumi at Verdance's first base, as after the start or Continue.
func _start() -> Treasures:
	var w := World.new()
	add_child_autofree(w)
	w.doc_view = DocumentView.new()
	w.add_child(w.doc_view)
	var t := Treasures.new()
	t.world = w
	w.add_child(t)
	t.setup()
	return t


## Save, quit, Continue: only what is in the save comes back.
func _continue(before: Treasures) -> Treasures:
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	before.world.free()
	return _start()


func _find_the_last(t: Treasures) -> void:
	var all: Array = Treasures.list("verdance")
	for d: Dictionary in all.slice(0, -1):
		Treasures.keep(str(d["id"]))
	t._kept({"id": str(all.back()["id"]), "def": all.back(), "node": null})
	assert_true(Treasures.set_done("verdance"))


## Real time, also while a letter holds the game.
func _pass(s: float) -> void:
	var until: int = Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame


## Its 2.5 s are game time, and a slow computer's frames count for less than they take.
func _opens(w: World) -> bool:
	var until: int = Time.get_ticks_msec() + 10000
	while not w.doc_view.is_open and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return w.doc_view.is_open


func test_the_letter_waits_until_the_screen_is_free() -> void:
	var t := _start()
	var w: World = t.world
	_find_the_last(t)
	w.screen = true  # Tab, or Juno's button, right after the pickup
	await _pass(3.0)
	assert_false(w.doc_view.is_open, "not over another screen")
	w.screen = false
	assert_true(await _opens(w), "it opens once that screen is closed")
	w.doc_view.close_doc()
	await _pass(3.0)
	assert_false(w.doc_view.is_open, "and only once")


func test_a_game_closed_before_the_letter_opened_opens_it_after_continue() -> void:
	var t := _start()
	_find_the_last(t)
	t = _continue(t)
	assert_true(await _opens(t.world), "still owed")
	(t.world as World).doc_view.close_doc()
	t = _continue(t)
	await _pass(3.0)
	assert_false((t.world as World).doc_view.is_open, "read once, never again by itself")
