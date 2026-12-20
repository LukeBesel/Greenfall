extends GutTest
## O244 priority fuzz sweep. Not part of the suite. Run:
##   godot --headless --path . -s addons/gut/gut_cmdln.gd -gtest=res://tools/opus/o244/measure.gd -gexit
## Env: O244_SEEDS (50), O244_FIRST (1), O244_STEPS (600), O244_LOG=1 prints the first faults with the last ops.

const Fuzz := preload("res://tools/opus/o244/priority_fuzz.gd")

var _g: SphereGrid
var _t: SphereTerrain


static func env(k: String, d: String) -> String:
	return OS.get_environment(k) if OS.has_environment(k) else d


func test_measure() -> void:
	_g = SphereGrid.new()
	_g.generate(5)
	_g.radius_m = SphereGrid.radius_for(5, 10.0)
	_t = SphereTerrain.new(_g, 7)
	var flags := GameState.flags.duplicate(true)
	var orbit := GameState.orbit.duplicate(true)
	var cur := {"cubes": GameState.get_currency("cubes").to_float(), "parts": GameState.get_currency("parts").to_float()}
	var tot := {}
	for s: int in range(int(env("O244_FIRST", "1")), int(env("O244_FIRST", "1")) + int(env("O244_SEEDS", "50"))):
		var f := Fuzz.new()
		f.build(self, _g, _t, s)
		for i: int in int(env("O244_STEPS", "600")):
			f.step()
		var row := f.row()
		row["seed"] = s
		print("O244ROW ", JSON.stringify(row))
		if env("O244_LOG", "0") == "1" and not f.faults.is_empty():
			for x: String in f.faults.slice(0, 5):
				print("O244F ", s, " ", x)
			print("O244OPS ", s, " ", " | ".join(f.ops.slice(maxi(0, f.ops.size() - 1), f.ops.size())))
		for k: String in row:
			if row[k] is int or row[k] is float:
				tot[k] = float(tot.get(k, 0.0)) + float(row[k])
		f.finish()
	print("O244TOT ", JSON.stringify(tot))
	GameState.flags = flags
	GameState.orbit = orbit
	for id: String in cur:
		GameState.currencies[id] = BigNum.from_float(float(cur[id]))
	assert_true(true)
