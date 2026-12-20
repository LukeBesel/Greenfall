extends Node
## [O111] Snapshot probe for replay_main.gd. One JSON line per snapshot:
##   {"f": frame, "t": game seconds, "h": md5 of the flattened state, "n": entries,
##    "kv": {path: value text} (only inside --o111-full-from/--o111-full-to, or with --o111-kv)}
## Paths: "gs/<GameState.to_dict path>" and "live/<node path>/<field>".
## Wall-clock fields (WALL below) are written under "wall/" and left out of the hash.

const LIVE_GROUPS: Array[String] = ["patch", "robot", "fauna", "junk_cube"]
## Keys that hold real time on purpose (save stamps): reported, not compared.
const WALL: Array[String] = ["saved_unix", "created_unix"]
## Live fields that hold Time.get_ticks_msec() (JunkCube._spawn_time: set, never read).
const WALL_FIELDS: Array[String] = ["_spawn_time"]

var frame: int = 0
var game_t: float = 0.0
var _out: FileAccess
var _frames: int = 3600
var _every: int = 60
var _from: int = -1
var _to: int = -1
var _kv_all: bool = false
var _skip: int = 0


static func arg(k: String, d: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o111-%s=" % k):
			return a.get_slice("=", 1)
		if a == "--o111-%s" % k:
			return "1"
	return d


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000000  # after every game node this frame
	_frames = int(arg("frames", "3600"))
	_every = maxi(1, int(arg("every", "60")))
	_from = int(arg("full-from", "-1"))
	_to = int(arg("full-to", "-1"))
	_kv_all = arg("kv", "") != ""
	_skip = int(arg("skip", "0"))
	_out = FileAccess.open(arg("out", "user://o111.jsonl"), FileAccess.WRITE)


## Frames before the district is live (loader done, scene built): wall-clock dependent, reported.
var boot_frames: int = 0


func _live(tree: SceneTree) -> bool:
	var sc: Node = tree.current_scene
	var ld: Node = tree.root.get_node_or_null("Loader")
	return sc != null and sc.scene_file_path.ends_with("slice.tscn") and sc.get("building") == false \
		and ld != null and ld.get("active") == false


func _process(delta: float) -> void:
	if frame == 0 and not _live(get_tree()):
		boot_frames += 1
		return
	if frame == 0:
		_out.store_line(JSON.stringify({"boot_frames": boot_frames}))
		if arg("reseed-live", "") != "":  # take the loading screen's frame count out of the global stream
			seed(int(arg("seed", "111")) + 1)
	frame += 1
	game_t += delta
	var full: bool = frame >= _from and frame <= _to
	if frame > _skip and (frame % _every == 0 or full or frame == _frames):
		_write(full or _kv_all)
	if frame >= _frames:
		_out.close()
		get_tree().quit(0)


func _write(with_kv: bool) -> void:
	var kv: Dictionary = snapshot(get_tree())
	var keys: Array = kv.keys()
	keys.sort()
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	var n: int = 0
	for k: String in keys:
		if k.begins_with("wall/"):
			continue
		ctx.update(("%s=%s\n" % [k, kv[k]]).to_utf8_buffer())
		n += 1
	var line: Dictionary = {"f": frame, "t": snappedf(game_t, 0.0001), "h": ctx.finish().hex_encode(), "n": n}
	if with_kv:
		if arg("raw", "") == "":  # long values (packed cell arrays) as a digest; --o111-raw keeps them
			for k: String in keys:
				var v: String = kv[k]
				if v.length() > 200:
					kv[k] = "md5:%s len:%d" % [v.md5_text(), v.length()]
		line["kv"] = kv
	_out.store_line(JSON.stringify(line))
	_out.flush()


static func snapshot(tree: SceneTree) -> Dictionary:
	var kv: Dictionary = {}
	var sc: Node = tree.current_scene
	# A save's gather. Not during boot/loading or a launch (SaveManager.save_game refuses those too).
	if sc != null and not tree.root.get_node("SaveManager").loading() and sc.get("launching") != true:
		tree.call_group("persist", "persist_save")
	var d: Dictionary = tree.root.get_node("GameState").to_dict()
	for w: String in WALL:
		kv["wall/" + w] = var_to_str(d.get(w))
		d.erase(w)
	flatten(d, "gs", kv)
	for k: String in kv.keys():  # unix stamps inside flags (achievement and album times): real time on purpose
		if k.ends_with("_unix") or (k.begins_with("gs/flags/achievements/") and not k.ends_with("#")):
			kv["wall/" + k.substr(3)] = kv[k]
			kv[k] = "(wall stamp)"  # the key still counts: which ones exist
	for g: String in LIVE_GROUPS:
		for n: Node in tree.get_nodes_in_group(g):
			live(n, kv)
	kv["live/scene"] = str(sc.scene_file_path) if sc else "-"
	var ld: Node = tree.root.get_node_or_null("Loader")
	if ld:
		kv["wall/loader"] = "stage %s active %s shown %s" % [ld.get("_stage"), ld.get("active"), ld.get("shown")]
	kv["live/groups"] = var_to_str(LIVE_GROUPS.map(func(g: String) -> int: return tree.get_node_count_in_group(g)))
	return kv


static func flatten(v: Variant, at: String, kv: Dictionary) -> void:
	if v is Dictionary:
		var d: Dictionary = v
		kv[at + "#"] = str(d.size())
		for k: Variant in d:
			flatten(d[k], "%s/%s" % [at, str(k)], kv)
	elif v is Array:
		var a: Array = v
		kv[at + "#"] = str(a.size())
		for i: int in a.size():
			flatten(a[i], "%s[%d]" % [at, i], kv)
	else:
		kv[at] = var_to_str(v)


## Node path with engine-made names ("@RigidBody3D@6920": a process-wide counter, so one extra node
## anywhere renames every later one) replaced by the node's index under its parent.
static func stable_path(n: Node) -> String:
	var parts: PackedStringArray = []
	var x: Node = n
	while x != null and x.get_parent() != null:
		var nm: String = str(x.name)
		parts.append("#%d" % x.get_index() if nm.begins_with("@") else nm)
		x = x.get_parent()
	parts.reverse()
	return "/".join(parts)


static func live(n: Node, kv: Dictionary) -> void:
	var at: String = "live/" + stable_path(n)
	if n is Node3D and (n as Node3D).is_inside_tree():
		kv[at + "/pos"] = var_to_str((n as Node3D).global_position)
	if n is CharacterBody3D:
		kv[at + "/velocity"] = var_to_str((n as CharacterBody3D).velocity)
	elif n is RigidBody3D:
		kv[at + "/linear_velocity"] = var_to_str((n as RigidBody3D).linear_velocity)
	for p: Dictionary in n.get_property_list():
		if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE):
			continue
		var t: int = int(p.type)
		if p.name in WALL_FIELDS:
			kv["wall/%s/%s" % [at.substr(5), p.name]] = var_to_str(n.get(p.name))
			continue
		if t in [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR3, TYPE_VECTOR3I, TYPE_VECTOR2, TYPE_VECTOR2I]:
			kv["%s/%s" % [at, p.name]] = var_to_str(n.get(p.name))
