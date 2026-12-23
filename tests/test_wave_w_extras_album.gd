extends GutTest
## The Album counted every picture taken in photo mode ("PHOTOS  ·  20") but showed only the newest
## twelve, so the older ones could not be opened from any screen.

var _flags: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	GameState.flags = {}


func after_each() -> void:
	GameState.flags = _flags


## The picture buttons in the Album (without a file they carry the word instead of the picture).
func _pictures(panel: ExtrasPanel) -> Array[Button]:
	var out: Array[Button] = []
	for b: Node in panel._body.find_children("*", "Button", true, false):
		if (b as Button).text == tr("Photo"):
			out.append(b)
	return out


func test_every_picture_the_album_keeps_can_be_opened() -> void:
	var photos: Array = PhotoAlbum.st()["photos"]
	for i: int in PhotoAlbum.MAX_PHOTOS:
		photos.append({"src": "", "thumb": "", "unix": 1000.0 + i})
	var panel := ExtrasPanel.new()
	add_child_autofree(panel)
	panel.tab = "album"
	panel._rebuild()
	var shown := _pictures(panel)
	assert_eq(shown.size(), photos.size(), "as many pictures as the heading counts")
	shown[0].pressed.emit()
	assert_eq(panel._album_photo, photos.size() - 1, "the newest stands first")
	_pictures(panel)[-1].pressed.emit()
	assert_eq(panel._album_photo, 0, "and the oldest opens too")


func test_an_empty_album_shows_no_picture() -> void:
	var panel := ExtrasPanel.new()
	add_child_autofree(panel)
	panel.tab = "album"
	panel._rebuild()
	assert_eq(_pictures(panel).size(), 0)
