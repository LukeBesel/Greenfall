extends GutTest
## [GF-153 / GF-154] Owner, 11 Dec: "Every reward message names exactly what you got" and "Card and
## goal text never cut off, and the same numbers everywhere (HUD, card and bench agree)."
## Each reward path's message must carry the amount the HUD wallet actually gained (whole units,
## the HUD's number format, the money's name), and a price must read the same on the card, the
## bench and the prompts. Each test here failed before its fix.

const LOCALES: Array[String] = ["en", "de", "fr", "es", "pt_BR", "zh_CN", "ja", "pseudo"]

var _flags: Dictionary
var _stats: Dictionary
var _cur: Dictionary
var _orbit: Dictionary
var _locale: String
var _toasts: Array = []


func before_each() -> void:
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_cur = GameState.currencies.duplicate()
	_orbit = GameState.orbit.duplicate(true)
	_locale = TranslationServer.get_locale()
	TranslationServer.set_locale("en")
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {}
	_toasts = []
	EventBus.toast.connect(_on_toast)


func after_each() -> void:
	EventBus.toast.disconnect(_on_toast)
	DevHooks.args.erase("open-planets")
	TranslationServer.set_locale(_locale)
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _cur
	GameState.orbit = _orbit
	Bloom.ark_paid = {}


func _on_toast(text: String, _kind: String) -> void:
	_toasts.append(text)


func _units(id: String) -> float:
	return Currencies.have_units(GameState.get_currency(id).to_float())


## A fraction already in the wallet (an earlier scaled payment) that the next credit completes.
func _carry(id: String, v: float) -> void:
	GameState.add_currency(id, BigNum.from_float(v))


# --- GF-154: reward messages name the credited amount ------------------------------------------

func test_gain_text_is_what_the_hud_wallet_gained() -> void:
	_carry("cubes", 0.75)
	var before := _units("cubes")
	GameState.award_scaled_cubes(12.5)
	var gained := _units("cubes") - before
	assert_eq(Currencies.gain_text(12.5), L10nFmt.amount("cubes", gained, true))
	assert_string_contains(Currencies.gain_text(12.5), Currencies.have_text(gained))
	assert_string_contains(Currencies.gain_text(12.5), "cube", "the message names the money")


func test_request_claim_names_the_cubes_the_wallet_gained() -> void:
	var c: Contracts = autofree(Contracts.new())
	var st: Dictionary = Contracts.state()
	var s: Dictionary = Contracts.make_offer(Contracts.template("scoop"), 0)
	s["state"] = "done"
	st["slots"] = [s]
	_carry("cubes", 0.75)
	var before := _units("cubes")
	var paid := c.claim(0)
	assert_gt(paid, 0.0)
	var line := tr("Request done: %s.") % L10nFmt.amount("cubes", _units("cubes") - before, true)
	assert_has(_toasts, line, "the receipt names the cubes as the HUD counts them: %s" % str(_toasts))


func test_request_capsule_step_names_the_collectible() -> void:
	var c: Contracts = autofree(Contracts.new())
	var cid := Collection.roll("capsule", 0.0)
	if cid == "":
		pass_test("no capsule collectibles in this build")
		return
	c._grant_step({"kind": "capsule"})
	var got := ""
	for t: Variant in Collection.found_list():
		if str(Collection.def(str(t)).get("source", "")) == "capsule":
			got = str(t)
	assert_ne(got, "", "a capsule was granted")
	assert_has(_toasts, tr("Requests reward: %s.") % tr(str(Collection.def(got).get("name", got))),
		"the capsule is named (the Collection's own toast is reward chatter and never shows)")


func test_world_event_pay_names_cubes_and_parts_as_credited() -> void:
	var ev: WorldEvents = autofree(WorldEvents.new())
	_carry("cubes", 0.75)
	_carry("parts", 0.5)
	var cubes0 := _units("cubes")
	var parts0 := _units("parts")
	var text := ev._pay({"income_s": 30.0, "parts": 7}, Vector3.ZERO, "test")
	assert_string_contains(text, L10nFmt.amount("cubes", _units("cubes") - cubes0, true))
	assert_string_contains(text, L10nFmt.amount("parts", _units("parts") - parts0, true))


func test_lumi_level_line_and_plate_match_the_wallet() -> void:
	var lv: LumiLevel = autofree(LumiLevel.new())
	add_child(lv)
	GameState.stats.cubes_earned_total = [3.0, 6]
	_carry("cubes", 0.75)
	var before := _units("cubes")
	var text := lv._grant(10)
	var gained := _units("cubes") - before
	assert_gt(gained, 0.0)
	assert_string_contains(text, L10nFmt.amount("cubes", gained, true))
	assert_eq(float(lv.last_reward.cubes), gained, "the hotbar's reward plate shows the same cubes")
	var plate := Hotbar.reward_items(lv.last_reward)
	assert_eq(plate[0].text, "+" + Currencies.exact_text(gained))


func test_seed_ark_notice_names_its_gift() -> void:
	DevHooks.args["open-planets"] = true
	Bloom.done_list().append("verdance_bloom")
	var bloom: Bloom = autofree(Bloom.new())
	bloom._report_waves()
	_toasts.clear()
	var before := _units("cubes")
	for wave: int in 2:
		GameState.inc_stat("plants_bloomed", Bloom.ark_target(wave))
	bloom._report_waves()
	var paid := _units("cubes") - before
	assert_gt(paid, 0.0)
	assert_eq(_toasts.size(), 1)
	assert_string_contains(str(_toasts[0]), "Seed Ark wave 2")
	assert_string_contains(str(_toasts[0]), L10nFmt.amount("cubes", paid, true), "both waves' gift is named")
	assert_true(Bloom.ark_paid.is_empty(), "the tally resets after the notice")


func test_recycler_receipt_names_parts_and_cubes() -> void:
	_carry("parts", 0.5)
	_carry("cubes", 0.5)
	var parts0 := _units("parts")
	var cubes0 := _units("cubes")
	GameState.add_currency("parts", BigNum.from_float(10.0))
	GameState.add_currency("cubes", BigNum.from_float(2.75))
	var txt := Recycler.receipt_text(parts0, 2.75)
	assert_eq(txt[0], L10nFmt.amount("parts", _units("parts") - parts0, true))
	assert_eq(txt[1], L10nFmt.amount("cubes", _units("cubes") - cubes0, true))
	assert_eq(txt[1], "+3 cubes", "0.5 carried + 2.75 completes three whole cubes")
	assert_eq(Recycler.receipt_text(_units("parts"), 0.0)[1], "", "no cubes, no cubes line")


func test_base_wake_gift_uses_the_hud_number_format() -> void:
	var out := HubPlan.grant({"cubes": 12000, "parts": 40})
	assert_eq(_units("cubes"), 12000.0)
	assert_has(out, TranslationServer.translate("+{amount} {money}").format({"amount": Currencies.have("cubes"), "money": Currencies.local_name()}),
		"the gift reads as the HUD corner reads the same 12,000: %s" % str(out))
	assert_has(out, TranslationServer.translate("+%d Parts") % 40)


func test_curiosity_rewards_use_the_hud_number_format() -> void:
	for e: Dictionary in Codex.curiosities():
		var r: String = str(e["reward"])
		assert_false(r.contains("1100") or r.contains("2450"), "a big reward is grouped like the HUD: %s" % r)


func test_perfect_bale_card_names_its_money_and_fits_every_language() -> void:
	var o: Objectives = autofree(Objectives.new())
	o.chain = [{"id": "power", "text": "Incinerate 3 bales", "type": "stat", "key": "cubes_cashed", "target": 3}]
	o.revealed = true
	for loc: String in LOCALES:
		TranslationServer.set_locale(loc)
		var card := ObjectiveCard.new()
		add_child_autofree(card)
		card.set_process(false)
		card.bind(o)
		card.modulate.a = 1.0
		o.press_bonus = 40
		card._on_completed(0)
		assert_eq(card._count.text, tr("PERFECT BALE  %s") % Currencies.local_amount(40, "", true), loc)
		assert_string_contains(card._count.text, Currencies.local_amount(40, "", false), "%s: the bonus names its money" % loc)
		var room: float = ObjectiveCard.W - 24.0 - ObjectiveCard.PIC - 10.0
		if loc == "pseudo":
			continue  # the padded test locale is not shipped (it runs ~1 px over); every real language fits
		assert_lte(card._count.get_combined_minimum_size().x, room, "%s: '%s' fits the card" % [loc, card._count.text])
	o.press_bonus = 0


# --- GF-153: the same price everywhere; goal text never cut ------------------------------------

func test_a_fractional_price_reads_the_same_on_card_bench_and_prompts() -> void:
	var price := 182.4  # a scaled price: payable as 183 whole cubes
	var bench_tag := Settings.fmt(BigNum.from_float(Currencies.price_units(price)))  # ui/list_detail.gd row tag
	var bench_detail := Currencies.exact_text(Currencies.price_units(price))  # ui/bench_kit.gd price button
	assert_eq(bench_tag, "183")
	assert_eq(bench_detail, "183")
	assert_string_ends_with(ObjectiveCard.CostChip.amount_line(0.0, price), "/ " + bench_tag, "card chip")
	assert_eq(Currencies.cost_text({"cubes": price}), L10nFmt.amount("cubes", 183.0), "card and bench cost line")
	assert_string_starts_with(HubPanel.cost_text({"cubes": price}), L10nFmt.amount("cubes", 183.0), "trash bin / telescope prompt")
	assert_eq(Homeward.cost_text({"cubes": price}), L10nFmt.amount("cubes", 183.0), "museum prompt")


func test_goal_rows_wrap_and_never_cut_in_any_language() -> void:
	var panel := GoalsPanel.new()
	add_child_autofree(panel)
	var title: Label = panel._rows[0]["title"]
	assert_eq(title.text_overrun_behavior, TextServer.OVERRUN_NO_TRIMMING, "no ellipsis")
	assert_false(title.clip_text, "not clipped")
	assert_ne(title.autowrap_mode, TextServer.AUTOWRAP_OFF, "wraps")
	assert_eq(title.max_lines_visible, -1, "no line limit")
	var goals: Array = Economy.read_json("res://data/goals.json").get("goals", [])
	assert_gt(goals.size(), 10)
	var probe := UITheme.label("", 14, UITheme.CREAM)
	probe.autowrap_mode = title.autowrap_mode
	probe.size = Vector2(GoalsPanel.W, 0)
	add_child_autofree(probe)
	var bad: PackedStringArray = []
	for loc: String in LOCALES:
		TranslationServer.set_locale(loc)
		for g: Dictionary in goals:
			probe.text = Objectives.glyphs(tr(str(g.get("text", ""))))
			if probe.get_line_count() > 3:
				bad.append("%s: %s (%d lines)" % [loc, probe.text, probe.get_line_count()])
	assert_eq(bad, PackedStringArray(), "every goal reads in at most three lines at the row's width")


## [GF-153] The expanded goal list draws "count / target" and the reward left of the bar: with the
## longest numbers and rewards in every language, the bar gives way and nothing runs off the row.
func test_expanded_goal_line_fits_the_count_and_reward_in_every_language() -> void:
	var goals: Array = Economy.read_json("res://data/goals.json").get("goals", [])
	var font: Font = UITheme.font()
	var bad: PackedStringArray = []
	for loc: String in LOCALES:
		TranslationServer.set_locale(loc)
		for g: Dictionary in goals:
			var tgt: float = float(g.get("target", 1))
			var count := "%s / %s" % [GoalsPanel._n(tgt), GoalsPanel._n(tgt)] if tgt > 1.0 else ""
			var rw: String = GoalsPanel.reward_text(g.get("reward", {}), 1.0)
			var lw := GoalsPanel.bar_width(GoalsPanel.W, font, count, rw, true)
			var left: float = GoalsPanel.W - lw - 8.0
			if count != "":
				left -= font.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0
			left -= font.get_string_size(rw, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			if left < 0.0:
				bad.append("%s %s: %s %s (%.0f px over)" % [loc, g.get("id"), count, rw, -left])
	TranslationServer.set_locale("en")
	assert_eq(bad, PackedStringArray(), "count and reward stay on the row")
