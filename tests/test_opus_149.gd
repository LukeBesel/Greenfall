extends GutTest
## O149 (docs/opus/O149.md): the last lake junk. Which lake cells with floating junk any base's
## Skimmers can ever serve (SphereCrew._free_target searches within region_m of the robot's hub:
## SphereWork.REGION_RINGS rings), and whether lake junk can hold back any completion count.

func test_lake_junk_coverage_on_every_planet() -> void:
	var ring_m: float = (SphereWork.REGION_RINGS + 0.5) * 17.35
	for pid: String in ["verdance", "ochre", "tidewell", "rime", "anvil"]:
		var spec: Dictionary = GlobeSpec.of(pid)
		var g := OrbitPlanet.new()
		add_child(g)
		if pid == "verdance":
			g.shore_v = JourneyGround.VERSION
			g.bellford_v = BellfordRiver.VERSION
		await g.build(int(spec.get("seed", 4471)), spec)
		var hubs: Array[int] = []
		for s: Dictionary in g.sites:
			hubs.append(int(s["cell"]))
		var count_region: Dictionary = {}
		for h: int in hubs:
			for c: int in g.grid.cells_around(h, SiteManager.REGION_RINGS):
				count_region[c] = true
		var lake_junk := 0
		var in_count_region := 0
		var served := 0
		var served_by: Dictionary = {}
		var land_counted := 0
		var cells: SphereCells = g.cells
		for c: int in g.grid.cell_count():
			if cells.state[c] != 5:
				if count_region.has(c) and (cells.flags[c] & SphereCells.F_HUB) == 0:
					land_counted += 1
				continue
			if cells.junk[c] <= SphereCells.CLEAN_LEFT:
				continue
			lake_junk += 1
			if count_region.has(c):
				in_count_region += 1
			var n := 0
			for h: int in hubs:
				if g.grid.distance_m(c, h) < ring_m:
					n += 1
			if n > 0:
				served += 1
			served_by[n] = int(served_by.get(n, 0)) + 1
		# No completion count includes a lake cell: the planet % is land only, and so is world_counts.
		var wc_land := 0
		for c: int in g.grid.cell_count():
			if cells.state[c] != 5 and (cells.flags[c] & SphereCells.F_HUB) == 0:
				wc_land += 1
		print("[o149] %s: lake cells with junk %d; inside the 18-ring count regions %d; within a Skimmer's %.0f m search of some base %d (by how many bases %s); never servable by any Skimmer %d; world_counts total %d = land non-hub %d" % [
			pid, lake_junk, in_count_region, ring_m, served, str(served_by), lake_junk - served, cells.world_counts.y, wc_land])
		assert_eq(cells.world_counts.y, wc_land, "lake cells are not in the world count")
		g.queue_free()
		await get_tree().process_frame
