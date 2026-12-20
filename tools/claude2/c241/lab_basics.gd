extends GutTest
## [C241] Native baseline: chunk build and apply cost per LOD, result size, grid facts.
const Lab := preload("res://tools/claude2/c241/lab.gd")


func test_basics() -> void:
	var t0: int = Time.get_ticks_msec()
	var w: Dictionary = Lab.world(7, 97)
	gut.p("world ms %d chunks %d cells %d R %.1f" % [Time.get_ticks_msec() - t0, w.grid.chunk_count(), w.grid.cell_count(), w.grid.radius_m])
	var s = Lab.streamer(self, w)
	var d: Vector3 = Lab.home_dir(w)
	for alt: float in [6.0, 30.0, 400.0, 1400.0, 1600.0]:
		s.set_centre("view", Lab.orbit_pos(w, d, 0.0, alt), SphereStreamer.VIEW)
		var want: Dictionary = s.desired()
		var n: Array = [0, 0, 0]
		for c: int in want:
			n[int(want[c])] += 1
		gut.p("alt %.0f want %s horizon %.0f" % [alt, n, float(s.stats.get("horizon_m", 0))])
	# Build cost per LOD, real jobs run inline (single thread, no contention between jobs).
	var chunks: PackedInt32Array = w.grid.chunks_within(d, 600.0)
	for lod: int in 3:
		for coll: bool in [false, true]:
			if coll and lod > 0:
				continue
			var us: Array = []
			var bytes: Array = []
			for c: int in chunks.slice(0, 24):
				var job := SphereChunkJob.new()
				job.chunk = c
				job.lod = lod
				job.grid = w.grid
				job.terrain = w.terrain
				job.state = w.cells.state
				job.warp = s._warp
				job.want_collision = coll
				job.run()
				us.append(job.build_us / 1000.0)
				bytes.append(Lab.Probe.job_bytes(job) / 1024.0)
			gut.p("lod %d coll %s build ms: %s | result KiB: %s" % [lod, coll, Lab.summary(us), Lab.summary(bytes)])
	s.free()
	pass_test("measured")
