class_name SafeCfg
## Small settings files (settings.cfg, profiles.cfg, renderer_override.cfg) written so that a kill, a full
## disk or a power cut never leaves the player without them. ConfigFile.save opens the file itself and
## empties it first: a stop there left a cut or empty file, which reads as "no settings yet", so every
## key, volume and language went back to the start, or another profile opened as if the game were gone.
## Now: written as .tmp, read back, the file before it kept as .bak, then renamed.

const TMP: String = ".tmp"


## `last`: [section, key] of the value written last. A file without it was cut off.
static func save_cfg(cfg: ConfigFile, path: String, last: Array) -> bool:
	var tmp := path + TMP
	var text := cfg.encode_to_text()
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:  # a full disk: close() reports nothing
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path) and not SaveManager.spare_kept(path) and read_whole(path, last) != null:
		DirAccess.remove_absolute(path + SaveManager.BACKUP_EXT)
		DirAccess.rename_absolute(path, path + SaveManager.BACKUP_EXT)
	return DirAccess.rename_absolute(tmp, path) == OK


## The newest whole copy; else what can still be read of the file itself (a very old or hand-made one
## without `last`); null when there is nothing.
static func load_cfg(path: String, last: Array) -> ConfigFile:
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + TMP):
		return null  # a player who deletes the file wants to start over
	for ext: String in ["", TMP, SaveManager.BACKUP_EXT]:
		var cfg := read_whole(path + ext, last)
		if cfg != null:
			if ext != "":
				push_warning("[settings] %s could not be used: %s was read" % [path.get_file(), (path + ext).get_file()])
			return cfg
	return read_whole(path, [])


static func read_whole(path: String, last: Array) -> ConfigFile:
	if not FileAccess.file_exists(path):
		return null
	var text := FileAccess.get_file_as_bytes(path)
	if text.is_empty() or text.has(0):  # a power cut leaves an empty file, or one of zeros
		return null
	var cfg := ConfigFile.new()
	if cfg.parse(text.get_string_from_utf8()) != OK or cfg.get_sections().is_empty():
		return null
	return cfg if last.is_empty() or cfg.has_section_key(last[0], last[1]) else null


static func remove(path: String) -> void:
	for ext: String in ["", TMP, SaveManager.BACKUP_EXT]:
		if FileAccess.file_exists(path + ext):
			DirAccess.remove_absolute(path + ext)
