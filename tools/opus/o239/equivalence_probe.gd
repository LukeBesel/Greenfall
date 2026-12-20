extends GutTest
## O239 (not part of the suite): fast_fuzz's tick() against O041's original
## tick() on every recorded seed, base crew, O041 fix and every mutant. Each
## pair must give the same summary, the same fault lines and the same
## completion list. Env O239_EQ_MUT=0 skips the mutants.

const FastFuzz := preload("res://tools/opus/o239/fast_fuzz.gd")
const Mutants := preload("res://tools/opus/o239/mutants.gd")
const FixedCrew := preload("res://tools/opus/o239/o041/o041_crew.gd")


func _sig(f: Object) -> String:
	return "%s|%s|%s|%s" % [str(f.summary()), str(f.faults), str(f.completions.size()), str(f.cue_total)]


func test_equivalence() -> void:
	var g: SphereGrid = FastFuzz.new_grid()
	var seeds: Array = []
	for mix: String in ["paint", "edit", "reload"]:
		for s: int in [1, 2, 3, 4, 5, 6]:
			seeds.append([mix, s])
	seeds.append_array([["paint", 22], ["edit", 11], ["edit", 27], ["edit", 29], ["reload", 23], ["reload", 31], ["paint", 32]])
	var scripts: Array = [["base", null], ["fix", FixedCrew]]
	if OS.get_environment("O239_EQ_MUT") != "0":
		for n: String in Mutants.NAMES:
			scripts.append([n, Mutants.script_for(n)])
	var same := 0
	var slow_ms := 0.0
	var fast_ms := 0.0
	for sc: Array in scripts:
		for p: Array in seeds:
			var sigs: Array = []
			for fast: bool in [false, true]:
				var f = FastFuzz.make(g, int(p[1]), str(p[0]), self, sc[1])
				f.fast_tick = fast
				var t0 := Time.get_ticks_usec()
				f.run(4000.0)
				var ms := (Time.get_ticks_usec() - t0) / 1000.0
				if fast:
					fast_ms += ms
				else:
					slow_ms += ms
				sigs.append(_sig(f))
				f.crew.free()
			if sigs[0] == sigs[1]:
				same += 1
			else:
				print("[o239e] DIFF %s %s %d\n  orig %s\n  fast %s" % [sc[0], p[0], p[1], sigs[0], sigs[1]])
			assert_eq(sigs[1], sigs[0], "%s %s %d" % [sc[0], p[0], p[1]])
	print("[o239e] %d pairs identical of %d; original tick %.0f ms, fast tick %.0f ms" % [same, scripts.size() * seeds.size(), slow_ms, fast_ms])
