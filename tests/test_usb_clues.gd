extends GutTest

const Clues := preload("res://systems/usb_clues.gd")
var flags: Dictionary


func before_each() -> void:
	flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = flags


func test_real_cd_clue_survives_continue_and_never_grants_the_song() -> void:
	var songs := Treasures.cds("verdance")
	assert_false(songs.is_empty())
	if songs.is_empty():
		return
	var id: String = songs[0].cd
	var pad := Vector3(120, 450, 1200)
	var exact := pad + Vector3.RIGHT * 43
	assert_true(Clues.remember(id, pad))
	assert_eq(Waypoint.personal_point(), pad)
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_false(Clues.remember(id, pad))
	assert_false(Tunes.is_found(id))
	Clues.update_pin(id, exact, false)
	assert_eq(Waypoint.personal_point(), exact)
	Clues.update_pin(id, Vector3.ZERO, true)
	assert_eq(Waypoint.personal_point(), Vector3.ZERO)


func test_usb_yields_to_player_markers_before_or_after_collection() -> void:
	var pad := Vector3.UP * 1450
	var own := Vector3.LEFT * 1450
	Waypoint.set_personal(own)
	assert_true(Clues.remember("sprout_step", pad))
	assert_eq(Waypoint.personal_point(), own)
	Waypoint.set_personal(Vector3.ZERO)
	assert_true(Clues.remember("neon_gutters", pad))
	Waypoint.set_personal(own)
	Clues.update_pin("neon_gutters", pad, false)
	Clues.update_pin("neon_gutters", Vector3.ZERO, true)
	assert_eq(Waypoint.personal_point(), own)


func test_drive_is_visible_without_a_collision_body() -> void:
	var drive := Clues.model()
	add_child_autofree(drive)
	assert_gt(drive.find_children("*", "MeshInstance3D", true, false).size(), 5)
	assert_true(drive.find_children("*", "CollisionObject3D", true, false).is_empty())


func test_manual_and_pet_flags_at_the_same_coordinates_stop_following_a_cd() -> void:
	var spot := Vector3.UP * 1450
	for tag: String in ["", "Bandit"]:
		GameState.flags = {}
		assert_true(Clues.remember("neon_gutters", spot))
		assert_eq(Waypoint.personal_label(),tr("CD"))
		GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
		assert_eq(Waypoint.personal_label(),tr("CD"))
		Waypoint.set_personal(spot,tag)
		Clues.update_pin("neon_gutters",spot + Vector3.LEFT*10,false)
		Clues.update_pin("neon_gutters",Vector3.ZERO,true)
		assert_eq(Waypoint.personal_point(),spot)
		assert_eq(Waypoint.personal_label(),tag)
