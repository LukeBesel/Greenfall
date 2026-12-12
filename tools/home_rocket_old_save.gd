extends SceneTree
## [journey] A main-line save (before the walk to Garden Row and before planting was removed) that
## had already built its rocket on the home pad and not flown yet: the card on "Fly to Garden Row"
## (ORDER_V4 hub_fly_2), the Shuttle built in the home yard, rocket_site 0, version 6, objective
## flags up to objectives_v4. Rewrites the world saves in user://saves_NAME(_round) that way; a
## later run then shows whether that rocket still flies (tools/check_home_rocket_save.sh).
##   godot --headless --path . -s tools/home_rocket_old_save.gd -- --save-dir=NAME

## Objectives.ORDER_V4 (frozen; a -s script can't reach the Objectives autoload).
const ORDER_V4: Array[String] = ["dump3", "compartment", "scoop_size", "baler", "power", "tower", "glim", "hex", "bench2", "robot",
	"hex2", "hex3", "seed", "robot2", "haul", "hex10", "map", "base2", "shuttle", "hub_fly_2", "hub_wake_2", "hub_fly_3", "hub_wake_3",
	"tower2", "research1", "hex20", "rocket_tier_2", "base3", "hub_fly_4", "hub_wake_4"]


func _init() -> void:
	var dir: String = ""
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--save-dir="):
			dir = "user://saves_" + a.get_slice("=", 1).validate_filename()
	var files: Array[String] = []
	_find(dir, files)
	_find(dir + "_round", files)  # the globe's saves
	var touched: int = 0
	for path: String in files:
		var fa := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if fa == null:
			continue
		var v: Variant = JSON.parse_string(fa.get_as_text())
		fa.close()
		if not (v is Dictionary and (v as Dictionary).get("flags") is Dictionary):
			continue  # profile, settings
		var d: Dictionary = v
		var fl: Dictionary = d["flags"]
		fl["objective_step"] = ORDER_V4.find("hub_fly_2")
		for k: String in ["objectives_v2", "objectives_v3", "objectives_v4", "onboard_brief"]:
			fl[k] = true
		fl.erase("objectives_v5")
		fl.erase("objectives_journey")
		fl["shuttle_plans"] = true
		var yg: Dictionary = fl.get("yard_global", {}) if fl.get("yard_global") is Dictionary else {}
		yg["shuttle"] = true  # the main line kept the Shuttle build here (data/camp.json shuttle: global)
		fl["yard_global"] = yg
		var orbit: Dictionary = d.get("orbit", {}) if d.get("orbit") is Dictionary else {}
		orbit["rocket_site"] = 0
		orbit.erase("rocket_owned")
		orbit["hubs_flown"] = []
		d["orbit"] = orbit
		d["version"] = 6
		var fw := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		fw.store_string(JSON.stringify(d))
		fw.close()
		touched += 1
		print("[home-rocket] %s: card on the old hub_fly_2, rocket built on the home pad, version 6" % path.get_file())
	print("[home-rocket] %s" % ("written" if touched > 0 else "FAIL no world save under " + dir))
	quit(0 if touched > 0 else 1)


func _find(dir: String, out: Array[String]) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".save"):
			out.append(dir.path_join(f))
	for sub: String in DirAccess.get_directories_at(dir):
		_find(dir.path_join(sub), out)
