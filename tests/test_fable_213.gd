extends GutTest
## F213: thresholds near banks, yards and the planet gate flip on exactly the right cell.
## Whole-number truth against the game's comparisons, texts and the real bank counts.
## See docs/fable/F213.md.

const World := preload("res://systems/fable/f121/real_world.gd")
const Audit := preload("res://systems/fable/f213/threshold_audit.gd")

## Every share threshold in data/: bank starter shares, the bridge share, the banks goal, yard
## levels, planet gates, tech grants, full restoration.
const THRESHOLDS: Array[float] = [0.01, 0.02, 0.15, 0.2, 0.25, 0.35, 0.45, 0.75, 1.0]
const N_MAX := 20000


func test_every_threshold_flips_on_the_exact_cell_for_every_total() -> void:
	for th: float in THRESHOLDS:
		for slack: float in [0.0, Homeward.SHARE_EPS]:
			var r := Audit.sweep(th, slack, N_MAX)
			assert_eq([r.early, r.late], [0, 0], "threshold %s slack %s: first early %s late %s" % [str(th), str(slack), str(r.first_early), str(r.first_late)])
			assert_eq(r.card_off, 0, "the card's block count is the exact count at %s" % str(th))


func test_no_text_reads_the_threshold_one_cell_early() -> void:
	for th: float in THRESHOLDS:
		assert_eq(Audit.display_early(th, 5000), 0, "HUD text at %s" % str(th))
	# The planet line (two decimals) and the gate line ("13% now").
	var n := 8870  # Verdance's counted cells on the new ground
	var need := Audit.exact_need(n, 0.15)
	assert_eq(need, 1331)
	assert_eq(HUD.fmt_small_pct(float(need - 1) / n * 100.0), "14.99")
	assert_eq(HUD.fmt_small_pct(float(need) / n * 100.0), "15.00")
	assert_eq(floori((float(need - 1) / n + Homeward.SHARE_EPS) * 100.0), 14)
	assert_eq(floori((float(need) / n + Homeward.SHARE_EPS) * 100.0), 15)


func test_older_saves_get_a_tool_one_cell_early() -> void:
	# Homeward._grant_tools(legacy = true) allows 0.0001 of slack: saves without "whole_cells".
	var r := Audit.sweep(0.25, 0.0001, N_MAX)
	gut.p("[f213] legacy slack 0.0001 at 25%%: early on %d of %d totals, first %s" % [r.early, N_MAX, str(r.first_early)])
	assert_gt(r.early, 0)
	assert_eq(r.late, 0)
	var worst := 0
	for n: int in range(1, N_MAX + 1):
		worst = maxi(worst, Audit.exact_need(n, 0.25) - Audit.game_need(n, 0.25, 0.0001))
	assert_eq(worst, 2, "never more than two cells early up to 20,000 cells")
	assert_eq(Audit.exact_need(8870, 0.25) - Audit.game_need(8870, 0.25, 0.0001), 1, "on a planet of Verdance's size: one cell")


func test_the_real_banks_flip_on_the_exact_block() -> void:
	var old_flags: Dictionary = GameState.flags
	for local: bool in [true, false]:
		GameState.flags = {"wend_local_route": local}
		var w := World.build(self, true)
		var cs: SphereCells = w.globe.cells
		var town: Bellford = w.town
		town._measure()
		var n_west: int = town.totals.west.y
		var n_east: int = town.totals.east.y
		assert_eq([n_west, n_east], [1605, 445])
		var th_west: float = town.west_needed()
		var need_west: int = town._blocks_needed(n_west, th_west)
		var flipped_west := -1
		var raw := 0
		var mismatches := 0
		for c: int in town.west_cells:
			if cs.state[c] == 5 or (cs.flags[c] & SphereCells.F_HUB) != 0 or not cs.is_dirty(c):
				continue
			cs.set_junk(c, 0.0)
			cs.set_state(c, 1)
			raw += 1
			town._measure()
			if town.totals.west.x != raw:
				mismatches += 1
			if flipped_west < 0 and town.shares.west >= town.west_needed():
				flipped_west = raw
			if raw > need_west + 2:
				break
		assert_eq(mismatches, 0, "the reported total is the raw count of clean cell ids")
		assert_eq(flipped_west, need_west, "west bank, local route %s: %d blocks" % [str(local), need_west])
		assert_eq(need_west, 100 if local else Audit.exact_need(n_west, th_west))
		# Both banks for the short rocket: the flag must come on the exact east block.
		GameState.flags[Bellford.FLAG_FIXED] = true
		var goal: float = town.bank_goal()
		var need_east := Audit.exact_need(n_east, goal)
		var need_west_goal := Audit.exact_need(n_west, goal)
		for c: int in town.west_cells:
			if town.totals.west.x >= need_west_goal:
				break
			if cs.is_dirty(c) and cs.state[c] != 5 and (cs.flags[c] & SphereCells.F_HUB) == 0:
				cs.set_junk(c, 0.0)
				cs.set_state(c, 1)
				town._measure()
		var east := 0
		var flag_at := -1
		for c: int in town.east_cells:
			if cs.state[c] == 5 or (cs.flags[c] & SphereCells.F_HUB) != 0 or not cs.is_dirty(c):
				continue
			cs.set_junk(c, 0.0)
			cs.set_state(c, 1)
			east += 1
			town._measure()
			if flag_at < 0 and bool(GameState.flags.get(Bellford.FLAG_BANKS, false)):
				flag_at = east
			if east > need_east + 2:
				break
		assert_eq(flag_at, need_east, "both banks done on east block %d (goal %s)" % [need_east, str(goal)])
		w.free_all()
	GameState.flags = old_flags


func test_the_only_seam_is_two_billionths_of_a_hex() -> void:
	var seam := Audit.clean_seam()
	gut.p("[f213] a hex with up to %.12f of its junk left is clean in the saved numbers (the rule is 0.05)" % seam)
	assert_gt(seam, 0.05)
	assert_lt(seam - 0.05, 3e-9)
	var cs := SphereCells.new(4)
	cs.set_junk(0, 0.05 + 1e-9)
	assert_false(cs.is_dirty(0), "clean in the save")
	assert_false(SphereCells.clean_left(0.05 + 1e-9), "not clean by the ledger's own test")
