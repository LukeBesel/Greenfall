extends RefCounted
## Dev, STAGED: crews of finished bases move on by themselves, on the real globe of any planet.
##   --fresh --orbit --no-intro --planet-start=<id> --walk-planets --walk-planets-crews --save-dir=NAME
## Every base is opened, all counted ground but a stretch round the last base is cleaned by the script,
## and each finished base gets two cleaners, the planet's own robot and a hauler. Then nobody touches
## anything: the crews must ride to the last base and clean it.

const TAG := "[crews-move]"
const Walk := preload("res://tools/walk_planets.gd")
const LEAVE := 40  # blocks left round the last base


static func run(so: SliceOrbit) -> void:
	var tree := so.get_tree()
	var sm := so.sites.sm
	var crew := so.crews.crew
	var fleet := so.w.get("fleet") as SphereFleet
	var last := sm.sites.size() - 1
	var all := sm.all_regions_count()
	GameState.flags["bench_tier"] = 2
	for i: int in range(1, sm.sites.size()):
		HubPlan.state(i)["woken"] = true
		FarYard.mark_built(i, "bot_bay")
		sm.built[i] = 1
	var left := 0
	for c: int in sm.regions[last]:
		if sm.cells.is_dirty(c) and sm.counts_for_pct(c, all) and crew.haul_land(int(sm.sites[last].cell), c).has(c):
			left += 1
			if left > LEAVE:
				so.crews.work_cell(c, 0.0)
		elif sm.cells.is_dirty(c):
			so.crews.work_cell(c, 0.0)
	for i: int in last:
		for c: int in sm.regions[i]:
			if sm.cells.is_dirty(c) and int(sm._region_of[c]) != last:
				so.crews.work_cell(c, 0.0)
	for u: Dictionary in crew.units.duplicate():
		crew.units.erase(u)
	var own := ""
	for t: Dictionary in Economy.robot_cfg["types"]:
		if t.get("planet", "") == sm.planet_id and t["role"] == "clean":
			own = str(t["id"])
	for i: int in range(1, last):
		var hub := int(sm.sites[i].cell)
		for t: String in ["scoopie", "scoopie", "haulbug"] + ([own] if own != "" else []):
			crew.spawn(t, 0, hub, hub)
	var end := int(sm.sites[last].cell)
	var before := _dirty(sm, last)
	print("%s %s: %.2f%% clean, %d blocks left at %s, %d robots at %d finished bases" % [TAG, sm.planet_id, sm.planet_fraction() * 100.0, before,
		so.sites.site_name(last), crew.units.size(), last - 1])
	Engine.time_scale = 8.0
	var t0 := float(GameState.stats.get("time_played", 0.0))
	while float(GameState.stats.get("time_played", 0.0)) - t0 < 600.0 and _dirty(sm, last) > 0:
		await tree.create_timer(5.0).timeout
	Engine.time_scale = 1.0
	var there := {}
	for u: Dictionary in crew.units:
		if int(u.hub) == end:
			there[u.type] = int(there.get(u.type, 0)) + 1
	print("%s %s after %.1f min: %d blocks left, robots now at %s: %s of %d" % [TAG, sm.planet_id, (float(GameState.stats.get("time_played", 0.0)) - t0) / 60.0,
		_dirty(sm, last), so.sites.site_name(last), str(there), crew.units.size()])
	Walk._check(int(there.get("scoopie", 0)) >= 2, "%s: cleaners of the finished bases came to the last one" % sm.planet_id)
	Walk._check(own == "" or int(there.get(own, 0)) >= 1, "%s: its own robot came too" % sm.planet_id)
	Walk._check(_dirty(sm, last) < before / 2, "%s: and they clean there (%d blocks before, %d now)" % [sm.planet_id, before, _dirty(sm, last)])


static func _dirty(sm: SiteManager, i: int) -> int:
	var n := sm.region_counts(i)
	return n.y - n.x
