extends GutTest
## "A visitor ... of you": the message names the same direction as the heading tape on the HUD, also
## on the round planet, where north is another way at every place.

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
var _toasts: Array[String] = []


func before_each() -> void:
	_keep = {"flags": GameState.flags, "stats": GameState.stats, "radius": JunkCube.planet_radius}
	GameState.flags = {"photo_taught": true}
	GameState.stats = {}
	_toasts.clear()
	EventBus.toast.connect(_heard)


func after_each() -> void:
	EventBus.toast.disconnect(_heard)
	GameState.flags = _keep["flags"]
	GameState.stats = _keep["stats"]
	JunkCube.planet_radius = _keep["radius"]


func _heard(text: String, _kind: String) -> void:
	_toasts.append(text)


## Lumi stands on the equator of a small round planet, the only green hex about 40 m along the equator
## on one side (`side` 1: toward the world's +Z, -1: -Z). Returns where Lumi and the visitor stand.
func _visit(side: float) -> Array:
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
	var goal := Vector3(-145, 0, 40.0 * side)
	var best: int = 0
	for h: int in w.field.hex_count():
		if w.field.hex_center(h).distance_to(goal) < w.field.hex_center(best).distance_to(goal):
			best = h
	w.hex_levels.levels[best] = 4
	JunkCube.planet_radius = 150.0
	var ev := WorldEvents.new()
	ev.world = w
	w.add_child(ev)
	ev.set_process(false)
	assert_true(ev.start("wildlife_visit"), "the visitor comes")
	var at: Vector3 = ev.active["pos"]
	ev.cancel()
	return [w.patch.position, at]


## The heading tape's degrees for a place: 0 north, 90 east (Waypoint._track_nav, looking north).
func _tape(here: Vector3, there: Vector3) -> float:
	var look := Basis.looking_at(-SphereGrid.frame(here).z, here.normalized())
	return Waypoint.Badge.Navigator.angle(Waypoint.home_direction(here, there, look))


func _said(direction: String) -> String:
	return Tutorial.glyphs(tr(str(WorldEvents.def("wildlife_visit")["toast"]))) % direction


func test_a_visitor_in_the_east_is_called_east() -> void:
	var spot: Array = _visit(1.0)
	assert_almost_eq(_tape(spot[0], spot[1]), 90.0, 5.0, "east on the heading tape")
	assert_eq("|".join(_toasts), _said(tr("east")))


func test_a_visitor_in_the_west_is_called_west() -> void:
	var spot: Array = _visit(-1.0)
	assert_almost_eq(_tape(spot[0], spot[1]), -90.0, 5.0, "west on the heading tape")
	assert_eq("|".join(_toasts), _said(tr("west")))
