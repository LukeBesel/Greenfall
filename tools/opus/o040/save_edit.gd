extends SceneTree
## O040: edits one key of a world slot in place (a copy's save dir), to replay an older save version.
## godot --headless --path . -s res://tools/opus/o040/save_edit.gd -- --file=/abs/slot_0.save --pads=1
## Prints the orbit keys it saw. Uses SaveManager's own format (ZSTD JSON) through FileAccess.


func _initialize() -> void:
	var path := ""
	var pads := -1
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--file="):
			path = a.split("=", true, 1)[1]
		elif a.begins_with("--pads="):
			pads = int(a.split("=", true, 1)[1])
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		print("[o040-edit] cannot open %s" % path)
		quit(1)
		return
	var d: Variant = JSON.parse_string(f.get_buffer(f.get_length()).get_string_from_utf8())
	f.close()
	var orbit: Dictionary = _find_orbit(d)
	if orbit.is_empty():
		print("[o040-edit] no orbit dict; top keys %s" % str((d as Dictionary).keys()))
		quit(1)
		return
	print("[o040-edit] planet=%s pads=%s keys=%s" % [orbit.get("planet_id"), orbit.get("pads"), str(orbit.keys())])
	if pads >= 0:
		orbit["pads"] = pads
		var w := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
		w.store_buffer(JSON.stringify(d).to_utf8_buffer())
		w.close()
		print("[o040-edit] pads -> %d" % pads)
	quit(0)


func _find_orbit(d: Variant) -> Dictionary:
	if d is Dictionary:
		var dd: Dictionary = d
		if dd.has("cells") and dd.has("pads") and dd.has("planet_id"):
			return dd
		for k: Variant in dd:
			var r := _find_orbit(dd[k])
			if not r.is_empty():
				return r
	return {}
