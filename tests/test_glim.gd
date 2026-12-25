extends GutTest
## [buddy] Glim: discovery rule, the early-day clock, upgrade tracks (costs in local money and parts,
## requirements, max tiers), look unlocks and wearing, the scanner's remaining-piece query and the
## night lift on the sky.

var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_world = GameState.world
	GameState.world = {}
	GameState.currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}
	GameState.flags = {}
	GameState.stats = {}
	Glim.dev_all = false


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world


func _give(c: float, p: float = 0.0) -> void:
	GameState.add_currency("cubes", BigNum.from_float(c))
	GameState.add_currency("parts", BigNum.from_float(p))


func test_data_uses_only_local_money_and_parts() -> void:
	var n: int = 0
	for t: Variant in Glim.tracks():
		var tiers: Array = (t as Dictionary)["tiers"]
		assert_between(tiers.size(), 1, 3, "1-3 bought tiers per track")
		assert_eq(((t as Dictionary)["values"] as Array).size(), tiers.size() + 1, "a value per tier + base")
		for tr_: Variant in tiers:
			for k: String in ((tr_ as Dictionary)["cost"] as Dictionary):
				assert_true(k in Currencies.IDS, "cost id %s" % k)
				n += 1
	for slot: String in Glim.SLOTS:
		for l: Variant in Glim.looks(slot):
			var u: Dictionary = (l as Dictionary).get("unlock", {})
			for k: String in (u.get("cost", {}) as Dictionary):
				assert_true(k in Currencies.IDS)
	assert_gt(n, 0)
	for id: String in ["light", "scan", "auto", "magnet", "music"]:
		assert_false(Glim.track(id).is_empty(), id)


func test_found_after_time_and_pieces() -> void:
	assert_false(Glim.is_found())
	assert_false(Glim.ready_to_find(100.0, 200), "too early")
	assert_false(Glim.ready_to_find(900.0, 3), "too few pieces")
	assert_true(Glim.ready_to_find(320.0, 30))
	var mins: float = float(Glim.data()["found"]["min_time_s"]) / 60.0
	assert_between(mins, 5.0, 10.0, "unlocks at about minute 5-10")


func test_clock_longer_days_until_found() -> void:
	assert_lt(Glim.clock_mult(0.5), 1.0, "day runs slower")
	assert_gt(Glim.clock_mult(0.0), 1.0, "night runs faster")
	# Day share of one full cycle (0.25..0.75 is day) while Glim is lost.
	var day_s: float = 0.5 / Glim.clock_mult(0.5)
	var night_s: float = 0.5 / Glim.clock_mult(0.0)
	assert_gt(day_s / (day_s + night_s), 0.65)
	Glim.set_found(true)
	assert_eq(Glim.clock_mult(0.5), 1.0)
	assert_eq(Glim.clock_mult(0.0), 1.0)


func test_night_lift_stays_after_found() -> void:
	assert_eq(SkyDirector.night_lift(), 1.0)
	Glim.set_found(true)
	assert_between(SkyDirector.night_lift(), 0.3, 0.99, "gentler, never off")


func test_buy_needs_found_money_and_requirements() -> void:
	assert_false(Glim.buy("light"), "not found yet")
	Glim.set_found(true)
	assert_false(Glim.buy("light"), "no money")
	_give(100000, 10000)
	assert_eq(Glim.block_reason("auto"), "Needs Hex Scanner 1")
	assert_true(Glim.buy("scan"))
	assert_eq(Glim.tier("scan"), 1)
	assert_true(Glim.buy("auto"))
	var c0: float = GameState.get_currency("cubes").to_float()
	var cost: Dictionary = Glim.next_cost("light")
	assert_true(Glim.buy("light"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), c0 - float(cost.get("cubes", 0.0)), 0.5)
	assert_gt(Glim.value("light", "range"), float(Glim.track("light")["values"][0]["range"]))


func test_tracks_max_out() -> void:
	Glim.set_found(true)
	_give(1.0e7, 1.0e6)
	for id: String in ["light", "scan", "auto", "magnet", "music"]:
		while Glim.buy(id):
			pass
	for id: String in ["light", "scan", "auto", "magnet", "music"]:
		assert_eq(Glim.tier(id), Glim.max_tier(id), id)
		assert_eq(Glim.block_reason(id), "Maxed")
		assert_true(Glim.next_cost(id).is_empty())
	assert_gt(Glim.value("scan", "ring"), 0.0, "top scanner reaches the neighbours")
	assert_gt(Glim.value("auto", "every"), 0.0)
	assert_gt(Glim.value("magnet", "radius"), 0.0)


func test_looks_locked_until_met() -> void:
	Glim.set_found()
	assert_eq(Glim.worn("shells"), "pearl")
	assert_eq(Glim.worn("glows"), "matched")
	assert_false(Glim.look_unlocked("shells", "sunset"))
	assert_false(Glim.wear("shells", "sunset"))
	_give(1000)
	assert_false(Glim.buy_look("shells", "sunset"), "no Locker")
	YardBuilds.mark_built("locker")
	assert_false(Glim.buy_look("shells", "sunset"), "the colour's target comes first")
	assert_false(Glim.look_unlocked("tops", "sprout"))
	GameState.stats["hexes_cleaned"] = 120.0
	assert_true(Glim.look_unlocked("tops", "sprout"))
	assert_false(Glim.look_unlocked("shells", "sunset"), "the price still applies")
	GameState.currencies["cubes"] = BigNum.zero()
	assert_false(Glim.buy_look("shells", "sunset"), "the price is due even after earning the option")
	_give(1000)
	assert_true(Glim.buy_look("shells", "sunset"))
	assert_almost_eq(GameState.get_currency("cubes").to_float(), 850.0, 0.01)
	assert_true(Glim.wear("shells", "sunset"))
	assert_eq(Glim.worn("shells"), "sunset")
	assert_false(Glim.look_unlocked("glows", "ember"))
	Glim.st()["tiers"] = {"light": 3, "scan": 3}
	assert_true(Glim.look_unlocked("glows", "ember"), "six Juno upgrades")


func test_state_survives_serialization() -> void:
	Glim.set_found(true)
	(Glim.st()["tiers"] as Dictionary)["scan"] = 2
	Glim.st()["tops"] = "halo"
	var d: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags))
	GameState.flags = d
	assert_true(Glim.is_found())
	assert_eq(Glim.tier("scan"), 2, "JSON floats read back as tiers")
	assert_eq(Glim.worn("tops"), "halo")


func test_scanner_lists_remaining_pieces() -> void:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var f := HexField.new(5, 3.2, 99)
	f.generate(types)
	var h: int = -1
	for i: int in f.hex_count():
		if not f.is_clean(i) and f.hex_pieces[i].size() > 2:
			h = i
			break
	if h < 0:
		pass_test("no junk hex in this tiny field")
		return
	var all: PackedInt32Array = GlimScan.remaining(f, [h] as Array[int])
	var alive: int = 0
	for pid: int in f.hex_pieces[h]:
		alive += f.piece_alive[pid]
	assert_eq(all.size(), alive)
	f.remove_piece(all[0])
	assert_eq(GlimScan.remaining(f, [h] as Array[int]).size(), alive - 1, "collected pieces drop out")
	assert_eq(GlimScan.remaining(f, [-1] as Array[int]).size(), 0)


func test_night_amount() -> void:
	assert_almost_eq(GlimBot.night_amount(0.5), 0.0, 0.001, "noon: faint")
	assert_almost_eq(GlimBot.night_amount(0.0), 1.0, 0.001, "midnight: full")


func test_music_upgrade_gate() -> void:
	assert_false(Glim.has_music())
	Glim.set_found(true)
	_give(100000, 10000)
	assert_eq(Glim.block_reason("music"), "Needs Lantern 1", "mid-game: after the first lantern tier")
	assert_true(Glim.buy("light"))
	assert_false(Glim.has_music())
	var cost: Dictionary = Glim.next_cost("music")
	for k: String in ["cubes", "parts"]:
		assert_gt(float(cost.get(k, 0.0)), 0.0, "costs both currencies")
	assert_true(Glim.buy("music"))
	assert_true(Glim.has_music())
	assert_gt(Glim.song_bpm(), 0.0)
	Glim.set_found(false)
	assert_false(Glim.has_music(), "no Juno, no music")


func test_scan_hexes_by_tier() -> void:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var f := HexField.new(5, 3.2, 99)
	f.generate(types)
	var c: Vector3 = f.hex_center(0)
	var own: Array[int] = GlimDirector.scan_hexes(f, c, 0)
	assert_eq(own.size(), 1, "tier 1: Lumi's own hex")
	assert_eq(own[0], f.hex_at(c))
	assert_gt(GlimDirector.scan_hexes(f, c, 1).size(), 1, "higher tiers reach the neighbours")


func test_amber_for_pieces_too_heavy() -> void:
	var types: Array = []
	for id: String in Economy.junk_ids:
		types.append(Economy.junk_types[id])
	var f := HexField.new(5, 3.2, 99)
	f.generate(types)
	var ups: Dictionary = GameState.upgrades.duplicate()
	GameState.upgrades = {}
	var small: int = -1
	var large: int = -1
	for pid: int in f.piece_count():
		if Pace.piece_size(f, pid) == Pace.SIZE_SMALL and small < 0:
			small = pid
		elif Pace.piece_size(f, pid) == Pace.SIZE_LARGE and large < 0:
			large = pid
	if small >= 0:
		assert_false(GlimScan.too_big(null, f, small), "small pieces are always liftable")
	if large >= 0 and Pace.lift_class() < Pace.SIZE_LARGE:
		assert_true(GlimScan.too_big(null, f, large), "large pieces are amber before Lift Strength 2")
	GameState.upgrades = ups


func test_bench_reasons() -> void:
	Glim.set_found(true)
	assert_eq(GlimBench.reason_text("auto"), TranslationServer.translate("Needs %s %d") % [TranslationServer.translate("Hex Scanner"), 1])
	assert_eq(GlimBench.reason_text("light"), TranslationServer.translate("Not enough %s or Parts.") % Currencies.local_unit())
	assert_true(HubBuilds.not_enough(GlimBench.reason_text("light")), "the row shows the short form")
	_give(1.0e6, 1.0e5)
	assert_eq(GlimBench.reason_text("light"), "")


func test_workbench_localizes_juno_prerequisites_like_the_upgrade_panel() -> void:
	Glim.set_found(true)
	var locale := TranslationServer.get_locale()
	TranslationServer.set_locale("fr")
	var reasons := {}
	for row: Dictionary in BenchLists._glim():
		reasons[row.id] = row.requires
	var need := GlimBench.reason_text("auto")
	TranslationServer.set_locale(locale)
	assert_ne(need, Glim.block_reason("auto"))
	assert_eq(reasons.get("glim_auto"), need)
	assert_eq(reasons.get("glim_light"), "", "short on cubes only")


func test_juno_waits_for_local_cleanup_when_the_return_survey_points_to_a_flight() -> void:
	var guide := GlimDirector.GuideVoice.new()
	var ob: Objectives = autofree(Objectives.new())
	var survey := {"id": "verdance_return_68", "type": "planet_pct", "text": "Clean Verdance to 16%"}
	var flight := survey.duplicate()
	flight["_survey_stop"] = "Bus Depot"
	flight["text"] = "Next stop, Bus Depot. Pick it at the rocket."
	assert_true(guide.task_cue(flight, {"to": "place"}, ob).is_empty())
	var landed := guide.task_cue(survey, {"to": "hex"}, ob)
	assert_eq(landed.get("topic"), "verdance_return")
	assert_eq(landed.get("text"), tr(Objectives.goal_reason(survey)))


func test_glim_in_locker_targets() -> void:
	GlimDirector.register_cosmetics()
	assert_true(CosmeticTargets.has("glim"))
	assert_false(CosmeticTargets.is_unlocked("glim"), "locked until found")
	Glim.set_found(true)
	assert_false(CosmeticTargets.is_unlocked("glim"), "repairing Juno does not build a Locker")
	YardBuilds.mark_built("locker")
	assert_true(CosmeticTargets.is_unlocked("glim"))
	var ed: Control = CosmeticTargets.make_editor("glim", null)
	assert_not_null(ed)
	if ed:
		ed.free()


func test_locker_edits_glim() -> void:
	GlimDirector.register_cosmetics()
	Glim.set_found(true)
	YardBuilds.mark_built("locker")  # [ui6] the Locker is a yard build now
	var lp := LockerPanel.new()
	add_child_autofree(lp)
	await wait_process_frames(2)
	var ids: Array[String] = []
	for b: Button in lp._who_btns:
		ids.append(str(b.get_meta("who")))
	assert_has(ids, "target:glim", "Juno has a button in the Locker's bot bar")
	lp.set_editing("target:glim")
	await wait_process_frames(2)  # the previous Lumi editor is freed at the end of the frame
	assert_true(lp._editor is GlimPanel.GlimLooksEditor, "and his looks editor opens")


## Third Mac, 25 Dec 2026: beside a Bot Bay the camera came close and Juno filled a corner of the picture.
func test_he_keeps_clear_of_the_play_camera() -> void:
	var up := Vector3(0.0, 1.0, 0.0)
	var at := Vector3(0.4, 1.7, 0.3)
	assert_eq(GlimBot.clear_of(at, Vector3(0.0, 2.0, 5.0), up), at, "far from the camera nothing changes")
	assert_eq(GlimBot.clear_of(at, Vector3.INF, up), at, "nor under another camera")
	var eye := Vector3(0.1, 1.9, 0.9)
	var moved: Vector3 = GlimBot.clear_of(at, eye, up)
	assert_almost_eq(moved.distance_to(eye), GlimBot.LENS_M, 0.001, "close by he moves out of its way")
	assert_almost_eq(moved.y, at.y, 0.001, "at his own height")
	assert_gt((moved - eye).slide(up).normalized().dot((at - eye).slide(up).normalized()), 0.999, "straight away from it")
