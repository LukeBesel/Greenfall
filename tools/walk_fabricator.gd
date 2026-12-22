extends RefCounted
## godot --headless --path . -- --fresh --orbit --no-intro --save-dir=qa_fabricator_$$ --walk-fabricator --time-scale=4 --hub-level=3
## Stage the yard, plans, Gantry milestone and money. Use the live screens'
## button signals for purchases and controls. Only the game runs the line,
## assigns each worker, removes junk, presses bales and pays the three bases.

const TAG := "[walk-fabricator]"
const GANTRY := 7
const GARDEN := 9


static func run_dev(so: SliceOrbit) -> void:
	_run.call_deferred(so)


static func _run(so: SliceOrbit) -> void:
	var tree := so.get_tree()
	if not DevHooks.has("time-scale"):
		Engine.time_scale = 4.0  # nine game minutes of building and up to nine of hauling: at x1 the watchdog ends it first
	var watchdog := tree.create_timer(600.0, true, false, true)
	watchdog.timeout.connect(func() -> void:
		_fail("walk timed out")
		tree.quit(1))
	await Loader.wait_done()
	await tree.process_frame
	var ok := await _walk(so)
	SaveManager.finish_write()
	tree.unload_current_scene()
	for frame: int in 3:
		await tree.process_frame
	print("%s %s" % [TAG, "PASS" if ok else "FAIL"])
	tree.quit(0 if ok else 1)


static func _walk(so: SliceOrbit) -> bool:
	var w: Node = so.w
	if not DevHooks.has("fresh") or SaveManager.dev_dir == "" or DevHooks.has("quit-after"):
		return _fail("use --fresh and a dedicated --save-dir, without --quit-after")
	if not so.crews or not so.crews.crew or BotFabricator.planet_of(w) != "verdance":
		return _fail("expected the live Verdance crew")
	var crew := so.crews.crew
	if not crew.units.is_empty() or BotFabricator.built(w) or BotFabricator.unlocked(w):
		return _fail("expected no workers and no Fabricator access before Gantry")
	YardBuilds.state()["bench"] = true
	BotBay.mark_built(BotBay.HOME)
	BotBay.mark_built(str(GANTRY))
	Research.grant("salvage_logic")
	Research.unlock_story("haul_rig")
	HubPlan.wake("verdance", GANTRY)
	GameState.add_all({"cubes": 300000, "parts": 2000})
	var bay := BotBay.of(w)
	if not bay or not bay.is_visible_in_tree() or not HubPlan.woken(GANTRY) or not BotFabricator.unlocked(w):
		return _fail("Gantry did not unlock the Fabricator with the Bot Bay standing")
	print("%s staged Gantry Works, Bay, plans and funds. No workers." % TAG)
	var bench := w.get("upgrades") as UpgradesScreen
	bench.open_screen()
	for i: int in UpgradesScreen.TABS.size():
		if UpgradesScreen.TABS[i].id == "build" and not _press(bench._tab_buttons[i]):
			return _fail("Build tab unavailable")
	if bench._tab != "build" or not _buy(bench._panel as ListDetail, "bot_fabricator", BotFabricator.cost()):
		return _fail("Workbench purchase failed")
	bench.close_screen()
	await so.get_tree().create_timer(1.0).timeout
	var fab := BotFabricator.of(w)
	if not fab or not fab.paused() or fab.level() != 1 or fab.built_count() != 0:
		return _fail("new line must start paused and empty at level one")
	if not is_instance_valid(fab.model) or not fab.model.is_visible_in_tree():
		return _fail("purchased machine is missing from the yard")
	var sales := {}
	crew.hub_bale_cashed.connect(func(hub: int, value: float) -> void:
		sales[hub] = float(sales.get(hub, 0.0)) + value)
	var original := fab.build_seconds()
	if not await _pair(bay, fab, crew, crew.hub_cell, sales):
		return false
	bay.open()
	var menu := bay.screen._panel as ListDetail
	if not _buy(menu, "fabricator_upgrade", fab.upgrade_cost()):
		return _fail("Bot Bay upgrade unavailable")
	if fab.level() != 2 or fab.build_seconds() >= original or not fab.paused():
		return _fail("expected a faster, still paused level two line")
	print("%s upgrade %.1fs -> %.1fs per worker" % [TAG, original, fab.build_seconds()])
	var gantry := int(so.sites.sm.sites[GANTRY]["cell"])
	if not await _pair(bay, fab, crew, gantry, sales):
		return false
	# Add the third destination after the first two crews have settled.
	BotBay.mark_built(str(GARDEN))
	HubPlan.wake("verdance", GARDEN)
	bay.open()
	var second := fab.build_seconds()
	if not _buy(bay.screen._panel as ListDetail, "fabricator_upgrade", fab.upgrade_cost()):
		return _fail("final Bot Bay upgrade unavailable")
	if fab.level() != fab.max_level() or fab.build_seconds() >= second or not fab.paused():
		return _fail("expected a faster, still paused final line")
	print("%s upgrade %.1fs -> %.1fs per worker" % [TAG, second, fab.build_seconds()])
	return await _pair(bay, fab, crew, int(so.sites.sm.sites[GARDEN]["cell"]), sales)


static func _press(button: Button) -> bool:
	if not button or not button.is_visible_in_tree() or button.disabled:
		return false
	button.pressed.emit()
	return true


static func _buy(menu: ListDetail, id: String, price: Dictionary) -> bool:
	if not menu or not menu.select_id(id) or menu._find(id).get("price") != price or price.is_empty():
		return _fail("missing row or price mismatch for %s, expected %s" % [id, price])
	var before := {}
	for currency: String in price:
		before[currency] = GameState.get_currency(currency).to_float()
	if not _press(menu._d_btn):
		return _fail("disabled or hidden purchase button for %s" % id)
	for currency: String in price:
		var paid := float(before[currency]) - GameState.get_currency(currency).to_float()
		if not is_equal_approx(paid, float(price[currency])):
			return _fail("%s charged %s %s, expected %s" % [id, paid, currency, price[currency]])
	print("%s paid %s for %s" % [TAG, price, id])
	return true


static func _panel(bay: BotBay) -> FabricatorPanel:
	bay.open()
	if not bay.is_open() or bay.screen._tab != "bots":
		return null
	var menu := bay.screen._panel as ListDetail
	if not menu or not menu.select_id("fabricator"):
		return null
	return menu._d_custom as FabricatorPanel


static func _pair(bay: BotBay, fab: BotFabricator, crew: SphereCrew, hub: int, sales: Dictionary) -> bool:
	var panel := _panel(bay)
	if not panel or not panel.is_visible_in_tree() or panel.fab != fab:
		return _fail("missing live Fabricator controls")
	if not panel._reserve or not panel._reserve.button_pressed:
		return _fail("protected funds must stay on through the upgrade")
	# An even mix yields two successive pairs instead of an extra cleaner.
	if fab.level() == 1:
		var slot := BotFabricator.types().find("scoopie") * 2
		if slot < 0 or slot >= panel._steps.size() or not _press(panel._steps[slot]):
			return _fail("Scoopie minus control unavailable")
	if fab.weight("scoopie") != 1 or fab.weight("haulbug") != 1 or not _press(panel._pause) or fab.paused():
		return _fail("failed to start the 1:1 mix")
	bay.screen.close_screen()
	# The first crew can earn while the second is being built. Count the
	# debits individually so sales and clean-block rewards cannot mask them.
	var spent := {"cubes": 0.0, "parts": 0.0}
	var last := {}
	for id: String in spent:
		last[id] = GameState.get_currency(id).to_float()
	var on_change := func(id: String, balance: BigNum) -> void:
		if id in spent:
			spent[id] += maxf(0.0, float(last[id]) - balance.to_float())
			last[id] = balance.to_float()
	EventBus.currency_changed.connect(on_change)
	var tree := bay.get_tree()
	var start := crew.units.size()
	var limit := 2.0 * fab.build_seconds() + 2.0
	var timer := tree.create_timer(limit)
	while fab.built_count() < start + 2 and timer.time_left > 0.0:
		await tree.process_frame
	EventBus.currency_changed.disconnect(on_change)
	var elapsed := limit - timer.time_left
	if fab.built_count() != start + 2 or crew.units.size() != start + 2 or elapsed < limit - 3.0:
		return _fail("expected two additions within %.1fs, got %d in %.1fs (%s)" % [limit, crew.units.size() - start, elapsed, fab.status_line()])
	panel = _panel(bay)
	if not panel or not _press(panel._pause) or not fab.paused():
		return _fail("failed to pause after the pair")
	bay.screen.close_screen()
	var cleaner := crew.units[start]
	var hauler := crew.units[start + 1]
	if cleaner.type != "scoopie" or hauler.type != "haulbug" or cleaner.hub != hub or hauler.hub != hub:
		return _fail("expected pair at %d, got %s at %d and %s at %d" % [hub, cleaner.type, cleaner.hub, hauler.type, hauler.hub])
	var recent: Array = BotFabricator.state(fab.planet_id).get("deliveries", [])
	if recent.size() != mini(start + 2, 3) or recent[0].name != hauler.name or recent[1].name != cleaner.name:
		return _fail("delivery report did not identify both paid workers")
	print("%s latest %s and %s at %s" % [TAG, recent[0].name, recent[1].name, HubPlan.hub_name(fab.planet_id, int(recent[0].site))])
	for id: String in spent:
		var expected := float(BotFabricator.robot_cost("scoopie", fab.planet_id)[id]) + float(BotFabricator.robot_cost("haulbug", fab.planet_id)[id])
		if not is_equal_approx(spent[id], expected):
			return _fail("pair charged %s %s, expected %s" % [spent[id], id, expected])
	print("%s paid %s for the pair" % [TAG, spent])
	# A previous pair may still be working. Attribute pickup and delivery
	# to the new individuals and credit only their assigned base's sales.
	timer = tree.create_timer(180.0)
	while timer.time_left > 0.0:
		if cleaner.log.junk > 0 and cleaner.log.bales > 0 and hauler.log.hauled > 0 and sales.get(hub, 0.0) > 0:
			print("%s level %d, pair built in %.1fs at %d. %s collected %.1f junk and pressed %d bales. %s delivered %d for %.1f cubes." % [
				TAG, fab.level(), elapsed, hub, cleaner.name, cleaner.log.junk, cleaner.log.bales, hauler.name, hauler.log.hauled, sales[hub]])
			return true
		await tree.process_frame
	return _fail("hub %d timed out. Cleaner %s %s, hauler %s %s, sales %s" % [hub, cleaner.mode, cleaner.log, hauler.mode, hauler.log, sales])


static func _fail(reason: String) -> bool:
	print("%s FAIL %s" % [TAG, reason])
	return false
