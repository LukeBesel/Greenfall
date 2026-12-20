extends "res://systems/claude2/c241/cancellable_job.gd"
## [C241] Chunk job double for the streaming lab. Never used by the game.
## Real mode: the production build, optionally held behind a gate so the harness decides when it
## lands. Fake mode: one triangle (plus its collision face when asked), so scheduler searches stay
## cheap. fail_after >= 0 (forced state): the build stops after that many vertices and never sets
## `done`, the partial result a script error on the worker thread leaves behind.

var gate: Semaphore = null
var fake: bool = false
var fail_after: int = -1
var t_gen: int = 0        # harness: repair generation of the chunk when the job started
var f0: int = 0           # harness: frame the job started
var due: int = 0          # harness: frame at which the gate opens
var released: bool = false


func run() -> void:
	if gate != null:
		gate.wait()
	if fake:
		verts = PackedVector3Array([Vector3(0, 0, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)])
		normals = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
		uv2 = PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
		indices = PackedInt32Array([0, 1, 2])
		if want_collision:
			faces = verts.duplicate()
		done = fail_after < 0
		return
	super.run()


func _vertex(d: Vector3, hint: int, full: bool) -> int:
	if fail_after >= 0 and verts.size() >= fail_after:
		# Forced failure: abort the build the way a runtime error does (run() cannot continue
		# past an invalid index, so `done` stays false).
		var boom := PackedByteArray()
		return boom[1 << 20]
	return super._vertex(d, hint, full)
