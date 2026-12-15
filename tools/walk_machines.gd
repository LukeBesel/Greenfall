class_name WalkMachines
extends RefCounted
## [machines2] Every machine screen used the way a player uses it, on a fresh game at base 1, with
## real input events (keys and pad buttons pushed into the window): the workbench, the Bot Bay (and
## the Bot Fabricator's rows in it), the Locker, the CD player (Keepsakes), the radio key (N), Glim
## (hold F), the rocket list, the telescope and a note (a memory shard). Machines not built yet are
## built first (as a player who got that far: dev flags / the build calls the bench rows make).
## For each machine:
##   1. Lumi stands at it: the E prompt names it; E opens it; the HUD under it is hidden; W / S do
##      not move Lumi; E (also "next tab") does not shut it; a control has the keyboard focus;
##   2. on a list (ListDetail): down / up walk the rows and the detail follows; RB / LB switch tabs
##      or categories; Enter on an affordable row buys exactly once (pressed twice fast: one buy,
##      the price paid once, the level +1); with no money a row does nothing, its button is
##      disabled and says why; the pad's A on it does not make Lumi hop;
##   3. Esc closes it (and does not open the pause menu), W moves Lumi again; E opens it again, Tab
##      closes it (and does not open the workbench over it); again, the pad's B closes it;
##   4. 20 quick opens and closes (E, Esc): no CanvasLayer or UI node left over.
## After the workbench and the Bot Bay, the game is saved and loaded through the title (the pause
## key, Quit, Continue: tools/walk_home.gd) and the levels bought must be there.
## Every engine error (SCRIPT ERROR, push_error) while it runs is a failure, named with its line.
## --walk-machines[=S] (after S s, default 8): prints [walk-machines] lines, exit 1 on a failure.
## --walk-machines-only=workbench,locker runs some machines (ids below); --walk-machines-noreload.
## tools/check_exit.sh runs it.

const TAG: String = "[walk-machines]"
const CYCLES: int = 20
## Small cards by design (the HUD may show beside them): the radio (ui/tunes_picker.gd header).
const SMALL: Array[String] = ["radio"]

static var _fails: Array[String] = []
static var _passes: int = 0
static var _live: bool = false
static var _errs: ErrLog = null
static var _bought: Dictionary = {}  # what was bought, to compare after the reload


## Every engine error while the walk runs (script errors, push_error, ERR_FAIL...).
class ErrLog extends Logger:
	var lines: Array[String] = []
	var _m := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String,
			_editor_notify: bool, error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_m.lock()
		lines.append("%s:%d %s %s" % [file.get_file(), line, function, rationale if rationale != "" else code])
		_m.unlock()

	func count() -> int:
		_m.lock()
		var n: int = lines.size()
		_m.unlock()
		return n

	func since(k: int) -> Array[String]:
		_m.lock()
		var out: Array[String] = lines.slice(k)
		_m.unlock()
		return out


static func run_dev(p_so: SliceOrbit) -> void:
	if _live:  # a reload built a new world: the running walk picks it up (WalkHome._reload)
		WalkHome._reborn = p_so
		return
	_live = true
	_errs = ErrLog.new()
	OS.add_logger(_errs)
	WalkHome._bind(p_so)
	var tree: SceneTree = WalkHome.tree
	var t0: int = Time.get_ticks_msec()
	await tree.create_timer(DevHooks.get_f("walk-machines", 8.0)).timeout
	if not await WalkHome._wait_world():
		print("%s FAIL: no objectives / Lumi" % TAG)
		tree.quit(1)
		return
	EventBus.toast.connect(func(t: String, _k: String) -> void: WalkHome._toasts.append(t))
	WalkHome._base_state()  # the bench mended, the Bot Bay, a Scoopie (as after the first robot)
	# _base_state only sets the flag: reveal the card the game's way (it fills the card; the reload
	# compares the card before and after).
	WalkHome.ob.revealed = false
	WalkHome.ob._reveal()
	if Subtitles.current:  # no WREN line over the screens
		Subtitles.current.hush(3600.0)
	await tree.create_timer(1.0).timeout
	print("%s world up %.0f s into the run" % [TAG, (Time.get_ticks_msec() - t0) / 1000.0])
	var only: String = DevHooks.get_s("walk-machines-only", "")
	for id: String in ["workbench", "botbay", "reload", "locker", "keepsakes", "radio", "glim", "rocket", "telescope", "note"]:
		if only != "" and only != "1" and not (id in only.split(",")):
			continue
		var e0: int = _errs.count()
		var tm: int = Time.get_ticks_msec()
		if id == "reload":
			if not await _reload():
				return
		else:
			await _machine(id)
		var errs: Array[String] = _errs.since(e0)
		_check(errs.is_empty(), "%s: no engine error while it was used%s" % [id, "" if errs.is_empty() else " (%d: %s)" % [errs.size(), "; ".join(errs.slice(0, 4))]])
		print("%s %s took %.1f s" % [TAG, id, (Time.get_ticks_msec() - tm) / 1000.0])
	_done(t0)


static func _done(t0: int) -> void:
	_fails.append_array(WalkHome._fails)
	print("%s %d PASS, %d FAIL in %.0f s" % [TAG, _passes, _fails.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	print("%s %s" % [TAG, "PASS" if _fails.is_empty() else "FAIL: " + "; ".join(_fails)])
	WalkHome.tree.quit(0 if _fails.is_empty() else 1)


# --- The machines ------------------------------------------------------------------------------

## What the walk needs of a machine: {word (in its E prompt), open_by ("interact" | "glim_scan" |
## "open_radio"), spot: Callable -> [stand, look] | [] (not here), is_open: Callable -> bool}.
static func _def(id: String) -> Dictionary:
	var w: Node = WalkHome.w
	var so: SliceOrbit = WalkHome.so
	match id:
		"workbench":
			return {"word": "workbench", "open_by": "interact", "is_open": func() -> bool: return WalkHome._up().is_open,
				"spot": func() -> Array:
					var b: Vector3 = so.bench_position()
					var gp: Vector3 = so.globe.terrain.ground(b.normalized())
					var off: Vector3 = so.globe.terrain.ground((b + WalkHome._north(b) * 2.0).normalized()) - gp
					return [gp + off.normalized() * 1.8, b]}
		"botbay":
			return {"word": "Bot Bay", "open_by": "interact", "is_open": func() -> bool: return BotBay.of(WalkHome.w) != null and BotBay.of(WalkHome.w).is_open(),
				"spot": func() -> Array:
					var bay: BotBay = BotBay.of(WalkHome.w)
					return [] if bay == null or not bay.visible else [bay.stand_point(), bay.global_position]}
		"locker":
			return {"word": "locker", "open_by": "interact", "is_open": func() -> bool:
					var lk: Node = WalkHome.w.get_node_or_null("LockerCabinet")
					var ov: Variant = lk.get("_overlay") if lk else null
					return ov != null and is_instance_valid(ov) and not (ov as Node).has_meta("closing"),
				"spot": func() -> Array: return _anchor_spot("LockerReach", "LockerCabinet")}
		"keepsakes":
			# ChatGPT's build: once the radio is open (Tunes.radio_open) E at the CD player opens Juno's
			# receiver (TunesPicker) in place of the Keepsakes shelf (systems/extras/radio.gd _open_player).
			return {"word": "CD player", "open_by": "interact", "is_open": func() -> bool:
					var pk: TunesPicker = WalkHome.w.find_child("TunesPicker", true, false) as TunesPicker
					return (_extras() != null and _extras().is_open) or (pk != null and pk.is_open),
				"spot": func() -> Array: return _anchor_spot("RadioReach", "Radio")}
		"radio":
			return {"word": "", "open_by": "open_radio", "is_open": func() -> bool:
					var pk: TunesPicker = WalkHome.w.find_child("TunesPicker", true, false) as TunesPicker
					return pk != null and pk.is_open,
				"spot": func() -> Array: return [WalkHome.p.global_position, WalkHome.p.global_position + WalkHome._north(WalkHome.p.global_position)]}
		"glim":
			return {"word": "", "open_by": "glim_scan", "is_open": func() -> bool:
					var gp: GlimPanel = WalkHome.w.find_child("GlimPanel", true, false) as GlimPanel
					return gp != null and gp.is_open,
				"spot": func() -> Array: return [WalkHome.p.global_position, WalkHome.p.global_position + WalkHome._north(WalkHome.p.global_position)]}
		"rocket":
			return {"word": "Rocket", "open_by": "interact", "is_open": func() -> bool:
					var pk: RocketPicker = WalkHome.so.sites.picker if WalkHome.so.sites else null
					return pk != null and pk.is_open,
				"spot": func() -> Array:
					var rs: Node3D = WalkHome.so.sites.rocket_spot if WalkHome.so.sites else null
					if rs == null or not rs.is_visible_in_tree():
						return []
					var at: Vector3 = rs.global_position
					var out: Vector3 = at - WalkHome.so.bench_position()
					var up: Vector3 = at.normalized()
					out = (out - up * out.dot(up)).normalized()
					return [at - out * 4.0, at]}
		"telescope":
			return {"word": "Telescope", "open_by": "interact", "is_open": func() -> bool:
					var sc: Telescope = Telescope.of(WalkHome.w)
					return sc != null and sc.view != null and sc.view.is_open,
				"spot": func() -> Array:
					var sc: Telescope = Telescope.of(WalkHome.w)
					var an: Variant = sc.get("_anchor") if sc else null
					if an == null or not is_instance_valid(an):
						return []
					var m: Variant = sc.get("_model")
					return [(an as Node3D).global_position, (m as Node3D).global_position if m is Node3D else sc.global_position]}
		"note":
			return {"word": "shard", "open_by": "interact", "is_open": func() -> bool:
					var dv: Variant = WalkHome.w.get("doc_view")
					return dv != null and bool((dv as Node).get("is_open")),
				"spot": func() -> Array:
					var sh: ShardSystem = WalkHome.w.get("shards") as ShardSystem
					if sh == null:
						return []
					var vis: Dictionary = sh.get("_visible")
					if vis.is_empty():  # one surfaces as its hex is cleaned (ShardSystem._reveal on hex_cleaned)
						var hid: int = _next_shard(sh)
						if hid >= 0:
							sh._reveal(hid, true)
					for hid: Variant in vis:
						var n: Node3D = vis[hid] as Node3D
						if n and is_instance_valid(n) and n.is_visible_in_tree():
							var nn: Vector3 = WalkHome._north(n.global_position)
							return [n.global_position - nn * 0.8, n.global_position]
					return []}
	return {}


## The hidden shard nearest Lumi (-1 when all are read): each read takes one.
static func _next_shard(sh: ShardSystem) -> int:
	var placed: Dictionary = sh.get("_placed")
	var best: int = -1
	var bd: float = INF
	for hid: Variant in placed:
		if sh.found(int(placed[hid])):
			continue
		var d: float = sh.spot(int(hid)).distance_to(WalkHome.p.global_position)
		if d < bd:
			bd = d
			best = int(hid)
	return best


static func _shards_left() -> int:
	var sh: ShardSystem = WalkHome.w.get("shards") as ShardSystem
	if sh == null:
		return 0
	var n: int = 0
	var placed: Dictionary = sh.get("_placed")
	for hid: Variant in placed:
		if not sh.found(int(placed[hid])):
			n += 1
	return n


static func _extras() -> ExtrasPanel:
	return WalkHome.w.find_child("ExtrasPanel", true, false) as ExtrasPanel


## Stands on an E anchor (a little out from the machine), facing the machine.
static func _anchor_spot(anchor: String, machine: String) -> Array:
	var a: Node3D = WalkHome.w.find_child(anchor, true, false) as Node3D
	var m: Node3D = WalkHome.w.find_child(machine, true, false) as Node3D
	if a == null or m == null or not m.is_visible_in_tree():
		return []
	var out: Vector3 = a.global_position - m.global_position
	var up: Vector3 = a.global_position.normalized()
	out = out - up * out.dot(up)
	out = out.normalized() if out.length() > 0.05 else WalkHome._north(a.global_position)
	return [a.global_position + out * 0.3, m.global_position]


## Builds what is not built yet (as a player who got that far).
static func _prepare(id: String) -> void:
	var w: Node = WalkHome.w
	match id:
		"botbay":
			if not BotBay.built(BotBay.HOME):
				BotBay.mark_built(BotBay.HOME)
			Research.grant("salvage_logic")
			GameState.flags["fabricator_unlocked"] = true  # the Fabricator's rows in the bay
			BotFabricator.state(BotFabricator.planet_of(w))["built"] = true
			if BotFabricator.of(w) == null:
				BotFabricator.attach(w)
		"locker":
			_yard_build("locker")
		"keepsakes", "radio":
			_yard_build("radio")
			if not Tunes.first_cd_found():
				Tunes.find_first_cd()
			var songs: Array = Tunes.songs()
			for i: int in mini(3, songs.size()):
				Tunes.grant(str((songs[i] as Dictionary).get("id", "")), true)
		"glim":
			Glim.set_found(true)
		"rocket":
			GameState.orbit["rocket_owned"] = true
		"telescope":
			var sc: Telescope = Telescope.of(w)
			if sc != null and not sc.built():
				Research.grant(str(sc.data.get("requires_research", "observatory")))
				var c: Dictionary = Telescope.cost()
				for cur: String in c:
					GameState.add_currency(cur, BigNum.from_float(float(c[cur]) + 1.0))
				_check(sc.build(), "telescope: built the way its bench row builds it (%s)" % sc.block_reason())
	await WalkHome.tree.create_timer(1.2).timeout  # the rocket's pad sync, a build's drop-in


## A yard build as its bench row builds it (paid), else marked built and announced.
static func _yard_build(id: String) -> void:
	if YardBuilds.built(id):
		return
	var hub: Variant = WalkHome.w.get("hub")
	var lv: int = int((hub as Hub).level) if hub is Hub else 1
	var c: Dictionary = YardBuilds.def(id).get("cost", {})
	for cur: String in c:
		GameState.add_currency(cur, BigNum.from_float(float(c[cur]) + 1.0))
	if not YardBuilds.build(id, lv):
		print("%s note: %s: the bench build refused (%s): marked built" % [TAG, id, YardBuilds.block_reason(id, lv)])
		YardBuilds.mark_built(id)
		YardBuilds.events.built.emit(id)


## One machine, the whole way through.
static func _machine(id: String) -> void:
	await _prepare(id)
	var d: Dictionary = _def(id)
	var spot: Array = (d["spot"] as Callable).call()
	if spot.is_empty():
		_check(false, "%s: it stands somewhere Lumi can walk up to" % id)
		return
	var is_open: Callable = d["is_open"]
	var ui0: Dictionary = _ui_count()
	# 1. Open it.
	if not await _open(id, d, true):
		return
	var layers: Array[CanvasLayer] = _layers_of_screen(ui0)
	var hud: CanvasLayer = WalkHome.w.get("hud") as CanvasLayer
	var pk: TunesPicker = WalkHome.w.find_child("TunesPicker", true, false) as TunesPicker
	if id in SMALL or (pk != null and pk.is_open):  # the CD player can open Juno's receiver (radio)
		print("%s note: %s is a small card by design: the HUD may show beside it" % [TAG, id])
	else:
		_check(hud == null or not hud.visible, "%s: the HUD is hidden under it" % id)
		var vis_low: Array[String] = []
		for cl: CanvasLayer in _visible_layers():
			if not (cl in layers) and cl.layer > 0 and cl.layer < _top_layer(layers) and _layer_has_text(cl):
				vis_low.append("%s(layer %d: '%s')" % [cl.name, cl.layer, _first_text(cl)])
		_check(vis_low.is_empty(), "%s: no HUD layer shows under it (%s)" % [id, ", ".join(vis_low)])
	var pos0: Vector3 = WalkHome.p.global_position
	await WalkHome._hold("move_forward", 0.5)
	await WalkHome._hold("move_back", 0.5)
	var moved: float = WalkHome.p.global_position.distance_to(pos0)
	_check(moved < 0.25 and is_open.call(), "%s: W and S do not move Lumi while it is open (moved %.2f m)" % [id, moved])
	var fo: Control = WalkHome.w.get_viewport().gui_get_focus_owner()
	if _buttons_in(layers) == 0:  # a page to read with no button on it (a note: ui/document_view.gd)
		print("%s note: %s has no button to focus (E / Esc / B close it)" % [TAG, id])
	else:
		_check(fo != null and fo.is_visible_in_tree() and _in_layers(fo, layers), "%s: a control on it has the focus (%s)" % [id, str(fo.get_path()).get_file() if fo else "none"])
	# 2. Lists: walk, tabs, buy, refuse.
	var ld: ListDetail = _list_in(layers)
	if ld != null:
		await _list_checks(id, ld, layers)
	else:
		await _nav_checks(id, layers)
		if id == "glim":
			await _glim_buy_checks(id)
	# E is also "next tab" (ui_tab_next): it must not open another screen over it. A screen that
	# closes on E (the rocket list: ui/rocket_picker.gd) must close whole and give the keys back.
	if is_open.call():
		await WalkHome._tap("interact")
		await _settle(0.3)
		_check(_others_open(id).is_empty(), "%s: E while it is open opens nothing else (%s)" % [id, ", ".join(_others_open(id))])
		if not is_open.call():
			print("%s note: %s: E closes it" % [TAG, id])
			await _back_in_play(id)
			if not await _open(id, d, false):
				_check(false, "%s: opens again after E closed it" % id)
				return
	# 3. Close: Esc, Tab, B.
	await _close_with(id, d, "Esc")
	await _back_in_play(id)
	await _settle(1.0)
	ui0 = _ui_count()  # after the first close: a screen built on its first open stays
	if await _open(id, d, false):
		await _close_with(id, d, "Tab")
	if await _open(id, d, false):
		await _close_with(id, d, "B")
	await _settle(1.0)
	var ui1: Dictionary = _ui_count()
	_check(int(ui1["layers"]) == int(ui0["layers"]),
		"%s: opened and closed twice more: CanvasLayers %d -> %d (UI nodes %d -> %d%s)" % [id, int(ui0["layers"]), int(ui1["layers"]), int(ui0["nodes"]), int(ui1["nodes"]), _grown(ui0, ui1)])
	# 4. Quick opens and closes.
	await _cycles(id, d)


## Stands Lumi at the machine and presses its key: the screen opens. `first`: also check the prompt.
static func _open(id: String, d: Dictionary, first: bool) -> bool:
	var is_open: Callable = d["is_open"]
	if is_open.call():
		return true
	var spot: Array = (d["spot"] as Callable).call()
	if spot.is_empty():
		_check(false, "%s: still standing (to open again)" % id)
		return false
	if str(d["open_by"]) == "interact":
		WalkHome._stand(spot[0], spot[1])
		await WalkHome._frames(4)
		# [machines3] E takes a bale in reach or digs a buried part before it reaches the world's
		# prompt (Patch._handle_interact, and the hint Lumi shows says so): robots drop bales and
		# the detector finds parts all over the yard as the walk goes on. Stand on the far side.
		if _e_taken():
			WalkHome._stand(spot[1] + (spot[1] - spot[0]), spot[1])
			await WalkHome._frames(4)
		var pr: String = str(WalkHome.so.interact_prompt(WalkHome.p))
		if first:
			var word: String = str(d["word"])
			_check(word == "" or TranslationServer.translate(word).to_lower() in pr.to_lower() or word.to_lower() in pr.to_lower(),
				"%s: the E prompt names it ('%s')" % [id, pr])
		await WalkHome._tap("interact")
	elif str(d["open_by"]) == "glim_scan":
		await WalkHome._hold("glim_scan", 0.8)
	else:
		await WalkHome._tap(str(d["open_by"]))
	var ok: bool = await _until(is_open, 4.0)
	# [machines3] A bale in reach or a buried part under Lumi takes E first, as Lumi's own hint says
	# (Patch._handle_interact): a player presses E again. The note's shards lie in cleaned ground,
	# where the detector finds parts as the walk goes on.
	for k: int in 2:
		if ok or str(d["open_by"]) != "interact":
			break
		print("%s note: %s: E went to a bale or a buried part first; E again" % [TAG, id])
		await WalkHome._tap("interact")
		ok = await _until(is_open, 4.0)
	if first or not ok:
		var why: String = ""
		if not ok:  # what the world saw: the prompt where Lumi stands, its input, a pause or modal left on
			var pin: Variant = WalkHome.p.input
			why = " (prompt '%s', %.1f m from the spot, input %s, paused %s, others %s, E taken by a bale or a dig %s)" % [str(WalkHome.so.interact_prompt(WalkHome.p)),
				WalkHome.p.global_position.distance_to(spot[0]), str((pin as PlayerInput).enabled) if pin is PlayerInput else "?",
				str(WalkHome.tree.paused), ", ".join(_others_open(id)), str(_e_taken())]
		_check(ok, "%s: %s opens it%s" % [id, {"interact": "E", "glim_scan": "holding F", "open_radio": "N"}.get(str(d["open_by"]), "its key"), why])
	if ok:
		await _settle(0.4)  # the open motion
	return ok


## [machines3] True when E would pick up a bale or dig a part here instead of using the machine.
static func _e_taken() -> bool:
	var p: Patch = WalkHome.p
	var c: JunkCube = p.nearest_loose_cube()
	if c and p.carried.size() < p.carry_cap() and not p._bench_first():
		return true
	return p.detector != null and p.detector.can_dig() and p.carried.is_empty()


## Closes with Esc (the pause key), Tab or the pad's B, and checks what else happened.
static func _close_with(id: String, d: Dictionary, how: String) -> void:
	var is_open: Callable = d["is_open"]
	if not is_open.call():
		return
	var carried0: int = WalkHome.p.carried.size()
	var pk0: TunesPicker = WalkHome.w.find_child("TunesPicker", true, false) as TunesPicker
	var receiver: bool = pk0 != null and pk0.is_open  # Juno's live receiver is what is up
	match how:
		"Esc":
			await _tap_key(KEY_ESCAPE)
		"Tab":
			await _tap_key(KEY_TAB)
		"B":
			await _tap_joy(JOY_BUTTON_B)
	var shut: bool = await _until(func() -> bool: return not is_open.call(), 2.0)
	await _settle(0.3)
	var pm: PauseMenu = WalkHome.w.get("pause_menu") as PauseMenu
	var extra: Array[String] = _others_open(id)
	if how == "Tab" and receiver:
		# ChatGPT's build: the radio is Juno's live receiver. The world runs on behind it and Tab,
		# like every game key, is swallowed (tests/test_overlay_keys.gd): it stays open, opens nothing.
		_check(not shut, "%s: Tab is swallowed, the live receiver stays open" % id)
		_check(extra.is_empty(), "%s: Tab opens nothing in its place (%s)" % [id, ", ".join(extra)])
		await _tap_key(KEY_ESCAPE)
		await _until(func() -> bool: return not is_open.call(), 1.5)
		if is_open.call():
			_force_close(id)
			await _settle(0.5)
		return
	_check(shut, "%s: %s closes it" % [id, how])
	_check(extra.is_empty(), "%s: %s opens nothing in its place (%s)" % [id, how, ", ".join(extra)])
	if how == "B":
		_check(WalkHome.p.carried.size() == carried0, "%s: B (also 'drop') drops nothing of Lumi's (%d -> %d)" % [id, carried0, WalkHome.p.carried.size()])
	if pm != null and pm.is_open:  # put things back for the next check
		await _tap_key(KEY_ESCAPE)
		await _settle(0.4)
	if WalkHome._up().is_open and id != "workbench":
		WalkHome._up().close_screen()
		await _settle(0.4)
	if not shut:  # the fallback: Esc, else the screen's own close
		await _tap_key(KEY_ESCAPE)
		await _until(func() -> bool: return not is_open.call(), 1.5)
		if is_open.call():
			_force_close(id)
			await _settle(0.5)


## After a close: the world takes the keys again (W or S moves Lumi; the HUD is back).
static func _back_in_play(id: String) -> void:
	await _settle(0.3)
	var pin: Variant = WalkHome.p.input
	_check(not (pin is PlayerInput) or (pin as PlayerInput).enabled, "%s: after closing, Lumi's input is on" % id)
	var pos0: Vector3 = WalkHome.p.global_position
	await WalkHome._hold("move_back", 0.7)
	var moved: float = WalkHome.p.global_position.distance_to(pos0)
	if moved < 0.3:
		await WalkHome._hold("move_forward", 0.7)
		moved = WalkHome.p.global_position.distance_to(pos0)
	_check(moved >= 0.3, "%s: after closing, the move keys move Lumi again (%.2f m)" % [id, moved])
	var hud: CanvasLayer = WalkHome.w.get("hud") as CanvasLayer
	_check(hud == null or hud.visible, "%s: after closing, the HUD is back" % id)


## The other machine screens that are open now (none should be).
static func _others_open(id: String) -> Array[String]:
	var out: Array[String] = []
	for k: String in ["workbench", "botbay", "locker", "keepsakes", "radio", "glim", "rocket", "telescope", "note"]:
		if k == id or (id in ["keepsakes", "radio"] and k in ["keepsakes", "radio"]):
			continue
		var dd: Dictionary = _def(k)
		if not dd.is_empty() and bool((dd["is_open"] as Callable).call()):
			out.append(k)
	var pm: PauseMenu = WalkHome.w.get("pause_menu") as PauseMenu
	if pm != null and pm.is_open:
		out.append("pause menu")
	var cx: Variant = WalkHome.w.get("codex")
	if cx != null and bool((cx as Node).get("is_open")):
		out.append("codex")
	return out


static func _force_close(id: String) -> void:
	var w: Node = WalkHome.w
	match id:
		"workbench":
			WalkHome._up().close_screen()
		"botbay":
			BotBay.of(w).screen.close_screen()
		"locker":
			var ov: Variant = w.get_node("LockerCabinet").get("_overlay")
			if ov != null and is_instance_valid(ov) and (ov as Node).has_meta("shut"):
				((ov as Node).get_meta("shut") as Callable).call()
		"keepsakes":
			if _extras() and _extras().is_open:
				_extras().close_panel()
			var pk: TunesPicker = w.find_child("TunesPicker", true, false) as TunesPicker
			if pk and pk.is_open:
				pk.close()
		"radio":
			(w.find_child("TunesPicker", true, false) as TunesPicker).close()
		"glim":
			(w.find_child("GlimPanel", true, false) as GlimPanel).close_panel()
		"rocket":
			WalkHome.so.sites.picker.close()
		"telescope":
			Telescope.of(w).view.close_view()
		"note":
			(w.get("doc_view") as Node).call("close_doc")
	WalkHome.tree.paused = false
	WalkHome.so.on_modal_closed()


## 20 quick opens and closes (its key, then Esc): nothing left over.
static func _cycles(id: String, d: Dictionary) -> void:
	var is_open: Callable = d["is_open"]
	var a: Dictionary = {}
	var opened: int = 0
	var t0: int = Time.get_ticks_msec()
	var want: int = CYCLES
	if id == "note":  # each read takes a shard (data/shards.json): as many as are left, less the three after
		want = maxi(0, _shards_left() - 3)
		print("%s note: note: %d shards left: %d quick reads" % [TAG, _shards_left(), want])
	for k: int in want:
		if not await _open(id, d, false):
			break
		opened += 1
		await _tap_key(KEY_ESCAPE)
		if not await _until(func() -> bool: return not is_open.call(), 2.0):
			_check(false, "%s: quick cycle %d: Esc closes it" % [id, k])
			_force_close(id)
		var pm: PauseMenu = WalkHome.w.get("pause_menu") as PauseMenu
		if pm != null and pm.is_open:
			await _tap_key(KEY_ESCAPE)
		if k == 0:
			await _settle(1.0)
			a = _ui_count()
	await _settle(1.2)
	var b: Dictionary = _ui_count()
	_check(opened == want, "%s: opened and closed %d times in a row (%d)" % [id, want, opened])
	if a.is_empty():
		return
	_check(int(b["layers"]) == int(a["layers"]) and int(b["nodes"]) <= int(a["nodes"]) + CYCLES / 2,
		"%s: %d quick opens and closes leave nothing behind: CanvasLayers %d -> %d, UI nodes %d -> %d (%.1f s)%s" % [id, want, int(a["layers"]), int(b["layers"]), int(a["nodes"]), int(b["nodes"]), (Time.get_ticks_msec() - t0) / 1000.0, _grown(a, b)])
	# The screen still opens and shows after all that (a close's fade must not hide a fresh open).
	if await _open(id, d, false):
		await _settle(0.6)
		var lays: Array[CanvasLayer] = _layers_of_screen({"vis": []})
		var shown: bool = false
		for cl: CanvasLayer in lays:
			if _layer_has_text(cl):
				shown = true
		_check(shown, "%s: after the quick cycles it opens and shows (a visible screen)" % id)
		await _tap_key(KEY_ESCAPE)
		await _until(func() -> bool: return not is_open.call(), 2.0)
		await _settle(0.4)
	# Open, then Esc on the very next frame and E again at once: it must come back whole.
	var sp: Array = (d["spot"] as Callable).call()
	if sp.is_empty():
		print("%s note: %s: nothing left to open again at once" % [TAG, id])
		return
	WalkHome._stand(sp[0], sp[1])
	if await _open(id, d, false):
		await _tap_key(KEY_ESCAPE)
		await WalkHome._pframes(1)
		if str(d["open_by"]) == "interact":
			await WalkHome._tap("interact")
		elif str(d["open_by"]) == "glim_scan":
			await WalkHome._hold("glim_scan", 0.8)
		else:
			await WalkHome._tap(str(d["open_by"]))
		await _settle(0.8)
		if is_open.call():
			var lays2: Array[CanvasLayer] = _layers_of_screen({"vis": []})
			var shown2: bool = false
			for cl: CanvasLayer in lays2:
				if _layer_has_text(cl):
					shown2 = true
			_check(shown2, "%s: closed and opened again at once, it shows (not left faded out)" % id)
			await _tap_key(KEY_ESCAPE)
			await _until(func() -> bool: return not is_open.call(), 2.0)
		await _settle(0.4)
		var pm2: PauseMenu = WalkHome.w.get("pause_menu") as PauseMenu
		if pm2 != null and pm2.is_open:
			await _tap_key(KEY_ESCAPE)
			await _settle(0.3)


# --- Lists ---------------------------------------------------------------------------------------

static func _list_checks(id: String, ld: ListDetail, layers: Array[CanvasLayer]) -> void:
	# Walk the list with up / down.
	ld.refresh()
	var rows: Array = ld._cat_items()
	var sel0: String = str(ld.get("_sel"))
	var name0: String = _detail_name(ld)
	var fo: Control = WalkHome.w.get_viewport().gui_get_focus_owner()
	_check(fo != null and ld.is_ancestor_of(fo), "%s: the focus is on the list (%s)" % [id, str(fo.name) if fo else "none"])
	if rows.size() >= 2:
		await _tap_key(KEY_DOWN)
		await _settle(0.15)
		var sel1: String = str(ld.get("_sel"))
		_check(sel1 != sel0 and _detail_name(ld) != name0, "%s: down picks the next row and the detail follows (%s '%s' -> %s '%s')" % [id, sel0, name0, sel1, _detail_name(ld)])
		await _tap_key(KEY_UP)
		await _settle(0.15)
		_check(str(ld.get("_sel")) == sel0 and _detail_name(ld) == name0, "%s: up goes back (%s)" % [id, str(ld.get("_sel"))])
	else:
		print("%s note: %s: one row on its first list (%s): up / down not tried" % [TAG, id, sel0])
	# Left / right on a row: the list's next category, and back (ui/list_detail.gd row gui_input).
	var cats: int = (ld.get("_cat_btns") as Dictionary).size()
	if cats >= 2:
		var c0: String = str(ld.get("_cat"))
		await _tap_key(KEY_RIGHT)
		await _settle(0.2)
		var c1: String = str(ld.get("_cat"))
		await _tap_key(KEY_LEFT)
		await _settle(0.2)
		var c2: String = str(ld.get("_cat"))
		_check(c1 != c0 and c2 == c0, "%s: right / left on the list flip its %d categories (%s -> %s -> %s)" % [id, cats, c0, c1, c2])
		var fo2: Control = WalkHome.w.get_viewport().gui_get_focus_owner()
		_check(fo2 != null and ld.is_ancestor_of(fo2), "%s: after a category flip the list keeps the focus (%s)" % [id, str(fo2.name) if fo2 else "none"])
	# RB / LB: the next tab or category, and back.
	await _nav_checks(id, layers)
	# The list may be a new one after a tab change and back.
	ld = _list_in(layers)
	if ld == null:
		_check(false, "%s: its list is still there after RB / LB" % id)
		return
	await _buy_checks(id, ld)
	if id == "botbay":
		await _fabricator_checks(id, ld)


## The Bot Fabricator's row in the Bot Bay (ui/bench_bots.gd cat "fabricator"): right on the list
## until its category shows; its detail is the Fabricator's panel (ui/fabricator_panel.gd).
static func _fabricator_checks(id: String, ld: ListDetail) -> void:
	var cats: Array = (ld.get("_cat_btns") as Dictionary).keys()
	if not ("fabricator" in cats):
		_check(false, "%s: the Fabricator's category is on the list once it is built (%s)" % [id, ", ".join(cats)])
		return
	var f0: Control = ld.first_button()
	if f0:
		f0.grab_focus()
	await _settle(0.1)
	for k: int in cats.size():
		if str(ld.get("_cat")) == "fabricator":
			break
		await _tap_key(KEY_RIGHT)
		await _settle(0.2)
	_check(str(ld.get("_cat")) == "fabricator", "%s: right on the list reaches the Fabricator rows (%s)" % [id, str(ld.get("_cat"))])
	var fp: Node = null
	for n: Node in ld.find_children("*", "FabricatorPanel", true, false):
		if (n as Control).is_visible_in_tree():
			fp = n
	_check(fp != null, "%s: the Fabricator's row shows its panel (mix, pause) in the detail (%s)" % [id, _detail_name(ld)])
	await _tap_key(KEY_DOWN)
	await _settle(0.2)
	var fo: Control = WalkHome.w.get_viewport().gui_get_focus_owner()
	_check(fo != null and ld.is_ancestor_of(fo), "%s: down on the Fabricator rows keeps the focus on the screen (%s)" % [id, str(fo.get_path()).get_file() if fo else "none"])
	if fo != null and not ld.is_ancestor_of(fo):
		var f1: Control = ld.first_button()
		if f1:
			f1.grab_focus()


## RB, then LB: the screen shows another tab (its text changes), then the first again.
static func _nav_checks(id: String, layers: Array[CanvasLayer]) -> void:
	var s0: String = _text_sig(layers)
	var t0: String = _tab_id(layers)
	var tabs: int = _tab_count(layers)
	await _tap_joy(JOY_BUTTON_RIGHT_SHOULDER)
	await _settle(0.25)
	var s1: String = _text_sig(layers)
	var t1: String = _tab_id(layers)
	await _tap_joy(JOY_BUTTON_LEFT_SHOULDER)
	await _settle(0.25)
	var s2: String = _text_sig(layers)
	var t2: String = _tab_id(layers)
	if tabs >= 2:
		_check(s1 != s0 and (t0 == "" or t1 != t0), "%s: RB shows the next tab (%d tabs: %s -> %s)" % [id, tabs, t0, t1])
		_check(t2 == t0 if t0 != "" else (s2 == s0 or _similar(s2, s0)), "%s: LB goes back to the first (%s -> %s -> %s)" % [id, t0, t1, t2])
	else:
		print("%s note: %s: no tabs (RB %s)" % [TAG, id, "changed the screen" if s1 != s0 else "changed nothing"])
	_check(_others_open(id).is_empty(), "%s: RB / LB open nothing else (%s)" % [id, ", ".join(_others_open(id))])


## Enter on an affordable row: bought once (pressed twice fast); no money: nothing, and it says why.
static func _buy_checks(id: String, ld: ListDetail) -> void:
	var c0: float = GameState.get_currency("cubes").to_float()
	var pa0: float = GameState.get_currency("parts").to_float()
	WalkHome._set_money(maxf(c0, 60000.0), maxf(pa0, 900.0))
	await _settle(0.4)
	ld.refresh()
	var it: Dictionary = _ready_row(ld)
	if it.is_empty():
		_check(false, "%s: with money there is a row to buy on its list (rows: %s)" % [id, _row_states(ld)])
	else:
		var rid: String = str(it["id"])
		await _focus_row(ld, rid)
		var acts: Array[String] = []
		var on_act: Callable = func(x: String) -> void: acts.append(x)
		ld.acted.connect(on_act)
		var lv0: int = int(it.get("lv", 0))
		var bots0: int = (WalkHome.w.get("fleet") as Fleet).robot_total()
		var ups0: int = _upgrade_sum()
		var price: Dictionary = it.get("price", {}) if it.get("price") is Dictionary else {}
		var have0: Dictionary = _wallet()
		await _tap_key(KEY_ENTER, 0.03)
		await _tap_key(KEY_ENTER, 0.03)  # a double press
		await _settle(0.8)
		ld.acted.disconnect(on_act)
		ld.refresh()
		var it1: Dictionary = ld._find(rid)
		var have1: Dictionary = _wallet()
		var paid: Array[String] = []
		var paid_ok: bool = true
		for cur: String in price:
			var want: float = float(price[cur])
			if want <= 0.0:
				continue
			var got: float = float(have0.get(cur, 0.0)) - float(have1.get(cur, 0.0))
			paid.append("%s %.0f of %.0f" % [cur, got, want])
			if got < want * 0.98 - 0.5 or got > want * 1.5 + 0.5:
				paid_ok = false
		var rose: String = ""
		var bots1: int = (WalkHome.w.get("fleet") as Fleet).robot_total()
		var ups1: int = _upgrade_sum()
		if int(it.get("max", 0)) > 0 and not it1.is_empty():
			rose = "level %d -> %d" % [lv0, int(it1.get("lv", 0))]
			_check(int(it1.get("lv", 0)) == lv0 + 1, "%s: '%s' bought once: %s" % [id, str(it.get("name", rid)), rose])
		else:
			rose = "robots %d -> %d, upgrade levels %d -> %d, state %s -> %s" % [bots0, bots1, ups0, ups1, str(it.get("state", "")), str(it1.get("state", "gone"))]
		_check(acts.size() == 1, "%s: Enter pressed twice fast on '%s' acts once (%d: %s; %s)" % [id, str(it.get("name", rid)), acts.size(), ", ".join(acts), rose])
		_check(paid_ok and not paid.is_empty(), "%s: '%s' takes its price once (%s)" % [id, str(it.get("name", rid)), ", ".join(paid) if not paid.is_empty() else "no price"])
		_bought["%s:%s" % [id, rid]] = {"lv": int(it1.get("lv", 0)), "bots": bots1}
	# No money: a row that costs something refuses, says why, and changes nothing.
	WalkHome._set_money(0.0, 0.0)
	GameState.currencies["seeds"] = BigNum.from_float(0.0)
	await _settle(0.5)
	ld.refresh()
	var sh: Dictionary = {}
	for r: Dictionary in ld._cat_items():
		if str(r.get("state", "")) == "short":
			sh = r
			break
	if sh.is_empty():
		for r: Dictionary in ld.get("_items"):
			if str(r.get("state", "")) == "short":
				sh = r
				break
	if sh.is_empty():
		print("%s note: %s: no row it can't pay for with no money (rows: %s)" % [TAG, id, _row_states(ld)])
	else:
		var sid: String = str(sh["id"])
		await _focus_row(ld, sid)
		var acts2: Array[String] = []
		var on_act2: Callable = func(x: String) -> void: acts2.append(x)
		ld.acted.connect(on_act2)
		var ups0: int = _upgrade_sum()
		var bots0: int = (WalkHome.w.get("fleet") as Fleet).robot_total()
		WalkHome._toasts.clear()
		await _tap_key(KEY_ENTER)
		await _settle(0.5)
		ld.acted.disconnect(on_act2)
		var btn: Button = ld.get("_d_btn") as Button
		var req: Label = ld.get("_d_req") as Label
		var why: String = ""
		if btn != null and btn.visible and btn.text != str(sh.get("action", "")):
			why = btn.text
		elif req != null and req.visible:
			why = req.text
		_check(acts2.is_empty() and _upgrade_sum() == ups0 and (WalkHome.w.get("fleet") as Fleet).robot_total() == bots0,
			"%s: Enter on '%s' with no money buys nothing" % [id, str(sh.get("name", sid))])
		_check(btn == null or not btn.visible or btn.disabled, "%s: its button is disabled with no money" % id)
		_check(why.strip_edges() != "", "%s: it says why it can't ('%s'; toast '%s')" % [id, why, ", ".join(WalkHome._toasts.slice(0, 2))])
		# The pad's A on it: the list's A, not Lumi's hop or E.
		var h0: float = WalkHome.p.global_position.length()
		var hmax: float = h0
		await WalkHome.tree.physics_frame
		_joy(JOY_BUTTON_A, true)
		for k: int in 6:
			await WalkHome.tree.physics_frame
			hmax = maxf(hmax, WalkHome.p.global_position.length())
		_joy(JOY_BUTTON_A, false)
		for k: int in 20:
			await WalkHome.tree.physics_frame
			hmax = maxf(hmax, WalkHome.p.global_position.length())
		_check(hmax - h0 < 0.15 and _others_open(id).is_empty(), "%s: the pad's A on the list does not make Lumi hop or open anything (rose %.2f m)" % [id, hmax - h0])
	WalkHome._set_money(5000.0, 120.0)


## Glim's upgrade tracks (ui/glim_panel.gd: a button per track, the first affordable one focused):
## Enter pressed twice fast buys one tier; with no money the focused button is disabled and says why.
static func _glim_buy_checks(id: String) -> void:
	var gp: GlimPanel = WalkHome.w.find_child("GlimPanel", true, false) as GlimPanel
	if gp == null:
		return
	var tiers := func() -> Dictionary:
		var out: Dictionary = {}
		for t: Variant in Glim.tracks():
			out[str((t as Dictionary)["id"])] = Glim.tier(str((t as Dictionary)["id"]))
		return out
	WalkHome._set_money(60000.0, 900.0)
	GameState.currencies["seeds"] = BigNum.from_float(900.0)
	gp.call("_rebuild")  # the panel reads the wallet when it is built
	await _settle(0.3)
	var fo: Control = WalkHome.w.get_viewport().gui_get_focus_owner()
	var t0: Dictionary = tiers.call()
	var have0: Dictionary = _wallet()
	if not (fo is Button) or (fo as Button).disabled:
		_check(false, "%s: with money an upgrade button has the focus (%s)" % [id, str(fo.name) if fo else "none"])
	else:
		var label: String = (fo as Button).text
		await _tap_key(KEY_ENTER, 0.03)
		await _tap_key(KEY_ENTER, 0.03)  # a double press
		await _settle(0.6)
		var t1: Dictionary = tiers.call()
		var rose: Array[String] = []
		var steps: int = 0
		for k: String in t1:
			if int(t1[k]) != int(t0.get(k, 0)):
				rose.append("%s %d -> %d" % [k, int(t0.get(k, 0)), int(t1[k])])
				steps += int(t1[k]) - int(t0.get(k, 0))
		var have1: Dictionary = _wallet()
		var spent: Array[String] = []
		for cur: String in have0:
			if float(have0[cur]) - float(have1[cur]) > 0.5:
				spent.append("%s %.0f" % [cur, float(have0[cur]) - float(have1[cur])])
		_check(steps == 1, "%s: Enter pressed twice fast on '%s' buys one tier (%s; paid %s)" % [id, label, ", ".join(rose) if not rose.is_empty() else "nothing", ", ".join(spent)])
	WalkHome._set_money(0.0, 0.0)
	GameState.currencies["seeds"] = BigNum.from_float(0.0)
	gp.call("_rebuild")
	await _settle(0.3)
	var fo2: Control = WalkHome.w.get_viewport().gui_get_focus_owner()
	var t2: Dictionary = tiers.call()
	await _tap_key(KEY_ENTER)
	await _settle(0.4)
	_check(str(tiers.call()) == str(t2), "%s: Enter with no money buys nothing" % id)
	var b: Button = fo2 as Button
	_check(b != null and b.disabled, "%s: with no money the focused button is disabled (%s)" % [id, b.text if b else "no button"])
	var says: bool = b != null and (b.text.to_lower().contains("need") or b.text.to_lower().contains("more") or b.tooltip_text != "")
	_check(says, "%s: with no money the button says why, not just the price ('%s')" % [id, b.text if b else ""])
	WalkHome._set_money(5000.0, 120.0)
	gp.call("_rebuild")
	await _settle(0.2)


static func _ready_row(ld: ListDetail) -> Dictionary:
	var best: Dictionary = {}
	for r: Dictionary in ld._cat_items():
		if str(r.get("state", "")) == "ready" and r.get("price") is Dictionary and not (r.get("price") as Dictionary).is_empty():
			if int(r.get("max", 0)) > 0:
				return r  # a levelled row says plainly that it rose
			if best.is_empty():
				best = r
	return best


static func _focus_row(ld: ListDetail, rid: String) -> void:
	ld.select_id(rid)
	await _settle(0.1)
	var b: Button = (ld.get("_rows") as Dictionary).get(rid) as Button
	if b:
		b.grab_focus()
	await _settle(0.15)
	var fo: Control = WalkHome.w.get_viewport().gui_get_focus_owner()
	if fo != b:
		print("%s note: row %s did not take the focus (%s)" % [TAG, rid, str(fo.get_path()) if fo else "none"])


static func _row_states(ld: ListDetail) -> String:
	var out: Array[String] = []
	for r: Dictionary in ld._cat_items():
		out.append("%s:%s" % [str(r.get("id", "")), str(r.get("state", ""))])
	return ", ".join(out)


static func _detail_name(ld: ListDetail) -> String:
	var l: Label = ld.get("_d_name") as Label
	return l.text if l else ""


static func _wallet() -> Dictionary:
	var out: Dictionary = {}
	for cur: String in ["cubes", "parts", "seeds"]:
		out[cur] = GameState.get_currency(cur).to_float() if GameState.currencies.has(cur) else 0.0
	return out


static func _upgrade_sum() -> int:
	var n: int = 0
	for k: Variant in GameState.upgrades:
		n += int(GameState.upgrades[k])
	return n


# --- The reload --------------------------------------------------------------------------------

static func _reload() -> bool:
	if DevHooks.has("walk-machines-noreload"):
		return true
	var lv: Dictionary = {}
	for k: Variant in GameState.upgrades:
		lv[str(k)] = int(GameState.upgrades[k])
	var bots: int = (WalkHome.w.get("fleet") as Fleet).robot_total()
	var tier: int = BenchTiers.tier()
	var keys: Array = lv.keys()
	keys.sort()
	var up_s: String = ",".join(keys.map(func(k: String) -> String: return "%s=%d" % [k, int(lv[k])]))
	var ok: bool = await WalkHome._reload("machines", func() -> Dictionary:
		var lv2: Dictionary = {}
		for k: Variant in GameState.upgrades:
			lv2[str(k)] = int(GameState.upgrades[k])
		var ks: Array = lv2.keys()
		ks.sort()
		return {"upgrades": ",".join(ks.map(func(k: String) -> String: return "%s=%d" % [k, int(lv2[k])])),
			"robots": (WalkHome.w.get("fleet") as Fleet).robot_total(), "bench_tier": BenchTiers.tier()})
	if not ok:
		return false
	if Subtitles.current:
		Subtitles.current.hush(3600.0)
	var lv3: Dictionary = {}
	for k: Variant in GameState.upgrades:
		lv3[str(k)] = int(GameState.upgrades[k])
	var lost: Array[String] = []
	for k: String in lv:
		if int(lv3.get(k, 0)) < int(lv[k]):
			lost.append("%s %d -> %d" % [k, int(lv[k]), int(lv3.get(k, 0))])
	_check(lost.is_empty(), "after Quit and Continue every level bought is there (%s)" % ("; ".join(lost) if not lost.is_empty() else up_s))
	var bots2: int = (WalkHome.w.get("fleet") as Fleet).robot_total()
	_check(bots2 >= bots, "after Quit and Continue the robots built are there (%d -> %d)" % [bots, bots2])
	_check(BenchTiers.tier() >= tier, "after Quit and Continue the workbench tier is kept (%d -> %d)" % [tier, BenchTiers.tier()])
	await WalkHome.tree.create_timer(1.0).timeout
	return true


# --- Screens, layers, counts -------------------------------------------------------------------

static func _visible_layers() -> Array[CanvasLayer]:
	var out: Array[CanvasLayer] = []
	for n: Node in WalkHome.tree.root.find_children("*", "CanvasLayer", true, false):
		var cl: CanvasLayer = n as CanvasLayer
		if cl.visible and cl.is_inside_tree():
			out.append(cl)
	return out


## The layers the open screen draws on: the visible layer whose controls hold the focus, or the
## new / newly visible ones with the highest layer number.
static func _layers_of_screen(before: Dictionary) -> Array[CanvasLayer]:
	var out: Array[CanvasLayer] = []
	var fo: Control = WalkHome.w.get_viewport().gui_get_focus_owner()
	var fl: CanvasLayer = _layer_of(fo) if fo else null
	if fl != null and fl != WalkHome.w.get("hud"):
		out.append(fl)
	var was: Array = before.get("vis", [])
	var top: CanvasLayer = null
	for cl: CanvasLayer in _visible_layers():
		if cl in was or cl == WalkHome.w.get("hud") or not _layer_has_text(cl):
			continue
		if top == null or cl.layer > top.layer:
			top = cl
	if top != null and not (top in out):
		out.append(top)
	if out.is_empty():  # all were up before: the top layer with text on it
		for cl: CanvasLayer in _visible_layers():
			if cl != WalkHome.w.get("hud") and _layer_has_text(cl) and (top == null or cl.layer > top.layer):
				top = cl
		if top:
			out.append(top)
	return out


static func _buttons_in(layers: Array[CanvasLayer]) -> int:
	var n: int = 0
	for cl: CanvasLayer in layers:
		for c: Node in cl.find_children("*", "BaseButton", true, false):
			if (c as Control).is_visible_in_tree() and (c as Control).focus_mode != Control.FOCUS_NONE:
				n += 1
	return n


static func _top_layer(layers: Array[CanvasLayer]) -> int:
	var t: int = 0
	for cl: CanvasLayer in layers:
		t = maxi(t, cl.layer)
	return t


static func _layer_of(n: Node) -> CanvasLayer:
	var c: Node = n
	while c != null and not (c is CanvasLayer):
		c = c.get_parent()
	return c as CanvasLayer


static func _in_layers(n: Node, layers: Array[CanvasLayer]) -> bool:
	for cl: CanvasLayer in layers:
		if cl.is_ancestor_of(n):
			return true
	return false


## True when a layer shows something to read (a visible label or button with text).
static func _layer_has_text(cl: CanvasLayer) -> bool:
	for n: Node in cl.find_children("*", "", true, false):
		if (n is Label and (n as Label).text.strip_edges() != "" and (n as Label).is_visible_in_tree()) \
				or (n is Button and (n as Button).text.strip_edges() != "" and (n as Button).is_visible_in_tree()) \
				or (n is RichTextLabel and (n as RichTextLabel).is_visible_in_tree() and (n as RichTextLabel).get_parsed_text().strip_edges() != ""):
			return true
	return false


static func _first_text(cl: CanvasLayer) -> String:
	for n: Node in cl.find_children("*", "", true, false):
		if n is Label and (n as Label).is_visible_in_tree() and (n as Label).text.strip_edges() != "":
			return (n as Label).text.strip_edges().left(40)
		if n is Button and (n as Button).is_visible_in_tree() and (n as Button).text.strip_edges() != "":
			return (n as Button).text.strip_edges().left(40)
	return ""


## Which tab / category the screen shows: "" when it has no such state.
static func _tab_id(layers: Array[CanvasLayer]) -> String:
	var out: PackedStringArray = []
	for cl: CanvasLayer in layers:
		if not is_instance_valid(cl):
			continue
		for n: Node in cl.find_children("*", "", true, false):
			if n is ListDetail and (n as ListDetail).is_visible_in_tree():
				out.append("cat=" + str(n.get("_cat")))
			elif n.get("_tab") != null and n is Control and (n as Control).is_visible_in_tree():
				out.append("tab=" + str(n.get("_tab")))
		if cl.get("_tab") != null:
			out.append("tab=" + str(cl.get("_tab")))
		if cl.get("tab") is String:
			out.append("tab=" + str(cl.get("tab")))
	return ",".join(out)


static func _list_in(layers: Array[CanvasLayer]) -> ListDetail:
	for cl: CanvasLayer in layers:
		for n: Node in cl.find_children("*", "ListDetail", true, false):
			if (n as ListDetail).is_visible_in_tree():
				return n as ListDetail
	return null


## What the screen says (visible labels and buttons), to tell one tab from another.
static func _text_sig(layers: Array[CanvasLayer]) -> String:
	var parts: PackedStringArray = []
	for cl: CanvasLayer in layers:
		if not is_instance_valid(cl):
			continue
		for n: Node in cl.find_children("*", "", true, false):
			if n is Label and (n as Label).is_visible_in_tree():
				parts.append((n as Label).text)
			elif n is Button and (n as Button).is_visible_in_tree():
				parts.append("[%s%s]" % [(n as Button).text, "*" if (n as Button).button_pressed else ""])
	return "|".join(parts)


static func _similar(a: String, b: String) -> bool:
	var digits := RegEx.create_from_string("[0-9.,]+")  # a balance or a timer ticks on
	return digits.sub(a, "#", true) == digits.sub(b, "#", true)


## How many tabs or categories the screen shows (buttons in a row styled as tabs).
static func _tab_count(layers: Array[CanvasLayer]) -> int:
	var best: int = 0
	for cl: CanvasLayer in layers:
		if not is_instance_valid(cl):
			continue
		var ns: Array[Node] = [cl]
		ns.append_array(cl.find_children("*", "", true, false))
		for n: Node in ns:
			var tb: Variant = n.get("_tab_buttons")
			if tb == null:
				tb = n.get("_tab_btns")
			if tb is Dictionary:
				tb = (tb as Dictionary).values()
			if tb is Array:
				var k: int = 0
				for b: Variant in tb:
					if b is Button and is_instance_valid(b) and (b as Button).is_visible_in_tree() and not (b as Button).disabled:  # [GF-158] a shut tab shows a lock and is no stop
						k += 1
				best = maxi(best, k)
			if n is ListDetail:
				best = maxi(best, ((n as ListDetail).get("_cat_btns") as Dictionary).size())
	return best


## CanvasLayers and the nodes under them (the UI), with node counts by class for a diff.
static func _ui_count() -> Dictionary:
	var nodes: int = 0
	var by: Dictionary = {}
	var vis: Array = []
	var ls: Array[Node] = WalkHome.tree.root.find_children("*", "CanvasLayer", true, false)
	for n: Node in ls:
		if (n as CanvasLayer).visible:
			vis.append(n)
		for c: Node in n.find_children("*", "", true, false):
			if c.is_queued_for_deletion():
				continue
			nodes += 1
			var k: String = "%s/%s" % [n.name, c.get_class()]
			by[k] = int(by.get(k, 0)) + 1
	return {"layers": ls.size(), "nodes": nodes, "by": by, "vis": vis}


static func _grown(a: Dictionary, b: Dictionary) -> String:
	var out: Array[String] = []
	var ba: Dictionary = a["by"]
	var bb: Dictionary = b["by"]
	for k: String in bb:
		var dlt: int = int(bb[k]) - int(ba.get(k, 0))
		if dlt > 0:
			out.append("%s +%d" % [k, dlt])
	if out.is_empty():
		return ""
	out.sort()
	return " (grew: %s)" % ", ".join(out.slice(0, 8))


# --- Input and waiting ---------------------------------------------------------------------------

static func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


static func _tap_key(code: Key, hold: float = 0.08) -> void:
	await WalkHome.tree.physics_frame
	_key(code, true)
	await WalkHome.tree.create_timer(hold, true, false, true).timeout
	_key(code, false)
	await WalkHome._pframes(2)


static func _joy(btn: JoyButton, down: bool) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = btn
	ev.pressed = down
	ev.pressure = 1.0 if down else 0.0
	Input.parse_input_event(ev)
	Input.flush_buffered_events()


static func _tap_joy(btn: JoyButton) -> void:
	await WalkHome.tree.physics_frame
	_joy(btn, true)
	await WalkHome.tree.create_timer(0.08, true, false, true).timeout
	_joy(btn, false)
	await WalkHome._pframes(2)


## Waits (wall clock, paused or not) until `cond` holds or `secs` pass.
static func _until(cond: Callable, secs: float) -> bool:
	var end: int = Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if bool(cond.call()):
			return true
		await WalkHome.tree.process_frame
	return bool(cond.call())


static func _settle(secs: float) -> void:
	var end: int = Time.get_ticks_msec() + int(secs * 1000.0)
	await WalkHome.tree.process_frame
	while Time.get_ticks_msec() < end:
		await WalkHome.tree.process_frame


static func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "PASS" if ok else "FAIL", what])
	if ok:
		_passes += 1
	else:
		_fails.append(what)
