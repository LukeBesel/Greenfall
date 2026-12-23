extends GutTest
## "E   pick up ..." over things that stand in the world for a whole visit. Their line was translated
## once, when they were put down: after another language was picked it stayed in the old one.

const Relics := preload("res://systems/field_relics.gd")
const PetFriends := preload("res://fauna/pet_friends.gd")

var _was: String
var _flags: Dictionary


class EggWorld extends Node:
	var field: Variant = null
	var interactables := Interactables.new()


func before_each() -> void:
	_was = Settings.language
	_flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags
	_pick(_was)


func _pick(code: String) -> void:
	Settings.language = code
	Settings.apply_language()


func test_the_small_secrets_ask_in_the_language_just_picked() -> void:
	_pick("en")
	var world := EggWorld.new()
	add_child_autofree(world)
	world.add_child(world.interactables)
	var eggs := EasterEggs.new()
	eggs.world = world
	world.add_child(eggs)
	eggs.set_process(false)
	for d: Dictionary in Economy.read_json("res://data/eggs.json").get("eggs", []):
		if str(d["id"]) == "gnomes":
			eggs.defs["gnomes"] = d
	var at := Vector3.UP * 1000.0
	eggs._spawn({"id": "gnomes", "part": 0, "final": false, "pos": at, "yaw": 0.0, "hex": 0})
	assert_eq(world.interactables.prompt(at), "E   pick up gnome")
	for code: String in ["de", "ja", "en"]:
		_pick(code)
		assert_eq(world.interactables.prompt(at), tr("E   pick up gnome"), code)
	_pick("de")
	assert_ne(world.interactables.prompt(at), "E   pick up gnome", "German has its own words for it")


func test_a_lost_thing_is_named_in_the_language_just_picked() -> void:
	_pick("en")
	var scene := Relics.new()
	add_child_autofree(scene)
	scene.set_process(false)
	scene.orbit = autofree(SliceOrbit.new())
	scene.registry = autofree(Interactables.new())
	var at := Vector3.UP * 1000.0
	var entry := {"i": 3, "info": Relics.catalog()[3], "pos": at}
	scene.trail.append(entry)
	scene._place(entry)
	for code: String in ["en", "de", "fr"]:
		_pick(code)
		assert_eq(scene.registry.prompt(at), tr("E   pick up %s") % tr("Ferry blue paint"), code)


func test_an_animal_to_befriend_asks_in_the_language_just_picked() -> void:
	_pick("en")
	var pets := PetFriends.new()
	add_child_autofree(pets)
	pets.set_process(false)
	pets.registry = Interactables.new()
	pets.add_child(pets.registry)
	var lines := {6: "E   Give Bandit a treat and fit a night lens", 7: "", 8: "E   Give Waffles a treat and fit a spring paw"}
	for id: int in lines:
		pets._place(id, Vector3.UP * 1840.0 + Vector3.RIGHT * 50.0 * (id - 6))
	for code: String in ["en", "de", "fr"]:
		_pick(code)
		for id: int in lines:
			var want: String = tr(str(lines[id])) if str(lines[id]) != "" else tr("E   Give %s a treat") % PetFriends.Pets.NAMES[id]
			assert_eq(pets.registry.prompt((pets.nearby[id] as Node3D).global_position), want, "%d in %s" % [id, code])
