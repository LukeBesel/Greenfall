extends RefCounted
## [C241] Shared fixtures for the streaming lab (tests/test_c2_241.gd, tools/claude2/c241/lab_*.gd).

const Probe := preload("res://tools/claude2/c241/probe_streamer.gd")
const Budgeted := preload("res://tools/claude2/c241/probe_budgeted.gd")
const Tally := preload("res://tools/claude2/c241/tally.gd")
const SEED := 4471
const HOME := Vector3(0.2, 0.9, 0.3)
const TRI_PER_EDGE: Array[int] = [4, 2, 1]


## Verdance-sized world (level 7, 163,842 hexes, 642 chunks, R 1,840 m) by default.
static func world(level: int = 7, water_every: int = 0) -> Dictionary:
	var g: SphereGrid = SphereGrid.for_hex_size(level, 10.0)
	var t := SphereTerrain.new(g, SEED)
	var cells := SphereCells.new(g.cell_count())
	if water_every > 0:
		for i: int in range(0, g.cell_count(), water_every):
			cells.state[i] = 5
	return {"grid": g, "terrain": t, "cells": cells}


## quality: OrbitQuality preset (0 Low .. 3 Ultra). The far shell is not built (deferred).
## The streamer never runs _process: the harness drives it through its Tally.
static func streamer(parent: Node, w: Dictionary, quality: int = 1, script: Script = Probe, fake: bool = true, gated: bool = true) -> SphereStreamer:
	var s: SphereStreamer = script.new()
	var t := Tally.new()
	t.fake = fake
	t.gated = gated
	s.set("tally", t)
	s.set_process(false)
	parent.add_child(s)
	OrbitQuality.apply_streamer(s, quality, (w["grid"] as SphereGrid).radius_m)
	s.setup(w["grid"], w["terrain"], w["cells"], ShaderMaterial.new(), true)
	return s


static func home_dir(w: Dictionary) -> Vector3:
	var g: SphereGrid = w["grid"]
	return g.centers[g.cell_at(HOME)]


## Direction on the great circle through `d0` (orbit axis fixed), `ang` radians along.
static func orbit_dir(d0: Vector3, ang: float) -> Vector3:
	var axis: Vector3 = d0.cross(Vector3(0.31, -0.2, 0.93)).normalized()
	return d0.rotated(axis, ang)


static func at(w: Dictionary, d: Vector3, alt: float) -> Vector3:
	var t: SphereTerrain = w["terrain"]
	return t.ground(d) + d * alt


static func view(s: SphereStreamer, w: Dictionary, d: Vector3, alt: float) -> void:
	s.set_centre("view", at(w, d, alt), SphereStreamer.VIEW)


static func pct(sorted: Array, p: float) -> float:
	if sorted.is_empty():
		return 0.0
	return float(sorted[clampi(int(ceil(p * sorted.size())) - 1, 0, sorted.size() - 1)])


static func summary(vals: Array) -> String:
	var v: Array = vals.duplicate()
	v.sort()
	return "median %.2f p95 %.2f peak %.2f n %d" % [pct(v, 0.5), pct(v, 0.95), float(v[-1]) if not v.is_empty() else 0.0, v.size()]


## chunk -> [lod, has collision, triangles, vertex count]
static func loaded_map(s: SphereStreamer) -> Dictionary:
	var out: Dictionary = {}
	for c: int in s._chunks:
		var ch: Dictionary = s._chunks[c]
		var mesh: Mesh = (ch["node"] as MeshInstance3D).mesh
		var nv: int = (mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if mesh else 0
		out[c] = [int(ch["lod"]), ch["body"] != null, int(ch["tris"]), nv]
	return out


## [chunks at LOD 0, 1, 2, collision bodies, triangles, vertices]
static func totals(m: Dictionary) -> Array[int]:
	var out: Array[int] = [0, 0, 0, 0, 0, 0]
	for c: int in m:
		var e: Array = m[c]
		out[int(e[0])] += 1
		out[3] += 1 if bool(e[1]) else 0
		out[4] += int(e[2])
		out[5] += int(e[3])
	return out


static func expected_tris(w: Dictionary, c: int, lod: int) -> int:
	var g: SphereGrid = w["grid"]
	var n: int = 0
	for cell: int in g.cells_in_chunk(c):
		n += g.nbr_count[cell] * TRI_PER_EDGE[lod]
	return n


static func _hash(verts: PackedVector3Array, uv2: PackedVector2Array) -> int:
	return hash([verts.to_byte_array(), uv2.to_byte_array()])


## Hash of the shown mesh of chunk c (positions and owner/wetness channel).
static func chunk_hash(s: SphereStreamer, c: int) -> int:
	var mesh: Mesh = ((s._chunks[c] as Dictionary)["node"] as MeshInstance3D).mesh
	var a: Array = mesh.surface_get_arrays(0)
	return _hash(a[Mesh.ARRAY_VERTEX], a[Mesh.ARRAY_TEX_UV2])


## Hash of a production build of chunk c made now, on this thread, from the current cell state.
static func ref_hash(s: SphereStreamer, w: Dictionary, c: int, lod: int) -> int:
	var job := SphereChunkJob.new()
	job.chunk = c
	job.lod = lod
	job.grid = w["grid"]
	job.terrain = w["terrain"]
	job.state = (w["cells"] as SphereCells).state
	job.warp = s._warp
	job.run()
	return _hash(job.verts, job.uv2)


## Final-state invariants of an idle streamer. Returns one line per violation.
## Fixed point: the shown chunks are exactly desired() (LOD and collision); in real mode each
## mesh has the triangle count of its LOD and, with `hashes`, equals a fresh production build
## from the current cell state.
static func final_errors(s: SphereStreamer, w: Dictionary, hashes: bool = false) -> Array[String]:
	var err: Array[String] = []
	var t: RefCounted = s.get("tally")
	if not s._pending.is_empty() or not s._jobs.is_empty():
		err.append("not idle: pending %d jobs %d" % [s._pending.size(), s._jobs.size()])
	var want: Dictionary = s.desired()
	for c: int in want:
		if not s._chunks.has(c):
			err.append("chunk %d wanted at LOD %d, not shown" % [c, int(want[c])])
	for c: int in s._chunks:
		var ch: Dictionary = s._chunks[c]
		var lod: int = int(ch["lod"])
		if not want.has(c):
			err.append("chunk %d shown, not wanted" % c)
			continue
		if lod != int(want[c]):
			err.append("chunk %d shown at LOD %d, wanted %d" % [c, lod, int(want[c])])
		var coll: bool = lod == 0 and s._wants_collision(c)
		if coll != (ch["body"] != null):
			err.append("chunk %d collision %s, wanted %s" % [c, str(ch["body"] != null), str(coll)])
		if int(t.chunk_gen.get(c, 0)) != int(t.gen_of.get(c, 0)):
			err.append("chunk %d shows repair generation %d, current %d" % [c, int(t.chunk_gen.get(c, 0)), int(t.gen_of.get(c, 0))])
		if not bool(t.fake):
			if int(ch["tris"]) != expected_tris(w, c, lod):
				err.append("chunk %d LOD %d has %d triangles, expected %d" % [c, lod, int(ch["tris"]), expected_tris(w, c, lod)])
			if hashes and chunk_hash(s, c) != ref_hash(s, w, c, lod):
				err.append("chunk %d LOD %d geometry differs from a fresh build" % [c, lod])
	return err


## Unloads everything (view above shell_only_alt) and waits until idle: clears LOD hysteresis.
static func clear_history(s: SphereStreamer, w: Dictionary, d: Vector3) -> void:
	view(s, w, d, s.shell_only_alt + 400.0)
	var t: RefCounted = s.get("tally")
	t.run_until_idle(s)
