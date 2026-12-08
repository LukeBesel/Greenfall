class_name SaveThumb
extends Node
## A small picture of the world for each save, shown on the profile's card on the Profiles page
## (ui/profile_picker.gd). When the game saves (EventBus.game_saved) in plain play, the world is drawn
## once more from the play camera into a small off-screen view (no HUD, no menus), and a 320x180
## JPEG is written next to the save: slot_N.save.jpg in the profile's folder.
##   * While a film, the map, photo mode, a full-screen panel or the loading screen has the screen
##     (the HUD is hidden, a modal is open, the tree is paused), nothing new is drawn: the last
##     picture taken in plain play is written instead. The pause menu takes one as it opens, so
##     Quit (which saves from the pause menu) keeps the view the player left.
##   * Main thread: one extra small draw of the scene and its read-back. Filtering down, JPEG
##     encoding and the file write run on a WorkerThreadPool task (write-then-rename).
##   * Headless (dummy renderer) or any empty read-back: nothing is written.
## Public: SaveThumb.texture_for_profile(n) -> Texture2D (null when there is none),
## SaveThumb.remove_for(save_path) (SaveManager.delete_save), SaveThumb.attach(world).
## Dev: --thumb-report prints each picture's cost ([thumb] lines); --save-at=S[,S2..] saves at those wall-clock seconds (stills).

const EXT: String = ".jpg"
const SIZE := Vector2i(320, 180)
const DRAW := Vector2i(640, 360)  # drawn at twice the size, then filtered down (soft edges, no shimmer)
const QUALITY: float = 0.84
## Frames between asking for the draw and reading it back: the GPU has finished the frame by then,
## so the read-back does not stall on it.
const READ_AFTER_FRAMES: int = 2

var world: Node
var _sv: SubViewport
var _cam: Camera3D
var _ask_frame: int = -1  # process frame the draw was asked in; -1: no capture in flight
var _pending: Array[String] = []  # save files waiting for the capture in flight ("" = cache only)
var _cache: PackedByteArray  # the last plain-play picture, as JPEG bytes
var _task: int = -1
var _box: Array = []  # worker -> main: [jpeg bytes, encode us]
var _ask_us: int = 0
var _report: bool = false
var _last_us: int = 0
var _frame_us: Array[int] = []  # the last frames' wall time (--thumb-report)
var _reported: bool = false


## Adds the picture taker to the game world (scenes/slice_orbit.gd).
static func attach(w: Node) -> SaveThumb:
	var t := SaveThumb.new()
	t.name = "SaveThumb"
	t.world = w
	w.add_child(t)
	return t


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # the pause menu's picture is read back while paused
	_report = DevHooks.has("thumb-report")
	EventBus.game_saved.connect(_on_saved)
	EventBus.ui_modal_changed.connect(_on_modal)
	if DevHooks.has("save-at"):  # dev (stills): saves at S[,S2..] s of wall clock, as an autosave would
		_dev_save_at.call_deferred(DevHooks.get_s("save-at", "140"))


func _dev_save_at(list: String) -> void:
	for t: String in list.split(",", false):
		await DevHooks.wait_wall(t.to_float())
		if not is_inside_tree():
			return
		print("[thumb] dev save at %.0f s: %s" % [t.to_float(), SaveManager.save_game()])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_flush_to_cache()  # closing: no frame is left to draw a new picture in


func _exit_tree() -> void:
	_flush_to_cache()
	_finish_task()


# --- When -------------------------------------------------------------------------------------

## Plain play: the play camera shows the world and nothing covers it.
func plain_play() -> bool:
	if world == null or not is_inside_tree() or Loader.busy() or get_tree().paused:
		return false
	var hud: Variant = world.get("hud")
	if hud is CanvasLayer and not (hud as CanvasLayer).visible:
		return false  # a film, the map, photo mode, the garden placer, the telescope ...
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return false
	return get_viewport().get_camera_3d() != null


func _on_saved() -> void:
	var path: String = SaveManager.slot_path() + EXT
	if plain_play():
		_ask(path)
	elif _ask_frame >= 0:
		_pending.append(path)  # a picture is being taken (the pause menu's): it goes there too
	elif not _cache.is_empty():
		_write_bytes(path, _cache)


## The pause menu opened: the world under it is still the play camera's view. Taken now, it is the
## picture Quit writes (the menu itself is never in it: the draw has no interface).
func _on_modal(open: bool) -> void:
	if not open or world == null or Loader.busy():
		return
	var pm: Variant = world.get("pause_menu")
	if not (pm is Node and bool((pm as Node).get("is_open"))):
		return
	var hud: Variant = world.get("hud")
	if hud is CanvasLayer and not (hud as CanvasLayer).visible:
		return
	_ask("")


# --- Taking the picture --------------------------------------------------------------------------

## Whether this run draws at all (the dummy renderer of a headless run has no pictures to read back).
static func can_draw() -> bool:
	return DisplayServer.get_name() != "headless"


func _ask(path: String) -> void:
	if not can_draw():
		if _report and not _reported:
			print("[thumb] headless: no pictures (nothing written)")
		_reported = true
		return
	_pending.append(path)
	if _ask_frame >= 0:
		return  # one draw serves every save asked for meanwhile
	var src: Camera3D = get_viewport().get_camera_3d()
	if src == null:
		_pending.clear()
		return
	var t0: int = Time.get_ticks_usec()
	_make_view()
	_sv.world_3d = get_viewport().find_world_3d()
	_cam.global_transform = src.global_transform
	_cam.projection = src.projection
	_cam.fov = src.fov
	_cam.size = src.size
	_cam.near = src.near
	_cam.far = src.far
	_cam.h_offset = src.h_offset
	_cam.v_offset = src.v_offset
	_cam.frustum_offset = src.frustum_offset
	_cam.keep_aspect = src.keep_aspect
	_cam.cull_mask = src.cull_mask
	_cam.environment = src.environment
	_cam.attributes = src.attributes
	_sv.render_target_update_mode = SubViewport.UPDATE_ONCE
	_ask_frame = Engine.get_process_frames()
	_ask_us = Time.get_ticks_usec() - t0


func _make_view() -> void:
	if _sv != null:
		return
	_sv = SubViewport.new()
	_sv.name = "ThumbView"
	_sv.size = DRAW
	_sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_sv.msaa_3d = Viewport.MSAA_DISABLED
	_sv.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	_sv.use_taa = false
	_sv.positional_shadow_atlas_size = 1024  # small lamps' shadows: plenty for a picture this size
	_sv.gui_disable_input = true
	_sv.audio_listener_enable_3d = false
	_cam = Camera3D.new()
	_cam.name = "ThumbCam"
	_sv.add_child(_cam)
	add_child(_sv)
	_cam.current = true  # this view's own camera: the play camera stays the window's
	RenderingServer.viewport_set_measure_render_time(_sv.get_viewport_rid(), true)


func _process(_delta: float) -> void:
	if _report:  # frame-to-frame wall time, to see what the extra draw costs ([thumb] lines)
		var now: int = Time.get_ticks_usec()
		if _last_us > 0:
			_frame_us.append(now - _last_us)
			if _frame_us.size() > 4:
				_frame_us.remove_at(0)
		_last_us = now
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		_finish_task()
	if _ask_frame >= 0 and Engine.get_process_frames() - _ask_frame >= READ_AFTER_FRAMES:
		_read_back()


func _read_back() -> void:
	_ask_frame = -1
	var paths: Array[String] = _pending.duplicate()
	_pending.clear()
	var t0: int = Time.get_ticks_usec()
	var img: Image = _sv.get_texture().get_image() if _sv else null
	var read_us: int = Time.get_ticks_usec() - t0
	if img == null or img.is_empty() or img.get_width() < 8:
		if _report and not _reported:
			print("[thumb] no picture: the renderer gave an empty image (headless?)")
		_reported = true
		for p: String in paths:
			if p != "" and not _cache.is_empty():
				_write_bytes(p, _cache)
		return
	var rid: RID = _sv.get_viewport_rid()
	var draw_cpu: float = RenderingServer.viewport_get_measured_render_time_cpu(rid)
	var draw_gpu: float = RenderingServer.viewport_get_measured_render_time_gpu(rid)
	_finish_task()
	var box: Array = [PackedByteArray(), 0]
	_box = box
	var files: Array[String] = []
	for p: String in paths:
		if p != "" and not files.has(p):
			files.append(p)
	_task = WorkerThreadPool.add_task(func() -> void: SaveThumb._encode(img, files, box), false, "save thumbnail")
	if _report:
		var names := PackedStringArray()
		for f: String in files:
			names.append(f.get_base_dir().get_file().path_join(f.get_file()))
		var frames := PackedStringArray()
		for us: int in _frame_us:
			frames.append("%.1f" % (us / 1000.0))
		print("[thumb] %s: main thread %.2f ms (set-up %.2f, read-back %.2f); the small draw: cpu %.2f ms, gpu %.2f ms (measured by the renderer; 0 = not measured); frames around it %s ms" % [
			", ".join(names) if not names.is_empty() else "cache (pause menu)",
			(_ask_us + read_us) / 1000.0, _ask_us / 1000.0, read_us / 1000.0, draw_cpu, draw_gpu, " / ".join(frames)])


## Worker: filter down, encode, write each file (write-then-rename). box[0] gets the JPEG bytes.
static func _encode(img: Image, files: Array[String], box: Array) -> void:
	var t0: int = Time.get_ticks_usec()
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	img.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_BILINEAR)  # exactly half: a clean 2x2 average
	var bytes: PackedByteArray = img.save_jpg_to_buffer(QUALITY)
	for f: String in files:
		write_file(f, bytes)
	box[0] = bytes
	box[1] = Time.get_ticks_usec() - t0


func _finish_task() -> void:
	if _task < 0:
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	var bytes: PackedByteArray = _box[0] if _box.size() > 0 else PackedByteArray()
	if not bytes.is_empty():
		_cache = bytes
		if _report:
			print("[thumb] encoded and written on a worker in %.2f ms (%d bytes)" % [int(_box[1]) / 1000.0, bytes.size()])


## A capture still waiting for its frame when the game closes or leaves: its saves get the last
## plain-play picture instead.
func _flush_to_cache() -> void:
	if _ask_frame < 0:
		return
	_ask_frame = -1
	for p: String in _pending:
		if p != "" and not _cache.is_empty():
			_write_bytes(p, _cache)
	_pending.clear()


func _write_bytes(path: String, bytes: PackedByteArray) -> void:
	_finish_task()  # never two writers on one file
	write_file(path, bytes)


static func write_file(path: String, bytes: PackedByteArray) -> bool:
	if bytes.is_empty():
		return false
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var tmp: String = path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_buffer(bytes)
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK


# --- Reading ---------------------------------------------------------------------------------------

## The picture file of profile n's current world (whether or not it exists).
static func path_for_profile(n: int) -> String:
	var prof: Dictionary = ProfileSlots.read_profile(n)
	var slot: int = 0
	var ws: Array = prof.get("worlds", []) if prof.get("worlds") is Array else []
	if not ws.is_empty():
		var cur: int = clampi(int(prof.get("current", 0)), 0, ws.size() - 1)
		if ws[cur] is Dictionary:
			slot = int((ws[cur] as Dictionary).get("slot", 0))
	return SaveManager.profile_dir(n).path_join("slot_%d.save" % slot) + EXT


## Profile n's picture, or null when it has none (never saved in a rendered game, or no save).
static func texture_for_profile(n: int) -> Texture2D:
	var p: String = path_for_profile(n)
	var save: String = p.trim_suffix(EXT)
	if not FileAccess.file_exists(p) or not (FileAccess.file_exists(save) or FileAccess.file_exists(save + ".tmp")):
		return null
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(p)
	if bytes.size() < 4 or bytes[0] != 0xFF or bytes[1] != 0xD8:
		return null  # not a JPEG (never ours): no decoder error in the log
	var img := Image.new()
	if img.load_jpg_from_buffer(bytes) != OK or img.is_empty():
		return null
	return ImageTexture.create_from_image(img)


## A save was deleted (SaveManager.delete_save): its picture goes too.
static func remove_for(save_path: String) -> void:
	for p: String in [save_path + EXT, save_path + EXT + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)
