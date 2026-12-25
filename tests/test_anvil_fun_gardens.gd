extends GutTest
## The late gardens of Anvil (planet/planets/anvil/fun/gardens.gd): when they come up, what each needs
## to be played, and that the list survives a save. They are walked with --fun-play=gardens.

const Gardens := preload("res://planet/planets/anvil/fun/gardens.gd")
const Kit := preload("res://planet/planets/anvil/fun/gardens_kit.gd")
const ACTS: Dictionary = {"press": "steps", "carry": "trips", "still": "secs", "hop": "times", "walk": "", "circle": "halves"}

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)


func after_each() -> void:
	GameState.flags = _flags


static func _all() -> Dictionary:
	return AnvilFun.data("gardens")["gardens"]


func test_every_base_has_one_and_they_arrive_spread_over_the_late_game() -> void:
	var shares: Array = []
	for entry: Dictionary in HubPlan.entries("anvil"):
		assert_true(_all().has(str(int(entry["site"]))), str(entry["name"]))
	for key: String in _all():
		shares.append(float(_all()[key]["at"]))
	shares.sort()
	assert_eq(shares.size(), 20)
	assert_between(shares[0], 0.28, 0.35)
	assert_between(shares[-1], 0.9, 0.96)
	for k: int in 19:
		assert_between(shares[k + 1] - shares[k], 0.01, 0.07, "a gap after %.2f" % shares[k])


func test_none_comes_up_before_the_story_is_over_or_before_its_own_land_is_clean() -> void:
	assert_false(Gardens.is_due(0.19, 0.2, 0.9, 0.5))
	assert_false(Gardens.is_due(0.6, 0.2, 0.49, 0.5))
	assert_true(Gardens.is_due(0.2, 0.2, 0.5, 0.5))


func test_each_asks_for_something_it_can_be_given() -> void:
	for key: String in _all():
		var d: Dictionary = _all()[key]
		var act: String = d["act"]
		assert_true(ACTS.has(act), key)
		assert_true(ACTS[act] == "" or int(d[ACTS[act]]) > 0, key)
		assert_true(d.has("prompt") == (act in ["press", "carry"]), key + " has a prompt for its key")
		assert_true(act == "press" or d.has("hint"), key + " says what to do without a key")
		assert_lt(str(d["name"]).length(), 23, key)
		assert_false((d["after"] as Array).is_empty(), key)
		if act == "carry":
			assert_ne(str(d["put"]["prompt"]), "", key)


func test_the_kindness_changes_what_stands_there() -> void:
	for key: String in _all():
		var d: Dictionary = _all()[key]
		var made: Dictionary = Kit.make(int(key), false)
		var after: Dictionary = Kit.make(int(key), true)
		var steps: int = int(d.get("steps", d.get("times", d.get("halves", d.get("trips", 0)))))
		var moves: bool = d["act"] in ["still", "walk"] or _faces(made["node"]) != _faces(after["node"])
		for part: Dictionary in made["parts"]:
			var poses: Array = part["poses"]
			assert_eq(poses.size(), steps + 1, key + " has a pose for every step")
			moves = moves or poses[0] != poses[-1]
		assert_true(moves, key)
		for one: Dictionary in [made, after]:
			(one["node"] as Node).free()
			for part: Dictionary in one["parts"]:
				(part["node"] as Node).free()


func test_the_list_keeps_its_numbers_through_a_save() -> void:
	AnvilFun.state("gardens")["found"] = [12, 4, 18]
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	var part: FunPart = Gardens.new()
	var list: Array[int] = part.call("found")
	assert_eq(list, [12, 4, 18] as Array[int])
	assert_eq(Gardens.number_of(list, 12, 215), 216)
	assert_eq(Gardens.number_of(list, 18, 215), 218)
	part.free()


func test_an_old_save_that_knows_nothing_of_it_starts_empty() -> void:
	GameState.flags.erase(AnvilFun.FLAG)
	var part: FunPart = Gardens.new()
	assert_eq(part.call("found"), [] as Array[int])
	part.free()


func test_juno_points_the_right_way() -> void:
	var pad := Vector3(0, 1000, 0)
	var mark := Vector3(0, 1000, -30)  # looking along -Z: +X is on the right hand
	assert_eq(Gardens.way_to(pad, mark, Vector3(3, 1000, -50)), "past")
	assert_eq(Gardens.way_to(pad, mark, Vector3(3, 1000, -20)), "before")
	assert_eq(Gardens.way_to(pad, mark, Vector3(40, 1000, 0)), "right")
	assert_eq(Gardens.way_to(pad, mark, Vector3(-40, 1000, 0)), "left")
	assert_eq(Gardens.way_to(pad, mark, Vector3(2, 1000, 40)), "behind")


static func _faces(root: Node) -> int:
	var n: int = 0
	for mesh: Node in root.find_children("*", "MeshInstance3D", true, false):
		n += (mesh as MeshInstance3D).mesh.get_faces().size()
	return n
