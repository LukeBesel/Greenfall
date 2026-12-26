extends Node
## Dev: what grows in a long session. Loads a save (or a fresh game) through the real boot scene, then runs
## the jobs of --soak-do one after the other. After each round of a job, and each game minute of "play", it
## measures: memory, objects, nodes, orphans, resources, tweens, what every container holds (state_walk.gd)
## and the script time of a frame. At the end of a job it fits a slope to each number and lists what rose.
##
##   gd NAME 600 --fixed-fps 30 res://tools/soak/soak.tscn -- --orbit --no-intro --no-steam --save-dir=whole \
##      --time-scale=8 --soak-do=play:20,screens:12,title:8
##
## Jobs, each with its rounds after ":" (play counts game minutes):
##   play      the crews work, Lumi walks about and scoops
##   idle      the crews work, Lumi stands
##   map bench codex pause settings locker bay juno photo radio extras telescope system    one screen, opened and closed
##   screens   all of them, in that order
##   hop       a flight to the next base
##   planets   a flight to the next planet
##   title     quit to the title screen and Continue
##   random    20 s of random keys and clicks (tools/random_player.gd)
##   cost      which nodes' _process takes the time of a frame, over 90 frames (longest single call too)
##   save      writes the save, says how long it took and how big it is
## --soak-green=N     first cleans N cells round the bases and lets them grow full (a late planet)
## --soak-robots=N    first adds robots up to N, three Scoopies to a Haul Bug, over all bases
## --soak-warm=N      rounds that do not count (2)
## --soak-dump=M      in "play", writes the state to user://soak_state_<minute>.json each M minutes
## --soak-walk=M      in "play", looks into the containers only each M minutes (default 1)
## --soak-out=FILE    the numbers of every round as JSON lines (user://soak_rows.jsonl)

const StateWalk := preload("res://tools/soak/state_walk.gd")
const SCREENS: Array[String] = ["map", "bench", "codex", "pause", "settings", "locker", "bay", "juno", "photo", "radio", "extras", "telescope", "system"]
const MIX: Array[String] = ["scoopie", "scoopie", "scoopie", "haulbug"]
const TAG := "[growth]"

var clock: float = 0.0  # game seconds played since start
var _frame_us: PackedInt64Array = []
var _last_us: int = 0
var _hop_to: int = 0
var _bad: PackedStringArray = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	_run.call_deferred()


func _physics_process(delta: float) -> void:
	if not get_tree().paused and not Loader.busy():
		clock += delta


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if _last_us > 0:
		_frame_us.append(now - _last_us)
	_last_us = now


func _w() -> Node3D:
	var sc: Node = get_tree().current_scene
	return sc as Node3D if sc and sc.get("patch") != null and sc.get("building") != true else null


func _so() -> SliceOrbit:
	return _w().get("orbit") as SliceOrbit


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


## Waits for the thing, `s` real seconds at most.
func _until(done: Callable, s: float, what: String) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(done.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			_bad.append(what)
			print("%s TROUBLE: %s" % [TAG, what])
			return false
		await get_tree().process_frame
	return true


func _world_up() -> bool:
	if not await _until(func() -> bool: return _w() != null and not Loader.busy() and _w().get("objectives") != null, 240.0, "the world is up"):
		return false
	WalkOpening._full = true
	WalkOpening._tree = get_tree()
	WalkOpening._ts = maxf(Engine.time_scale, 1.0)
	WalkOpening._so = _so()
	WalkOpening._w = _w()
	WalkOpening._p = _w().get("patch") as Patch
	WalkOpening._ob = _w().get("objectives") as Objectives
	await _frames(20)
	return true


func _run() -> void:
	if not await _world_up():
		get_tree().quit(1)
		return
	Settings.no_write = true
	print("%s planet %d (%s), %d robots, %.0f min played" % [TAG, Homeward.current_planet(), _so().globe.planet_id, _so().crews.crew.units.size(), GameState.stats["time_played"] / 60.0])
	_seed_green(int(DevHooks.get_f("soak-green", 0.0)))
	_seed_robots(int(DevHooks.get_f("soak-robots", 0.0)))
	await _frames(60)
	for job: String in DevHooks.get_s("soak-do", "play:10").split(","):
		await _job(job.get_slice(":", 0), int(job.get_slice(":", 1)) if ":" in job else 8)
	print("%s DONE after %.1f game min%s" % [TAG, clock / 60.0, "" if _bad.is_empty() else ", trouble: " + "; ".join(_bad)])
	SaveManager.finish_write()
	get_tree().quit(0 if _bad.is_empty() else 1)


func _seed_robots(n: int) -> void:
	var crew: SphereCrew = _so().crews.crew
	var k: int = 0
	while crew.units.size() < n:
		var hub: int = crew.hubs[k % crew.hubs.size()]
		var around := crew.grid.cells_around(hub, 2)
		crew.spawn(MIX[(k / crew.hubs.size()) % MIX.size()], 0, around[(k + 1) % around.size()], hub, "SK-%04d" % k)
		k += 1


## N more cells clean, green and Thriving, in growing circles round every base, as the crews leave them.
func _seed_green(n: int) -> void:
	if n <= 0:
		return
	var so := _so()
	var g: Garden = _w().get("garden") as Garden
	var hl := _w().get("hex_levels") as HexLevels
	hl.celebrate = false
	var list := PackedInt32Array()
	var seen: Dictionary = {}
	var edge: Array[int] = []
	for s: Dictionary in so.globe.sites:
		edge.append(int(s["cell"]))
		seen[int(s["cell"])] = true
	var at: int = 0
	while list.size() < n and at < edge.size():
		var c: int = edge[at]
		at += 1
		if so.globe.cells.is_dirty(c) and so.globe.cells.state[c] != 5 and so.globe.field.hex_hub[c] == 0:
			list.append(c)
		for nb: int in so.globe.grid.neighbors(c):
			if not seen.has(nb):
				seen[nb] = true
				edge.append(nb)
	LifeDev.clean_cells(so, list, 5)
	for c: int in list:
		g.ensure_hex(c)
		var k: int = 0
		for s: int in g.hex_slots.get(c, PackedInt32Array()):
			k += 1
			if g.slot_species[s] < 0 and k % 10 != 0 and g.plantable(s):
				g.slot_species[s] = g._pick_species(s)
				g.slot_stage[s] = 4
				g.slot_water[s] = Garden.AUTO_WATER
		g._recount(c)
	print("%s %d cells cleaned and grown: %d tracked, %d plant spots" % [TAG, list.size(), hl.levels.size(), g.slot_species.size()])


# --- Measuring --------------------------------------------------------------------------------

func _job(job: String, rounds: int) -> void:
	var warm: int = mini(int(DevHooks.get_f("soak-warm", 2.0)), maxi(rounds - 3, 0))
	var looks: Array[Dictionary] = []
	var plain: Array[Dictionary] = []
	var every: int = maxi(1, int(DevHooks.get_f("soak-walk", 1.0))) if job in ["play", "idle"] else 1
	var t0: int = Time.get_ticks_msec()
	for i: int in rounds:
		_frame_us.clear()
		await _round(job)
		var frame: float = _median(_frame_us)
		await _frames(12)
		if _w() == null:
			_bad.append("%s: no world after round %d" % [job, i])
			return
		var row: Dictionary = _numbers()
		row["frame_ms"] = frame
		_frame_us.sort()
		row["frame_99_ms"] = _frame_us[_frame_us.size() * 99 / 100] / 1000.0 if not _frame_us.is_empty() else 0.0
		plain.append(row)
		if i >= warm and (i - warm) % every == 0:
			looks.append(StateWalk.look(get_tree()))
		_write(job, i, row, looks[-1] if not looks.is_empty() else {})
		if job in ["play", "idle"] and DevHooks.has("soak-dump") and i % int(DevHooks.get_f("soak-dump", 15.0)) == 0:
			_dump(i)
	_report(job, plain.slice(warm), looks, (Time.get_ticks_msec() - t0) / 1000.0)


static func _median(a: PackedInt64Array) -> float:
	if a.is_empty():
		return 0.0
	var s := a.duplicate()
	s.sort()
	return s[s.size() / 2] / 1000.0


func _numbers() -> Dictionary:
	var crew: SphereCrew = _so().crews.crew
	return {"min": snappedf(clock / 60.0, 0.01), "mem_kb": int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1024.0),
		"objects": int(Performance.get_monitor(Performance.OBJECT_COUNT)), "nodes": int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
		"orphans": Node.get_orphan_node_ids().size(), "resources": int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),
		"tweens": get_tree().get_processed_tweens().size(), "robots": crew.units.size(), "bales": crew.bales.size()}


func _write(job: String, i: int, row: Dictionary, look: Dictionary) -> void:
	var path: String = DevHooks.get_s("soak-out", "user://soak_rows.jsonl")
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	f.seek_end()
	f.store_line(JSON.stringify({"job": job, "round": i, "row": row, "look": look}))
	f.close()


func _dump(minute: int) -> void:
	SaveManager.finish_write()
	get_tree().call_group("persist", "persist_save")
	var f := FileAccess.open("user://soak_state_%03d.json" % minute, FileAccess.WRITE)
	f.store_string(JSON.stringify(GameState.to_dict()))
	f.close()


## Least squares, per round.
static func slope(rows: Array[Dictionary], key: String) -> float:
	var n: float = rows.size()
	var sx: float = 0.0
	var sy: float = 0.0
	var sxx: float = 0.0
	var sxy: float = 0.0
	for i: int in rows.size():
		var y: float = float(rows[i][key])
		sx += i
		sy += y
		sxx += i * i
		sxy += i * y
	var d: float = n * sxx - sx * sx
	return (n * sxy - sx * sy) / d if d > 0.0 else 0.0


func _report(job: String, rows: Array[Dictionary], looks: Array[Dictionary], real_s: float) -> void:
	print("%s == %s, %d rounds counted, %.0f real s" % [TAG, job, rows.size(), real_s])
	if rows.size() < 3:
		return
	for k: String in rows[0]:
		if k != "min":
			print("%s %s %-10s %10.1f -> %10.1f  %+.2f a round" % [TAG, job, k, float(rows[0][k]), float(rows[-1][k]), slope(rows, k)])
	for r: Array in StateWalk.grown(looks).slice(0, 60):
		print("%s %s GREW %s: %d -> %d (%d of %d looks)" % [TAG, job, r[0], r[1], r[2], r[3], looks.size() - 1])
	var lost: Dictionary = {}
	for id: int in Node.get_orphan_node_ids():
		var n: Node = instance_from_id(id) as Node
		if n:
			var l: String = StateWalk._label(n) + (" in " + StateWalk._label(n.get_parent()) if n.get_parent() else " " + str(n.name).left(30))
			lost[l] = int(lost.get(l, 0)) + 1
	for l: String in lost:
		if int(lost[l]) >= 3:
			print("%s %s orphans: %d x %s" % [TAG, job, lost[l], l])


# --- The jobs ----------------------------------------------------------------------------------

func _round(job: String) -> void:
	match job:
		"play", "idle":
			var until: float = clock + 60.0
			while clock < until:
				if job == "play" and WalkOpening._input_on():
					await load("res://tools/random_player.gd").call("_wander")
					WalkOpening._release_all()
				else:
					await get_tree().process_frame
		"cost":
			await _cost()
		"save":
			_save()
		"screens":
			for s: String in SCREENS:
				await _screen(s)
		"hop":
			await _hop()
		"planets":
			await _planet()
		"title":
			await _title()
		"random":
			var fast: float = Engine.time_scale
			await load("res://tools/random_player.gd").call("run", 20.0, "soak")
			Engine.time_scale = fast
			WalkOpening._fails.clear()
			if _w() != null:
				await _until(func() -> bool: return not get_tree().paused, 20.0, "play goes on after random keys")
		_:
			await _screen(job)


func _screen(id: String) -> void:
	var w := _w()
	var so := _so()
	await _until(func() -> bool: return not so.any_screen_open() and not so.sites.hop.flying and not StoryScene.busy(w), 60.0, "nothing is open before " + id)
	match id:
		"map":
			so.layers.open_survey()
			await _shown(func() -> bool: return so.layers.survey.is_open, id)
			so.layers.survey.close_view()
		"bench":
			var up: UpgradesScreen = w.get("upgrades")
			up.open_screen()
			await _shown(func() -> bool: return up.is_open, id)
			for t: Dictionary in UpgradesScreen.TABS:
				up.call("_set_tab", str(t["id"]))
				await _frames(3)
			up.close_screen()
		"codex":
			for t: Dictionary in CodexScreen.TABS:
				so.open_codex(str(t["id"]))
				await _shown(func() -> bool: return (w.get("codex") as CodexScreen).is_open, id)
				(w.get("codex") as CodexScreen).close_screen()
				await _frames(3)
		"pause", "settings":
			var pm: PauseMenu = w.get("pause_menu")
			pm.open_menu()
			so.set_input(false)
			await _shown(func() -> bool: return pm.is_open, id)
			if id == "settings":
				var sp: SettingsPanel = pm.get("_settings")
				pm.call("_open_settings")
				for i: int in SettingsPanel.TABS.size():
					sp.select_tab(i)
					await _frames(3)
				sp.call("close_panel")
				await _frames(3)
			pm.close_menu()
		"locker":
			var cl: CanvasLayer = LockerPanel.open_overlay(w)
			await _frames(5)
			for n: Node in cl.find_children("*", "", true, false):
				if n is LockerPanel:
					for b: Button in (n as LockerPanel).get("_who_btns"):
						(n as LockerPanel).set_editing(str(b.get_meta("who")))
						await _frames(3)
					break
			await WalkOpening._key_tap(KEY_ESCAPE)
			await _until(func() -> bool: return not is_instance_valid(cl), 10.0, "the Locker closes")
		"bay":
			for b: Node in get_tree().get_nodes_in_group("bot_bay"):
				if b is BotBay and BotBay.built((b as BotBay).key):
					(b as BotBay).open()
					await _shown(func() -> bool: return (b as BotBay).is_open(), id)
					(b as BotBay).screen.close_screen()
					break
		"juno":
			var j := JunoHub.of(w)
			if j == null or not j.can_open():
				return
			j.open()
			for p: Array in JunoHub.PAGES:
				if not str(p[0]) in ["vehicle", "scan", "lens", "photo", "garden"]:
					j.go(str(p[0]))
					await _frames(4)
			j.close()
		"photo":
			var ph := w.get("photo") as PhotoMode
			ph.open()
			await _shown(func() -> bool: return ph.is_open, id)
			ph.close()
		"radio":
			var tp := w.get_node_or_null("TunesPicker") as TunesPicker
			if tp and tp.has_music():
				tp.open()
				await _shown(func() -> bool: return tp.is_open, id)
				tp.close()
		"extras":
			ExtrasPanel.open_for(w)
			await _frames(5)
			for n: Node in w.find_children("*", "", true, false):
				if n is ExtrasPanel and (n as ExtrasPanel).is_open:
					(n as ExtrasPanel).close_panel()
		"telescope":
			var tv: TelescopeView = null
			for n: Node in get_tree().root.find_children("*", "", true, false):
				if n is TelescopeView:
					tv = n
			if tv:
				tv.open_view()
				await _shown(func() -> bool: return tv.is_open, id)
				tv.close_view()
		"system":
			so.layers.system_map.open_map()
			await _shown(func() -> bool: return so.layers.system_map.is_open, id)
			so.layers.system_map.close_map()
		_:
			_bad.append("no job " + id)
	await _frames(10)
	if not so.any_screen_open():
		so.on_modal_closed()


func _shown(is_up: Callable, id: String) -> void:
	await _until(is_up, 10.0, id + " opens")
	await _frames(8)


func _hop() -> void:
	var so := _so()
	await _until(func() -> bool: return not so.sites.hop.flying and not StoryScene.busy(_w()) and not get_tree().paused, 60.0, "ready to fly")
	var n: int = so.sites.sm.sites.size()
	for i: int in n:
		_hop_to = (_hop_to + 1) % n
		if _hop_to != so.sites.sm.nearest and so.sites.sm.levels[_hop_to] > 0:
			break
	await so.sites.hop_to(_hop_to)
	await _until(func() -> bool: return not so.sites.hop.flying, 60.0, "the flight lands")
	await _frames(20)


## Calls each node's _process from here, with a clock round it, and prints the dearest scripts.
func _cost() -> void:
	var nodes: Array[Node] = []
	for n: Node in get_tree().root.find_children("*", "", true, false):
		if n != self and n.is_processing() and n.get_script() != null and n.has_method("_process"):
			nodes.append(n)
			n.set_process(false)
	var sum: Dictionary = {}
	var most: Dictionary = {}
	for i: int in 90:
		await get_tree().process_frame
		var delta: float = get_process_delta_time()
		for n: Node in nodes:
			if is_instance_valid(n) and n.is_inside_tree() and n.can_process():
				var l: String = StateWalk._label(n)
				var t: int = Time.get_ticks_usec()
				n.call("_process", delta)
				t = Time.get_ticks_usec() - t
				sum[l] = int(sum.get(l, 0)) + t
				most[l] = maxi(int(most.get(l, 0)), t)
	for n: Node in nodes:
		if is_instance_valid(n):
			n.set_process(true)
	var order: Array = sum.keys()
	order.sort_custom(func(a: String, b: String) -> bool: return sum[a] > sum[b])
	for l: String in order.slice(0, 14):
		print("%s cost %-40s %8.2f ms a frame, longest %8.2f ms" % [TAG, l, sum[l] / 90000.0, most[l] / 1000.0])


func _save() -> void:
	SaveManager.finish_write()
	var t0: int = Time.get_ticks_usec()
	SaveManager.save_game(true, true)
	var gather: float = (Time.get_ticks_usec() - t0) / 1000.0
	SaveManager.finish_write()
	var whole: float = (Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	var d: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
	var read: float = (Time.get_ticks_usec() - t0) / 1000.0
	print("%s save: %.0f ms in the frame, %.0f ms with the write, %.0f ms to read back; %.2f MB on disk, %.1f MB of text; garden %.1f MB, rings %.1f MB" % [TAG, gather, whole, read,
		FileAccess.get_file_as_bytes(SaveManager.slot_path()).size() / 1e6, JSON.stringify(d).length() / 1e6,
		JSON.stringify(d["orbit"]["hub_worlds"]["0"].get("garden", {})).length() / 1e6, JSON.stringify(d["orbit"]["hex_levels"].get("rings", {})).length() / 1e6])


## Any planet the save holds a world for, in turn.
func _planet() -> void:
	var k: int = Homeward.current_planet()
	for i: int in Homeward.planets().size():
		k = (k + 1) % Homeward.planets().size()
		if Homeward.world_of(k) >= 0:
			break
	var old: Node = _w()
	if k == Homeward.current_planet() or not Homeward.travel_to_planet(k, get_tree()):
		_bad.append("no flight to planet %d" % k)
		return
	var gone: int = old.get_instance_id()
	await _until(func() -> bool: return get_tree().current_scene == null or get_tree().current_scene.get_instance_id() != gone, 120.0, "the old planet is gone")
	await _world_up()
	await _arrived()


func _arrived() -> void:
	var landed := func() -> bool:
		var w := _w()
		return w != null and not StoryScene.busy(w) and w.get("launching") != true and WalkOpening._input_on()
	await _until(landed, 90.0, "Lumi has the controls")


func _title() -> void:
	DevHooks.args["menu"] = "title"
	SaveManager.save_game()
	Loader.goto(PauseMenu.TITLE_SCENE)
	var up := func() -> bool:
		var sc: Node = get_tree().current_scene
		return sc != null and sc.get("_continue") is Button and (sc.get("_continue") as Button).is_visible_in_tree() and not Loader.busy()
	if not await _until(up, 120.0, "the title offers Continue"):
		return
	await _frames(30)
	get_tree().current_scene.call("_on_continue")
	await _until(func() -> bool: return _w() != null, 180.0, "Continue loads the game")
	DevHooks.args.erase("menu")
	await _world_up()
	await _arrived()
