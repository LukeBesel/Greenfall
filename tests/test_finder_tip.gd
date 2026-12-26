extends GutTest
## Juno mentions the Parts Finder once a game, when it can be built (robots/sphere/finder_tip.gd).

class Crewless extends Fleet:
	var have: Dictionary = {}
	var free: bool = true

	func count(type_id: String) -> int:
		return int(have.get(type_id, 0))

	func can_build(_type_id: String) -> bool:
		return free


var _flags: Dictionary
var _fleet: Crewless
var _world: Node


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	GameState.flags.erase(Banter.FLAG)
	_fleet = autofree(Crewless.new())
	_world = autofree(Node.new())


func after_each() -> void:
	GameState.flags = _flags


func test_it_waits_for_the_first_haul_bug_and_the_price() -> void:
	assert_false(FinderTip.due(_fleet), "the Haul Bug's Parts come first")
	_fleet.have = {"haulbug": 1}
	assert_true(FinderTip.due(_fleet))
	_fleet.free = false
	assert_false(FinderTip.due(_fleet), "not yet to be had")


func test_nobody_is_told_who_has_one() -> void:
	_fleet.have = {"haulbug": 1, "finder": 1}
	assert_false(FinderTip.due(_fleet))
	FinderTip.look(_fleet, _world)
	assert_true(FinderTip.told())


func test_untold_until_somebody_can_say_it() -> void:
	_fleet.have = {"haulbug": 1}
	FinderTip.look(_fleet, _world)
	assert_false(FinderTip.told(), "nobody there to say it")


func test_once_told_it_stays_told_on_the_next_planet() -> void:
	Banter.mark_seen(FinderTip.ID)
	var carried := {Banter.FLAG: (GameState.flags[Banter.FLAG] as Dictionary).duplicate(true)}
	GameState.flags.erase(Banter.FLAG)
	assert_false(FinderTip.told())
	Banter.keep(carried)
	assert_true(FinderTip.told())
