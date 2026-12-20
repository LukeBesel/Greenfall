extends RefCounted
## [C241] Counters and the deterministic frame driver shared by probe_streamer.gd (production)
## and probe_budgeted.gd (prototype). One Tally per streamer.
##
## Gated mode is the timing model: a job started in frame f lands in frame f + latency[lod]
## (a cancelled job lands in the next frame). Modelled worker time uses W_MS per LOD, the
## measured single-thread build medians (lab_basics.gd); a cancelled job costs the share of its
## latency that had passed.

const ProbeJob := preload("res://tools/claude2/c241/probe_job.gd")
const W_MS: Array[float] = [19.0, 6.5, 3.3]
const KIB: Array[float] = [171.0, 88.0, 44.0]
const KIB_COLL: float = 394.0
const STALE_LOD := 1
const COLL_MISSING := 2
const STALE_GEN := 4
const UNDONE := 8
const COLL_EXTRA := 16

var gated: bool = false           # jobs wait for release_due(); else they run as soon as started
var fake: bool = false            # one-triangle jobs
var fail_next: int = -1           # forced state: the next started job never sets `done`
var frame: int = 0
var latency: Array[int] = [2, 1, 1]
var gen_of: Dictionary = {}       # chunk -> repair generation (bumped by repair())
var use_script: bool = false      # scripted wants (abstract model) instead of desired()
var script_want: Dictionary = {}
var script_coll: Dictionary = {}
var log_applies: bool = false

var n_start: Array[int] = [0, 0, 0]
var n_apply: Array[int] = [0, 0, 0]
var n_unload: int = 0
var n_stale_lod: int = 0          # shown although job.lod != wanted LOD
var n_coll_missing: int = 0       # shown without the collision the chunk wants
var n_coll_extra: int = 0         # shown with collision nobody wants (freed by the next poll)
var n_stale_gen: int = 0          # shown although a repair happened after the job started
var n_undone: int = 0             # shown although the build never finished
var n_cancel_landed: int = 0
var work_ms: float = 0.0          # modelled worker time of every landed job (gated mode)
var useful_ms: float = 0.0        # modelled worker time of results shown with no stale flag
var built_us: int = 0             # native: build_us of every finished job
var shown_us: int = 0             # native: build_us of jobs shown with no stale flag
var apply_us: int = 0
var peak_pending: int = 0
var peak_jobs: int = 0
var peak_loaded: int = 0
var peak_job_bytes: int = 0
var apply_log: Array = []         # [frame, chunk, lod, flags]
var chunk_gen: Dictionary = {}    # chunk -> generation of the shown mesh
var _watch: Array = []
var _t0: int = 0
var _flags: int = 0


func new_job(c: int, l: int) -> ProbeJob:
	var job := ProbeJob.new()
	job.fake = fake
	job.fail_after = fail_next
	fail_next = -1
	job.t_gen = int(gen_of.get(c, 0))
	job.f0 = frame
	if gated:
		job.gate = Semaphore.new()
		job.due = frame + latency[l]
	return job


func submit(s: SphereStreamer, job: ProbeJob) -> void:
	# Gated jobs block their thread until released, so they run at high priority: the low
	# priority share of the pool is one thread on a 4-core machine.
	var task: int = WorkerThreadPool.add_task(job.run, gated, "c241 chunk")
	s._jobs[job.chunk] = {"job": job, "task": task, "stamp": job.stamp}
	n_start[job.lod] += 1
	if not gated and not fake:
		_watch.append(job)


func before_apply(s: SphereStreamer, job: ProbeJob) -> void:
	var c: int = job.chunk
	_flags = 0
	if int(s._want.get(c, -1)) != job.lod:
		n_stale_lod += 1
		_flags |= STALE_LOD
	var coll: bool = job.lod == 0 and s._wants_collision(c)
	if coll and job.faces.is_empty():
		n_coll_missing += 1
		_flags |= COLL_MISSING
	elif not coll and not job.faces.is_empty():
		n_coll_extra += 1
		_flags |= COLL_EXTRA
	if job.t_gen != int(gen_of.get(c, 0)):
		n_stale_gen += 1
		_flags |= STALE_GEN
	if not job.done:
		n_undone += 1
		_flags |= UNDONE
	_t0 = Time.get_ticks_usec()


func after_apply(_s: SphereStreamer, job: ProbeJob) -> void:
	apply_us += Time.get_ticks_usec() - _t0
	n_apply[job.lod] += 1
	chunk_gen[job.chunk] = job.t_gen
	if _flags & ~COLL_EXTRA == 0:
		useful_ms += W_MS[job.lod]
		shown_us += job.build_us
	if log_applies:
		apply_log.append([frame, job.chunk, job.lod, _flags])


func on_unload(c: int) -> void:
	n_unload += 1
	chunk_gen.erase(c)


func repair(s: SphereStreamer, chunks: PackedInt32Array) -> void:
	for c: int in chunks:
		gen_of[c] = int(gen_of.get(c, 0)) + 1
	s.rebuild(chunks)


## Opens the gate of every job that is due (or cancelled) and waits until those tasks finished,
## so the next _pump sees exactly the jobs the model says have landed.
func release_due(s: SphereStreamer, all: bool = false) -> void:
	for c: int in s._jobs:
		var job: ProbeJob = s._jobs[c]["job"]
		if job.gate != null and not job.released and (all or job.due <= frame or job.cancelled):
			job.released = true
			var share: float = 1.0
			if job.cancelled or job.due > frame:
				share = clampf(float(frame - job.f0) / float(maxi(1, job.due - job.f0)), 0.0, 1.0)
			if job.cancelled:
				n_cancel_landed += 1
			work_ms += W_MS[job.lod] * share
			job.gate.post()
	if gated or fake:
		for c: int in s._jobs:
			var job: ProbeJob = s._jobs[c]["job"]
			if job.gate == null or job.released:
				var task: int = s._jobs[c]["task"]
				while not WorkerThreadPool.is_task_completed(task):
					OS.delay_usec(20)


func release_all(s: SphereStreamer) -> void:
	for c: int in s._jobs:
		var job: ProbeJob = s._jobs[c]["job"]
		if job.gate != null and not job.released:
			job.released = true
			job.gate.post()


## One model frame: optional wants poll, release what is due, production pump.
func step(s: SphereStreamer, update: bool, apply_n: int = -1) -> void:
	frame += 1
	if update:
		s._update_wants()
	release_due(s)
	track(s)
	s._pump(s.apply_per_frame if apply_n < 0 else apply_n)
	track(s)


## One wants poll: a frame with the poll, then frames - 1 frames without (0.15 s at 60 fps = 9).
func poll(s: SphereStreamer, frames: int = 9) -> void:
	step(s, true)
	for i: int in frames - 1:
		step(s, false)


func track(s: SphereStreamer) -> void:
	peak_pending = maxi(peak_pending, s._pending.size())
	peak_jobs = maxi(peak_jobs, s._jobs.size())
	peak_loaded = maxi(peak_loaded, s._chunks.size())
	var b: int = 0
	for c: int in s._jobs:
		var job: ProbeJob = s._jobs[c]["job"]
		if fake:
			b += int((KIB_COLL if job.want_collision else KIB[job.lod]) * 1024.0)
		else:
			b += job_bytes(job)
	peak_job_bytes = maxi(peak_job_bytes, b)
	if not _watch.is_empty():
		var keep: Array = []
		for job: ProbeJob in _watch:
			if job.done:
				built_us += job.build_us
			else:
				keep.append(job)
		_watch = keep


static func job_bytes(job: SphereChunkJob) -> int:
	return job.verts.size() * 12 + job.normals.size() * 12 + job.uv2.size() * 8 + job.indices.size() * 4 + job.faces.size() * 12 + job.lines.size() * 12


## Frames until nothing is queued or in flight and a fresh poll queues nothing (wants polled
## every `update_frames` frames like _process does). -1 when the cap is hit.
func run_until_idle(s: SphereStreamer, update_frames: int = 9, cap: int = 200000) -> int:
	var f0: int = frame
	while frame - f0 < cap:
		if s._pending.is_empty() and s._jobs.is_empty():
			s._update_wants()
			if s._pending.is_empty():
				return frame - f0
		step(s, (frame - f0) % update_frames == update_frames - 1)
	return -1


func starts() -> int:
	return n_start[0] + n_start[1] + n_start[2]


func applies() -> int:
	return n_apply[0] + n_apply[1] + n_apply[2]


func stale() -> int:
	return n_stale_lod + n_coll_missing + n_stale_gen + n_undone


func row() -> String:
	return "starts %d applies %d unloads %d stale lod/coll/gen/undone %d/%d/%d/%d collx %d cancel %d work %.0f useful %.0f waste %.0f peak pend/jobs/loaded %d/%d/%d" % [
		starts(), applies(), n_unload, n_stale_lod, n_coll_missing, n_stale_gen, n_undone, n_coll_extra, n_cancel_landed,
		work_ms, useful_ms, work_ms - useful_ms, peak_pending, peak_jobs, peak_loaded]


func reset() -> void:
	n_start = [0, 0, 0]
	n_apply = [0, 0, 0]
	n_unload = 0
	n_stale_lod = 0
	n_coll_missing = 0
	n_coll_extra = 0
	n_stale_gen = 0
	n_undone = 0
	n_cancel_landed = 0
	work_ms = 0.0
	useful_ms = 0.0
	built_us = 0
	shown_us = 0
	apply_us = 0
	peak_pending = 0
	peak_jobs = 0
	peak_loaded = 0
	peak_job_bytes = 0
	apply_log.clear()
