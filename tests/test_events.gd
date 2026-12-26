extends GutTest
## [events] World event director scheduling (systems/events.gd), the cleaning streak
## (systems/streak.gd), contracts (systems/contracts.gd) incl. persistence, and the Collection.

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _parts: Array


func before_each() -> void:
	_parts = GameState.parts.duplicate(true)  # [money] the reward track prints robot parts
	GameState.parts = []
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate()
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	GameState.parts = _parts


# --- Director scheduling ------------------------------------------------------------------------

func test_next_delay_stays_in_range() -> void:
	var s: Dictionary = {"every_s": [240, 480]}
	assert_eq(WorldEvents.next_delay(0.0, s), 240.0)
	assert_eq(WorldEvents.next_delay(1.0, s), 480.0)
	assert_eq(WorldEvents.next_delay(0.5, s), 360.0)
	assert_eq(WorldEvents.next_delay(7.0, s), 480.0, "clamped")
	var real: Dictionary = WorldEvents.sched()
	assert_true(float(real["every_s"][0]) >= 180.0, "events stay a few minutes apart (not a flood)")
	assert_true(float(real["every_s"][1]) <= 600.0)


func test_pick_event_respects_eligibility_and_recent() -> void:
	var defs: Array = [{"id": "a", "weight": 1}, {"id": "b", "weight": 1}, {"id": "c", "weight": 1}]
	var elig: Dictionary = {"a": true, "b": false, "c": true}
	for r: float in [0.0, 0.3, 0.6, 0.99]:
		var id: String = WorldEvents.pick_event(defs, elig, [], r)
		assert_true(id in ["a", "c"], "never picks an ineligible event")
	# "a" was just played: with no_repeat it is skipped while another eligible one exists.
	for r: float in [0.0, 0.5, 0.99]:
		assert_eq(WorldEvents.pick_event(defs, elig, ["a"], r, 1), "c")
	# Only a recent one left: it is allowed again rather than nothing.
	assert_eq(WorldEvents.pick_event(defs, {"a": true}, ["a"], 0.5, 2), "a")
	assert_eq(WorldEvents.pick_event(defs, {}, [], 0.5), "", "nothing eligible -> no event")


func test_pick_event_is_weighted() -> void:
	var defs: Array = [{"id": "x", "weight": 3}, {"id": "y", "weight": 1}]
	var elig: Dictionary = {"x": true, "y": true}
	assert_eq(WorldEvents.pick_event(defs, elig, [], 0.0), "x")
	assert_eq(WorldEvents.pick_event(defs, elig, [], 0.74), "x")
	assert_eq(WorldEvents.pick_event(defs, elig, [], 0.76), "y")


func test_eligibility_from_context() -> void:
	var early: Dictionary = WorldEvents.eligible_ids({"junk_hexes": 30, "planted": 0, "robots": 0, "max_hex_level": 1, "flags": {"has_baler": true}})
	assert_false(early["supply_drop"], "[pace] no crates out of the sky")
	assert_false(early.has("salvage_surge"), "the 3x surge is gone (owner, 8 Dec 2026)")
	assert_false(early.has("rare_part_signal"), "no digging: the buried-part signal is gone")
	assert_false(early["rain_shower"], "rain needs plants")
	assert_false(early["robot_hiccup"], "hiccup needs a robot")
	assert_false(early["wildlife_visit"], "wildlife needs a Sustained hex")
	assert_false(early.has("ledger_audit"), "the audit event is gone")
	var late: Dictionary = WorldEvents.eligible_ids({"junk_hexes": 0, "planted": 40, "robots": 6, "max_hex_level": 5})
	assert_false(late["supply_drop"])
	assert_true(late["rain_shower"])
	assert_true(late["robot_hiccup"])
	# Wildlife visits wait for the first successful Blink photo.
	assert_false(late["wildlife_visit"], "no visitor before the photo has been introduced")
	var taught: Dictionary = WorldEvents.eligible_ids({"junk_hexes": 0, "planted": 40, "robots": 6, "max_hex_level": 5, "flags": {"photo_taught": true}})
	assert_true(taught["wildlife_visit"])


func test_reward_scaling_is_a_spike_not_a_flood() -> void:
	assert_eq(WorldEvents.scaled_cubes(0.0, 0.0, 90.0, 0.004, 40.0), 40.0, "floor early on")
	assert_eq(WorldEvents.scaled_cubes(100.0, 0.0, 90.0, 0.004, 40.0), 9000.0, "about income_s of income")
	assert_eq(WorldEvents.scaled_cubes(1.0, 1.0e7, 90.0, 0.004, 40.0), 40000.0, "lifetime floor")


## A full stack sold a moment before the claim used to quote 18 times its price, past the drive.
func test_a_big_sale_never_turns_a_request_into_a_jackpot() -> void:
	var was := GameState.to_dict()
	var log_was: Array[Vector2] = GameState._income_log.duplicate()
	var clock := GameState._clock
	GameState.new_game()
	GameState.add_currency("cubes", BigNum.from_float(2000000.0))
	GameState._clock += 60.1
	GameState.add_currency("cubes", BigNum.from_float(87000.0))
	assert_gt(GameState.income_rate() * 180.0, 1200000.0, "the rate alone would pay for the drive")
	var paid := WorldEvents.progress_cubes(180.0)
	assert_almost_eq(paid, 208700.0, 1.0, "a tenth of all sales here")
	assert_lt(paid, float(Homeward.drive_def(5).cost.cubes) * 0.2)
	GameState._clock = clock
	GameState.from_dict(was)
	GameState._income_log = log_was


func test_director_state_persists_in_flags() -> void:
	var st: Dictionary = WorldEvents.persist_state()
	assert_almost_eq(float(st["next_in"]), float(WorldEvents.sched()["first_after_s"]), 0.01)
	st["next_in"] = 77.0
	st["recent"] = ["rain_shower"]
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(d)
	assert_almost_eq(float(WorldEvents.persist_state()["next_in"]), 77.0, 0.01)
	assert_eq(WorldEvents.persist_state()["recent"], ["rain_shower"])


# --- Streak --------------------------------------------------------------------------------------

func test_streak_tiers_and_bonus() -> void:
	var s := Streak.new({"per_tier": 10, "max_tier": 3, "bonus_per_tier": 0.05, "grace_s": 2.0, "drain_per_s": 5.0, "cap_extra": 0.5})
	assert_eq(s.tier(), 0)
	var ups: Array[int] = []
	for i: int in 40:
		var u: int = s.add_scoop()
		if u > 0:
			ups.append(u)
	assert_eq(ups, [1, 2, 3], "tier-up reported once per tier")
	assert_eq(s.tier(), 3, "capped at max tier")
	assert_almost_eq(s.points, 35.0, 0.001, "points capped at max + cap_extra")
	assert_almost_eq(s.bonus(), 0.15, 0.0001)
	assert_eq(s.fill(), 1.0)


func test_streak_drains_gently_after_grace() -> void:
	var s := Streak.new({"per_tier": 10, "max_tier": 5, "grace_s": 2.0, "drain_per_s": 5.0})
	s.add_scoop(25.0)
	assert_eq(s.tier(), 2)
	s.tick(1.9)
	assert_eq(s.points, 25.0, "no drain inside the grace period (e.g. while baling)")
	s.tick(1.0)
	assert_true(s.points < 25.0 and s.points > 15.0, "drains slowly, not a hard reset")
	for i: int in 20:
		s.tick(1.0)
	assert_eq(s.points, 0.0)
	assert_eq(s.tier(), 0)
	assert_false(s.active())


func test_streak_bale_peak() -> void:
	var s := Streak.new({"per_tier": 10, "max_tier": 5, "bonus_per_tier": 0.04, "grace_s": 0.5, "drain_per_s": 100.0})
	s.add_scoop(30.0)
	s.tick(1.0)  # drained to zero while walking to the scale
	assert_eq(s.tier(), 0)
	assert_almost_eq(s.take_bale_peak(), 0.12, 0.0001, "bale keeps the best tier reached while it filled")
	assert_eq(s.take_bale_peak(), 0.0, "peak resets after a bale")


# --- Contracts -----------------------------------------------------------------------------------

func _offer_fn(_i: int) -> Dictionary:
	return Contracts.make_offer(Contracts.template("scoop"), 0)


func test_offer_uses_tier_numbers() -> void:
	var tpl: Dictionary = Contracts.template("clean_hexes")
	var o0: Dictionary = Contracts.make_offer(tpl, 0)
	var o3: Dictionary = Contracts.make_offer(tpl, 3)
	assert_eq(o0["state"], "offer")
	assert_eq(int(o0["n"]), int(tpl["n"][0]))
	assert_eq(int(o3["n"]), int(tpl["n"][3]))
	assert_eq(str(o0["pay"]), "parts", "[money] clean-hex requests pay parts")
	assert_true(int(o3["parts"]) > int(o0["parts"]), "later tiers pay a bit more")
	assert_eq(Contracts.tier_for(0), 0)
	assert_eq(Contracts.tier_for(500), 3)


func test_contract_requirements_filter_templates() -> void:
	var ids: Array = Contracts.available_templates({}, []).map(func(t: Dictionary) -> String: return str(t["id"]))
	assert_false("plant" in ids, "no planting requests (v13goals)")
	assert_true("scoop" in ids)
	var ids2: Array = Contracts.available_templates({"seeds_unlocked": true, "first_sprout": true}, ["scoop"]).map(func(t: Dictionary) -> String: return str(t["id"]))
	assert_false("plant" in ids2 or "sustain" in ids2 or "bloom" in ids2, "not even with an old save's seed flags")
	assert_false("scoop" in ids2, "no duplicates on the board")


func test_contract_lifecycle_done_and_failed() -> void:
	Contracts.auto_accept = false  # [ui2] the old Accept / Pass flow (kept behind the flag)
	var st: Dictionary = Contracts.state()
	var stats: Dictionary = {"junk_scooped": 50.0}
	var vf := func(s: Dictionary) -> float: return Contracts.value_of(s, stats, 0)
	Contracts.step(st, 0.0, vf, _offer_fn)
	assert_eq(st["slots"].size(), int(Contracts.cfg()["slots"]), "board fills to its slot count")
	for s: Dictionary in st["slots"]:
		assert_eq(s["state"], "offer")
	var a: Dictionary = st["slots"][0]
	Contracts.accept_slot(a, vf.call(a))
	assert_eq(a["state"], "active")
	assert_eq(float(a["base"]), 50.0, "progress counts from when it was accepted")
	stats["junk_scooped"] = 50.0 + float(a["n"]) - 1.0
	Contracts.step(st, 1.0, vf, _offer_fn)
	assert_eq(a["state"], "active")
	stats["junk_scooped"] = 50.0 + float(a["n"])
	var ev: Array[Dictionary] = Contracts.step(st, 1.0, vf, _offer_fn)
	assert_eq(a["state"], "done")
	assert_eq(ev[0]["kind"], "done")
	# A second one runs out of time: it fails softly into a cooldown, then a new offer appears.
	var b: Dictionary = st["slots"][1]
	Contracts.accept_slot(b, vf.call(b))
	var evs: Array[Dictionary] = Contracts.step(st, float(b["time_s"]) + 1.0, vf, _offer_fn)
	assert_eq(st["slots"][1]["state"], "wait")
	assert_true(evs.any(func(e: Dictionary) -> bool: return e["kind"] == "failed"))
	Contracts.step(st, float(Contracts.cfg()["fail_cooldown_s"]) + 1.0, vf, _offer_fn)
	assert_eq(st["slots"][1]["state"], "offer")
	# Unaccepted offers rotate when they expire.
	var c: Dictionary = st["slots"][2]
	c["offer_left"] = 1.0
	var ev3: Array[Dictionary] = Contracts.step(st, 2.0, vf, _offer_fn)
	assert_true(ev3.any(func(e: Dictionary) -> bool: return e["kind"] == "offer" and e["i"] == 2))
	Contracts.auto_accept = true


## [ui2] The simple board: requests start on their own, count from when they were posted, never
## expire, and only need a Claim.
func test_requests_start_on_their_own_and_never_expire() -> void:
	assert_true(Contracts.auto_accept)
	var st: Dictionary = Contracts.state()
	st["slots"] = []
	var stats: Dictionary = {"junk_scooped": 10.0}
	var vf := func(s: Dictionary) -> float: return Contracts.value_of(s, stats, 0)
	Contracts.step(st, 0.0, vf, _offer_fn)
	for s: Dictionary in st["slots"]:
		assert_eq(s["state"], "active", "no Accept step")
		assert_eq(float(s["base"]), 10.0)
	var a: Dictionary = st["slots"][0]
	Contracts.step(st, float(a["time_s"]) * 3.0, vf, _offer_fn)
	assert_eq(a["state"], "active", "no time limit")
	stats["junk_scooped"] = 10.0 + float(a["n"])
	Contracts.step(st, 1.0, vf, _offer_fn)
	assert_eq(a["state"], "done")
	# An old save's open offer starts on the next tick.
	st["slots"][1] = Contracts.make_offer(Contracts.template("scoop"), 0)
	Contracts.step(st, 0.5, vf, _offer_fn)
	assert_eq(st["slots"][1]["state"], "active")


func test_peak_contract_tracks_streak() -> void:
	var st: Dictionary = Contracts.state()
	st["slots"] = [Contracts.make_offer(Contracts.template("streak"), 0)]
	var s: Dictionary = st["slots"][0]
	Contracts.accept_slot(s, 0.0)
	Contracts.note_peak("streak", 2)
	assert_eq(Contracts.count_of(s, Contracts.value_of(s, {}, 0)), 2.0)
	Contracts.note_peak("streak", 1)
	assert_eq(float(s["peak"]), 2.0, "peak never goes down")


func test_streak_request_arriving_mid_sweep_credits_the_next_pickup() -> void:
	var work: WorldEvents = autofree(WorldEvents.new())
	work.streak = Streak.new(WorldEvents.cfg()["streak"])
	work.streak.add_scoop(work.streak.cap())
	watch_signals(work)
	var board: Contracts = autofree(Contracts.new())
	var st := Contracts.state()
	st.slots = [Contracts.wait_slot(0.5), Contracts.wait_slot(60.0), Contracts.wait_slot(60.0)]
	var offer := func(_i: int) -> Dictionary: return Contracts.make_offer(Contracts.template("streak"), 3)
	Contracts.step(st, 0.5, board.live_value, offer)
	var job: Dictionary = st.slots[0]
	assert_eq(job.state, "active")
	assert_eq(board.live_value(job), 0.0, "a pre-existing streak alone earns nothing")
	work.on_patch_take(0, 1.0)
	assert_eq(board.live_value(job), float(job.n), "staying at tier five counts")
	Contracts.step(st, 0.5, board.live_value, offer)
	assert_eq(job.state, "done")
	work.on_patch_take(1, 1.0)
	assert_true(Contracts.step(st, 0.5, board.live_value, offer).is_empty())
	assert_signal_not_emitted(work, "streak_tier_up")
	assert_false(GameState.stats.has("max_streaks"), "no new medal or record")

	# The bonus in the chest survives the walk. The job needs a live streak.
	st.slots[0] = Contracts.wait_slot(0.5)
	Contracts.step(st, 0.5, board.live_value, offer)
	work.streak.tick(work.streak.grace_seconds() + 5.0)
	work.on_patch_take(2, 1.0)
	assert_eq(work.streak.bale_peak, 5)
	assert_eq(board.live_value(st.slots[0]), 4.0)
	work.streak.tick(60.0)
	work.on_patch_take(3, 1.0)
	assert_eq(board.live_value(st.slots[0]), 4.0)


func test_requests_persist() -> void:
	var st: Dictionary = Contracts.state()
	st["slots"] = [Contracts.make_offer(Contracts.template("perfect_bales"), 1), Contracts.wait_slot(33.0)]
	Contracts.accept_slot(st["slots"][0], 4.0)
	st["slots"][0]["left"] = 123.5
	st["done_total"] = 7
	Contracts.owned().append("livery_neon")
	GameState.flags["livery"] = "livery_neon"
	Collection.grant("golden_bolt", true)
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	GameState.from_dict(d)
	var st2: Dictionary = Contracts.state()
	assert_eq(st2["slots"][0]["state"], "active")
	assert_almost_eq(float(st2["slots"][0]["left"]), 123.5, 0.01)
	assert_almost_eq(float(st2["slots"][0]["base"]), 4.0, 0.01)
	assert_eq(str(st2["slots"][0]["tpl"]), "perfect_bales")
	assert_almost_eq(float(st2["slots"][1]["wait"]), 33.0, 0.01)
	assert_eq(int(st2["done_total"]), 7)
	assert_eq(Contracts.done_total(), 7)
	assert_eq(Liveries.equipped(), "livery_neon")
	assert_true("livery_neon" in Contracts.owned())
	assert_true(Collection.has("golden_bolt"))


func test_claim_pays_cubes_or_parts_and_milestone_trinket() -> void:
	var c := Contracts.new()
	var st: Dictionary = Contracts.state()
	var s: Dictionary = Contracts.make_offer(Contracts.template("scoop"), 0)
	s["state"] = "done"
	var p: Dictionary = Contracts.make_offer(Contracts.template("dig_parts"), 0)
	p["state"] = "done"
	st["slots"] = [s, Contracts.make_offer(Contracts.template("scoop"), 0), p]
	assert_eq(c.claim(1), 0.0, "an offer can't be claimed")
	var paid: float = c.claim(0)
	assert_true(paid >= 40.0, "a cube request pays progress-scaled cubes")
	assert_almost_eq(GameState.get_currency("cubes").to_float(), paid, 0.01)
	assert_eq(st["slots"][0]["state"], "wait")
	assert_true(Collection.has("contract_pen"), "first request unlocks its collectible")
	assert_almost_eq(c.claim(2), float(p["parts"]), 0.01)
	assert_almost_eq(GameState.get_currency("parts").to_float(), float(p["parts"]), 0.01, "a parts request pays parts")
	assert_eq(Contracts.done_total(), 2)
	c.free()


func test_reward_track_unlocks_liveries_and_builder_parts() -> void:
	# [money] The token shop is gone: liveries and Builder parts unlock by finished requests.
	var c := Contracts.new()
	assert_ne(Contracts.block_reason("livery_neon"), "", "locked before any request")
	assert_ne(c.buy("livery_neon"), "")
	c.count_done(2)
	assert_true("livery_neon" in Contracts.owned(), "2 requests unlock Neon Underglow")
	assert_eq(c.buy("livery_neon"), "")
	assert_eq(Liveries.equipped(), "livery_neon")
	assert_eq(c.buy("livery_neon"), "", "an unlocked livery toggles")
	assert_eq(Liveries.equipped(), "")
	c.count_done(1)
	assert_eq(RobotBuilder.count("propeller_cap"), 1, "3 requests: the Propeller Cap")
	c.count_done(0)
	assert_eq(RobotBuilder.count("propeller_cap"), 1, "each step is granted once")
	var before: float = GameState.get_currency("parts").to_float()
	c.count_done(17 + 5)  # past the last step (20): one repeat Vintage part per repeat_every
	assert_true(GameState.get_currency("parts").to_float() >= before + RobotParts.value(4) * 2.0 + RobotParts.value(3) * 2.0 - 0.01, "[ui2] the track's rare robot parts pay Parts")
	assert_eq(GameState.parts.size(), 0, "no robot part items")
	c.free()


func test_world_events_count_as_requests() -> void:
	var c := Contracts.new()
	GameState.stats["ev_events_done"] = 4.0
	c._count_events()
	assert_eq(Contracts.done_total(), 0, "the first look only sets the baseline")
	GameState.stats["ev_events_done"] = 6.0
	c._count_events()
	assert_eq(Contracts.done_total(), 2)
	c.free()


# --- Collection ----------------------------------------------------------------------------------

func test_collection_roll_and_grant() -> void:
	assert_eq(Collection.count(), 0)
	var all: Array[String] = Collection.unfound("capsule")
	assert_true(all.size() >= 3)
	var id: String = Collection.roll("capsule", 0.0)
	assert_true(Collection.grant(id, true))
	assert_false(Collection.grant(id, true), "no duplicates")
	assert_false(id in Collection.unfound("capsule"))
	for t: String in Collection.unfound("capsule"):
		Collection.grant(t, true)
	assert_eq(Collection.roll("capsule", 0.5), "", "complete source rolls nothing")
	for t: Dictionary in Collection.defs():
		assert_ne(Collection.source_name(str(t["source"])), "", "every trinket has a source")


func test_blink_photo_unlocks_wildlife_visits_only_on_success() -> void:
	var mode := PhotoMode.new()
	add_child_autofree(mode)
	var ctx := {"max_hex_level": 4}
	assert_false(WorldEvents.eligible_ids(ctx)["wildlife_visit"])
	mode.captured.emit("test-photo.png")
	assert_true(WorldEvents.eligible_ids(ctx)["wildlife_visit"])


func test_requests_can_finish_the_supply_and_capsule_collections() -> void:
	var c := Contracts.new()
	autofree(c)
	assert_true(Collection.unfound("supply_drop").is_empty(), "spontaneous crates are off")
	assert_true(Collection.unfound("robot_hiccup").is_empty(), "the globe has no flat robots")
	c.count_done(10)
	assert_false(Collection.has("brass_compass"))
	c.count_done(1)
	assert_true(Collection.has("brass_compass"))
	c.count_done(9)
	for id in ["maker_badge", "signal_crystal"]:
		assert_eq(Collection.def(id).source, "capsule")
	var pending := Collection.unfound("capsule").size()
	assert_gt(pending, 0)
	var step := Contracts.next_track_step(Contracts.done_total())
	assert_eq(step["n"], 25)
	assert_true(Contracts.track_name(step).contains(tr("Curio Capsule")))
	for i: int in pending:
		var before := GameState.get_currency("parts").to_float()
		c.count_done(5)
		assert_gte(GameState.get_currency("parts").to_float() - before, float(RobotParts.value(3)) - 0.01)
		assert_eq(Collection.unfound("capsule").size(), pending - i - 1)
		c.count_done(0)
		assert_eq(Collection.unfound("capsule").size(), pending - i - 1)
	assert_true(Collection.unfound("contracts").is_empty())
	assert_true(Collection.has("maker_badge") and Collection.has("signal_crystal"))
	assert_true(Contracts.next_track_step(Contracts.done_total()).is_empty())
	var total := Collection.count()
	c.count_done(5)
	assert_eq(Collection.count(), total)


func test_bale_bonus_follows_the_pieces_actually_in_that_hopper() -> void:
	var s := Streak.new({"per_tier": 10, "max_tier": 5, "bonus_per_tier": 0.03, "grace_s": 0.5, "drain_per_s": 100.0})
	s.add_scoop(30)
	assert_almost_eq(s.bale_bonus(), 0.09, 0.0001)
	assert_eq(s.take_bale_peak(), 0.09)
	assert_eq(s.bale_bonus(), 0.0)
	s.add_scoop()
	assert_eq(s.bale_peak, 3, "the next scoop can keep the streak")
	s.tick(1.0)
	assert_eq(s.tier(), 0)
	assert_almost_eq(s.take_bale_peak(), 0.09, 0.0001, "the hopper held that load through the walk")
	s.add_scoop(50)
	assert_almost_eq(s.take_bale_peak(), 0.15, 0.0001)
	s.tick(1.0)
	s.add_scoop()
	assert_eq(s.take_bale_peak(), 0.0, "a new hopper after a long break starts fresh")


func test_board_keeps_cleanup_work_available_across_claims_and_legacy_refills() -> void:
	var c := autofree(Contracts.new()) as Contracts
	c.rng.seed = 4471
	GameState.flags.has_baler = true
	for seed_number in 50:
		c.rng.seed = seed_number
		Contracts.slots().clear()
		Contracts.step(Contracts.state(), 0.0, c.live_value, c.new_offer)
		var ids: Array = []
		var routine := 0
		for slot: Dictionary in Contracts.slots():
			assert_false(ids.has(slot.tpl))
			ids.append(slot.tpl)
			if slot.tpl in ["clean_hexes", "scoop", "team_press"]:
				routine += 1
		assert_eq(routine, 2, "two requests advance from a regular cleanup")
	# Existing players keep their accepted and finished jobs. Use just
	# the newly open slot to offer work that advances while sweeping.
	var old := Contracts.make_offer(Contracts.template("dig_parts"), 2)
	Contracts.accept_slot(old, 3.0)
	var finished := Contracts.make_offer(Contracts.template("pure_bales"), 0)
	finished.state = "done"
	Contracts.state().slots = [old, finished, Contracts.wait_slot(1.0)]
	Contracts.step(Contracts.state(), 1.1, c.live_value, c.new_offer)
	assert_eq(Contracts.slots()[0].base, 3.0)
	assert_eq(Contracts.slots()[1].state, "done")
	assert_has(["clean_hexes", "scoop", "team_press"], Contracts.slots()[2].tpl)
	assert_gt(c.claim(1), 0.0)
	Contracts.step(Contracts.state(), 145.0, c.live_value, c.new_offer)
	assert_has(["clean_hexes", "scoop", "team_press"], Contracts.slots()[1].tpl)
	assert_ne(Contracts.slots()[1].tpl, Contracts.slots()[2].tpl)


func test_shared_press_request_counts_both_sources_once_through_continue() -> void:
	var c := autofree(Contracts.new()) as Contracts
	GameState.flags.has_baler = true
	GameState.stats = {"robot_bales": 545, "cubes_made": 497}
	var order := Contracts.make_offer(Contracts.template("team_press"), 3)
	Contracts.state().slots = [order, Contracts.wait_slot(2.0), Contracts.wait_slot(2.0)]
	Contracts.step(Contracts.state(), 0.1, c.live_value, c.new_offer)
	assert_eq(Contracts.count_of(order, c.live_value(order)), 0.0)
	GameState.inc_stat("robot_bales", 31)
	GameState.inc_stat("cubes_made", 22)
	GameState.inc_stat("cubes_cashed", 9)
	GameState.flags["contracts"] = JSON.parse_string(JSON.stringify(Contracts.state()))
	Contracts.step(Contracts.state(), 0.1, c.live_value, c.new_offer)
	var loaded: Dictionary = Contracts.slots()[0]
	assert_eq(Contracts.count_of(loaded, c.live_value(loaded)), 53.0)
	assert_eq(loaded.state, "active")
	assert_eq(c.claim(0), 0.0)
	GameState.inc_stat("cubes_made")
	Contracts.step(Contracts.state(), 0.1, c.live_value, c.new_offer)
	assert_eq(loaded.state, "done")
	assert_eq(c.claim(0), 90.0)
	assert_eq(c.claim(0), 0.0)
	assert_eq(Contracts.done_total(), 1)
	assert_eq(Contracts.slots()[0].previous, "team_press")
	assert_ne(c.new_offer(0).tpl, "team_press", "rotate jobs if the board can offer something different")


func test_request_board_teaches_sorting_then_reserves_the_tip_for_pure_jobs() -> void:
	var upgrades := GameState.upgrades
	GameState.upgrades = {"baler": 1}
	GameState.flags["bench_tier"] = BenchTiers.tier_for_tab("contracts")
	var panel := ContractsPanel.new()
	add_child_autofree(panel)
	assert_true(panel._sort_hint.visible)
	assert_false("{cube}" in panel._sort_hint.text)
	assert_false(panel._sort_hint.text.is_empty())
	GameState.stats["pure_cubes"] = 1
	panel.refresh()
	assert_false(panel._sort_hint.visible)
	var job := Contracts.make_offer(Contracts.template("pure_bales"), 0)
	Contracts.accept_slot(job, 1.0)
	Contracts.slots().append(job)
	panel.refresh()
	assert_true(panel._sort_hint.visible)
	job["state"] = "done"
	panel.refresh()
	assert_false(panel._sort_hint.visible)
	await get_tree().process_frame
	GameState.upgrades = upgrades


func test_streak_uses_only_elapsed_time_beyond_grace() -> void:
	for hz: int in [0, 1, 15, 30, 60, 120, 144]:
		var s := Streak.new({"per_tier": 30, "grace_s": 2.2, "drain_per_s": 9.0})
		s.add_scoop(63.0)
		var remaining := s.grace_seconds() + 0.2
		var step := 1.0 / hz if hz > 0 else remaining  # one stalled frame
		while remaining > 0.0:
			var dt := minf(step, remaining)
			s.tick(dt)
			remaining -= dt
		assert_almost_eq(s.points, 61.2, 0.0001, "frame rate %d" % hz)
		assert_eq(s.tier(), 2)
		assert_true(s.tick(0.2))
		assert_eq(s.tier(), 1)
		assert_eq(s.bale_peak, 2)


func test_shower_stays_upright_on_both_banks_and_after_a_world_change() -> void:
	var old := JunkCube.planet_radius
	var rain := EventProps.rain()
	add_child_autofree(rain)
	var drops := rain.get_node("Drops") as CPUParticles3D
	var splash := rain.get_node("Splash") as CPUParticles3D
	for up: Vector3 in [Vector3(0.68, 0.72, 0.12).normalized(), Vector3.LEFT, Vector3.DOWN, Vector3.UP]:
		JunkCube.planet_radius = 0.0 if up == Vector3.UP else 1840.0
		var at := Vector3(20, 1.5, 4) if up == Vector3.UP else up * 1840.0
		EventProps.place_rain(rain, at)
		assert_lt(drops.global_position.distance_to(at + up * 16.0), 0.001)
		assert_lt(splash.global_position.distance_to(at + up * 0.1), 0.001)
		assert_almost_eq(up.dot(drops.gravity), -12.0, 0.0001)
		assert_almost_eq(up.dot(splash.gravity), -9.0, 0.0001)
	JunkCube.planet_radius = old
	for particles: CPUParticles3D in [drops, splash]:
		var mat := (particles.mesh as QuadMesh).material as StandardMaterial3D
		assert_not_null(mat.albedo_texture)
		assert_eq(mat.billboard_mode, BaseMaterial3D.BILLBOARD_ENABLED)
		assert_gt(mat.distance_fade_min_distance, 2.0)
		assert_gt(mat.distance_fade_max_distance, mat.distance_fade_min_distance)


## Nine lit, see-through puddles ran every lamp near Lumi for each of their pixels, and each had its
## own material written every frame.
func test_the_puddles_of_a_shower_share_one_unlit_material() -> void:
	var a: MeshInstance3D = autofree(EventProps.puddle(0.5))
	var b: MeshInstance3D = autofree(EventProps.puddle(1.3))
	assert_eq(a.material_override, b.material_override)
	assert_eq(a.mesh, b.mesh)
	assert_almost_eq(b.scale.x, 1.3, 0.001, "the size is the node's own")
	var code: String = (a.material_override as ShaderMaterial).shader.code
	assert_string_contains(code, "render_mode unshaded")
	EventProps.light_puddles({"sky_hor": Vector3(0.1, 0.2, 0.3)})
	assert_eq((b.material_override as ShaderMaterial).get_shader_parameter("sky_hor"), Vector3(0.1, 0.2, 0.3))
	EventProps.light_puddles({"sky_hor": Vector3(0.6, 0.66, 0.74)})
	var first: Node3D = autofree(EventProps.rain())
	var second: Node3D = autofree(EventProps.rain())
	for part: String in ["Drops", "Splash"]:
		assert_eq((first.get_node(part) as CPUParticles3D).mesh.surface_get_material(0), (second.get_node(part) as CPUParticles3D).mesh.surface_get_material(0), part + ": made once for every shower")


class QuietWorld extends Node3D:
	var launching: bool = false


## An event's clock ran on behind the ending film, so it was over before anybody saw it.
func test_the_event_clock_waits_for_a_story_film() -> void:
	var ev := WorldEvents.new()
	autofree(ev)
	var w := QuietWorld.new()
	add_child_autofree(w)
	ev.world = w
	assert_false(ev._paused())
	var film := Node.new()
	film.add_to_group(StoryScene.FILMS)
	add_child_autofree(film)
	assert_true(ev._paused())


class SurveyWorld extends QuietWorld:
	var map_open := false
	var patch: Node3D

	func any_modal_open() -> bool:
		return false  # the survey is live

	func any_screen_open() -> bool:
		return map_open


func test_the_survey_hides_the_event_so_its_time_waits() -> void:
	var w := SurveyWorld.new()
	add_child_autofree(w)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	var ev: WorldEvents = autofree(WorldEvents.new())
	ev.world = w
	ev.streak = Streak.new()
	ev._loaded = true
	ev.active = {"id": "rain_shower", "left": 10.0}
	ev._keep_saved()
	w.map_open = true
	ev._process(0.25)
	assert_eq(ev.active["left"], 10.0)
	assert_eq(WorldEvents.persist_state()["active"]["left"], 10.0)
	w.map_open = false
	ev._process(0.25)
	assert_eq(ev.active["left"], 9.75)
	assert_eq(WorldEvents.persist_state()["active"]["left"], 9.75)
