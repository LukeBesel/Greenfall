extends RefCounted
## [C304] Repeated confirm (A) in succession around the workbench on a pad.
## Part 1, the close window: B closes the bench and A (ui_accept, also interact and hop) follows
## after 1, 3, 6 and 12 frames while the focused row is still fading out. A purchase from that A
## is a spend the player never saw (the bench reads as closed).
## Part 2 (after part 1): mashing A on a row (every 3 frames for 2 s) buys at most once per
## 450 ms guard window and never below the price.


static func run(h: Node) -> void:
	var w: Node = h.get("_w")
	await WalkOpening._checklist()  # earned: 35 cubes, Chest Size affordable
	var scr: UpgradesScreen = h.call("bench")
	await WalkOpening._walk_to(func() -> Vector3: return w.call("bench_pos"), func() -> bool: return bool(w.call("near_bench")), "the bench")
	await h.call("frames", 4)
	var delays: Array = DevHooks.get_s("c2-delays", "1,3,6,12").split(",")
	var leaked: Array[String] = []
	for ds: String in delays:
		var d := int(ds)
		await h.call("action_button", "interact", "open the bench")
		await h.call("secs", 0.8)
		if not scr.is_open:
			h.call("check", false, "C304: the bench opened for delay %d" % d)
			continue
		var row: String = h.call("focus_row")
		var c0: float = h.call("cubes")
		var l0: int = GameState.level_of("compartment_size")
		h.call("raw_button", JOY_BUTTON_B, true)
		await h.call("frames", 2)
		h.call("raw_button", JOY_BUTTON_B, false)
		await h.call("frames", d)
		h.call("trace", "B released, %d frames later (focus row %s)" % [d, row])
		h.call("raw_button", JOY_BUTTON_A, true)
		await h.call("frames", 2)
		h.call("raw_button", JOY_BUTTON_A, false)
		await h.call("frames", 2)
		h.call("trace", "A %d frames after B" % d)
		await h.call("secs", 0.8)
		var spent: float = c0 - float(h.call("cubes"))
		var bought: int = GameState.level_of("compartment_size") - l0
		h.call("note", "delay %d frames: row %s, bench open after %s, spent %.1f, levels +%d" % [d, row, str(scr.is_open), spent, bought])
		if bought > 0 or spent > 0.0:
			leaked.append("%d frames (+%d level, %.1f cubes)" % [d, bought, spent])
		if scr.is_open:  # the A reopened it (interact at the bench): close it again
			await h.call("button", JOY_BUTTON_B, "close again")
			await h.call("secs", 0.6)
	h.call("check", leaked.is_empty(), "C304: an A right after B never buys on the closing bench (%s)" % (", ".join(leaked) if not leaked.is_empty() else "none"))
	# Part 2: mash A on the focused row.
	if scr.is_open:
		await h.call("button", JOY_BUTTON_B, "close")
		await h.call("secs", 0.6)
	await WalkOpening._earn(200.0, false)
	await WalkOpening._walk_to(func() -> Vector3: return w.call("bench_pos"), func() -> bool: return bool(w.call("near_bench")), "the bench")
	await h.call("action_button", "interact", "open the bench")
	await h.call("secs", 0.8)
	var buys: Array = []
	var ledger_ok := true
	var t0 := Time.get_ticks_msec()
	var row2: String = h.call("focus_row")
	h.set("trace_upgrade", row2 if row2 != "" else "compartment_size")
	var lv: int = GameState.level_of(row2)
	while Time.get_ticks_msec() - t0 < 2000:
		var price: float = Economy.upgrade_cost(row2).to_float() if row2 != "" else 0.0
		var c0: float = h.call("cubes")
		h.call("raw_button", JOY_BUTTON_A, true)
		await h.call("frames", 2)
		h.call("raw_button", JOY_BUTTON_A, false)
		await h.call("frames", 1)
		var nl: int = GameState.level_of(row2)
		if nl != lv:
			buys.append(Time.get_ticks_msec() - t0)
			if nl - lv != 1 or not is_equal_approx(c0 - float(h.call("cubes")), price):
				ledger_ok = false
			lv = nl
	h.call("trace", "after 2 s of A mashing")
	var gaps_ok := true
	for i: int in range(1, buys.size()):
		if int(buys[i]) - int(buys[i - 1]) < 440:
			gaps_ok = false
	h.call("note", "mashing A on %s: buys at ms %s" % [row2, str(buys)])
	h.call("check", ledger_ok, "C304: each mashed buy is one level at its price")
	h.call("check", gaps_ok, "C304: mashed buys are at least the 450 ms guard apart")
	await h.call("button", JOY_BUTTON_B, "close")
