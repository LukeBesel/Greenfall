extends GutTest
## A save copied into another profile (album too) shows and trims its own pictures.

var _keep: Array = []


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, SaveManager.enabled, CradleMode.persist, CradleMode.profile, CradleMode.path_override]
	SaveManager.dev_dir = "profile_echo_test"
	SaveManager.profile_slot = 1
	SaveManager.slot = 0
	SaveManager.enabled = true
	SaveManager.damage_notice = ""
	CradleMode.path_override = ""
	CradleMode.persist = true
	CradleMode.recovered_notice = ""
	DirAccess.make_dir_recursive_absolute(SaveManager.save_dir())


func after_each() -> void:
	SaveManager.remove_tree(SaveManager.root_dir())
	SaveManager.damage_notice = ""
	CradleMode.recovered_notice = ""
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	SaveManager.enabled = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.profile = _keep[5]
	CradleMode.path_override = _keep[6]
	GameState.new_game()


## A copied save named the first profile's pictures: they changed or went with that profile, and a full
## list deleted the first profile's own thumbnails.
func test_a_copied_save_uses_its_own_album() -> void:
	CradleMode.profile = CradleMode.default_profile()
	var img := Image.create(16, 9, false, Image.FORMAT_RGB8)
	img.fill_rect(Rect2i(0, 0, 8, 9), Color.RED)
	var first := PhotoAlbum.dir()
	DirAccess.make_dir_recursive_absolute(first)
	for f: String in ["h0_before.jpg", "photo_a.jpg", "photo_only_there.jpg"]:
		img.save_jpg(first.path_join(f))
	PhotoAlbum.entry(0)["before"] = first.path_join("h0_before.jpg")
	PhotoAlbum.st()["photos"] = [{"src": "", "thumb": first.path_join("photo_only_there.jpg"), "unix": 1.0}, {"src": "", "thumb": first.path_join("photo_a.jpg"), "unix": 2.0}]
	SaveManager.profile_slot = 2
	var second := PhotoAlbum.dir()
	DirAccess.make_dir_recursive_absolute(second)
	for f: String in ["h0_before.jpg", "photo_a.jpg"]:
		DirAccess.copy_absolute(first.path_join(f), second.path_join(f))
	var album: PhotoAlbum = autofree(PhotoAlbum.new())
	album.setup(autofree(Node.new()))
	assert_eq(str(PhotoAlbum.entry(0)["before"]), second.path_join("h0_before.jpg"))
	assert_eq(str(PhotoAlbum.st()["photos"][1]["thumb"]), second.path_join("photo_a.jpg"))
	for i: int in PhotoAlbum.MAX_PHOTOS:
		(PhotoAlbum.st()["photos"] as Array).append({"src": "", "thumb": "", "unix": 3.0})
	album.add_photo(second.path_join("h0_before.jpg"))
	assert_true(FileAccess.file_exists(first.path_join("photo_only_there.jpg")), "the first profile keeps its pictures")
	assert_false(FileAccess.file_exists(second.path_join("photo_a.jpg")), "its own oldest one makes room")
	SaveManager.remove_tree(SaveManager.profile_dir(1))
	assert_not_null(PhotoAlbum.load_texture(str(PhotoAlbum.entry(0)["before"]), true))
	album._finish()
