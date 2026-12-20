extends GutTest
## C306 (Claude 2): copied save profiles round-trip under folders with spaces and non-ASCII names.
## Real SaveManager / CradleMode / ProfileSlots calls only; isolated roots under user://.
## tools/claude2/c306/matrix.sh runs this file again with XDG_DATA_HOME itself under such folders
## (native evidence for the user:// prefix), and copies a played tree between those runs with cp -a.

const Kit := preload("res://systems/claude2/c306/port_kit.gd")

var _keep: Array


func before_each() -> void:
	_keep = [SaveManager.dev_dir, SaveManager.profile_slot, SaveManager.slot, CradleMode.profile.duplicate(true), CradleMode.persist,
		CradleMode.path_override, GameState.to_dict(), GameState.reload_in_memory]
	CradleMode.path_override = ""
	CradleMode.persist = true
	ProfileSlots.dev_summaries = {}


func after_each() -> void:
	SaveManager.finish_write()
	SaveManager.dev_dir = _keep[0]
	SaveManager.profile_slot = _keep[1]
	SaveManager.slot = _keep[2]
	CradleMode.profile = _keep[3]
	CradleMode.persist = _keep[4]
	CradleMode.path_override = _keep[5]
	GameState.from_dict(_keep[6])
	GameState.reload_in_memory = _keep[7]
	SteamService.detach()


## A played-looking state: big and fractional money, flags with text, a district, an orbit block.
func _stage_state(tag: String) -> void:
	GameState.from_dict({})
	GameState.currencies["cubes"] = BigNum.new(3.25, 45)
	GameState.currencies["seeds"] = BigNum.new(1.5, 0)
	GameState.upgrades = {"scoop_width": 4}
	GameState.flags["c306_tag"] = tag
	GameState.flags["last_district"] = "Gr\u00fcne Wiese \U01F331"
	GameState.stats["time_played"] = 4321.75
	GameState.world["field"] = {"seed": 1, "radius": 2, "alive": "AQE=", "clean": "AA=="}
	GameState.orbit = {"c306": [1, 2.5, "x"]}


func _use_root(dev: String, profile: int) -> void:
	SaveManager.dev_dir = dev
	Kit.wipe(SaveManager.root_dir())
	SaveManager.set_profile(profile)
	SaveManager.slot = 0
	CradleMode.profile = CradleMode.default_profile()


## Writes profile `profile` under dev root `dev` through the production writers. Returns the
## canonical state that was saved (as loaded back once, so later loads compare like for like).
func _play_and_save(dev: String, profile: int, tag: String, pilot: String) -> String:
	_use_root(dev, profile)
	_stage_state(tag)
	CradleMode.profile["name"] = pilot
	assert_true(CradleMode.save_profile(), "profile written under %s" % dev)
	assert_true(SaveManager.save_game(false), "first save under %s" % dev)
	GameState.flags["c306_second"] = true
	assert_true(SaveManager.save_game(false), "second save (rotates .bak) under %s" % dev)
	return _load_canon(dev)


func _load_canon(dev: String) -> String:
	GameState.from_dict({})
	CradleMode.profile = {}
	assert_true(SaveManager.load_game(), "load_game under %s" % dev)
	CradleMode.load_profile()
	return Kit.canon(GameState.to_dict())


# --- Native: the user:// prefix itself ---------------------------------------------------------

func test_user_dir_resolves_and_round_trips() -> void:
	var ud: String = OS.get_user_data_dir()
	var want: String = OS.get_environment("C306_EXPECT")
	gut.p("[c306] user data dir: %s" % ud)
	if want != "":
		assert_true(ud.contains(want), "XDG root carried into OS.get_user_data_dir (%s)" % want)
	var g: String = ProjectSettings.globalize_path("user://saves_round/p1/slot_0.save")
	assert_eq(g, ud.path_join("saves_round/p1/slot_0.save"), "globalize keeps the bytes of the folder name")
	# (ProjectSettings.localize_path maps res:// only; a user data path stays absolute: nothing in the game localizes one.)


# --- Real profile cycle with each folder name as the save root --------------------------------

func test_full_cycle_under_each_folder_name() -> void:
	var names: Dictionary = Kit.corpus()
	var ok_count: int = 0
	for key: String in names:
		var dev: String = "c306_" + str(names[key]).validate_filename()  # as --save-dir= cleans it
		var pilot: String = "Zo\u00eb \U01F331 " + key
		var saved: String = _play_and_save(dev, 2, key, pilot)
		var root: String = SaveManager.root_dir()
		assert_true(GameState.flags.has("c306_second") and saved.contains("c306_second"), "%s: the second save is the one loaded" % key)
		assert_eq(str(GameState.flags.get("c306_tag")), key, "%s: tag back" % key)
		assert_eq(str(CradleMode.profile.get("name")), pilot, "%s: pilot name back" % key)
		assert_eq(SaveManager.read_profile_choice(), 2, "%s: profiles.cfg under the folder" % key)
		var m: Dictionary = Kit.manifest(root)
		for need: String in ["profiles.cfg", "p2/slot_0.save", "p2/slot_0.save.bak", "p2/profile.save"]:
			assert_true(m.has(need), "%s: %s on disk (%s)" % [key, need, str(m.keys())])
		assert_false(m.has("p2/slot_0.save.tmp"), "%s: no temp left" % key)
		var card: Dictionary = ProfileSlots.summary(2)
		assert_eq(str(card.get("name")), pilot, "%s: title card name" % key)
		assert_false(bool(card.get("empty", true)), "%s: card shows a played profile" % key)
		# Fallbacks work under the same folder: the newest file unreadable -> the .bak loads.
		var path: String = SaveManager.slot_path()
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string("not a save")
		f = null
		GameState.from_dict({})
		assert_true(SaveManager.load_game(), "%s: .bak fallback loads" % key)
		assert_false(GameState.flags.has("c306_second"), "%s: the save before it" % key)
		assert_true(FileAccess.file_exists(path + SaveManager.BROKEN_EXT), "%s: broken copy kept aside" % key)
		SaveManager.delete_save()
		assert_false(SaveManager.has_save(), "%s: erased" % key)
		assert_false(FileAccess.file_exists(path + SaveManager.BACKUP_EXT), "%s: erase removes the .bak too" % key)
		ok_count += 1
		Kit.wipe(root)
	assert_eq(ok_count, names.size(), "every folder name ran")
	gut.p("[c306] full cycle: %d/%d folder names" % [ok_count, names.size()])


# --- A played tree copied into each folder (player drags the save folder) ---------------------

func test_copied_tree_loads_identically_and_copies_back() -> void:
	var src_dev: String = "c306_plain"
	var saved: String = _play_and_save(src_dev, 3, "copy", "Ana")
	var src_root: String = SaveManager.root_dir()
	var src_m: Dictionary = Kit.manifest(src_root)
	var names: Dictionary = Kit.corpus()
	var checked: int = 0
	for key: String in names:
		var dev: String = "c306_copy_" + str(names[key]).validate_filename()
		SaveManager.dev_dir = dev
		var dst_root: String = SaveManager.root_dir()
		Kit.wipe(dst_root)
		assert_eq(Kit.copy_tree(src_root, dst_root), src_m.size(), "%s: every file copied" % key)
		assert_eq(Kit.manifest(dst_root), src_m, "%s: bytes identical after copy" % key)
		SaveManager.profile_slot = SaveManager.read_profile_choice()
		assert_eq(SaveManager.profile_slot, 3, "%s: the copied profiles.cfg picks profile 3" % key)
		assert_eq(_load_canon(dev), saved, "%s: semantic state identical after copy" % key)
		assert_eq(str(CradleMode.profile.get("name")), "Ana", "%s: profile name" % key)
		# Play on in the copy, then copy back over a fresh plain folder: the new save must win.
		GameState.flags["played_in_copy"] = key
		assert_true(SaveManager.save_game(false), "%s: save in the copy" % key)
		var after: String = _load_canon(dev)
		var back_dev: String = "c306_back"
		SaveManager.dev_dir = back_dev
		Kit.wipe(SaveManager.root_dir())
		Kit.copy_tree(dst_root, SaveManager.root_dir())
		SaveManager.profile_slot = SaveManager.read_profile_choice()
		assert_eq(_load_canon(back_dev), after, "%s: copied back, the copy's progress loads" % key)
		Kit.wipe(SaveManager.root_dir())
		Kit.wipe(dst_root)
		checked += 1
	SaveManager.dev_dir = src_dev
	Kit.wipe(src_root)
	assert_eq(checked, names.size())
	gut.p("[c306] copied tree: %d/%d folder names, %d files each" % [checked, names.size(), src_m.size()])


# --- Static entry points with absolute weird roots (old flat tree, demo tree, pre-profile) ----

func test_import_and_migration_under_absolute_folders() -> void:
	var base: String = ProjectSettings.globalize_path("user://c306_abs")
	var names: Dictionary = Kit.corpus()
	for key: String in names:
		var flat: String = base.path_join(str(names[key])).path_join("saves_" + key)
		var round_root: String = base.path_join(str(names[key])).path_join("saves_" + key + "_round")
		Kit.wipe(base.path_join(str(names[key])))
		# Pre-profile flat saves (directly in the root) + a profiles.cfg, as a 2024 install left them.
		DirAccess.make_dir_recursive_absolute(flat)
		assert_true(SaveManager.write_dict(flat.path_join("slot_0.save"), {"saved_unix": 5.0, "flags": {"m": key}}), key)
		DirAccess.make_dir_recursive_absolute(flat.path_join("p2"))
		assert_true(SaveManager.write_dict(flat.path_join("p2/slot_1.save"), {"saved_unix": 6.0, "flags": {"m": key + "2"}}), key)
		var cf := ConfigFile.new()
		cf.set_value("profiles", "current", 2)
		assert_eq(cf.save(flat.path_join(SaveManager.PROFILES_CFG)), OK, key)
		assert_eq(SaveManager.import_flat_tree(flat, round_root), 2, "%s: both flat saves imported" % key)
		assert_eq(str(SaveManager.read_save(round_root.path_join("p1/slot_0.save"))["flags"]["m"]), key, "%s: p1 content" % key)
		assert_eq(str(SaveManager.read_save(round_root.path_join("p2/slot_1.save"))["flags"]["m"]), key + "2", "%s: p2 content" % key)
		assert_true(FileAccess.file_exists(round_root.path_join(SaveManager.PROFILES_CFG)), "%s: profiles.cfg carried" % key)
		var marker: String = FileAccess.get_file_as_string(round_root.path_join(SaveManager.FLAT_IMPORT_MARKER))
		assert_true(marker.contains(flat), "%s: the marker names the source folder byte for byte" % key)
		assert_eq(SaveManager.import_flat_tree(flat, round_root), 0, "%s: once" % key)
		# The pre-profile move into p1 (the flat tree itself is never moved by import_flat_tree).
		assert_eq(SaveManager.migrate_to_profiles(flat), 1, "%s: pre-profile slot moves into p1" % key)
		assert_true(FileAccess.file_exists(flat.path_join("p1/slot_0.save")), key)
		# Demo tree import into the same weird parent.
		var demo: String = base.path_join(str(names[key])).path_join("demo_round")
		var full: String = base.path_join(str(names[key])).path_join("full_round")
		DirAccess.make_dir_recursive_absolute(demo.path_join("p1"))
		assert_true(SaveManager.write_dict(demo.path_join("p1/slot_0.save"), {"saved_unix": 7.0, "flags": {"m": "demo"}}), key)
		SaveManager.import_demo_tree(demo, full)
		assert_eq(str(SaveManager.read_save(full.path_join("p1/slot_0.save"))["flags"]["m"]), "demo", "%s: demo import" % key)
		assert_true(FileAccess.file_exists(full.path_join("p1/slot_0.save.demo_imported")), key)
		Kit.wipe(base.path_join(str(names[key])))
	Kit.wipe(base)


# --- NFC and NFD folder names are two folders here (Linux ext4 keeps bytes) --------------------

func test_nfc_and_nfd_twins_are_distinct_roots() -> void:
	var names: Dictionary = Kit.corpus()
	var a: String = "c306_" + str(names["nfc"])
	var b: String = "c306_" + str(names["nfd"])
	assert_ne(a, b, "different code points")
	var sa: String = _play_and_save(a, 1, "nfc", "nfc")
	var ra: String = SaveManager.root_dir()
	SaveManager.dev_dir = b
	assert_false(DirAccess.dir_exists_absolute(SaveManager.root_dir()), "the NFD twin does not alias the NFC folder on this file system")
	var sb: String = _play_and_save(b, 1, "nfd", "nfd")
	assert_ne(sa, sb)
	SaveManager.dev_dir = a
	assert_eq(_load_canon(a), sa, "the NFC root is untouched by the NFD root's saves")
	Kit.wipe(ra)
	SaveManager.dev_dir = b
	Kit.wipe(SaveManager.root_dir())


# --- What a copied save carries that is tied to the old folder --------------------------------

func test_saves_hold_no_absolute_path_except_album_photos() -> void:
	_play_and_save("c306_album", 1, "album", "Ana")
	var album := PhotoAlbum.new()
	var shot: String = ProjectSettings.globalize_path("user://screenshots/greenfall_c306.png")  # what photo_mode emits
	DirAccess.make_dir_recursive_absolute(shot.get_base_dir())
	var img := Image.create(32, 18, false, Image.FORMAT_RGB8)
	img.fill(Color(0.3, 0.6, 0.3))
	assert_eq(img.save_png(shot), OK)
	var rec: Dictionary = album.add_photo(shot)
	for id: int in album._tasks:
		WorkerThreadPool.wait_for_task_completion(id)
	album._tasks.clear()
	assert_true(SaveManager.save_game(false))
	var d: Dictionary = SaveManager.read_save(SaveManager.slot_path())
	var abs_found: Array = Kit.absolute_strings(d)
	gut.p("[c306] absolute paths in a save: %s" % str(abs_found))
	assert_eq(abs_found.size(), 1, "exactly one absolute path is stored")
	assert_eq(str(abs_found[0][0]) if not abs_found.is_empty() else "", "/flags/album/photos/0/src", "it is the album photo source")
	assert_true(str(rec["src"]).begins_with(OS.get_user_data_dir()), "REPRODUCES: the OS user folder (home path, user name) is written into the save")
	assert_true(str(rec["thumb"]).begins_with("user://"), "the thumbnail path is portable")
	assert_true(str(rec["thumb"]).contains(SaveManager.root_dir().trim_prefix("user://")), "but it names this save root and profile folder")
	# After the save tree is copied elsewhere (another machine / user / folder), the source is gone.
	var moved_src: String = str(rec["src"]).replace(OS.get_user_data_dir(), "/elsewhere/other user/Greenfall")
	assert_null(PhotoAlbum.load_texture(moved_src), "the full photo does not load from a moved tree")
	assert_not_null(PhotoAlbum.load_texture(str(rec["thumb"])), "the thumbnail does in place")
	album.free()
	DirAccess.remove_absolute(shot)
	Kit.wipe(SaveManager.root_dir())
