extends SceneTree
## [F092] Loads, one by one and in the recorded order, the files a launch loaded (the "res" list
## of launch_probe.gd's JSON), and times each on the main thread with nothing else going on.
## A file's dependencies load inside its own time; a file met again is a cache hit, as in the
## game. Summed by the call chain that asked for the file in the recorded launch.
##
## Run it twice, once after emptying the system's file cache and once right after, and the
## difference is what cache warmth is worth for these files; what stays is decode work that a
## warm cache cannot remove.
##
##   godot --headless --path . -s tools/fable/f092/replay_loads.gd -- --replay=/abs/launch.json [--replay-json=/abs/out.json]

var _started: bool = false


func _process(_d: float) -> bool:
	if _started:
		return true
	_started = true
	print("[f092] engine, autoloads and first frame up %.0f ms after process start" % (Time.get_ticks_usec() / 1000.0))
	var src: String = ""
	var out_path: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--replay="):
			src = a.get_slice("=", 1)
		elif a.begins_with("--replay-json="):
			out_path = a.get_slice("=", 1)
	var doc: Variant = JSON.parse_string(FileAccess.get_file_as_string(src))
	if not (doc is Dictionary):
		push_error("[f092] no launch record at %s" % src)
		return true
	var ready_us: int = int(doc["ready_us"])
	var by: Dictionary = {}
	var total: int = 0
	var n: int = 0
	var slow: Array = []
	for r: Dictionary in doc["res"]:
		if int(r["at_us"]) > ready_us or not bool(r["main"]):
			continue
		var path: String = str(r["path"])
		if path.contains("/.godot/imported/"):
			continue  # the imported half of the entry before it: loaded with that one
		var t: int = Time.get_ticks_usec()
		var res: Resource = ResourceLoader.load(path)
		var us: int = Time.get_ticks_usec() - t
		if res == null:
			continue
		n += 1
		total += us
		var who: String = "(no script frame: a scene's or script's own dependency)"
		for c: String in r["chain"]:
			if not c.begins_with("art/asset_lib.gd") and not c.begins_with("tools/fable/"):
				who = c
				break
		var row: Array = by.get(who, [0, 0])
		row[0] += 1
		row[1] += us
		by[who] = row
		if us >= 5000:
			slow.append([us, path])
	print("[f092] replay: %d files, %.0f ms on the main thread" % [n, total / 1000.0])
	var rows: Array = []
	for k: String in by:
		rows.append([by[k][1], by[k][0], k])
	rows.sort()
	rows.reverse()
	for row: Array in rows.slice(0, 20):
		print("[f092]   %7.1f ms  %4d files  %s" % [row[0] / 1000.0, row[1], row[2]])
	slow.sort()
	slow.reverse()
	for s: Array in slow.slice(0, 12):
		print("[f092]   file %6.1f ms  %s" % [s[0] / 1000.0, s[1]])
	if out_path != "":
		var fa := FileAccess.open(out_path, FileAccess.WRITE)
		if fa != null:
			fa.store_string(JSON.stringify({"files": n, "total_us": total, "by_chain": by, "slow": slow}, "\t"))
	return true
