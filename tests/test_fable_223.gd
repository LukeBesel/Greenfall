extends GutTest
const Ferry := preload("res://systems/field_relics.gd")
const Network := preload("res://systems/fable/f056/signal_network.gd")

func test_optic_alternates() -> void:
	var old := GameState.flags
	var grid := SphereGrid.for_freq(GlobeSpec.VERDANCE_FREQ,GlobeSpec.HEX_M)
	var home := grid.centers[100]
	var axis := SphereGrid.frame(home).x
	for permanent in [false,true]:
		GameState.flags = {}
		assert_true(Ferry.reward("lenses"))
		var lost := 0
		for i in 20:
			GameState.flags = JSON.parse_string(JSON.stringify(GameState.flags))
			assert_false(Ferry.reward("lenses"))
			var net := Network.new(grid)
			var attached: bool = permanent or i%2==0
			for k in net.lumi_m.size():
				if attached and Codex.is_unlocked("relics:lenses"):
					net.lumi_m[k]+=40
				assert_eq(net.lumi_reach_m(k),Network.new(grid).lumi_reach_m(k)+(40.0 if attached else 0.0))
			var mark := home.rotated(axis,80.0/grid.radius_m)
			if not net.lumi_mask(home,0).sees_dir(mark): lost+=1
			assert_true(net.lumi_mask(mark,0).sees_dir(mark))
		print("F223 permanent=",permanent," lost=",lost)
		assert_eq(lost,0 if permanent else 10)
	GameState.flags=old

	for tier in range(5):
		var mask := Network.new(grid).lumi_mask(home,tier)
		var count := 0
		for i in 3:
			var pt := Ferry.spot(home,axis,grid.radius_m,i)
			if mask.sees_dir(pt.normalized()): count+=1
			var road := home.rotated(axis,Ferry.DISTANCES[i]/grid.radius_m)
			assert_true(Network.new(grid).lumi_mask(road,tier).sees_dir(pt.normalized()))
		print("F223 mask ",tier," visible=",count)
