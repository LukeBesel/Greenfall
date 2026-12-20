class_name O044Crew
extends SphereCrew
## [O044] City-outward selection for unpainted cleaning, for the probe only. Nothing in the game
## uses it. The rule is F023's (fable/verdance-F021-e200112, systems/fable/f023/outward.gd, behind
## an idle_picker hook that this base does not have). Here it sits in _claim_in, on the plain
## search only, so that everything with a priority of its own keeps it: painted work, F021's
## sweep beside a finished patch, Bellford's preferred bank, the home survey and an uncalled
## cleaner keeping off painted tiles all pass a zone, an avoid set or bank_goal and are untouched.
## The same lines are the proposed diff in docs/opus/O044.md.
##
## After the plain search has picked a tile, find the innermost ring round the hub that still has
## free work the home crew may take. If the pick lies more than `band` rings outside it, take the
## free tile nearest the robot within the band instead (the crew's own search: claims, skips,
## water, the closed bridge, roads to the scale). If that finds nothing, keep the plain pick, so
## no robot idles that would work today. A cleaner sent by a direct order keeps working within
## STAY_RINGS of where it was sent (F021's "it finds work where it was sent").

var band: int = 2
const O044_STEP_M := 17.35  # one hex ring, as region_m() counts it (the diff calls it OUTWARD_STEP_M)
var outward_moves: int = 0  # picks replaced by a tile nearer the city
## [O044 rev 2] Below this share of free tiles among all the region's land cells the ground is
## sparse and the plain pick stands (O027 found -20% cleaning on 10%-dirty Rime ground without it).
var min_share: float = 0.2
var sparse_skips: int = 0
var _o044_ring_land: Dictionary = {}


## Names differ from the diff's (OUTWARD_STEP_M, outward_band, _free_rings) so this file still
## compiles on a tree with the diff applied. There the live rule is switched off and this one runs.
func _init() -> void:
	if "outward_band" in self:
		set("outward_band", -1)


func order(u: Dictionary, cell: int) -> void:
	super(u, cell)
	if int(u["job"]) == cell:
		u["sent_to"] = cell


func _claim_in(from: int, hub: int, lim: float, role: String, who: String, zone: Dictionary, avoid: Dictionary = {}, bank_goal: bool = false) -> int:
	var pick := super(from, hub, lim, role, who, zone, avoid, bank_goal)
	if pick < 0 or band < 0 or role != "clean" or hub != hub_cell or not zone.is_empty() or not avoid.is_empty() or bank_goal:
		return pick
	for u: Dictionary in units:
		if str(u["name"]) == who and u.has("sent_to") and grid.distance_m(pick, int(u["sent_to"])) < (STAY_RINGS + 0.5) * O044_STEP_M:
			return pick
	var free := _o044_free_rings(hub, lim, pick)
	var inner := 1 << 30
	for c: int in free:
		inner = mini(inner, int(free[c]))
	if free.is_empty() or roundi(grid.distance_m(pick, hub) / O044_STEP_M) <= inner + band:
		return pick
	var near := {}
	for c: int in free:
		if int(free[c]) <= inner + band:
			near[c] = true
	var land := 0
	for r: int in _o044_ring_land:
		land += int(_o044_ring_land[r])
	if float(free.size()) < min_share * float(land):
		sparse_skips += 1
		return pick  # sparse ground (little free work left anywhere in the region): the drive back costs more than it saves
	release(pick)
	var better := super(from, hub, lim, role, who, near)
	if better >= 0:
		outward_moves += 1
		return better
	_claimed[pick] = who
	return pick


## Free dirty land the home crew may take, by ring round the hub (the plain search's region:
## inside the radius or on a Bellford bank, the east bank only once the bridge is repaired).
func _o044_free_rings(hub: int, lim: float, keep: int) -> Dictionary:
	var out := {}
	_o044_ring_land.clear()
	var closed := crossing != null and not Bellford.bridge_fixed()
	var seen := {hub: true}
	var front := PackedInt32Array([hub])
	var steps := 0
	while not front.is_empty() and steps < 6000:
		var nxt := PackedInt32Array()
		for c: int in front:
			steps += 1
			if cells.state[c] != 5 and not cells.has_flag(c, SphereCells.F_HUB):
				var ring := roundi(grid.distance_m(c, hub) / O044_STEP_M)
				_o044_ring_land[ring] = int(_o044_ring_land.get(ring, 0)) + 1
			if cells.state[c] != 5 and cells.is_dirty(c) and (c == keep or not _claimed.has(c)) \
					and float(_skip.get(c, -1.0)) < _t and not cells.has_flag(c, SphereCells.F_HUB):
				out[c] = roundi(grid.distance_m(c, hub) / O044_STEP_M)
			for k: int in grid.nbr_count[c]:
				var j: int = grid.nbr[c * SphereGrid.MAX_N + k]
				if seen.has(j):
					continue
				seen[j] = true
				if closed and crossing.east.has(j):
					continue
				if grid.distance_m(j, hub) < lim or (crossing != null and crossing.includes(j)):
					nxt.append(j)
		front = nxt
	return out
