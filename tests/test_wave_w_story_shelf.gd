extends GutTest
## The letter of a planet's full set opens by itself a moment after the last pickup, once the screen is
## free (tests/test_set_letter.gd). Read by hand on the shelf of finds before that (ui/treasure_shelf.gd),
## it opened once more afterwards, also after Continue.

const KEY := "treasures_set_verdance"


class World extends Node:
	var doc_view: DocumentView
	var patch: Node3D
	var field: Node
	var orbit: Node
	var interactables: Interactables


## Pause > Keepsakes, as far as the shelf knows it.
class Keepsakes extends Node:
	var world: Node
	func close_panel() -> void:
		pass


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


func _find_the_last(t: Treasures) -> void:
	var all: Array = Treasures.list("verdance")
	for d: Dictionary in all.slice(0, -1):
		Treasures.keep(str(d["id"]))
	t._kept({"id": str(all.back()["id"]), "def": all.back(), "node": null})
	assert_true(Treasures.set_done("verdance"))


## The button on the shelf of finds.
func _read_on_the_shelf(w: World) -> void:
	var panel := Keepsakes.new()
	panel.world = w
	add_child_autofree(panel)
	var body := HBoxContainer.new()
	add_child_autofree(body)
	TreasureShelf.shown = "verdance"
	TreasureShelf.selected = ""
	TreasureShelf.build(panel, body, func(_b: Control) -> void: pass, func() -> void: pass)
	TreasureShelf.shown = ""
	TreasureShelf.selected = ""
	for b: Node in body.find_children("*", "Button", true, false):
		if (b as Button).text == tr("Read the letter"):
			(b as Button).pressed.emit()
	assert_true(w.doc_view.is_open, "read by hand")
	w.doc_view.close_doc()


## Real time, also while a letter holds the game. The letter's 2.5 s are game time.
func _opens_by_itself(w: World, s: float) -> bool:
	var until: int = Time.get_ticks_msec() + int(s * 1000.0)
	while not w.doc_view.is_open and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	return w.doc_view.is_open


func test_a_letter_read_on_the_shelf_first_does_not_come_again_by_itself() -> void:
	var t := _start()
	_find_the_last(t)
	await wait_process_frames(2)  # its wait has begun
	assert_false((t.world as World).doc_view.is_open, "not at once")
	_read_on_the_shelf(t.world)
	assert_true(bool(GameState.flags.get(KEY, false)), "no longer owed")
	assert_false(await _opens_by_itself(t.world, 4.0), "not in the same game")
	(t.world as World).doc_view.close_doc()
	# Save, quit, Continue: only what is in the save comes back.
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	t = _start()
	assert_false(await _opens_by_itself(t.world, 4.0), "nor after Continue")
