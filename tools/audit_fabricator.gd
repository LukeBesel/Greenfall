extends SceneTree
## Check the full Bot Bay at 720p with a populated delivery history, all models
## and a crew over the local hiring limit. Drive the order controls by gamepad.
## godot --headless --path . --resolution 1280x720 --fixed-fps 60 --script res://tools/audit_fabricator.gd -- --no-steam --fresh --save-dir=qa_bay_$$ --quality=0 --locale=en

## Append --quote to check the table price and reserve before building it.
## Append --stations to check the Build tab’s bale routing and upgrade controls instead.
const LANGS := ["en", "de", "fr", "es", "pt_BR", "zh_CN", "ja"]
const SCALES := [1.0, 1.25, 1.5]
const TOL := 1.5
class Yard extends Node3D:
	var fleet

var audit
var menu
var bay
var fab
var plan
var economy
var context := "setup"
var errors := 0
var checks := 0
var tested := 0
var reached := 0
var scrolled := 0
var reported := {}


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		var key := context + " " + message
		if reported.has(key):
			return
		reported[key] = true
		errors += 1
		print("[bay-audit] FAIL ", key)


func wait_frames(n: int = 5) -> void:
	for i in n:
		await process_frame


func pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var event := InputEventJoypadButton.new()
		event.button_index = button
		event.pressed = down
		root.push_input(event, true)
		await wait_frames(2)


func box(node: Control) -> Rect2:
	return audit.rect_of(node)

# Exclude the scrollbar, which is drawn over the same scroll viewport.

func content(sc: ScrollContainer) -> Rect2:
	var r := box(sc).intersection(root.get_visible_rect())
	var bar := sc.get_v_scroll_bar()
	if bar.is_visible_in_tree():
		r.end.x = minf(r.end.x, box(bar).position.x)
	return r


func inside(node: Control, region: Rect2, label: String) -> void:
	var r := box(node)
	check(node.is_visible_in_tree() and r.has_area() and region.grow(TOL).encloses(r),
		"%s bounds=%s expected in %s" % [label, r, region])


func layout(phase: String) -> void:
	for issue: Dictionary in audit.layout([bay._root], root.get_visible_rect()):
		check(false, "%s %s %s '%s' %s %s" % [phase, issue.kind, issue.node, issue.text, issue.rect, issue.note])


func controls(panel: Control, pane: Rect2) -> void:
	var buttons: Array = [panel._reserve, panel._pause]
	buttons.append_array(panel._steps)
	var seen: Array[Rect2] = []
	for b: Button in buttons:
		var r := box(b)
		check(b.is_visible_in_tree() and not b.disabled and r.has_area(), "disabled or hidden " + b.text)
		check(r.position.x >= pane.position.x - TOL and r.end.x <= pane.end.x + TOL, "button past scrollbar " + str(r))
		check(r.size.x >= 44.0 - TOL and r.size.y >= 44.0 - TOL, "small button " + str(r))
		for previous: Rect2 in seen:
			check(not previous.intersects(r), "button overlap " + str([previous, r]))
		seen.append(r)
	for i in panel._roster.size():
		var id: String = panel._roster[i]
		var price := box(panel._costs[id])
		var count := box(panel._counts[id])
		var minus := box(panel._steps[i * 2])
		var plus := box(panel._steps[i * 2 + 1])
		check(price.end.x <= minus.position.x + TOL and minus.end.x <= count.position.x + TOL and count.end.x <= plus.position.x + TOL, "price/slot overlap " + id)
		check(panel._counts[id].text == str(fab.weight(id)), "wrong mix count " + id)


func hit(button: Button, label: String) -> void:
	check(root.gui_get_focus_owner() == button, "D-pad missed " + label)
	inside(button, content(menu._detail.get_parent()), label)
	if button.has_focus():
		reached += 1


func deliveries(orders: Array) -> void:
	var sc: ScrollContainer = menu._list.get_parent()
	var report: Control = menu._list.get_child(-1)
	var title := str(TranslationServer.translate("Recent deliveries")).to_upper()
	check(report.is_visible_in_tree() and report.get_child_count() == 4, "missing three deliveries")
	if report.get_child_count() != 4:
		return
	check(report.get_child(0).text == title, "wrong delivery title")
	var previous: Control = menu._rows.get("priority", menu._rows.crew_shuttle)
	check(box(report).position.y >= box(previous).end.y - TOL, "delivery report overlaps last action")
	for i in orders.size():
		var item: Dictionary = orders[i]
		await pad(JOY_BUTTON_DPAD_DOWN)
		await wait_frames(3)
		var row: Control = report.get_child(i + 1)
		check(row.has_focus(), "delivery unreachable by D-pad " + str(i))
		if row.has_focus():
			reached += 1
		var identity := row.get_child(1)
		var model := str(TranslationServer.translate(str(economy.robots[item.type].name)))
		var dest: String = plan.hub_name("verdance", int(item.site))
		check(identity.get_child(0).text == item.name and identity.get_child(1).text == model, "delivery identity " + str(i))
		check(dest != "" and row.destination.text == dest, "delivery destination " + str(i))
		check(box(row).position.y >= box(previous).end.y - TOL, "overlapping delivery " + str(i))
		previous = row
		var expected: String = fab.delivery_line(item)
		check(not expected.is_empty() and row.activity.text == expected, "missing live worker " + str(i))
		inside(row.activity, box(row), "activity " + str(i))
		inside(row, content(sc), "delivery " + str(i))
		for child: Control in row.get_children():
			inside(child, box(row), "delivery item " + str(i))
	if sc.scroll_vertical > 0:
		layout("deliveries-scrolled")
	await pad(JOY_BUTTON_DPAD_UP)
	check(report.get_child(2).has_focus(), "cannot return to middle delivery")
	await pad(JOY_BUTTON_B)
	await wait_frames(4)
	check(bay.is_open and menu._rows.priority.has_focus(), "B missed last action")
	inside(menu._rows.priority, content(sc), "delivery return")


func priority_order(gs: Node, paid: Dictionary, wallet: Dictionary, expected: Array, phase: String) -> void:
	var st: Dictionary = gs.flags.fabricator.verdance
	check(fab.queue() == expected, phase + " queue " + str(fab.queue()))
	check(fab.mix() == paid.mix, phase + " changed the automatic mix")
	check(st.cur == paid.cur and st.t == paid.t and st.get("paid") == paid.paid, phase + " changed paid assembly")
	for currency: String in ["cubes", "parts"]:
		check(gs.get_currency(currency).compare(wallet[currency]) == 0, phase + " changed " + currency)


func paid_receipt(panel: Control, pane: Rect2) -> void:
	var slip = panel._receipt
	inside(slip, pane, "paid order")
	inside(slip.price, box(slip), "payment amounts")
	inside(slip.route, box(slip), "projected destination")
	check(slip.paid.text == TranslationServer.translate("Paid"), "missing payment caption")
	check(slip.price.get_child(1).text == "150" and slip.price.get_child(4).text == "30", "wrong saved price")
	check(box(slip.price).end.x <= box(slip.route).position.x + TOL, "payment and yard overlap")
	var yard: String = plan.hub_name("verdance", fab.projected_site("scoopie"))
	check(not yard.is_empty() and slip.route.text.contains(yard), "missing assembly yard")


func priority_controls(gs: Node, paid: Dictionary, wallet: Dictionary) -> void:
	await pad(JOY_BUTTON_DPAD_DOWN)
	await wait_frames(5)
	var row: Button = menu._rows.get("priority")
	check(row != null and row.has_focus(), "priority unreachable from shuttle")
	if not row or not row.has_focus():
		return
	var shuttle: Button = menu._rows.crew_shuttle
	check(row.get_index() == shuttle.get_index() + 1 and box(row).position.y >= box(shuttle).end.y - TOL, "priority row order")
	inside(row, content(menu._list.get_parent()), "priority row")
	var panel = menu._d_custom
	if not panel or not panel.has_method("focus_controls") or "_buttons" not in panel:
		check(false, "missing priority controls")
		return
	var buttons: Dictionary = panel._buttons
	var ids := buttons.keys()
	check(ids.size() == 4, "missing priority models " + str(ids))
	if ids.size() != 4:
		return
	var sc: ScrollContainer = menu._detail.get_parent()
	var before := sc.scroll_vertical
	check(panel._clock.text == "1:10", "Build next disagrees with the Fabricator countdown")
	inside(panel._clock, content(sc), "paid Build next countdown")
	check(box(panel._status).end.x <= box(panel._clock).position.x + TOL, "paid model overlaps countdown")
	paid_receipt(panel, content(sc))
	layout("priority")
	await pad(JOY_BUTTON_A)
	priority_order(gs, paid, wallet, [], "enter priority")
	# Every model has work here. Visit the bottom by D-pad alone,
	# then order the first available model different from the paid one.
	var choice := -1
	for i in ids.size():
		if i > 0:
			await pad(JOY_BUTTON_DPAD_DOWN)
		var button: Button = buttons[ids[i]]
		hit(button, "priority " + str(ids[i]))
		inside(button.get_parent(), content(sc), "priority model and cost " + str(ids[i]))
		check(button.text == TranslationServer.translate("Queue"), "wrong priority action " + str(ids[i]))
		var projected := str(plan.hub_name("verdance", fab.projected_site(ids[i])))
		check(projected != "" and panel._names[ids[i]].text.ends_with("→  " + projected), "missing route " + str(ids[i]))
		check(button.accessibility_name.contains(projected), "missing spoken route " + str(ids[i]))
		check(not button.disabled and box(button).size.y >= 44.0 - TOL, "unavailable or small priority button " + str(ids[i]))
		if i > 0:
			check(box(button).position.y >= box(buttons[ids[i - 1]]).end.y - TOL, "overlapping priority buttons")
		if choice < 0 and not button.disabled and ids[i] != paid.cur:
			choice = i
	if sc.scroll_vertical > before:
		layout("priority scrolled")
	check(choice >= 0, "no unpaid priority available")
	if choice < 0:
		return
	for i in range(ids.size() - 1, choice, -1):
		await pad(JOY_BUTTON_DPAD_UP)
	var id: String = ids[choice]
	var selected: Button = buttons[id]
	inside(selected, content(sc), "priority selection")
	check(selected.has_focus(), "D-pad missed priority selection " + id)
	if not selected.has_focus():
		return
	await pad(JOY_BUTTON_A)
	await wait_frames(5)
	priority_order(gs, paid, wallet, [id], "request " + id)
	check(fab.upcoming(1) == [id], "unpaid request did not take priority")
	layout("priority requested")
	check(is_instance_valid(selected) and selected.has_focus() and not selected.disabled, "lost the remove button")
	if not is_instance_valid(selected) or not selected.has_focus():
		return
	check(selected.text == TranslationServer.translate("Cancel") and panel._help.text.contains(TranslationServer.translate("Unpaid. Cancel before assembly starts.")), "missing unpaid cancellation cue")
	var gap: String = fab.order_shortfall(id)
	check(not gap.is_empty() and panel._help.text.contains(gap), "missing queued shortfall during paid assembly")
	check(panel._assembly.visible and panel._status.text == fab.status_line(), "the request displaced the paid build")
	check(panel._clock.visible and panel._clock.text == "1:10", "the unpaid request changed the assembly time")
	for other: String in buttons:
		if other != id:
			check(buttons[other].disabled, "second simultaneous priority offered " + other)
	inside(selected, content(sc), "remove priority")
	# Fixed FPS advances simulation time independently of the wall-clock guard.
	menu._d_custom._last_press = -10000
	await pad(JOY_BUTTON_A)
	await wait_frames(5)
	priority_order(gs, paid, wallet, [], "remove " + id)
	check(is_instance_valid(selected) and selected.has_focus() and selected.text == TranslationServer.translate("Queue"), "priority did not return to Queue")
	layout("priority removed")
	# The shuttle unlock can rebuild the list while a model has focus.
	menu.refresh(true)
	await wait_frames(3)
	check(selected.has_focus() and selected.get_node_or_null(selected.focus_neighbor_left) == menu._rows.priority, "stale priority return after rebuild")
	await pad(JOY_BUTTON_B)
	check(bay.is_open and menu._rows.priority.has_focus(), "B missed priority row")
	inside(menu._rows.priority, content(menu._list.get_parent()), "priority return")


# Selecting a row directly skips Build speed and Crew shuttle, whose
# shorter details would otherwise hide an inherited scroll offset.
func switch_panels(sc: ScrollContainer) -> void:
	for id: String in ["priority", "fabricator"]:
		menu._rows[id].grab_focus()
		await wait_frames(5)
		check(sc.scroll_vertical == 0, id + " inherited the previous detail scroll")
		inside(menu._counter, content(sc), id + " summary on entry")
		paid_receipt(menu._d_custom, content(sc))
		if id == "priority" and sc.get_v_scroll_bar().is_visible_in_tree():
			var pan := InputEventPanGesture.new()
			pan.position = content(sc).get_center()
			pan.delta = Vector2(0, 2)
			root.push_input(pan, true)
			await wait_frames(3)
			var offset := sc.scroll_vertical
			check(offset > 0, "two-finger scroll did not move Build next")
			menu.refresh()
			await wait_frames(3)
			check(sc.scroll_vertical == offset, "status update moved Build next")


func audit_priority(gs: Node) -> void:
	# The audit yard has no globe. Give all four types work while the paid
	# assembly is frozen, then restore the original demand cache and save.
	var paid: Dictionary = gs.flags.fabricator.verdance
	var wallet: Dictionary = gs.currencies
	var demand: Callable = fab.work_fn
	var cache: Dictionary = fab._work
	gs.currencies = wallet.duplicate()
	for key: String in ["cubes", "parts"]:
		gs.currencies[key] = wallet[key].copy()
	gs.flags.fabricator.verdance = paid.duplicate(true)
	fab._work = {}
	fab.work_fn = func(_type: String) -> bool: return true
	menu.refresh()
	gs.flags.rocket_piece_fuel = true  # The assembly status occupies the header. Queue against the full drive reserve.
	await priority_controls(gs, paid, wallet)
	gs.flags.erase("rocket_piece_fuel")
	fab.work_fn = demand
	fab._work = cache
	gs.flags.fabricator.verdance = paid
	gs.currencies = wallet


func sample(world: Yard, locale: String, scale: float, orders: Array) -> void:
	context = "%s %.2fx" % [locale, scale]
	var initial := errors
	var settings = root.get_node("Settings")
	settings.locale_override = locale
	settings.apply_language()
	settings.ui_scale = scale
	settings.apply_ui_scale()
	await wait_frames(3)
	check(root.size == Vector2i(1280, 720), "window size " + str(root.size))
	check(absf(root.get_visible_rect().size.y * scale - 720.0) < 2, "logical viewport " + str(root.get_visible_rect()))
	check(TranslationServer.get_locale() == locale, "unexpected locale " + TranslationServer.get_locale())
	bay = load("res://ui/upgrades_screen.gd").new()
	bay.solo = "bots"
	bay.fleet = world.fleet
	world.add_child(bay)
	bay.open_screen()
	menu = bay._panel
	menu.select_id("build_scoopie")
	await wait_frames(18)
	var fleet = world.fleet
	var cap: int = fleet.crew_cap()
	var slots := ""
	for pair: Array in [["scoopie", "clean"], ["haulbug", "haul"]]:
		var n: int = fleet.crew_size(pair[1])
		var expected := "%d / %d" % [n, cap] if n <= cap else "%d (%s)" % [n, TranslationServer.translate("Full")]
		var item: Dictionary = menu._find("build_" + str(pair[0]))
		check(item.table[1][1] == expected, "wrong slot display " + str(item.table[1]))
		check(menu._counter.text.contains(expected.replace(" / ", "/").to_upper()), "missing slots " + expected)
		slots += " " + expected
	layout("crew")
	menu.set_category("fabricator")
	await wait_frames(8)
	var panel = menu._d_custom
	var sc: ScrollContainer = menu._detail.get_parent()
	var left := content(menu._list.get_parent())
	var pane := content(sc)
	check(not left.intersects(pane), "list and controls overlap")
	var next: String = fab.upcoming(1)[0]
	var summary := "%s  3  ·  %s  %s" % [TranslationServer.translate("Robots built"), TranslationServer.translate("Next"), TranslationServer.translate(str(economy.robots[next].name))]
	check(menu._counter.text == summary.to_upper(), "wrong factory counter " + str(menu._counter.text))
	inside(menu._counter, pane, "factory counter")
	inside(menu._rows.fabricator, left, "factory row")
	inside(menu._rows.fabricator_upgrade, left, "upgrade row")
	check(panel._steps.size() == 8, "missing four pairs of controls")
	check(panel._status.text == fab.status_line(), "stale active order")
	check(panel._clock.text == "1:10" and panel._clock.visible, "wrong assembly time")
	check(panel._progress.visible and absf(panel._progress.value - 0.42) < 0.001, "wrong assembly fraction")
	check(panel._funds.get_child(0).currency == "cubes" and panel._funds.get_child(3).currency == "parts", "reserve amounts missing")
	check(box(panel._funds).end.x <= box(panel._reserve).position.x + TOL, "funds overlap reserve switch")
	paid_receipt(panel, pane)
	layout("fabricator")
	controls(panel, pane)
	var first := reached
	var before: int = sc.scroll_vertical
	if panel._steps.size() == 8:
		# Only real controller input may move the detail scroll area.
		await pad(JOY_BUTTON_A)
		hit(panel._pause, "pause")
		await pad(JOY_BUTTON_DPAD_UP)
		hit(panel._reserve, "reserve")
		await pad(JOY_BUTTON_DPAD_DOWN)
		for i in 4:
			var id: String = panel._roster[i]
			await pad(JOY_BUTTON_DPAD_DOWN)
			hit(panel._steps[i * 2], id + " minus")
			await pad(JOY_BUTTON_DPAD_RIGHT)
			hit(panel._steps[i * 2 + 1], id + " plus")
			inside(panel._counts[id], content(sc), id + " weight")
			inside(panel._costs[id], content(sc), id + " cost")
			if i < 3:
				await pad(JOY_BUTTON_DPAD_LEFT)
	var moved: int = sc.scroll_vertical - before
	if scale == 1.0:
		check(moved == 0, "the default four-model roster should fit without scrolling")
	if moved > 0:
		scrolled += 1
		layout("bottom")
	check(reached - first == 10, "missing controller stops")
	await pad(JOY_BUTTON_B)
	check(bay.is_open and menu._rows.fabricator.has_focus(), "B missed Fabricator row")
	if moved > 0:
		await switch_panels(sc)
	await pad(JOY_BUTTON_DPAD_DOWN)
	await wait_frames(5)
	check(menu._rows.fabricator_upgrade.has_focus(), "upgrade unreachable")
	check(menu._counter.text == summary.to_upper(), "stale upgrade counter")
	inside(menu._counter, content(sc), "upgrade counter")
	inside(menu._d_btn, root.get_visible_rect(), "upgrade action")
	check(not menu._d_btn.disabled and menu._d_cost.visible, "upgrade price/action")
	check(menu._d_desc.text.contains("1:10 → 0:53"), "paid order time at the next arm speed")
	layout("upgrade")
	var funds = root.get_node("GameState")
	funds.flags.rocket_piece_fuel = true
	menu.refresh()
	await wait_frames(5)
	var notice: String = menu._find("fabricator_upgrade").get("spend_warning", "")
	check(not notice.is_empty() and menu._d_req.text == notice, "upgrade hides protected savings")
	check(not menu._d_btn.disabled and menu._d_cost.visible, "savings warning locked the arm")
	inside(menu._d_req, root.get_visible_rect(), "reserve warning")
	layout("arm and reserve")
	funds.flags.erase("rocket_piece_fuel")
	menu.refresh()
	await pad(JOY_BUTTON_DPAD_DOWN)
	await wait_frames(5)
	check(menu._rows.crew_shuttle.has_focus(), "shuttle unreachable")
	check(menu._d_btn.text == TranslationServer.translate("Use shuttle"), "wrong start action")
	check(not menu._d_btn.disabled and not menu._d_cost.visible, "shuttle setting shows a bill")
	inside(menu._d_btn, root.get_visible_rect(), "shuttle action")
	layout("shuttle")
	var gs = root.get_node("GameState")
	await audit_priority(gs)
	check(reached - first == 14, "missing priority controller stops")
	await deliveries(orders)
	check(reached - first == 17, "missing delivery controller stops")
	# The drive sets the largest savings target. Exercise a waiting order
	# with both the full reserve and its exact shortfall on screen.
	gs.flags.rocket_piece_fuel = true
	var live: Dictionary = gs.flags.fabricator.verdance
	var waiting := live.duplicate(true)
	waiting.cur = ""
	waiting.t = 0.0
	waiting.erase("paid")
	gs.flags.fabricator.verdance = waiting
	menu.select_id("fabricator")
	await wait_frames(8)
	panel = menu._d_custom
	check(panel._status.text == fab.status_line(), "stale waiting order")
	check(menu._find("fabricator").tag == TranslationServer.translate("SAVING"), "wrong reserve badge")
	check(panel._reserve_label.text == TranslationServer.translate("Drive reserve"), "missing drive label")
	check(panel._help.text == TranslationServer.translate("Building resumes automatically when the reserve is safe."), "no restart help")
	check(not panel._receipt.visible, "unpaid order has a receipt")
	check(not panel._clock.visible and not panel._progress.visible, "unpaid order shows progress")
	check(panel._funds.get_child(1).text == load("res://core/currencies.gd").exact_text(1200000), "missing drive reserve")
	check(box(panel._funds).end.x <= box(panel._reserve).position.x + TOL, "drive price overlaps switch")
	# A robot is still priced at its recipe. Covering the drive is
	# required for the amount to light up, even on the one-off order.
	var colors = load("res://ui/bench_kit.gd")
	var driver = panel._costs.haulbug
	check(driver.get_child(1).text == "400" and driver.get_child(4).text == "40", "reserve added to robot price")
	check(driver.get_child(1).get_theme_color("font_color") == colors.SHORT, "mix ignores protected cubes")
	check(driver.get_child(4).get_theme_color("font_color") == colors.OK, "mix hides available Parts")
	layout("drive savings")
	var cubes = gs.currencies.cubes
	gs.currencies.cubes = load("res://core/big_num.gd").from_float(0)
	panel.refresh()
	await wait_frames(5)
	check(panel._help.text == TranslationServer.translate("Keep cleaning. Building starts automatically when you have enough."), "empty wallet lacks automatic start help")
	layout("empty wallet")
	gs.currencies.cubes = cubes
	panel.refresh()
	menu.select_id("priority")
	await wait_frames(8)
	var single = menu._d_custom
	driver = single._prices.haulbug
	check(not single._clock.visible and not single._assembly.visible, "Build next times an unpaid worker")
	check(driver.get_child(1).get_theme_color("font_color") == colors.SHORT, "priority ignores protected cubes")
	check(driver.get_child(4).get_theme_color("font_color") == colors.OK, "priority hides available Parts")
	layout("priority with drive savings")
	menu.select_id("fabricator")
	await wait_frames(8)
	panel = menu._d_custom
	# A crew with no jobs can be fully funded. Drop both the shortfall
	# and Next while the automatic line is waiting for suitable work.
	var demand: Callable = fab.work_fn
	fab.work_fn = func(_type: String) -> bool: return false
	fab.tick(2.1)
	menu.select_id("fabricator")
	await wait_frames(8)
	panel = menu._d_custom
	check(panel._status.text == fab.status_line() and fab.display_status().get("waiting_for_work", false), "stale idle status")
	check(panel._help.text == TranslationServer.translate("No jobs for this mix. Building resumes when a job opens."), "stale savings help")
	check(menu._counter.text == (TranslationServer.translate("Robots built") + "  3").to_upper(), "advertised an idle order")
	check(not panel._receipt.visible, "unpaid order has a receipt")
	check(not panel._clock.visible and not panel._progress.visible, "idle line shows progress")
	layout("waiting for work")
	fab.work_fn = demand
	# The last slot can fill while the menu is open. Verify the actual
	# detail pane retires the previous price and action along with the row.
	var count: Callable = fab.count_fn
	fab.count_fn = fab.cap_now
	var shuttle_hint := TranslationServer.translate("Crew shuttle moves spare robots for free.")
	var no_room := TranslationServer.translate("No room for more robots.")
	panel.refresh()
	await wait_frames(5)
	check(panel._status.text.contains(no_room) and panel._help.text == shuttle_hint, "no shuttle offer at cap")
	layout("full fleet before dispatch")
	menu.select_id("fabricator_upgrade")
	await wait_frames(8)
	var arm: Dictionary = menu._find("fabricator_upgrade")
	check(arm.get("tag", "") == TranslationServer.translate("Full").to_upper(), "stale upgrade badge at limit")
	check(not menu._d_btn.visible and not menu._d_cost.visible, "full line still offers an arm")
	check(menu._d_desc.text.contains(TranslationServer.translate("No room for more robots.")), "missing automatic limit reason")
	layout("full line")
	menu.select_id("crew_shuttle")
	await wait_frames(5)
	menu._do("crew_shuttle")
	await wait_frames(6)
	check(fab.shuttle_on() and menu._d_btn.text == TranslationServer.translate("Stop shuttle"), "shuttle promises hiring at cap")
	check(menu._d_desc.text.contains(no_room) and menu._d_desc.text.contains(fab.status_line()), "missing shuttle clock or limit")
	layout("shuttle at cap")
	for id: String in ["fabricator", "priority"]:
		menu.select_id(id)
		await wait_frames(8)
		panel = menu._d_custom
		check(panel._status.text == fab.status_line() and panel._status.text.contains(TranslationServer.translate("Crew shuttle")), "shuttle clock at cap")
		check(panel._help.text == no_room + " " + shuttle_hint, "full shuttle help in " + id)
		layout("shuttle running in " + id)
	fab.count_fn = count
	fab.set_paused(true)
	menu.select_id("crew_shuttle")
	await wait_frames(8)
	check(menu._d_btn.text == TranslationServer.translate("Stop shuttle") and menu._d_desc.text == TranslationServer.translate("Paused."), "shuttle promises hiring while paused")
	fab.set_paused(false)
	menu.refresh()
	await wait_frames(8)
	check(menu._d_desc.text.contains(TranslationServer.translate("Keep in reserve")), "shuttle ignores reserve")
	check(not menu._d_desc.text.contains(TranslationServer.translate("Building resumes automatically when the reserve is safe.")), "shuttle promises automatic hiring")
	layout("shuttle savings")
	gs.flags.erase("rocket_piece_fuel")
	menu.refresh()
	await wait_frames(8)
	check(menu._d_btn.text == TranslationServer.translate("Resume hiring") and not menu._d_cost.visible, "wrong hiring action")
	check(menu._d_desc.text.contains(TranslationServer.translate("The Fabricator charges for each new robot as soon as work starts.")), "missing automatic payment warning")
	inside(menu._d_btn, root.get_visible_rect(), "resume hiring action")
	layout("resume hiring")
	# A paid robot keeps building even as the player switches to shuttle mode.
	# Show the next explicit order and preserve both jobs while looking.
	var paid := live.duplicate(true)
	paid["shuttle"] = true
	paid["queue"] = ["haulbug"]
	gs.flags.fabricator.verdance = paid
	menu.refresh()
	await wait_frames(8)
	check(menu._d_desc.text.contains(fab.status_line()), "missing paid progress")
	check(menu._d_desc.text.contains(TranslationServer.translate("Haul Bug")), "missing queued Haul Bug")
	check(menu._d_desc.text.contains("400"), "missing queued robot price")
	check(paid.queue == ["haulbug"] and paid.t == live.t, "preview changed paid order")
	inside(menu._d_btn, root.get_visible_rect(), "resume after paid job")
	layout("queued after paid job")
	gs.flags.fabricator.verdance = live
	tested += 1
	print("[bay-audit] ", context, " slots=", slots, " detail=", pane.size, " deliveries=", orders.size(), " reached=", reached - first, "/17 dpad_scroll=", moved, " errors=", errors - initial)
	bay.close_screen()
	await wait_frames(8)
	bay.queue_free()
	await wait_frames(2)


func build_layout(world: Yard, locale: String, scale: float, quote: bool) -> void:
	context = "Build %s %.2fx" % [locale, scale]
	var settings = root.get_node("Settings")
	settings.locale_override = locale
	settings.apply_language()
	settings.ui_scale = scale
	settings.apply_ui_scale()
	await wait_frames(3)
	check(TranslationServer.get_locale() == locale, "unexpected locale")
	check(absf(root.get_visible_rect().size.y * scale - 720.0) < 2, "unexpected viewport")
	if quote:
		bay = load("res://ui/upgrades_screen.gd").new()
		bay.solo = "bots"
		bay.fleet = world.fleet
		world.add_child(bay)
		bay.open_screen()
		menu = bay._panel
		check(menu.select_id("fabricator_preview"), "missing plans in the Bot Bay")
		await wait_frames(12)
		check(menu._d_table.visible and menu._d_table.get_child_count() == 6, "table, worker and reserve")
		check(menu._d_desc.text.contains(TranslationServer.translate("Machines")), "missing workbench direction")
		check(not menu._d_btn.visible and not menu._d_cost.visible, "plans have a purchase button")
		check(not menu._d_req.text.is_empty(), "missing example shortfall")
		layout("Bot Bay plans")
		bay.close_screen()
		await wait_frames(8)
		bay.queue_free()
		await wait_frames(2)
	bay = load("res://ui/upgrades_screen.gd").new()
	bay.fleet = world.fleet
	world.add_child(bay)
	bay.open_screen()
	bay._set_tab("build")
	menu = bay._panel
	if quote:
		check(menu.select_id("bot_fabricator"), "missing builder")
		await wait_frames(12)
		check(menu._d_table.visible and menu._d_table.get_child_count() == 4, "worker and reserve rows")
		var warning := str(menu._find("bot_fabricator").get("spend_warning", ""))
		check(not warning.is_empty() and menu._d_req.text == warning, "missing first order shortfall")
		check(not menu._d_btn.disabled, "reserve blocked the table purchase")
		layout("before purchase")
		var gs = root.get_node("GameState")
		var old: Dictionary = gs.currencies
		gs.currencies = old.duplicate()
		var money = load("res://core/big_num.gd")
		gs.currencies.cubes = money.from_float(1205150)
		gs.currencies.parts = money.from_float(530)
		menu.refresh()
		await wait_frames(12)
		var note := str(menu._find("bot_fabricator").get("ready_note", ""))
		check(not note.is_empty() and menu._d_req.text == note, "first protected order can be funded")
		layout("first order budget")
		gs.currencies = old
		menu.refresh()
		await wait_frames(3)
		check(menu._d_req.text == warning, "funded message outlived the balance")
	else:
		await station_controls()
	bay.close_screen()
	await wait_frames(8)
	bay.queue_free()
	await wait_frames(2)
	tested += 1


func station_controls() -> void:
	check(menu.select_id("stations_ctl"), "missing Bale stations")
	await wait_frames(12)
	var panel = menu._d_custom
	var row: Button = menu._rows.stations_ctl
	row.grab_focus()
	await pad(JOY_BUTTON_A)
	await wait_frames()
	hit(panel._route_btn, "auto-route")
	check(panel._next.text.contains("4 / 4"), "wrong destination number")
	inside(panel._next, content(menu._detail.get_parent()), "next bale")
	await pad(JOY_BUTTON_DPAD_DOWN)
	await wait_frames()
	hit(panel._relocate, "move to frontier")
	for card in panel._cards:
		await pad(JOY_BUTTON_DPAD_DOWN)
		await wait_frames()
		hit(card._btn1, card.upgrade_id)
		await pad(JOY_BUTTON_DPAD_RIGHT)
		await wait_frames()
		hit(card._btnmax, card.upgrade_id + " max")
		await pad(JOY_BUTTON_DPAD_LEFT)
	await pad(JOY_BUTTON_B)
	check(row.has_focus(), "B missed Bale stations")


func run() -> void:
	var hooks = root.get_node("DevHooks")
	if not hooks.has("fresh") or root.get_node("SaveManager").dev_dir == "":
		push_error("Use --fresh and a dedicated --save-dir.")
		quit(1)
		return
	root.get_node("SaveManager").enabled = false
	var gs = root.get_node("GameState")
	gs.flags = {"bench_tier": 4}
	gs.world = {"hub_level": 2}
	gs.orbit = {}
	var money = load("res://core/big_num.gd")
	gs.currencies.cubes = money.from_float(43250)
	gs.currencies.parts = money.from_float(894)
	plan = load("res://planet/sites/hub_plan.gd")
	for site: Dictionary in plan.entries("verdance"):
		plan.state(int(site.site))["woken"] = true
	var research = load("res://systems/research.gd")
	research.grant("salvage_logic")
	research.unlock_story("haul_rig")
	var world := Yard.new()
	root.add_child(world)
	current_scene = world
	var grid = load("res://planet/sphere/sphere_grid.gd").new()
	grid.generate(3)
	grid.radius_m = grid.radius_for(3, 10.0)
	var cells = load("res://planet/sphere/sphere_cells.gd").new(grid.cell_count())
	var surface = load("res://planet/sphere/sphere_surface.gd").new(grid.radius_m)
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew = load("res://robots/sphere/sphere_crew.gd").new()
	crew.visuals = false
	world.add_child(crew)
	crew.set_process(false)
	crew.setup(grid, cells, null, surface)
	crew.hub_cell = 100
	crew.depot_cell = 100
	for kind: String in ["scoopie", "scoopie", "haulbug"]:
		crew.spawn(kind, 0, 100)
	world.fleet = load("res://robots/sphere/sphere_fleet.gd").new()
	world.fleet.world = world
	world.fleet.crew = crew
	world.add_child(world.fleet)
	audit = load("res://tools/ui_audit.gd")
	root.get_node("Settings").text_scale = 1.0
	root.get_node("Settings").no_write = true
	root.size = Vector2i(1280, 720)
	if hooks.has("quote"):
		gs.currencies.cubes = money.from_float(5000)
		gs.currencies.parts = money.from_float(200)
		gs.flags.rocket_piece_fuel = true
		gs.flags.rocket_piece_plates = true
		for locale: String in LANGS:
			for scale: float in SCALES:
				await build_layout(world, locale, scale, true)
		check(tested == LANGS.size() * SCALES.size(), "incomplete preview coverage")
		print("[bay-audit] ", "PASS" if errors == 0 else "FAIL", " preview layouts=", tested, " errors=", errors)
		quit(0 if errors == 0 else 1)
		return
	if hooks.has("stations"):
		for machine in ["conveyor", "recycler", "auto_baler"]:
			research.grant(machine)
		gs.world.stations = {"conveyor": true, "recycler": true, "route_n": 4, "route_count": 3, "baler": {"pos": [18.0, 0.0]}}
		world.add_child(load("res://automation/stations.gd").new())
		for locale: String in LANGS:
			for scale: float in SCALES:
				await build_layout(world, locale, scale, false)
		check(reached == 8 * LANGS.size() * SCALES.size(), "incomplete station traversal")
		print("[bay-audit] ", "PASS" if errors == 0 else "FAIL", " station layouts=", tested, " controls=", reached, " checks=", checks, " errors=", errors)
		quit(0 if errors == 0 else 1)
		return
	var factory = load("res://robots/fabricator/bot_fabricator.gd")
	if not factory.build(world):
		print("[bay-audit] FAIL build ", factory.block_reason(world))
		quit(1)
		return
	fab = factory.of(world)
	fab.set_process(false)
	fab.shuttle_fn = func() -> Dictionary: return {}
	fab.count_fn = world.fleet.robot_total
	var spec = load("res://planet/orbit/globe_spec.gd")
	fab.cap = factory.cap_for_cells(spec.cells_for(int(spec.of("verdance").frequency)))
	research.grant("skimmer_rig")
	research.grant("multibot_blueprint")
	# Only home and Gantry Works receive workers. Delivery IDs still index the full map.
	var sites := [{"cell": 100}]
	for i in 6:
		sites.append({"cell": 201 + i})
	sites.append({"cell": 300})
	var available := [sites.front(), sites.back()]
	crew.hubs = PackedInt32Array([100, 300])
	gs.orbit.bot_bays = {"7": true}
	fab.route_fn = func(kind: String) -> int: return fab.route_now(crew, sites, kind)
	fab.spawn_fn = func(kind: String, tier: int) -> bool:
		return factory.spawn_on_globe(crew, available, kind, tier, Callable(fab, "_record_delivery").bind(sites))
	fab.set_paused(false)
	for i in 3:
		fab.tick(fab.build_seconds())
	fab.tick(fab.build_seconds() * 0.42)
	economy = root.get_node("Economy")
	var orders: Array = factory.state("verdance").get("deliveries", [])
	check(orders.size() == 3 and fab.built_count() == 3, "three paid deliveries")
	# Staged crew modes cover long activity lines in the narrowest pane.
	# The crew does not tick during this layout test.
	for i: int in orders.size():
		crew.units[int(orders[i].slot)].mode = ["work", "to_depot", "to_baler"][i]
	# Cover both over-cap and normal job counts in the same Bay.
	var extra: int = world.fleet.crew_cap() + 1 - world.fleet.crew_size("clean")
	for i in extra:
		crew.spawn("scoopie", 0, 100)
	print("[bay-audit] deliveries=", orders)
	for locale: String in LANGS:
		for scale: float in SCALES:
			await sample(world, locale, scale, orders)
	check(tested == LANGS.size() * SCALES.size(), "incomplete matrix")
	check(reached == tested * 17, "incomplete controller traversal")
	print("[bay-audit] ", "PASS" if errors == 0 else "FAIL", " layouts=", tested, " controls=", reached, " scroll_cases=", scrolled, " checks=", checks, " errors=", errors)
	quit(0 if errors == 0 else 1)
