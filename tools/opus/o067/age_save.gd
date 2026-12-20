extends SceneTree
## O067: turn a current Anvil slot into an "old save" for the Continue / migrated half.
## godot --headless --path . -s res://tools/opus/o067/age_save.gd -- --file=ABS_PATH_TO_slot_1.save [--dump]
##   --version=5        top-level version (SaveManager.migrate then runs drop_offline + drop_planting)
##   --levels=4:5,16:5  hub levels written into orbit.hubs[site].level and orbit.sites (built/levels)
##   --drop-sites       remove orbit.sites (pad cells re-derived from the survey on load)
## Writes the file back as SaveManager does (JSON, ZSTD) and removes the .bak so it cannot win.

func _initialize() -> void:
	var path := ""
	var version := -1
	var levels := {}
	var drop_sites := false
	var dump := false
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--file="):
			path = a.trim_prefix("--file=")
		elif a.begins_with("--version="):
			version = int(a.trim_prefix("--version="))
		elif a.begins_with("--levels="):
			for kv: String in a.trim_prefix("--levels=").split(","):
				levels[int(kv.get_slice(":", 0))] = int(kv.get_slice(":", 1))
		elif a == "--drop-sites":
			drop_sites = true
		elif a == "--dump":
			dump = true
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		print("[age] cannot read %s" % path)
		quit(1)
		return
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	f.close()
	var od: Dictionary = d.get("orbit", {})
	if dump:
		print("[age] top keys %s version %s" % [str(d.keys()), str(d.get("version"))])
		print("[age] orbit keys %s" % str(od.keys()))
		for k: String in ["planet_id", "schema", "rocket_site", "sites", "hubs"]:
			print("[age] orbit.%s = %s" % [k, JSON.stringify(od.get(k)).left(600)])
		var sm: Variant = od.get("site_state", od.get("sites_state"))
		print("[age] site state %s" % JSON.stringify(sm).left(400))
		quit(0)
		return
	if version >= 0:
		d["version"] = version
	var hubs: Dictionary = od.get("hubs", {})
	for s: int in levels:
		var h: Dictionary = hubs.get(str(s), {})
		h["level"] = levels[s]
		hubs[str(s)] = h
	od["hubs"] = hubs
	for key: String in od.keys():
		var v: Variant = od[key]
		if v is Dictionary and (v as Dictionary).has("levels") and (v as Dictionary).has("built"):
			for s2: int in levels:
				var lv: Array = (v as Dictionary)["levels"]
				var bt: Array = (v as Dictionary)["built"]
				if s2 < lv.size():
					lv[s2] = levels[s2]
				if s2 < bt.size():
					bt[s2] = 1
			print("[age] set levels in orbit.%s" % key)
	if drop_sites:
		od.erase("sites")
	d["orbit"] = od
	var w := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	w.store_string(JSON.stringify(d))
	w.close()
	DirAccess.remove_absolute(path + ".bak")
	print("[age] wrote %s version %s levels %s drop_sites %s" % [path, str(d.get("version")), str(levels), drop_sites])
	quit(0)
