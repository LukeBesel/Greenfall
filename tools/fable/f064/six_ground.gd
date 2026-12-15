extends "res://tools/fable/f061/ground_probe.gd"
## [F064] The first six bases of Verdance where a new game puts them (the globe's own survey steps,
## see the F061 ground probe), the east bank's town, the bridge deck, and the walks between them
## measured on the land hexes. Read only: nothing here is used by the game.

var picks: Array[int] = []
var deck: Dictionary = {}
var _open := false


func build(planet_seed: int = 4471) -> void:
	super.build(planet_seed)
	var count := int(globe.spec.get("hub_count", 10))
	picks = globe._hub_picks(count)
	globe._second_on_shore(picks)
	var span: Dictionary = geo.get("bridge", {})
	var n := float(span.get("a", 0.0))
	var hint := home
	while not span.is_empty() and n <= float(span.get("b", 0.0)):
		hint = int(globe.planet.grid.nearest_from(BellfordRiver.to_dir(geo, (geo["N"] as Vector2) * n), hint))
		deck[hint] = true
		n += 0.5


## The hex of plan site `site` (data/planets.json verdance.hubs[].site).
func cell_of(site: int) -> int:
	return picks[site]


func passable(c: int) -> bool:
	return land(c) or (_open and deck.has(c))


## Metres of the shortest walk over land hexes, the repaired bridge included when `bridge`.
func foot_m(from: int, to: int, bridge: bool) -> float:
	_open = bridge
	var path := SpherePath.astar_grid(globe.grid, from, to, passable, 2000000)
	_open = false
	if path.size() < 2:
		return 0.0 if from == to else -1.0
	var m := 0.0
	for i: int in range(1, path.size()):
		m += globe.grid.distance_m(path[i - 1], path[i])
	return m


## The stops of the first six bases in main-path order, then the east bank's town.
## [{id, name, cell, east}]
func stops() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Dictionary in HubPlan.entries("verdance"):
		if int(e.get("order", 99)) <= HubPlan.main_total("verdance"):
			var c := cell_of(int(e["site"]))
			out.append({"id": str(e["id"]), "name": str(e.get("name", e["id"])), "cell": c, "east": east(c)})
	out.append({"id": "east_bank", "name": "East bank", "cell": east_town(), "east": true})
	return out


## {straight: [[m]], foot: [[m]]} between every two stops, the bridge repaired. -1: no way on foot.
func tables(with_foot: bool = true) -> Dictionary:
	var s := stops()
	var straight: Array = []
	var foot: Array = []
	for a: Dictionary in s:
		var row: Array[float] = []
		var frow: Array[float] = []
		for b: Dictionary in s:
			row.append(globe.grid.distance_m(int(a.cell), int(b.cell)))
			frow.append(foot_m(int(a.cell), int(b.cell), true) if with_foot else -1.0)
		straight.append(row)
		foot.append(frow)
	return {"stops": s, "straight": straight, "foot": foot}
