extends GutTest
## O239 probe (not part of the suite): time every O041 run and find when each
## known counterexample first shows. Env O239_SET=ledger|cex.
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o239/probe.gd -gexit

const Fuzz := preload("res://tools/opus/o239/o041/order_fuzz.gd")
const Measure := preload("res://tools/opus/o239/o041/measure_one.gd")


func _first(f: Fuzz, tag: String) -> float:
	for line: String in f.faults:
		if line.contains(tag):
			return float(line.get_slice(" ", 0).trim_prefix("t="))
	return -1.0


func test_probe() -> void:
	var g := Fuzz.new_grid()
	var runs: Array = []
	if OS.get_environment("O239_SET") != "cex":
		for mix: String in ["paint", "edit", "reload"]:
			for s: int in [1, 2, 3, 4, 5, 6]:
				runs.append([mix, s, false])
	if OS.get_environment("O239_SET") != "ledger":
		for p: Array in [["paint", 22], ["edit", 11], ["edit", 27], ["edit", 29], ["reload", 23], ["reload", 31], ["paint", 32]]:
			runs.append([p[0], p[1], false])
			runs.append([p[0], p[1], true])
	for r: Array in runs:
		var t0 := Time.get_ticks_usec()
		var f := Measure.one(g, int(r[1]), str(r[0]), 12, 900.0, 4000.0, self, bool(r[2]))
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		print("[o239] %s %d fixed=%s ms=%.0f end_t=%.0f ops=%d strokes=%d orphans=%d first_orphan=%.1f max_starve=%.0f faults=%d first_fault=%s" % [
			r[0], r[1], r[2], ms, f.t, f.ops.size(), f.strokes.size(), f.orphans, _first(f, "L5"), f.max_starve, f.faults.size(), f.faults[0] if not f.faults.is_empty() else ""])
		f.crew.free()
	pass_test("probe")
