extends GutTest
## O059 exploration: O059_CREW="near|far,seconds,seed" prints one line per rate.
const Rates := preload("res://tools/opus/o059/crew_rates.gd")

func test_explore() -> void:
	var p := OS.get_environment("O059_CREW").split(",")
	var near := p[0] == "near"
	var secs := float(p[1])
	var s := int(p[2])
	var g := Rates.new_grid()
	var rates: Array = [15.0, 30.0, 60.0, 120.0]
	if p.size() > 3:
		rates = Array(p[3].split(";")).map(func(x: String) -> float: return float(x))
	for hz: float in rates:
		var r := Rates.new()
		r.build(self, g, s, [["scoopie", 1], ["multibot", 0], ["scoopie", 3]], 1, near)
		var t0 := Time.get_ticks_msec()
		var out := r.run(secs, 1.0 / hz)
		print("[o059] %s hz=%d %s ms=%d" % [p[0], int(hz), JSON.stringify(out), Time.get_ticks_msec() - t0])
		r.close()
	pass_test("explored")
