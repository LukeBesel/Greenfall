extends GutTest
## [F130] The save comparer used by tools/fable/f130/trip_run.gd, and the game's own rule for
## what a stay away pays (RemoteProgress.add_away, landing_claim) under many short trips against
## one long one. docs/fable/F130.md.

const Diff := preload("res://systems/fable/f130/snapshot_diff.gd")


func test_a_save_read_back_from_json_equals_itself() -> void:
	var live: Dictionary = {"saved_unix": 5.0, "upgrades": {"baler": 2}, "orbit": {"robots": {"robots": [{"name": "Bolt", "hopper": 1.5, "carry": []}]}, "flown": [7, 0]}, "on": true}
	var read: Variant = JSON.parse_string(JSON.stringify(live))
	read["saved_unix"] = 9.0
	assert_eq(Diff.diff(live, read), [], "ints against floats and the save stamp are not differences")


func test_changed_missing_and_added_leaves_are_listed() -> void:
	var a: Dictionary = {"upgrades": {"baler": 2, "lift": 1}, "orbit": {"flown": [7, 0]}, "flags": {"x": "a"}}
	var b: Dictionary = {"upgrades": {"baler": 3}, "orbit": {"flown": [7, 0, 4]}, "flags": {"x": "b"}}
	var d: Array = Diff.diff(a, b)
	assert_eq(d.size(), 4)
	assert_eq(d[0], ["flags/x", "a", "b"])
	assert_eq(d[1], ["orbit/flown/2", null, 4.0])
	assert_eq(d[2], ["upgrades/baler", 2.0, 3.0])
	assert_eq(d[3], ["upgrades/lift", 1.0, null])
	assert_eq(Diff.by_area(d), {"flags/x": 1, "orbit/flown": 1, "upgrades/baler": 1, "upgrades/lift": 1})
	assert_eq(Diff.diff({"a": 1.0}, {"a": 1.0 + 1e-12}), [], "closer than the tolerance")
	assert_eq(Diff.diff({"a": []}, {"a": {}}).size(), 1, "an empty list is not an empty dictionary")


func test_trend_names_creep_apart_from_a_single_event() -> void:
	assert_eq(Diff.trend([282.0, 282.0, 282.0, 282.0]), "steady")
	assert_eq(Diff.trend([282.0, 282.0, 282.0, 299.0]), "once")
	assert_eq(Diff.trend([1, 2, 3, 4]), "grows")
	assert_eq(Diff.trend([4, 3, 2, 1]), "shrinks")
	assert_eq(Diff.trend([1, 3, 2, 2]), "mixed")


## The game's own away count: eight stays of 110 s against one of 880 s. A landing under the
## minimum pays nothing and RemoteProgress.arrive then erases the count, so the short trips pay
## for 0 s. This is the rule as written ("Landing before the minimum discards the whole stay").
func test_short_stays_pay_nothing_where_one_long_stay_pays_all() -> void:
	var least: float = RemoteProgress.min_away_s()
	var stay: float = least - 10.0
	var paid_short := 0.0
	for i: int in 8:
		var w: Dictionary = {}
		for s: int in int(stay):
			RemoteProgress.add_away(w, 1.0)
		assert_almost_eq(RemoteProgress.away_s(w), stay, 1e-6)
		var claim: Dictionary = RemoteProgress.landing_claim(w, i)
		paid_short += float(claim.get("seconds", 0.0))
		# arrive() erases away_s whether or not the claim paid.
	var one: Dictionary = {}
	RemoteProgress.add_away(one, stay * 8.0)
	var paid_long: float = float(RemoteProgress.landing_claim(one, 0).get("seconds", 0.0))
	assert_eq(paid_short, 0.0, "eight stays of %d s pay for no crew time" % int(stay))
	assert_almost_eq(paid_long, stay * 8.0, 1e-6, "one stay of the same total pays for all of it")
	gut.p("minimum stay %.0f s; 8 x %.0f s paid %.0f s; 1 x %.0f s paid %.0f s" % [least, stay, paid_short, stay * 8.0, paid_long])


## The alternative docs/fable/F130.md describes: keep the count when a landing was too short to
## pay. Short stays then add up and pay once they pass the minimum together, never twice.
func test_keeping_a_short_count_pays_the_same_total_once() -> void:
	var least: float = RemoteProgress.min_away_s()
	var stay: float = least - 10.0
	var w: Dictionary = {}
	var paid := 0.0
	var id := 0
	for i: int in 8:
		RemoteProgress.add_away(w, stay)
		var claim: Dictionary = RemoteProgress.landing_claim(w, id)
		if not claim.is_empty():
			paid += float(claim["seconds"])
			id = int(claim["id"])
			w.erase("away_s")  # as arrive() does today
		# else: the proposed change leaves away_s in the record
	assert_almost_eq(paid + RemoteProgress.away_s(w), stay * 8.0, 1e-6, "every second is paid or still counted")
	assert_almost_eq(paid, stay * 8.0, 1e-6, "eight short stays pay in four landings")
