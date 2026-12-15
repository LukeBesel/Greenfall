extends RefCounted
## F028 reference: the connectivity SphereCrew._completed_patch computes, as a
## plain flood fill over a painted set. Slow on purpose; the fast structure in
## systems/fable/f028/zone_patches.gd must agree with it after every change.

var grid: SphereGrid
var painted := {}  # cell -> true
var done := {}  # cell -> true
## Cells visited by floods since the last reset.
var flooded := 0


func _init(p_grid: SphereGrid) -> void:
	grid = p_grid


## The edge-connected patch of `seed`, sorted.
func patch_of(seed: int) -> PackedInt32Array:
	var patch := PackedInt32Array()
	if not painted.has(seed):
		return patch
	var seen := {seed: true}
	patch.append(seed)
	var i := 0
	while i < patch.size():
		var cell := patch[i]
		i += 1
		flooded += 1
		for nb: int in grid.neighbors(cell):
			if painted.has(nb) and not seen.has(nb):
				seen[nb] = true
				patch.append(nb)
	patch.sort()
	return patch


func open_in(seed: int) -> int:
	if not painted.has(seed):
		return -1
	var n := 0
	for c: int in patch_of(seed):
		if not done.has(c):
			n += 1
	return n


## Every patch as a sorted list, keyed by its smallest cell.
func partition() -> Dictionary:
	var out := {}
	var seen := {}
	for c: int in painted:
		if seen.has(c):
			continue
		var patch := patch_of(c)
		for m: int in patch:
			seen[m] = true
		out[patch[0]] = patch
	return out
