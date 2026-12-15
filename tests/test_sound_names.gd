extends GutTest
## [GF-125] Every sound the code asks for by name is one Audio can play. An unknown name plays
## nothing and says nothing (Juno's upgrade button called "upgrade", which was never a sound, so
## buying a Juno upgrade was silent). Scans the game's scripts for Audio.play*("name", ...).

const DIRS: Array[String] = ["res://ui", "res://story", "res://systems", "res://planet", "res://automation",
	"res://player", "res://robots", "res://scenes", "res://fauna", "res://plants", "res://audio", "res://autoload"]
## Played only behind Audio.has_sound() (optional on purpose).
const OPTIONAL: Array[String] = ["zap"]


func _scripts(dir: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for sub: String in d.get_directories():
		_scripts(dir.path_join(sub), out)


func test_every_named_sound_exists() -> void:
	StorySfx.ensure()  # sounds made on first use by their own builders
	FaunaSounds.ensure()
	var files: Array[String] = []
	for dir: String in DIRS:
		_scripts(dir, files)
	var re := RegEx.create_from_string("Audio\\.play(?:_turn|_at|_turn_at|_turn_now)?\\(\"([a-z0-9_]+)\"")
	var missing: Dictionary = {}
	for f: String in files:
		var text := FileAccess.get_file_as_string(f)
		for m: RegExMatch in re.search_all(text):
			var s := m.get_string(1)
			if not Audio.has_sound(s) and not s in OPTIONAL:
				missing[s] = f
	for s: String in missing:
		print("[sound-names] missing %s in %s" % [s, missing[s]])
	assert_eq(missing.size(), 0, "sounds asked for by name that Audio cannot play")
