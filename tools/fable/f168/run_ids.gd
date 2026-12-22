extends SceneTree
## [f168] Boots the real game into Verdance on a fresh, isolated profile and writes a digest of
## the terrain, the junk on every laid cell and every reward id it can reach, as JSON.
##   godot --headless --fixed-fps 30 --path . -s tools/fable/f168/run_ids.gd -- --fresh --orbit \
##       --no-intro --save-dir=f168ids --f168-out=/abs/ids.json
## Never run it on a player's profile: --fresh with its own --save-dir.
## Numbers are written as integers (value x 10000) so the digest itself cannot depend on the
## decimal separator.

var _t: float = 0.0
var _up: float = -1.0
var _out: String = ""


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--f168-out="):
			_out = a.trim_prefix("--f168-out=")
	change_scene_to_file("res://scenes/boot.tscn")


func _process(delta: float) -> bool:
	_t += delta
	if _up < 0.0 and _t > 20.0 and _world_live():
		_up = _t
	if _up >= 0.0 and _t - _up > 30.0:
		_write()
		return true
	return _t > 600.0


func _world_live() -> bool:
	var slice: Node = root.get_node_or_null("Slice")
	var orbit: Object = slice.get("orbit") if slice != null else null
	var globe: Object = orbit.get("globe") if orbit != null else null
	return globe != null and bool(globe.get("_live")) and globe.get("field") != null


func _q(v: float) -> int:
	return roundi(v * 10000.0)


## A value as plain data: floats become integers, objects and callables are left out.
func _plain(v: Variant, depth: int = 0) -> Variant:
	if depth > 6:
		return null
	match typeof(v):
		TYPE_BOOL, TYPE_INT, TYPE_STRING, TYPE_STRING_NAME:
			return str(v) if v is StringName else v
		TYPE_FLOAT:
			return _q(v)
		TYPE_VECTOR2:
			return [_q(v.x), _q(v.y)]
		TYPE_VECTOR3:
			return [_q(v.x), _q(v.y), _q(v.z)]
		TYPE_VECTOR2I, TYPE_VECTOR3I:
			return str(v)
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_BYTE_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return {"n": v.size(), "h": Array(v).hash()}
		TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY:
			var q: Array = []
			for x: float in v:
				q.append(_q(x))
			return {"n": v.size(), "h": q.hash()}
		TYPE_PACKED_VECTOR3_ARRAY:
			var q3: Array = []
			for p: Vector3 in v:
				q3.append_array([_q(p.x), _q(p.y), _q(p.z)])
			return {"n": v.size(), "h": q3.hash()}
		TYPE_ARRAY:
			var out: Array = []
			for x: Variant in v:
				out.append(_plain(x, depth + 1))
			return out
		TYPE_DICTIONARY:
			var d: Dictionary = {}
			var keys: Array = (v as Dictionary).keys()
			keys.sort_custom(func(a: Variant, b: Variant) -> bool: return str(a) < str(b))
			for k: Variant in keys:
				d[str(k)] = _plain(v[k], depth + 1)
			return d
	return null


## Every script variable of `o` that is plain data, under "<label>.<name>".
func _vars(label: String, o: Object, into: Dictionary) -> void:
	if o == null or o.get_script() == null:
		return
	for p: Dictionary in (o.get_script() as Script).get_script_property_list():
		if int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE == 0:
			continue
		var plain: Variant = _plain(o.get(p["name"]))
		if plain != null:
			into["%s.%s" % [label, p["name"]]] = JSON.stringify(plain).md5_text() if JSON.stringify(plain).length() > 200 else plain


func _write() -> void:
	var ids: Dictionary = {}
	var slice: Node = root.get_node_or_null("Slice")
	var orbit: Object = slice.get("orbit") if slice != null else null
	var globe: Object = orbit.get("globe") if orbit != null else null
	ids["meta.world_up"] = globe != null
	if globe != null:
		var terrain: Object = globe.get("terrain")
		var grid: Object = globe.get("grid")
		var field: Object = globe.get("field")
		_vars("globe", globe, ids)
		_vars("terrain", terrain, ids)
		_vars("cells", globe.get("cells"), ids)
		# Terrain: the height at the centre of every 7th cell.
		if terrain != null and grid != null:
			var hs: Array = []
			for c: int in range(0, int(grid.call("cell_count")), 7):
				hs.append(_q(float(terrain.call("height", grid.call("center", c)))))
			ids["terrain.heights"] = {"n": hs.size(), "h": hs.hash()}
		# Junk: each laid cell on its own, so cells laid in one run and not the other do not hide a change.
		if field != null:
			var per: Dictionary = {}
			var pos: PackedVector3Array = field.get("piece_pos")
			var typ: PackedInt32Array = field.get("piece_type")
			var vol: PackedFloat32Array = field.get("piece_vol")
			var hexes: PackedInt32Array = field.get("piece_hex")
			var models: PackedStringArray = field.get("piece_model")
			for i: int in pos.size():
				var row: Array = [typ[i], models[i] if i < models.size() else "", _q(vol[i]), _q(pos[i].x), _q(pos[i].y), _q(pos[i].z)]
				if not per.has(hexes[i]):
					per[hexes[i]] = []
				(per[hexes[i]] as Array).append(row)
			for c: int in per:
				ids["junk.cell.%d" % c] = (per[c] as Array).hash()
			for name: String in ["_cell_parts", "_part_key", "_cell_landmark", "landmark_defs", "seed_value"]:
				var plain: Variant = _plain(field.get(name))
				if plain != null:
					ids["field.%s" % name] = JSON.stringify(plain).md5_text()
		for child: Node in (orbit as Node).get_children():
			_vars("orbit/%s" % child.name, child, ids)
	# Reward ids that come from data and folder listings.
	var tunes: Variant = load("res://systems/tunes.gd")
	var files: Dictionary = tunes.call("scan_files")
	var song_ids: Array = files.keys()
	ids["songs.order"] = song_ids.hash()  # the order the listing produced
	for id: String in song_ids:
		ids["songs.file.%s" % id] = str((files[id] as Dictionary).get("path", ""))
	var song_list: Array = tunes.call("songs")
	var listed: Array = []
	for s: Variant in song_list:
		listed.append(str((s as Dictionary).get("id", "")) if s is Dictionary else str(s))
	ids["songs.list"] = listed.hash()
	var gs: Node = root.get_node_or_null("GameState")
	if gs != null:
		var save: Dictionary = gs.call("to_dict")
		for k: String in save:
			if k in ["saved_unix", "created_unix"]:
				continue
			var plain: Variant = _plain(save[k])
			ids["save.%s" % k] = JSON.stringify(plain).md5_text() if JSON.stringify(plain).length() > 200 else plain
	# How this process formats and reads numbers (what a decimal comma would break).
	ids["format.str"] = str(1234.5)
	ids["format.percent"] = "%.2f" % 1234.5
	ids["format.num"] = String.num(0.25, 2)
	ids["format.json"] = JSON.stringify({"x": 0.5})
	ids["parse.to_float"] = _q("1234.5".to_float())
	ids["parse.json"] = _q(float((JSON.parse_string("{\"x\": 0.5}") as Dictionary)["x"]))
	ids["parse.var"] = _q(float(str_to_var("0.5")))
	# A real save file through the game's own writer and reader.
	var sm: Node = root.get_node_or_null("SaveManager")
	if sm != null:
		var probe: Dictionary = {"half": 0.5, "big": 1234.5, "whole": 3.0, "list": [0.25, 7.0], "text": "1,5"}
		var path: String = OS.get_user_data_dir().path_join("f168_probe_%d.save" % OS.get_process_id())
		var wrote: bool = sm.call("write_dict", path, probe)
		var back: Dictionary = sm.call("read_dict", path)
		ids["save.probe_written"] = wrote
		ids["save.probe_read_back"] = JSON.stringify(_plain(back))
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path + ".bak")
	var f := FileAccess.open(_out, FileAccess.WRITE)
	f.store_string(JSON.stringify(ids, "", true))
	f.close()
	print("[f168] %d ids written at %.1f s" % [ids.size(), _t])
