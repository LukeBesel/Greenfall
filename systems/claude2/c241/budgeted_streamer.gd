extends SphereStreamer
## [C245] Prototype only, never used by the game: SphereStreamer with budgeted cancellation.
## The production LOD choice (desired), queue order, apply and unload code run unchanged.
##
## 1. A landed result is shown only when it is still the wanted one (same LOD, collision when it
##    is needed, built from the current repair generation). Production shows any landed result
##    whose chunk is wanted and not queued again.
## 2. At each wants poll, up to `cancel_budget` in-flight jobs that can no longer be shown are
##    cancelled so their worker slot frees early (CancellableJob).
## 3. rebuild() (a region repair) also reaches chunks that are still on their first build, and a
##    chunk may lose at most `restart_budget` results in a row to newer repairs: the next result
##    is then shown although a newer repair is queued, so repeated repairs cannot starve a chunk.
## 4. Optional `shell_alt_hysteresis_m` (0 = production wants): loaded ground is kept until the
##    view is that far above shell_only_alt, so hovering at the limit does not unload and reload
##    the whole visible ground.

const CancellableJob := preload("res://systems/claude2/c241/cancellable_job.gd")

var cancel_budget: int = 4
var restart_budget: int = 2
var shell_alt_hysteresis_m: float = 0.0

var _gen_of: Dictionary = {}      # chunk -> repair generation
var _loaded_gen: Dictionary = {}  # chunk -> generation of the shown mesh
var _restarts: Dictionary = {}    # chunk -> results lost in a row to newer repairs


func desired() -> Dictionary:
	if shell_alt_hysteresis_m <= 0.0 or _chunks.is_empty():
		return super.desired()
	var keep: float = shell_only_alt
	shell_only_alt = keep + shell_alt_hysteresis_m
	var want: Dictionary = super.desired()
	shell_only_alt = keep
	return want


func rebuild(chunks: PackedInt32Array) -> void:
	for c: int in chunks:
		_gen_of[c] = int(_gen_of.get(c, 0)) + 1
		if _want.has(c):
			_queue(c, int(_want[c]))
		if _jobs.has(c) and int(_restarts.get(c, 0)) < restart_budget:
			var job: CancellableJob = _jobs[c]["job"]
			if not job.cancelled:
				job.cancel()
				_count("cancelled")
	_rebuild_shell_later = true


func _update_wants() -> void:
	super._update_wants()
	var budget: int = cancel_budget
	for c: int in _jobs:
		var job: CancellableJob = _jobs[c]["job"]
		if _showable(job):
			# The wanted version is already building: an older queue entry must not replace it.
			if _pending.has(c) and job.gen == int(_gen_of.get(c, 0)):
				_pending.erase(c)
			continue
		if _want.has(c) and not _satisfied(c):
			_pending[c] = int(_want[c])
		var lost: bool = not _want.has(c) or job.lod != int(_want[c])
		if lost and not job.cancelled and budget > 0:
			budget -= 1
			job.cancel()
			_count("cancelled")
	_count_stats()


## The job's result, as started, is what the chunk wants now (repairs aside).
func _showable(job: CancellableJob) -> bool:
	var c: int = job.chunk
	if job.cancelled or not _want.has(c) or job.lod != int(_want[c]):
		return false
	return job.want_collision or not (job.lod == 0 and _wants_collision(c))


## The shown mesh is already what the chunk wants.
func _satisfied(c: int) -> bool:
	if not _chunks.has(c) or not _want.has(c):
		return false
	var ch: Dictionary = _chunks[c]
	if int(ch["lod"]) != int(_want[c]) or int(_loaded_gen.get(c, 0)) != int(_gen_of.get(c, 0)):
		return false
	return ch["body"] != null or not (int(ch["lod"]) == 0 and _wants_collision(c))


func _pump(max_apply: int) -> void:
	var applied: int = 0
	for c: int in _jobs.keys():
		var j: Dictionary = _jobs[c]
		var task: int = j["task"]
		if not WorkerThreadPool.is_task_completed(task):
			continue
		var job: CancellableJob = j["job"]
		var show: bool = job.done and _showable(job)
		var stale: bool = job.gen != int(_gen_of.get(c, 0))
		if show and stale and not job.cancelled:
			if int(_restarts.get(c, 0)) < restart_budget:
				show = false
			else:
				_count("shown_before_repair")
		if show and applied >= max_apply:
			continue  # waits for the next frame's apply budget; drops below cost nothing
		WorkerThreadPool.wait_for_task_completion(task)
		_jobs.erase(c)
		if show:
			if job.want_collision and not _wants_collision(c):
				job.faces = PackedVector3Array()
			_apply(job)
			applied += 1
			if stale:
				_pending[c] = int(_want[c])
			else:
				_pending.erase(c)
		else:
			_count("dropped")
			if not job.done:
				_count("failed")  # the build died on its worker: retried by the next wants poll
				continue
			if stale:
				_restarts[c] = int(_restarts.get(c, 0)) + 1
			if _want.has(c) and not _satisfied(c):
				_pending[c] = int(_want[c])
	super._pump(0)  # production start phase only (its apply loop stops at a budget of 0)


func _start(c: int, l: int) -> void:
	_stamp += 1
	var job: CancellableJob = _new_job(c, l)
	job.chunk = c
	job.lod = l
	job.stamp = _stamp
	job.grid = grid
	job.terrain = terrain
	job.state = cells.state  # copy-on-write snapshot
	job.warp = _warp
	job.want_collision = l == 0 and _wants_collision(c)
	job.want_outlines = outlines and l == 0
	job.gen = int(_gen_of.get(c, 0))
	_submit(job)


func _new_job(_c: int, _l: int) -> CancellableJob:
	return CancellableJob.new()


func _submit(job: CancellableJob) -> void:
	var task: int = WorkerThreadPool.add_task(job.run, false, "sphere chunk")
	_jobs[job.chunk] = {"job": job, "task": task, "stamp": job.stamp}


func _apply(job: SphereChunkJob) -> void:
	super._apply(job)
	_loaded_gen[job.chunk] = int(job.get("gen"))
	_restarts.erase(job.chunk)


func _unload(c: int) -> void:
	_loaded_gen.erase(c)
	_restarts.erase(c)
	super._unload(c)


func _count(key: String) -> void:
	stats[key] = int(stats.get(key, 0)) + 1
