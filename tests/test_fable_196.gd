extends GutTest
## F196: the same cleanup of the Wend's banks walked on a fresh profile and on older
## ones, in the real game with real saves. The older profiles keep the bridge threshold
## they were promised; a fresh profile finishes its west-bank work before the bridge and
## is never sent back west.

const Walk := preload("res://tools/fable/f196/bank_walk.gd")

## West and east legs mixed, with a Quit and Continue at 12 and at 60 west blocks.
const MIXED: Array = [["west", 20], ["east", 10], ["west", 40], ["west", 110], ["east", 20]]
## All the west work first.
const WEST_FIRST: Array = [["west", 110], ["east", 20]]
## Enough for the older coast's larger shares.
const COAST: Array = [["west", 120], ["east", 210], ["west", 210]]

var h: Walk
var cfg: Dictionary


func before_all() -> void:
	h = Walk.new(self)
	h.begin()
	cfg = BellfordRiver.cfg()


func after_all() -> void:
	await h.end()


func _show(kind: String, rows: Array) -> void:
	for r: Dictionary in rows:
		print("[f196] %-9s %-26s card=%-13s need=%-3d bridge=%s parts found=%s  %s" % [kind, r["at"],
			r["task"] if r["task"] != "" else "none", r["need"], "open" if r["fixed"] else "down", r["banks"], r["prompt"]])


func _offer(rows: Array) -> Dictionary:
	for r: Dictionary in rows:
		if r.has("offer"):
			return r
	return {}


func test_paired_walks_on_the_same_ground() -> void:
	# --- fresh profile ---
	assert_eq(await h.open_profile("fresh", 1), "")
	assert_true(bool(GameState.flags.get("wend_local_route", false)), "a new landing carries the flag")
	var first: Dictionary = h.reading()
	var n_west: int = h.town().totals.west.y
	var n_east: int = h.town().totals.east.y
	var starter: Dictionary = cfg["starter"]
	var goal_w: int = ceili(n_west * float(starter["banks_goal"]) - 0.00001)
	var goal_e: int = ceili(n_east * float(starter["banks_goal"]) - 0.00001)
	var fresh_need: int = maxi(goal_w, mini(floori(n_west * 0.2), int(starter["west_blocks"])))
	var old_need: int = ceili(n_west * float(starter["west_share"]) - 0.00001)
	print("[f196] ground: west bank %d blocks, east bank %d; rocket share %d west and %d east; bridge at %d (fresh) or %d (older save)" % [n_west, n_east, goal_w, goal_e, fresh_need, old_need])
	assert_eq([first["repair_at"], first["need"], first["goal_w"], first["goal_e"]], [fresh_need, fresh_need, goal_w, goal_e])
	assert_gte(fresh_need, goal_w, "fresh: the bridge asks for at least the whole west share")
	var order_fresh: PackedInt32Array = h.dirty_order("west").slice(0, 110)
	var east_fresh: PackedInt32Array = h.dirty_order("east").slice(0, 20)
	var fresh: Array = await h.walk(MIXED, 1, [12, 60])
	_show("fresh", fresh)

	# --- the same ground, saved before the flag existed ---
	assert_eq(await h.open_profile("old", 2), "")
	assert_false(GameState.flags.has("wend_local_route"), "Continue does not add the flag to an older save")
	assert_eq([h.town().totals.west.y, h.town().totals.east.y], [n_west, n_east], "the same banks")
	assert_eq(h.dirty_order("west").slice(0, 110), order_fresh, "the same blocks in the same order")
	assert_eq(h.dirty_order("east").slice(0, 20), east_fresh)
	var old_first: Dictionary = h.reading()
	assert_eq([old_first["repair_at"], old_first["need"]], [old_need, old_need], "the older threshold")
	var old: Array = await h.walk(MIXED, 2, [12, 60])
	_show("old", old)

	# Fresh: west work, then the bridge, and the card never asks for the west bank again.
	assert_eq(Walk.phases(fresh), ["wend_approach", "wend_repair", "none"] as Array[String])
	assert_eq(int(_offer(fresh)["west"]), fresh_need, "fresh: the bridge opens at exactly %d" % fresh_need)
	assert_eq(int(_offer(fresh)["east"]), 10, "fresh: east blocks cleaned early did not open it sooner")
	# Old: the bridge at the promised count, east, then back west for the rest.
	assert_eq(Walk.phases(old), ["wend_approach", "wend_repair", "wend_east", "wend_west", "none"] as Array[String])
	assert_eq(int(_offer(old)["west"]), old_need, "old: the bridge opens at exactly %d" % old_need)
	for r: Dictionary in old:
		if r["task"] == "wend_west":
			assert_eq(r["need"], goal_w)
		if r["task"] == "wend_east":
			assert_eq(r["need"], goal_e)
	# Quit and Continue changes nothing either side.
	for rows: Array in [fresh, old]:
		var before: Dictionary = {}
		var seen: int = 0
		for r: Dictionary in rows:
			if r.has("continued"):
				seen += 1
				assert_eq([r["repair_at"], r["local"], r["fixed"], r["banks"], r["goal_w"]],
					[before["repair_at"], before["local"], before["fixed"], before["banks"], before["goal_w"]], r["at"])
				if not r["fixed"]:
					assert_eq(r["prompt"], "Clean the west bank  %d / %d" % [r["west"], r["repair_at"]])
			else:
				before = r
		assert_eq(seen, 2)
	# Both end the same: bridge open, both banks' parts found, nothing left on the card.
	for rows: Array in [fresh, old]:
		var last: Dictionary = rows[rows.size() - 1]
		assert_eq([last["fixed"], last["banks"], last["due"], last["task"]], [true, true, false, ""])
	assert_gt(int(_offer(fresh)["west"]), int(_offer(old)["west"]))


func test_west_first_cleanup_gives_both_the_same_card_after_their_own_bridge() -> void:
	var seen: Dictionary = {}
	for pair: Array in [["fresh", 3], ["old", 4]]:
		assert_eq(await h.open_profile(pair[0], pair[1]), "")
		var rows: Array = await h.walk(WEST_FIRST)
		_show(pair[0], rows)
		seen[pair[0]] = rows
		assert_eq(Walk.phases(rows), ["wend_approach", "wend_repair", "wend_east", "none"] as Array[String], pair[0])
		for r: Dictionary in rows:
			assert_ne(r["task"], "wend_west", "%s: no second west trip when west is done first" % pair[0])
	assert_eq(int(_offer(seen["fresh"])["west"]), 100)
	assert_eq(int(_offer(seen["old"])["west"]), 16)


## For any size of west bank a fresh profile's bridge count covers the whole west share,
## so the card can never turn back west after the repair. Uses the open game's own rule.
func test_fresh_rule_holds_for_any_bank_size() -> void:
	assert_eq(await h.open_profile("fresh", 5), "")
	var t: Bellford = h.town()
	var keep: Vector2i = t.totals.west
	var worst: int = 0
	for n: int in range(1, 6001):
		t.totals.west = Vector2i(0, n)
		var bridge_at: int = roundi(t.west_needed() * n)
		var share: int = t._blocks_needed(n, t.bank_goal())
		if bridge_at < share or bridge_at > n:
			fail_test("west bank of %d: bridge at %d, share %d" % [n, bridge_at, share])
			break
		worst = maxi(worst, bridge_at)
	t.totals.west = keep
	assert_eq(worst, 120, "the most a fresh profile is asked for (a 6,000-block bank)")
	# And an older save on this ground is never asked for more than it was promised.
	GameState.flags.erase("wend_local_route")
	for n: int in [50, 400, 1599, 6000]:
		t.totals.west = Vector2i(0, n)
		assert_eq(roundi(t.west_needed() * n), maxi(1, ceili(n * 0.01 - 0.00001)), "older save, %d blocks" % n)
	t.totals.west = keep
	GameState.flags["wend_local_route"] = true


## A save from the older coast: its own larger shares, no card task, bridge still works.
func test_older_coast_keeps_its_own_numbers() -> void:
	assert_eq(await h.open_profile("old_shore", 6), "")
	var t: Bellford = h.town()
	assert_false(t.inland())
	assert_false(Bellford.crossing_due(), "the card leaves an older coast's route alone")
	var need: int = ceili(t.totals.west.y * float(cfg["bridge"]["west_share"]) - 0.00001)
	var first: Dictionary = h.reading()
	assert_eq(first["repair_at"], need)
	assert_eq(first["goal_w"], ceili(t.totals.west.y * float(cfg["banks_goal"]) - 0.00001))
	var rows: Array = await h.walk(COAST, 6, [30])
	_show("old coast", rows)
	assert_eq(int(_offer(rows)["west"]), need)
	var last: Dictionary = rows[rows.size() - 1]
	assert_eq([last["fixed"], last["banks"]], [true, true])
	for r: Dictionary in rows:
		assert_eq(r["task"], "")
