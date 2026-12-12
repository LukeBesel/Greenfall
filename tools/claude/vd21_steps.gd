extends RefCounted
## VD21 steps (see vd21_probe.gd). SIMULATED parts, labelled in the output: the wallet is set;
## the crew's processing is switched off (no robot sale or part drop moves the wallet), in the load
## run from its first playable frame on. The order, the queue, the save (SaveManager.save_game)
## and the load (a new process, the --orbit Continue path) are the game's own. Game seconds are
## summed from _process deltas by a small clock node.

const TAG: String = "[vd21]"
const MIX0: Dictionary = {"scoopie": 3, "haulbug": 1}
const MIX1: Dictionary = {"scoopie": 0, "haulbug": 0, "skimmer": 0, "multibot": 9}

var tree: SceneTree
var so: SliceOrbit
var w: Node
var args: Dictionary = {}
var faults: Array[String] = []
var made: Array = []
var clock: Node


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--"):
			var kv: PackedStringArray = a.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	var mode: String = str(args.get("vd21-mode", "control"))
	var gs := GDScript.new()
	gs.source_code = "extends Node\nvar t: float = 0.0\nfunc _process(d: float) -> void:\n\tt += d\n"
	gs.reload()
	clock = Node.new()
	clock.set_script(gs)
	clock.process_mode = Node.PROCESS_MODE_PAUSABLE
	tree.root.add_child.call_deferred(clock)
	await _ready_world()
	var fab: BotFabricator = BotFabricator.of(w)
	if fab == null:
		_check(false, "no Fabricator")
	elif mode == "load":
		await _load_mode(fab)
	else:
		await _fresh_mode(fab, mode)
	print("%s ---- %d faults" % [TAG, faults.size()])
	for f: String in faults:
		print("%s FAULT %s" % [TAG, f])
	print("%s %s" % [TAG, "PASS" if faults.is_empty() else "FAIL"])
	tree.quit(0 if faults.is_empty() else 1)


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _ready_world() -> void:
	for k: int in 1200:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.crews != null and so.crews.crew != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 4000:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.process_frame


func _money() -> Vector2:
	return Vector2(GameState.get_currency("cubes").to_float(), GameState.get_currency("parts").to_float())


func _ints(d: Dictionary) -> Dictionary:
	var o: Dictionary = {}
	for k: Variant in d:
		o[str(k)] = int(d[k])
	return o


func _now() -> float:
	return float(clock.get("t")) if clock != null and clock.is_inside_tree() else 0.0


func _snap(fab: BotFabricator, label: String) -> Dictionary:
	var st: Dictionary = BotFabricator.state(fab.planet_id)
	var d: Dictionary = {"game_s": snappedf(_now(), 0.01), "cubes": _money().x, "parts": _money().y,
		"cur": str(st.get("cur", "")), "t": snappedf(float(st.get("t", 0.0)), 0.001), "queue": fab.queue(),
		"mix": _ints(fab.mix()), "made": _ints(st.get("made", {})), "crew": so.crews.crew.robots().size()}
	print("%s %s: %s" % [TAG, label, str(d)])
	return d


func _check(ok: bool, what: String) -> void:
	print("%s %s %s" % [TAG, "ok  " if ok else "FAULT", what])
	if not ok:
		faults.append(what)


func _price(t: String) -> Vector2:
	var c: Dictionary = BotFabricator.robot_cost(t)
	return Vector2(float(c["cubes"]), float(c["parts"]))


func _watch(fab: BotFabricator) -> void:
	fab.robot_made.connect(func(t: String) -> void:
		made.append([t, snappedf(_now(), 0.01), _money()])
		print("%s delivered %s at game s %.2f, wallet %s" % [TAG, t, _now(), str(_money())]))


func _run_to(fab: BotFabricator, n: int) -> void:
	for k: int in 40000:
		if made.size() >= n:
			break
		await tree.process_frame


func _fresh_mode(fab: BotFabricator, mode: String) -> void:
	fab.set_process(false)
	so.crews.crew.process_mode = Node.PROCESS_MODE_DISABLED  # SIMULATED: no sales
	var st: Dictionary = BotFabricator.state(fab.planet_id)
	st["made"] = {}
	st["cur"] = ""
	st["t"] = 0.0
	fab.set_mix(MIX0)
	fab.clear_queue()
	for t: String in ["scoopie", "haulbug", "skimmer"]:
		fab.enqueue(t)
	GameState.currencies["cubes"] = BigNum.from_float(1.0e6)
	GameState.currencies["parts"] = BigNum.from_float(1.0e5)
	for c: String in ["cubes", "parts"]:
		EventBus.currency_changed.emit(c, GameState.currencies[c])
	print("%s prices scoopie %s haulbug %s skimmer %s, build_s %.1f, cap %d" % [TAG, _price("scoopie"), _price("haulbug"), _price("skimmer"), float(BotFabricator.cfg()["build_s"]), fab.cap])
	_watch(fab)
	var t0: float = _now()
	_snap(fab, "start")
	fab.set_process(true)
	if mode == "control":
		await _run_to(fab, 3)
		fab.set_process(false)
		_snap(fab, "after three")
		var rel: Array = made.map(func(x: Array) -> Array: return [x[0], snappedf(float(x[1]) - t0, 0.01), x[2]])
		print("%s control deliveries [type, s from start, wallet]: %s" % [TAG, str(rel)])
		_check(made.map(func(x: Array) -> String: return str(x[0])) == ["scoopie", "haulbug", "skimmer"], "control: queue order")
		_check(Vector2(1.0e6, 1.0e5) - _money() == _price("scoopie") + _price("haulbug") + _price("skimmer"), "control: three debits, each its price (%s)" % str(Vector2(1.0e6, 1.0e5) - _money()))
		return
	for k: int in 20000:
		if float(st.get("t", 0.0)) >= 0.5:
			break
		await tree.process_frame
	fab.set_process(false)
	var a: Dictionary = _snap(fab, "halfway, saving (game s from start %.2f)" % (_now() - t0))
	var ok: bool = SaveManager.save_game()
	SaveManager.finish_write()
	_check(ok, "saved to %s" % SaveManager.slot_path())
	var disk: Dictionary = SaveManager.read_save(SaveManager.slot_path())
	var fd: Dictionary = ((disk.get("flags", {}) as Dictionary).get("fabricator", {}) as Dictionary).get(fab.planet_id, {})
	print("%s on disk: cur '%s' t %s queue %s mix %s made %s cubes %s parts %s" % [TAG, str(fd.get("cur")), str(fd.get("t")), str(fd.get("queue")), str(fd.get("mix")), str(fd.get("made")), str((disk.get("currencies", {}) as Dictionary).get("cubes")), str((disk.get("currencies", {}) as Dictionary).get("parts"))])
	fab.set_mix(MIX1)  # after the save: the reload should bring the saved weights back
	_snap(fab, "weights changed after the save")


func _load_mode(fab: BotFabricator) -> void:
	var st: Dictionary = BotFabricator.state(fab.planet_id)
	var a: Dictionary = _snap(fab, "first playable frame")
	so.crews.crew.process_mode = Node.PROCESS_MODE_DISABLED  # SIMULATED: no sales from here on
	_check(_ints(fab.mix()) == MIX0, "reload: the saved weights are back (%s)" % str(_ints(fab.mix())))
	_check(fab.queue() == ["haulbug", "skimmer"], "reload: the queue as saved (%s)" % str(fab.queue()))
	_check(str(st.get("cur", "")) == "scoopie" and absf(float(st.get("t", 0.0)) - 0.5) < 0.02, "reload: the paid Scoopie at its saved timer (%s, t %.3f)" % [str(st.get("cur")), float(st.get("t", 0.0))])
	var m0: Vector2 = _money()
	_watch(fab)
	var t0: float = _now()
	await _run_to(fab, 3)
	fab.set_process(false)
	_snap(fab, "after three")
	var rel: Array = made.map(func(x: Array) -> Array: return [x[0], snappedf(float(x[1]) - t0, 0.01), x[2]])
	print("%s reload deliveries [type, s from the first playable frame, wallet]: %s" % [TAG, str(rel)])
	_check(made.map(func(x: Array) -> String: return str(x[0])) == ["scoopie", "haulbug", "skimmer"], "reload: queue order (%s)" % str(made.map(func(x: Array) -> String: return str(x[0]))))
	_check(m0 - _money() == _price("haulbug") + _price("skimmer"), "reload: the Scoopie is not paid again; Haul Bug and Skimmer once each (%s)" % str(m0 - _money()))
