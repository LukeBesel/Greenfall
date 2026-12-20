extends GutTest
## O170 (docs/opus/O170.md): world identity collisions after recreating two profiles that use
## identical seeds. Real calls throughout: SaveManager.set_profile / delete_profile / delete_save /
## write_dict / read_world / slot_path / has_save, CradleMode.reload_for_profile / reset_all /
## _add_world / save_profile / read_continue_save / _next_slot, ProfileSlots.read_profile /
## summary, RemoteProgress.snapshot, SteamCloud.cloud_name, PhotoAlbum.dir. Files live in the
## isolated user:// of the run (the test refuses to run outside an XDG_DATA_HOME sandbox).
##
## World identity in a profile is (index, seed, slot, type). Every fresh profile draws the same
## seeds (WorldGen.seed_for(index, starseeds_total = 0)) and the same slots, so two profiles, or a
## profile recreated in place, produce byte-for-byte equal world records. Anything keyed by that
## identity without the profile folder collides.

var _keep := {}


func _sandboxed() -> bool:
	return OS.get_environment("XDG_DATA_HOME").contains("/xdg/") and OS.get_user_data_dir().begins_with(OS.get_environment("XDG_DATA_HOME"))


func _rm_tree(p: String) -> void:
	if not DirAccess.dir_exists_absolute(p):
		return
	for d: String in DirAccess.get_directories_at(p):
		_rm_tree(p.path_join(d))
	for f: String in DirAccess.get_files_at(p):
		DirAccess.remove_absolute(p.path_join(f))
	DirAccess.remove_absolute(p)


func before_each() -> void:
	_keep = {"pslot": SaveManager.profile_slot, "slot": SaveManager.slot, "persist": CradleMode.persist,
		"profile": CradleMode.profile.duplicate(true), "override": CradleMode.path_override, "flags": GameState.flags.duplicate(true)}
	if not _sandboxed():
		return
	for n: int in [1, 2]:
		_rm_tree(SaveManager.profile_dir(n))
	CradleMode.persist = true
	CradleMode.path_override = ""
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


func after_each() -> void:
	SaveManager.profile_slot = _keep["pslot"]
	SaveManager.slot = _keep["slot"]
	CradleMode.persist = _keep["persist"]
	CradleMode.profile = _keep["profile"]
	CradleMode.path_override = _keep["override"]
	GameState.flags = _keep["flags"]
	RemoteProgress._snaps.clear()
	RemoteProgress._gains.clear()


## A minimal well-formed world save with a marker the test can tell apart.
func _world_save(marker: String) -> Dictionary:
	return {"version": float(SaveManager.SAVE_VERSION) if "SAVE_VERSION" in SaveManager else 7.0, "flags": {"o170": marker},
		"currencies": {}, "upgrades": {}, "stats": {}, "saved_unix": Time.get_unix_time_from_system(), "current_hub": 0.0}


## Profile n made the way the title's New Game does, with a second world (as the first flight
## adds), both worlds saved with markers "<tag>:w0" and "<tag>:w1".
func _make(n: int, tag: String) -> Array:
	SaveManager.set_profile(n)
	CradleMode.reload_for_profile()
	assert_true(CradleMode.reset_all("Pilot %d" % n), "reset_all p%d" % n)
	var w1: Dictionary = CradleMode._add_world()
	assert_true(CradleMode.save_profile())
	var ws: Array = CradleMode.worlds()
	for i: int in ws.size():
		assert_true(SaveManager.write_dict(SaveManager.slot_path(int(ws[i]["slot"])), _world_save("%s:w%d" % [tag, i])))
	return ws.map(func(w: Dictionary) -> Array: return [int(w["index"]), int(w["seed"]), int(w["slot"]), str(w.get("type", ""))])


func _marker(slot: int) -> String:
	return str(SaveManager.read_world(SaveManager.slot_path(slot)).get("flags", {}).get("o170", ""))


func _files(n: int) -> Dictionary:
	var out := {}
	var root: String = SaveManager.profile_dir(n)
	var stack: Array[String] = [root]
	while not stack.is_empty():
		var d: String = stack.pop_back()
		for f: String in DirAccess.get_files_at(d):
			out[d.path_join(f).trim_prefix(root)] = FileAccess.get_md5(d.path_join(f))
		for s: String in DirAccess.get_directories_at(d):
			stack.append(d.path_join(s))
	return out


func test_two_fresh_profiles_have_colliding_world_identities_but_scoped_reads() -> void:
	if not _sandboxed():
		pending("needs an isolated XDG_DATA_HOME")
		return
	var a := _make(1, "A")
	var b := _make(2, "B")
	gut.p("[o170] p1 worlds (index, seed, slot, type) %s; p2 %s" % [str(a), str(b)])
	assert_eq(a, b, "fresh profiles draw identical world identities (the collision under audit)")
	# Switch back and forth in one process: every read must come from the profile's own folder.
	for n: int in [1, 2, 1, 2]:
		SaveManager.set_profile(n)
		CradleMode.reload_for_profile()
		var tag: String = "A" if n == 1 else "B"
		assert_eq(_marker(int(CradleMode.worlds()[0]["slot"])), tag + ":w0", "p%d slot of world 0 reads its own save" % n)
		assert_eq(str(CradleMode.read_continue_save().get("flags", {}).get("o170", "")), tag + ":w0", "p%d Continue" % n)
		assert_eq(str(ProfileSlots.read_profile(n).get("name", "")), "Pilot %d" % n)
		var w1: Dictionary = CradleMode.worlds()[1]
		RemoteProgress.snapshot(w1)  # the telescope's read of the parked world
		var c: Variant = RemoteProgress._snaps.get(int(w1["slot"]))
		assert_true(c is Dictionary and str((c as Dictionary)["path"]).contains("/p%d/" % n), "p%d parked snapshot cached from its own folder" % n)
	assert_ne(SteamCloud.cloud_name(SaveManager.profile_dir(1).path_join("slot_0.save")), SteamCloud.cloud_name(SaveManager.profile_dir(2).path_join("slot_0.save")), "cloud names carry the profile")


func test_recreating_one_profile_leaves_the_other_untouched_and_reuses_no_orphan() -> void:
	if not _sandboxed():
		pending("needs an isolated XDG_DATA_HOME")
		return
	_make(1, "A")
	var b_old := _make(2, "B")
	SaveManager.set_profile(1)
	var p1_before := _files(1)
	# Recreate p2 in place after a kill between reset_all's first profile write and its slot
	# deletes: the first step of reset_all replayed (fresh profile written), nothing else.
	SaveManager.set_profile(2)
	CradleMode.reload_for_profile()
	var old_slots: Array[String] = []
	for w: Dictionary in CradleMode.worlds():
		old_slots.append(SaveManager.slot_path(int(w["slot"])))
	var fresh: Dictionary = CradleMode._fresh_profile()
	fresh["name"] = "Pilot 2"
	assert_true(SaveManager.write_dict(CradleMode.profile_path(), fresh))
	CradleMode.reload_for_profile()
	var w0: Dictionary = CradleMode.worlds()[0]
	gut.p("[o170] p2 recreated, killed before the deletes: world 0 slot %d seed %d (erased campaign %s)" % [int(w0["slot"]), int(w0["seed"]), str(b_old)])
	assert_eq(int(w0["seed"]), int(b_old[0][1]), "same seed as the erased campaign")
	assert_eq(str(CradleMode.read_continue_save().get("flags", {}).get("o170", "")), "", "Continue never resumes the erased campaign's world")
	var nxt: int = CradleMode._next_slot()
	for sp: String in old_slots:
		assert_ne(SaveManager.slot_path(nxt), sp, "the next world never takes an orphan slot of the erased campaign")
		assert_ne(SaveManager.slot_path(int(w0["slot"])), sp, "the new world 0 never points at an orphan")
	# The player then starts New Game again: reset_all erases only the worlds the profile lists, so the
	# killed reset's orphans stay on disk (observation: not loaded, but never cleaned up either).
	assert_true(CradleMode.reset_all("Pilot 2"))
	var left := 0
	for sp: String in old_slots:
		if FileAccess.file_exists(sp):
			left += 1
	var w0b: Dictionary = CradleMode.worlds()[0]
	gut.p("[o170] after a later New Game: %d of %d orphan slot files of the erased campaign still on disk; world 0 now slot %d" % [left, old_slots.size(), int(w0b["slot"])])
	assert_eq(str(CradleMode.read_continue_save().get("flags", {}).get("o170", "")), "", "still never resumed")
	SaveManager.set_profile(1)
	assert_eq(_files(1), p1_before, "p1 byte-identical through p2's recreation")


## The finding: a deleted (or New-Game-erased) profile's album pictures stay on disk at the same
## per-profile, per-slot paths, which the recreated profile's identical worlds then use.
func test_deleting_a_profile_erases_its_album() -> void:
	if not _sandboxed():
		pending("needs an isolated XDG_DATA_HOME")
		return
	_make(2, "B")
	SaveManager.slot = int(CradleMode.worlds()[0]["slot"])
	var shot: String = PhotoAlbum.dir().path_join("h0_before.jpg")
	DirAccess.make_dir_recursive_absolute(PhotoAlbum.dir())
	var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
	img.fill(Color.RED)
	assert_eq(img.save_jpg(shot), OK)
	SaveManager.delete_profile(2)
	gut.p("[o170] after delete_profile(2): %s exists %s; files left in p2: %s" % [shot, str(FileAccess.file_exists(shot)), str(_files(2).keys())])
	assert_false(FileAccess.file_exists(shot), "delete_profile erases the profile's album")
	_make(2, "B2")
	SaveManager.slot = int(CradleMode.worlds()[0]["slot"])
	assert_true(DirAccess.get_files_at(PhotoAlbum.dir()).is_empty() if DirAccess.dir_exists_absolute(PhotoAlbum.dir()) else true,
		"the recreated profile's world 0 starts with an empty album folder")


func test_new_game_erases_the_old_worlds_albums() -> void:
	if not _sandboxed():
		pending("needs an isolated XDG_DATA_HOME")
		return
	_make(2, "B")
	var shots: Array[String] = []
	for w: Dictionary in CradleMode.worlds():
		SaveManager.slot = int(w["slot"])
		DirAccess.make_dir_recursive_absolute(PhotoAlbum.dir())
		var img := Image.create(8, 8, false, Image.FORMAT_RGB8)
		var p: String = PhotoAlbum.dir().path_join("h0_before.jpg")
		img.save_jpg(p)
		shots.append(p)
	assert_true(CradleMode.reset_all("Pilot 2"))
	var left := 0
	for p: String in shots:
		if FileAccess.file_exists(p):
			left += 1
	gut.p("[o170] after New Game (reset_all) on p2: %d of %d album pictures of the erased worlds left" % [left, shots.size()])
	assert_eq(left, 0, "New Game erases the erased worlds' album pictures")
