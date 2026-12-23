class_name AreaSounds
extends RefCounted
## Recorded sounds that belong to one part of the game (a chapter, a planet's weather, the landmarks):
## one file per area, data/sounds/<area>.json, so many hands can add sounds without editing one table.
##   {"sounds": {"tw_lost_bell": ["tw_lost/tw_lost_bell_1.ogg", ...]}, "loops": ["tw_lost_under"], "gain_db": -8.0}
## Paths are under audio/sfx/. Made by tools/build_area_sounds.py from tools/sounds/<area>.py; sources
## and licences: docs/sounds/<area>.md. A sound is loaded when it is first asked for, not at the start:
## most of them belong to a planet the player is not on.

const DIR: String = "res://data/sounds"
const FILES: String = "res://audio/sfx/"

static var _table: Dictionary = {}  # sound -> {"files": Array, "loop": bool}
static var _read: bool = false


static func table() -> Dictionary:
	if _read:
		return _table
	_read = true
	for file: String in DirAccess.get_files_at(DIR):
		if file.get_extension() != "json":
			continue
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR.path_join(file)))
		var loops: Array = data.get("loops", [])
		for sound: String in data.get("sounds", {}):
			_table[sound] = {"files": data["sounds"][sound], "loop": sound in loops, "gain_db": float(data.get("gain_db", 0.0))}
	return _table


static func has(sound: String) -> bool:
	return table().has(sound)


## dB on a one-shot in play: an area's files are mastered for a film, a small action wants less.
static func gain_db(sound: String, tag: String) -> float:
	return float(_table[sound]["gain_db"]) if tag != "film" and has(sound) else 0.0


static func is_loop(sound: String) -> bool:
	return has(sound) and bool(_table[sound]["loop"])


## The takes of `sound`, loaded now. A loop runs on without a gap.
static func streams(sound: String) -> Array:
	var out: Array = []
	if not has(sound):
		return out
	for file: String in _table[sound]["files"]:
		var stream: AudioStreamOggVorbis = load(FILES + file)
		if stream == null:
			push_error("[audio] %s is missing (%s)" % [file, sound])
			continue
		stream.loop = bool(_table[sound]["loop"])
		out.append(stream)
	return out
