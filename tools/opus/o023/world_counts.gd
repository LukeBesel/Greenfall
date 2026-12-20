extends Node
## [O023] See launch.gd. Writes JSON after every planet and on exit.

var out_path: String = "user://o023_worlds.json"
var worlds: Dictionary = {}
var _seen: Dictionary = {}
var _t: float = 0.0


func _ready() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--o023-out="):
			out_path = a.split("=", true, 1)[1]
	get_tree().node_removed.connect(func(_n: Node) -> void: pass)


func _process(d: float) -> void:
	_t += d
	if _t < 2.0:
		return
	_t = 0.0
	var sc: Node = get_tree().current_scene
	if sc == null or _seen.has(sc.get_instance_id()):
		return
	var os_: OrbitSites = OrbitSites.of(sc)
	if os_ == null or os_.sm == null or os_.sm.cells == null:
		return
	var so: SliceOrbit = sc.get("orbit") as SliceOrbit
	if so == null or so.globe == null or so.globe.grid == null:
		return
	if BuildBudget.current != null:
		return
	_seen[sc.get_instance_id()] = true
	var sm: SiteManager = os_.sm
	var pid: String = sm.planet_id
	var counts: Vector2i = sm.planet_counts()
	var per_hub: Dictionary = {}
	if sm._reg_cells.size() != sm._region_of.size():
		sm._pack_regions()
	var water: int = 0
	var hubground: int = 0
	for k: int in sm._reg_cells.size():
		var ci: int = sm._reg_cells[k]
		var h: int = sm._reg_hub[k]
		if not per_hub.has(h):
			per_hub[h] = {"land": 0, "dirty": 0}
		if sm.cells.state[ci] == 5:
			water += 1
			continue
		if sm.cells.flags[ci] & SphereCells.F_HUB:
			hubground += 1
			continue
		per_hub[h]["land"] += 1
		if sm.cells.is_dirty(ci):
			per_hub[h]["dirty"] += 1
	var crew_rings: int = so.crews.crew.rings if so.crews and so.crews.crew else -1
	var robots: Array = []
	if so.crews and so.crews.crew:
		for u: Dictionary in so.crews.crew.robots():
			robots.append("%s t%d hub %d" % [u.type, u.tier, u.hub])
	var rec: Dictionary = {"planet": pid, "cells_total": so.globe.grid.cell_count(), "hubs": sm.sites.size(),
		"counted": counts.y, "clean": counts.x, "lake_cells_in_regions": water, "hub_ground": hubground,
		"per_hub": per_hub, "crew_rings": crew_rings, "robots": robots, "all_regions": sm.all_regions_count(),
		"gate": float(Homeward.planet_def(Homeward.planet_index(pid)).get("leave", {}).get("pct", -1.0)),
		"money": Currencies.local_name(), "t_play": float(GameState.stats.get("time_played", 0.0))}
	worlds[pid] = rec
	print("[o023] %s: counted %d (clean %d) over %d hubs, lake %d, hub ground %d, crew rings %d, %d robots" % [
		pid, counts.y, counts.x, per_hub.size(), water, hubground, crew_rings, robots.size()])
	_write()


func _write() -> void:
	var f := FileAccess.open(out_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(worlds, "  "))
		f.close()


func _exit_tree() -> void:
	_write()
