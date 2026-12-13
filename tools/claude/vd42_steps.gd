extends RefCounted
## VD42 (issue #98): the workbench's bale-station controls at 720p and interface scale 1.5 (the
## largest; Settings.apply_ui_scale clamps to 0.8..1.5), in the locale given by --locale (ja, de),
## played with joypad events only (InputEventJoypadButton, device 0): A opens the bench at Lumi's
## spot, RB / LB change tabs, the D-pad moves, A presses, LS is buy_max.
## FORCED: the three stations stand (--stations --route=2, the game's dev switch), the bench is
## repaired (Camp.set_bench_ok), the onboarding is marked done, the wallet gets cubes and parts so
## every price is payable, Lumi is put next to the bench.
## Visited:
##   build   the Build tab's "Bale stations" row (bench_lists "stations_ctl"): A on it, then the D-pad
##           through every focusable button of its panel, right from each Buy to reach Max; Max pressed.
##   upg     the Upgrades tab rows of the station upgrades (belt_speed, baler_speed, recycler_yield):
##           the D-pad to each row, LS (buy_max) and A pressed on it.
## At every focus: the control's text, whether it lies inside the screen and inside every clipping
## ancestor (ScrollContainer etc.), and for its card / row every visible Label and Button whose text
## is wider than its box (a clipped price, name or button) is listed.
## --vd42-shots=DIR (rendered): a frame at each step. Lines: [vd42] ...

const TAG: String = "[vd42]"
const STATION_UPS: Array[String] = ["belt_speed", "baler_speed", "recycler_yield"]

var tree: SceneTree
var so: SliceOrbit
var w: Node
var p: Patch
var args: Dictionary = {}
var faults: Array[String] = []
var notes: Array[String] = []
var scr: UpgradesScreen
var vp: Viewport
var n_shot: int = 0
var non_pad_events: int = 0


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	for k: int in 900:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 600:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active() and w.get("upgrades") != null:
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	p = w.get("patch") as Patch
	scr = w.get("upgrades") as UpgradesScreen
	vp = tree.root.get_viewport()
	if DisplayServer.window_get_size() == Vector2i.ZERO:  # headless: no window; lay the UI out as a 1280x720 one
		tree.root.size = Vector2i(1280, 720)
		await tree.process_frame
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	Camp.set_bench_ok(true)
	GameState.add_all({"cubes": 5.0e7, "parts": 5.0e5})
	var st: Stations = Stations.of(w)
	print("%s locale %s, ui_scale %.2f (text factor %.2f), window %s, root content scale %.2f, visible rect %s; stations: conveyor %s baler %s recycler %s route %d" % [TAG,
		TranslationServer.get_locale(), Settings.ui_scale, Settings.text_factor(), str(DisplayServer.window_get_size()), tree.root.content_scale_factor,
		str(vp.get_visible_rect()), str(st.conveyor != null if st else false), str(st.baler != null if st else false), str(st.recycler != null if st else false), st.route_n if st else -1])
	for id: String in STATION_UPS:
		print("%s upgrade %s: level %d / %d, unlocked %s, affordable %d" % [TAG, id, GameState.level_of(id), Economy.upgrade_max(id), str(Economy.is_unlocked(id)), Economy.max_affordable(id)])
	# Lumi by the bench (FORCED), A on the pad.
	var bp: Vector3 = so.bench_position()
	var tr_: TargetReach = TargetReach.for_world(w, true, p)
	var stand: Vector3 = tr_.open_spot(bp)
	p.place_on_sphere(stand, (bp - stand).normalized())
	await tree.create_timer(1.0).timeout
	print("%s Lumi %.2f m from the bench, near_bench %s, prompt '%s'" % [TAG, stand.distance_to(bp), str(so.near_bench()), str(so.call("interact_prompt", p)) if so.has_method("interact_prompt") else "?"])
	await _pad(JOY_BUTTON_A)
	await tree.create_timer(1.2).timeout
	if not scr.is_open:
		faults.append("pad A at the bench did not open the workbench")
		_finish()
		return
	print("%s bench open: tab %s" % [TAG, scr.get("_tab")])
	await _shot("bench_open")
	if not args.has("vd42-skip-upg"):
		await _visit_upgrades()  # first, while every level is 0 (LS / A buy single levels there)
	await _visit_build()
	_finish()


func _finish() -> void:
	print("%s notes: %d" % [TAG, notes.size()])
	for n: String in notes:
		print("%s NOTE %s" % [TAG, n])
	print("%s %s (%d faults)" % [TAG, "PASS" if faults.is_empty() else "FAIL", faults.size()])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	tree.quit(0 if faults.is_empty() else 1)


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _pad(button: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.device = 0
		e.button_index = button
		e.pressed = down
		e.pressure = 1.0 if down else 0.0
		Input.parse_input_event(e)
		Input.flush_buffered_events()
		for k: int in 3:
			await tree.process_frame
	for k: int in 3:
		await tree.process_frame


func _ld() -> ListDetail:
	return scr.get("_panel") as ListDetail


func _to_tab(id: String) -> bool:
	for k: int in 8:
		if str(scr.get("_tab")) == id:
			return true
		await _pad(JOY_BUTTON_RIGHT_SHOULDER)
		await tree.create_timer(0.3).timeout
	return str(scr.get("_tab")) == id


## Left / right flip the category only while a list row has focus (ListDetail row gui_input): when
## nothing in the list has it (focus none, or a button), a player presses down first. Logged.
func _focus_list(ld: ListDetail, why: String) -> void:
	for k: int in 4:
		var f: Control = _focus()
		if f != null and (ld.get("_rows") as Dictionary).values().has(f):
			return
		print("%s %s: focus %s is not on a list row: D-pad down" % [TAG, why, _desc(f)])
		await _pad(JOY_BUTTON_DPAD_DOWN)
		await tree.create_timer(0.4).timeout


## FORCED fallback: the pad's left / right did not change the list category (seen in rendered runs
## only; headless runs flip it by pad). ListDetail.next_category is called directly, logged, and the
## reachability verdicts stay with the headless runs.
func _forced_cat(ld: ListDetail, ok: Callable, why: String) -> void:
	for k: int in 12:
		if ok.call(ld.get("_rows")):
			print("%s %s: FORCED category change (ListDetail.next_category) reached category %s" % [TAG, why, ld.get("_cat")])
			notes.append("%s: the pad's left / right did not flip the category; FORCED by next_category" % why)
			var rows: Dictionary = ld.get("_rows")
			if not rows.is_empty():
				(rows.values()[0] as Control).grab_focus()
			return
		ld.call("next_category", 1)
		await tree.create_timer(0.3).timeout


func _focus() -> Control:
	return vp.gui_get_focus_owner()


func _desc(c: Control) -> String:
	if c == null:
		return "<none>"
	var t: String = ""
	if c is Button:
		t = (c as Button).text
	return "%s '%s'" % [c.name, t.replace("\n", " / ")]


## Walk the pad until `target` has focus: from where focus is, the D-pad down then up; failing that,
## from the list row `home` (focus put back on it: a probe reset, logged) with A, right, or A + right
## first. Returns "how" ("" when never reached).
## `target` is a Control, or a card's upgrade id (String): then the Buy button of whichever card with
## that id is shown (the panel can be rebuilt while the pad walks).
func _hit(target: Variant) -> bool:
	var f: Control = _focus()
	if f == null:
		return false
	if target is String:
		var c: Control = _card_of(f)
		return c != null and (c as UpgradeCard).upgrade_id == target and c.get("_btn1") == f
	return is_instance_valid(target) and f == target


func _find_card(cid: String) -> UpgradeCard:
	var pnl: Control = _ld().get("_d_custom")
	if pnl == null or not is_instance_valid(pnl):
		return null
	for c2: Node in pnl.find_children("*", "UpgradeCard", true, false):
		if (c2 as UpgradeCard).upgrade_id == cid and (c2 as Control).is_visible_in_tree():
			return c2
	return null


var last_walk: Array[String] = []  # every focus the last _reach passed through


func _reach(target: Variant, home: Control = null, max_n: int = 24) -> String:
	last_walk.clear()
	var prefixes: Array = [[], [JOY_BUTTON_A], [JOY_BUTTON_DPAD_RIGHT], [JOY_BUTTON_A, JOY_BUTTON_DPAD_RIGHT]]
	if args.has("vd42-quick"):  # rendered runs (under 1 fps): frames only, a short walk; verdicts from headless
		prefixes = [[], [JOY_BUTTON_A]]
		max_n = 5
	for prefix: Array in prefixes:
		if not prefix.is_empty() or home != null and _focus() == null:
			if (home == null or not is_instance_valid(home)) and target is String and (_ld().get("_rows") as Dictionary).has("stations_ctl"):
				home = _ld().get("_rows")["stations_ctl"]  # the list was rebuilt: its new row
			if home == null or not is_instance_valid(home) or not home.is_visible_in_tree():
				continue
			home.grab_focus()
			for b: JoyButton in prefix:
				await _pad(b)
				await tree.create_timer(0.2).timeout
		var n: int = prefix.size()
		for dir: JoyButton in [JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_UP]:
			for k: int in max_n:
				if _hit(target):
					return "%s%d D-pad" % ["" if prefix.is_empty() else "from the row: " + ",".join(prefix.map(func(b: int) -> String: return {JOY_BUTTON_A: "A", JOY_BUTTON_DPAD_RIGHT: "right"}[b])) + ", then ", n]
				await _pad(dir)
				n += 1
				var d: String = _desc(_focus())
				if not last_walk.has(d):
					last_walk.append(d)
	return ""


## Where `c` lies against the screen and every clipping ancestor; "" when fully shown.
func _cut(c: Control) -> String:
	var r: Rect2 = c.get_global_rect()
	var screen: Rect2 = vp.get_visible_rect()
	var bits: PackedStringArray = []
	if not screen.encloses(r.grow(-0.5)):
		bits.append("off screen (rect %s, screen %s)" % [_r(r), _r(screen)])
	var a: Node = c.get_parent()
	while a != null and a is Control:
		var ac: Control = a
		if ac.clip_contents and ac.is_visible_in_tree():
			var ar: Rect2 = ac.get_global_rect()
			if not ar.encloses(r.grow(-0.5)):
				var vis: Rect2 = ar.intersection(r)
				bits.append("cut by %s (%s): %.0f%% of it shown" % [ac.name, ac.get_class(), 100.0 * (vis.get_area() / maxf(r.get_area(), 1.0)) if ar.intersects(r) else 0.0])
		a = a.get_parent()
	return "; ".join(bits)


func _r(r: Rect2) -> String:
	return "(%.0f,%.0f %.0fx%.0f)" % [r.position.x, r.position.y, r.size.x, r.size.y]


## Labels and buttons under `root` whose single-line text is wider than their box.
func _overruns(root: Control) -> Array[String]:
	var out: Array[String] = []
	for n: Node in root.find_children("*", "", true, false):
		if not (n is Label or n is Button) or not (n as Control).is_visible_in_tree():
			continue
		var c: Control = n
		var text: String = (c as Label).text if c is Label else (c as Button).text
		if text.strip_edges() == "":
			continue
		var wrap: bool = (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF if c is Label else (c as Button).autowrap_mode != TextServer.AUTOWRAP_OFF
		var font: Font = c.get_theme_font("font")
		var fs: int = c.get_theme_font_size("font_size")
		var avail: float = c.size.x
		if c is Button:
			var sb: StyleBox = c.get_theme_stylebox("normal")
			if sb:
				avail -= sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)
			if (c as Button).icon:
				avail -= (c as Button).icon.get_width() + c.get_theme_constant("h_separation")
		var need: float = 0.0
		if wrap:
			# Wrapped text: the longest single word must still fit.
			for word: String in text.replace("\n", " ").split(" ", false):
				if _cjk(word):  # CJK wraps between characters: the widest character must fit
					for ch: String in word:
						need = maxf(need, font.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
				else:
					need = maxf(need, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		else:
			for line: String in text.split("\n"):
				need = maxf(need, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x)
		if need > avail + 1.0:
			out.append("%s '%s' needs %.0f px, has %.0f%s" % [c.name, text.replace("\n", " / "), need, avail, " (wrapped: longest word)" if wrap else ""])
	return out


func _cjk(t: String) -> bool:
	for ch: String in t:
		if ch.unicode_at(0) >= 0x2E80:
			return true
	return false


func _card_of(c: Node) -> Control:
	var a: Node = c
	while a != null:
		if a is UpgradeCard:
			return a
		a = a.get_parent()
	return null


## The pad's way to the "Bale stations" panel: RB to Build, D-pad right to its category, D-pad to the row,
## A. Returns the row ("" faults when quiet).
func _open_stations(quiet: bool = false) -> Button:
	if not scr.is_open:
		await _pad(JOY_BUTTON_Y)  # open_upgrades
		await tree.create_timer(1.0).timeout
	if not await _to_tab("build"):
		faults.append("build: RB never reached the Build tab (tab %s)" % scr.get("_tab"))
		return null
	await tree.create_timer(0.5).timeout
	var ld: ListDetail = _ld()
	var rows: Dictionary = ld.get("_rows")
	if not rows.has("stations_ctl"):
		# The row sits in the "machines" category: the D-pad's left / right changes category.
		for dir: JoyButton in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT]:
			for k: int in 10:
				await _focus_list(ld, "build")
				await _pad(dir)
				await tree.create_timer(0.2).timeout
				rows = ld.get("_rows")
				if rows.has("stations_ctl"):
					break
			if rows.has("stations_ctl"):
				break
		if not rows.has("stations_ctl"):
			await _forced_cat(ld, func(r: Dictionary) -> bool: return r.has("stations_ctl"), "build")
			rows = ld.get("_rows")
	if not quiet:
		print("%s build: tab %s, category %s, rows %s" % [TAG, scr.get("_tab"), ld.get("_cat"), str(rows.keys())])
	if not rows.has("stations_ctl"):
		faults.append("build: no 'Bale stations' row reachable (category %s)" % ld.get("_cat"))
		return null
	var row: Button = rows["stations_ctl"]
	var how0: String = await _reach(row)
	if not quiet:
		print("%s build: the 'Bale stations' row reached: '%s' (focus %s)%s" % [TAG, how0, _desc(_focus()), (" cut: " + _cut(row)) if _cut(row) != "" else ""])
	if how0 == "":
		faults.append("build: the D-pad never focused the 'Bale stations' row")
		return null
	await _pad(JOY_BUTTON_A)
	await tree.create_timer(0.5).timeout
	return row


func _visit_build() -> void:
	var row: Button = await _open_stations()
	if row == null:
		return
	var ld: ListDetail = _ld()
	await _shot("build_stations_row")
	var panel: Control = ld.get("_d_custom")
	if panel == null or not (panel is StationsPanel):
		faults.append("build: A on the row shows no StationsPanel (detail %s)" % str(panel))
		return
	var buttons: Array[Button] = []
	for b: Node in panel.find_children("*", "Button", true, false):
		if (b as Button).is_visible_in_tree() and (b as Button).focus_mode != Control.FOCUS_NONE:
			buttons.append(b)
	var cards: Array = panel.find_children("*", "UpgradeCard", true, false)
	var shown_cards: int = 0
	for c: Node in cards:
		if (c as Control).is_visible_in_tree():
			shown_cards += 1
	print("%s build: panel %s, focus after A %s, %d visible focusable buttons, %d upgrade cards (%d shown)" % [TAG, panel.get_class(), _desc(_focus()), buttons.size(), cards.size(), shown_cards])
	for b: Button in buttons:
		print("%s build:   button %s disabled %s%s" % [TAG, _desc(b), str(b.disabled), (" cut: " + _cut(b)) if _cut(b) != "" else ""])
	for o: String in _overruns(panel):
		print("%s build:   overrun %s" % [TAG, o])
		notes.append("build panel: " + o)
	if shown_cards == 0:
		notes.append("build: the 'Bale stations' panel shows no upgrade cards: there is no Buy / Max for the station upgrades here")
	# Every card: Buy by the D-pad, then right to Max, then A on Max.
	var ids: Array[String] = []
	for c: Node in cards:
		if (c as Control).is_visible_in_tree():
			var uc: UpgradeCard = c
			ids.append(uc.upgrade_id)
			var cl: Label = uc.get("_cost")
			var need: float = cl.get_theme_font("font").get_string_size(cl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, cl.get_theme_font_size("font_size")).x if cl else 0.0
			print("%s build: card %s as first shown: price '%s' needs %.0f px, box %.0f px; Buy '%s' Max '%s'; card on screen: %s" % [TAG, uc.upgrade_id,
				cl.text if cl else "?", need, cl.size.x if cl else 0.0, (uc.get("_btn1") as Button).text, (uc.get("_btnmax") as Button).text,
				"fully" if _cut(uc) == "" else _cut(uc)])
			for o: String in _overruns(uc):
				print("%s build:   card %s overrun %s" % [TAG, uc.upgrade_id, o])
				if o.begins_with(cl.name if cl else "_cost"):
					faults.append("build: card %s: clipped price: %s" % [uc.upgrade_id, o])
	var first: bool = true
	for cid: String in ids:
		if not first:
			# Every card from a fresh opening of the panel, as a player who comes back would.
			row = await _open_stations(true)
			if row == null:
				break
		first = false
		# The panel may be rebuilt by a purchase: find the card again every time.
		var card: UpgradeCard = null
		var pnl: Control = ld.get("_d_custom")
		if pnl != null and is_instance_valid(pnl):
			for c2: Node in pnl.find_children("*", "UpgradeCard", true, false):
				if (c2 as UpgradeCard).upgrade_id == cid and (c2 as Control).is_visible_in_tree():
					card = c2
		if card == null:
			print("%s build: card %s gone from the panel (detail %s)" % [TAG, cid, str(pnl)])
			faults.append("build: card %s no longer shown after the previous purchase" % cid)
			continue
		var how: String = await _reach(cid, row)
		var rebuilt: bool = not is_instance_valid(card)
		card = _find_card(cid)
		if card == null:
			print("%s build: card %s: never reached; the pad's focus went through %s; the panel is gone at the end (detail %s: D-pad right changes the category)" % [TAG, cid, str(last_walk), str(_ld().get("_d_custom"))])
			faults.append("build: card %s: the pad never reaches its Buy / Max (focus only visits %s)" % [cid, str(last_walk)])
			continue
		var b1: Button = card.get("_btn1")
		var bm: Button = card.get("_btnmax")
		var reach_max: bool = false
		var b1_cut: String = _cut(b1) if how != "" else ""
		if rebuilt:
			print("%s build: card %s: the panel was rebuilt while the pad walked (A on the row redraws it)" % [TAG, cid])
		if how != "":
			await _pad(JOY_BUTTON_DPAD_RIGHT)
			reach_max = _focus() == bm
		var lv0: int = GameState.level_of(cid)
		var cost_lbl: Label = card.get("_cost")
		var cost_name: String = cost_lbl.name if cost_lbl else "_cost"
		var bm_name: String = bm.name
		var over: Array[String] = _overruns(card)
		print("%s build: card %s: Buy reached '%s'%s; right -> Max %s (focus %s); price '%s' box %.0f px%s; Max '%s' disabled %s%s" % [TAG, cid, how,
			(" (Buy on screen: " + b1_cut + ")") if b1_cut != "" else " (Buy fully shown)",
			"yes" if reach_max else "NO", _desc(_focus()), cost_lbl.text if cost_lbl else "?", cost_lbl.size.x if cost_lbl else 0.0,
			(" cut: " + _cut(cost_lbl)) if cost_lbl and _cut(cost_lbl) != "" else "", bm.text, str(bm.disabled), (" cut: " + _cut(bm)) if _cut(bm) != "" else ""])
		for o: String in over:
			print("%s build:   card %s overrun %s" % [TAG, cid, o])
		await _shot("build_card_" + cid)
		if how == "":
			faults.append("build: card %s: the pad never reaches its Buy" % cid)
			continue
		if not reach_max and not bm.disabled:
			faults.append("build: card %s: Max is enabled but the D-pad does not reach it from Buy" % cid)
		if reach_max and _cut(bm) != "":
			faults.append("build: card %s: Max has focus but is not fully on screen: %s" % [cid, _cut(bm)])
		if reach_max:
			await _pad(JOY_BUTTON_A)
			await tree.create_timer(0.4).timeout
			print("%s build: card %s: A on Max: level %d -> %d; focus now %s" % [TAG, cid, lv0, GameState.level_of(cid), _desc(_focus())])
		for o: String in over:
			if "price" in o.to_lower() or "_cost" in o or o.begins_with("Cost") or o.begins_with(cost_name):
				faults.append("build: card %s: clipped price: %s" % [cid, o])
			if o.begins_with(bm_name):
				faults.append("build: card %s: clipped Max: %s" % [cid, o])
	# Back out to the list (B), as a player does.
	await _pad(JOY_BUTTON_B)
	await tree.create_timer(0.3).timeout
	print("%s build: B -> focus %s, bench open %s" % [TAG, _desc(_focus()), str(scr.is_open)])


func _visit_upgrades() -> void:
	if not scr.is_open:
		await _pad(JOY_BUTTON_Y)  # open_upgrades opens it again (pad Y)
		await tree.create_timer(1.0).timeout
	if not await _to_tab("patch"):
		faults.append("upg: RB never reached the Upgrades tab (tab %s)" % scr.get("_tab"))
		return
	await tree.create_timer(0.5).timeout
	var ld: ListDetail = _ld()
	for id: String in STATION_UPS:
		var rows: Dictionary = ld.get("_rows")
		var tries: int = 0
		while not rows.has(id) and tries < 8:
			await _focus_list(ld, "upg")
			await _pad(JOY_BUTTON_DPAD_RIGHT)
			await tree.create_timer(0.2).timeout
			rows = ld.get("_rows")
			tries += 1
		if not rows.has(id):
			await _forced_cat(ld, func(r: Dictionary) -> bool: return r.has(id), "upg")
			rows = ld.get("_rows")
		if not rows.has(id):
			print("%s upg: no row %s in the Upgrades tab (category %s, rows %s)" % [TAG, id, ld.get("_cat"), str(rows.keys())])
			notes.append("upg: no Upgrades-tab row for %s" % id)
			continue
		var row: Button = rows[id]
		var how2: String = await _reach(row)
		var lv0: int = GameState.level_of(id)
		var over: Array[String] = _overruns(row)
		var parts: Array = row.get_meta("parts", [])
		var price: String = ""
		if parts.size() > 3 and parts[3] is Control:
			for l: Node in (parts[3] as Control).find_children("*", "Label", true, false):
				price += (l as Label).text + " "
		print("%s upg: row %s reached '%s' (category %s), price square '%s'%s" % [TAG, id, how2, ld.get("_cat"), price.strip_edges(), (" cut: " + _cut(row)) if _cut(row) != "" else ""])
		for o: String in over:
			print("%s upg:   row %s overrun %s" % [TAG, id, o])
			notes.append("upg row %s: %s" % [id, o])
		var det: Control = ld.get("_detail")
		if det:
			for o2: String in _overruns(det):
				print("%s upg:   detail of %s overrun %s" % [TAG, id, o2])
		await _shot("upg_row_" + id)
		if how2 == "":
			faults.append("upg: the D-pad never reaches the %s row" % id)
			continue
		await _pad(JOY_BUTTON_LEFT_STICK)  # buy_max on a pad
		await tree.create_timer(0.4).timeout
		var lv1: int = GameState.level_of(id)
		await _pad(JOY_BUTTON_A)
		await tree.create_timer(0.4).timeout
		var lv2: int = GameState.level_of(id)
		print("%s upg: row %s: LS (buy_max) level %d -> %d; then A -> %d" % [TAG, id, lv0, lv1, lv2])


func _shot(name: String) -> void:
	if not args.has("vd42-shots"):
		return
	await RenderingServer.frame_post_draw
	var img: Image = vp.get_texture().get_image()
	if img:
		n_shot += 1
		var fn: String = str(args["vd42-shots"]).path_join("%02d_%s.png" % [n_shot, name])
		img.save_png(fn)
		print("%s shot %s" % [TAG, fn])
