extends Node
## O018 driver, see probe.gd. Work on a copy of the save folder: it saves on every "quit to title".

const AUTOLOADS := ["EventBus", "Settings", "GameState", "Economy", "SaveManager", "SteamService", "Audio",
	"Story", "Vfx", "DevHooks", "CradleBoot", "Loader", "MixBarrier"]
const TITLE := "res://scenes/main_menu.tscn"
const GAME := "res://scenes/slice.tscn"

var _args: Dictionary = {}
var _stops: Array = []
var _classes: Array = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o018-"):
			_args[a.get_slice("=", 0).trim_prefix("--o018-")] = a.get_slice("=", 1)
	# Every game script with a static variable (class_name or not), found by a file walk.
	_walk_dir("res://")
	_run.call_deferred()


func _walk_dir(d: String) -> void:
	for sub: String in DirAccess.get_directories_at(d):
		if sub.begins_with(".") or d.path_join(sub) in ["res://tests", "res://addons", "res://tools"] or sub in ["fable", "opus"]:
			continue
		_walk_dir(d.path_join(sub))
	for f: String in DirAccess.get_files_at(d):
		if f.ends_with(".gd") and FileAccess.get_file_as_string(d.path_join(f)).contains("\nstatic var "):
			_classes.append(d.path_join(f))


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame


func _wait_scene(path: String, limit_s: float = 240.0) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < limit_s * 1000.0:
		await get_tree().process_frame
		var cs := get_tree().current_scene
		if cs and cs.scene_file_path == path and not Loader.active:
			return true
	return false


func _run() -> void:
	await _frames(2)
	get_tree().change_scene_to_file("res://scenes/boot.tscn")
	if not await _wait_scene(TITLE):
		_fail("title never came up")
		return
	await _frames(30)
	_stop("title_start", 0)
	for s: String in str(_args.get("seq", "1")).split(","):
		var p := int(s)
		SaveManager.set_profile(p)
		CradleMode.reload_for_profile()
		if not CradleMode.select_world(CradleMode.current_index()):
			_fail("profile %d: select_world refused" % p)
			return
		SaveManager.enabled = true
		Loader.goto(GAME)
		if not await _wait_scene(GAME):
			_fail("profile %d: game never loaded" % p)
			return
		# Play for --o018-secs of wall time (default 15 s): the arrival beat waits 8 s of game time.
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < int(float(_args.get("secs", "15")) * 1000.0):
			await get_tree().process_frame
		_stop("game", p)
		# pause_menu._quit_to_title
		SaveManager.save_game()
		get_tree().paused = false
		EventBus.ui_modal_changed.emit(false)
		Loader.goto(TITLE)
		if not await _wait_scene(TITLE):
			_fail("profile %d: title never came back" % p)
			return
		await _frames(30)
		_stop("title_after", p)
	_write()
	get_tree().quit(0)


func _fail(msg: String) -> void:
	push_error("[o018] " + msg)
	_stops.append({"error": msg})
	_write()
	get_tree().quit(2)


func _write() -> void:
	var f := FileAccess.open(str(_args.get("out", "user://o018.json")), FileAccess.WRITE)
	f.store_string(JSON.stringify(_stops))
	print("[o018] wrote %d stops" % _stops.size())


func _stop(stage: String, p: int) -> void:
	var fp: Dictionary = {}
	for a: String in AUTOLOADS:
		var n: Node = get_tree().root.get_node_or_null(a)
		if n == null or n.get_script() == null:
			continue
		for prop: Dictionary in (n.get_script() as Script).get_script_property_list():
			if prop.usage & PROPERTY_USAGE_CATEGORY or str(prop.name).ends_with(".gd"):
				continue
			fp["%s.%s" % [a, prop.name]] = _repr(n.get(prop.name), 0)
	for path: String in _classes:
		var sc: Script = load(path)
		if sc == null:
			continue
		# get_script_property_list() leaves out static variables: read their names from the source.
		for line: String in sc.source_code.split("\n"):
			if not line.begins_with("static var "):
				continue
			var nm := line.trim_prefix("static var ").get_slice(":", 0).get_slice("=", 0).strip_edges()
			fp["%s::%s" % [path.trim_prefix("res://"), nm]] = _repr(sc.get(nm), 0)
	var gs: Dictionary = GameState.to_dict()
	for k: String in gs:
		if gs[k] is Dictionary and k in ["flags", "stats", "orbit", "planet_state", "districts", "currencies", "upgrades"]:
			for k2: Variant in gs[k]:  # one value per key, so a clock-driven key does not hide its neighbours
				fp["save.%s.%s" % [k, k2]] = _repr(gs[k][k2], 0)
		else:
			fp["save.%s" % k] = _repr(gs[k], 0)
	for k: Variant in CradleMode.profile:
		fp["cradle.profile.%s" % k] = _repr(CradleMode.profile[k], 0)
	fp["slot"] = str(SaveManager.slot)
	_stops.append({"stage": stage, "profile": p, "fp": fp})
	print("[o018] stop %s p%d: %d values" % [stage, p, fp.size()])


func _repr(v: Variant, depth: int) -> String:
	if v is Object:
		if not is_instance_valid(v):
			return "<freed>"
		var o: Object = v
		var sc: Script = o.get_script()
		var tag := o.get_class() + ("(%s)" % sc.resource_path.get_file() if sc else "")
		if o is Node:
			tag += " in_tree=%s" % (o as Node).is_inside_tree()
		return "<" + tag + ">"
	if depth > 5:
		return "<deep>"
	if v is Dictionary:
		var keys: Array = (v as Dictionary).keys()
		keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
		var parts: PackedStringArray = []
		for k: Variant in keys:
			parts.append("%s:%s" % [str(k), _repr(v[k], depth + 1)])
		var s := "{" + ",".join(parts) + "}"
		return s if s.length() < 400 else "{%d keys #%s}" % [keys.size(), s.md5_text().substr(0, 10)]
	if v is Array:
		var parts: PackedStringArray = []
		for e: Variant in v:
			parts.append(_repr(e, depth + 1))
		var s := "[" + ",".join(parts) + "]"
		return s if s.length() < 400 else "[%d #%s]" % [(v as Array).size(), s.md5_text().substr(0, 10)]
	var t := var_to_str(v)
	return t if t.length() < 400 else "%s #%s" % [type_string(typeof(v)), t.md5_text().substr(0, 10)]
