extends GutTest
## O045 scout: which bases of a seeded planet have water within reach. Not part of the suite.
const Fixture := preload("res://tools/opus/o045/bank_fixture.gd")

func test_scout() -> void:
	var fx := Fixture.new()
	fx.build(self, int(OS.get_environment("O045_PLANET") if OS.has_environment("O045_PLANET") else "4471"))
	var g := fx.globe.grid
	var st := fx.globe.cells.state
	print("O045S nbr_m %.2f hubs %d" % [g.distance_m(fx.home, g.neighbors(fx.home)[0]), fx.globe.planet.hubs.size()])
	var hubs: Array = Array(fx.globe.planet.hubs)
	for i: int in hubs.size():
		var h: int = hubs[i]
		var w := [0, 0, 0]
		for c: int in g.cells_around(h, 22):
			if st[c] == 5:
				var d := g.distance_m(c, h)
				if d < 100.0: w[0] += 1
				elif d < 200.0: w[1] += 1
				elif d < 380.0: w[2] += 1
		var near_hub := ""
		for j: int in hubs.size():
			if j != i:
				var d2 := g.distance_m(h, hubs[j])
				if d2 < 900.0:
					near_hub += " %d@%.0f" % [j, d2]
		print("O045S hub %d cell %d water <100 %d <200 %d <380 %d neighbours%s" % [i, h, w[0], w[1], w[2], near_hub])
	fx.free_all()
	assert_true(true)
