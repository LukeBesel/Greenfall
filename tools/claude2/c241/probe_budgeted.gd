extends "res://systems/claude2/c241/budgeted_streamer.gd"
## [C245] The budgeted prototype under the same instrumentation as probe_streamer.gd.

var tally: RefCounted


func desired() -> Dictionary:
	if tally.use_script:
		return tally.script_want.duplicate()
	return super.desired()


func _wants_collision(c: int) -> bool:
	if tally.use_script:
		return bool(tally.script_coll.get(c, false))
	return super._wants_collision(c)


func _new_job(c: int, l: int) -> CancellableJob:
	return tally.new_job(c, l)


func _submit(job: CancellableJob) -> void:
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
