extends SphereStreamer
## [C241] Instrumented SphereStreamer for the streaming lab. Production `_update_wants`, `_pump`,
## `_apply`, `_unload`, `rebuild`, `desired` run unchanged; only `_start` is mirrored so the job can
## be a ProbeJob (gated / fake / forced failure) and so starts are counted. Never used by the game.

const ProbeJob := preload("res://tools/claude2/c241/probe_job.gd")

var gated: bool = false           # jobs wait for release(); else they run as soon as started
var fake_jobs: bool = false
var fail_next: int = -1           # forced state: next started job stops after N vertices
var snapshot_copy: bool = false   # experiment: private copy of cells.state per job
var frame: int = 0
var latency: Array[int] = [0, 0, 0]   # gate frames per LOD (deterministic model)
var gen: int = 0                  # bumped by the harness on every state change that needs a rebuild
var use_script: bool = false      # scripted wants (abstract model) instead of desired()
var script_want: Dictionary = {}
var script_coll: Dictionary = {}

var n_start: Array[int] = [0, 0, 0]
var n_apply: Array[int] = [0, 0, 0]
var n_drop: Array[int] = [0, 0, 0]
var n_unload: int = 0
var n_stale_lod: int = 0          # applied although job.lod != wanted LOD at apply time
var n_stale_coll: int = 0         # applied although job.want_collision != wanted at apply time
var n_stale_gen: int = 0          # applied although the state changed after the job started
var n_undone: int = 0             # applied although the job never finished (done == false)
var build_us: Array[int] = [0, 0, 0]
var apply_us: Array[int] = [0, 0, 0]
var apply_log: Array = []         # [frame, chunk, lod, flags] when log_applies
var log_applies: bool = false
var peak_pending: int = 0
var peak_jobs: int = 0
var peak_job_bytes: int = 0
var chunk_gen: Dictionary = {}    # chunk -> gen of the applied mesh
var _landed: Dictionary = {}      # task -> job (to classify drops)


func desired() -> Dictionary:
	if use_script:
		return script_want.duplicate()
	return super.desired()


func _wants_collision(c: int) -> bool:
	if use_script:
		return bool(script_coll.get(c, false))
	return super._wants_collision(c)


func _start(c: int, l: int) -> void:
	_stamp += 1
	var job := ProbeJob.new()
	job.chunk = c
	job.lod = l
	job.stamp = _stamp
	job.grid = grid
	job.terrain = terrain
	job.state = cells.state.duplicate() if snapshot_copy else cells.state
	job.warp = _warp
	job.want_collision = l == 0 and _wants_collision(c)
	job.want_outlines = outlines and l == 0
	job.fake = fake_jobs
	job.gen = gen
	job.fail_after = fail_next
	fail_next = -1
	if gated:
		job.gate = Semaphore.new()
		job.due = frame + latency[l]
	var task: int = WorkerThreadPool.add_task(job.run, false, "c241 chunk")
	_jobs[c] = {"job": job, "task": task, "stamp": _stamp}
	n_start[l] += 1


func _apply(job: SphereChunkJob) -> void:
	var c: int = job.chunk
	var flags: int = 0
	if int(_want.get(c, -1)) != job.lod:
		n_stale_lod += 1
		flags |= 1
	if job.want_collision != (job.lod == 0 and _wants_collision(c)):
		n_stale_coll += 1
		flags |= 2
	if int(job.get("gen")) != gen:
		n_stale_gen += 1
		flags |= 4
	if not job.done:
		n_undone += 1
		flags |= 8
	var t0: int = Time.get_ticks_usec()
	super._apply(job)
	apply_us[job.lod] += Time.get_ticks_usec() - t0
	build_us[job.lod] += job.build_us
	n_apply[job.lod] += 1
	chunk_gen[c] = int(job.get("gen"))
	_applied_stamp[job.stamp] = true
	if log_applies:
		apply_log.append([frame, c, job.lod, flags])


var _applied_stamp: Dictionary = {}
var _open: Dictionary = {}  # stamp -> lod of every job seen in flight


func _unload(c: int) -> void:
	n_unload += 1
	chunk_gen.erase(c)
	super._unload(c)


## Opens the gate of every job that is due and waits until those tasks finished, so the next
## production _pump sees exactly the jobs the model says have landed.
func release_due(all: bool = false) -> void:
	for c: int in _jobs:
		var job: ProbeJob = _jobs[c]["job"]
		if job.gate != null and not job.released and (all or job.due <= frame):
			job.released = true
			job.gate.post()
	for c: int in _jobs:
		var job: ProbeJob = _jobs[c]["job"]
		if job.gate == null or job.released:
			var task: int = _jobs[c]["task"]
			while not WorkerThreadPool.is_task_completed(task):
				OS.delay_usec(50)


## One model frame: optional wants update, release what is due, production pump.
func step(update: bool, apply_n: int = -1) -> void:
	frame += 1
	if update:
		_update_wants()
	if gated or fake_jobs:
		release_due()
	_track()
	_pump(apply_per_frame if apply_n < 0 else apply_n)
	_track()


func _track() -> void:
	peak_pending = maxi(peak_pending, _pending.size())
	peak_jobs = maxi(peak_jobs, _jobs.size())
	var b: int = 0
	for c: int in _jobs:
		var job: SphereChunkJob = _jobs[c]["job"]
		_open[job.stamp] = job.lod
		b += job_bytes(job)
	peak_job_bytes = maxi(peak_job_bytes, b)


static func job_bytes(job: SphereChunkJob) -> int:
	return job.verts.size() * 12 + job.normals.size() * 12 + job.uv2.size() * 8 + job.indices.size() * 4 + job.faces.size() * 12 + job.lines.size() * 12


## Deterministic settle: frames until nothing is pending or in flight (wants refreshed every
## `update_frames` frames like _process does). Returns frames used, -1 when the cap is hit.
func run_until_idle(update_frames: int = 9, cap: int = 100000) -> int:
	var f0: int = frame
	_update_wants()
	while not _pending.is_empty() or not _jobs.is_empty():
		if frame - f0 >= cap:
			return -1
		step((frame - f0) % update_frames == update_frames - 1)
	_update_wants()
	if not _pending.is_empty():
		return run_until_idle(update_frames, cap - (frame - f0)) + (frame - f0)
	return frame - f0


## Jobs that were started and thrown away (never applied).
func drops() -> Array[int]:
	var out: Array[int] = [0, 0, 0]
	for l: int in 3:
		out[l] = n_start[l] - n_apply[l]
	for c: int in _jobs:
		out[int((_jobs[c]["job"] as SphereChunkJob).lod)] -= 1
	return out


func counters() -> Dictionary:
	return {"start": n_start.duplicate(), "apply": n_apply.duplicate(), "drop": drops(), "unload": n_unload,
		"stale_lod": n_stale_lod, "stale_coll": n_stale_coll, "stale_gen": n_stale_gen, "undone": n_undone,
		"peak_pending": peak_pending, "peak_jobs": peak_jobs, "peak_job_bytes": peak_job_bytes}


func reset_counters() -> void:
	n_start = [0, 0, 0]
	n_apply = [0, 0, 0]
	n_unload = 0
	n_stale_lod = 0
	n_stale_coll = 0
	n_stale_gen = 0
	n_undone = 0
	build_us = [0, 0, 0]
	apply_us = [0, 0, 0]
	peak_pending = 0
	peak_jobs = 0
	peak_job_bytes = 0
	apply_log.clear()


## chunk -> [lod, has collision, triangles, vertex count]
func loaded_map() -> Dictionary:
	var out: Dictionary = {}
	for c: int in _chunks:
		var ch: Dictionary = _chunks[c]
		var mesh: ArrayMesh = (ch["node"] as MeshInstance3D).mesh
		var nv: int = (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if mesh else 0
		out[c] = [int(ch["lod"]), ch["body"] != null, int(ch["tris"]), nv]
	return out


## Stable hash of one loaded chunk's vertex positions (geometry equality across streamers).
func chunk_hash(c: int) -> int:
	if not _chunks.has(c):
		return 0
	var mesh: ArrayMesh = ((_chunks[c] as Dictionary)["node"] as MeshInstance3D).mesh
	var a: Array = mesh.surface_get_arrays(0)
	return hash([(a[Mesh.ARRAY_VERTEX] as PackedVector3Array).to_byte_array(), (a[Mesh.ARRAY_INDEX] as PackedInt32Array).to_byte_array(), (a[Mesh.ARRAY_TEX_UV2] as PackedVector2Array).to_byte_array()])


func _exit_tree() -> void:
	for c: int in _jobs:
		var job: ProbeJob = _jobs[c]["job"]
		if job.gate != null and not job.released:
			job.released = true
			job.gate.post()
	super._exit_tree()
