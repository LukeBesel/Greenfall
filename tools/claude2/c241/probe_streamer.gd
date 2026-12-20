extends SphereStreamer
## [C241] Instrumented production SphereStreamer. desired, _update_wants, _pump, _apply, _unload
## and rebuild run unchanged; only _start is mirrored (in Tally.start) so the job can be a ProbeJob
## (gated, fake or forced failure) and starts are counted. Never used by the game.

var tally: RefCounted


func desired() -> Dictionary:
	if tally.use_script:
		return tally.script_want.duplicate()
	return super.desired()


func _wants_collision(c: int) -> bool:
	if tally.use_script:
		return bool(tally.script_coll.get(c, false))
	return super._wants_collision(c)


func _start(c: int, l: int) -> void:
	_stamp += 1
	var job: SphereChunkJob = tally.new_job(c, l)
	job.chunk = c
	job.lod = l
	job.stamp = _stamp
	job.grid = grid
	job.terrain = terrain
	job.state = cells.state
	job.warp = _warp
	job.want_collision = l == 0 and _wants_collision(c)
	job.want_outlines = outlines and l == 0
	tally.submit(self, job)


func _apply(job: SphereChunkJob) -> void:
	tally.before_apply(self, job)
	super._apply(job)
	tally.after_apply(self, job)


func _unload(c: int) -> void:
	tally.on_unload(c)
	super._unload(c)


func _exit_tree() -> void:
	tally.release_all(self)
	super._exit_tree()
