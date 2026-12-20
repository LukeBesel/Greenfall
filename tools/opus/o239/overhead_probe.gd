extends GutTest
## O239 (not part of the suite): how much of an O041 run is the crew and how
## much the ledger. The same seed twice: the fuzz tick, then only crew.tick
## with the same timeline applied.

const FastFuzz := preload("res://tools/opus/o239/fast_fuzz.gd")


func test_overhead() -> void:
	var g: SphereGrid = FastFuzz.new_grid()
	for p: Array in [["paint", 22], ["reload", 23], ["edit", 2], ["paint", 32]]:
		var f = FastFuzz.make(g, int(p[1]), str(p[0]), self)
		var t0 := Time.get_ticks_usec()
		f.run(4000.0)
		var full := (Time.get_ticks_usec() - t0) / 1000.0
		var end_t: float = f.t
		f.crew.free()
		var h = FastFuzz.make(g, int(p[1]), str(p[0]), self)
		t0 = Time.get_ticks_usec()
		while h.t < end_t:
			while h._op_i < h.ops.size() and float(h.ops[h._op_i]["t"]) <= h.t:
				h._apply(h.ops[h._op_i])
				h._op_i += 1
			h.crew.tick(FastFuzz.STEP_S)
			h.t += FastFuzz.STEP_S
		var bare := (Time.get_ticks_usec() - t0) / 1000.0
		print("[o239o] %s %d to t=%.0f: fuzz %.0f ms, crew only %.0f ms (ledger %.0f%%)" % [p[0], p[1], end_t, full, bare, 100.0 * (full - bare) / full])
		h.crew.free()
	pass_test("overhead")
