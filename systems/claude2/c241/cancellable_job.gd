extends SphereChunkJob
## [C245] Prototype only, never used by the game. A chunk job the streamer can cancel while it
## runs. The production build loop is unchanged: once `cancelled` is set every further vertex is a
## placeholder (no terrain height, no noise walk, no wetness), so the worker reaches the end of
## run() in a fraction of the build time and its slot frees up. A cancelled result is never shown.
## `cancelled` is written on the main thread and read on the worker; a late read only delays the
## exit by one vertex.

var cancelled: bool = false
var gen: int = 0       # repair generation of the chunk when the job started
var skipped: int = 0   # placeholder vertices written after the cancel


func cancel() -> void:
	cancelled = true


func _vertex(d: Vector3, hint: int, full: bool) -> int:
	if cancelled:
		verts.append(Vector3.ZERO)
		normals.append(Vector3.UP)
		uv2.append(Vector2.ZERO)
		skipped += 1
		return verts.size() - 1
	return super._vertex(d, hint, full)
