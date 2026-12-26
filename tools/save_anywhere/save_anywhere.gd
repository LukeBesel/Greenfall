extends RefCounted
## Dev: a save at any moment gives everything back.
##   --save-anywhere=play  [--sa-tag=NAME] [--sa-n=40] [--sa-every=45] [--sa-seed=1]
##       with --autoplay: takes a save the way closing the window does at the first frame of every new
##       kind of moment (a purchase, a flight, a film, a bale in the arms, water, ...) and every so many
##       game seconds at a random time. Each one is copied to user://saves_<tag>_<n>_round.
##   --save-anywhere=scenes [--sa-tag=NAME] [--sa-only=hop,sled]
##       the moments the autoplay never comes to: every screen, photo mode, sled, lake, heap, flights,
##       films (tools/save_anywhere/scenes.gd).
##   --save-anywhere=check [--autoplay --time-scale=8] [--sa-play=120]
##       in a second process on one of those copies (--save-dir=<tag>_<n>): what is owned and the story
##       step against what they were, Lumi can walk, and the story still moves after some play.
##       --sa-all=<tag>: then every other copy of the tag in the same process, as Continue loads them.
## Prints [save-anywhere] lines. `check` ends with PASS or FAIL and exit code 0 or 1.

const TAG := "[save-anywhere]"
const NOTE := "sa.json"
const Books := preload("res://tools/save_anywhere/books.gd")

static var _live: bool = false
static var so: SliceOrbit
static var tag: String = "sa"
static var count: int = 0
static var saved: bool = false
static var _seen: Dictionary = {}
static var _was: Dictionary = {}


static func run_dev(p_so: SliceOrbit) -> void:
	so = p_so
	if _live:
		return
	_live = true
	tag = DevHooks.get_s("sa-tag", "sa").validate_filename()
	EventBus.game_saved.connect(func() -> void: saved = true)
	match DevHooks.get_s("save-anywhere", "play"):
		"play":
			_play.call_deferred()
		"scenes":
			(load("res://tools/save_anywhere/scenes.gd") as GDScript).call("run")
		"check":
			_check.call_deferred()


static func ready() -> bool:
	return is_instance_valid(so) and is_instance_valid(so.w) and so.is_inside_tree() and so.w.get("building") != true \
		and not Loader.active and so.sites != null and so.w.get("objectives") != null


static func tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


# --- A save at this moment --------------------------------------------------------------------------

## Close the window now, without the closing: the same call, then the files as they lie on the disk.
## `kill`: nothing is asked of the game, as with a power cut.
static func snap(label: String, kill: bool = false) -> void:
	var here: Dictionary = Books.live(so) if ready() else {}
	saved = false
	if not kill:
		SaveManager.notification(Node.NOTIFICATION_WM_CLOSE_REQUEST)
	SaveManager.finish_write()
	var from: String = SaveManager.save_dir()
	var name: String = "%s_%03d" % [tag, count]
	count += 1
	var root: String = "user://saves_%s_round" % name
	SaveManager.remove_tree(root)
	var to: String = root.path_join("p1")
	DirAccess.make_dir_recursive_absolute(to)
	for f: String in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))
	var disk: Dictionary = SaveManager.read_dict(SaveManager.slot_path())
	var note: Dictionary = {"label": label, "kill": kill, "saved": saved, "slot": SaveManager.slot, "live": here,
		"now_s": float(GameState.stats.get("time_played", 0.0)), "disk_s": float((disk.get("stats", {}) as Dictionary).get("time_played", 0.0))}
	var out := FileAccess.open(root.path_join(NOTE), FileAccess.WRITE)
	out.store_string(JSON.stringify(note))
	out.close()
	print("%s snap %s %s: %s, %.1f s of play not in it" % [TAG, name, label, "killed" if kill else ("saved" if saved else "REFUSED"), note["now_s"] - note["disk_s"]])


# --- Playing ----------------------------------------------------------------------------------------

static func _play() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(DevHooks.get_f("sa-seed", 1.0))
	var most: int = int(DevHooks.get_f("sa-n", 40.0))
	var every: float = DevHooks.get_f("sa-every", 45.0)
	var next: float = rng.randf_range(5.0, every)
	var t: float = 0.0
	while not ready():
		await tree().process_frame
	while count < most:
		await tree().process_frame
		if not is_instance_valid(so) or not so.is_inside_tree():
			continue
		t += so.get_process_delta_time()
		var kinds: Dictionary = moments()
		for k: String in kinds:
			if not _was.has(k) and int(_seen.get(k, 0)) < 2:
				_seen[k] = int(_seen.get(k, 0)) + 1
				snap(k)
				break
		_was = kinds
		if t >= next:
			next = t + rng.randf_range(every * 0.5, every * 1.5)
			snap("random at %.0f s" % t, rng.randf() < 0.3)
	print("%s %d saves taken, kinds %s" % [TAG, count, str(_seen)])
	tree().quit()


static var _bought: int = -1
static var _parts: float = -1.0

## What is going on in this frame: name -> true.
static func moments() -> Dictionary:
	var out: Dictionary = {}
	if not ready():
		out["loading"] = true
		return out
	var w: Node = so.w
	var p: Patch = w.get("patch") as Patch
	if so.sites.hop.flying:
		out["flight"] = true
	if w.get("launching") == true:
		out["launch"] = true
	if StoryScene.busy(w):
		out["film"] = true
	if so.any_modal_open():
		out["screen"] = true
	if p != null:
		if not p.carried.is_empty():
			out["carrying"] = true
		if p.compartment.pending > 0.0:
			out["piece in the air"] = true
		if p._cubing > 0.0:
			out["pressing a bale"] = true
		if p._water_at(p.global_position):
			out["in the water"] = true
		if so.globe.surface.altitude(p.global_position) > 0.8:
			out["high up"] = true
	if so.sites.sled != null and so.sites.sled.mounted:
		out["sled"] = true
	for id: String in ["upgrades_bought", "robots_built", "far_builds", "contracts_done", "bales_recycled", "hub_levels", "hubs_woken"]:
		out["%s %d" % [id, int(GameState.stats.get(id, 0))]] = true
	out["card %s" % str((w.get("objectives") as Objectives).current().get("id", ""))] = true
	out["base %d" % int(GameState.world.get("hub_level", 1))] = true
	# One kind for each counter, however high it runs.
	var kinds: Dictionary = {}
	for k: String in out:
		kinds[k] = true
	return kinds


# --- The second process -----------------------------------------------------------------------------

static func _check() -> void:
	var failed: PackedStringArray = []
	var done: int = 0
	var first: String = SaveManager.dev_dir
	if not await _check_one(first):
		failed.append(first)
	done += 1
	# The rest of the tag in this process, the way the title's Continue loads a profile.
	for name: String in _copies(DevHooks.get_s("sa-all", "")):
		if name <= first:
			continue  # a run that was cut short goes on from its --save-dir
		SaveManager.finish_write()
		tree().paused = false
		SaveManager.dev_dir = name
		CradleMode.load_profile()
		CradleMode.apply_current()
		CradleMode.read_continue_save()
		GameState.new_game()
		GameState.reload_in_memory = false
		_file = SaveManager.read_dict(SaveManager.slot_path())
		var old: SliceOrbit = so
		Loader.goto("res://scenes/slice.tscn")
		while so == old:
			await tree().process_frame
		if not await _check_one(name):
			failed.append(name)
		done += 1
	print("%s ALL %d checked, %d failed: %s" % [TAG, done, failed.size(), ", ".join(failed)])
	tree().quit(0 if failed.is_empty() else 1)


## The copies user://saves_<all>_NNN_round, in order ([] for "").
static func _copies(all: String) -> PackedStringArray:
	var out: PackedStringArray = []
	if all != "":
		for d: String in DirAccess.get_directories_at("user://"):
			if d.begins_with("saves_%s_" % all) and d.ends_with(SaveManager.ROUND_SUFFIX):
				out.append(d.trim_prefix("saves_").trim_suffix(SaveManager.ROUND_SUFFIX))
	out.sort()
	return out


static var _file: Dictionary = {}


static func _check_one(name: String) -> bool:
	var bad: PackedStringArray = []
	var note: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SaveManager.root_dir().path_join(NOTE)))
	if _file.is_empty():
		_file = SaveManager.read_dict(SaveManager.slot_path())
	if so.w.get("building") == true:
		await so.w.built
	tree().call_group("persist", "persist_save")
	var again: Dictionary = JSON.parse_string(JSON.stringify(GameState.to_dict()))
	var here: Dictionary = JSON.parse_string(JSON.stringify(Books.live(so)))
	for d: String in Books.changed(_file, again):
		bad.append("file: " + d)
	_file = {}
	await Loader.wait_done()
	for i: int in 3:  # the first tick stands him on the deck or the heap he was on (SphereMotor._retry_floor)
		await tree().physics_frame
	var p0: Patch = so.w.get("patch") as Patch
	here["at"][3] = so.globe.to_dirh(so.call("_lumi_save_pos", p0))[3]  # the height alone: the autoplay may walk already
	if bool(note["saved"]):
		for d: String in Books.differs(note["live"], here):
			bad.append("live: " + d + (", over him now: " + _over(p0) if d.begins_with("Lumi ") else ""))
	print("%s check %s (%s): %d differences after loading" % [TAG, name, note["label"], bad.size()])
	for d: String in bad:
		print("%s   %s" % [TAG, d])
	var stuck: String = await _stuck()
	if stuck != "":
		bad.append(stuck)
		print("%s   %s" % [TAG, stuck])
	var play: float = DevHooks.get_f("sa-play", 0.0)
	if play > 0.0:
		var before: Dictionary = Books.progress(so)
		await tree().create_timer(play, false).timeout
		while not ready():
			await tree().process_frame
		var after: Dictionary = Books.progress(so)
		print("%s   %.0f s on: %s -> %s" % [TAG, play, str(before), str(after)])
		if before == after:
			bad.append("nothing moved in %.0f s" % play)
	print("%s %s %s (%s)" % [TAG, "PASS" if bad.is_empty() else "FAIL", name, note["label"]])
	return bad.is_empty()


## What a line from 6 m above Lumi to his feet meets first, and how high over the ground.
static func _over(p: Patch) -> String:
	var up: Vector3 = p.global_position.normalized()
	var ground: Vector3 = so.globe.terrain.ground(up)
	var ray := PhysicsRayQueryParameters3D.create(ground + up * 6.0, ground + up * 0.1, 0xFFFFFFFF, [p.get_rid()])
	var hit: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.is_empty():
		return "nothing"
	return "%s at %.2f m (layer %d)" % [str((hit["collider"] as Node).get_path()).right(80), ((hit["position"] as Vector3) - ground).dot(up), int((hit["collider"] as CollisionObject3D).collision_layer)]


## "" when Lumi stands on the ground and one of four ways is open to him.
static func _stuck() -> String:
	var p: Patch = so.w.get("patch") as Patch
	var t0: float = 0.0
	while t0 < 120.0 and (so.sites.hop.flying or StoryScene.busy(so.w) or so.any_screen_open()):
		await tree().process_frame
		t0 += p.get_process_delta_time()
	if so.sites.hop.flying:
		return "stuck: still in the air after 120 s"
	await tree().create_timer(1.0, false).timeout
	if so.sites.hop.flying or StoryScene.busy(so.w):
		return ""  # the autoplay flies on already: he is not stuck
	var up: Vector3 = p.global_position.normalized()
	var alt: float = so.globe.surface.altitude(p.global_position)
	var best: float = 0.0
	var from: Vector3 = p.global_position
	var old: InputSource = p.input
	for i: int in 4:
		p.input = SphereAutoInput.new(Vector3(0, 0, -1).rotated(Vector3.UP, i * PI * 0.5), false)
		(p.input as SphereAutoInput).body = p
		await tree().create_timer(1.2, false).timeout
		best = maxf(best, from.distance_to(p.global_position))
	p.input = old
	if alt < -0.6 or alt > 4.0:
		return "stuck: Lumi %.2f m over the ground after loading" % alt
	return "" if best > 1.0 else "stuck: Lumi moved %.2f m in four ways, over him %s (%s)" % [best, _over(p), str(so.globe.to_dirh(from))]
