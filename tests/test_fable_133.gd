extends GutTest
## F133: a no-repeat shuffle for a collection that changes, with one-use discs.
## 1. The game as it is never plays a scratched disc the player did not ask for.
## 2. systems/fable/f133/shuffle_bag.gd: every owned song once per round, no song twice
##    in a row, a disc only by consent. Its rules are checked on their own, measured
##    against the game's present shuffle, and run inside the real deck.

const Rig := preload("res://tools/fable/f133/bag_bench.gd")
const Bag := preload("res://systems/fable/f133/shuffle_bag.gd")

var rig: Rig


func before_all() -> void:
	rig = Rig.new()
	rig.begin(self)


func after_all() -> void:
	rig.deck_class = Rig.Deck
	rig.end()


func _breathe() -> void:
	await get_tree().process_frame
	await get_tree().process_frame


# --- 1. The game as it is ------------------------------------------------------------

func test_the_games_shuffles_never_name_a_disc_in_the_case() -> void:
	rig.reset(4, true)
	rig.step("gain")
	rig.step("gain")
	var owned: Array[String] = Tunes.found()
	assert_eq(Tunes.shuffle_pool(), owned)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var recent: Array = []
	for i: int in 3000:
		for id: String in [Tunes.pick_any(recent, rng), Tunes.pick_next("verdance", "explore" if i % 2 == 0 else "night", 0.8, recent, rng)]:
			if id != "":
				assert_true(id != Rig.ID and owned.has(id), id)
				recent.append(id)
		while recent.size() > 6:
			recent.remove_at(0)
	for id: String in owned:
		for step: int in [-1, 1]:
			assert_ne(Tunes.adjacent(id, step), Rig.ID)
	assert_eq(Tunes.adjacent(Rig.ID, 1), "", "skip from a disc goes nowhere")
	assert_false(Tunes.can_play(Rig.ID), "the song list cannot start it")
	assert_false(Tunes.play(Rig.ID))


func test_hours_of_random_songs_leave_the_case_alone() -> void:
	var music: Variant = Audio.get("_music")
	var mood: String = Audio.get_music_mood()
	print("[f133] mood on the bench: '%s'" % mood)
	for mode: String in ["shuffle", "back"]:
		if music:
			music.set("mood", "explore")  # daytime play: the background shuffle is live
		rig.reset(3, true)
		rig.step("gain")
		rig.step("gain")
		rig.step("disc")
		rig.step(mode)
		var songs: int = 0
		for i: int in 400:
			var before: String = rig.deck.current()
			rig.step("T")
			rig.step("t")
			if mode == "back":
				rig.deck.tick(240.0)  # the quiet between background songs
				rig.deck.tick(0.3)
			if i % 7 == 3 and mode == "shuffle":
				rig.step("skip")
			if rig.deck.current() != "" and rig.deck.current() != before:
				songs += 1
			assert_eq(rig.check(), "")
		print("[f133] %s: 400 song lengths, %d song changes, discs started %d, case %s" % [mode, songs, rig.starts, Tunes.held()])
		assert_eq([rig.starts, rig.copies(), Tunes.held().size()], [0, 4, 4], mode)
		assert_gt(songs, 100, mode)
		assert_eq(rig.settle(), "")
		if music:
			music.set("mood", mood)
		await _breathe()


func test_every_order_starts_a_disc_only_when_asked() -> void:
	var steps: Array[String] = Rig.STEPS.duplicate()
	steps.append_array(["gain", "disc"])
	var n: int = steps.size()
	var runs: int = 0
	var started: int = 0
	var bad: Array[String] = []
	for prefix: Array in [["shuffle"], ["shuffle", "T", "t"], ["back", "T"], ["song"], ["voice", "case"]]:
		for i: int in n * n * n:
			var list: Array = prefix.duplicate()
			list.append_array([steps[i / (n * n)], steps[(i / n) % n], steps[i % n]])
			var r: String = rig.run(list, 2, true)
			runs += 1
			started += rig.starts
			if r != "" and bad.size() < 6:
				bad.append(r)
			if runs % 200 == 0:
				await _breathe()
	var rng := RandomNumberGenerator.new()
	rng.seed = 133
	var pool: Array[String] = steps.duplicate()
	pool.append_array(["shuffle", "shuffle", "T", "T", "t", "t", "skip", "back"])
	for i: int in 800:
		var list: Array = []
		for j: int in 40:
			list.append(pool[rng.randi_range(0, pool.size() - 1)])
		var r: String = rig.run(list, 3, true, i)
		started += rig.starts
		if r != "" and bad.size() < 6:
			bad.append(r)
		if i % 100 == 99:
			await _breathe()
	print("[f133] %d step lists and 800 random sessions; %d discs started, every one asked for" % [runs, started])
	assert_eq(bad, [] as Array[String])
	assert_gt(started, 1000)


# --- 2. The bag ------------------------------------------------------------------------

func _names(n: int) -> Array:
	var out: Array = []
	for i: int in n:
		out.append("s%d" % i)
	return out


func test_bag_rounds_on_a_fixed_collection() -> void:
	for n: int in [1, 2, 3, 6, 12, 18]:
		var owned: Array = _names(n)
		var bag := Bag.new(1000 + n)
		var prev: String = ""
		var first_orders: Dictionary = {}
		for round_i: int in 300:
			var seen: Dictionary = {}
			for k: int in n:
				var pick: Dictionary = bag.next(owned, ["d0", "d0", "d1"])
				assert_false(bool(pick["one_use"]))
				var id: String = pick["id"]
				if n > 1 and id == prev:
					fail_test("%s twice in a row with %d songs" % [id, n])
				seen[id] = true
				prev = id
				if k == 0:
					first_orders[id] = true
			if seen.size() != n:
				fail_test("round %d of %d songs had %d different songs" % [round_i, n, seen.size()])
		if n != 2:  # two songs can only alternate
			assert_eq(first_orders.size(), n, "%d songs: every song opens a round sometimes" % n)
	assert_eq(Bag.new(1).next([]), {}, "an empty collection gives nothing")


func test_bag_follows_a_changing_collection() -> void:
	# A new CD is heard before the round in progress ends, wherever in the round it arrives.
	for at: int in 6:
		for trial: int in 50:
			var owned: Array = _names(6)
			var bag := Bag.new(at * 100 + trial + 1)
			for k: int in at:
				bag.next(owned)
			owned.append("new")
			var waits: int = 0
			while str(bag.next(owned)["id"]) != "new":
				waits += 1
			assert_lt(waits, 6 - at + 1, "arrived after %d of 6" % at)
	# A song that leaves is never picked again; the rest of the round is untouched.
	var owned2: Array = _names(8)
	var bag2 := Bag.new(77)
	bag2.next(owned2)
	bag2.next(owned2)
	var plan: Array[String] = bag2.peek(owned2)
	var gone: String = plan[2]
	owned2.erase(gone)
	plan.erase(gone)
	var got: Array[String] = []
	for k: int in plan.size():
		got.append(str(bag2.next(owned2)["id"]))
	assert_eq(got, plan)
	# Picked by hand: counts as heard this round, and the round does not start over.
	var owned3: Array = _names(5)
	var bag3 := Bag.new(9)
	bag3.next(owned3)
	var by_hand: String = bag3.peek(owned3)[3]
	bag3.note_played(by_hand, owned3)
	var rest: Array[String] = []
	for k: int in 3:
		rest.append(str(bag3.next(owned3)["id"]))
	assert_does_not_have(rest, by_hand)
	assert_eq(bag3.peek(owned3), [] as Array[String], "the round is over after its 5 songs")
	# Saved and loaded in the middle of a round: the same songs follow.
	var bag4 := Bag.new(4)
	var owned4: Array = _names(9)
	for k: int in 4:
		bag4.next(owned4)
	var copy := Bag.new(999)
	copy.from_dict(str_to_var(var_to_str(bag4.to_dict())))
	assert_eq(copy.peek(owned4), bag4.peek(owned4))
	assert_eq(copy.last, bag4.last)


## Random lists of everything that can happen to the collection and the case. The bag is
## held to: a disc only with a consent still standing, only while that disc is on hand,
## one disc per consent; an owned song otherwise; never the same song twice in a row.
func test_bag_never_gives_a_disc_without_consent() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261215
	var picks: int = 0
	var disc_picks: int = 0
	var bad: Array[String] = []
	for session: int in 1500:
		var bag := Bag.new(session + 1)
		var owned: Array = _names(rng.randi_range(0, 5))
		var discs: Array = []
		var consents: Dictionary = {}
		var prev: String = ""
		var prev_use: bool = false
		var next_song: int = 100
		for op_i: int in 120:
			var op: int = rng.randi_range(0, 9)
			match op:
				0:
					owned.append("s%d" % next_song)
					next_song += 1
				1:
					if not owned.is_empty():
						owned.remove_at(rng.randi_range(0, owned.size() - 1))
				2:
					discs.append("d%d" % rng.randi_range(0, 3))
				3:
					if not discs.is_empty():  # the player asks for a disc in the mix
						var d: String = discs[rng.randi_range(0, discs.size() - 1)]
						var ok: bool = bag.allow_once(d, discs)
						if ok != (int(consents.get(d, 0)) < discs.count(d)):
							bad.append("consent for %s answered %s" % [d, ok])
						if ok:
							consents[d] = int(consents.get(d, 0)) + 1
				4:
					if not discs.is_empty() and rng.randf() < 0.3:  # a disc is played or lost elsewhere
						var d2: String = discs[rng.randi_range(0, discs.size() - 1)]
						discs.erase(d2)
						consents[d2] = mini(int(consents.get(d2, 0)), discs.count(d2))
						bag.sync_discs(discs, owned)
					elif rng.randf() < 0.3 and not consents.is_empty():
						var d3: String = consents.keys()[0]
						if bag.withdraw(d3):
							consents[d3] = int(consents[d3]) - 1
				5:
					var saved: String = var_to_str(bag.to_dict())
					bag = Bag.new(session * 7 + op_i)
					bag.from_dict(str_to_var(saved))
				_:
					var size_before: int = owned.size()
					var pick: Dictionary = bag.next(owned, discs)
					if pick.is_empty():
						if size_before > 0:
							bad.append("nothing picked from %d songs" % size_before)
						continue
					picks += 1
					var id: String = pick["id"]
					if bool(pick["one_use"]):
						disc_picks += 1
						if int(consents.get(id, 0)) <= 0:
							bad.append("disc %s without consent" % id)
						elif not discs.has(id):
							bad.append("disc %s is not on hand" % id)
						consents[id] = int(consents.get(id, 0)) - 1
						discs.erase(id)
					else:
						if not owned.has(id):
							bad.append("%s is not owned" % id)
						if id.begins_with("d"):
							bad.append("a disc came out as a song")
						if id == prev and not prev_use and owned.size() > 1:
							bad.append("%s twice in a row among %d" % [id, owned.size()])
					prev = id
					prev_use = bool(pick["one_use"])
			if bad.size() > 5:
				break
	print("[f133] bag: 1,500 random sessions, %d picks, %d of them consented discs" % [picks, disc_picks])
	assert_eq(bad, [] as Array[String])
	assert_gt(disc_picks, 500)


## The game's present "random songs" against the bag, on the same collections.
func test_measured_against_the_present_shuffle() -> void:
	var keep_flags := GameState.flags
	var keep_over := Tunes.file_override.duplicate()
	var ids: Array[String] = []
	for s: Dictionary in Tunes.songs():
		if not s.has("secret") and ids.size() < 18:
			ids.append(str(s["id"]))
	print("[f133] songs | present shuffle: picks to hear all (mean, worst), longest wait | bag: the same")
	for n: int in [3, 6, 12, 18]:
		Tunes.file_override.clear()
		for s: Dictionary in Tunes.songs():
			Tunes.file_override[str(s["id"])] = false
		for i: int in n:
			Tunes.file_override[ids[i]] = true
		GameState.flags = {"songs": {"found": ids.slice(0, n), "first_cd": true}}
		var owned: Array[String] = Tunes.found()
		assert_eq(owned.size(), n)
		var rows: Array = []
		for use_bag: bool in [false, true]:
			var rng := RandomNumberGenerator.new()
			rng.seed = 42 + n
			var cover_sum: int = 0
			var cover_max: int = 0
			var wait_max: int = 0
			var doubles: int = 0
			for trial: int in 300:
				var bag := Bag.new(trial + 1)
				var recent: Array = []
				var last_at: Dictionary = {}
				var covered: int = -1
				for k: int in 6 * n:
					var id: String = str(bag.next(owned)["id"]) if use_bag else Tunes.pick_any(recent, rng)
					if not recent.is_empty() and recent[recent.size() - 1] == id:
						doubles += 1
					else:
						recent.append(id)  # as the deck does
					while recent.size() > 6:
						recent.remove_at(0)
					if last_at.has(id):
						wait_max = maxi(wait_max, k - int(last_at[id]))
					last_at[id] = k
					if covered < 0 and last_at.size() == n:
						covered = k + 1
				if covered < 0:
					covered = 6 * n + 1
				cover_sum += covered
				cover_max = maxi(cover_max, covered)
			rows.append([cover_sum / 300.0, cover_max, wait_max, doubles])
		print("[f133] %2d | %.1f, %d, %d (back to back %d) | %.1f, %d, %d (back to back %d)" % [n,
			rows[0][0], rows[0][1], rows[0][2], rows[0][3], rows[1][0], rows[1][1], rows[1][2], rows[1][3]])
		assert_eq(int(rows[1][1]), n, "the bag hears all %d in %d picks" % [n, n])
		assert_lt(int(rows[1][2]), 2 * n, "the bag's longest wait")
		assert_eq(int(rows[1][3]), 0)
		if n >= 6:
			assert_gt(float(rows[0][0]), float(n) * 1.3, "the present shuffle needs well over one round")
	Tunes.file_override = keep_over
	GameState.flags = keep_flags


## The bag inside the real deck, the way the proposed diff would put it there.
func test_bag_in_the_real_deck() -> void:
	rig.deck_class = Rig.BagDeck
	rig.reset(2, false, 1, true)
	for i: int in 4:
		rig.step("gain")
	var owned: Array[String] = Tunes.found()
	assert_eq(owned.size(), 6)
	var heard: Array[String] = []
	rig.deck.song_started.connect(func(id: String) -> void: heard.append(id))
	rig.step("shuffle")
	rig.step("t")
	for i: int in 17:
		rig.step("T")
		rig.step("t")
		assert_eq(rig.check(), "")
	assert_eq(heard.size(), 18)
	for r: int in 3:
		var seen: Dictionary = {}
		for id: String in heard.slice(r * 6, r * 6 + 6):
			seen[id] = true
		assert_eq(seen.size(), 6, "round %d in the deck: %s" % [r, heard.slice(r * 6, r * 6 + 6)])
	assert_eq([rig.starts, Tunes.held().count(Rig.ID)], [0, 2], "three rounds, no disc touched")
	# The player asks for the disc in the mix: it plays once, next, and the round carries on.
	heard.clear()
	rig.consent()
	for i: int in 8:
		rig.step("T")
		rig.step("t")
		assert_eq(rig.check(), "")
	assert_eq(heard[0], Rig.ID)
	assert_eq(heard.count(Rig.ID), 1)
	assert_eq([rig.starts, rig.breaks, Tunes.held().count(Rig.ID)], [1, 1, 1], "one consent, one copy")
	var after: Dictionary = {}
	for id: String in heard.slice(1, 7):
		after[id] = true
	assert_eq(after.size(), 6, "a full round follows the disc: %s" % [heard])
	# A new CD in the middle of a round is heard before that round ends.
	heard.clear()
	var left: int = (rig.deck.get("bag") as Bag).peek(Tunes.found()).size()
	assert_true(Tunes.grant("strip_mine_shuffle", true))
	for i: int in left + 1:
		rig.step("T")
		rig.step("t")
	assert_has(heard, "strip_mine_shuffle")
	assert_eq(rig.settle(), "")
	rig.deck_class = Rig.Deck
	rig.reset(1, false, 1, true)
