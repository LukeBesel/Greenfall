extends GutTest
## The Album counted every picture taken in photo mode ("PHOTOS  ·  20") but showed only the newest
## twelve, so the older ones could not be opened from any screen. Now it lists them all: the newest
## twelve small pictures are read at once, the others a few each frame, and of the full-size ones
## only the one on show stays in memory.

const DIR: String = "user://test_wave_w_extras_album"

var _flags: Dictionary
var _files: Array[String] = []


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}
	DirAccess.make_dir_recursive_absolute(DIR)


func after_each() -> void:
	GameState.flags = _flags
	for path: String in _files:
		DirAccess.remove_absolute(path)
	_files.clear()
	DirAccess.remove_absolute(DIR)


## A real little picture file, taken away again after the test.
func _file(file: String) -> String:
	var path := DIR.path_join(file)
	var img := Image.create(16, 9, false, Image.FORMAT_RGB8)
	img.fill(Color.SEA_GREEN)
	assert_eq(img.save_jpg(path, 0.8), OK, path)
	_files.append(path)
	return path


func _add(thumb: String, src: String = "") -> void:
	(PhotoAlbum.st()["photos"] as Array).append({"src": src, "thumb": thumb, "unix": 1000.0})


func _album() -> ExtrasPanel:
	var panel := ExtrasPanel.new()
	add_child_autofree(panel)
	panel.tab = "album"
	panel._rebuild()
	return panel


## The Album's picture buttons, the newest first.
func _pictures(panel: ExtrasPanel) -> Array[Button]:
	var out: Array[Button] = []
	for b: Node in panel._body.find_children("*", "GridContainer", true, false)[0].get_children():
		out.append(b as Button)
	return out


## How many buttons show their picture; one that does has no word on it.
func _filled(panel: ExtrasPanel) -> int:
	var n: int = 0
	for b: Button in _pictures(panel):
		assert_eq(b.text, "" if b.icon else tr("Photo"))
		n += 1 if b.icon else 0
	return n


## Twelve new pictures, six older ones and the oldest, whose file is gone.
func _nineteen() -> void:
	_add(DIR.path_join("missing.jpg"))
	for i: int in 6:
		_add(_file("old_%d.jpg" % i))
	var newest := _file("new.jpg")
	for i: int in 12:
		_add(newest)


func test_every_picture_the_album_keeps_can_be_opened() -> void:
	for i: int in PhotoAlbum.MAX_PHOTOS:
		_add("")
	var panel := _album()
	var shown := _pictures(panel)
	assert_eq(shown.size(), PhotoAlbum.MAX_PHOTOS, "as many pictures as the heading counts")
	shown[0].pressed.emit()
	assert_eq(panel._album_photo, PhotoAlbum.MAX_PHOTOS - 1, "the newest stands first")
	_pictures(panel)[-1].pressed.emit()
	assert_eq(panel._album_photo, 0, "and the oldest opens too")


func test_an_empty_album_shows_no_picture() -> void:
	var panel := _album()
	assert_eq(_pictures(panel).size(), 0)
	assert_false(panel.is_processing())


func test_the_older_pictures_follow_a_few_each_frame() -> void:
	_nineteen()
	var panel := _album()
	assert_eq(_filled(panel), 12, "the newest at once")
	assert_true(panel.is_processing())
	panel._process(0.0)
	assert_eq(_filled(panel), 16)
	panel._process(0.0)
	assert_eq(_filled(panel), 18, "all but the one without a file")
	assert_false(panel.is_processing(), "nothing left to read")
	panel._rebuild()
	assert_eq(_filled(panel), 18, "what was read is there at once after a choice")


func test_the_queue_skips_a_freed_button_and_ends_with_the_page() -> void:
	_nineteen()
	var panel := _album()
	_pictures(panel)[12].free()
	panel._process(0.0)
	assert_eq(_filled(panel), 16, "four others")
	panel.tab = "nursery"
	panel._rebuild()
	assert_eq(panel._thumbs_due.size(), 0, "another tab")
	panel = _album()
	assert_gt(panel._thumbs_due.size(), 0)
	panel.is_open = true
	panel.close_panel()
	assert_eq(panel._thumbs_due.size(), 0, "closed")


func test_only_the_photo_on_show_stays_in_memory_in_full_size() -> void:
	var a := _file("full_a.jpg")
	var b := _file("full_b.jpg")
	_add("", a)
	_add("", b)
	var panel := _album()
	_pictures(panel)[1].pressed.emit()
	assert_true(panel._tex_cache.has("photo/" + a))
	_pictures(panel)[0].pressed.emit()
	assert_true(panel._tex_cache.has("photo/" + b))
	assert_false(panel._tex_cache.has("photo/" + a), "the last one is gone")
	_pictures(panel)[1].pressed.emit()
	assert_true(panel._tex_cache.has("photo/" + a), "and is read again when it is chosen again")
	assert_false(panel._tex_cache.has("photo/" + b))


func test_choosing_an_old_photo_keeps_the_place_in_the_list() -> void:
	for i: int in PhotoAlbum.MAX_PHOTOS:
		_add("")
	var panel := _album()
	panel._root.visible = true
	await _frames(3)
	panel._album_col.scroll_vertical = 900
	assert_eq(panel._album_col.scroll_vertical, 900, "a list long enough to scroll")
	_pictures(panel)[32].pressed.emit()
	await _frames(4)
	assert_eq(panel._album_photo, PhotoAlbum.MAX_PHOTOS - 33)
	assert_eq(panel._album_col.scroll_vertical, 900)


func _frames(n: int) -> void:
	for i: int in n:
		await get_tree().process_frame
