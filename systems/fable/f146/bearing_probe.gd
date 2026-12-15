extends RefCounted
## [F146] Every bank edge start, walked on the game's own Garden Row bearing and judged by the oracle.

const Fixture := preload("res://systems/fable/f146/journey_fixture.gd")
const Oracle := preload("res://systems/fable/f146/dry_oracle.gd")
const Follower := preload("res://systems/fable/f146/turn_follower.gd")
const GlimRoute := preload("res://systems/glim/glim_route.gd")


## The bearing the HUD strip, Juno's arrows and the Command arrow share (Waypoint.walk_heading
## without its 220 ms cache and node lookups).
static func game_heading(fx: Fixture) -> Callable:
	var route := GlimRoute.new()
	route.field = SphereField.new(fx.globe.grid, fx.globe.terrain, fx.globe.cells)
	route.terrain = fx.globe.terrain
	return func(here: Vector3) -> Vector3:
		if here.distance_to(fx.pad) < 150.0:
			return fx.pad
		return Waypoint.road_heading(route, here, fx.pad, fx.pad)


## {rows: [{bank, cell, end, walked_m, oracle_m, at, site}], counts: {end: n}, unreachable: n}
static func run(fx: Fixture, bridge_open: bool, every_cell: bool = false, heading := Callable(), stride: int = 1) -> Dictionary:
	fx.open_bridge(bridge_open)
	var oracle := Oracle.new(fx.globe, fx.town, fx.home)
	oracle.solve(bridge_open)
	var follower := Follower.new(fx.globe, fx.pad)
	if not heading.is_valid():
		heading = game_heading(fx)
	var starts: Dictionary = fx.bank_cells() if every_cell else fx.bank_edges()
	var rows: Array[Dictionary] = []
	var counts: Dictionary = {}
	var unreachable := 0
	var islands := PackedInt32Array()
	for bank: String in ["west", "east"]:
		var list: PackedInt32Array = starts[bank]
		for i: int in range(0, list.size(), stride):
			var c := list[i]
			var best := oracle.metres(c)
			if best == INF:
				unreachable += 1
				islands.append(c)
				continue
			var got: Dictionary = follower.walk(fx.ground(c), heading, best * 3.0 + 600.0)
			var key := "%s %s" % [bank, got.end]
			counts[key] = int(counts.get(key, 0)) + 1
			rows.append({"bank": bank, "cell": c, "end": got.end, "walked_m": got.walked_m, "oracle_m": best,
				"at": got.at, "site": fx.site_m(fx.ground(c)), "end_site": fx.site_m(got.at)})
	return {"rows": rows, "counts": counts, "unreachable": unreachable, "islands": islands, "sources": oracle.sources.size(), "expanded": oracle.expanded}


static func report(fx: Fixture, res: Dictionary, bridge_open: bool, list: int) -> void:
	var rows: Array[Dictionary] = res.rows
	print("[f146]  bridge %s: %d starts with a dry way, %d without; lane cells %d" % ["open" if bridge_open else "down", rows.size(), res.unreachable, res.sources])
	for c: int in res.islands:
		var at := fx.site_m(fx.ground(c))
		print("[f146]   no dry way: cell %d at site (%.0f, %.0f)" % [c, at.x, at.y])
	var keys: Array = res.counts.keys()
	keys.sort()
	for k: String in keys:
		print("[f146]   %-12s %d" % [k, res.counts[k]])
	var worst := 0.0
	var sum := 0.0
	var n := 0
	for r: Dictionary in rows:
		if r.end == "lane" and r.oracle_m > 50.0:
			var ratio: float = r.walked_m / r.oracle_m
			worst = maxf(worst, ratio)
			sum += ratio
			n += 1
	if n > 0:
		print("[f146]   arrived walks: mean %.2fx the oracle, worst %.2fx" % [sum / n, worst])
	var shown := 0
	for r: Dictionary in rows:
		if r.end != "lane" and shown < list:
			shown += 1
			print("[f146]   %s cell %d at site (%.0f, %.0f): %s after %.0f m at site (%.0f, %.0f); dry way is %.0f m" % [r.bank, r.cell, r.site.x, r.site.y, r.end, r.walked_m, r.end_site.x, r.end_site.y, r.oracle_m])


## The proposed bearing: the game's own while the bridge is open and it stays dry, the lane field
## otherwise (see docs/fable/F146.md).
static func field_heading(fx: Fixture, field: RefCounted) -> Callable:
	return func(here: Vector3) -> Vector3:
		field.refresh(Bellford.bridge_fixed())
		return field.heading(here, fx.pad)
