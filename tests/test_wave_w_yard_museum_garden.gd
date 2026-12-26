extends GutTest
## Garden Mode opens long before a planet's Museum can be built, and the Museum's ground is ordinary
## lawn until then. The hall went up straight through a fountain or a path that stood there. Building
## it picks them up now, for their price (Museum.build_from_hub, Decor.make_room).


class Flat extends Node3D:
	var field: HexField
	var layout: CityLayout


class Yard extends Node3D:
	var interactables: Interactables
	var patch: Node3D
	var orbit: SliceOrbit


var _kept: Array
var _dev: Dictionary
var _garden: Decor
var _museum: Museum


func before_each() -> void:
	_kept = [GameState.flags, GameState.stats, GameState.orbit, GameState.currencies, GameState.world]
	_dev = DevHooks.args.duplicate(true)
	GameState.flags = {}
	GameState.stats = {}
	GameState.orbit = {"schema": 1}
	GameState.currencies = {}
	GameState.world = {}
	DevHooks.args["museum"] = "1"
	DevHooks.args["museum-here"] = "1"
	DevHooks.args["museum-planet"] = "verdance"


func after_each() -> void:
	GameState.flags = _kept[0]
	GameState.stats = _kept[1]
	GameState.orbit = _kept[2]
	GameState.currencies = _kept[3]
	GameState.world = _kept[4]
	DevHooks.args.clear()
	DevHooks.args.merge(_dev)


## A home base with these decorations saved, and its Museum not built yet.
func _base(items: Array) -> void:
	GameState.world = {"decor": {"items": items}}
	var flat := Flat.new()
	flat.field = HexField.new(1, 10.0, 4471, null)
	flat.field.generate([Economy.junk_types[Economy.junk_ids[0]]], Vector2i(1, 1))
	add_child_autofree(flat)
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.interactables = Interactables.new()
	yard.add_child(yard.interactables)
	yard.patch = Node3D.new()
	yard.add_child(yard.patch)
	yard.orbit = SliceOrbit.new()
	yard.add_child(yard.orbit)
	yard.orbit.hub_frame = HubFrame.new()
	yard.orbit.hub_frame.set_process(false)
	yard.add_child(yard.orbit.hub_frame)
	_garden = Decor.new()
	yard.orbit.hub_frame.add_child(_garden)
	_garden.setup(flat)
	_museum = Museum.new()
	_museum.world = yard
	yard.add_child(_museum)


func _pay_for_museum() -> void:
	for id: String in Museum.cost():
		GameState.currencies[id] = BigNum.from_float(float(Museum.cost()[id]))


func _types() -> Array:
	return _garden.items.map(func(it: Dictionary) -> String: return str(it["t"]))


func test_the_hall_is_not_built_through_a_garden() -> void:
	var ground: Rect2 = Museum.ground()
	var mid := Vector2i(ground.get_center().floor())
	var door := Vector2i(floori(ground.end.x), mid.y)  # Verdance's hall opens towards the yard (+x)
	var away := Vector2i(floori(ground.end.x) + 8, mid.y)
	_base([{"t": "bench", "x": away.x, "z": away.y, "r": 0}, {"t": "fountain", "x": mid.x, "z": mid.y, "r": 0},
		{"t": "path", "x": door.x, "z": door.y, "r": 0}])
	assert_eq(_garden.items.size(), 3)
	_pay_for_museum()
	var shown: Array[String] = []
	var hear := func(text: String, _kind: String) -> void: shown.append(text)
	EventBus.toast.connect(hear)
	assert_true(_museum.build_from_hub())
	EventBus.toast.disconnect(hear)
	assert_eq(_types(), ["bench"], "only what stands clear of the hall and its door is left")
	assert_eq((GameState.world["decor"]["items"] as Array).size(), 1, "in the save too")
	var back: float = float(Decor.cost("fountain")["cubes"]) + float(Decor.cost("path")["cubes"])
	assert_almost_eq(GameState.get_currency("cubes").to_float(), back, 0.5, "and the player has their price back")
	assert_true(shown.any(func(t: String) -> bool: return tr(str(Decor.def("fountain")["name"])) in t), "a line says what was picked up: %s" % str(shown))


func test_a_museum_that_cannot_be_paid_leaves_the_garden_alone() -> void:
	var mid := Vector2i(Museum.ground().get_center().floor())
	_base([{"t": "fountain", "x": mid.x, "z": mid.y, "r": 0}])
	assert_false(_museum.build_from_hub())
	assert_eq(_types(), ["fountain"])
	assert_false(Museum.built())
