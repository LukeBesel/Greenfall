extends GutTest
## F011. The opening as a closed loop on the game's own rules
## (systems/fable/f011/opening_loop.gd): what the Bot Bay's kit does to the
## wait for the first Scoopie under missed presses and optional spending.

const OpeningLoop := preload("res://systems/fable/f011/opening_loop.gd")
const BillGuard := preload("res://systems/fable/f011/bill_guard.gd")
const LOOP_PATH := "res://systems/fable/f011/opening_loop.gd"

var _loop: OpeningLoop


func after_each() -> void:
	if _loop:
		_loop.close()
		_loop = null
	await get_tree().process_frame


func _play(overrides: Dictionary, world_seed: int = 4471) -> Dictionary:
	if _loop:
		_loop.close()
	_loop = OpeningLoop.new()
	_loop.open(self, world_seed)
	await get_tree().process_frame  # LumiLevel hooks the goal XP listener a frame late
	var r := _loop.run(overrides)
	print("[f011] ", JSON.stringify(_line(r, world_seed)))
	return r


func _line(r: Dictionary, world_seed: int) -> Dictionary:
	var t: Dictionary = r["stage_t"]
	var out := {"policy": r["policy"], "seed": world_seed, "hired": r["hired"], "loads": r["loads"], "trips": r["trips"],
		"stall_s": snappedf(r["stall_s"], 0.1), "cubes": snappedf(r["cubes"], 0.1), "parts": int(r["parts"]),
		"earned": snappedf(r["earned"], 0.1), "clean": r["clean"], "presses": r["presses"],
		"walk_s": roundi(r["walk_s"]), "work_s": roundi(r["work_s"]), "wait_s": roundi(r["wait_s"]), "shop_s": roundi(r["shop_s"])}
	for s: String in ["chest", "baler", "power", "tower", "juno", "bay", "hire"]:
		out[s + "_min"] = snappedf(float(t.get(s, -60.0)) / 60.0, 0.01)
	var optional: Array[String] = []
	for p: Dictionary in r["purchases"]:
		if not p["story"]:
			optional.append("%s@%.1f" % [p["id"], float(p["t"]) / 60.0])
	out["optional"] = optional
	return out


const POLICIES: Array[Dictionary] = [
	{"name": "thrifty_320"},
	{"name": "thrifty_520", "reaction_ms": 520.0},
	{"name": "late_900", "reaction_ms": 900.0},
	{"name": "novice", "reaction_ms": 600.0, "reaction_sigma": 0.5, "lapse": 0.2, "early": 0.15, "walk": 0.8, "shop_s": 12.0},
	{"name": "perks", "spend": "perks"},
	{"name": "impulsive_story_first", "spend": "impulsive"},
	{"name": "impulsive_optional_first", "spend": "impulsive", "optional_first": true},
	{"name": "impulsive_protected", "spend": "impulsive", "optional_first": true, "protect_bill": true},
	{"name": "kit_on_juno", "spend": "juno", "optional_first": true, "optional_from": "hire"},
	{"name": "kit_on_juno_520", "reaction_ms": 520.0, "spend": "juno", "optional_first": true, "optional_from": "hire"},
	{"name": "kit_on_juno_novice", "reaction_ms": 600.0, "reaction_sigma": 0.5, "lapse": 0.2, "early": 0.15, "walk": 0.8, "shop_s": 12.0, "spend": "juno", "optional_first": true, "optional_from": "hire"},
	{"name": "kit_on_juno_protected", "spend": "juno", "optional_first": true, "optional_from": "hire", "protect_bill": true},
	{"name": "kit_on_juno_voucher", "spend": "juno", "optional_first": true, "optional_from": "hire", "kit_voucher": true},
	{"name": "impulsive_voucher", "spend": "impulsive", "optional_first": true, "kit_voucher": true},
	{"name": "novice_impulsive", "reaction_ms": 600.0, "reaction_sigma": 0.5, "lapse": 0.2, "early": 0.15, "walk": 0.8, "shop_s": 12.0, "spend": "impulsive", "optional_first": true},
	{"name": "novice_protected", "reaction_ms": 600.0, "reaction_sigma": 0.5, "lapse": 0.2, "early": 0.15, "walk": 0.8, "shop_s": 12.0, "spend": "impulsive", "optional_first": true, "protect_bill": true},
]



const SEEDS: Array[int] = [4471, 7, 90210]
const NOVICE := {"reaction_ms": 600.0, "reaction_sigma": 0.5, "lapse": 0.2, "early": 0.15, "walk": 0.8, "shop_s": 12.0}
const KIT_ON_JUNO := {"spend": "juno", "optional_first": true, "optional_from": "hire"}


func _with(base: Dictionary, more: Dictionary) -> Dictionary:
	var p := base.duplicate()
	p.merge(more, true)
	return p


func _kit(r: Dictionary) -> Dictionary:
	return r["ledger"].get("build:bot_bay", {})


## Every cube and Part in the wallet came from the game's own payouts, and
## what came in less what was spent is what is left.
func _assert_books(r: Dictionary, label: String) -> void:
	assert_eq(r["bad_credits"], [], label + ": no balance rose outside a game payout")
	for id: String in ["cubes", "parts"]:
		var total := float(r["start"][id])
		for source: String in r["ledger"]:
			total += float(r["ledger"][source][id]) - float(r["ledger"][source]["spent_" + id])
		assert_almost_eq(total, float(r[id]), 0.01, "%s: the %s ledger closes" % [label, id])
		assert_gte(float(r["lowest"][id]), 0.0, "%s: %s never went below zero" % [label, id])
	var kit := _kit(r)
	if r["stage_t"].has("bay"):
		assert_almost_eq(float(kit.get("cubes", 0.0)), 150.0, 0.001, label + ": the Bay paid its 150 cubes once")
		assert_almost_eq(float(kit.get("parts", 0.0)), 40.0, 0.001, label + ": the Bay paid its 40 Parts once")
		assert_almost_eq(float(kit.get("spent_cubes", 0.0)), 180.0, 0.001, label + ": the Bay took 180 cubes once")
		assert_almost_eq(float(kit.get("spent_parts", 0.0)), 35.0, 0.001, label + ": the Bay took 35 Parts once")


func test_the_simulation_never_credits_a_currency_itself() -> void:
	var source := FileAccess.get_file_as_string(LOOP_PATH)
	assert_gt(source.length(), 1000)
	for call: String in ["add_currency", "add_all(", "refund_currency", "award_scaled_cubes", "add_away_cubes",
			"add_crew_sale", "currencies[", "Research.grant", "robot_total() +", ".grant("]:
		assert_eq(source.find(call), -1, "opening_loop.gd must not call " + call)


func test_a_thrifty_player_hires_with_the_kit_on_every_seed() -> void:
	for world_seed: int in SEEDS:
		var r := await _play({"name": "thrifty_320"}, world_seed)
		assert_true(r["hired"])
		_assert_books(r, "thrifty %d" % world_seed)
		assert_almost_eq(float(r["stall_s"]), 5.0, 0.01, "the hire is the next row bought after the Bay")
		assert_between(float(r["hire_s"]) / 60.0, 5.0, 8.0, "first hire in the 5 to 8 minute window")
		assert_eq(int(r["presses"]["perfect"]), int(GameState.stats["cubes_made"]), "a 320 ms press is always inside the 0.74 s cue")


func test_the_same_policy_and_seed_replay_identically() -> void:
	var p := _with(NOVICE, {"name": "novice", "seed": 11})
	var a := await _play(p)
	var b := await _play(p)
	assert_eq(a["hire_s"], b["hire_s"])
	assert_eq(a["presses"], b["presses"])
	assert_eq(JSON.stringify(a["ledger"]), JSON.stringify(b["ledger"]))
	var c := await _play(_with(p, {"seed": 12}))
	assert_ne(JSON.stringify(a["presses"]), JSON.stringify(c["presses"]), "another player seed misses different presses")


## A press past the 0.74 s cue lets the held scoop take more: the bale loses
## the Perfect bonus (and 20% past the grace). The kit still covers the hire.
func test_missed_presses_cost_income_but_never_the_kit() -> void:
	for world_seed: int in SEEDS:
		var sharp := await _play({"name": "thrifty_320"}, world_seed)
		var late := await _play({"name": "late_900", "reaction_ms": 900.0}, world_seed)
		var novice := await _play(_with(NOVICE, {"name": "novice"}), world_seed)
		for r: Dictionary in [late, novice]:
			assert_true(r["hired"])
			_assert_books(r, "%s %d" % [r["policy"], world_seed])
			assert_gt(int(r["presses"]["late_ok"]) + int(r["presses"]["late_penalized"]), 0, "some presses were late")
			assert_lte(float(r["stall_s"]), float(r["shop_s"]), "no wait between the Bay and the hire")
		# Bales pressed in place for Juno's first block are still in the field
		# at the hire, so the average is over the bales that reached the scale.
		assert_lt(float(late["ledger"]["sale"]["cubes"]) / int(late["sold"]),
			float(sharp["ledger"]["sale"]["cubes"]) / int(sharp["sold"]), "late bales sell for less on average")
		assert_gt(float(novice["hire_s"]), float(sharp["hire_s"]), "a novice hires later")
		assert_lt(float(novice["hire_s"]) / 60.0, 10.0, "and still inside ten minutes")


## The reported stall: Juno's Lantern I (60) and Scanner I (90) are on the
## bench when the Bay pays its 150 cubes, and nothing marks the trade-off.
func test_the_kit_spent_on_juno_reproduces_the_wait_for_the_first_hire() -> void:
	assert_eq(float(Glim.track("light")["tiers"][0]["cost"]["cubes"]) + float(Glim.track("scan")["tiers"][0]["cost"]["cubes"]),
		float(BenchTiers.def(2)["grants"]["cubes"]), "Lantern I and Scanner I cost exactly the kit")
	var longest := 0.0
	for world_seed: int in SEEDS:
		for base: Dictionary in [{"name": "kit_on_juno"}, _with(NOVICE, {"name": "kit_on_juno_novice"})]:
			var r := await _play(_with(base, KIT_ON_JUNO), world_seed)
			assert_true(r["hired"])
			_assert_books(r, "%s %d" % [r["policy"], world_seed])
			var bought: Array = r["purchases"].filter(func(p: Dictionary) -> bool: return not p["story"]).map(func(p: Dictionary) -> String: return p["id"])
			assert_eq(bought.slice(0, 2), ["glim_light", "glim_scan"], "the bench sold both with the kit")
			assert_gt(float(r["stall_s"]), 60.0, "the hire then waits on 150 cubes")
			var at_hire: Dictionary = r["purchases"].filter(func(p: Dictionary) -> bool: return p["id"] == "scoopie")[0]
			assert_gte(float(at_hire["parts"]) + 30.0, 40.0, "Parts were never the shortage")
			longest = maxf(longest, float(r["stall_s"]))
			if base["name"] == "kit_on_juno":
				# Not fitted: the real --autoplay run bought both rows and nothing
				# else, waited 352 s and hired at 12.6 minutes.
				assert_between(float(r["stall_s"]), 300.0, 480.0, "the sharp player's wait brackets the real bot's 352 s")
				assert_between(float(r["hire_s"]) / 60.0, 11.0, 15.0, "and the hire its 12.6 minutes")
	print("[f011] longest wait after the Bay with the kit spent on Juno: %.0f s" % longest)
	assert_gt(longest, 300.0, "a novice on one of three seeds waits over five minutes")


## Two candidate remedies, compared on the same seeds and the same player.
func test_protecting_the_bill_or_prepaying_the_scoopie_removes_the_wait() -> void:
	for world_seed: int in SEEDS:
		for base: Dictionary in [{"name": "kit_on_juno"}, _with(NOVICE, {"name": "kit_on_juno_novice"})]:
			var stalled := await _play(_with(base, KIT_ON_JUNO), world_seed)
			for remedy: String in ["protect_bill", "kit_voucher"]:
				var p := _with(base, KIT_ON_JUNO)
				p[remedy] = true
				p["name"] = "%s+%s" % [base["name"], remedy]
				var r := await _play(p, world_seed)
				assert_true(r["hired"])
				_assert_books(r, "%s %d" % [p["name"], world_seed])
				assert_lte(float(r["stall_s"]), 2.0 * float(r["shop_s"]) + 0.01, remedy + ": the hire follows the Bay")
				assert_lt(float(r["hire_s"]), float(stalled["hire_s"]) - 240.0, remedy + ": the first robot comes over four minutes sooner")


## A player who buys whatever the bench lights up, before the story row.
## The wait moves in front of the Bay, and only then does a remedy at the
## Bay stop helping.
func test_impulsive_spending_delays_the_bay_itself() -> void:
	for world_seed: int in SEEDS:
		var thrifty := await _play({"name": "thrifty_320"}, world_seed)
		var story_first := await _play({"name": "impulsive_story_first", "spend": "impulsive"}, world_seed)
		var optional_first := await _play({"name": "impulsive_optional_first", "spend": "impulsive", "optional_first": true}, world_seed)
		var voucher := await _play({"name": "impulsive_voucher", "spend": "impulsive", "optional_first": true, "kit_voucher": true}, world_seed)
		for r: Dictionary in [story_first, optional_first, voucher]:
			assert_true(r["hired"], "optional spending never locks the opening")
			_assert_books(r, "%s %d" % [r["policy"], world_seed])
		assert_gte(float(story_first["hire_s"]), float(thrifty["hire_s"]), "spending the change after each story row is never faster")
		assert_gt(float(optional_first["bay_s"]), float(story_first["bay_s"]) + 600.0, "optional rows first: the Bay itself is over ten minutes later still")
		assert_almost_eq(float(voucher["bay_s"]), float(optional_first["bay_s"]), 0.01, "a prepaid Scoopie cannot move the Bay")


## The proposed guard against the live bench: right after the Bay, with the
## kit in the wallet and the Scoopie payable.
func test_the_bill_guard_names_the_rows_that_cost_the_first_hire() -> void:
	_loop = OpeningLoop.new()
	_loop.open(self)
	await get_tree().process_frame
	_loop.run({"name": "to_the_bay", "limit_s": 0.0})
	var guard := 0
	while _loop.stage() != "hire" and guard < 400:
		guard += 1
		assert_true(_loop._field_trip())
		_loop._yard_visit_until("hire")
	assert_eq(_loop.stage(), "hire")
	var bill: Dictionary = _loop._story_bill()["cost"]
	print("[f011] guard: Bot Bay asks %s for the first Scoopie | wallet %.1f cubes %d Parts" % [bill, _loop._wallet("cubes"), int(_loop._wallet("parts"))])
	assert_eq([float(bill["cubes"]), float(bill["parts"])], [150.0, 30.0])
	assert_true(GameState.can_afford_all(bill), "the kit covers it")
	# Spend down to the kit alone, as when the Bay took the last cube.
	var spare := _loop._wallet("cubes") - 150.0
	assert_true(GameState.spend("cubes", BigNum.from_float(spare)))
	var rows: Array = BenchLists.upgrades(_loop.world)
	var ready: Array = rows.filter(func(r: Dictionary) -> bool: return r["state"] == "ready").map(func(r: Dictionary) -> String: return r["id"])
	var risky := BillGuard.risky_rows(bill, rows)
	print("[f011] guard: ready rows %s | rows that cost the hire %s" % [ready, risky])
	assert_has(ready, "glim_light", "the bench offers Juno's Lantern for the kit")
	assert_has(ready, "glim_scan", "and her Scanner")
	assert_eq(risky.get("glim_light"), {"cubes": 60.0})
	assert_eq(risky.get("glim_scan"), {"cubes": 90.0})
	for id: String in ready:
		assert_true(risky.has(id), "with only the kit left, every ready row costs the hire: " + id)
	# Not payable: nothing to protect, so the guard stays silent.
	assert_true(GameState.spend("cubes", BigNum.from_float(1.0)))
	assert_eq(BillGuard.risky_rows(bill, BenchLists.upgrades(_loop.world)), {})
	assert_true(BillGuard.keeps(bill, {"cubes": 60.0}))
	assert_true(BillGuard.keeps({}, {"cubes": 60.0}))


## Continue after every stage: same wallet, same times, one kit.
func test_continue_after_every_stage_changes_nothing() -> void:
	for base: Dictionary in [{"name": "thrifty_320"}, _with(NOVICE, _with(KIT_ON_JUNO, {"name": "kit_on_juno_novice"}))]:
		var plain := await _play(base)
		var reloaded := await _play(_with(base, {"name": str(base["name"]) + "+continue", "reload_after": ["chest", "baler", "power", "tower", "juno", "bay", "hire"]}))
		_assert_books(reloaded, str(base["name"]) + " with Continue")
		assert_eq(reloaded["stage_t"], plain["stage_t"], "every stage at the same game second")
		assert_eq([reloaded["cubes"], reloaded["parts"]], [plain["cubes"], plain["parts"]], "the same wallet at the hire")
		assert_eq(reloaded["presses"], plain["presses"])
		assert_false(reloaded["ledger"].has("reload"), "loading the save moved no money")
		assert_false(HubBuilds.listed(_loop.world, "bot_bay"), "no second Bay, so no second kit")


## The table in docs/fable/F011.md: tools/fable/f011/sweep.sh reads these lines.
func test_sweep() -> void:
	for world_seed: int in [4471, 7, 90210]:
		for p: Dictionary in POLICIES:
			var r := await _play(p, world_seed)
			assert_true(r["hired"])
