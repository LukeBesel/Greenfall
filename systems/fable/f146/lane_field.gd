extends RefCounted
## [F146/F148] Walking distance and a dry bearing to the Garden Row service lane, from one search.
##
## refresh() runs the oracle once (about 0.4 s on Verdance for a 2.6 km reach: do it behind the
## loader or on a worker) and again only when the bridge opens.
## After that, metres(pos) and aim(pos) cost a handful of dictionary reads and at most LOOK dry-line
## tests: no search per frame, per metre or per hex.
##
## Not wired into the game. Proposed call sites are in docs/fable/F146.md.

const Oracle := preload("res://systems/fable/f146/dry_oracle.gd")
const LOOK := 6

var globe: OrbitPlanet
var town: Bellford
var oracle: Oracle
var open: bool = false
var built: bool = false
var build_ms: int = 0


func _init(p_globe: OrbitPlanet, p_town: Bellford, home: int) -> void:
	globe = p_globe
	town = p_town
	oracle = Oracle.new(globe, town, home)


## Call before a query. Cheap when nothing changed.
func refresh(bridge_open: bool) -> void:
	if built and bridge_open == open:
		return
	var t0 := Time.get_ticks_msec()
	open = bridge_open
	oracle.solve(open)
	built = true
	build_ms = Time.get_ticks_msec() - t0


func _cell(pos: Vector3) -> int:
	var c := globe.grid.cell_at_exact(pos)
	if oracle.dist.has(c):
		return c
	# On the deck Lumi stands over a water hex: count from the nearer end.
	if c >= 0 and open and oracle.west_end >= 0:
		var w := globe.grid.centers[oracle.west_end] * globe.grid.radius_m
		var e := globe.grid.centers[oracle.east_end] * globe.grid.radius_m
		return oracle.west_end if oracle.metres(oracle.west_end) + pos.distance_to(w) < oracle.metres(oracle.east_end) + pos.distance_to(e) else oracle.east_end
	return -1


## Metres Lumi must walk to the lane over dry ground and the open deck. INF: no dry way.
func metres(pos: Vector3) -> float:
	var c := _cell(pos)
	if c < 0:
		return INF
	var nxt: int = oracle.next.get(c, -1)
	if nxt < 0:
		return 0.0
	# Within the hex, measure to the next cell on the way, not from this hex's centre.
	var step := pos.distance_to(globe.terrain.ground(globe.grid.centers[nxt])) if not oracle.crosses_deck(c, nxt) else pos.distance_to(globe.terrain.ground(globe.grid.centers[c])) + oracle.deck_m
	return oracle.metres(nxt) + step


## {pos: where the arrow should aim, metres: walking distance left, deck: the way goes over the
## bridge next (hand over to Bellford.crossing_target), bank: the side the deck leads to}.
## Empty when there is no dry way from here.
func aim(pos: Vector3) -> Dictionary:
	var c := _cell(pos)
	if c < 0:
		return {}
	var way := PackedInt32Array([c])
	var at := c
	var deck := false
	var bank := ""
	while way.size() <= LOOK and oracle.next.has(at):
		var nxt: int = oracle.next[at]
		if oracle.crosses_deck(at, nxt):
			deck = true
			bank = "east" if nxt == oracle.east_end else "west"
			break
		way.append(nxt)
		at = nxt
	var left := metres(pos)
	if Bellford.deck_at(pos) or (deck and way.size() <= 2):
		return {"deck": true, "bank": bank if bank != "" else _far_bank(pos), "metres": left, "pos": pos}
	# The furthest cell ahead that Lumi can walk straight to with a metre of dry ground each side.
	var here := globe.grid.cell_at_exact(pos)
	for i: int in range(way.size() - 1, 0, -1):
		var spot := globe.terrain.ground(globe.grid.centers[way[i]])
		if town._dry_line(pos, spot, here):
			return {"deck": false, "bank": "", "metres": left, "pos": spot}
	if way.size() > 1:
		return {"deck": false, "bank": "", "metres": left, "pos": globe.terrain.ground(globe.grid.centers[way[1]])}
	# Standing in a lane hex beside the paint: step onto its centre, which is on the lane.
	return {"deck": false, "bank": "", "metres": 0.0, "pos": globe.terrain.ground(globe.grid.centers[c])}


func _far_bank(pos: Vector3) -> String:
	return "west" if oracle.metres(oracle.west_end) < oracle.metres(oracle.east_end) else "east"


## The bearing for a follower or the HUD: the dry aim, or the game's own crossing steps at the deck.
func heading(pos: Vector3, pad: Vector3) -> Vector3:
	var a := aim(pos)
	if a.is_empty():
		return pad
	if a.deck:
		var hop := town.crossing_target({"bank": a.bank}, pos)
		return hop.get("pos", pad)
	return a.pos


## Lucas, 15 Dec 2026: with the bridge down the arrow points at the bridge, not at the long walk
## round the river. From the far bank that is the dry line-up at the bridge's near end (the repair
## controls stand at the west end). Returns Vector3.INF when this rule does not apply.
func bridge_first(pos: Vector3) -> Vector3:
	if Bellford.bridge_fixed() or not Bellford.on_east(pos):
		return Vector3.INF
	var span: Dictionary = town.geo["bridge"]
	var normal: Vector2 = town.geo["N"]
	return town._bank_target(pos, town.world_at(normal * (float(span.b) + 3.0)))
