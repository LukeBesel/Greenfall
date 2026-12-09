extends GutTest
## [g4] SliceOrbit.persist_save builds GameState.orbit anew at every save. A key some other script
## writes into it (the rocket's place, a far base's Bot Bay) survives only if persist_save writes
## it itself or the key is in SliceOrbit.ROCKET_KEYS. "bot_bays" was in neither: a Bot Bay bought
## at a far base was forgotten at the next autosave.

const DIRS: Array[String] = ["res://scenes", "res://planet", "res://systems", "res://robots", "res://story", "res://automation",
	"res://plants", "res://ui", "res://player", "res://autoload", "res://fauna", "res://core"]


func _files(dir: String, out: Array[String]) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for s: String in d.get_directories():
		_files(dir.path_join(s), out)


func test_every_key_written_into_the_orbit_save_is_kept() -> void:
	var files: Array[String] = []
	for d: String in DIRS:
		_files(d, files)
	var re := RegEx.new()
	re.compile("GameState\\.orbit\\[\"([a-z_0-9]+)\"\\]\\s*=[^=]")
	var save_src: String = FileAccess.get_file_as_string("res://scenes/slice_orbit.gd")
	var body: String = save_src.substr(save_src.find("func persist_save()"))
	body = body.substr(0, body.find("GameState.orbit.merge(keep)"))
	var seen: int = 0
	for f: String in files:
		if f.ends_with("orbit_dev.gd"):
			continue
		for m: RegExMatch in re.search_all(FileAccess.get_file_as_string(f)):
			var k: String = m.get_string(1)
			seen += 1
			assert_true(k in SliceOrbit.ROCKET_KEYS or ("\"%s\":" % k) in body, "%s writes GameState.orbit[\"%s\"]: persist_save must keep it (ROCKET_KEYS)" % [f, k])
	assert_gt(seen, 3, "the scan finds the writers")


func test_a_far_bot_bay_is_a_kept_key() -> void:
	assert_true("bot_bays" in SliceOrbit.ROCKET_KEYS)
