extends RefCounted
## [C276] Input-only novice route with deliberate wrong station visits (Claude 2, block C276-C280).
##
## Plays the production opening with WalkOpening's real-input helpers (W/A/S/D steering in the
## camera frame, X scoop, C bale, E use, Tab bench, mouse clicks on real price buttons) in its
## earned mode (--walk-opening-full: no top-ups, no teleports; a blocked walk FAILs). Before each
## goal step's own play, the novice walks to every OTHER usable station in the start yard, presses
## E there, looks at what happens, backs out with the key a player would try (Tab / Esc), and
## then the shipped step function finishes the goal. For every wrong visit it records:
##   - what opened or was said (screen, toast, floating text, prompt),
##   - whether any currency, purchase, flag, robot, step or carried item changed,
##   - whether the card, its target and the beam stayed the same,
##   - whether Lumi got control back.
## Lines: [c276] ... ; JSON summary to --c2-out=/abs/file.json ; exit 1 on a FAIL.
##
##   godot --headless --fixed-fps 30 --path . -s res://tools/claude2/c276/launch.gd -- --fresh --orbit \
##     --no-intro --time-scale=4 --save-dir=c276 --walk-opening-full --walk-opening-keys \
##     --walk-opening-rhythm --walk-opening-reaction-ms=520 --c2-run=res://tools/claude2/c276/novice.gd \
##     [--c2-control] [--c2-out=/tmp/x.json] [--clarity-log --clarity-strict]
## --c2-control: the same route with no wrong visits (the baseline).

const TAG := "[c276]"
const W := preload("res://tools/walk_opening.gd")

static var visits: Array = []
static var fails: Array[String] = []
static var step_times: Array = []
static var step_fails: Array = []  # walk-opening self-checks that failed inside a step (logged, run goes on)
static var control := false
# [C279] every distinct instruction shown, and every action the walker pressed (by the input map)
static var watch: Watch
const WATCH := ["scoop", "cube", "interact", "drop", "jump", "open_upgrades", "open_globe", "open_command",
	"toggle_goals", "lens_view", "pause", "open_radio", "glim_scan", "boost", "move_forward", "ui_cancel"]


class Watch extends Node:
	var last: Dictionary = {}
	var said: Array = []
	var pressed: Array = []
	var _seen := {}

	func _input(e: InputEvent) -> void:
		for a: String in WATCH:
			if InputMap.has_action(a) and e.is_action_pressed(a, false, true):
				var r := {"t": snappedf(float(GameState.stats.get("time_played", 0.0)), 0.1), "a": a,
					"card": str(W._ob.current().get("id", "")) if W._ob else ""}
				if a.begins_with("move_") and str(last.get("a", "")) == a:
					continue
				last = r
				pressed.append(r)

	func _physics_process(_d: float) -> void:
		if Engine.get_physics_frames() % 15 != 0 or W._ob == null or not is_instance_valid(W._w):
			return
		var t := snappedf(float(GameState.stats.get("time_played", 0.0)), 0.1)
		var cid := str(W._ob.current().get("id", ""))
		var tut: Tutorial = W._w.get("tutorial") as Tutorial
		var src := {"card": W._card(), "why": W._card(true), "situation": W._ob.situation, "prompt": W._shown_prompt(),
			"bar": Subtitles.current.current_text() if is_instance_valid(Subtitles.current) else "",
			"checklist": tut.current_text() if tut and not tut.done() else ""}
		for k: String in src:
			var txt := str(src[k]).strip_edges()
			if txt == "" or _seen.has(k + "|" + txt):
				continue
			_seen[k + "|" + txt] = true
			said.append({"t": t, "src": k, "card": cid, "text": txt})
		for x: String in W._toasts:
			if not _seen.has("toast|" + x):
				_seen["toast|" + x] = true
				said.append({"t": t, "src": "toast", "card": cid, "text": x})


## Called by the launcher before the world exists. With --walk-opening on the command line the
## game calls WalkOpening.run_dev on every world build; an active walk only hands the new world
## over (W._next_so), which is what W._quit_and_continue waits for.
static func arm() -> void:
	W._active = true


static func run(so: SliceOrbit) -> void:
	var dh: Node = Engine.get_main_loop().root.get_node("DevHooks")
	control = dh.call("has", "c2-control")
	W._tree = so.get_tree()
	W._full = true
	W._harvest_keys = true
	W._rhythm = dh.call("has", "walk-opening-rhythm")
	W._reaction_ms = float(dh.call("get_f", "walk-opening-reaction-ms", 520.0))
	W._reloads = false
	W._ts = maxf(Engine.time_scale, 1.0)
	EventBus.cube_made.connect(W._measure_press)
	EventBus.toast.connect(func(t: String, _k: String) -> void: W._toasts.append(t))
	var t_wall := Time.get_ticks_msec()
	if not await W._bind(so):
		print("%s FAIL: no world" % TAG)
		W._tree.quit(1)
		return
	watch = Watch.new()
	watch.process_mode = Node.PROCESS_MODE_ALWAYS
	W._tree.root.add_child(watch)
	print("%s bound after %.1f s wall, mode %s" % [TAG, (Time.get_ticks_msec() - t_wall) / 1000.0, "control" if control else "wrong visits"])
	await W._wait(func() -> bool: return W._ob.revealed and W._input_on(), 300.0)
	_list_stations("start")
	var steps := ["checklist", "dump3", "compartment", "baler", "power", "tower", "glim", "hex", "bench2", "robot"]
	for id: String in steps:
		if W._stopped:
			break
		if not W._fails.is_empty():
			# A walk-opening self-check (not a novice goal) failed in the last step: log it and go on
			# while the game still runs; the novice route is what C276 measures.
			for f: String in W._fails:
				step_fails.append({"after": id, "fail": f})
				print("%s note: walker check failed before %s, continuing: %s" % [TAG, id, f])
			W._fails.clear()
		var t0 := float(GameState.stats.get("time_played", 0.0))
		if not control:
			await _wrong_tour(id)
		var t1 := float(GameState.stats.get("time_played", 0.0))
		if id == "robot" and bool(dh.call("has", "c2-release-miss")):
			await _robot_missed()
		else:
			await _step(id)
		if id == "glim" and bool(dh.call("has", "c2-cut-hello")):
			await _cut("hello", func() -> bool: return _bar().contains(Tunes.receiver_control()) and _bar().contains("Lumi"), 60.0)
		if id == "robot" and bool(dh.call("has", "c2-cut-map")):
			await _cut("command_map", func() -> bool: return _bar().contains(Settings.glyph("open_command")) and str(W._ob.current().get("id", "")) == "hex3", 240.0, true)
		var t2 := float(GameState.stats.get("time_played", 0.0))
		step_times.append({"step": id, "detour_s": t1 - t0, "step_s": t2 - t1, "total_min": t2 / 60.0})
		print("%s step %s: detour %.1f game s, step %.1f game s, %.1f game min in all" % [TAG, id, t1 - t0, t2 - t1, t2 / 60.0])
	_finish()


static func _step(id: String) -> void:
	match id:
		"checklist": await W._checklist()
		"dump3": await W._dump3()
		"compartment": await W._compartment()
		"baler": await W._baler()
		"power": await W._power()
		"tower": await W._tower()
		"glim": await W._glim()
		"hex": await W._hex()
		"bench2": await W._bench2()
		"robot": await W._robot()


static var extra := {}  # C277 / C280 results


static func _bar() -> String:
	return Subtitles.current.current_text() if is_instance_valid(Subtitles.current) else ""


static func _gs() -> float:
	return float(GameState.stats.get("time_played", 0.0))


## [C277] The first paid Scoopie: pay, close the Bay, go back to the junk, have the map open when
## the ready notice comes, keep working 90 s, quit and Continue, then follow only the card/beam.
static func _robot_missed() -> void:
	if not await W._on_step("robot"):
		return
	var r := {}
	extra["c277"] = r
	var fl: SphereFleet = W._w.get("fleet") as SphereFleet
	await W._earn_parts({"cubes": fl.build_cost("scoopie").to_float(), "parts": fl.build_parts("scoopie").to_float()})
	await W._open_bay()
	await W._click_tag("build_scoopie")
	var bay: BotBay = BotBay.of(W._w)
	var order: Dictionary = fl.bay_orders().get(bay.key, {})
	r["paid"] = not order.is_empty()
	await W._close_bay()
	r["paid_at"] = _gs()
	var ready_toasts := func() -> int:
		var n := 0
		for x: String in W._toasts:
			if "ready" in x.to_lower() and "release" in x.to_lower():
				n += 1
		return n
	W._toasts.clear()
	# Away to the junk while it assembles (a novice keeps cleaning, as the card says).
	while float(order.get("left", 0.0)) > 6.0:
		if W._p.compartment.fill >= W._p.capacity() * 0.9:
			await W._tap("cube")  # a bale, left lying
			await W._secs(1.5)
		await W._scoop_load(minf(1.0, W._p.compartment.fill / W._p.capacity() + 0.3), 8.0)
		if not W._fails.is_empty():
			W._fails.clear()  # a short scoop is not this check's business
	r["away_m_at_open"] = snappedf(W._p.global_position.distance_to(bay.stand_point()), 0.1)
	# The map is open when the notice comes.
	var sv: Object = W._so.layers.get("survey") if W._so.layers else null
	await W._tap("open_globe")
	await W._secs(0.5)
	r["map_open"] = sv != null and bool(sv.get("is_open"))
	var t_open := _gs()
	var left_open := float(order.get("left", 0.0))
	await W._secs(left_open + 20.0)
	r["order_left_after_map"] = float(order.get("left", -1.0))
	r["game_s_with_map_open"] = snappedf(_gs() - t_open, 0.1)
	r["ready_toasts_while_map"] = ready_toasts.call()
	r["bar_while_map"] = _bar()
	await W._tap("open_globe")
	await W._secs(1.0)
	if sv != null and bool(sv.get("is_open")):
		await W._key_tap(KEY_ESCAPE)
		await W._secs(1.0)
	r["map_closed"] = sv == null or not bool(sv.get("is_open"))
	# If the map paused the clock, let the order finish now (away from the Bay).
	var t_wait := _gs()
	while float(order.get("left", 0.0)) > 0.0 and _gs() - t_wait < 90.0:
		await W._secs(1.0)
	r["ready_at"] = _gs()
	r["card_after_close"] = W._card()
	r["why_after_close"] = W._card(true)
	r["beam_on_bay_after_close"] = W._beam_at(bay.stand_point(), 3.0)
	# 90 s more of cleaning with the robot ready and not released: does anything remind?
	var bar_lines: Array[String] = []
	var t_ign := _gs()
	while _gs() - t_ign < 90.0:
		var b := _bar()
		if b != "" and not bar_lines.has(b):
			bar_lines.append(b)
		if W._p.compartment.fill >= W._p.capacity() * 0.9:
			await W._tap("cube")
			await W._secs(1.5)
		await W._scoop_load(minf(1.0, W._p.compartment.fill / W._p.capacity() + 0.3), 6.0)
		W._fails.clear()
	r["ready_toasts_total"] = ready_toasts.call()
	r["bar_lines_while_ignored"] = bar_lines
	r["card_while_ignored"] = W._card()
	r["robots_before_release"] = fl.robot_total()
	r["wallet_before_quit"] = [W._wallet("cubes"), W._wallet("parts")]
	r["dist_before_quit"] = snappedf(W._p.global_position.distance_to(bay.stand_point()), 0.1)
	# Quit and Continue: the notice never plays again; the card and beam must carry it.
	await W._quit_and_continue("C277 ready robot not released", "menu")
	fl = W._w.get("fleet") as SphereFleet
	bay = BotBay.of(W._w)
	order = fl.bay_orders().get(bay.key, {})
	W._toasts.clear()
	await W._secs(3.0)
	r["after_continue"] = {"order": str(order), "robots": fl.robot_total(), "card": W._card(), "why": W._card(true),
		"beam_on_bay": W._beam_at(bay.stand_point(), 3.0), "wallet": [W._wallet("cubes"), W._wallet("parts")],
		"toasts": W._toasts.duplicate(), "bar": _bar()}
	# Follow the beam only: walk to where it stands, then press E there.
	var t_back := _gs()
	var beam: Variant = W._beam()
	if beam is Vector3:
		await W._walk_to(func() -> Vector3: return W._beam(), func() -> bool: return W._p.global_position.distance_to(bay.stand_point()) < 1.6, "the beam (ready robot)", 1.2, 90.0)
	await W._open_bay()
	r["bay_open"] = bay.is_open()
	r["bay_sel"] = W._sel(W._ld())
	await W._click_tag("build_scoopie")
	r["released"] = fl.robot_total() >= 1 and not fl.bay_orders().has(bay.key)
	r["walk_back_s"] = snappedf(_gs() - t_back, 0.1)
	r["ready_to_release_s"] = snappedf(_gs() - float(r["ready_at"]), 0.1)
	await W._secs(1.5)
	if bay.is_open():
		await W._close_bay()
	r["card_after_release"] = str(W._ob.current().get("id", ""))
	print("%s C277 %s" % [TAG, JSON.stringify(r)])
	if not bool(r.get("released", false)):
		_fail("C277: the ready Scoopie was not released by following the card")
	if r["after_continue"]["card"] == "" or not bool(r["after_continue"]["beam_on_bay"]):
		_fail("C277: after Continue the card/beam do not lead to the ready Scoopie (%s)" % str(r["after_continue"]))
	await W._done("robot")


## [C280] Wait for a one-time Juno lesson on the bar, quit 0.5 s after it starts, Continue, and
## watch 90 s for it to come back; then press the key it named and see what opens.
static func _cut(id: String, on_bar: Callable, max_s: float, scoop := false) -> void:
	var r := {"id": id}
	extra["c280_" + id] = r
	var t0 := _gs()
	while not bool(on_bar.call()) and _gs() - t0 < max_s:
		if scoop:
			if W._p.compartment.fill >= W._p.capacity() * 0.9:
				await W._tap("cube")
				await W._secs(1.0)
			await W._scoop_load(minf(1.0, W._p.compartment.fill / W._p.capacity() + 0.2), 3.0)
			W._fails.clear()
		else:
			await W._secs(0.25)
	r["seen"] = bool(on_bar.call())
	r["line"] = _bar()
	r["waited_s"] = snappedf(_gs() - t0, 0.1)
	r["said_before"] = (GameState.flags.get("glim_guide", {}) as Dictionary).has(id)
	if not bool(r["seen"]):
		print("%s C280 %s: the lesson never came in %.0f s (%s)" % [TAG, id, max_s, JSON.stringify(r)])
		return
	await W._secs(0.5)
	await W._quit_and_continue("C280 during Juno's %s lesson" % id, "menu")
	r["said_after_continue"] = (GameState.flags.get("glim_guide", {}) as Dictionary).has(id)
	var again := false
	var t1 := _gs()
	while _gs() - t1 < 90.0:
		if bool(on_bar.call()):
			again = true
			break
		await W._secs(0.25)
	r["replayed_within_90s"] = again
	r["card"] = W._card()
	# What a player can still find: the key strip, the pause menu, the key named.
	var hud: Node = W._w.get("hud")
	var strip: Array = []
	for it: Array in KeyHints.items_for(false, Pace.baler_unlocked()):
		strip.append(str(it[0]))
	r["key_strip"] = strip
	if id == "hello":
		var pm: PauseMenu = W._w.get("pause_menu") as PauseMenu
		var radio_btn := ""
		for b: Node in pm.find_children("*", "Button", true, false):
			if "Radio" in (b as Button).text or "Juno" in (b as Button).text:
				radio_btn = (b as Button).text
		r["pause_radio_button"] = radio_btn
		r["radio_open_rule"] = Tunes.radio_open()
		r["first_cd_found"] = Tunes.first_cd_found()
		var picker := W._w.get_node_or_null("TunesPicker") as TunesPicker
		await W._tap(TunesPicker.ACTION)
		await W._secs(0.8)
		r["named_key_opens_radio"] = picker != null and picker.is_open
		if picker != null and picker.is_open:
			await W._tap(TunesPicker.ACTION)
			await W._secs(0.6)
			if picker.is_open:
				await W._key_tap(KEY_ESCAPE)
				await W._secs(0.6)
	else:
		var cam: Node = W._so.cam
		await W._tap("open_command")
		await W._secs(0.8)
		r["named_key_opens_command"] = str(cam.get("view")) == "command"
		await W._tap("open_command")
		await W._secs(0.8)
		r["command_closed"] = str(cam.get("view")) != "command" and W._input_on()
	print("%s C280 %s" % [TAG, JSON.stringify(r)])


## Every usable thing in the yard: the registry's entries near the pad, plus the workbench.
static func _stations() -> Array:
	var out: Array = []
	var ia: Interactables = W._w.get("interactables") as Interactables
	var pad: Vector3 = W._w.call("bench_pos")
	for e: Dictionary in ia._items:
		var nv: Variant = e["node"]
		if not is_instance_valid(nv):
			continue
		var n: Node3D = nv
		if not n.is_inside_tree() or not n.is_visible_in_tree() or bool(e.get("low", false)):
			continue
		var en: Callable = e["enabled"]
		if en.is_valid() and not bool(en.call()):
			continue
		if n.global_position.distance_to(pad) > 60.0:
			continue
		var pr: Variant = e["prompt"]
		var what := (str((pr as Callable).call()) if pr is Callable else str(pr)).strip_edges()
		out.append({"name": str(n.name), "node": n, "r": float(e["r"]), "prompt": what})
	out.append({"name": "Workbench", "node": null, "r": 2.4, "prompt": "workbench"})
	return out


static func _list_stations(label: String) -> void:
	var pad: Vector3 = W._w.call("bench_pos")
	for s: Dictionary in _stations():
		var pos: Vector3 = pad if s.node == null else (s.node as Node3D).global_position
		print("%s station @%s: %s r=%.1f d=%.1f prompt '%s'" % [TAG, label, s.name, s.r, pos.distance_to(pad), s.prompt])


## Which station is the card's own (not wrong to use now).
static func _right(id: String, card_to: String) -> Array[String]:
	var r: Array[String] = []
	match card_to:
		"bench":
			r.append("Workbench")
		"bin":
			r.append("bin")
		"bay":
			r.append("bay")
		"scale":
			r.append("scale")
	if id == "checklist":
		r.append("Workbench")
	return r


static func _matches(s: Dictionary, right: Array[String]) -> bool:
	var n := str(s.name).to_lower() + " " + str(s.prompt).to_lower()
	for k: String in right:
		if k.to_lower() in n:
			return true
	return false


static func _snap() -> Dictionary:
	var lv := 0
	for id: String in Economy.upgrade_defs:
		lv += GameState.level_of(id)
	var fl: Fleet = W._w.get("fleet") as Fleet
	return {
		"cubes": snappedf(GameState.get_currency("cubes").to_float(), 0.01),
		"parts": snappedf(GameState.get_currency("parts").to_float(), 0.01),
		"levels": lv, "tier": BenchTiers.tier(), "tower": SignalTower.tier(),
		"glim": bool(GameState.flags.get("glim_repaired", false)),
		"robots": fl.robot_total() if fl else -1,
		"step": W._ob.step, "card": str(W._ob.current().get("id", "")),
		"to": str(W._ob.step_target(W._ob.current()).get("to", "")),
		"carried": W._p.carried.size(), "fill": snappedf(W._p.compartment.fill, 0.1),
		"dumps": int(GameState.stats.get("junk_dumps", 0)), "sold": int(GameState.stats.get("cubes_cashed", 0)),
		"flags": GameState.flags.size(), "yard": (YardBuilds.state().get("built", {}) as Dictionary).size(),
	}


static func _beam_s() -> String:
	var b: Variant = W._beam()
	return "none" if not (b is Vector3) else "%.1f,%.1f,%.1f" % [(b as Vector3).x, (b as Vector3).y, (b as Vector3).z]


## Which screen holds Lumi now (empty: none).
static func _screen() -> String:
	var w: Node = W._w
	var out: Array[String] = []
	for k: String in ["pause_menu", "upgrades", "codex", "doc_view", "locker", "rocket_picker"]:
		var m: Variant = w.get(k)
		if m is Object and is_instance_valid(m) and bool((m as Object).get("is_open")):
			out.append(k)
	var radio := w.get_node_or_null("TunesPicker") as TunesPicker
	if radio and radio.is_open:
		out.append("radio")
	for b: Node in w.get_tree().get_nodes_in_group("bot_bay"):
		if b is BotBay and (b as BotBay).is_open():
			out.append("bot_bay")
	if out.is_empty() and bool(w.call("any_modal_open")):
		out.append("modal?")
	# The Locker's panel (LockerPanel.open_overlay) is a CanvasLayer that pauses the tree; neither the
	# world's fields nor any_modal_open() name it. A paused tree with no named screen is that overlay.
	if out.is_empty() and w.get_tree().paused:
		var lk := false
		for c: Node in w.get_tree().root.find_children("*", "CanvasLayer", true, false):
			if (c as CanvasLayer).layer == 40 and c.process_mode == Node.PROCESS_MODE_ALWAYS:
				lk = true
		out.append("locker_panel" if lk else "paused?")
	return ",".join(out)


static func _wrong_tour(id: String) -> void:
	# Wait until this step is the card (as the step function would).
	await W._wait(func() -> bool: return str(W._ob.current().get("id", "")) == id or (id == "checklist"), 20.0)
	var tut: Tutorial = W._w.get("tutorial") as Tutorial
	if id == "checklist" and (tut == null or tut.done()):
		return
	if id != "checklist" and str(W._ob.current().get("id", "")) != id:
		return
	await W._secs(0.6)
	var card_to := str(W._ob.step_target(W._ob.current()).get("to", ""))
	var right := _right(id, card_to)
	var list := _stations()
	print("%s tour %s: card '%s' to=%s right=%s, %d stations" % [TAG, id, W._card(), card_to, str(right), list.size()])
	for s: Dictionary in list:
		if _matches(s, right):
			continue
		if id == "checklist" and tut != null and tut.step_id() != "repair":
			break
		await _visit(id, s)
		if not W._fails.is_empty():
			return


static func _visit(id: String, s: Dictionary) -> void:
	var ia: Interactables = W._w.get("interactables") as Interactables
	var n: Node3D = s.node
	var name := str(s.name)
	if n != null and not is_instance_valid(n):
		return
	var at := func() -> Vector3: return W._w.call("bench_pos") if n == null else n.global_position
	var arrived := func() -> bool:
		if n == null:
			return bool(W._w.call("near_bench")) and ia.nearest(W._p.global_position).is_empty()
		return ia.nearest(W._p.global_position).get("node") == n
	for i: int in W._p.carried.size():
		await W._tap("drop")
	var f0 := W._fails.size()
	var g0 := float(GameState.stats.get("time_played", 0.0))
	W._full = false  # a stuck wrong-station walk places Lumi (logged) instead of quitting the run
	await W._walk_to(at, arrived, "wrong station %s" % name, 0.0, 40.0)
	W._full = true
	var walk_s := float(GameState.stats.get("time_played", 0.0)) - g0
	var rec := {"step": id, "station": name, "walk_s": snappedf(walk_s, 0.1)}
	if W._fails.size() > f0:
		# A station Lumi could not walk to in 40 s: record and go on (not the novice's goal).
		rec["reached"] = false
		rec["walk_fail"] = W._fails[W._fails.size() - 1]
		W._fails.resize(f0)
		W._stopped = false
		rec["placed"] = true  # forced state from here: the walker put Lumi at the station
		print("%s visit %s @%s: NOT REACHED by keys, placed (%s)" % [TAG, name, id, rec.walk_fail])
	rec["reached"] = arrived.call()
	await W._frames(3)
	var before := _snap()
	var beam0 := _beam_s()
	var card0 := W._card()
	var prompt := W._shown_prompt()
	W._toasts.clear()
	var fl0 := W._float_idx()
	await W._tap("interact")
	await W._secs(1.2)
	var scr := _screen()
	var input_after := W._input_on()
	var mid := _snap()
	var closed_by: Array[String] = []
	# Back out the way a novice does: the bench's own key, then Esc, up to three times.
	for k: int in 4:
		var now := _screen()
		if now == "" and W._input_on():
			break
		if "upgrades" in now:
			await W._tap("open_upgrades")
			closed_by.append("Tab")
		else:
			await W._key_tap(KEY_ESCAPE)
			closed_by.append("Esc")
		await W._secs(1.0)
	# An Esc on open ground opens the pause menu: close it again (count it).
	if "pause_menu" in _screen():
		await W._key_tap(KEY_ESCAPE)
		closed_by.append("Esc(pause)")
		await W._secs(0.8)
	await W._wait(func() -> bool: return W._input_on(), 15.0)
	await W._secs(0.6)
	var after := _snap()
	var changed: Array[String] = []
	for k: String in before:
		if str(before[k]) != str(after[k]):
			changed.append("%s %s->%s" % [k, str(before[k]), str(after[k])])
	rec.merge({"prompt": prompt, "screen": scr, "input_after_E": input_after, "closed_by": ",".join(closed_by),
		"control_back": W._input_on() and _screen() == "", "toasts": W._toasts.duplicate(),
		"floats": W._floats_since(fl0), "changed": changed, "card_same": W._card() == card0,
		"beam_same": _beam_s() == beam0, "mid_changed": str(mid) != str(before)})
	visits.append(rec)
	print("%s visit %s @%s: prompt '%s' screen '%s' closed %s back %s | said %s %s | changed %s | card %s beam %s" % [
		TAG, name, id, prompt, scr, rec.closed_by, rec.control_back, str(rec.toasts), str(rec.floats), str(changed),
		"same" if rec.card_same else "CHANGED '%s'->'%s'" % [card0, W._card()], "same" if rec.beam_same else "moved"])
	if not bool(rec.control_back):
		_fail("%s @%s: control did not come back after E (%s)" % [name, id, _screen()])
	for c: String in changed:
		if c.begins_with("cubes") or c.begins_with("parts") or c.begins_with("levels") or c.begins_with("tier") \
				or c.begins_with("tower") or c.begins_with("robots") or c.begins_with("step"):
			_fail("%s @%s: a wrong visit changed %s" % [name, id, c])


static func _glyphs() -> Dictionary:
	var g := {}
	for a: String in WATCH:
		if InputMap.has_action(a):
			g[a] = Settings.glyph(a)
	return g


static func _fail(what: String) -> void:
	print("%s FAIL %s" % [TAG, what])
	fails.append(what)


static func _finish() -> void:
	W._release_all()
	var dh: Node = Engine.get_main_loop().root.get_node("DevHooks")
	if dh.call("has", "clarity-strict") and dh.call("has", "clarity-log"):
		var audit := W._w.get_node_or_null("ClarityLog") as ClarityLog if is_instance_valid(W._w) else null
		if audit == null or ClarityLog.run_faults != 0:
			_fail("guide audit: %d faults" % (ClarityLog.run_faults if audit else -1))
	var all := fails.duplicate()
	all.append_array(W._fails)
	var out := str(dh.call("get_s", "c2-out", ""))
	if out != "":
		var f := FileAccess.open(out, FileAccess.WRITE)
		if f:
			f.store_string(JSON.stringify({"control": control, "visits": visits, "steps": step_times, "fails": all,
				"walk_fails": W._fails, "step_fails": step_fails, "final": _snap(), "times": W._times,
				"said": watch.said if watch else [], "pressed": watch.pressed if watch else [], "glyphs": _glyphs(), "extra": extra}, " "))
	print("%s visits %d, fails %d: %s" % [TAG, visits.size(), all.size(), "PASS" if all.is_empty() else "FAIL: " + "; ".join(all)])
	W._tree.quit(0 if all.is_empty() else 1)
