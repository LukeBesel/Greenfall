extends GutTest
## Lucas, 26 Dec 2026: Dune Caravan is the first CD. Sunbaked, the first one until then, lies where
## Dune Caravan did. A save that found Sunbaked first keeps everything as it was.

const LockerItems := preload("res://systems/locker_items.gd")

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	Tunes.reload()


func after_each() -> void:
	GameState.flags = _flags
	Tunes.reload()


func _cds() -> Dictionary:
	var out: Dictionary = {}
	for d: Dictionary in Treasures.cds("ochre"):
		assert_false(out.has(d["cd"]), "%s is hidden once" % d["cd"])
		out[d["cd"]] = d["site"]
	return out


func test_a_new_game_finds_dune_caravan_and_sunbaked_takes_its_place() -> void:
	GameState.flags = {"songs": {"first_cd": true, "found": ["sunbaked", "morning_shift"]}}
	var old: Dictionary = _cds()
	assert_eq(Tunes.first_cd_id(), "sunbaked")
	GameState.flags = {"songs": {"first_cd": false, "found": []}}
	var fresh: Dictionary = _cds()
	assert_eq(Tunes.first_cd_id(), "dune_caravan")
	assert_true(old.has("dune_caravan") and not old.has("sunbaked"))
	assert_true(fresh.has("sunbaked") and not fresh.has("dune_caravan"))
	assert_eq(fresh["sunbaked"], old["dune_caravan"], "the two swap places")
	old.erase("dune_caravan")
	fresh.erase("sunbaked")
	assert_eq(fresh, old, "no other CD moves")
	assert_true(Tunes.find_first_cd())
	assert_true(Tunes.is_found("dune_caravan"))
	assert_false(Tunes.is_found("sunbaked"))
	assert_true(Tunes.cds_left("ochre").has("sunbaked"), "still to be found")
	GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
	assert_eq(Tunes.first_cd_id(), "dune_caravan", "survives a save")
	assert_true(_cds().has("sunbaked"))


func test_a_save_with_sunbaked_keeps_it_and_can_find_dune_caravan() -> void:
	GameState.flags = {"songs": {"first_cd": true, "found": ["sunbaked", "morning_shift"]}}
	Tunes.adopt_old_save()
	assert_true(Tunes.can_play_anywhere("sunbaked"), "its first song still plays anywhere")
	assert_false(Tunes.is_found("dune_caravan"))
	assert_true(Tunes.cds_left("ochre").has("dune_caravan"))
	assert_false(Tunes.find_first_cd(), "no second first CD")


func test_the_first_cd_travels_with_the_locker() -> void:
	GameState.flags = {"songs": {"first_cd": false, "found": []}}
	Tunes.find_first_cd()
	var profile := {"current": 0}
	LockerItems.archive(profile, GameState.flags)
	var ochre := {}
	LockerItems.restore(profile, ochre, {})
	GameState.flags = ochre
	assert_true(Tunes.first_cd_found())
	assert_eq(Tunes.first_cd_id(), "dune_caravan")
	assert_true(_cds().has("sunbaked"), "Sunbaked waits on Ochre")
