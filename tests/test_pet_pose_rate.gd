extends GutTest
## The street cats are posed every frame near Lumi and seldom far off (each pose skins them again).

const PetFriends := preload("res://fauna/pet_friends.gd")


func test_near_cats_move_every_frame_and_far_ones_seldom() -> void:
	assert_eq(PetFriends.pose_wait(3.0), 0.0)
	assert_eq(PetFriends.pose_wait(15.9), 0.0)
	assert_between(PetFriends.pose_wait(20.0), 0.03, 0.1)
	assert_between(PetFriends.pose_wait(40.0), 0.1, 0.25)
