extends GutTest
## O239 (not part of the suite): for F036's search on 6762a034,
##  1. control runs with the unchanged crew and with F036's Guarded crew are identical (so one
##     control per seed can serve both tests);
##  2. which seeds catch each planted fault (unguarded_crew.gd, lost_load_crew.gd).
## Env O239_PART=control|mutants, O239_MUT=unguarded|lost_load, O239_SEEDS=1,2,...

const Fixture := preload("res://tools/opus/o239/f036/bank_fixture.gd")
const Search := preload("res://tools/opus/o239/f036/preempt_search.gd")
const Guarded := preload("res://tools/opus/o239/f036/guarded_crew.gd")
const WORLD: Array[String] = ["east_junk", "east_bales", "east_paint", "reload"]
const STRANDED: Array[String] = ["east_cleaner", "east_driver", "east_loaded"]

var fx: Fixture


func before_all() -> void:
	fx = Fixture.new()
	fx.build(self)


func after_all() -> void:
	fx.free_all()


func before_each() -> void:
	GameState.flags = {}
	GameState.stats = {}
	GameState.currencies = {"cubes": BigNum.zero()}
	GameState._income_log = []


func _seeds() -> Array:
	var s := OS.get_environment("O239_SEEDS")
	var out: Array = []
	for x: String in (s if s != "" else "1,2,3,4,5,6").split(","):
		out.append(int(x))
	return out


func test_probe() -> void:
	var part := OS.get_environment("O239_PART")
	if part == "" or part == "control":
		for sv: int in _seeds():
			var p := Search.new(fx, self).plan(sv)
			var ex: Array = ["west_done"] if sv % 2 == 0 else []
			var t0 := Time.get_ticks_usec()
			var a := Search.new(fx, self).play(p, ex)
			var t1 := Time.get_ticks_usec()
			var b := Search.new(fx, self, Guarded).play(p, ex)
			print("[o239f] control seed %d same=%s done_at %.1f/%.1f paid %.2f/%.2f ms %.0f" % [sv, str(a) == str(b), a.done_at, b.done_at, a.paid, b.paid, (t1 - t0) / 1000.0])
	if part == "mutants":
		var name := OS.get_environment("O239_MUT")
		var script: GDScript = load("res://tools/opus/o239/f036/%s_crew.gd" % name)
		var search := Search.new(fx, self, script)
		for sv: int in _seeds():
			var extras: Array = WORLD + STRANDED
			if sv % 2 == 0:
				extras.append("west_done")
			var t0 := Time.get_ticks_usec()
			var r := search.compare(sv, extras)
			print("[o239f] %s stranded seed %d caught=%s ms %.0f faults %s" % [name, sv, not (r.faults as Array).is_empty(), (Time.get_ticks_usec() - t0) / 1000.0, str(r.faults)])
		for sv: int in [3, 4]:
			var t0 := Time.get_ticks_usec()
			var r := search.play(search.plan(sv), ["east_loaded", "reload"], 600.0)
			var caught: bool = not (r.faults as Array).is_empty() or absf(float(r.repair_paid) - float(r.repair_min)) > 0.001
			print("[o239f] %s loaded-trip seed %d caught=%s ms %.0f faults %s paid %.1f/%.1f" % [name, sv, caught, (Time.get_ticks_usec() - t0) / 1000.0, str(r.faults), r.repair_paid, r.repair_min])
	pass_test("probe")
