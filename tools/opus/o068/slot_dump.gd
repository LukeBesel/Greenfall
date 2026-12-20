extends SceneTree
## O068: what a slot holds for the delivery ledger (wallet, sales count, carried and loose bales).
## godot --headless --path . -s res://tools/opus/o068/slot_dump.gd -- --file=ABS_PATH/slot_1.save

func _initialize() -> void:
	var path := ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--file="):
			path = a.trim_prefix("--file=")
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		print("[slot] cannot read %s" % path)
		quit(1)
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var cur: Dictionary = d.get("currencies", {})
	var od: Dictionary = d.get("orbit", {})
	var lumi: Variant = od.get("lumi", {})
	var carried: Array = []
	if lumi is Dictionary:
		for k: String in (lumi as Dictionary):
			if k.contains("carr") or k.contains("stack") or k == "cargo":
				carried.append([k, JSON.stringify((lumi as Dictionary)[k]).left(400)])
	print("[slot] version %s, cubes %s, parts %s, cubes_cashed %s, rocket_site %s" % [str(d.get("version")), JSON.stringify(cur.get("cubes")), JSON.stringify(cur.get("parts")),
		str(d.get("stats", {}).get("cubes_cashed")), str(od.get("rocket_site"))])
	print("[slot] lumi keys %s" % str((lumi as Dictionary).keys() if lumi is Dictionary else []))
	print("[slot] lumi carried %s" % str(carried))
	var cubes: Variant = od.get("cubes", [])
	print("[slot] loose/placed cubes %d: %s" % [(cubes as Array).size() if cubes is Array else -1, JSON.stringify(cubes).left(300)])
	quit(0)
