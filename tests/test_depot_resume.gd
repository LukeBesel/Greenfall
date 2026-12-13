extends GutTest
## A loaded belt returns its unpaid cargo to the hopper in the start site's
## rotated frame. The world parents restored physics bales outside Stations.

class Yard extends Node3D:
	var depot := Node3D.new()
	var loose: Array[JunkCube] = []

	func add_cube(c: JunkCube) -> void:
		loose.append(c)
		add_child(c)


func test_orbit_station_restores_unpaid_cargo_on_the_actual_feeder() -> void:
	var yard := Yard.new()
	add_child_autofree(yard)
	yard.transform = Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(36, 81, -19))
	yard.add_child(yard.depot)
	yard.depot.transform = Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(5.5, 0, 3.5))
	var orbit := SliceOrbit.new()
	yard.add_child(orbit)
	orbit.w = yard
	var sites := OrbitSites.new()
	yard.add_child(sites)
	sites.so = orbit
	var original := GameState.world
	GameState.world = {"stations": {"conveyor": true, "held": [
		{"value": [2.9, 1], "crew_delivery": false}, {"value": [4.3, 1], "crew_delivery": true},
	]}}
	sites._build_stations()
	GameState.world = original
	assert_eq(yard.loose.size(), 2)
	for c: JunkCube in yard.loose:
		assert_true(sites.stations.conveyor.pad_contains(c.global_position), "on the rotated feeder")
		assert_false(c.claimed or c.carried, "available for pickup")
		assert_eq(c.has_meta("crew_delivery"), roundi(c.value.to_float()) == 43)
