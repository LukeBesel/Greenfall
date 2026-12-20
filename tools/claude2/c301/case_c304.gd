extends RefCounted
## [C304] Repeated confirm (A) in succession around the workbench on a pad.
## Part 1, the close window: B closes the bench and A (ui_accept, also interact and hop) follows
## after 1, 3, 6 and 12 frames while the focused row is still fading out. A purchase from that A
## is a spend the player never saw (the bench reads as closed).
## Part 2 (after part 1): mashing A on a row (every 3 frames for 2 s) buys at most once per
## 450 ms guard window and never below the price.
## Part 3 (FORCED STATE, labelled): the Requests board (bench tier 4, set in flags) with two
## finished requests. Mash A on the first Claim for 3 s: each request pays once, and when no
## Claim is left the next A must not land on a purchase, a tab or another screen (the reward
## then a purchase in succession). Then RB/LB back to Upgrades: one A buys one level.
## --c2-only3 skips parts 1 and 2 (still runs the checklist so the bench is repaired).


static func run(h: Node) -> void:
	var w: Node = h.get("_w")
	if DevHooks.has("c2-only3"):
		await WalkOpening._checklist()  # the bench must be repaired first
		await _part3(h)
		return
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
	await h.call("secs", 0.6)
	await _part3(h)


static func _levels() -> Dictionary:
	return (GameState.upgrades as Dictionary).duplicate()


static func _part3(h: Node) -> void:
	var w: Node = h.get("_w")
	var scr: UpgradesScreen = h.call("bench")
	GameState.flags["bench_tier"] = 4  # forced: the Request board tier
	var arr: Array = Contracts.slots()
	var c: Contracts = w.get("contracts") as Contracts
	h.call("check", c != null, "C304 P3: the world has Contracts")
	if c == null:
		return
	if arr.size() < 3:
		arr.clear()
		for t: String in ["clean_hexes", "scoop", "metal_bales"]:
			arr.append(Contracts.make_offer(Contracts.template(t), 1))
	arr[0]["state"] = "done"
	arr[1]["state"] = "done"
	arr[2] = Contracts.wait_slot(9999.0)
	var done0: int = Contracts.done_total()
	await WalkOpening._walk_to(func() -> Vector3: return w.call("bench_pos"), func() -> bool: return bool(w.call("near_bench")), "the bench")
	await h.call("frames", 4)
	await h.call("action_button", "interact", "open the bench")
	await h.call("secs", 0.8)
	h.call("check", scr.is_open, "C304 P3: the bench opens")
	for i: int in 8:
		if str(scr.get("_tab")) == "contracts":
			break
		await h.call("action_button", "ui_tab_next", "next tab")
		await h.call("secs", 0.3)
	h.call("check", str(scr.get("_tab")) == "contracts", "C304 P3: RB reaches the Requests board (%s)" % str(scr.get("_tab")))
	await h.call("secs", 0.4)
	if h.call("focus") == null:
		await h.call("button", JOY_BUTTON_DPAD_DOWN, "focus the board")
	h.call("trace", "board open, focus %s" % h.call("fname", h.call("focus")))
	var lv0: Dictionary = _levels()
	var c0: float = h.call("cubes")
	var p0: float = GameState.get_currency("parts").to_float()
	var seen: Array[String] = []
	var t0 := Time.get_ticks_msec()
	var last_sig := ""
	while Time.get_ticks_msec() - t0 < 3000:
		h.call("raw_button", JOY_BUTTON_A, true)
		await h.call("frames", 2)
		h.call("raw_button", JOY_BUTTON_A, false)
		await h.call("frames", 2)
		var sig := "tab=%s open=%s screens=%s done=%d focus=%s" % [str(scr.get("_tab")), str(scr.is_open), h.call("screens"), Contracts.done_total() - done0, h.call("fname", h.call("focus"))]
		if sig != last_sig:
			seen.append("%dms %s cubes=%.1f parts=%.1f" % [Time.get_ticks_msec() - t0, sig, float(h.call("cubes")), GameState.get_currency("parts").to_float()])
			last_sig = sig
	for l: String in seen:
		h.call("note", "P3 mash: " + l)
	h.call("trace", "after 3 s of A mashing on the board")
	var claims: int = Contracts.done_total() - done0
	h.call("check", claims == 2, "C304 P3: each finished request pays exactly once (%d claims)" % claims)
	var bought: Array[String] = []
	var lv1: Dictionary = _levels()
	for k: String in lv1:
		if int(lv1[k]) != int(lv0.get(k, 0)):
			bought.append("%s %d->%d" % [k, int(lv0.get(k, 0)), int(lv1[k])])
	h.call("check", bought.is_empty(), "C304 P3: the A mash after the last reward bought nothing (%s)" % (", ".join(bought) if not bought.is_empty() else "none"))
	h.call("check", float(h.call("cubes")) >= c0 and GameState.get_currency("parts").to_float() >= p0, "C304 P3: the wallet only grew while claiming (cubes %.1f -> %.1f, parts %.1f -> %.1f)" % [c0, float(h.call("cubes")), p0, GameState.get_currency("parts").to_float()])
	h.call("check", scr.is_open and str(scr.get("_tab")) == "contracts", "C304 P3: the mash left the player on the board (open %s, tab %s)" % [str(scr.is_open), str(scr.get("_tab"))])
	# Then a purchase in succession: LB back to Upgrades, one A buys one level.
	if scr.is_open:
		for i: int in 8:
			if str(scr.get("_tab")) == "patch":
				break
			await h.call("action_button", "ui_tab_prev", "previous tab")
			await h.call("secs", 0.3)
		await h.call("secs", 0.5)
		if h.call("focus") == null:
			await h.call("button", JOY_BUTTON_DPAD_DOWN, "focus the list")
		var row: String = h.call("focus_row")
		var l0: int = GameState.level_of(row)
		var price: float = Economy.upgrade_cost(row).to_float() if row != "" else 0.0
		var cb: float = h.call("cubes")
		await h.call("button", JOY_BUTTON_A, "buy after the rewards")
		await h.call("secs", 0.6)
		h.call("note", "P3 buy: row %s price %.1f cubes %.1f -> %.1f level %d -> %d" % [row, price, cb, float(h.call("cubes")), l0, GameState.level_of(row)])
		if cb >= price and row != "" and GameState.level_of(row) != l0:
			h.call("check", GameState.level_of(row) == l0 + 1 and is_equal_approx(cb - float(h.call("cubes")), price), "C304 P3: one A after the rewards buys one level at its price (%s)" % row)
		await h.call("button", JOY_BUTTON_B, "close")
		await h.call("secs", 0.6)
