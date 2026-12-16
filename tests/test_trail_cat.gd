extends GutTest

const Cat := preload("res://fauna/trail_cat.gd")
var flags: Dictionary
var stats: Dictionary

func before_each() -> void:
	flags = GameState.flags
	stats = GameState.stats
	GameState.flags = {}
	GameState.stats = {}

func after_each() -> void:
	GameState.flags = flags
	GameState.stats = stats

func test_locker_hats() -> void:
	Glim.st()["owned"] = [Glim.key_of("hats", "cap_red")]
	var juno := Glim.equipped_hat()
	var menu := preload("res://ui/locker_cats.gd").new()
	add_child_autofree(menu)
	assert_eq(Cat.chosen(), -1)
	menu.cats.item_selected.emit(2)
	assert_true(menu.view.visible)
	assert_gt(menu.hats.item_count, 1)
	menu.hats.item_selected.emit(1)
	var worn := Cat.current_hat()
	assert_ne(worn, "")
	assert_not_null(menu.sample.crown)
	assert_eq(Glim.equipped_hat(), juno)
	Cat.dress("unknown")
	assert_eq(Cat.current_hat(), worn)
	menu.cats.item_selected.emit(3)
	assert_eq(Cat.current_hat(), "")
	menu.cats.item_selected.emit(2)
	assert_eq(Cat.current_hat(), worn)
	menu.cats.item_selected.emit(0)
	assert_false(menu.view.visible)
	var earned := Achievements.check_all()
	assert_has(earned, "trail_cat_friend_1")
	assert_has(earned, "trail_cat_styled_1")
	assert_false(Achievements.check_all().has("trail_cat_friend_1"))

func test_walk_rest_and_rejoin() -> void:
	var walker := Patch.new()
	add_child_autofree(walker)
	walker.sphere = SphereSurface.new(1840)
	walker.position = Vector3.UP * 1840
	var pet := Cat.new()
	pet.player = walker
	add_child_autofree(pet)
	Cat.select(0)
	for i in 120:
		walker.position.x += 0.075
		pet._process(1.0 / 60)
	assert_between(pet.position.distance_to(walker.position), 0.8, 2.5)
	for i in 200:
		pet._process(1.0 / 60)
	assert_eq(pet.rig.current(), "Sit")
	walker.position.x += 65
	pet._process(0.016)
	assert_lt(pet.position.distance_to(walker.position), 3.0)
	Cat.select(-1)
	pet._process(0.016)
	assert_false(pet.visible)

func test_round_trip_does_not_restore_an_old_cat() -> void:
	var profile := {}
	Glim.st()["owned"] = [Glim.key_of("hats", "cap_red")]
	Cat.select(4)
	Cat.dress("cap_red")
	CradleMode.LockerItems.archive(profile, GameState.flags)
	var home := GameState.flags
	GameState.flags = {}
	CradleMode.LockerItems.restore(profile, GameState.flags, GameState.stats)
	assert_eq(Cat.chosen(), 4)
	assert_eq(Cat.current_hat(), "cap_red")
	Cat.dress("")
	Cat.select(-1)
	CradleMode.LockerItems.archive(profile, GameState.flags)
	GameState.flags = home
	CradleMode.LockerItems.restore(profile, GameState.flags, GameState.stats)
	assert_eq(Cat.chosen(), -1)
	Cat.select(4)
	assert_eq(Cat.current_hat(), "")

func test_milestones() -> void:
	for item: Dictionary in Achievements.defs():
		if item.id.begins_with("trail_") and item.cond.type == "stat":
			GameState.stats[item.cond.key] = item.cond.target
			assert_has(Achievements.check_all(), item.id)
