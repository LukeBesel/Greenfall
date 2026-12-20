extends GutTest
## O239 (not part of the suite): which O041 ledger runs notice each planted
## cue fault (tools/opus/o239/mutants.gd). A run "kills" a mutant when the O041
## ledger assertions would fail: an L1-L4 line, cues != worked patches, or no
## completion. Prints one row per (mutant, mix, seed).
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o239/mutation_probe.gd -gexit

const FastFuzz := preload("res://tools/opus/o239/fast_fuzz.gd")
const Mutants := preload("res://tools/opus/o239/mutants.gd")


static func killed(f: Object) -> String:
	var lf: Array[String] = f.ledger_faults()
	if not lf.is_empty():
		return lf[0]
	if f.completions.size() == 0:
		return "no completion"
	if f.cue_total != f.worked():
		return "cues %d != worked %d" % [f.cue_total, f.worked()]
	return ""


func test_matrix() -> void:
	var g: SphereGrid = FastFuzz.new_grid()
	var names: Array = Mutants.NAMES if OS.get_environment("O239_MUT") == "" else OS.get_environment("O239_MUT").split(",")
	var seeds: Array = []
	for mix: String in ["paint", "edit", "reload"]:
		for s: int in [1, 2, 3, 4, 5, 6]:
			seeds.append([mix, s])
	for name: String in names:
		var kills := 0
		for p: Array in seeds:
			var t0 := Time.get_ticks_usec()
			var f = FastFuzz.make(g, int(p[1]), str(p[0]), self, Mutants.script_for(name))
			var stopped: bool = f.run_until(4000.0, func(x: Object) -> bool: return not x.ledger_faults().is_empty())
			if not stopped:
				for i: int in int(FastFuzz.LAG_S / FastFuzz.STEP_S) + 4:
					f.tick()
			var why := killed(f)
			if why != "":
				kills += 1
			print("[o239m] %s %s %d kill=%s t=%.0f ms=%.0f %s" % [name, p[0], p[1], why != "", f.t, (Time.get_ticks_usec() - t0) / 1000.0, why])
			f.crew.free()
		print("[o239m] %s killed by %d of %d" % [name, kills, seeds.size()])
	pass_test("matrix")
