extends RefCounted
## C306–C310 (Claude 2): save-folder portability harness. Test-only, never loaded by the game.
## Pure file-tree helpers (manifest, copy, wipe, canonical snapshot) plus the folder-name corpus.
## All production behaviour is exercised through the real SaveManager / CradleMode / ProfileSlots.

## Folder names a player's data path or a copied profile folder can carry (Linux-legal).
## "nfd" is the decomposed twin of "nfc" (the form macOS HFS+ hands back).
static func corpus() -> Dictionary:
	return {
		"space": "with space",
		"edges": " lead and trail ",
		"nfc": "Gr\u00fcne Wiese",
		"nfd": "Gru\u0308ne Wiese",
		"cjk": "\u65e5\u672c\u8a9e \u30d5\u30a9\u30eb\u30c0",
		"emoji": "\U01F331 Sprout \U01F468\u200D\U01F469\u200D\U01F467",
		"mixed": "\u03a9\u03bc\u03ad\u03b3\u03b1-\u041f\u0440\u0438\u0432\u0435\u0442-\u05e2\u05d1\u05e8\u05d9\u05ea",
		"punct": "a'b$HOME%PATH%;#&()[]{}~`!@^+=,",
		"format": "%s {name} [b]",
		"dot": ".hidden dir",
		"long": "\u00dc".repeat(110),  # 220 UTF-8 bytes; with "saves_c306_" and "_round" 237, under ext4's 255
	}


## Every file under `root`, relative path -> sha256 hex of its bytes (sorted keys).
static func manifest(root: String) -> Dictionary:
	var out: Dictionary = {}
	_walk(root, "", out)
	var keys: Array = out.keys()
	keys.sort()
	var sorted: Dictionary = {}
	for k: Variant in keys:
		sorted[k] = out[k]
	return sorted


static func _walk(root: String, rel: String, out: Dictionary) -> void:
	var here: String = root if rel == "" else root.path_join(rel)
	if not DirAccess.dir_exists_absolute(here):
		return
	for f: String in DirAccess.get_files_at(here):
		var p: String = here.path_join(f)
		var ctx := HashingContext.new()
		ctx.start(HashingContext.HASH_SHA256)
		ctx.update(FileAccess.get_file_as_bytes(p))
		out[(f if rel == "" else rel.path_join(f))] = ctx.finish().hex_encode()
	for d: String in DirAccess.get_directories_at(here):
		_walk(root, d if rel == "" else rel.path_join(d), out)


## Copies `src` into `dst` file by file (what a player dragging the folder does). Returns files copied.
static func copy_tree(src: String, dst: String) -> int:
	if not DirAccess.dir_exists_absolute(src):
		return 0
	DirAccess.make_dir_recursive_absolute(dst)
	var n: int = 0
	for f: String in DirAccess.get_files_at(src):
		if DirAccess.copy_absolute(src.path_join(f), dst.path_join(f)) == OK:
			n += 1
	for d: String in DirAccess.get_directories_at(src):
		n += copy_tree(src.path_join(d), dst.path_join(d))
	return n


static func wipe(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for sub: String in DirAccess.get_directories_at(dir):
		wipe(dir.path_join(sub))
	for f: String in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


## Canonical text of a save dict without the wall-clock stamps (sorted keys, JSON numbers).
static func canon(d: Dictionary, drop: Array = ["saved_unix"]) -> String:
	var c: Dictionary = JSON.parse_string(JSON.stringify(d))
	for k: Variant in drop:
		c.erase(k)
	return JSON.stringify(c, "", true)


## Every absolute OS path string inside a save dict (anything that starts with "/" or "X:\" or "X:/").
static func absolute_strings(v: Variant, at: String = "", out: Array = []) -> Array:
	if v is Dictionary:
		for k: Variant in v:
			absolute_strings(v[k], at + "/" + str(k), out)
	elif v is Array:
		for i: int in (v as Array).size():
			absolute_strings(v[i], at + "/" + str(i), out)
	elif v is String:
		var s: String = v
		if s.begins_with("/") or (s.length() > 2 and s[1] == ":" and (s[2] == "\\" or s[2] == "/")):
			out.append([at, s])
	return out
