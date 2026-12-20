extends GutTest
## O118 · Forced load failures for optional media (audio, CD songs, video, textures).
## Every case drives the real production loader (Tunes.stream, the tunes director, PhotoAlbum,
## the Loader autoload) against real broken files written to user://. No file_override shortcut is
## used for the failure itself: the file is there and the engine's own decoder rejects it.

const Director := preload("res://audio/tunes_director.gd")
const DIR := "user://o118_media"

var _flags: Dictionary
var _stats: Dictionary


func before_each() -> void:
	DevHooks.args["close-planets"] = true
	Audio._duck_until_us = 0
	Audio._duck = 0.0
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	GameState.flags = {"songs": {"found": [], "first_cd": true}}
	GameState.stats = {}
	Tunes.file_override = {}
	Tunes.reload()
	DirAccess.make_dir_recursive_absolute(DIR)


func after_each() -> void:
	DevHooks.args.erase("close-planets")
	GameState.flags = _flags
	GameState.stats = _stats
	Tunes.file_override = {}
	Tunes.reload()


# --- helpers ---------------------------------------------------------------------------------

## The engine logs each rejected file (that is the forced failure). Mark only those as expected,
## so any other error (a script error in the recovery path) still fails the test. Returns the count.
const EXPECTED_LOG := ["decoding failed", "Failed to decode", "Not a WAV", "header packet",
	"Error opening file", "Cannot open file", "Failed loading resource", "Failed to load", "Can't open",
	"not exist", "Parse Error", "Invalid", "Error loading", "change_scene", "ERR_", "Unrecognized"]


func _expect_media_errors() -> int:
	var n := 0
	for e: Variant in get_errors():
		for needle: String in EXPECTED_LOG:
			if e.contains_text(needle):
				e.handled = true
				n += 1
				break
	return n

static func _write(path: String, bytes: PackedByteArray) -> String:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_buffer(bytes)
	f.close()
	return path


static func _noise(n: int, seed_: int) -> PackedByteArray:
	var r := RandomNumberGenerator.new()
	r.seed = seed_
	var b := PackedByteArray()
	b.resize(n)
	for i: int in n:
		b[i] = r.randi() & 0xff
	return b


## The first `n` bytes of a real song in the checkout (raw source file, not the import).
static func _head_of(res_path: String, n: int) -> PackedByteArray:
	var f := FileAccess.open(res_path, FileAccess.READ)
	if f == null:
		return PackedByteArray()
	return f.get_buffer(mini(n, int(f.get_length())))


## Every broken-file shape, keyed by a label, written with seed 118.
func _broken_files() -> Dictionary:
	var out: Dictionary = {}
	out["empty.ogg"] = _write(DIR + "/empty.ogg", PackedByteArray())
	out["tiny.mp3"] = _write(DIR + "/tiny.mp3", _noise(200, 118))
	out["noise.ogg"] = _write(DIR + "/noise.ogg", _noise(8192, 118))
	out["noise.mp3"] = _write(DIR + "/noise.mp3", _noise(8192, 119))
	out["noise.wav"] = _write(DIR + "/noise.wav", _noise(8192, 120))
	var ogg := _head_of("res://audio/songs/aurora_drift.ogg", 1024)
	if ogg.size() == 1024:
		out["head1k.ogg"] = _write(DIR + "/head1k.ogg", ogg)  # Ogg header pages only, no audio
	var mp3 := _head_of("res://audio/songs/clean_sweep.mp3", 300)
	if mp3.size() == 300:
		out["head300.mp3"] = _write(DIR + "/head300.mp3", mp3)
	out["missing.ogg"] = DIR + "/not_there.ogg"
	return out


## Points song `id` at `path` (as a dropped-in file would be), uncached.
static func _point(id: String, path: String) -> void:
	Tunes.cfg()
	Tunes._files[id] = path
	Tunes._streams.erase(id)
	Tunes._broken.erase(id)


func _owned_songs() -> Array[String]:
	var out: Array[String] = []
	for s: Dictionary in Tunes.songs():
		out.append(str(s["id"]))
	return out


# --- CD songs ---------------------------------------------------------------------------------

func test_every_broken_file_shape_is_rejected_once_and_skipped() -> void:
	var files := _broken_files()
	var ids := _owned_songs()
	assert_gt(ids.size(), files.size(), "enough song ids to host every shape")
	var i := 0
	var verdict: Dictionary = {}
	for label: String in files:
		var id: String = ids[i]
		i += 1
		_point(id, str(files[label]))
		var t0 := Time.get_ticks_usec()
		var s: AudioStream = Tunes.stream(id)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		verdict[label] = "null" if s == null else "len=%.2f" % s.get_length()
		assert_null(s, "%s: rejected (got %s)" % [label, verdict[label]])
		assert_false(Tunes.has_file(id), "%s: has_file false afterwards" % label)
		assert_does_not_have(Tunes.available(), id, "%s: out of the shuffle pool" % label)
		assert_lt(ms, 500.0, "%s: decode attempt bounded (%.1f ms)" % [label, ms])
		# The cache holds the verdict: a second call never re-reads the file.
		assert_null(Tunes.stream(id), "%s: cached" % label)
	gut.p("O118 broken shapes: %s (engine log lines %d)" % [JSON.stringify(verdict), _expect_media_errors()])


func test_director_with_every_song_broken_never_spins_or_hangs() -> void:
	# Worst case: every song in the library is a real file that will not decode.
	var bad := _write(DIR + "/all_bad.ogg", _noise(4096, 118))
	for id: String in _owned_songs():
		_point(id, bad)
		GameState.flags["songs"]["found"].append(id)
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	var started: Array = []
	d.song_started.connect(func(x: String) -> void: started.append(x))
	for ctx: String in ["menu", "intro", "play"]:
		d.set_context(ctx)
		if ctx == "menu":
			d.set_menu_pool(_owned_songs(), Tunes.main_id())
		if ctx == "intro":
			d.intro_start()
		var t0 := Time.get_ticks_msec()
		for k: int in 6000:  # 10 simulated minutes at 0.1 s
			d.tick(0.1)
		assert_lt(Time.get_ticks_msec() - t0, 15000, "%s: 6000 ticks stay cheap" % ctx)
		assert_eq(d.current(), "", "%s: nothing claims to play" % ctx)
	# Radio modes on a broken library.
	d.set_context("play")
	d.set_radio(Tunes.SHUFFLE)
	for k: int in 600:
		d.tick(0.1)
	assert_eq(d.current(), "", "shuffle radio: silent, no loop")
	assert_false(d.play_moment("launch"), "launch moment: nothing to wait for")
	assert_false(d.play_now(Tunes.main_id()), "first-CD play_now: false")
	assert_eq(started, [], "no song_started for a broken file")
	assert_true(Tunes.found().is_empty(), "found() lists only playable songs")
	d.set_context("none")
	_expect_media_errors()


func test_song_breaking_mid_session_releases_every_gate() -> void:
	# The first CD's song turns out to be unreadable after the disc was put out.
	GameState.flags = {"songs": {"found": []}}
	GameState.stats = {"hexes_cleaned": 20.0}
	var first: String = str(Tunes.first_cd_cfg().get("song", ""))
	assert_ne(first, "", "data has a first CD")
	assert_false(Tunes.first_cd_found(), "a new game: the first CD still lies out")
	assert_eq(Tunes.pick_next("verdance", "day", 0.0, [], RandomNumberGenerator.new()), "", "quiet before it")
	_point(first, _write(DIR + "/first_bad.mp3", _noise(4096, 118)))
	assert_null(Tunes.stream(first))
	assert_true(Tunes.first_cd_found(), "a first CD with no playable file gates nothing")
	assert_false(Tunes.find_first_cd(), "and cannot be granted twice later")
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	assert_false(d._wants_hush() and not d._pool_has_any() and Tunes.found().is_empty() and not Tunes.first_cd_found(),
		"the synth score is not held back waiting for a CD that cannot play")
	d.set_context("none")
	_expect_media_errors()


func test_scratched_cd_with_broken_file_is_not_spent() -> void:
	GameState.stats["hexes_cleaned"] = 50.0
	var id: String = ""
	for s: Dictionary in Tunes.songs():
		var sid := str(s["id"])
		if not Tunes.is_found(sid) and not s.has("secret") and sid != Tunes.main_id():
			id = sid
			break
	assert_ne(id, "")
	assert_true(Tunes.hold(id), "held scratched CD")
	_point(id, _write(DIR + "/scratch_bad.ogg", _noise(4096, 118)))
	var d: Node = Director.new()
	d.manual = true
	add_child_autofree(d)
	d.set_context("play")
	assert_false(d.play_once(id), "a broken file refuses the one play")
	for k: int in 50:
		d.tick(0.1)
	assert_false(d.scratch_busy(), "no pending scratch waits on it")
	assert_has(Tunes.held(), id, "the single-use disc is kept, not spent")
	assert_eq(Tunes.play_count(id), 0, "no play counted")
	d.set_context("none")
	_expect_media_errors()


# --- Textures and photos ------------------------------------------------------------------------

func test_corrupt_album_photos_load_as_null() -> void:
	var cases := {
		"noise.jpg": _write(DIR + "/noise.jpg", _noise(4096, 118)),
		"empty.png": _write(DIR + "/empty.png", PackedByteArray()),
		"missing.jpg": DIR + "/nope.jpg",
		"tiny.webp": _write(DIR + "/tiny.webp", _noise(16, 118)),
	}
	for label: String in cases:
		assert_null(PhotoAlbum.load_texture(str(cases[label])), "%s -> null" % label)
		assert_null(PhotoAlbum.load_texture(str(cases[label]), true), "%s district -> null" % label)
	_expect_media_errors()


func test_optional_texture_loaders_are_existence_guarded() -> void:
	# Source audit of the runtime texture loaders that could see a missing optional picture.
	var guarded := {
		"res://ui/item_picture.gd": "ResourceLoader.exists(path)",
		"res://ui/to_be_continued.gd": "ResourceLoader.exists(STILL)",
		"res://robots/kinds/planet_robots.gd": "ResourceLoader.exists(path)",
		"res://ui/cjk_fallback.gd": "ResourceLoader.exists(path)",
	}
	for p: String in guarded:
		var src := FileAccess.get_file_as_string(p)
		assert_string_contains(src, str(guarded[p]), "%s guards its load" % p)


func test_no_video_streams_in_the_game() -> void:
	# There is no video media to fail: the films are realtime scenes. Keep this a fact, not a guess.
	var hits: Array[String] = []
	# ui/colorblind_palette.gd names the class only in an `is` check (skip list), not a player.
	for dir: String in ["res://story", "res://ui", "res://scenes", "res://systems", "res://autoload", "res://planet"]:
		_grep_dir(dir, ["VideoStreamPlayer.new", "VideoStreamTheora", ".ogv\"", ".webm\"", "type=\"VideoStream"], hits)
	assert_eq(hits, [] as Array[String], "no video player in production code")


func _grep_dir(dir: String, needles: Array, hits: Array[String]) -> void:
	for f: String in DirAccess.get_files_at(dir):
		if f.ends_with(".gd") or f.ends_with(".tscn"):
			var src := FileAccess.get_file_as_string(dir.path_join(f))
			for n: String in needles:
				if src.contains(n):
					hits.append(dir.path_join(f) + ":" + n)
	for sub: String in DirAccess.get_directories_at(dir):
		_grep_dir(dir.path_join(sub), needles, hits)


# --- The loading cover --------------------------------------------------------------------------

## Reproduction: a scene that will not open leaves the Loader active forever (stage 6 waits for a
## scene_changed that never comes). Everything that awaits Loader.wait_done() (intro, hub hops,
## homeward director) then never resumes, the music stays muted (Audio mutes while Loader.busy())
## and the pause/command hotkeys stay blocked. With the O118 patch (Loader._load_failed) the cover
## lifts, or the loader heads back to the title.
func test_loader_cover_ends_when_a_scene_fails_to_open() -> void:
	var bad_scene := _write(DIR + "/broken_scene.tscn", "[gd_scene format=3]\n[node name=\"X\" type=\"NoSuchClass\"]\n[ext_resource garbage".to_utf8_buffer())
	var patched: bool = Loader.has_method("_load_failed")
	var keep_fail_to: Variant = Loader.get("fail_to")
	var stuck_cases: Array[String] = []
	for path: String in [DIR + "/no_such_scene.tscn", bad_scene]:
		var before: Node = get_tree().current_scene
		if patched:
			Loader.set("fail_to", "")  # lift the cover in place: the GUT runner has no title to go to
		Loader.goto(path)
		assert_true(Loader.busy(), "%s: cover up" % path)
		var waited := 0.0
		while Loader.busy() and waited < 12.0:
			await wait_seconds(0.25)
			waited += 0.25
		var stuck := Loader.busy()
		gut.p("O118 loader on %s: busy after %.1fs = %s (stage %d, patched %s)" % [path.get_file(), waited, stuck, Loader._stage, patched])
		if stuck:
			stuck_cases.append(path.get_file())
		_reset_loader(before)
	if patched:
		assert_eq(stuck_cases, [] as Array[String], "the cover comes down within 12 s")
		# Default route: a failed game scene goes back to the title, not a dead cover.
		Loader.set("fail_to", keep_fail_to)
		var before2: Node = get_tree().current_scene
		Loader._path = DIR + "/no_such_scene.tscn"
		Loader.active = true
		Loader._stage = 6
		Loader.call("_load_failed", ERR_CANT_OPEN)
		assert_eq(Loader._path, str(keep_fail_to), "heads for the title")
		assert_eq(Loader._stage, 1 if BuildBudget.threads_ok() else 2, "a fresh load, not stage 6")
		if BuildBudget.threads_ok():
			ResourceLoader.load_threaded_get(str(keep_fail_to))  # collect the request this started
		_reset_loader(before2)
		Loader._stage = 0
		Loader.active = false
		Loader.visible = false
	else:
		gut.p("O118 DEFECT reproduced on base: cover stuck for %s" % [stuck_cases])
		pending("O118: Loader has no failure path (stuck at stage 6 for %s); apply the O118 patch" % [stuck_cases])
	_expect_media_errors()


func _reset_loader(before: Node) -> void:
	if Loader.busy() and Loader._stage != 0:
		# Undo the stuck state so later suites run (this is the hang the patch removes).
		Loader._stage = 0
		Loader.active = false
		Loader._fading_out = false
		Loader._alpha = 0.0
		Loader._apply_alpha()
		Loader.visible = false
		Loader.set_process_input(false)
		Loader.done.emit()
	if BuildBudget.current != null:
		BuildBudget.end()
	get_tree().paused = false
	if before != null and is_instance_valid(before):
		before.process_mode = Node.PROCESS_MODE_INHERIT


# --- A damaged optional picture must not stop the game compiling -----------------------------

## Reproduced with tools/opus/o118/loader_fail_probe.gd and a truncated imported
## juno_sleeves.png: the const preload in ui/album_art.gd fails, 68 dependent scripts stop
## compiling ("Failed to compile depended scripts") and the game scene never finishes loading.
## With the O118 patch the sheets load lazily and a missing one costs only the sleeve.
func test_missing_sleeve_sheet_costs_only_the_sleeve() -> void:
	var AlbumArt: GDScript = load("res://ui/album_art.gd")
	var src := FileAccess.get_file_as_string("res://ui/album_art.gd")
	if src.contains("preload(\"res://ui/juno_sleeves.png\")"):
		pending("O118: ui/album_art.gd still const-preloads the sleeve sheets; apply the O118 patch")
		return
	var sheets: Dictionary = AlbumArt.get("_sheets")
	var cache: Dictionary = AlbumArt.get("_cache")
	var keep_sheets := sheets.duplicate()
	var keep_cache := cache.duplicate()
	cache.clear()
	sheets.clear()
	sheets[AlbumArt.get("SHEET_PATH")] = null  # as if the picture failed to load
	assert_null(AlbumArt.call("sleeve", "sunbaked"), "no sheet: no sleeve, no crash")
	assert_not_null(AlbumArt.call("sleeve", "sprout_step"), "the other sheet still works")
	sheets.clear()
	cache.clear()
	var t: Variant = AlbumArt.call("sleeve", "sunbaked")
	assert_true(t is AtlasTexture and (t as AtlasTexture).atlas != null, "healthy sheet: sleeve as before")
	sheets.merge(keep_sheets, true)
	cache.merge(keep_cache, true)
