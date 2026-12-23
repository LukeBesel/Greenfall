extends GutTest
## A wildlife visit comes to green ground Lumi can walk to, not to the greenest hex of the planet.

class FakeDesk extends Node:
	func register(_n: Node3D, _r: float, _p: Variant, _c: Callable, _w: Callable = Callable()) -> void:
		pass
	func unregister(_n: Node3D) -> void:
		pass

class FakeWorld extends Node3D:
	var field: HexField
	var patch: Node3D
	var hex_levels: HexLevels
	var interactables: FakeDesk

var _keep: Dictionary


func before_each() -> void:
	_keep = {"flags": GameState.flags, "stats": GameState.stats}
	GameState.flags = {"photo_taught": true}
	GameState.stats = {}


func after_each() -> void:
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]


## Lumi stands at one end of a wide field; `greens` is {metres from Lumi: hex level}.
func _visit(greens: Dictionary) -> WorldEvents:
	var w := FakeWorld.new()
	w.field = HexField.new(12, 10.0, 5)
	w.field.generate([Economy.junk_types[Economy.junk_ids[0]]], Vector2i(1, 2))
	w.patch = Node3D.new()
	w.add_child(w.patch)
	w.interactables = FakeDesk.new()
	w.add_child(w.interactables)
	w.hex_levels = HexLevels.new()
	w.add_child(w.hex_levels)
	w.hex_levels.set_process(false)
	add_child_autofree(w)
	w.patch.position = Vector3(-150, 0, 0)
	for m: float in greens:
		var best: int = 0
		for h: int in w.field.hex_count():
			if absf(w.field.hex_center(h).distance_to(w.patch.position) - m) < absf(w.field.hex_center(best).distance_to(w.patch.position) - m):
				best = h
		w.hex_levels.levels[best] = int(greens[m])
	var ev := WorldEvents.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)
	return ev


func test_the_visitor_comes_near_although_another_base_is_greener() -> void:
	var ev := _visit({40.0: 4, 280.0: 5})
	assert_true(ev.start("wildlife_visit"))
	assert_lt((ev.active["pos"] as Vector3).distance_to(ev.world.patch.position), 70.0)
	ev.cancel()


func test_no_visit_while_all_the_green_ground_is_far_away() -> void:
	var ev := _visit({280.0: 5})
	assert_false(ev.start("wildlife_visit"))
	assert_true(ev.active.is_empty())
