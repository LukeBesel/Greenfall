extends RefCounted
## The part of the layout audit's pad pass (tools/ui_audit_run.gd, screen "pad") that goes through every
## screen one by one, in play and on the title: each is opened twice, left once with B and once with
## Esc. For each:
##   - something on it has the focus, and the d-pad gets from there to every control;
##   - a page of text that is longer than its box can be scrolled without the mouse;
##   - with a controller in use nothing on it names a key or the mouse;
##   - one press of B, and one press of Esc, goes back exactly one step;
##   - after the last step the game runs, Lumi takes the keys and nothing is left open.
## Prints one `[ui-audit] step` line per screen, and the faults like the rest of the audit.

const CFG: String = "pad en 1280x720@1.00"
## Screens without a control on purpose: a camera, a cursor in the world, or a page to read.
const BARE: Array[String] = ["juno/robots", "juno/goals", "garden", "tbc", "document",
	"keepsakes/nursery"]  # (its buttons are the robots that can retire: none in this run)

static var _r: UIAuditRun


## {name, open, root, is_open, [levels], [enter], [close]}: `levels` presses of B lead back into play (1); `enter`
## goes one step deeper after opening; `inner` says whether that deeper step still shows.
static func run(r: UIAuditRun) -> void:
	_r = r
	var w: Node = r.so.get("w")
	await _unlock(w)
	for e: Dictionary in _game_screens(w):
		if not _wanted(str(e["name"])):
			continue
		for esc: bool in [false, true]:
			await _visit(e, esc)
			await _play_is_back(str(e["name"]), esc, w)


static func run_title(r: UIAuditRun, mm: Node) -> void:
	_r = r
	for e: Dictionary in _title_screens(mm):
		if not _wanted(str(e["name"])):
			continue
		for esc: bool in [false, true]:
			await _visit(e, esc)
			_r._pad_focus_ok("%s %s, back with %s" % [CFG, e["name"], "Esc" if esc else "B"], [mm.get("_ui")], "on the title")


## --ui-audit-pad-only=NAME,...: a short run.
static func _wanted(name_: String) -> bool:
	var only: String = DevHooks.get_s("ui-audit-pad-only", "")
	return only == "" or name_.get_slice("/", 0) in only.split(",") or name_ in only.split(",")


static func _bad(name_: String, what: String, note: String = "") -> void:
	_r._report(CFG + " " + name_, "pad", name_ + ": " + what, note)


static func _visit(e: Dictionary, esc: bool) -> void:
	var name_: String = e["name"]
	var how: String = "Esc" if esc else "B"
	await _r._press(JOY_BUTTON_LEFT_STICK)  # a controller is in use again (Esc was a key)
	await (e["open"] as Callable).call()
	await _r._wait_s(0.7)
	if not bool((e["is_open"] as Callable).call()):
		_bad(name_, "it did not open")
		return
	var stops: int = await _look(e, name_) if not esc else -1
	if e.has("enter") and (not e.has("can_enter") or bool((e["can_enter"] as Callable).call())):
		await (e["enter"] as Callable).call()
		await _r._wait_s(0.5)
		if not bool((e["inner"] as Callable).call()):
			_bad(name_, "its inner step did not open")
		else:
			if not esc:
				await _look(e, name_ + "+")
			await _back(esc)
			if bool((e["inner"] as Callable).call()):
				_bad(name_, how + " does not leave the inner step")
			if not bool((e["is_open"] as Callable).call()):
				_bad(name_, how + " closed two steps at once")
				return
			_r._pad_focus_ok("%s %s" % [CFG, name_], [(e["root"] as Callable).call()], "one step back with " + how)
	await _back(esc)
	if bool((e["is_open"] as Callable).call()):
		_bad(name_, "one press of %s does not close it" % how)
		if e.has("close"):
			(e["close"] as Callable).call()
			await _r._wait_s(0.6)
	if stops >= 0:
		print("[ui-audit] step %s: %d controls" % [name_, stops])


static func _back(esc: bool) -> void:
	if esc:
		await key(_r.get_tree(), KEY_ESCAPE)
	else:
		await _r._press(JOY_BUTTON_B)
	await _r._wait_s(0.7)


## A key as a keyboard sends it.
static func key(tree: SceneTree, code: Key) -> void:
	for down: bool in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		Input.parse_input_event(k)
		await tree.process_frame
		await tree.process_frame


static func _look(e: Dictionary, name_: String) -> int:
	var at: String = "inner_root" if name_.ends_with("+") and e.has("inner_root") else "root"
	var root: Node = (e[at] as Callable).call()
	var all: Array[Control] = UIAudit.focusables([root])
	if all.is_empty() and name_ not in BARE:
		_bad(name_, "nothing on it takes the focus")
	if name_ not in BARE:
		var cfg: String = "%s %s" % [CFG, name_]
		var skip: Array = UIAuditRun._buttons_named(root, "")
		skip.append_array(all.filter(func(c: Control) -> bool: return c is BaseButton and (c as BaseButton).disabled))
		for d: Dictionary in UIAudit.focus([root], _r.get_viewport(), skip):
			if d["kind"] != "noring":  # (the layout pass looks at the ring)
				_r._add(cfg, "%s %s %s" % [d["kind"], name_, d["node"]], UIAudit.line(name_, cfg, d))
	for sc: String in _stuck_scrolls(root):
		_bad(name_, "text the controller cannot scroll to", sc)
	if WalkPad._re == null:
		WalkPad._re = RegEx.create_from_string(WalkPad.KEY_WORDS)
	var named: Array[String] = []
	WalkPad._scan_node(root, named)
	named = named.filter(func(t: String) -> bool: return not t.begins_with("'Wheel'"))  # the Fallen Wheel is a place
	if not named.is_empty() and name_.trim_suffix("+") != "settings/Controls":  # (its key column is what the page is for)
		_bad(name_, "names a key or the mouse on a controller", "; ".join(named.slice(0, 3)))
	return all.size()


## Scroll areas with something out of sight and no control in them that takes the focus there.
static func _stuck_scrolls(root: Node) -> Array[String]:
	var out: Array[String] = []
	for n: Node in root.find_children("*", "ScrollContainer", true, false):
		var sc := n as ScrollContainer
		if not sc.is_visible_in_tree() or sc.has_meta("pad_scroll"):
			continue
		var bar: VScrollBar = sc.get_v_scroll_bar()
		if sc.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED or bar.max_value - bar.page < 8.0:
			continue
		var low: float = 0.0
		for c: Control in UIAudit.focusables([sc]):
			low = maxf(low, c.get_global_rect().end.y - sc.global_position.y + sc.scroll_vertical)
		if low + 120.0 < bar.max_value and low + bar.page * 0.5 < bar.max_value:
			out.append("%s: %d px of %d out of reach" % [UIAudit.short_path(sc), roundi(bar.max_value - low), roundi(bar.max_value)])
	return out


## Nothing held back after the last step: no screen, no pause, no lost keys, no hidden HUD.
static func _play_is_back(name_: String, esc: bool, w: Node) -> void:
	var how: String = "after Esc" if esc else "after B"
	var tree: SceneTree = w.get_tree()
	var so: SliceOrbit = _r.so as SliceOrbit
	for k: int in 20:
		if not so.any_screen_open() and _keys_on(w):
			break
		await _r._wait_s(0.1)
	if tree.paused:
		_bad(name_, "the game stays paused " + how)
	if so.any_screen_open():
		_bad(name_, "a screen is still open " + how)
	elif not _keys_on(w):
		_bad(name_, "Lumi has no keys " + how)
	var hud: CanvasLayer = w.get("hud") as CanvasLayer
	if hud and not hud.visible:
		_bad(name_, "the HUD stays hidden " + how)
	var f: Control = _r.get_viewport().gui_get_focus_owner()
	if f != null and f.is_visible_in_tree():
		_bad(name_, "a control keeps the focus in play " + how, UIAudit.short_path(f))
	tree.paused = false
	so.set_command_view(false)
	so.set_input(true)
	await _r._frames(4)


static func _keys_on(w: Node) -> bool:
	var p: Patch = w.get("patch") as Patch
	return p != null and p.input is PlayerInput and (p.input as PlayerInput).enabled


## For this run only: every tab of the workbench and of Keepsakes, the Fabricator with its queue, a robot.
static func _unlock(w: Node) -> void:
	for k: String in ["bench-all", "fabricator"]:
		DevHooks.args[k] = "1"
	for id: String in ["radio", "nursery"]:
		YardBuilds.mark_built(id)
	GameState.flags["treasures"] = [str((Treasures.list(Treasures.planets()[0])[0] as Dictionary)["id"])]
	BotBay.mark_built(BotBay.HOME)
	var st: Dictionary = BotFabricator.state(BotFabricator.planet_of(w))
	st.merge({"built": true, "mix": (BotFabricator.settings(BotFabricator.planet_of(w)).get("default_mix", {}) as Dictionary).duplicate(),
		"paused": true, "protected": true, "show_controls": true}, true)
	BotFabricator.attach(w)
	var fl: Fleet = w.get("fleet")
	fl.call("_roll_out", Economy.robot_order[0], Vector3.ZERO, fl.call("join_crew", Economy.robot_order[0]))
	await _r._wait_s(0.5)


# --- The screens in play ----------------------------------------------------------------------------

static func _game_screens(w: Node) -> Array[Dictionary]:
	var so: SliceOrbit = _r.so as SliceOrbit
	var out: Array[Dictionary] = []
	var pm: PauseMenu = w.get("pause_menu") as PauseMenu
	var shut_input := func() -> void: so.set_input(false)
	out.append({"name": "pause", "root": func() -> Node: return pm,
		"open": func() -> void:
			pm.open_menu()
			shut_input.call(),
		"is_open": func() -> bool: return pm.is_open, "close": pm.close_menu,
		"enter": func() -> void: pm.call("_open_settings"),
		"inner": func() -> bool: return (pm.get("_settings") as SettingsPanel).is_open})
	for i: int in range(1, SettingsPanel.TABS.size()):
		var tab: int = i
		out.append({"name": "settings/" + SettingsPanel.TABS[i], "root": func() -> Node: return pm.get("_settings"),
			"open": func() -> void:
				pm.open_menu()
				shut_input.call()
				pm.call("_open_settings")
				await _r._frames(4)
				var sp := pm.get("_settings") as SettingsPanel
				sp.call("_set_more", true)
				for k: int in SettingsPanel.TABS.size():
					if int(sp.get("_tab")) != tab:
						await _r._press(JOY_BUTTON_RIGHT_SHOULDER)
						await _r._frames(2)
				if int(sp.get("_tab")) != tab:
					_bad("settings/" + SettingsPanel.TABS[tab], "RB does not get to this tab"),
			"is_open": func() -> bool:
				if (pm.get("_settings") as SettingsPanel).is_open:
					return true
				if pm.is_open:  # one step back is the pause menu: judged by "pause"
					pm.close_menu()
				return false,
			"close": pm.close_menu,
			"enter": func() -> void: (pm.get("_settings") as SettingsPanel).call("_reset_pressed"),
			"inner": func() -> bool: return bool((pm.get("_settings") as SettingsPanel).get("_confirm_reset"))})
	var bench := w.get("upgrades") as UpgradesScreen
	for t: Dictionary in UpgradesScreen.TABS:
		var id: String = str(t["id"])
		if UpgradesScreen.tab_visible(id, w):
			out.append({"name": "workbench/" + id, "root": func() -> Node: return bench,
				"open": func() -> void:
					bench.open_screen()
					shut_input.call()
					bench.call("_set_tab", id),
				"is_open": func() -> bool: return bench.is_open, "close": bench.close_screen})
	var bay: BotBay = BotBay.of(w)
	if bay:
		BotBay.mark_built(BotBay.HOME)
		out.append({"name": "botbay", "root": func() -> Node: return bay.screen, "open": bay.open, "is_open": bay.is_open,
			"close": func() -> void: bay.screen.close_screen()})
		for row: String in _custom_rows(bay):
			out.append({"name": "botbay/" + row, "root": func() -> Node: return bay.screen,
				"open": func() -> void:
					bay.open()
					await _r._frames(4)
					(bay.screen.get("_panel") as ListDetail).select_id(row)
					await _r._frames(4)
					var rows: Dictionary = (bay.screen.get("_panel") as ListDetail).get("_rows")
					if rows.has(row):
						(rows[row] as Button).grab_focus(),
				"is_open": bay.is_open, "close": func() -> void: bay.screen.close_screen(),
				"can_enter": func() -> bool:
					var own := (bay.screen.get("_panel") as ListDetail).get("_d_custom") as Control
					return own != null and own.has_method("focus_controls") and UIAudit.focusables([own]).any(func(c: Control) -> bool:
						return not (c is BaseButton and (c as BaseButton).disabled)),
				"enter": func() -> void: (bay.screen.get("_panel") as ListDetail).call("_do", row),
				"inner": func() -> bool:
					var ld := bay.screen.get("_panel") as ListDetail
					var at: Control = _r.get_viewport().gui_get_focus_owner()
					var pane: Control = ld.get("_d_custom") as Control
					return at != null and pane != null and pane.is_ancestor_of(at)})
	YardBuilds.mark_built("locker")
	var locker: Array[CanvasLayer] = [null]
	out.append({"name": "locker", "root": func() -> Node: return locker[0],
		"open": func() -> void: locker[0] = LockerPanel.open_overlay(w),
		"is_open": func() -> bool: return is_instance_valid(locker[0]) and not locker[0].has_meta("closing"),
		"close": func() -> void: (locker[0].get_meta("shut") as Callable).call()})
	var gv: GlobeView = so.layers.survey
	out.append({"name": "map", "root": func() -> Node: return gv, "open": func() -> void: so.layers.open_survey(),
		"is_open": func() -> bool: return gv.is_open, "close": gv.close_view})
	var jh := JunoHub.of(w)
	for p: String in ["robots", "goals", "music", "codex", "upgrades", "map"]:
		if p in jh.pages():
			out.append({"name": "juno/" + p, "root": func() -> Node: return _juno_page(w, p), "open": func() -> void: jh.open(p),
				"is_open": func() -> bool: return jh.is_open, "close": jh.close})
	var ep := w.get_node_or_null("ExtrasPanel") as ExtrasPanel
	if ep:
		for t: String in ExtrasPanel.open_tabs():
			out.append({"name": "keepsakes/" + t, "root": func() -> Node: return ep, "open": func() -> void: ep.open_panel(t),
				"is_open": func() -> bool: return ep.is_open, "close": ep.close_panel})
	var scope := Telescope.of(w)
	if scope:
		if RemoteProgress.sample.is_empty():
			RemoteProgress.make_sample()  # a world to look at, for this run only
		out.append({"name": "telescope", "root": func() -> Node: return scope.view,
			"open": func() -> void:
				scope.open_view()
				await _r._wait_s(0.8),  # the dome parts first
			"is_open": func() -> bool: return scope.view.is_open, "close": scope.view.close_view,
			"enter": func() -> void:
				for i: int in scope.view.entries.size():
					if bool(scope.view.entries[i]["visited"]):
						scope.view.call("_zoom_to", i, true)
						break,
			"inner": func() -> bool: return scope.view.mode == "remote"})
	var cd := w.find_child("ScratchedCdUI", true, false) as ScratchedCdUI
	if cd == null:
		cd = _r.get_tree().root.find_child("ScratchedCdUI", true, false) as ScratchedCdUI
	if cd and not Tunes.listed().is_empty():
		out.append({"name": "scratched_cd", "root": func() -> Node: return cd,
			"open": func() -> void: cd.ask(Tunes.listed()[-1] if not Tunes.held().has(Tunes.listed()[-1]) else Tunes.listed()[-2]),
			"is_open": func() -> bool: return (cd.get("_ask") as Control).visible, "close": func() -> void: cd.call("_answer", "leave")})
	var box: Array[ChoiceBox] = [null]
	out.append({"name": "choice", "root": func() -> Node: return box[0],
		"open": func() -> void: box[0] = ChoiceBox.ask("Title", "A question", ["The safe one", "The other"] as Array[String], true),
		"is_open": func() -> bool: return is_instance_valid(box[0]) and not box[0].is_queued_for_deletion(),
		"close": func() -> void: box[0].answer(0)})
	var late := LateDirector.of(w)
	if late and late.bridge:
		out.append({"name": "ark", "root": func() -> Node: return late.bridge, "open": late.bridge.open_bridge,
			"is_open": func() -> bool: return late.bridge.is_open, "close": late.bridge.close_bridge})
	for e: Dictionary in _r._extra_screens():
		if e["name"] in ["codex", "juno"]:
			continue
		out.append({"name": e["name"], "root": e["root"], "is_open": e["is_open"], "close": e["close"],
			"open": func() -> void:
				if e["name"] in ["rockets", "system"]:
					shut_input.call()  # as the pad and the pause menu do
				(e["open"] as Callable).call()})
	return out


## The Bot Bay's rows with controls of their own in the detail pane (the Fabricator, its queue, the crew).
static func _custom_rows(bay: BotBay) -> PackedStringArray:
	var out := PackedStringArray()
	for it: Dictionary in BenchBots.rows(bay.world.get("fleet"), Callable()):
		if it.has("custom"):
			out.append(str(it["id"]))
	return out


static func _juno_page(w: Node, p: String) -> Node:
	match p:
		"music": return w.get_node_or_null("TunesPicker")
		"codex": return w.get("codex")
		"upgrades": return GlimDirector.of(w).panel
		"map": return (_r.so as SliceOrbit).layers.survey
	return JunoHub.of(w)


# --- The title's screens ----------------------------------------------------------------------------

static func _title_screens(mm: Node) -> Array[Dictionary]:
	var pk: ProfilePicker = mm.get("_picker")
	var out: Array[Dictionary] = []
	var page := {"root": func() -> Node: return pk, "open": func() -> void: mm.call("_open_profiles"),
		"is_open": func() -> bool: return pk.visible, "close": pk.close_picker,
		"inner": func() -> bool: return pk.get("_dialog") != null, "inner_root": func() -> Node: return pk.get("_dialog")}
	for q: Array in [["profiles/delete", "_delete"], ["profiles/rename", "_rename"], ["profiles/name", "_ask_name"]]:
		var e: Dictionary = page.duplicate()
		e["name"] = q[0]
		e["enter"] = func() -> void: pk.call(q[1], 1)
		out.append(e)
	var box: Array[ChoiceBox] = [null]
	out.append({"name": "choice", "root": func() -> Node: return box[0],
		"open": func() -> void: box[0] = ChoiceBox.ask("Title", "A question", ["The safe one", "The other"] as Array[String], true),
		"is_open": func() -> bool: return is_instance_valid(box[0]) and not box[0].is_queued_for_deletion(),
		"close": func() -> void: box[0].answer(0)})
	var late := LateDirector.of(w)
	if late and late.bridge:
		out.append({"name": "ark", "root": func() -> Node: return late.bridge, "open": late.bridge.open_bridge,
			"is_open": func() -> bool: return late.bridge.is_open, "close": late.bridge.close_bridge})
	for e: Dictionary in _r._extra_screens():
		if e["name"] in ["codex", "juno"]:
			continue
		out.append({"name": e["name"], "root": e["root"], "is_open": e["is_open"], "close": e["close"],
			"open": func() -> void:
				if e["name"] in ["rockets", "system"]:
					shut_input.call()  # as the pad and the pause menu do
				(e["open"] as Callable).call()})
	return out


## The Bot Bay's rows with controls of their own in the detail pane (the Fabricator, its queue, the crew).
static func _custom_rows(bay: BotBay) -> PackedStringArray:
	var out := PackedStringArray()
	for it: Dictionary in BenchBots.rows(bay.world.get("fleet"), Callable()):
		if it.has("custom"):
			out.append(str(it["id"]))
	return out


static func _juno_page(w: Node, p: String) -> Node:
	match p:
		"music": return w.get_node_or_null("TunesPicker")
		"codex": return w.get("codex")
		"upgrades": return GlimDirector.of(w).panel
		"map": return (_r.so as SliceOrbit).layers.survey
	return JunoHub.of(w)


# --- The title's screens ----------------------------------------------------------------------------

static func _title_screens(mm: Node) -> Array[Dictionary]:
	var pk: ProfilePicker = mm.get("_picker")
	var out: Array[Dictionary] = []
	var page := {"root": func() -> Node: return pk, "open": func() -> void: mm.call("_open_profiles"),
		"is_open": func() -> bool: return pk.visible, "close": pk.close_picker,
		"inner": func() -> bool: return pk.get("_dialog") != null, "inner_root": func() -> Node: return pk.get("_dialog")}
	for q: Array in [["profiles/delete", "_delete"], ["profiles/rename", "_rename"], ["profiles/name", "_ask_name"]]:
		var e: Dictionary = page.duplicate()
		e["name"] = q[0]
		e["enter"] = func() -> void: pk.call(q[1], 1)
		out.append(e)
	var credits: Control = mm.get("_credits")
	out.append({"name": "credits", "root": func() -> Node: return credits, "open": func() -> void: mm.call("_open_credits"),
		"is_open": func() -> bool: return credits.visible})
	var box: Array[ChoiceBox] = [null]
	out.append({"name": "choice", "root": func() -> Node: return box[0],
		"open": func() -> void: box[0] = ChoiceBox.ask("Title", "A question", ["The safe one", "The other"] as Array[String], false),
		"is_open": func() -> bool: return is_instance_valid(box[0]) and not box[0].is_queued_for_deletion(),
		"close": func() -> void: box[0].answer(0)})
	return out
