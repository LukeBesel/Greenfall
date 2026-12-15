extends RefCounted
## F153 | One yard holding four things at once across a single Continue: a robot waiting on the
## Bot Bay pad, a scratched CD that has been played, painted hexes whose work is not finished, and
## the crew called to that paint. Everything here is the game's own code on a small bare globe:
## SphereCrew, SphereFleet and BotBay (the paid order), Tunes (the disc), LockerItems and
## CradleMode.restore_locker (what Continue merges), SaveManager.migrate and GameState.
## The lab only builds the yard, saves it, builds it again from the save and counts.

const DISC := "dune_caravan"
const HUB := 100
const DT := 0.1


class Yard extends Node3D:
	var fleet: SphereFleet
	var _ruin_bits := {}


var host: Node
var grid: SphereGrid
var terrain: SphereTerrain
var cells: SphereCells
var crew: SphereCrew
var fleet: SphereFleet
var bay: BotBay
var yard: Yard
var lumi: Node3D
var paint: Array[int] = []
## One entry per "Area clean!" (the size of the finished patch), over every life of the yard.
var finished: Array[int] = []
var parts_before_order := 0.0
var order_parts := 0.0
## A SphereCrew subclass to build the yard with (the candidate in systems/fable/f153), or null.
var crew_script: Script = null


func _init(p_host: Node, p_grid: SphereGrid, p_terrain: SphereTerrain) -> void:
	host = p_host
	grid = p_grid
	terrain = p_terrain


func _build(saved_cells: Dictionary = {}) -> void:
	cells = SphereCells.new(grid.cell_count())
	if not saved_cells.is_empty():
		cells.apply_dict(saved_cells)
	var surface := SphereSurface.new(grid.radius_m)
	surface.height_fn = terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	yard = Yard.new()
	host.add_child(yard)
	crew = crew_script.new() if crew_script != null else SphereCrew.new()
	crew.visuals = false
	yard.add_child(crew)
	crew.setup(grid, cells, null, surface, SphereSwarm.new(surface))
	crew.hub_cell = HUB
	crew.depot_cell = HUB
	lumi = Node3D.new()
	yard.add_child(lumi)
	lumi.global_position = surface.ground(grid.centers[HUB])
	crew.focus = lumi
	crew.area_finished.connect(func(count: int) -> void: finished.append(count))
	fleet = SphereFleet.new()
	yard.fleet = fleet
	fleet.world = yard
	fleet.crew = crew
	yard.add_child(fleet)
	var frame := SphereGrid.frame(grid.centers[HUB])
	bay = BotBay.new()
	yard.add_child(bay)
	bay.setup(yard)
	bay.global_transform = Transform3D(frame * Basis(Vector3.UP, -PI * 0.5), lumi.global_position + frame * Vector3(8.0, 0.0, 7.6))
	var so := SliceOrbit.new()
	yard.add_child(so)
	so.w = yard
	so.crews = OrbitCrews.new()
	so.add_child(so.crews)
	so.crews.crew = crew
	so._queue_home_obstacles()


## A new game brought to the moment under test. `with` picks the ingredients (all four by default).
func fresh(with: Dictionary = {}) -> void:
	seed(153)
	finished.clear()
	GameState.new_game()
	GameState.flags["bench_tier"] = 2
	GameState.flags["research"] = {"done": [Research.robot_requirement("scoopie")]}
	GameState.flags["songs"] = {"found": ["sunbaked"], "first_cd": true, "scratched": [DISC] if with.get("disc", true) else []}
	CradleMode.profile = CradleMode.default_profile()
	_build()
	for i: int in 2:
		crew.spawn("scoopie", 1, HUB, HUB)
	paint.clear()
	if with.get("paint", true):
		var first: int = grid.cells_around(HUB, 2)[9]
		paint.append(first)
		for nb: int in grid.neighbors(first):
			if paint.size() < 4 and grid.distance_m(nb, HUB) > grid.distance_m(grid.neighbors(HUB)[0], HUB) * 1.5:
				paint.append(nb)
		for c: int in paint:
			crew.set_zone_cell("clean", c, true)
	GameState.currencies["cubes"] = fleet.build_cost("scoopie")
	GameState.currencies["parts"] = fleet.build_parts("scoopie").add_f(14.0)
	parts_before_order = GameState.get_currency("parts").to_float()
	order_parts = fleet.build_parts("scoopie").to_float()
	if with.get("robot", true):
		fleet.start_order(bay, "scoopie")
		fleet.advance_orders(SphereFleet.ASSEMBLY_SECONDS)
	else:
		GameState.spend("parts", fleet.build_parts("scoopie"))
	# The wardrobe went to the profile once already (an earlier Continue or flight).
	CradleMode.LockerItems.archive(CradleMode.profile, GameState.flags)


## What a save holds, after a trip through JSON as a file would give it.
func save() -> Dictionary:
	return JSON.parse_string(JSON.stringify({"game": GameState.to_dict(), "crew": crew.to_dict(), "cells": cells.to_dict(),
		"profile": CradleMode.profile}))


## Continue: the title archives the wardrobe from the save on disk, the save is loaded and
## migrated, the locker is restored, then the yard and its crew are built from the save.
func resume(snap: Dictionary) -> void:
	drop()
	seed(1530)
	CradleMode.profile = (snap["profile"] as Dictionary).duplicate(true)
	var on_disk: Dictionary = (snap["game"] as Dictionary).duplicate(true)
	CradleMode.LockerItems.archive(CradleMode.profile, on_disk.get("flags", {}))
	GameState.from_dict(SaveManager.migrate((snap["game"] as Dictionary).duplicate(true)))
	CradleMode.restore_locker()
	_build(snap["cells"])
	crew.from_dict(snap["crew"])


func drop() -> void:
	if is_instance_valid(yard):
		host.remove_child(yard)
		yard.free()


# --- What the player and the clock do -------------------------------------------------------

func release() -> bool:
	return fleet.release_order(bay, "scoopie")


func spend() -> bool:
	return Tunes.spend_scratched(DISC, false)


func dirty_paint() -> Array[int]:
	var out: Array[int] = []
	for c: int in paint:
		if cells.is_dirty(c):
			out.append(c)
	return out


func lumi_cleans(left: Array[int]) -> void:
	for c: int in left:
		cells.set_junk(c, 0.0)


func tick() -> void:
	for u: Dictionary in crew.robots():
		if u["bot"] != null:
			(u["bot"] as SphereBot).step(DT)
	crew.tick(DT)
	fleet.advance_orders(DT)


## Ticks until `stop` says so (or `most` ticks). Returns the ticks used.
func run(stop: Callable, most: int) -> int:
	var n := 0
	while n < most and not stop.call():
		tick()
		n += 1
	return n


func zone_left() -> int:
	return (crew.zones.get("clean", {}) as Dictionary).size()


func called() -> int:
	return int(crew.zone_crew("clean", HUB).get("called", 0)) if zone_left() > 0 else 0


# --- What can be counted afterwards ---------------------------------------------------------

func outcome() -> Dictionary:
	var later: Dictionary = CradleMode.LockerItems._merge(CradleMode.profile.get("locker", {}), GameState.flags, "0")
	return {
		"scoopies": fleet.count("scoopie"),
		"robots_built": int(GameState.stats.get("robots_built", 0)),
		"order_waiting": fleet.bay_orders().size(),
		"parts_paid": snappedf(parts_before_order - GameState.get_currency("parts").to_float(), 0.01),
		"disc_in_case": Tunes.held().count(DISC),
		"disc_plays": Tunes.play_count(DISC),
		"discs_played_stat": int(GameState.stats.get("scratched_cds_played", 0)),
		"disc_after_next_continue": (later["songs"]["scratched"] as Array).count(DISC),
		"paint_left": zone_left(),
		"paint_dirty": dirty_paint().size(),
		"paint_pending": crew._pending_area.size(),
		"area_clean_cues": finished.duplicate(),
	}
