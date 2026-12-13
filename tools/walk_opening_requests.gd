extends RefCounted
## --walk-opening --walk-opening-full --walk-opening-requests
## Continue an isolated, funded Stack Works save before departure. The
## normal board rolls the jobs and reads the crews and Lumi's real work.
## Resume that same copy with --walk-opening-requests=press to work
## through a paid queue and follow the highlighted Auto Bale purchase.
## Compare copies of the pre-install save with =manual and =crew.
## --walk-opening-sample sets the length of each run in game seconds.
## Use =hand on a fitted save, then =auto --walk-opening-pad on a
## copy of its result to exercise the free switch across a restart.

const Towns := preload("res://tools/walk_opening_garden.gd")
const TAG := "[earned-requests]"


static func run() -> void:
	await Towns.run(6, _requests, true)


static func _requests(fleet: SphereFleet) -> void:
	var sites := WalkOpening._so.sites
	await WalkOpening._wait(func() -> bool: return sites.purpose.site == Towns._site, 45.0)
	var drive: Dictionary = Homeward.next_drive().get("cost", {})
	var tier := BenchTiers.tier_for_tab("contracts")
	var price := BenchTiers.next_cost()
	var mode := DevHooks.get_s("walk-opening-requests", "")
	if mode in ["hand", "auto"]:
		await _switch_press(mode == "auto")
		return
	if mode in ["press", "manual", "crew"]:
		await _finish_press(drive, mode)
		return
	WalkOpening._check(Homeward.current_planet() == 0 and Homeward.drive() < 5 and not drive.is_empty()
		and sites.planet_fraction() < Homeward.leave_pct(0) and sites.purpose.site == Towns._site
		and fleet.here_hub() == Towns._local_cell and FarYard.is_built(Towns._site, "bench")
		and BenchTiers.tier() + 1 == tier and not price.is_empty() and Homeward.cost_ok(drive),
		"the drive is funded and the local bench at Stack Works still needs its board")
	if not WalkOpening._fails.is_empty():
		return
	# The press chain can precede the board on a manual save. Take the
	# recommended purchases in order without bypassing their real timers.
	await _tools(drive)
	if not WalkOpening._fails.is_empty():
		return
	await _at_bench(["patch", "bench_tier"])
	if not WalkOpening._fails.is_empty():
		return
	var list := WalkOpening._ld()
	WalkOpening._check(WalkOpening._sel(list) == "bench_tier" and list._rows.has("bench_tier"),
		"the workbench opened on the Request Board price")
	if not WalkOpening._fails.is_empty():
		return
	await Towns._pay(price, "Request Board", WalkOpening._click_tag.bind("bench_tier"))
	await WalkOpening._close_bench()
	WalkOpening._check(BenchTiers.tier() == tier and BenchTiers.tab_open("contracts") and Homeward.cost_ok(drive),
		"the paid board is installed without spending the launch fund")
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(func() -> bool: return Contracts.count_state("active") > 0, 5.0)
	WalkOpening._check(Contracts.auto_accept and Contracts.count_state("active") > 0,
		"the first requests start without visiting the tab")
	if not WalkOpening._fails.is_empty():
		return
	# A working crew can finish a job before WREN has even stopped talking.
	# Only the main survey belongs on screen during the announcement.
	var before := _progress()
	await WalkOpening._wait(_board_radio, 35.0)
	_trace_board()
	var card := (WalkOpening._w.get("hud") as HUD).goals.objective
	var compact := not card._why.is_visible_in_tree() and not card._hint_row.is_visible_in_tree() \
		and card._count.text.ends_with("%") and not card._chips.is_visible_in_tree()
	WalkOpening._check(_board_radio() and compact, "the board announcement leaves only the main survey on the card")
	if not WalkOpening._fails.is_empty():
		return
	await _work()
	if not WalkOpening._fails.is_empty():
		return
	var after := _progress()
	print("%s live counts %s -> %s" % [TAG, str(before), str(after)])
	WalkOpening._check(Contracts.count_state("done") > 0 and before.keys().any(
		func(id: String) -> bool: return after.get(id, 0) > before[id]), "real work advanced a request to completion")
	await _at_bench(["contracts", "claim"])
	if not WalkOpening._fails.is_empty():
		return
	await _claim(drive)
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(_on_foot, 45.0)
	_trace_board()
	WalkOpening._check(_on_foot(), "once the radio clears, the next active job shows its live count on foot")


static func _tools(drive: Dictionary) -> void:
	for attempt: int in 12:
		var job := _job()
		var research := job.has("research")
		var key := str(job.get("research", job.get("bench", "")))
		if not research and key not in ["compartment_size", "auto_compactor"]:
			return
		var row := ["research" if research else "patch", key]
		await _at_bench(row)
		if not WalkOpening._fails.is_empty():
			return
		var list := WalkOpening._ld()
		WalkOpening._check(list != null and WalkOpening._sel(list) == key and list._rows.has(key),
			"the selected purchase is " + key)
		if not WalkOpening._fails.is_empty():
			return
		var cost := Research.cost(key) if research else Economy.upgrade_cost(key)
		var old := GameState.level_of(key)
		await Towns._pay({"cubes": cost.to_float()}, key, WalkOpening._click_tag.bind(key))
		await WalkOpening._close_bench()
		var bought := Research.status(key) in ["active", "queued", "researched"] if research else GameState.level_of(key) > old
		WalkOpening._check(bought and Homeward.cost_ok(drive), key + " leaves a funded launch")
		if not WalkOpening._fails.is_empty():
			return
	WalkOpening._check(false, "press purchases never advanced to a board offer")


static func _at_bench(row: Array) -> void:
	await Towns._walk(WalkOpening._w.call("bench_pos"), "the Stack Works bench", 3.0)
	if not WalkOpening._fails.is_empty():
		return
	var target := WalkOpening._ob.step_target(WalkOpening._ob.current())
	WalkOpening._check(target.get("to") == "hex" and target.get("row") == row,
		"the cleanup marker remains active and the card offers %s (got %s)" % [str(row), str(target)])
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._open_bench()
	var screen := WalkOpening._w.get("upgrades") as UpgradesScreen
	WalkOpening._check(screen.is_open and screen._tab == row[0], "E opens the suggested tab " + str(row[0]))


static func _job() -> Dictionary:
	return WalkOpening._ob.current().get("_launch_work", {})


static func _progress() -> Dictionary:
	var board := WalkOpening._w.get("contracts") as Contracts
	var out := {}
	for slot: Dictionary in Contracts.slots():
		if slot.get("state") in ["active", "done"]:
			out[slot.tpl] = int(Contracts.count_of(slot, board.live_value(slot)))
	return out


static func _board_radio() -> bool:
	if not Hotbar.radio_active():
		return false
	var text := Subtitles.current.current_text()
	return text.contains(TranslationServer.translate("Requests")) or text.contains("work orders")


static func _trace_board() -> void:
	var hud := WalkOpening._w.get("hud") as HUD
	var card := hud.goals.objective
	var line := Subtitles.current.current_text() if Hotbar.radio_active() else ""
	print("%s %d active, %d complete | %s | visible %s, radio '%s', title '%s', count '%s', why '%s', hint '%s'" % [
		TAG, Contracts.count_state("active"), Contracts.count_state("done"), str(_job()),
		card._why.is_visible_in_tree(), line, card._title.text, card._count.text,
		card._why.text, card._hint.text])


static func _on_foot() -> bool:
	var job := _job()
	if job.get("cue") != "request" or not WalkOpening._input_on() or Hotbar.radio_active():
		return false
	var hud := WalkOpening._w.get("hud") as HUD
	if not hud or not hud.goals or not hud.goals.objective:
		return false
	var label := hud.goals.objective._why
	return label.is_visible_in_tree() and label.text.contains(str(job["why"]))


static func _work() -> void:
	var jobs: Array = []
	var digs := 0
	for slot: Dictionary in Contracts.slots():
		jobs.append(slot.get("tpl"))
		if slot.get("tpl") == "dig_parts":
			digs = int(slot["n"])
	print("%s board %s" % [TAG, str(jobs)])
	# A board of only specialist jobs can include buried Parts. Use the
	# detector and E there, otherwise follow the regular cleanup marker.
	if digs > 0 and "clean_hexes" not in jobs and "scoop" not in jobs:
		for attempt: int in digs:
			if Contracts.count_state("done") > 0 or not WalkOpening._fails.is_empty():
				return
			if not await WalkOpening._dig_part(100.0):
				break
	if WalkOpening._fails.is_empty():
		await Towns._clean_until(func() -> bool: return Contracts.count_state("done") > 0, "a posted request")


static func _claim(drive: Dictionary) -> void:
	var screen := WalkOpening._w.get("upgrades") as UpgradesScreen
	var panel := screen._panel as ContractsPanel
	var button := panel.first_button() if panel else null
	WalkOpening._check(button != null and button.is_visible_in_tree() and not button.disabled,
		"the completed request has a visible Claim button")
	if not WalkOpening._fails.is_empty():
		return
	var slot := -1
	for row: Dictionary in panel._row_refs:
		if row["btn"] == button:
			slot = int(row["i"])
			break
	if slot < 0 or slot >= Contracts.slots().size():
		WalkOpening._check(false, "the claim belongs to a live board slot")
		return
	var job: Dictionary = Contracts.slots()[slot]
	var currency := str(job["pay"])
	var before := GameState.get_currency(currency).to_float()
	var count := int(GameState.stats.get("contracts_done", 0))
	await WalkOpening._click(button)
	var gained := GameState.get_currency(currency).to_float() - before
	WalkOpening._check(gained > 0.0 and int(GameState.stats.get("contracts_done", 0)) == count + 1
		and Contracts.slots()[slot].get("state") == "wait",
		"one click pays %s for %s and puts the slot on cooldown" % [currency, job.get("tpl")])
	await WalkOpening._close_bench()
	if not WalkOpening._fails.is_empty():
		return
	WalkOpening._check(SaveManager.save_game(), "save the board and claim at Stack Works")
	if not WalkOpening._fails.is_empty():
		return
	var saved := SaveManager.read_save(SaveManager.slot_path())
	var flags: Dictionary = saved.get("flags", {})
	var slots: Array = flags.get("contracts", {}).get("slots", [])
	WalkOpening._check(int(flags.get("bench_tier", 0)) == BenchTiers.tier_for_tab("contracts")
		and int(saved.get("stats", {}).get("contracts_done", 0)) == count + 1
		and slots.size() > slot and slots[slot].get("state") == "wait",
		"the paid board and single claim survived on disk")
	for id: String in drive:
		var money := BigNum.from_serialized(saved.get("currencies", {}).get(id, [0, 0])).to_float()
		WalkOpening._check(money >= float(drive[id]), "the save retains %.0f of %.0f %s for launch" % [money, drive[id], id])


## Open from the usual work site, whatever the board currently suggests.
## Use the tab, category and D-pad to bring the real button on screen.
static func _switch_press(enable: bool) -> void:
	const ID := "auto_compactor"
	WalkOpening._check(GameState.level_of(ID) == 1 and Pace.automatic_press() != enable,
		"the fitted press reopened with the last choice")
	if not WalkOpening._fails.is_empty():
		return
	await Towns._walk(WalkOpening._w.call("bench_pos"), "the press switch", 3.0)
	await WalkOpening._open_bench()
	if not WalkOpening._fails.is_empty():
		return
	var screen := WalkOpening._w.get("upgrades") as UpgradesScreen
	if screen._tab != "patch":
		if WalkOpening._pad:
			for i: int in UpgradesScreen.TABS.size():
				if screen._tab == "patch":
					break
				await WalkOpening._tap_ui("ui_tab_next")
		else:
			await WalkOpening._click(screen._tab_buttons[0])
		await WalkOpening._frames(6)
	var list := WalkOpening._ld()
	WalkOpening._check(list != null and screen._tab == "patch", "open the upgrades tab")
	if not WalkOpening._fails.is_empty():
		return
	if not list._rows.has(ID):
		if WalkOpening._pad:
			for i: int in list._cat_btns.size():
				if list._rows.has(ID):
					break
				await WalkOpening._tap_ui("ui_right")
		else:
			await WalkOpening._click(list._cat_btns["lumi"])
		await WalkOpening._frames(6)
	var button := list._rows.get(ID) as Button
	WalkOpening._check(button != null, "the fitted press is still in the Lumi list")
	if not WalkOpening._fails.is_empty():
		return
	var vp := button.get_viewport()
	for direction: String in ["ui_down", "ui_up"]:
		for i: int in list._rows.size() + 1:
			if vp.gui_get_focus_owner() == button:
				break
			await WalkOpening._tap_ui(direction)
	WalkOpening._check(vp.gui_get_focus_owner() == button and list._d_req.text == "" and
		list._d_btn.text == TranslationServer.translate("Turn Auto Bale on" if enable else "Press by hand"),
		"reach the fitted press and see the action, without a purchase prompt")
	if not WalkOpening._fails.is_empty():
		return
	var bought := int(GameState.stats.get("upgrades_bought", 0))
	if WalkOpening._pad:
		await WalkOpening._tap_ui("ui_accept")
	else:
		await WalkOpening._click(list._d_btn)
	await WalkOpening._frames(6)
	var saved := SaveManager.read_save(CradleMode.profile_path())
	WalkOpening._check(saved.get(Pace.HAND_PRESS) == (not enable) and Pace.automatic_press() == enable
		and list._d_btn.text == TranslationServer.translate("Press by hand" if enable else "Turn Auto Bale on")
		and GameState.level_of(ID) == 1 and int(GameState.stats.get("upgrades_bought", 0)) == bought,
		"the button changed direction and the saved mode changed without a second purchase")
	await WalkOpening._close_bench()


## Start each sample once any installation is paid. Income includes crew sales.
## The normal survey walk leaves bales where the Haul Bugs can find them.
static func _finish_press(drive: Dictionary, mode: String) -> void:
	var sites := WalkOpening._so.sites
	var ready := func() -> bool: return Research.has("auto_baler")
	WalkOpening._check(Homeward.current_planet() == 0 and Homeward.drive() < 5 and Homeward.cost_ok(drive)
		and not drive.is_empty() and sites.purpose.site == Towns._site and BenchTiers.tab_open("contracts")
		and GameState.level_of("auto_compactor") == 0 and Research.status("auto_baler") in ["active", "queued", "researched"],
		"continue a funded drive with a paid press project at Stack Works")
	if not WalkOpening._fails.is_empty():
		return
	if not ready.call():
		await Towns._clean_until(ready, "the Auto-Baler plans")
	if not WalkOpening._fails.is_empty():
		return
	# Jobs may have completed while the four projects were running.
	for i: int in 3:
		if Contracts.count_state("done") == 0:
			break
		await _at_bench(["contracts", "claim"])
		if not WalkOpening._fails.is_empty():
			return
		await _claim(drive)
		if not WalkOpening._fails.is_empty():
			return
	await Towns._walk(WalkOpening._w.call("bench_pos"), "the press kit", 3.0)
	WalkOpening._check(_job().get("bench") == "auto_compactor", "the completion offers Auto Bale even on a busy board")
	if not WalkOpening._fails.is_empty():
		return
	WalkOpening._check(SaveManager.save_game(), "paid plans before fitting")
	SaveManager.finish_write()
	print("%s checkpoint plans | %.1f game s | %s" % [TAG, Towns._now(), str(_job())])
	if mode == "press":
		await _tools(drive)
		WalkOpening._check(WalkOpening._p.stat("auto_compactor") >= 1.0, "fitted Auto Bale")
	if not WalkOpening._fails.is_empty():
		return
	await _measure_sweep(drive, mode)


## Only the control stands still. All modes use the same active game
## clock, so pausing for a menu cannot earn the crew extra work.
static func _measure_sweep(drive: Dictionary, mode: String) -> void:
	var sites := WalkOpening._so.sites
	var duration := clampf(DevHooks.get_f("walk-opening-sample", 60.0), 30.0, 600.0)
	var begin := Towns._now()
	var totals := _sweep_counts()
	var done := func() -> bool: return Towns._now() >= begin + duration
	if mode == "crew":
		await WalkOpening._wait(done, duration + 30.0)
	else:
		await Towns._clean_until(done, "working sweep")
	var diff := _sweep_counts()
	for key: String in totals:
		diff[key] -= int(totals[key])
	var produced: int = diff["cubes_made"]
	WalkOpening._check(done.call() and Homeward.cost_ok(drive), "finished the sample with the drive still funded")
	if mode == "crew":
		WalkOpening._check(produced == 0 and int(diff["junk_scooped"]) == 0 and int(diff["robot_bales"]) > 0,
			"only the crew worked")
	else:
		WalkOpening._check(produced > 0, "Lumi made real bales")
	print("%s %s | %.1f game s | %s | %d eligible" % [TAG, mode, Towns._now() - begin, JSON.stringify(diff),
		sites.sm.planet_counts().x])


static func _sweep_counts() -> Dictionary:
	var sites := WalkOpening._so.sites
	var counts := {
		"blocks": sites.sm.planet_counts().x,
		"local_blocks": sites.purpose.cleaned_here(Towns._site),
		"local_sales": Towns._local_sales,
		"balance": WalkOpening._wallet("cubes"),
		"parts": WalkOpening._wallet("parts"),
	}
	for key: String in ["junk_scooped", "cubes_made", "perfect_cubes", "robot_bales", "robot_dumps", "contracts_done"]:
		counts[key] = int(GameState.stats.get(key, 0))
	return counts
