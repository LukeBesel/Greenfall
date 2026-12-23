extends GutTest
## Tidewell's North Quay: the bin, its scale and the Bot Bay stood up to 9 m from where the player
## left them after Continue. The loading screen disables the world, which takes every body out of
## physics, so the far base's anchor search ran without the raft's deck and walls.


class QuietManager extends SiteManager:
	func _ready() -> void:
		pass


var _reach: Array


func before_each() -> void:
	_reach = [SiteReach._tree, SiteReach._play_us, SiteReach._since]


func after_each() -> void:
	SiteReach._tree = _reach[0]
	SiteReach._play_us = _reach[1]
	SiteReach._since = _reach[2]


## Builds North Quay, runs its probe and gives [depot anchor, walk grid, body modes changed for good].
func _probed(loading: bool) -> Array:
	var grid := SphereGrid.new()
	grid.radius_m = 2387.0
	var terrain := SphereTerrain.new(grid)
	terrain.set_noise(0.0, 1.0, 0.0, 1.0)
	var world := Node3D.new()
	if loading:
		world.process_mode = Node.PROCESS_MODE_DISABLED  # scenes/slice.gd while the globe builds
	add_child_autofree(world)
	var up := Vector3(0.3, 0.8, 0.2).normalized()
	var xf := Transform3D(SphereGrid.frame(up), up * terrain.R)
	var p := PlanetEnvs.build_site(world, {"planet": "tidewell", "hub_index": 1, "transform": xf}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	var sm := QuietManager.new()
	sm.planet_id = "tidewell"
	sm.globe = world
	sm.grid = grid
	sm.terrain = terrain
	sm.cells = SphereCells.new(1)
	sm.sites = [{"cells": PackedInt32Array()}, {"cells": PackedInt32Array()}]
	sm.prefabs = [null, p]
	sm.probe_at_once = true
	world.add_child(sm)
	await sm._probe_footprints(1, p)
	sm.probe_at_once = false
	var walk := sm.take_startup_walk(1)
	var kept := 0
	for b: Node in p.find_children("*", "PhysicsBody3D", true, false):
		if (b as CollisionObject3D).disable_mode != CollisionObject3D.DISABLE_MODE_REMOVE:
			kept += 1
	return [p.anchor_local("depot").origin, walk.grid.get("state") if walk else null, kept]


func test_the_yard_search_behind_the_loading_screen_sees_the_buildings() -> void:
	var live := await _probed(false)
	var loading := await _probed(true)
	assert_not_null(live[1])
	assert_eq(loading[0], live[0], "the depot stands where a flight there puts it")
	assert_true(loading[1] == live[1], "the same walkable ground")
	assert_eq(loading[2], 0, "the bodies get their own mode back")
