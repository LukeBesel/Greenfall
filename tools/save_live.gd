extends SceneTree
## The saves as a player meets them: the real title, Profiles page, game and pause menu in one process.
##   godot --headless --path . -s tools/save_live.gd -- --menu --no-intro --save-dir=NAME --live=WHAT
## --live=profiles  three profiles: continue every one that has a save, start a new game in an empty one,
##                  quit each to the title, continue each again; money, play time, share, crew and clean
##                  cells must be the same, and no other profile's files may change
## --live=again     a later start: continue each profile once more and compare with what was left
## --live=copy      copies profile 1 (album too) into 2 and plays 2: its pictures are its own, also after
##                  profile 1 is deleted
## --live=versions  answers the title's question about two versions with a controller (`--pick=0|1`), then
##                  continues; run it with --cloud-dir=/abs/folder (tools/folder_cloud.gd)
## `[save-live]` lines, exit 1 on a FAIL. Works on the profiles of that save dir: give it a copy.

const TITLE := "res://scenes/main_menu.tscn"
const LEFT := "user://save_live.json"
var toasts: Array[String] = []
var fails := 0
var SM: Node
var GS: Node
var LD: Node
var CM: GDScript
var PS: GDScript


func _initialize() -> void:
	_go.call_deferred()


func say(s: String) -> void:
	print("[save-live] ", s)


func check(ok: bool, s: String) -> void:
	say(("ok    " if ok else "FAIL  ") + s)
	fails += 0 if ok else 1


func _arg(nm: String, def: String) -> String:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % nm):
			return a.get_slice("=", 1)
	return def


func _go() -> void:
	SM = root.get_node("SaveManager")
	GS = root.get_node("GameState")
	LD = root.get_node("Loader")
	CM = load("res://systems/cradle_mode.gd")
	PS = load("res://systems/profile_slots.gd")
	root.get_node("EventBus").connect("toast", func(t: Variant, _k: Variant = "") -> void: toasts.append(str(t)))
	await create_timer(1.0).timeout
	match _arg("live", "profiles"):
		"profiles": await _profiles()
		"again": await _again()
		"copy": await _copy()
		"versions": await _versions()
	say("%s (%d failed)" % ["PASS" if fails == 0 else "FAILED", fails])
	quit(0 if fails == 0 else 1)


func wait(s: float) -> void:
	await create_timer(s, true, false, true).timeout


func title() -> Node:
	change_scene_to_file(TITLE)
	return await title_up()


func title_up() -> Node:
	for i: int in 1800:
		await wait(0.1)
		var cs := current_scene
		if cs and cs.scene_file_path == TITLE and cs.get("_main") and not cs.get("_leaving") and (cs.get("_main") as Control).modulate.a > 0.95 and not LD.call("busy"):
			await wait(0.3)
			return cs
	check(false, "the title came up")
	return current_scene


func game_up() -> void:
	for i: int in 3000:
		await wait(0.1)
		var cs := current_scene
		if cs and cs.scene_file_path != TITLE and cs.scene_file_path != "" and not LD.get("active") and not LD.call("busy"):
			await wait(1.0)
			return
	check(false, "the game came up")


## Continue on profile n's card, then its current planet when there are several.
func play(n: int) -> void:
	var m := current_scene
	m.call("_open_profiles")
	var pk: Node = m.get("_picker")
	await wait(0.3)
	pk.call("_continue", n)
	await wait(0.6)
	if is_instance_valid(pk) and pk.get("_worlds") != null and is_instance_valid(pk.get("_worlds")):
		pk.call("_continue_world", CM.call("current_index"))
	await game_up()


func start_new(n: int, nm: String) -> void:
	var m := current_scene
	m.call("_open_profiles")
	(m.get("_picker") as Node).call("_new", n, true)
	await wait(0.5)
	var e := (m.get("_picker") as Node).find_child("PilotName", true, false) as LineEdit
	e.text = nm
	e.text_submitted.emit(nm)
	await game_up()


func leave() -> void:
	for n: Node in current_scene.find_children("*", "", true, false):
		if n.get_script() and str((n.get_script() as Script).resource_path).ends_with("ui/pause_menu.gd"):
			n.call("open_menu")
			await wait(0.3)
			n.call("_quit_to_title")
			break
	await title_up()


func files(n: int) -> Dictionary:
	var out := {}
	var d: String = SM.call("profile_dir", n)
	if DirAccess.dir_exists_absolute(d):
		for f: String in DirAccess.get_files_at(d):
			out[f] = FileAccess.get_md5(d.path_join(f))
	return out


## What the file of profile n's current planet holds.
func held(n: int) -> Dictionary:
	var p: Dictionary = CM.call("from_dict", CM.call("read_profile_copy", PS.call("profile_file", n)))
	var w: Dictionary = p["worlds"][int(p["current"])]
	return facts(SM.call("read_world", (SM.call("profile_dir", n) as String).path_join("slot_%d.save" % int(w["slot"]))), p)


func facts(d: Dictionary, p: Dictionary) -> Dictionary:
	var orbit: Dictionary = d.get("orbit", {})
	var rb: Variant = (orbit.get("robots", {}) as Dictionary).get("robots", []) if orbit.get("robots") is Dictionary else []
	var out := {"planet": str(orbit.get("planet_id", "")), "cubes": str((d.get("currencies", {}) as Dictionary).get("cubes")),
		"parts": str((d.get("currencies", {}) as Dictionary).get("parts")), "robots": (rb as Array).size(),
		"upgrades": (d.get("upgrades", {}) as Dictionary).size(), "clean": str((orbit.get("crew_regions", {}) as Dictionary).get("pct")),
		"name": str(p.get("name", "")), "stored": str((p.get("homeward", {}) as Dictionary).get("pct")), "tools": str((p.get("homeward", {}) as Dictionary).get("techs")),
		"minutes": floorf(float((d.get("stats", {}) as Dictionary).get("time_played", 0.0)) / 60.0)}
	return JSON.parse_string(JSON.stringify(out))


## Continue profile n: the game in memory is the one in the file. Crews earn as soon as it runs, so money
## and clean cells may only have grown.
func continue_and_compare(n: int) -> void:
	var want := held(n)
	toasts.clear()
	await play(n)
	check(bool(SM.call("save_game")), "p%d saves" % n)
	var have := held(n)
	for k: String in want:
		var same: bool = want[k] == have[k]
		if k in ["cubes", "parts", "minutes", "clean", "stored", "robots"]:
			same = _n(have[k]) >= _n(want[k]) * 0.999
		check(same, "p%d %s: %s -> %s" % [n, k, want[k], have[k]])
	await wait(3.0)  # a line about the save itself waits for the loading screen
	say("p%d said: %s" % [n, toasts])


func _n(v: Variant) -> float:
	if v is float or v is int:
		return float(v)
	var a: Variant = JSON.parse_string(str(v).replace("{ ", "{").replace("<null>", "0"))
	if a is Array and (a as Array).size() == 2:
		return float(a[0]) * pow(10.0, float(a[1])) if float(a[1]) < 300.0 else float(a[0])  # money, or clean of all cells
	if a is Dictionary:
		var t := 0.0
		for x: Variant in (a as Dictionary).values():
			t += float(x)
		return t
	return 0.0


func _profiles() -> void:
	await title()
	var fresh: Array[int] = []
	for n: int in [1, 2, 3]:
		if not PS.call("played", n):
			fresh.append(n)
	for round_: int in 2:
		for n: int in [1, 2, 3]:
			var others := {}
			for o: int in [1, 2, 3]:
				if o != n:
					others[o] = files(o)
			if round_ == 0 and n in fresh:
				await start_new(n, "Live %d" % n)
				await wait(5.0)
				check(bool(SM.call("save_game")), "p%d new game saves" % n)
			else:
				await continue_and_compare(n)
			await wait(3.0)
			await leave()
			for o: int in others:
				check(others[o] == files(o), "p%d's files are untouched by p%d" % [o, n])
			say("title: %s" % str((current_scene.get("_continue") as Button).get_child(0).get("text")))
	var left := {}
	for n: int in [1, 2, 3]:
		left[n] = held(n)
	var f := FileAccess.open(LEFT, FileAccess.WRITE)
	f.store_string(JSON.stringify(left))


func _again() -> void:
	await title()
	var left: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(LEFT))
	for n: int in [1, 2, 3]:
		check(held(n) == left[str(n)], "p%d is as it was left" % n)
		await continue_and_compare(n)
		await leave()


func _album() -> Array[String]:
	var out: Array[String] = []
	var st: Dictionary = (load("res://systems/extras/album.gd") as GDScript).call("st")
	for e: Dictionary in (st["d"] as Dictionary).values():
		for k: String in ["before", "m50", "thriving", "base5"]:
			if e.has(k):
				out.append(str(e[k]))
	for p: Dictionary in st["photos"]:
		out.append(str(p.get("thumb", "")))
	return out


func _copy() -> void:
	var one: String = SM.call("profile_dir", 1)
	var two: String = SM.call("profile_dir", 2)
	SM.call("remove_tree", two)
	_copy_tree(one, two)
	await title()
	var before := files(1)
	await continue_and_compare(2)
	var pics := _album()
	say("album: %s" % [pics])
	check(not pics.is_empty() and pics.all(func(p: String) -> bool: return p.begins_with(two) and FileAccess.file_exists(p)), "all %d pictures are profile 2's own" % pics.size())
	await leave()
	check(before == files(1), "profile 1 is untouched")
	var pk: Node = current_scene.get("_picker")
	current_scene.call("_open_profiles")
	pk.call("_delete", 1)
	await wait(0.3)
	for b: Button in (pk.get("_dialog") as Node).find_children("*", "Button", true, false):
		if b.text == tr("Delete"):
			b.pressed.emit()
			break
	await wait(0.5)
	check(files(1).keys() == ["erased.save"], "profile 1 is deleted: %s" % [files(1).keys()])
	await title()
	await continue_and_compare(2)
	check(_album().all(func(p: String) -> bool: return FileAccess.file_exists(p)), "the pictures are still there")
	var raw := JSON.stringify(SM.call("read_world", SM.call("slot_path")))
	check(not (one + "/") in raw, "the save names nothing in profile 1")
	await leave()


func _copy_tree(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for f: String in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))
	for d: String in DirAccess.get_directories_at(from):
		_copy_tree(from.path_join(d), to.path_join(d))


func _pad(b: JoyButton) -> void:
	for down: bool in [true, false]:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.1)


## (The game's classes by path: naming one here compiles it before the autoloads it needs exist.)
func _box() -> Node:
	for c: Node in root.get_children():
		if c.get_script() and str((c.get_script() as Script).resource_path).ends_with("ui/choice_box.gd") and not c.is_queued_for_deletion():
			return c
	return null


func _versions() -> void:
	await title()
	var box := _box()
	for i: int in 50:
		if box:
			break
		await wait(0.1)
		box = _box()
	var want := _arg("pick", "0")
	if want == "none":
		check(box == null, "no question")
	else:
		check(box != null, "the title asks")
		if box:
			for l: Node in box.find_children("*", "Label", true, false):
				say("  " + (l as Label).text)
			for b: Button in box.get("buttons"):
				say("  [%s]" % b.text.replace("\n", " | "))
			if _arg("shot", "") != "":
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png(_arg("shot", ""))
			for i: int in int(want):
				await _pad(JOY_BUTTON_DPAD_DOWN)
			await _pad(JOY_BUTTON_A)
			await wait(1.0)
			await title_up()
			check(_box() == null, "answered once")
	say("continue: %s" % str((current_scene.get("_continue") as Button).get_child(0).get("text")))
	say("backups: %s" % [(load("res://steam/cloud_versions.gd") as GDScript).call("kept", SM.call("save_dir"))])
	if _arg("then", "play") == "play":
		await continue_and_compare(SM.get("profile_slot"))
		await leave()
