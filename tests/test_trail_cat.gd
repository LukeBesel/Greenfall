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
	Cat.befriend(1)
	Cat.befriend(2)
	var juno := Glim.equipped_hat()
	var menu := preload("res://ui/locker_cats.gd").new()
	add_child_autofree(menu)
	assert_eq(Cat.chosen(), -1)
	menu.page(1 - menu.index)
	menu.equip()
	assert_true(menu.view.visible)
	assert_gt(menu.hats.item_count, 1)
	menu.hats.item_selected.emit(1)
	var worn := Cat.current_hat()
	assert_ne(worn, "")
	assert_not_null(menu.sample.crown)
	assert_eq(Glim.equipped_hat(), juno)
	Cat.dress("unknown")
	assert_eq(Cat.current_hat(), worn)
	menu.page(1)
	menu.equip()
	assert_eq(Cat.current_hat(), "")
	menu.page(1 - menu.index)
	menu.equip()
	assert_eq(Cat.current_hat(), worn)
	menu.equip()
	assert_eq(Cat.chosen(), -1)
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
	Cat.befriend(0)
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
	Cat.befriend(4)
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

func test_all_pets_require_an_encounter_and_browsing_is_only_a_preview() -> void:
	var menu := preload("res://ui/locker_cats.gd").new()
	add_child_autofree(menu)
	for i in Cat.NAMES.size():
		menu.page(i-menu.index)
		assert_true(menu.action.disabled)
		Cat.select(i)
		assert_eq(Cat.chosen(),-1)
		assert_true(Cat.befriend(i))
		assert_false(Cat.befriend(i))
	menu.page(1)
	assert_eq(menu.index,0)
	menu.page(-1)
	menu.equip()
	assert_eq(Cat.chosen(),10)
	menu.page(-2)
	assert_eq(Cat.chosen(),10)
	assert_true(menu.hats.disabled)

func test_feed_once_in_person_and_retain_friend_and_hat_when_travelling() -> void:
	var pets := preload("res://fauna/pet_friends.gd").new()
	add_child_autofree(pets)
	pets.registry = Interactables.new()
	pets.add_child(pets.registry)
	var point := Vector3.UP*1840
	pets._place(6,point)
	assert_false(pets.registry.try_use(point+Vector3.RIGHT*5))
	assert_false(Cat.owned(6))
	assert_true(pets.registry.try_use(point))
	assert_false(pets.registry.try_use(point))
	assert_true(Cat.owned(6))
	assert_eq(Cat.chosen(),-1)
	Glim.st()["owned"] = [Glim.key_of("hats","cap_red")]
	Cat.select(6)
	Cat.dress("cap_red")
	var profile := {}
	CradleMode.LockerItems.archive(profile,GameState.flags)
	GameState.flags = {}
	CradleMode.LockerItems.restore(profile,GameState.flags,GameState.stats)
	assert_eq(Cat.current_hat(),"cap_red")
	Cat.select(-1)
	assert_true(Cat.owned(6))
	assert_false(Cat.owned(7))

func test_perks_follow_equipment_and_looks_only() -> void:
	assert_eq(Designs.COMPANIONS.size(),Cat.NAMES.size())
	var start := Economy.stat("move_speed")
	Cat.befriend(8)
	assert_eq(Economy.stat("move_speed"),start)
	Cat.select(8)
	assert_almost_eq(Economy.stat("move_speed"),start*1.03,0.00001)
	GameState.flags["tier_scoopie"] = 1  # a Mk I is too rusty to paint: its design and the bonus wait
	var speed := Economy.robot_stat("scoopie","speed")
	var other := Economy.robot_stat("haulbug","speed")
	GameState.flags["robot_designs"] = {"scoopie":{"theme":"aurora"}}
	assert_almost_eq(Economy.robot_stat("scoopie","speed"),speed*1.02,0.00001)
	assert_eq(Economy.robot_stat("haulbug","speed"),other)
	Designs.set_looks_only(true)
	assert_eq(Economy.stat("move_speed"),start)
	assert_eq(Economy.robot_stat("scoopie","speed"),speed)
	Cat.select(-1)
	Designs.set_looks_only(false)
	assert_eq(Economy.stat("move_speed"),start)


class PetWorld extends Node:
	var orbit := SliceOrbit.new()


func test_locker_tracks_one_friend_and_yields_to_manual_navigation() -> void:
	var yard := PetWorld.new()
	add_child_autofree(yard)
	yard.add_child(yard.orbit)
	var pets := preload("res://fauna/pet_friends.gd").new()
	pets.name = "PetFriends"
	yard.orbit.add_child(pets)
	pets.registry = Interactables.new()
	pets.add_child(pets.registry)
	var point := Vector3.UP * 1840
	pets.spots = {0:point,1:point+Vector3.RIGHT*200}
	var menu := preload("res://ui/locker_cats.gd").new()
	menu.world = yard
	add_child_autofree(menu)
	assert_true(menu.route.visible)
	menu.route.pressed.emit()
	assert_eq(Waypoint.personal_point(),point)
	assert_eq(Waypoint.personal_pet(),"Biscuit")
	menu.page(1)
	assert_eq(Waypoint.personal_pet(),"Biscuit")
	menu.route.pressed.emit()
	assert_eq(Waypoint.personal_pet(),"Domino")
	menu.route.pressed.emit()
	assert_eq(Waypoint.personal_point(),Vector3.ZERO)
	menu.page(-1)
	menu.route.pressed.emit()
	var safe := point+Vector3.RIGHT*2
	pets._place(0,safe)
	assert_eq(Waypoint.personal_point(),safe)
	assert_true(pets.registry.try_use(safe))
	assert_eq(Waypoint.personal_point(),Vector3.ZERO)
	Waypoint.set_personal(point)
	menu.page(1)
	assert_true(menu.route.disabled)
	pets.toggle_route(1)
	assert_eq(Waypoint.personal_point(),point)
	assert_eq(Waypoint.personal_pet(),"")
	pets._place(1,point+Vector3.RIGHT*200)
	assert_true(pets.registry.try_use(point+Vector3.RIGHT*200))
	assert_eq(Waypoint.personal_point(),point)

func test_rescue_aids_follow_the_rig_and_do_not_duplicate() -> void:
	for id in [6,8,7]:
		var rig := Cat.Kitten.new()
		add_child_autofree(rig)
		rig.build(id,false)
		var limb := rig.eyes[1] if id == 6 else rig.legs[0]
		var aid := "NightLens" if id == 6 else "SpringPaw"
		assert_false(limb.has_node(aid))
		rig.fit_aid(id)
		var count := limb.get_child_count()
		rig.fit_aid(id)
		rig.pose(2.0,0.05,false)
		assert_eq(limb.get_child_count(),count)
		assert_eq(limb.has_node(aid),id != 7)
		assert_true(Cat.befriend(id))
		Cat.select(id)
		var follower := Cat.new()
		add_child_autofree(follower)
		follower.refresh()
		assert_eq(follower.rig.find_child(aid,true,false) != null,id != 7)


func test_reduced_motion_stops_the_locker_dial() -> void:
	var dial := HoloFrame.Dial.new()
	add_child_autofree(dial)
	var prior := Settings.reduced_motion
	Settings.reduced_motion = false
	dial._process(0.05)
	var angle := dial.rotor.rotation
	Settings.reduced_motion = true
	dial._process(0.05)
	Settings.reduced_motion = prior
	assert_gt(angle,0.0)
	assert_eq(dial.rotor.rotation,angle)


func test_sculpted_coats_and_fox_use_native_skeleton_gaits_and_head_attachment() -> void:
	for id: int in [0,1,2,3,4,5,10]:
		var pet := Cat.Kitten.new()
		add_child_autofree(pet)
		pet.build(id)
		assert_not_null(pet.animal)
		if not pet.animal:
			continue
		assert_eq(pet.animal.id,"fox" if id == 10 else "cat")
		assert_true(pet.head.get_parent() is BoneAttachment3D)
		assert_eq(pet.head.get_parent().bone_name,"head")
		pet.pose(0.4,0.1,false)
		assert_eq(pet.animal.current(),"Walk")
		pet.pose(2.0,0.1,false)
		assert_eq(pet.animal.current(),"Gallop" if id==10 else "Trot")
		pet.pose(0,0.1,true)
		assert_eq(pet.animal.current(),"Sit")
		var skel := pet.animal.skel
		var skull := skel.find_bone("head")
		assert_true(skel.get_bone_pose_scale(skull).is_equal_approx(skel.get_bone_rest(skull).basis.get_scale()))


func test_pet_hat_arrows_wrap_and_leave_juno_alone() -> void:
	Glim.st()["owned"] = [Glim.key_of("hats","cap_red")]
	Cat.befriend(0)
	Cat.select(0)
	var menu := preload("res://ui/locker_cats.gd").new()
	add_child_autofree(menu)
	var before := Glim.equipped_hat()
	menu.hat_bar.get_child(2).pressed.emit()
	assert_ne(Cat.current_hat(),"")
	menu.hat_bar.get_child(0).pressed.emit()
	assert_eq(Cat.current_hat(),"")
	assert_eq(Glim.equipped_hat(),before)
