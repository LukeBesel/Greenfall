class_name PipelineFile
extends Node
## Vulkan keeps the pipelines it compiled in one file, so the next start need not compile them again.
## The engine writes that file while others are still compiling; the header can then say nothing is in
## it, and the next start throws all of it away (Godot issue 124983). It also writes the last part
## only at the very end, which the quick exit skips. So the engine's own saves are held back
## (autoload/FirstPicture.gd), and the file is written here: once nothing has compiled for a while
## and every worker is free, while the game is paused or loading, or on the way out. The other drivers
## keep no such file, and on a Mac none is kept either: see needed().

const STEP: String = "rendering/rendering_device/pipeline_cache/save_chunk_size_mb"
const NEVER_MB: float = 100000.0
const DIR: String = "user://vulkan"
const HEADER: int = 48  # bytes before the driver's own data; the second number in it is their length
const CALM_S: float = 5.0  # nothing compiled for this long
const MEET_MS: int = 10  # all workers free within this time, or try again later: a frame may wait for them
const WRITE_S: float = 30.0
const LOOK_S: float = 1.0
const NOTHING_S: float = 10.0  # the engine writes no file when nothing in it is new
const FEW: int = 20  # so few new pipelines are not worth writing the whole file again
const LONG_S: float = 60.0  # never calm for this long and no good file yet: try all the same

enum { WATCH, MEET, WRITE }

var _state: int = WATCH
var _count: int = 0
var _saved_at: int = -1  # the count when the file was last written
var _calm: float = 0.0
var _group: int = -1
var _met: Array[bool] = [false]
var _dirty_s: float = 0.0
var _asked: int = 0  # unix time the file was asked for
var _wait_s: float = 0.0
var _size: int = 0
var _longest: int = 0
var _last: int = 0


## Not on a Mac: there the file holds Metal source, and reading it could mean compiling all of it
## again before the window shows anything (37 s, measured). Apple keeps the compiled shaders itself.
## A file from an earlier version goes.
static func needed() -> bool:
	if RenderingServer.get_rendering_device() == null or RenderingServer.get_current_rendering_driver_name() != "vulkan":
		return false
	if OS.get_name() != "macOS":
		return true
	if file() != "":
		DirAccess.remove_absolute(file())
	return false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(delta: float) -> void:
	var tick: int = Time.get_ticks_msec()  # delta is capped
	_longest = maxi(_longest, tick - _last) if _state != WATCH else 0
	_last = tick
	match _state:
		WATCH:
			var now: int = compiled()
			_calm = _calm + delta if now == _count else 0.0
			_count = now
			if not _due(false):
				return
			_dirty_s += delta
			if not (get_tree().paused or Loader.active):
				return  # the engine stops drawing while it packs the file: 0.3 s for 116 MB
			if _dirty_s > LONG_S and not whole(file()):
				_dirty_s = 0.0
				_write()
			elif _calm > CALM_S:
				_calm = 0.0
				_meet(MEET_MS)
				_state = MEET
		MEET:
			if _gathered():
				_state = WATCH
				if _met[0] and compiled() == _count:
					_write()
		WRITE:
			_wait_s += delta
			if _wait_s - floorf(_wait_s / LOOK_S) * LOOK_S >= delta:
				return
			var good: bool = _landed()
			var old: bool = not good and _wait_s >= NOTHING_S and whole(file()) and FileAccess.get_modified_time(file()) < _asked
			if not good and not old and _wait_s < WRITE_S:
				return
			good = good or old
			if good and compiled() == _count:
				_saved_at = _count
				_dirty_s = 0.0
			print("[pipelines] %d compiled, file %s after %.0f s, longest frame meanwhile %d ms" % [
				_count, "had nothing new" if old else "written" if good else "not whole, once more later", _wait_s, _longest])
			_state = WATCH


## Worth writing: once in a session, since cached pipelines count like new ones, and again after a
## good many more. On the way out a good file from an earlier session is left alone.
func _due(leaving: bool) -> bool:
	if _saved_at < 0:
		return not leaving or not whole(file())
	return _count - _saved_at >= FEW


## Every kind of pipeline the engine has compiled since the start.
static func compiled() -> int:
	var n: int = 0
	for kind: RenderingServer.RenderingInfo in [RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
			RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SPECIALIZATION]:
		n += RenderingServer.get_rendering_info(kind)
	return n


## The new file is there: written since it was asked for, whole, and no longer growing. Nobody is held
## up for it: a big file on a slow disk may take seconds.
func _landed() -> bool:
	var path: String = file()
	if path == "" or FileAccess.get_modified_time(path) < _asked:
		return false
	var before: int = _size
	var f := FileAccess.open(path, FileAccess.READ)
	_size = f.get_length() if f else 0
	return _size > 0 and _size == before and whole(path)


## No call asks the engine for the file, but creating a pipeline checks how much it has grown: with
## the step at nothing, that check writes it, on a worker.
func _write() -> void:
	_state = WRITE
	_asked = int(Time.get_unix_time_from_system())
	_wait_s = 0.0
	_size = 0
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	var source := RDShaderSource.new()
	source.source_compute = "#version 450\nlayout(local_size_x = 1) in;\nvoid main() {}"
	var shader: RID = rd.shader_create_from_spirv(rd.shader_compile_spirv_from_source(source))
	if not shader.is_valid():
		return
	ProjectSettings.set_setting(STEP, 0.0)
	var pipeline: RID = rd.compute_pipeline_create(shader)
	ProjectSettings.set_setting(STEP, NEVER_MB)
	if pipeline.is_valid():
		rd.free_rid(pipeline)
	rd.free_rid(shader)


## One task on every worker at once: they only meet when nothing else is running, a compile or the
## engine's own write, which has no name to wait for.
func _meet(limit_ms: int) -> void:
	_met = [false]
	_group = meet(limit_ms, _met)


static func meet(limit_ms: int, met: Array[bool]) -> int:
	var all: int = OS.get_processor_count()
	var until: int = Time.get_ticks_msec() + limit_ms
	var here: Array[int] = [0]
	var lock := Mutex.new()
	var one := func(_i: int) -> void:
		lock.lock()
		here[0] += 1
		if here[0] == all and Time.get_ticks_msec() < until:
			met[0] = true
		lock.unlock()
		while not met[0] and Time.get_ticks_msec() < until:
			OS.delay_msec(1)
	return WorkerThreadPool.add_group_task(one, all, all, true, "pipelines: all workers free")


func _gathered() -> bool:
	if not WorkerThreadPool.is_group_task_completed(_group):
		return false
	WorkerThreadPool.wait_for_group_task_completion(_group)
	_group = -1
	return true


## The file of the graphics chip and renderer in use: each pair has its own, named as the engine does it
## (RenderingDevice). A laptop with two chips has two, and only one of them is read at the start.
static func file(method: String = RenderingServer.get_current_rendering_method(), chip: String = RenderingServer.get_video_adapter_name()) -> String:
	var path: String = DIR.path_join("pipelines.%s.%s.cache" % [method, chip.validate_filename().replace(" ", "_").to_lower()])
	if FileAccess.file_exists(path):
		return path
	# Named another way than expected: the only one there is still the right one.
	var all: Array = Array(DirAccess.get_files_at(DIR) if DirAccess.dir_exists_absolute(DIR) else PackedStringArray()).filter(
		func(f: String) -> bool: return f.begins_with("pipelines.") and f.ends_with(".cache"))
	return DIR.path_join(all[0]) if all.size() == 1 else ""


static func whole(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ) if path != "" else null
	if f == null or f.get_length() <= HEADER:
		return false
	f.seek(4)
	return f.get_32() + HEADER == f.get_length()


## The game is leaving (autoload/FirstPicture.gd). A file being written is finished first: cut short,
## it would only be thrown away at the next start. What is new since the last one is written if no
## pipeline is compiling right now. At most 1.2 s together.
func finish() -> void:
	if _state == MEET:
		_wait(MEET_MS)
	if _state != WRITE:
		_count = compiled()
		if not _due(true):
			return
		_meet(100)
		if not _wait(150) or not _met[0]:
			return
		_write()
	_meet(1000)
	_wait(1000)


func _wait(limit_ms: int) -> bool:
	var until: int = Time.get_ticks_msec() + limit_ms
	while not WorkerThreadPool.is_group_task_completed(_group):
		if Time.get_ticks_msec() > until:
			return false
		OS.delay_msec(2)
	return _gathered()
