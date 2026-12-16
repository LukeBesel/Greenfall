extends GutTest
const Ferry := preload("res://systems/field_relics.gd")
const Network := preload("res://systems/fable/f056/signal_network.gd")

func test_pre_reward_route() -> void:
	var grid := SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ,GlobeSpec.HEX_M)
	var home := grid.centers[100]
	var axis := SphereGrid.frame(home).x
	var net := Network.new(grid)
	for tier in range(1,6):
		var at_pad := net.lumi_mask(home,tier)
		var read := []
		for i in 3:
			var pt := Ferry.spot(home,axis,grid.radius_m,i)
			var road := home.rotated(axis,Ferry.DISTANCES[i]/grid.radius_m)
			read.append(at_pad.sees_dir(pt.normalized()))
			assert_true(net.lumi_mask(road,tier).sees_dir(pt.normalized()))
			assert_lt((road*grid.radius_m).distance_to(pt),52.0)
			assert_string_contains(str(Ferry.catalog()[i].hint),str(int(Ferry.DISTANCES[i])))
		print("F174 tier=",tier," pad=",read)
