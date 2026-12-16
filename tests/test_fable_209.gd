extends "res://tests/test_zones_clear.gd"

func test_cluster_vs_route() -> void:
	var worst := 0.0
	var count := 0
	for up in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT]:
		var src := _g.cell_at_exact(up)
		var here := _g.centers[src]
		var crew := _crew(1)
		crew.blocked[_g.neighbors(src)[0]] = true
		var axis := SphereGrid.frame(here).x
		for degrees in [89,90,91]:
			var goal := _g.cell_at_exact(here.rotated(axis,deg_to_rad(degrees)))
			for dst in _g.neighbors(goal):
				var path := crew.route(src,dst,"clean")
				assert_false(path.is_empty())
				if path.is_empty(): continue
				var first: int = path[0] if path[0]!=src else path[1]
				assert_false(crew.blocked.has(first))
				var segment := _g.centers[first]
				for yaw in [-179,0,179]:
					var camera := SphereGrid.frame(here).rotated(here,deg_to_rad(yaw))
					var direct := Waypoint.home_direction(here,_g.centers[dst],camera)
					var via := Waypoint.home_direction(here,segment,camera)
					var expected := segment.slide(here).normalized()
					var rebuilt := camera.x*via.x+camera.z*via.y
					assert_lt(rad_to_deg(rebuilt.angle_to(expected)),0.01)
					worst=maxf(worst,absf(rad_to_deg(direct.angle_to(via))))
					count+=1
	print("F209 comparisons=",count," worst=",worst)
	assert_gt(worst,10.0)
