extends Node
## O020 driver, see cycle.gd. Prints `[o020]` lines and writes a JSON report to --o020-out.
## A copy of the save folder is used: never point it at a real profile.

var _out: Dictionary = {}


func _ready() -> void:
	_run.call_deferred()


func _arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o020-%s=" % k):
			return a.get_slice("=", 1)
	return d


func _snap() -> Dictionary:
	var d: Dictionary = GameState.to_dict()
	d.erase("saved_unix")
	return JSON.parse_string(JSON.stringify(d, "", true, true))


static func walk(a: Variant, b: Variant, at: String, out: Array) -> void:
	if a is Dictionary and b is Dictionary:
		for k: Variant in a:
			if not (b as Dictionary).has(k):
				out.append("%s.%s lost" % [at, k])
			else:
				walk(a[k], b[k], "%s.%s" % [at, k], out)
		for k: Variant in b:
			if not (a as Dictionary).has(k):
				out.append("%s.%s added" % [at, k])
	elif a is Array and b is Array:
		if (a as Array).size() != (b as Array).size():
			out.append("%s size %d -> %d" % [at, (a as Array).size(), (b as Array).size()])
			return
		for i: int in (a as Array).size():
			walk(a[i], b[i], "%s[%d]" % [at, i], out)
	elif typeof(a) != typeof(b) or a != b:
		out.append("%s %s -> %s" % [at, JSON.stringify(a), JSON.stringify(b)])


func _run() -> void:
	await get_tree().process_frame
	var n := int(_arg("n", "100"))
	if SaveManager.dev_dir == "":
		push_error("[o020] pass --save-dir")
		get_tree().quit(3)
		return
	Loader.set_process(false)
	CradleMode.reload_for_profile()
	GameState.new_game()
	if not SaveManager.load_game():
		push_error("[o020] no save at %s" % SaveManager.slot_path())
		get_tree().quit(4)
		return
	var raw := SaveManager.read_dict(SaveManager.slot_path())
	var start := _snap()
	var warm: Array = []
	for i: int in 2:
		SaveManager.save_game(false)
		GameState.new_game()
		SaveManager.load_game()
	var base := _snap()
	walk(start, base, "", warm)
	var drift: Array = []
	var first := -1
	var t0 := Time.get_ticks_msec()
	for i: int in n:
		if not SaveManager.save_game(false):
			drift.append("save %d refused" % i)
			break
		GameState.new_game()
		if not SaveManager.load_game():
			drift.append("load %d failed" % i)
			break
		if first < 0:
			var d: Array = []
			walk(base, _snap(), "", d)
			if not d.is_empty():
				first = i + 1
				drift = d
	var ms := Time.get_ticks_msec() - t0
	var last := _snap()
	var total: Array = []
	walk(base, last, "", total)
	_out = {"slot": SaveManager.slot, "cycles": n, "ms": ms, "bytes": JSON.stringify(raw).length(),
		"warmup_changes": warm, "first_drift_cycle": first, "drift": drift, "end_vs_base": total,
		"cubes": GameState.get_currency("cubes").serialize(), "parts": GameState.get_currency("parts").serialize(),
		"carry": GameState.flags.get("whole_carry", {})}
	print("[o020] slot %d, %d cycles in %d ms, warm-up changes %d, drift at %d, end diffs %d" % [SaveManager.slot, n, ms, warm.size(), first, total.size()])
	for w: String in warm.slice(0, 20):
		print("[o020] warm-up: ", w)
	for w: String in total.slice(0, 20):
		print("[o020] drift: ", w)
	var path := _arg("out", "")
	if path != "":
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(_out, " ", true))
	get_tree().quit(0 if first < 0 else 1)
