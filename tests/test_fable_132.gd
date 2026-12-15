extends GutTest
## F132: a scratched copy and the intact CD of the same song, found in either order.
## A copy that was kept, used up, playing, waiting, left in the rubble or left in another
## world's case never stops the owned song from playing for good.

const Rig := preload("res://tools/fable/f132/both_copies.gd")

var rig: Rig


func before_all() -> void:
	rig = Rig.new()
	rig.begin(self)


func after_all() -> void:
	DevHooks.args.erase("glim-music")
	rig.end()


func _breathe() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _do(steps: Array) -> void:
	for a: String in steps:
		rig.step(a)
		assert_eq(rig.check(), "", "after " + " ".join(rig.log))


func _owned_for_good(why: String) -> void:
	assert_eq(rig.settle(), "", why)
	assert_eq(rig.permanent(), "", why)
	assert_true(Tunes.is_found(Rig.ID), why)
	assert_does_not_have(Tunes.held(), Rig.ID, why)


func test_scratched_copy_first_then_the_intact_cd() -> void:
	# Kept in the case, never played.
	rig.reset(1)
	_do(["master"])
	assert_eq([rig.grants, rig.starts, Tunes.play_count(Rig.ID)], [1, 0, 0])
	_owned_for_good("kept, then owned")

	# Played to its end, then the intact CD.
	rig.reset(1)
	_do(["case", "t", "T", "t"])
	assert_eq([rig.starts, rig.breaks, Tunes.held().size()], [1, 1, 0])
	assert_false(Tunes.is_found(Rig.ID))
	_do(["master"])
	_owned_for_good("used up, then owned")

	# The intact CD is picked up while the scratched copy is playing.
	rig.reset(2)
	_do(["case", "t"])
	var at: float = rig.playhead()
	_do(["master", "t"])
	assert_eq(rig.deck.scratch, Rig.ID, "the listen in progress goes on")
	assert_gt(rig.playhead(), at)
	assert_eq(Tunes.held().count(Rig.ID), 0, "the spare copy is retired")
	_do(["T", "t"])
	assert_eq([rig.starts, rig.breaks], [1, 1])
	_owned_for_good("owned during the listen")

	# The same, and the player picks the song they now own during the listen.
	rig.reset(1)
	_do(["case", "t", "master"])
	DevHooks.args["glim-music"] = "1"
	at = rig.playhead()
	assert_true(Tunes.play(Rig.ID))
	rig.deck.tick(0.3)
	DevHooks.args.erase("glim-music")
	assert_eq([rig.deck.current(), rig.deck.scratch, rig.breaks], [Rig.ID, "", 1])
	assert_gt(rig.deck.position(), at, "it carries on from where the disc was")
	_owned_for_good("picked during the listen")

	# Asked for during a line, owned before it could start: nothing is spent.
	rig.reset(1)
	_do(["voice", "case", "master", "voice", "t", "t"])
	assert_eq([rig.starts, rig.breaks, Tunes.play_count(Rig.ID)], [0, 0, 0])
	_owned_for_good("owned while waiting")

	# Left in the rubble.
	rig.reset(0, true)
	_do(["master"])
	assert_false(Tunes.can_play_scratched(Rig.ID, true))
	assert_false(Tunes.play_scratched(Rig.ID, true))
	_owned_for_good("left in the rubble, then owned")


func test_the_two_copies_on_two_worlds() -> void:
	# Used up at home, the intact CD found on the other world, then home again.
	rig.reset(1)
	_do(["case", "t", "T", "t", "travel", "master"])
	_owned_for_good("owned on the other world")
	_do(["travel"])
	assert_eq(rig.here, 0)
	_owned_for_good("home again")

	# Kept at home in the case, flown out, intact CD found there.
	rig.reset(2)
	_do(["travel", "master", "travel"])
	assert_eq(rig.starts, 0)
	_owned_for_good("case carried out and back")

	# An older world still has its own case with a copy. The intact CD is found first.
	rig.reset(0)
	rig.old_case_elsewhere()
	_do(["master", "travel"])
	assert_eq(rig.here, 1)
	assert_does_not_have(Tunes.held(), Rig.ID, "the old case's copy is retired on arrival")
	_owned_for_good("old case elsewhere")

	# A rubble find at home, the intact CD found away, home again.
	rig.reset(0, true)
	_do(["travel", "master", "travel"])
	assert_false(Tunes.can_play_scratched(Rig.ID, true))
	_owned_for_good("rubble find at home")


func test_intact_cd_first_then_no_scratched_copy_can_arrive() -> void:
	rig.reset(0)
	_do(["master"])
	assert_false(Tunes.hold(Rig.ID), "the case refuses a preview of an owned song")
	for planet: String in Tunes.planet_ids():
		assert_does_not_have(Tunes.scratch_candidates(planet), Rig.ID, planet)
	GameState.stats["hexes_cleaned"] = 500.0
	var rolled: Dictionary = {}
	for i: int in 400:
		Tunes.st()["scratch_cool"] = 0
		(Tunes.st().get("scratch_left", {}) as Dictionary).clear()
		var got: String = CdFinds.roll_scratched("verdance", 0, 0.0, i / 400.0)
		if got != "":
			rolled[got] = true
			Tunes.held().erase(got)
			CdFinds.pending().erase("s:" + got)
	print("[f132] scratched discs the rubble can give once the song is owned: ", rolled.keys())
	assert_false(rolled.is_empty(), "the roll is live")
	assert_does_not_have(rolled, Rig.ID)
	_owned_for_good("intact first")


## The game never puts both copies of a song on one planet: a scratched disc is always of
## a song whose intact CD lies on another planet.
func test_a_planet_never_holds_both_copies() -> void:
	rig.reset(0)
	var seen: int = 0
	for planet: String in Tunes.planet_ids():
		var left: Array[String] = Tunes.cds_left(planet)
		for id: String in Tunes.scratch_candidates(planet):
			seen += 1
			assert_does_not_have(left, id, "%s on %s" % [id, planet])
			assert_ne(Tunes.where_found(id), planet, id)
	assert_gt(seen, 0)


func test_every_order_with_the_intact_cd_in_it() -> void:
	var n: int = Rig.STEPS2.size()
	var runs: int = 0
	var owned: int = 0
	var owned_mid_listen: int = 0
	var bad: Array[String] = []
	for prefix: Array in [[], ["case", "t"], ["case", "t", "T", "t"], ["voice", "case"], ["rubble", "t"],
			["case", "t", "master"], ["master"], ["case", "t", "travel"]]:
		for i: int in n * n * n:
			var steps: Array = prefix.duplicate()
			steps.append_array([Rig.STEPS2[i / (n * n)], Rig.STEPS2[(i / n) % n], Rig.STEPS2[i % n]])
			var r: String = rig.run(steps, 2, true)
			if r == "":
				r = rig.permanent()
			runs += 1
			if rig.owned_now:
				owned += 1
				if rig.starts_at_grant > 0:
					owned_mid_listen += 1
			if r != "" and bad.size() < 6:
				bad.append(r)
			if runs % 200 == 0:
				await _breathe()
	print("[f132] every order: %d step lists, %d ended with the song owned (%d of them after a disc had been played)" % [runs, owned, owned_mid_listen])
	assert_eq(bad, [] as Array[String])
	assert_gt(owned, 10000)
