extends GutTest
## F131: a scratched disc that was started and then interrupted (travel, another song,
## a menu, a line, a load) is never played twice and never costs two discs.
##
## The game's own deck and library rules run on a bench (tools/fable/f131/deck_rig.gd).
## A ledger outside the game counts discs, listens and starts after every step. The
## steps are tried in every order up to a depth, then in long random walks, and two
## deliberately wrong decks show that the ledger does notice.

const Rig := preload("res://tools/fable/f131/deck_rig.gd")

var rig: Rig


## Wrong on purpose: resuming a paused listen starts the song again from the top.
class RestartOnResume extends Rig.Deck:
	func toggle_listening() -> bool:
		var was := listening_paused
		var ok := super()
		if ok and was and scratch != "":
			_start(scratch, 0.2)
		return ok


## Wrong on purpose: a second request is taken while a disc is already playing.
class NoBusyGuard extends Rig.Deck:
	func scratch_busy() -> bool:
		return false


func before_all() -> void:
	rig = Rig.new()
	rig.begin(self)


func after_all() -> void:
	rig.end()


## The sound server lets go of finished players only between frames.
func _breathe() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


func _first_bad(prefix: Array, depth: int, in_case: int, in_rubble: bool, tally: Dictionary) -> String:
	var idx: Array[int] = []
	idx.resize(depth)
	idx.fill(0)
	var n: int = Rig.STEPS.size()
	while true:
		var steps: Array = prefix.duplicate()
		for i: int in idx:
			steps.append(Rig.STEPS[i])
		var bad: String = rig.run(steps, in_case, in_rubble)
		tally["runs"] = int(tally.get("runs", 0)) + 1
		tally["steps"] = int(tally.get("steps", 0)) + steps.size()
		tally["s%d" % mini(rig.starts, 3)] = int(tally.get("s%d" % mini(rig.starts, 3), 0)) + 1
		if bad != "":
			return bad
		if int(tally["runs"]) % 200 == 0:
			await _breathe()
		var k: int = depth - 1
		while k >= 0:
			idx[k] += 1
			if idx[k] < n:
				break
			idx[k] = 0
			k -= 1
		if k < 0:
			return ""
	return ""


func test_wiped_deck_behaves_like_a_new_deck() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 131
	var differ: int = 0
	for i: int in 150:
		var steps: Array = []
		for j: int in 14:
			steps.append(Rig.STEPS[rng.randi_range(0, Rig.STEPS.size() - 1)])
		var a: String = rig.run(steps, 2, true, 7, false) + rig.print_of()
		var b: String = rig.run(steps, 2, true, 7, true) + rig.print_of()
		if i % 50 == 49:
			await _breathe()
		if a != b:
			differ += 1
			if differ < 3:
				print("differs: ", steps, "\n  wiped ", a, "\n  new   ", b)
	assert_eq(differ, 0, "150 random step lists end the same on a wiped and on a new deck")


func test_every_order_of_steps_keeps_one_listen_per_disc() -> void:
	var tally: Dictionary = {}
	# From a listen in progress: every list of four further steps.
	assert_eq(await _first_bad(["case", "t"], 4, 2, true, tally), "", "listen in progress, 4 steps")
	# From other starting points: every list of three further steps.
	for prefix: Array in [[], ["voice", "case"], ["case", "t", "listen"], ["rubble", "t"],
			["film", "case", "film", "travel"], ["menu", "case"], ["case", "t", "travel"]]:
		assert_eq(await _first_bad(prefix, 3, 2, true, tally), "", "from %s, 3 steps" % " ".join(prefix))
	print("[f131] memory MB ", OS.get_static_memory_usage() / 1048576)
	print("[f131] every order: %d step lists, %d steps; lists by listens started: none %d, one %d, two %d, three or more %d" % [
		tally["runs"], tally["steps"], tally.get("s0", 0), tally.get("s1", 0), tally.get("s2", 0), tally.get("s3", 0)])
	assert_gt(int(tally.get("s2", 0)), 5000, "many lists really do spend a second disc on a second request")


func test_long_random_sessions_keep_the_ledger() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215
	var pool: Array[String] = Rig.STEPS.duplicate()
	pool.append_array(["save", "t", "t", "t", "t", "case", "case", "case", "rubble", "listen", "listen"])
	var bad: Array[String] = []
	var listens: int = 0
	for i: int in 1500:
		var steps: Array = []
		for j: int in 40:
			steps.append(pool[rng.randi_range(0, pool.size() - 1)])
		var r: String = rig.run(steps, 3, true, i)
		listens += Tunes.play_count(Rig.ID)
		if i % 100 == 99:
			await _breathe()
		if r != "" and bad.size() < 5:
			bad.append(r)
	print("[f131] random sessions: 1500 of 40 steps, %d listens in all" % listens)
	assert_eq(bad, [] as Array[String])


func test_the_ledger_notices_a_deck_that_is_wrong() -> void:
	var found: Dictionary = {}
	for wrong: GDScript in [RestartOnResume, NoBusyGuard]:
		rig.deck_class = wrong
		rig.reset(2, false, 1, true)
		var bad: String = ""
		for a: String in Rig.STEPS:
			for b: String in Rig.STEPS:
				if bad == "":
					bad = rig.run(["case", "t", a, b], 2, false)
		found[wrong] = bad
		print("[f131] wrong deck caught: ", bad)
	rig.deck_class = Rig.Deck
	rig.reset(1, false, 1, true)
	assert_string_contains(found[RestartOnResume], "2 listens counted, 1 started")
	assert_string_contains(found[NoBusyGuard], "2 started, 0 broke")


## The cases the task names, step by step, with what the player ends up with.
func test_named_interruptions() -> void:
	# Pause and resume twenty times: one start, the playhead only moves forward.
	rig.reset(2)
	rig.step("case")
	rig.step("t")
	var last: float = rig.playhead()
	for i: int in 20:
		rig.step("listen")
		rig.step("T")
		assert_eq(rig.playhead(), last, "held while paused")
		rig.step("listen")
		rig.step("t")
		assert_gt(rig.playhead(), last)
		last = rig.playhead()
		assert_eq(rig.check(), "")
	assert_eq([rig.starts, rig.heard, rig.breaks, Tunes.held().count(Rig.ID)], [1, 1, 0, 1])
	# Another track: the listen ends, the disc is gone, the second copy is untouched.
	rig.step("song")
	assert_eq([rig.starts, rig.breaks, rig.deck.current(), Tunes.held().count(Rig.ID)], [1, 1, Rig.OWNED, 1])
	rig.step("t")
	rig.step("back")
	rig.step("T")
	assert_eq(rig.heard, 1, "nothing brings the broken disc back")
	assert_false(Tunes.can_play(Rig.ID))
	assert_eq(rig.settle(), "")

	# Paused, then the rocket: the listen is over on arrival, the other copy travels.
	rig.reset(2)
	rig.step("case")
	rig.step("t")
	rig.step("listen")
	rig.step("travel")
	assert_eq([rig.starts, rig.breaks, rig.deck.scratch, Tunes.held().count(Rig.ID)], [1, 1, "", 1])
	assert_false(rig.deck.listening_paused, "the new world does not inherit a paused speaker")
	rig.step("listen")
	rig.step("t")
	assert_eq(rig.heard, 1, "resume after the flight starts nothing")
	rig.step("travel")
	assert_eq([Tunes.held().count(Rig.ID), Tunes.play_count(Rig.ID)], [1, 1], "home again: still one copy, one listen")
	assert_eq(rig.settle(), "")

	# Asked for while a line plays, then the rocket: nothing is spent until it starts.
	rig.reset(1)
	rig.step("film")
	rig.step("case")
	rig.step("film")
	rig.step("travel")
	assert_eq([rig.starts, Tunes.held().count(Rig.ID)], [0, 1])
	rig.step("t")
	assert_eq([rig.starts, rig.deck.current(), Tunes.held().count(Rig.ID)], [1, Rig.ID, 0])
	rig.step("listen")
	rig.step("menu")
	rig.step("menu")
	rig.step("listen")
	rig.step("t")
	assert_eq([rig.starts, rig.heard], [1, 1])
	assert_eq(rig.settle(), "")

	# A save made during the listen already has the disc spent.
	rig.reset(1)
	rig.step("case")
	rig.step("t")
	rig.step("save")
	rig.step("load")
	assert_eq([Tunes.held().count(Rig.ID), Tunes.play_count(Rig.ID), rig.deck.current()], [0, 1, ""])
	rig.step("case")
	rig.step("t")
	assert_eq(rig.starts, 0, "no disc, no second listen")
	assert_eq(rig.settle(), "")


## Which single step ends a listen in progress (the disc is then gone), and which only
## holds it. Pinned so a change to either list is seen.
func test_what_ends_a_listen_and_what_holds_it() -> void:
	var ends: Array[String] = []
	var holds: Array[String] = []
	for a: String in Rig.STEPS:
		if a == "load" or a == "T":
			continue  # a load starts a new ledger; the end of the song is checked below
		rig.reset(2)
		rig.step("case")
		rig.step("t")
		var before: float = rig.playhead()
		rig.step(a)
		if rig.breaks == 1:
			ends.append(a)
		else:
			rig.step("t")
			if rig.breaks == 0 and rig.playhead() == before:
				holds.append(a)
		assert_eq(Tunes.held().count(Rig.ID), 1, a + ": the second copy is untouched")
		rig.settle()
	print("[f131] ends the listen: ", " ".join(ends))
	print("[f131] holds the listen: ", " ".join(holds))
	assert_eq(ends, ["off", "song", "shuffle", "back", "launch", "travel", "scene"] as Array[String])
	assert_eq(holds, ["listen", "menu", "intro"] as Array[String])
	# Muted, the disc keeps turning unheard and breaks at its end.
	rig.reset(1)
	rig.step("case")
	rig.step("t")
	rig.step("mute")
	assert_false(rig.deck.on_air())
	rig.step("T")
	rig.step("t")
	assert_eq([rig.breaks, Tunes.held().count(Rig.ID)], [1, 0])
	rig.settle()
