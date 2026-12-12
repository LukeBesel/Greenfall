extends RefCounted
## VD20 steps (see vd20_probe.gd). SIMULATED parts, labelled in the output:
##  - the fleet is filled to cap - 1 with free Haul Bugs (BotFabricator.spawn_on_globe, no debit),
##    so the bench's Scoopie price stays small (Fleet.build_cost grows 1.35x per Scoopie owned);
##  - the crew's processing is switched off in live/save mode so no robot sale moves the wallet;
##  - "space returns" erases crew units by hand: no game path removes a globe robot at c11b84d9.
## The paid order (BotFabricator._process with real frame time), the bench build
## (SphereFleet.build, the workbench's own call), the save (SaveManager.save_game) and the load
## (a new process, --orbit Continue path) are the game's own.

const TAG: String = "[vd20]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var args: Dictionary = {}
var faults: Array[String] = []
var debits: Array = []  # [frame, currency, delta]
var last: Dictionary = {}
var made: Array = []
var frame: int = 0


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var mode: String = str(args.get("vd20-mode", "live"))
	tree.process_frame.connect(func() -> void: frame += 1)
	for c: String in ["cubes", "parts"]:
		last[c] = GameState.get_currency(c).to_float()
	EventBus.currency_changed.connect(_on_cur)
	if mode == "load":
		await _load_mode()
	else:
		await _ready_world()
		await _setup_and_half(mode)
	print("%s ---- %d faults" % [TAG, faults.size()])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if faults.is_empty() else "FAIL"])
	tree.quit(0 if faults.is_empty() else 1)


func _on_cur(c: String, amount: BigNum) -> void:
	if not last.has(c):
		return
	var v: float = amount.to_float()
	var d: float = v - float(last[c])
	last[c] = v
	if absf(d) > 0.001:
		debits.append([frame, c, d])


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _crew() -> SphereCrew:
	if so == null or so.crews == null:
		return null
	return so.crews.crew


func _ready_world() -> void:
	for k: int in 1200:
		so = _find_so(tree.root)
		if so != null and so.w != null and _crew() != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(3.0).timeout


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func _snap(label: String) -> Dictionary:
	var fab: BotFabricator = BotFabricator.of(w) if w != null else null
	var st: Dictionary = BotFabricator.state(BotFabricator.planet_of(w)) if w != null else {}
	var crew: SphereCrew = _crew()
	var d: Dictionary = {"frame": frame, "crew": crew.robots().size() if crew else -1,
		"cap": fab.cap if fab else -1, "cubes": _money().x, "parts": _money().y,
		"cur": str(st.get("cur", "")), "t": snappedf(float(st.get("t", 0.0)), 0.001),
		"made": (st.get("made", {}) as Dictionary).duplicate(), "status": fab.status if fab else "-",
		"built_stat": int(GameState.stats.get("robots_built", 0))}
	print("%s %s: %s" % [TAG, label, str(d)])
	return d


func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAULT", what])
	if not ok:
		faults.append(what)


func _setup_and_half(mode: String) -> void:
	var fab: BotFabricator = BotFabricator.of(w)
	var crew: SphereCrew = _crew()
	var sf: SphereFleet = w.get("fleet") as SphereFleet
	if fab == null or crew == null or sf == null:
		_check(false, "setup: Fabricator %s, crew %s, SphereFleet %s" % [str(fab), str(crew), str(sf)])
		return
	fab.set_process(false)
	crew.process_mode = Node.PROCESS_MODE_DISABLED  # SIMULATED: no sales move the wallet
	var st: Dictionary = BotFabricator.state(fab.planet_id)
	fab.set_mix({"scoopie": 1})
	fab.clear_queue()
	st["cur"] = ""
	st["t"] = 0.0
	Research.grant("salvage_logic")
	var sites: Array = so.globe.get("sites")
	var fill0: int = crew.robots().size()
	while crew.robots().size() < fab.cap - 1:
		BotFabricator.spawn_on_globe(crew, sites, "haulbug", 0)  # SIMULATED free fill
	print("%s planet %s, cap %d, crew %d before, filled free to %d (Haul Bugs, simulated), %d hubs" % [TAG, fab.planet_id, fab.cap, fill0, crew.robots().size(), sites.size()])
	GameState.currencies["cubes"] = BigNum.from_float(1.0e6)
	GameState.currencies["parts"] = BigNum.from_float(1.0e5)
	for c: String in ["cubes", "parts"]:
		EventBus.currency_changed.emit(c, GameState.currencies[c])
	debits.clear()
	var rc: Dictionary = BotFabricator.robot_cost("scoopie")
	print("%s Fabricator Scoopie price %s, build_s %.1f" % [TAG, str(rc), float(BotFabricator.cfg()["build_s"])])
	fab.robot_made.connect(func(t: String) -> void: made.append([frame, t, crew.robots().size()]))
	var m0: Vector2 = _money()
	fab.set_process(true)
	for k: int in 8000:
		if float(st.get("t", 0.0)) >= 0.5:
			break
		await tree.process_frame
	fab.set_process(false)
	var a: Dictionary = _snap("halfway")
	var m1: Vector2 = _money()
	_check(m0 - m1 == Vector2(float(rc["cubes"]), float(rc["parts"])), "order start: one debit of %s (measured cubes %.0f parts %.0f)" % [str(rc), (m0 - m1).x, (m0 - m1).y])
	var why: String = sf.build_block_reason("scoopie")
	var bc: Vector2 = Vector2(sf.build_cost("scoopie").to_float(), sf.build_parts("scoopie").to_float())
	var r: Robot = sf.build("scoopie", Vector3.ZERO)
	var m2: Vector2 = _money()
	_check(r != null, "bench build of the last slot ('%s'), price cubes %.0f parts %.0f, measured %.0f / %.0f" % [why, bc.x, bc.y, (m1 - m2).x, (m1 - m2).y])
	var b: Dictionary = _snap("after the bench build")
	_check(int(b["crew"]) == int(b["cap"]), "fleet full after the bench build: %d / %d" % [int(b["crew"]), int(b["cap"])])
	if mode == "save":
		var ok: bool = SaveManager.save_game()
		for k: int in 40:
			if not SaveManager.in_flight():
				break
			await tree.process_frame
		SaveManager.finish_write()
		_check(ok, "saved to %s" % SaveManager.slot_path())
		var disk: Dictionary = SaveManager.read_save(SaveManager.slot_path())
		var fd: Dictionary = ((disk.get("flags", {}) as Dictionary).get("fabricator", {}) as Dictionary).get(fab.planet_id, {})
		var rob: Variant = (disk.get("orbit", {}) as Dictionary).get("robots", {})
		var n_disk: int = ((rob as Dictionary).get("robots", []) as Array).size() if rob is Dictionary else -1
		print("%s on disk: crew %d, cubes %s, parts %s, cur '%s' t %s" % [TAG, n_disk, str((disk.get("currencies", {}) as Dictionary).get("cubes")), str((disk.get("currencies", {}) as Dictionary).get("parts")), str(fd.get("cur", "")), str(fd.get("t", ""))])
		return
	# live: let the order finish with the fleet full.
	fab.set_process(true)
	var m3: Vector2 = _money()
	for k: int in 3000:
		if str(st.get("cur", "")) == "":
			break
		await tree.process_frame
	var c: Dictionary = _snap("order finished")
	_check(int(c["crew"]) <= int(c["cap"]), "order finished with the fleet full: crew %d / cap %d (%+d)" % [int(c["crew"]), int(c["cap"]), int(c["crew"]) - int(c["cap"])])
	_check(_money() == m3, "no debit at completion (%s)" % str(m3 - _money()))
	await tree.create_timer(70.0).timeout  # more than two build times
	var d: Dictionary = _snap("70 s later")
	_check(_money() == m3, "no debit while over / at the cap (%s)" % str(m3 - _money()))
	_check(int(d["crew"]) == int(c["crew"]), "no more robots while full")
	# SIMULATED: robots leave until one slot is free.
	var removed: int = 0
	while crew.robots().size() >= fab.cap:
		var u: Dictionary = crew.units[crew.units.size() - 1]
		if u["bot"] != null:
			crew.call("_demote", u)
		crew.units.pop_back()
		removed += 1
	print("%s space back: %d robot(s) removed by hand (simulated) to reach %d / %d" % [TAG, removed, crew.robots().size(), fab.cap])
	var m4: Vector2 = _money()
	var made_n: int = made.size()
	await tree.create_timer(75.0).timeout
	var e: Dictionary = _snap("75 s after space returned")
	var rc2: Vector2 = Vector2(float(rc["cubes"]), float(rc["parts"]))
	_check(m4 - _money() == rc2, "space back: exactly one new paid order (debit %s, price %s)" % [str(m4 - _money()), str(rc2)])
	_check(made.size() - made_n == 1 and int(e["crew"]) == int(e["cap"]), "space back: one delivery, fleet %d / %d" % [int(e["crew"]), int(e["cap"])])
	print("%s deliveries [frame, type, crew after]: %s" % [TAG, str(made)])
	print("%s wallet changes [frame, currency, delta]: %s" % [TAG, str(debits)])


func _load_mode() -> void:
	# Every frame from the first one with a crew: crew size, wallet, the order.
	var first: Dictionary = {}
	var prev: String = ""
	for k: int in 40000:
		so = _find_so(tree.root)
		if so != null and so.w != null and _crew() != null:
			w = so.w
			var crew: SphereCrew = _crew()
			var st: Dictionary = BotFabricator.state(BotFabricator.planet_of(w))
			var key: String = "%d|%.0f|%.0f|%s|%.3f" % [crew.robots().size(), _money().x, _money().y, str(st.get("cur", "")), float(st.get("t", 0.0))]
			if first.is_empty():
				first = _snap("first frame with a crew (world building %s)" % str(w.get("building")))
			elif key != prev:
				_snap("changed while loading (building %s)" % str(w.get("building")))
			prev = key
			if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
				break
		await tree.process_frame
	var ready: Dictionary = _snap("first playable frame")
	var fab: BotFabricator = BotFabricator.of(w)
	var crew2: SphereCrew = _crew()
	fab.robot_made.connect(func(t: String) -> void: made.append([frame, t, crew2.robots().size()]))
	var st2: Dictionary = BotFabricator.state(fab.planet_id)
	var m: Vector2 = _money()
	for k: int in 4000:
		if str(st2.get("cur", "")) == "":
			break
		await tree.process_frame
	var c: Dictionary = _snap("reloaded order finished")
	_check(made.size() == 1, "reloaded order delivered once (%d)" % made.size())
	_check(int(c["crew"]) <= int(c["cap"]), "after the load the order finished: crew %d / cap %d (%+d)" % [int(c["crew"]), int(c["cap"]), int(c["crew"]) - int(c["cap"])])
	await tree.create_timer(70.0).timeout
	var d: Dictionary = _snap("70 s later")
	print("%s wallet changes after the first playable frame [frame, currency, delta]: %s" % [TAG, str(debits.filter(func(x: Array) -> bool: return int(x[0]) >= int(ready["frame"])))])
	var fab_debits: int = 0
	for x: Array in debits:
		if int(x[0]) >= int(ready["frame"]) and str(x[1]) == "parts" and float(x[2]) < 0.0:
			fab_debits += 1
	_check(fab_debits == 0, "no parts debit after the reload (the paid order is not paid again): %d" % fab_debits)
	print("%s cubes moved %+.0f from the first playable frame (crew running: sales count here)" % [TAG, _money().x - m.x])
	print("%s deliveries [frame, type, crew after]: %s" % [TAG, str(made)])
