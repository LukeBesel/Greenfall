extends GutTest
## A sculpted animal's colours are in its skin (FaunaModels.dress, still or painted), no longer in its
## vertices: a scene that draws the bare mesh shows it white. Every script that takes a mesh dresses it.

const DIRS: Array[String] = ["res://planet", "res://story", "res://systems", "res://ui", "res://scenes"]
const BARE: Array[String] = ["longback"]  # not sculpted: still coloured by its vertices


func test_every_scene_dresses_its_animals() -> void:
	var takes := RegEx.create_from_string("FaunaModels\\.mesh\\((.*)")
	var seen: int = 0
	for dir: String in DIRS:
		for path: String in _scripts(dir):
			var text: String = FileAccess.get_file_as_string(path)
			var taken: int = 0
			for m: RegExMatch in takes.search_all(text):
				var bare: bool = BARE.any(func(id: String) -> bool: return m.get_string(1).begins_with("\"%s\"" % id))
				taken += 0 if bare else 1
			if taken == 0:
				continue
			seen += 1
			var dressed: bool = ["dress(", "still(", "painted("].any(func(f: String) -> bool: return text.contains("FaunaModels." + f))
			assert_true(dressed, path + " draws an animal without its skin (docs/art/FAUNA.md, Sculpted)")
	assert_gt(seen, 5, "the scripts were found")


func _scripts(dir: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			out.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		out.append_array(_scripts(dir.path_join(d)))
	return out
