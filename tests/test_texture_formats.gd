extends GutTest
## Pictures stored without loss must not be RGB8: the renderer has no such format and converts
## each one to RGBA8 on the main thread as it loads (1254 x 1254 album sheets, the ending stills).
## A picture without an alpha channel is re-saved as an RGBA PNG (docs/ASSET_SOURCES.md).

const FORMAT_AT: int = 48  # .ctex: 36 bytes of header, then data format, width, height, mipmaps


func _texture_imports(dir: String, out: PackedStringArray) -> void:
	for d: String in DirAccess.get_directories_at(dir):
		if not d.begins_with("."):
			_texture_imports(dir.path_join(d), out)
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".import"):
			out.append(dir.path_join(f))


func test_no_stored_picture_is_rgb8() -> void:
	var imports := PackedStringArray()
	_texture_imports("res://", imports)
	var seen: int = 0
	var bad := PackedStringArray()
	for path: String in imports:
		var cfg := ConfigFile.new()
		if cfg.load(path) != OK or str(cfg.get_value("remap", "importer", "")) != "texture":
			continue
		var ctex: String = str(cfg.get_value("remap", "path", ""))
		var f := FileAccess.open(ctex, FileAccess.READ) if ctex != "" else null
		if f == null:
			continue  # block-compressed for the GPU (path.s3tc / path.etc2): no conversion
		seen += 1
		f.seek(FORMAT_AT)
		if f.get_32() == Image.FORMAT_RGB8:
			bad.append(path.trim_suffix(".import"))
	assert_gt(seen, 20, "the scan found the imported pictures")
	assert_eq(bad, PackedStringArray(), "RGB8 pictures are converted while the game runs")


func test_the_named_pictures_load() -> void:
	for p: String in ["res://ui/juno_sleeves.png", "res://ui/old_world_records.png",
			"res://ui/pictures/ending_home.png", "res://ui/pictures/ending_before.png"]:
		assert_true(ResourceLoader.exists(p), p)
		assert_not_null(load(p) as Texture2D, p)
	assert_eq(load("res://ui/juno_sleeves.png").get_size(), Vector2(1254, 1254))
	assert_eq(load("res://ui/pictures/ending_home.png").get_size(), Vector2(1280, 510))
	assert_eq(load("res://ui/pictures/ending_before.png").get_size(), Vector2(1920, 1080))
