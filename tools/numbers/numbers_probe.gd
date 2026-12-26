extends Node
## Dev: numbers at their extremes in the real scene (see numbers.gd).
##
##   gd NAME 500 --fixed-fps 30 res://tools/numbers/numbers.tscn -- --orbit --no-intro --no-steam --save-dir=whole \
##      --time-scale=8 --num-set=1e15 --num-min=3
##
## --num-set=X     balances, lifetime earnings and every plain counter become X (time_played: 5,000 h)
## --num-keep      only load and look: compares what loaded with what the last run wrote (user://num_last.json)
## --num-robots=N  first adds robots up to N
## --num-min=N     game minutes to play between the looks (2)
## --num-lang=de   language of the texts (all: the Codex and the workbench in every language)
## --num-sleep     prints the longest frame deltas: stop the process (kill -STOP) for a while to try a sleep
## --num-dump      prints every text with a digit, not only the odd ones

const TAG := "[numbers]"
const ODD := "(?i)(\\bnan\\b|\\binf\\b|-?9223372|-9,?223|\\b1000[KMBTQSOND]|\\b1000(\\.0+)?e|e\\+|--|\\+-|%[ds]\\b|\\d{17,})"

var clock: float = 0.0
var _odd := RegEx.create_from_string(ODD)
var _digit := RegEx.create_from_string("\\d")
var _seen: Dictionary = {}
var _bad: int = 0
var _last_us: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run.call_deferred()


func _physics_process(delta: float) -> void:
	if not get_tree().paused and not Loader.busy():
		clock += delta


func _process(delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	if DevHooks.has("num-sleep") and now - _last_us > 1500000 and _last_us > 0:
		print("%s a frame of %.1f s: the game was given %.4f s, clock %.1f, played %.1f" % [TAG, (now - _last_us) / 1e6, delta, clock, float(GameState.stats["time_played"])])
	_last_us = now


func _w() -> Node3D:
	var sc: Node = get_tree().current_scene
	return sc as Node3D if sc and sc.get("patch") != null and not bool(sc.get("building")) else null


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _until(done: Callable, s: float, what: String) -> bool:
	var t0: int = Time.get_ticks_msec()
	while not bool(done.call()):
		if Time.get_ticks_msec() - t0 > s * 1000.0:
			_say_bad("waited too long: " + what)
			return false
		await get_tree().process_frame
	return true


func _say_bad(t: String) -> void:
	_bad += 1
	print("%s BAD %s" % [TAG, t])


func _run() -> void:
	if not await _until(func() -> bool: return _w() != null and not Loader.busy() and _w().get("objectives") != null, 240.0, "the world"):
		get_tree().quit(1)
		return
	await _frames(20)
	Settings.no_write = true
	WalkOpening._full = true
	WalkOpening._tree = get_tree()
	WalkOpening._ts = maxf(Engine.time_scale, 1.0)
	WalkOpening._so = _w().get("orbit") as SliceOrbit
	WalkOpening._w = _w()
	WalkOpening._p = _w().get("patch") as Patch
	WalkOpening._ob = _w().get("objectives") as Objectives
	_wallet("loaded")
	EventBus.currency_changed.connect(_on_money)
	if DevHooks.has("num-keep") and FileAccess.file_exists("user://num_last.json"):
		_compare("this load and the last write", GameState.to_dict(), JSON.parse_string(FileAccess.get_file_as_string("user://num_last.json")))
	if DevHooks.has("num-set"):
		_set_all(DevHooks.get_f("num-set", 1e15))
		_wallet("set")
	_robots(int(DevHooks.get_f("num-robots", 0.0)))
	var lang: String = DevHooks.get_s("num-lang", "")
	if lang != "" and lang != "all":
		TranslationServer.set_locale(lang)
	await _frames(30)
	await _screens("at the start")
	if lang == "all":
		for loc: String in ["de", "es", "fr", "ja", "pt_BR", "zh_CN"]:
			TranslationServer.set_locale(loc)
			await _frames(5)
			await _screens(loc)
		TranslationServer.set_locale("en")
	for f: int in [1, 2, 0]:
		Settings.number_format = f
		await _frames(5)
		await _look("HUD, number format %d" % f)
	_buy()
	var until: float = clock + 60.0 * DevHooks.get_f("num-min", 2.0)
	while clock < until and _w() != null:
		if WalkOpening._input_on():
			await load("res://tools/random_player.gd").call("_wander")
			WalkOpening._release_all()
		else:
			await get_tree().process_frame
	_wallet("played")
	_buy()
	await _screens("after play")
	_save()
	print("%s DONE, %d bad" % [TAG, _bad])
	get_tree().quit(0 if _bad == 0 else 1)


func _wallet(when: String) -> void:
	var s: String = "%s %s:" % [TAG, when]
	for id: String in GameState.currencies:
		s += " %s %s" % [id, str((GameState.currencies[id] as BigNum).serialize())]
	print("%s earned %s played %s income %s crew %s robots %d" % [s, str(GameState.stats.get("cubes_earned_total")), str(GameState.stats["time_played"]),
		str(GameState.income_rate()), str(GameState.crew_sale_rate()), _crew().units.size()])


## A payment that multiplies the wallet says where it came from.
var _was: Dictionary = {}
func _on_money(id: String, now: BigNum) -> void:
	var before := float(_was.get(id, now.to_float()))
	_was[id] = now.to_float()
	if now.to_float() > before * 1.2 and before > 1.0e6:
		print("%s %s jumped from %s to %s" % [TAG, id, str(before), str(now.to_float())])
		print_stack()


func _crew() -> SphereCrew:
	return (_w().get("orbit") as SliceOrbit).crews.crew


func _set_all(x: float) -> void:
	for id: String in Currencies.IDS:
		GameState.currencies[id] = BigNum.from_float(x)
	GameState.stats["cubes_earned_total"] = BigNum.from_float(x).serialize()
	GameState.stats.erase("cubes_produced_total")
	for k: String in GameState.stats:
		var v: Variant = GameState.stats[k]
		if (v is float or v is int) and k != "drive_tier" and float(v) > 1.0:
			GameState.stats[k] = x
	for t: String in GameState.stats["junk_removed"]:
		GameState.stats["junk_removed"][t] = x
	GameState.stats["time_played"] = 5000.0 * 3600.0
	Contracts.state()["events_seen"] = float(GameState.stats.get("ev_events_done", 0.0))  # the board pays each event once
	EventBus.currency_changed.emit("cubes", GameState.get_currency("cubes"))
	EventBus.currency_changed.emit("parts", GameState.get_currency("parts"))


func _robots(n: int) -> void:
	var crew := _crew()
	var k: int = 0
	while crew.units.size() < n:
		var hub: int = crew.hubs[k % crew.hubs.size()]
		var around := crew.grid.cells_around(hub, 2)
		crew.spawn("haulbug" if k % 4 == 3 else "scoopie", 0, around[(k + 1) % around.size()], hub, "NB-%04d" % k)
		k += 1


func _buy() -> void:
	var n: int = 0
	for id: String in Economy.upgrade_order:
		if Economy.is_unlocked(id) and not Economy.is_maxed(id):
			var before := GameState.get_currency("cubes").copy()
			var lv: int = GameState.level_of(id)
			var can: int = Economy.max_affordable(id)
			var got: int = Economy.buy_upgrade(id, 1)
			if got != mini(can, 1) or GameState.level_of(id) != lv + got:
				_say_bad("%s: %d affordable, bought %d with %s" % [id, can, got, str(before.serialize())])
			n += got
	print("%s bought %d upgrades, left with %s" % [TAG, n, str(GameState.get_currency("cubes").serialize())])


func _save() -> void:
	SaveManager.finish_write()
	SaveManager.save_game()
	var disk: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
	var live: Dictionary = GameState.to_dict()
	_compare("the file and the game", disk, live)
	var bad: Array[String] = []
	_not_numbers(live, "", bad)
	for p: String in bad:
		_say_bad("not a number in the save: " + p)
	var f := FileAccess.open("user://num_last.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"currencies": live["currencies"], "stats": live["stats"], "upgrades": live["upgrades"]}, "", true, true))
	f.close()


func _not_numbers(v: Variant, at: String, out: Array[String]) -> void:
	if v is Dictionary:
		for k: Variant in v:
			_not_numbers(v[k], at + "/" + str(k), out)
	elif v is Array:
		for i: int in (v as Array).size():
			_not_numbers(v[i], "%s/%d" % [at, i], out)
	elif v is float and not is_finite(v):
		out.append("%s = %s" % [at, str(v)])


func _compare(what: String, a: Dictionary, b: Dictionary) -> void:
	var n: int = 0
	for key: String in ["currencies", "stats", "upgrades"]:
		for k: String in b[key]:
			var x: Variant = (a[key] as Dictionary).get(k)
			var y: Variant = b[key][k]
			if k in ["time_played", "distance_m"]:
				continue
			n += 1
			if not _same(x, y):
				_say_bad("%s differ in %s.%s: %s, %s" % [what, key, k, str(x).left(80), str(y).left(80)])
	print("%s compared %d values of %s" % [TAG, n, what])


func _same(x: Variant, y: Variant) -> bool:
	if x is Array and y is Array and (x as Array).size() == (y as Array).size():
		for i: int in (x as Array).size():
			if not _same(x[i], y[i]):
				return false
		return true
	if x is Dictionary and y is Dictionary:
		for k: Variant in y:
			if not _same((x as Dictionary).get(k), y[k]):
				return false
		return true
	if (x is float or x is int) and (y is float or y is int):
		return absf(float(x) - float(y)) <= 1e-13 * maxf(absf(float(x)), absf(float(y)))
	return str(x) == str(y)


func _look(where: String) -> void:
	await _frames(3)
	for n: Node in get_tree().root.find_children("*", "Control", true, false):
		if not (n as Control).is_visible_in_tree():
			continue
		var t: String = ""
		if n is Label:
			t = (n as Label).text
		elif n is Button:
			t = (n as Button).text
		elif n is RichTextLabel:
			t = (n as RichTextLabel).get_parsed_text()
		var tip: String = (n as Control).tooltip_text
		for s: String in [t, tip]:
			if s == "" or _digit.search(s) == null:
				if s == "" or _odd.search(s) == null:
					continue
			if _seen.has(s):
				continue
			_seen[s] = true
			if _odd.search(s) != null:
				_say_bad("%s, %s: %s" % [where, n.name, s.replace("\n", " | ").left(200)])
			elif DevHooks.has("num-dump"):
				print("%s   %s: %s" % [TAG, where, s.replace("\n", " | ").left(160)])


func _screens(when: String) -> void:
	var w := _w()
	var so := w.get("orbit") as SliceOrbit
	await _until(func() -> bool: return not so.any_screen_open() and not StoryScene.busy(w), 60.0, "no screen is open")
	await _look("HUD " + when)
	var up: UpgradesScreen = w.get("upgrades")
	up.open_screen()
	await _frames(10)
	for t: Dictionary in UpgradesScreen.TABS:
		up.call("_set_tab", str(t["id"]))
		await _look("workbench %s %s" % [t["id"], when])
	up.close_screen()
	await _frames(4)
	for t: Dictionary in CodexScreen.TABS:
		so.open_codex(str(t["id"]))
		await _frames(6)
		await _look("codex %s %s" % [t["id"], when])
		(w.get("codex") as CodexScreen).close_screen()
		await _frames(3)
	so.layers.open_survey()
	await _frames(10)
	await _look("map " + when)
	so.layers.survey.close_view()
	await _frames(10)
	so.layers.system_map.open_map()
	await _frames(15)
	await _look("system map " + when)
	so.layers.system_map.close_map()
	await _frames(10)
	for b: Node in get_tree().get_nodes_in_group("bot_bay"):
		if b is BotBay and BotBay.built((b as BotBay).key):
			(b as BotBay).open()
			await _frames(10)
			await _look("Bot Bay " + when)
			(b as BotBay).screen.close_screen()
			break
	var j := JunoHub.of(w)
	if j and j.can_open():
		j.open()
		for p: Array in JunoHub.PAGES:
			if not str(p[0]) in ["vehicle", "scan", "lens", "photo", "garden"]:
				j.go(str(p[0]))
				await _frames(4)
				await _look("Juno %s %s" % [p[0], when])
		j.close()
	await _frames(10)
	var e := EndingStats.open(w)
	await _frames(100)
	await _look("ending numbers " + when)
	e.close()
	await _frames(10)
	if not so.any_screen_open():
		so.on_modal_closed()
