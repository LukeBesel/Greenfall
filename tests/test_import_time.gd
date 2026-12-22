extends GutTest
## A fresh copy of the project imports every texture once. 18 textures with "high quality" (BC7 / ASTC)
## made that 615 s instead of 52 s on an M5, with no difference in the picture (22 Dec 2026).


func test_no_texture_uses_the_slow_compression() -> void:
	var slow: Array[String] = []
	for root: String in ["res://art", "res://assets", "res://ui"]:
		_scan(root, slow)
	assert_eq(slow, [] as Array[String], "set compress/high_quality=false in these .import files")


func _scan(dir: String, slow: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".import") and FileAccess.get_file_as_string(dir.path_join(f)).contains("compress/high_quality=true"):
			slow.append(dir.path_join(f))
	for d: String in DirAccess.get_directories_at(dir):
		_scan(dir.path_join(d), slow)
