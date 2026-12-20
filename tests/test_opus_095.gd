extends GutTest
## O095: pet feeding, discovery and Locker availability under repeated interactions, full inventories
## and save interruption. Real production calls: fauna/pet_friends.gd (_place, the Interactables
## registry, _feed and its tween), fauna/trail_cat.gd (befriend/owned/select/dress), Designs perks,
## GameState.to_dict/from_dict through SaveManager.write_dict/read_dict (the disk JSON path).
## Already covered elsewhere (not repeated): feed twice / stale encounter (O098), Locker archive
## round trips (O098, test_trail_cat), pin hand-off on feeding (test_trail_cat).

const Cat := preload("res://fauna/trail_cat.gd")
const PetFriends := preload("res://fauna/pet_friends.gd")
const SAVE := "user://o095_save.json"

var _flags: Dictionary
var _stats: Dictionary
var _toasts: Array = []


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}
	_toasts.clear()
	if not EventBus.toast.is_connected(_on_toast):
		EventBus.toast.connect(_on_toast)


func after_each() -> void:
	if EventBus.toast.is_connected(_on_toast):
		EventBus.toast.disconnect(_on_toast)
	GameState.flags = _flags
	GameState.stats = _stats
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _on_toast(text: String, _kind: String = "") -> void:
	_toasts.append(text)


func _friend_toasts(name_: String) -> int:
	var n := 0
	for t: String in _toasts:
		if t.begins_with(name_ + " is your friend"):
			n += 1
	return n


## Save to disk and Continue: the real JSON write/read and GameState.from_dict.
func _save_and_continue() -> void:
	assert_true(SaveManager.write_dict(SAVE, GameState.to_dict()), "save written")
	var d := SaveManager.read_dict(SAVE)
	assert_false(d.is_empty(), "save read back")
	GameState.from_dict(d)


func _encounters() -> Node:
	var pets := PetFriends.new()
	add_child_autofree(pets)
	pets.registry = Interactables.new()
	pets.add_child(pets.registry)
	return pets


## Save interruption: a save lands at every stage of the treat animation (before the press, the
## frame of the press, mid-tween, after the pet leaves). Continue must keep exactly one friend,
## one toast, no pin and no second encounter.
func test_save_at_every_stage_of_a_treat_keeps_one_friend() -> void:
	for id: int in [0, 6, 8]:  # a plain pet and both rescued pets with aids
		for stage: int in 4:
			GameState.flags = {}
			_toasts.clear()
			var pets := _encounters()
			var point := Vector3.UP * 1840 + Vector3.RIGHT * (id * 30 + stage * 7)
			pets.spots = {id: point}
			Waypoint.set_personal(point, Cat.NAMES[id])
			pets._place(id, point)
			if stage == 0:
				_save_and_continue()
				assert_false(Cat.owned(id), "saving before the treat gives nothing")
				assert_eq(Waypoint.personal_pet(), Cat.NAMES[id], "the pin survives the save")
				assert_true(pets.registry.try_use(point))
			else:
				assert_true(pets.registry.try_use(point))
				if stage >= 2:
					await get_tree().process_frame
					await get_tree().create_timer(0.3).timeout
				if stage == 3:
					await get_tree().create_timer(3.0).timeout
				_save_and_continue()
			assert_true(Cat.owned(id), "%s stage %d: friend kept" % [Cat.NAMES[id], stage])
			assert_eq((GameState.flags.get("pet_friends", []) as Array).count(Cat.NAMES[id]), 1, "listed once")
			assert_eq(_friend_toasts(Cat.NAMES[id]), 1, "one toast")
			assert_eq(Waypoint.personal_pet(), "", "the pet's pin is gone")
			# Continue rebuilds the encounters: an owned pet is never planned again.
			var again := _encounters()
			again.spots = {}
			for k in Cat.NAMES.size():
				if not Cat.owned(k):
					again.spots[k] = point
			assert_false(again.spots.has(id), "no second encounter after Continue")
			again._place(id, point)  # even a stale one pays nothing
			again.registry.try_use(point)
			assert_eq(_friend_toasts(Cat.NAMES[id]), 1)
			assert_eq((GameState.flags.get("pet_friends", []) as Array).count(Cat.NAMES[id]), 1)


## Repeated interactions: mashing E, all eleven friends, then choose/drop/rechoose in the Locker
## through save/load. The JSON reload turns trail_cat into a float; it must still select the pet
## and its perk.
func test_eleven_friends_and_locker_choice_survive_json_reload() -> void:
	var pets := _encounters()
	for id in Cat.NAMES.size():
		var point := Vector3.UP * 1840 + Vector3.FORWARD * (id * 50)
		pets._place(id, point)
		for press in 5:
			pets.registry.try_use(point)
	assert_eq((GameState.flags["pet_friends"] as Array).size(), Cat.NAMES.size())
	for id in Cat.NAMES.size():
		assert_eq(_friend_toasts(Cat.NAMES[id]), 1, "%s greeted once" % Cat.NAMES[id])
	var base := Economy.stat("move_speed")
	Cat.select(8)
	_save_and_continue()
	assert_typeof(GameState.flags["trail_cat"], TYPE_FLOAT, "JSON reload stores the choice as a float")
	assert_eq(Cat.chosen(), 8)
	assert_almost_eq(Economy.stat("move_speed"), base * 1.03, 1e-6, "the perk follows the reloaded choice")
	for id in Cat.NAMES.size():
		assert_true(Cat.owned(id))
		assert_false(Cat.befriend(id))
	Cat.select(-1)
	_save_and_continue()
	assert_eq(Cat.chosen(), -1)
	assert_almost_eq(Economy.stat("move_speed"), base, 1e-6)


## Odd and old save states: duplicates, out-of-range choices, legacy cats.
func test_odd_saves_never_grant_unowned_pets_or_double_perks() -> void:
	GameState.flags = {"pet_friends": ["Biscuit", "Biscuit"], "trail_cat": 99}
	assert_eq(Cat.chosen(), -1, "an out-of-range companion is none")
	assert_almost_eq(Designs.companion_mult("scoop_width"), 1.0, 1e-9)
	Cat.select(7)
	assert_eq(Cat.chosen(), -1, "an unowned pet cannot be chosen")
	Cat.select(0)
	assert_almost_eq(Designs.companion_mult("scoop_width"), 1.03, 1e-9, "a duplicated name still gives one +3%")
	assert_false(Cat.befriend(0))
	GameState.flags = {"legacy_cats": true}
	for id in 6:
		assert_true(Cat.owned(id), "legacy cat %d" % id)
	assert_false(Cat.owned(6))
	Cat.select(6)
	assert_eq(Cat.chosen(), -1)


## Full inventory: with bales in Lumi's arms, E is spent on the stack (patch.gd _handle_interact:
## pickup, then dig, then place_top_cube while carrying, and only then world.try_interact). The pet's
## prompt is hidden for the same reason (_update_hints shows the carry prompt first), so the prompt
## and the action agree. Pin the order so a change to either side is caught.
func test_carried_stack_takes_e_before_the_pet_and_the_prompt_agrees() -> void:
	var src := FileAccess.get_file_as_string("res://player/patch.gd")
	var handle := src.find("func _handle_interact()")
	var place := src.find("place_top_cube()", handle)
	var world_try := src.find("world.try_interact(self)", handle)
	assert_true(handle > 0 and place > handle and world_try > place, "carrying: E places a bale before any world interaction")
	var hints := src.find("func _update_hints(")
	var carry := src.find("prompt = _carry_prompt()", hints)
	var world_prompt := src.find("prompt = world.interact_prompt(self)", hints)
	assert_true(hints > 0 and carry > hints and world_prompt > carry, "carrying: the carry prompt wins over the pet's")
	# The treat itself costs nothing: _feed never reads a wallet, chest or stack.
	var feed := FileAccess.get_file_as_string("res://fauna/pet_friends.gd")
	for word: String in ["carried", "currency", "get_currency", "capacity", "spend"]:
		assert_false(feed.contains(word), "pet_friends.gd does not read %s" % word)
