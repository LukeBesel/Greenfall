extends GutTest
## Rime: the marked workbench spot is inside the ship's long reach, so E there opened the flight list
## and the workbench could not be built. What Lumi stands closer to has E.


class World:
	extends Node3D
	var patch: Node3D


class Bench:
	extends SliceOrbit
	var spot := Vector3(4, 0, 0)

	func bench_position() -> Vector3:
		return spot

	func near_bench() -> bool:
		return (w.get("patch") as Node3D).global_position.distance_to(spot) < BENCH_RANGE


func test_the_nearer_one_has_the_key() -> void:
	var w := World.new()
	add_child_autofree(w)
	w.patch = Node3D.new()
	w.add_child(w.patch)
	var so: Bench = autofree(Bench.new())
	so.w = w
	so.globe = autofree(OrbitPlanet.new())
	var sites: OrbitSites = autofree(OrbitSites.new())
	sites.so = so
	sites.rocket_spot = Node3D.new()
	w.add_child(sites.rocket_spot)
	w.patch.global_position = Vector3(3.6, 0, 0)
	assert_true(sites._bench_nearer(), "at the bench")
	w.patch.global_position = Vector3(1.2, 0, 0)
	assert_false(sites._bench_nearer(), "at the ship, the bench still in reach")
	w.patch.global_position = Vector3(-3, 0, 0)
	assert_false(sites._bench_nearer(), "behind the ship")
