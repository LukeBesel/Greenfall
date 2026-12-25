class_name FarYard
extends Node3D
## [v10base] Every far base's own yard, on its landing pad (owner playtest 3 #104: "all bases need
## to have spots to build new workbench and locker and bot builder and all that"; #102/critic A:
## bales could not be sold away from home).
## A far base's pad is the same 21 m kit yard as base 1's, so its machines stand where base 1's do
## (site-local metres, the anchors of VerdanceSite.START_YARD_ANCHORS):
##   - a marked spot for the trash bin and its scale, where base 1's bay is (west side). Nothing
##     stands on landing (owner: "you build everything in the bases"). E there builds them for free:
##     a base where nothing can be sold has no way to pay for anything else;
##   - marked build spots (BuildSpot: hazard corners, dashed outline, the machine's picture sign)
##     for this base's workbench, locker and Bot Bay. E at a spot shows its price and builds it;
##     the machine then stands there and works like base 1's. As at home, the base's level opens
##     them (data/builds.json "far"): the Locker waits for the wake, which is level 2 (the workbench's menu, the Locker,
##     the Bot Bay's own screen: robots built there roll out at this base);
##   - a marked spot by the rocket for this base's Sled Post (systems/camp/sled_post.gd), where the
##     home yard's post stands. As at home it is offered once a hover-sled is owned.
## Built-state per base: HubPlan.state(site)["yard"][id] (saved with the orbit); the Bot Bay's is
## BotBay's own (GameState.orbit.bot_bays[site]). Prices: data/planets.json hub_defaults.yard.
## A base's yard is made the first time Lumi is there in a session and kept (a handful of nodes).
## Prefab planets (data/planets.json site_kit "prefab": Ochre, Tidewell, Rime, Anvil) have no 21 m
## kit yard: the bin stands on the built SitePrefab's "depot" anchor and the workbench's spot on its
## "bench" anchor; the Locker and Bot Bay spots go next to them. Each is moved, if it has to be, to
## the nearest spot in the prefab's clear core that Lumi can walk to (SiteReach's audit of the
## prefab's colliders) with a walking lane round it, off the rocket pad, and not cutting any other
## machine off (prefab_layout / pick_spots). The planet needs no hubs[] for this.
## Use: FarYard.attach(orbit_sites) after HubPurpose; FarYard.of(world).

const POLL_S: float = 0.5
## id -> [site-local position, yaw, footprint (x across, z deep; front +Z), sign id, E reach]
const SPOTS: Dictionary = {
	"bench": [Vector3(-8.0, 0, 7.5), PI * 0.5, Vector2(2.8, 1.6), "workbench", 3.0],
	"locker": [Vector3(8.5, 0, 0.2), -PI * 0.5, Vector2(1.9, 1.4), "locker", 2.4],
	"bot_bay": [Vector3(8.0, 0, 7.6), -PI * 0.5, Vector2(3.2, 2.6), "bot_bay", 2.6],
	"sled_post": [Vector3(9.3, 0, -3.6), 0.0, Vector2(1.6, 1.6), "", 2.2],  # the rocket pad + SledPost.POST; no sign: no picture of it, the prompt names it
}
const ORDER: Array[String] = ["bench", "locker", "bot_bay", "sled_post"]
## Spots whose sign post stands on the front corner away from the rocket. The Locker's stood 0.5 m
## from the line between the play camera and Lumi at the rocket's E spot (as after landing), its
## panel over him (tools/walk_bases.gd sightlines).
const SIGN_FAR_CORNER: Array[String] = ["locker"]

## [journey] The first rocket is built on the launch pad of the base the plan marks first_rocket
## (Garden Row: Lumi walks there, owner 8 Dec): a marked spot on its rocket pad while the story
## asks for it (flags.shuttle_plans) and no rocket stands. Its price is the Shuttle build's
## (data/camp.json), and building it is that build (YardBuilds "shuttle": ShuttleBuild raises it).
const ROCKET: String = "rocket"
const ROCKET_SIZE := Vector2(5.0, 6.0)  # as base 1's pad spot (Camp.SHUTTLE_SPOT)
const ROCKET_REACH: float = 4.0
const DEPOT_AT := Vector3(-8.0, 0, 2.0)
const BIN_AT := Vector3(-8.0, 0, -1.3)
const SIDE_YAW: float = PI * 0.5
## Prefab planets: the bin stands this far along the depot's +X (Verdance: BIN_AT - DEPOT_AT).
const BIN_OFF_M: float = 3.3
## Room the rocket takes round the rocket_pad anchor (it lands there), and Lumi's landing spot.
const ROCKET_R: float = 3.5
const LAND_R: float = 1.2
## Room the called hover-sled takes on its parking place beside the Sled Post (1.0 x 1.8 m).
const SLED_R: float = 1.0
## A spot may go this far past the clear core when the core has no room (reported as "far").
const PAST_CORE_M: float = 10.0

## The trash bin and its scale: the first thing built at a far base (HubPlan.chain), for free.
const BIN: String = "bin"
## GameState.orbit key: this planet's saved bases have their "bin" recorded (_keep_old_bins).
const BINS_KEPT: String = "yard_bins"

signal built(site: int, id: String)

var sites: OrbitSites
var so: SliceOrbit
var sm: SiteManager
var planet: String = "verdance"
var _t: float = 0.0
var _roots: Dictionary = {}   # site -> Node3D
var _bays: Dictionary = {}  # site -> the bin bay (its lamp follows the base's power)
var _depots: Dictionary = {}  # site -> Depot
var _models: Dictionary = {}  # "site:id" -> Node3D (the built machine)
var _e: Dictionary = {}       # "site:id" -> Node3D (the spot's E point)
var _bin_local := Transform3D(Basis(Vector3.UP, SIDE_YAW), BIN_AT)  # the bin Depot.seat_bin asks for
## Prefab planets: site -> pick_spots() result (site-local transforms), for the checks.
var layouts: Dictionary = {}


static func attach(p_sites: OrbitSites) -> FarYard:
	var y := FarYard.new()
	y.name = "FarYard"
	y.sites = p_sites
	y.so = p_sites.so
	y.sm = p_sites.sm
	y.planet = p_sites.sm.planet_id if p_sites.sm else "verdance"
	p_sites.add_child(y)
	FarYard._keep_old_bins()
	if y.sm and not PlanetCfg.uses_towns(y.planet):
		y.sm.landing_walk_ready.connect(y._on_landing_walk_ready)
	return y


static func of(world: Node) -> FarYard:
	var os_: OrbitSites = OrbitSites.of(world) if world else null
	return os_.get_node_or_null("FarYard") as FarYard if os_ else null


# --- State and prices --------------------------------------------------------------------------

static func is_built(site: int, id: String) -> bool:
	if id == "bot_bay":
		return BotBay.built(str(site))
	var st: Dictionary = HubPlan.peek(site)
	var y: Variant = st.get("yard", null)
	if y is Dictionary:
		return bool((y as Dictionary).get(id, false))
	if id == BIN:
		return false
	# A save from before the build spots: a woken base had its field bench for free.
	return id == "bench" and bool(st.get("woken", false))


## Saves from before the player built the bin: every base already visited keeps the one that stood.
static func _keep_old_bins() -> void:
	if GameState.orbit.has(BINS_KEPT):
		return
	GameState.orbit[BINS_KEPT] = true
	var all: Dictionary = HubPlan.all_state()
	for k: String in all:
		var site: int = int(k)
		if HubPlan.seen(site) or HubPlan.woken(site) or (all[k] is Dictionary and (all[k] as Dictionary).has("yard")):
			mark_built(site, BIN)


static func mark_built(site: int, id: String) -> void:
	var st: Dictionary = HubPlan.state(site)
	if not (st.get("yard") is Dictionary):
		st["yard"] = {"bench": is_built(site, "bench")}
	(st["yard"] as Dictionary)[id] = true
	if id == "bot_bay":
		BotBay.mark_built(str(site))
		Research.grant("salvage_logic")  # as the home Bot Bay: the first robot can be built here
	elif id == "locker":
		GameState.flags["locker_owned"] = true


## Far base `site`'s level as the build list counts it: 1 on arrival, 2 once its landmark is woken.
static func base_level(planet_id: String, site: int) -> int:
	if HubPlan.entry(planet_id, site).is_empty() or HubPlan.is_home(planet_id, site):
		return 2  # no landmark to wake here
	return 2 if HubPlan.woken(site) else 1


## Whether base `site`'s spot `id` waits for a higher base level (data/builds.json "far").
static func level_locked(planet_id: String, site: int, id: String) -> bool:
	return base_level(planet_id, site) < HubBuilds.far_level(id)


## Whether spot `id` is marked and sold at all: the Sled Post's waits for a hover-sled to call, as at home.
static func offered(id: String) -> bool:
	return id != SledPost.ID or GameState.level_of(HoverSled.UPGRADE_ID) > 0  # asked every frame: not owned_tier(), which works out the whole stat


static func cost(planet_id: String, id: String) -> Dictionary:
	var y: Variant = HubPlan.defaults(planet_id).get("yard", {})
	var c: Variant = (y as Dictionary).get(id, {}) if y is Dictionary else {}
	return c if c is Dictionary else {}


static func title(id: String) -> String:
	match id:
		BIN:
			return TranslationServer.translate("Trash bin")
		"bench":
			return TranslationServer.translate("Workbench")
		"locker":
			return TranslationServer.translate("Locker")
		"bot_bay":
			return TranslationServer.translate("Bot Bay")
		SledPost.ID:
			return TranslationServer.translate("Sled Post")
	return id


## [journey] The base whose pad takes the first rocket (data/planets.json hubs[].first_rocket), -1.
static func rocket_base(planet_id: String) -> int:
	for e: Dictionary in HubPlan.entries(planet_id):
		if bool(e.get("first_rocket", false)):
			return int(e.get("site", -1))
	return -1


## [journey] Whether base i's rocket spot is open: the story asks for the rocket, none stands yet.
static func rocket_wanted(planet_id: String, i: int) -> bool:
	if planet_id == "verdance" and Bellford.crossing_due():
		return false
	return i > 0 and i == rocket_base(planet_id) and bool(GameState.flags.get("shuttle_plans", false)) and not Hub.rocket_built()


# --- Where things are (for the card's beam, the checks) -----------------------------------------

## The far base Lumi is at, or -1 (home, or between bases).
func site() -> int:
	var s: int = _here()
	return s if s > 0 and _roots.has(s) else -1


## Whether Lumi is at a far base, whose machines have marked spots of their own.
static func at_far_base(world: Node) -> bool:
	var fy: FarYard = FarYard.of(world)
	return fy != null and fy.site() > 0


## The hub Lumi is at: HubPurpose's, or (a planet with no hubs[], where HubPurpose stands idle)
## the hub frame's, as HubPurpose reads it. -1 between hubs and in the hop.
func _here() -> int:
	if sites.purpose and sites.purpose.is_processing():
		return sites.purpose.site
	if sites.hop.flying or so.hub_frame == null:
		return -1
	return so.hub_frame.hub


## World point in front of base `i`'s spot `id` (where Lumi stands to press E), or null.
func spot_point(i: int, id: String) -> Variant:
	var e: Node3D = _e.get("%d:%s" % [i, id]) as Node3D
	return e.global_position if e and e.is_inside_tree() else null


## Where a hover-sled called to base `i`'s Sled Post parks, built or not (its world transform), or null.
func sled_park(i: int) -> Variant:
	var e: Node3D = _e.get("%d:%s" % [i, SledPost.ID]) as Node3D
	return (e.get_parent() as Node3D).global_transform * Transform3D(Basis(), SledPost.PARK - SledPost.POST) if e and e.is_inside_tree() else null


## The built workbench of the far base Lumi is at, else null.
func bench_point() -> Variant:
	var i: int = site()
	if i < 0 or not FarYard.is_built(i, "bench"):
		return null
	var m: Node3D = _models.get("%d:bench" % i) as Node3D
	return m.global_position if m and m.is_inside_tree() else null


## The trash bin of the far base Lumi is at or near (where the chest is emptied and bales are
## sold), else null: the nearest far yard's within NEAR_BIN_M.
const NEAR_BIN_M: float = 450.0


func bin_point() -> Variant:
	var p: Node3D = so.w.get("patch") as Node3D
	if p == null:
		return null
	var best: Variant = null
	var bd: float = NEAR_BIN_M
	for i: int in _depots:
		var d: Depot = _depots[i] as Depot
		if d and d.is_inside_tree():
			var m: float = d.global_position.distance_to(p.global_position)
			if m < bd:
				bd = m
				best = d.bin_world()
	return best


## Base i's scale and bin, or null while they aren't built.
func depot(i: int) -> Depot:
	var d: Depot = _depots.get(i) as Depot
	return d if d and d.standing else null


## Base i's bin and scale whether they are built or still a marked spot (what must stay clear).
func depot_spot(i: int) -> Depot:
	return _depots.get(i) as Depot


## Whether base i's yard is laid out and its trash bin is still only a marked spot.
func bin_waits(i: int) -> bool:
	var d: Depot = _depots.get(i) as Depot
	return d != null and not d.standing


## The next thing to build at base i that the base's chain asks for ("" when none).
func spot_node(i: int, id: String) -> Node3D:
	var r: Node3D = _roots.get(i) as Node3D
	return r.get_node_or_null("Spot_%s/BuildSpot_%s" % [id, id]) as Node3D if r else null


## Whether base i's yard has ground for `id`. Only the Sled Post is left out of a prefab yard without room
## (pick_spots), and never one that is paid for (_make).
func has_room(i: int, id: String) -> bool:
	return not layouts.has(i) or (layouts[i] as Dictionary).has(id)


# --- SitePrefab's anchor calls, for Depot.seat_bin ------------------------------------------------

func anchor(nm: String) -> Variant:
	return self if nm == "bin" else null


func anchor_local(_nm: String) -> Transform3D:
	return _bin_local


# --- Prefab planets: where the yard goes ---------------------------------------------------------

const LAYOUT_KEYS: Array[String] = ["depot", "bin", "bench", "locker", "bot_bay", "sled_post"]


## Room (m) kept round each machine for spacing: its footprint (SiteReach.FOOT) or, for a build
## spot, half the marked spot's diagonal, whichever is more.
static func spot_r(id: String) -> float:
	var r: float = SiteReach.foot(id)
	if SPOTS.has(id):
		r = maxf(r, ((SPOTS[id] as Array)[2] as Vector2).length() * 0.5)
	return r


## Where Lumi stands for E at build spot `id`, from the middle of the spot.
static func e_local(id: String) -> Vector3:
	return Vector3(0, 0, ((SPOTS[id] as Array)[2] as Vector2).y * 0.5 + 0.9)


## A far base's yard on a prefab planet, site-local: {depot, bin, bench, locker, bot_bay, sled_post:
## Transform3D (y on the prefab's floor or the ground), moved, far: PackedStringArray}. Walkable
## ground is SiteReach's audit of the prefab's colliders (the same walk --site-reach checks).
## `post_paid`: see pick_spots. A coroutine. Discard both searches if the prefab was removed or rebuilt.
static func prefab_layout(p: SitePrefab, terrain: SphereTerrain, walk: SiteReach.LandingWalk = null, post_paid: bool = false) -> Dictionary:
	if not SiteReach._alive(p) or not SiteReach._alive(p.content) or terrain == null:
		return {}
	var content := p.content
	var r: Dictionary = walk.grid_for(p, terrain) if walk else {}
	if DevHooks.has("load-report"):
		print("[faryard] %s landing grid: %s" % [p.site_id, "fresh audit" if r.is_empty() else "reused"])
	if r.is_empty():
		r = await SiteReach.audit(p, terrain)
	if r.is_empty() or not SiteReach._same_build(p, content):
		return {}
	var others: Array = []  # the prefab's other machines (door, a builder's own anchors) keep their room
	for nm: String in p.anchor_names():
		if not (nm in ["depot", "bench", "rocket_pad"]):
			others.append([p.anchor_local(nm).origin, SiteReach.foot(nm)])
	var lay: Dictionary = await pick_spots(p.anchor_local("depot"), p.anchor_local("bench"), p.anchor_local("rocket_pad"),
		others, r["state"], int(r["n"]), maxf(p.clear_core_m, 9.0), p, content, post_paid)
	if lay.is_empty() or not SiteReach._same_build(p, content):
		return {}
	for k: String in LAYOUT_KEYS:
		if not lay.has(k):
			continue  # no room for a Sled Post
		var xf: Transform3D = lay[k]
		xf.origin.y = floor_y(p, terrain, xf.origin)
		lay[k] = xf
	return lay


## Site-local height Lumi stands at over (x, z): the prefab's own floor within
## SiteReach.FLOOR_UP_M over the ground (decks, plated pads), else the ground.
static func floor_y(p: SitePrefab, terrain: SphereTerrain, local: Vector3) -> float:
	var up: Vector3 = (p.global_transform * Vector3(local.x, 0, local.z)).normalized()
	var g: Vector3 = terrain.ground(up)
	var top: Vector3 = g
	var ray := PhysicsRayQueryParameters3D.create(g + up * SiteReach.FLOOR_UP_M, g - up * 0.5)
	var ex: Array[RID] = []
	for k: int in 4:
		ray.exclude = ex
		var rh: Dictionary = p.get_world_3d().direct_space_state.intersect_ray(ray)
		if rh.is_empty():
			break
		if rh["collider"] is Node and p.is_ancestor_of(rh["collider"] as Node):
			if ((rh["position"] as Vector3) - g).dot(up) > 0.0:
				top = rh["position"]
			break
		ex.append(rh["rid"])
	return (p.global_transform.affine_inverse() * top).y


## Where the depot (and its bin), the workbench, the Locker, the Bot Bay and the Sled Post go, given the prefab's
## depot / bench / rocket_pad anchors (site-local), the room other machines keep ([pos, radius]),
## and SiteReach.audit's walk grid (state: 3 = free and reached from the landing spot). Each
## starts at its anchor (the Locker beside the bench, the Bot Bay beside the depot, away from its
## bin; the Sled Post beside the rocket, as at home) and moves, if it has to, ring by ring to the nearest spot that is
##   - within `core` m of the yard's centre (the clear core; else up to PAST_CORE_M past it, "far"),
##   - on reachable ground under its whole footprint, its E point (where Lumi stands) too,
##   - a walking lane (SiteReach.LANE_M) clear of the rocket, the landing spot and every machine,
##   - not cutting Lumi's walk off from any machine reached before it stood there.
## The Sled Post comes last, so the others stand where they would without it, and is left out when
## no spot is free. One that is paid for (`post_paid`) then takes the nearest spot Lumi can walk to
## without the lane and without open ground for the sled (a call finds that by itself, SledCall).
## A moved machine faces the yard's centre. Returns {depot, bin, bench, locker, bot_bay, sled_post:
## Transform3D, moved, far: PackedStringArray}. A coroutine (yields on SiteReach's frame budget).
static func pick_spots(dep: Transform3D, bench: Transform3D, pad: Transform3D, others: Array,
		state: PackedByteArray, n: int, core: float, site: SitePrefab = null, content: Node3D = null, post_paid: bool = false) -> Dictionary:
	var in_world := site != null
	var centre: Vector3 = site.yard_frame.origin if in_world else Vector3.ZERO
	var land: Vector3 = pad * Vector3(4.5, 0, 3.0)
	var reach_at := func(l: Vector3) -> bool:
		var ix: int = int(round((l.x + SiteReach.HALF_M) / SiteReach.STEP))
		var iz: int = int(round((l.z + SiteReach.HALF_M) / SiteReach.STEP))
		return ix >= 0 and iz >= 0 and ix < n and iz < n and state[iz * n + ix] == 3
	var placed: Array = [[land, LAND_R], [Vector3(pad.origin.x, 0, pad.origin.z), ROCKET_R]]
	placed.append_array(others)
	var e_points: Array[Vector3] = []  # where Lumi stands at the machines placed so far
	var out: Dictionary = {}
	var moved := PackedStringArray()  # (packed arrays are values: kept here, put in `out` at the end)
	var far := PackedStringArray()
	var want: Dictionary = {"depot": dep, "bench": bench}
	for id: String in ["depot", "bench", "locker", "bot_bay", SledPost.ID]:
		var pref: Transform3D
		match id:
			"locker":  # beside the workbench
				pref = (out["bench"] as Transform3D) * Transform3D(Basis(), Vector3(3.6, 0, 0))
			"bot_bay":  # beside the depot, on the side away from its bin
				pref = (out["depot"] as Transform3D) * Transform3D(Basis(), Vector3(-4.6, 0, 0))
			SledPost.ID:
				pref = pad * Transform3D(Basis(), SledPost.POST)
			_:
				pref = want[id]
		pref.origin.y = 0.0
		var before: Array = SiteReach._reached(state, n, placed, land)
		var got: Array = []  # [xf, discs]
		var tries: Array = [[core, false], [core + PAST_CORE_M, false]]  # [how far out, tight: without the lane]
		if id == SledPost.ID and post_paid:
			tries.append_array([[core, true], [core + PAST_CORE_M, true]])
		for t: Array in tries:
			var lim: float = t[0]
			var rr: float = 0.0
			while got.is_empty() and rr <= lim * 2.0:
				var k_n: int = 1 if rr == 0.0 else maxi(8, int(TAU * rr / SiteReach.STEP))
				for k: int in k_n:
					if SiteReach._due():
						await SiteReach._pause("far yard")
						if in_world and not SiteReach._same_build(site, content):
							return {}
					var c: Vector3 = pref.origin + Vector3(cos(TAU * k / k_n), 0, sin(TAU * k / k_n)) * rr
					var offset := Vector2(c.x - centre.x, c.z - centre.z)
					if offset.length() > lim:
						continue
					var b: Basis = pref.basis if rr == 0.0 or offset.length() < 1.0 \
						else Basis(Vector3.UP, atan2(-offset.x, -offset.y))
					var discs: Array = _spot_discs(id, Transform3D(b, c), reach_at, placed, e_points, bool(t[1]))
					if discs.is_empty():
						continue
					var trial: Array = placed.duplicate()
					trial.append_array(discs)
					var after: Array = SiteReach._reached(state, n, trial, land)
					var ok: bool = true
					for j: int in after.size():
						if (j < before.size() and bool(before[j]) and not bool(after[j])) or (j >= before.size() and not bool(after[j])):
							ok = false
							break
					if ok:
						got = [Transform3D(b, c), discs]
						break
				rr += SiteReach.STEP
			if not got.is_empty():
				if bool(t[1]):
					far.append(id + "(no lane)")
				elif lim > core:
					far.append(id)
				break
		if got.is_empty():  # no room anywhere near: it stays on its anchor (reported)
			far.append(id + "(no room)")
			if id == SledPost.ID:
				continue  # nobody needs it to play on (Juno calls the sled too): none, not one inside a wall
			got = [pref, [[pref.origin, spot_r(id)]]]
		var xf: Transform3D = got[0]
		out[id] = xf
		if id == "depot":
			out["bin"] = Transform3D(xf.basis, (got[1] as Array)[1][0] if (got[1] as Array).size() > 1 else xf * Vector3(BIN_OFF_M, 0, 0))
		if (id == "depot" or id == "bench") and xf.origin.distance_to(pref.origin) > 0.01:
			moved.append(id)
		placed.append_array(got[1])
		if SPOTS.has(id):
			e_points.append(xf * e_local(id))
	out["moved"] = moved
	out["far"] = far
	return out


## The discs [pos, radius] a machine at xf takes, if it fits there (else []): on reachable ground
## under its footprint, its E point reachable, a lane clear of everything placed. The depot brings
## its bin (on its +X, or its -X when that side has no room). The Sled Post needs open ground for the
## sled it calls, too: not kept as a disc, because a parked sled stops nobody. But it takes E within
## HoverSled.REACH, so it parks further than that from the other machines' `e_points`. `tight` (a Sled Post
## that is paid for): only off the other machines, its E point too, no lane and no ground for the sled.
static func _spot_discs(id: String, xf: Transform3D, reach_at: Callable, placed: Array, e_points: Array[Vector3], tight: bool = false) -> Array:
	var spaced := func(l: Vector3, rad: float) -> bool:
		for q: Array in placed:
			var qp: Vector3 = q[0]
			if Vector2(qp.x - l.x, qp.z - l.z).length() < rad + float(q[1]) + (0.0 if tight else SiteReach.LANE_M):
				return false
		return true
	var fits := func(l: Vector3, rad: float) -> bool:
		return SiteReach._all_reach(reach_at, l, rad) and spaced.call(l, rad)
	var r: float = spot_r(id)
	if not fits.call(xf.origin, r):
		return []
	if SPOTS.has(id) and not reach_at.call(xf * e_local(id)):
		return []
	if tight and not spaced.call(xf * e_local(id), 0.5):
		return []
	if id == SledPost.ID and not tight:
		var park: Vector3 = xf * (SledPost.PARK - SledPost.POST)
		if not SiteReach._all_reach(reach_at, park, SLED_R):
			return []
		for q: Array in placed:
			var qp: Vector3 = q[0]
			if Vector2(qp.x - park.x, qp.z - park.z).length() < SLED_R + float(q[1]):
				return []
		for at: Vector3 in e_points:
			if Vector2(at.x - park.x, at.z - park.z).length() <= HoverSled.REACH:
				return []
	if id != "depot":
		return [[xf.origin, r]]
	for side: float in [1.0, -1.0]:
		var bin: Vector3 = xf * Vector3(BIN_OFF_M * side, 0, 0)
		if fits.call(bin, spot_r("bin")):
			return [[xf.origin, r], [bin, spot_r("bin")]]
	return []


## "depot(x,z) bin(x,z) ...; moved off their anchors: ...; PAST THE CLEAR CORE: ..." for the logs.
static func layout_text(lay: Dictionary) -> String:
	var parts: PackedStringArray = []
	for k: String in LAYOUT_KEYS:
		if not lay.has(k):
			continue
		var o: Vector3 = (lay[k] as Transform3D).origin
		parts.append("%s(%.1f,%.1f)" % [k, o.x, o.z])
	var t: String = " ".join(parts)
	if not (lay["moved"] as PackedStringArray).is_empty():
		t += "; moved off their anchors: " + ",".join(lay["moved"])
	if not (lay["far"] as PackedStringArray).is_empty():
		t += "; PAST THE CLEAR CORE: " + ",".join(lay["far"])
	return t


# --- Building the yard ---------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _t < POLL_S:
		return
	_t = 0.0
	if not sites.hop.flying:
		prepare_landing(_here())


## In play, consume immediately. If the pilot is elsewhere or still in flight,
## the usual poll will audit the current site when they get there.
func _on_landing_walk_ready(i: int, walk: SiteReach.LandingWalk) -> void:
	if sites.hop and not sites.hop.flying and i == _here():
		prepare_landing(i, walk)


## A walk-in and a flight use the same yard. On town pads the layout
## is fixed, so the bin, saved machines and lights can stand under cover
## before the camera arrives. Prefabs still need their anchor audit.
func prepare_landing(i: int, walk: SiteReach.LandingWalk = null) -> void:
	if i <= 0 or _roots.has(i):
		return
	var towns: bool = PlanetCfg.uses_towns(planet)
	if towns and HubPlan.entry(planet, i).is_empty():
		return
	if not towns and (sites.hop.flying or HubPlan.is_home(planet, i)):
		return  # a prefab planet whose hubs[] names another home: its yard is the slice's
	var p: SitePrefab = sm.prefab(i)
	if p == null or not p.is_built or so.w.get("interactables") == null:
		return
	if not towns and not bool(sm.probed.get(i, false)):
		return  # SiteManager's footprint probe and anchor fix still running: the anchors may move
	if not towns:
		var startup := sm.take_startup_walk(i)
		if startup and walk == null and DevHooks.has("load-report"):
			print("[faryard] hub %d checking saved startup grid" % i)
		if walk == null:
			walk = startup
	_make(i, walk)


func _make(i: int, walk: SiteReach.LandingWalk = null) -> void:
	var root := Node3D.new()
	root.name = "FarYard_%d" % i
	add_child(root)
	root.global_transform = sm.sites[i]["transform"]
	_roots[i] = root
	# Where things stand, site-local: Verdance's kit yard, or the prefab's own anchors.
	var dep_xf := Transform3D(Basis(Vector3.UP, SIDE_YAW), DEPOT_AT)
	var bin_xf := Transform3D(Basis(Vector3.UP, SIDE_YAW), BIN_AT)
	var at: Dictionary = {}
	for id: String in ORDER:
		at[id] = Transform3D(Basis(Vector3.UP, float((SPOTS[id] as Array)[1])), (SPOTS[id] as Array)[0])
	if not PlanetCfg.uses_towns(planet):
		var lay: Dictionary = await prefab_layout(sm.prefab(i), so.globe.terrain, walk, FarYard.is_built(i, SledPost.ID))
		if not is_instance_valid(root) or lay.is_empty():
			print("[faryard] base %d (%s): no layout (the site went away while it was audited)" % [i, planet])
			if is_instance_valid(root):
				root.queue_free()
			_roots.erase(i)
			return
		if not lay.has(SledPost.ID) and FarYard.is_built(i, SledPost.ID):
			# Paid for at a base level that had room, and at this one Lumi can walk to no spot at all: by the rocket, not gone.
			var kept: Transform3D = sm.prefab(i).anchor_local("rocket_pad") * Transform3D(Basis(), SledPost.POST)
			kept.origin.y = FarYard.floor_y(sm.prefab(i), so.globe.terrain, kept.origin)
			lay[SledPost.ID] = kept
		layouts[i] = lay
		dep_xf = lay["depot"]
		bin_xf = lay["bin"]
		for id: String in ORDER:
			if has_room(i, id):
				at[id] = lay[id]
		print("[faryard] base %d (%s) prefab layout: %s" % [i, planet, FarYard.layout_text(lay)])
	# The trash bin and its scale, or their marked spot.
	var dep := Depot.new()
	dep.name = "Depot"
	dep.world = so.w
	dep.patch = so.w.get("patch")
	root.add_child(dep)
	dep.transform = dep_xf
	_bin_local = bin_xf
	dep.seat_bin(self)
	_depots[i] = dep
	var bay: Node3D
	if PlanetCfg.uses_towns(planet):
		bay = YardSite.bin_bay(DEPOT_AT, BIN_AT)
		root.add_child(bay)
	else:  # [planet-looks] the bay drawn as Verdance's (depot at its origin, bin up its -Z), turned to this depot and bin
		var bay_at := Node3D.new()
		bay_at.name = "BinBayAt"
		var to_bin: Vector3 = bin_xf.origin - dep_xf.origin
		bay_at.transform = Transform3D(Basis(Vector3.UP, atan2(-to_bin.x, -to_bin.z)), dep_xf.origin)
		root.add_child(bay_at)
		bay = YardSite.bin_bay(Vector3.ZERO, Vector3(0, 0, -Vector2(to_bin.x, to_bin.z).length()))
		bay_at.add_child(bay)
	_bays[i] = bay
	dep.set_standing(FarYard.is_built(i, BIN))
	_show(bay, dep.standing)
	_e["%d:%s" % [i, BIN]] = dep
	YardSite.bay_power(bay, FarYard.is_built(i, "bench"))  # [art-bases] dark until this base's workbench is awake
	_pad_lights(i, FarYard.is_built(i, "bench"))
	var ia: Interactables = so.w.get("interactables") as Interactables
	ia.mark_build(ia.register(dep, Depot.SPOT_REACH, func() -> String: return tr("E   Build the trash bin"),
		func() -> void: build(i, BIN),
		func() -> bool: return is_instance_valid(dep) and dep.is_inside_tree() and not dep.standing and not sites.hop.flying), true)
	for id: String in ORDER:
		if not has_room(i, id):
			continue
		var sp: Array = SPOTS[id]
		var holder := Node3D.new()
		holder.name = "Spot_%s" % id
		holder.transform = at[id]
		root.add_child(holder)
		var size: Vector2 = sp[2]
		var spot: BuildSpot = BuildSpot.mark(holder, id, size, func() -> bool: return FarYard.is_built(i, id), func() -> bool: return FarYard.offered(id), str(sp[3]))
		var post: Node3D = spot.get_node_or_null("Sign") as Node3D
		if post and id in SIGN_FAR_CORNER:  # the other front corner, out of the camera's line at the rocket
			post.position.x = -post.position.x
		var e := Node3D.new()
		e.name = "E"
		e.position = FarYard.e_local(id)
		holder.add_child(e)
		_e["%d:%s" % [i, id]] = e
		_register_spot(ia, e, i, id)
		_stand(i, id, holder)
	_block(i)
	if i == FarYard.rocket_base(planet):
		_rocket_spot(i, root, ia)
	print("[faryard] base %d (%s): bin %s; built %s" % [i, HubPlan.hub_name(planet, i) if HubPlan.hub_name(planet, i) != "" else "%s %s" % [planet, sm.prefab(i).site_id if sm.prefab(i) else "?"], "built" if dep.standing else "not built", str(ORDER.filter(func(id: String) -> bool: return FarYard.is_built(i, id)))])
	if DevHooks.has("faryard-look"):
		_dev_look.call_deferred(i)
	if DevHooks.has("faryard-reach"):
		_dev_reach.call_deferred(i)
	if DevHooks.has("faryard-built"):  # dev: this base's machines stand from the start (probes)
		build(i, BIN, true)
		for id: String in ORDER:
			build(i, id, true)
	if DevHooks.has("faryard-probe"):  # dev: where the landmark stands from the pad, and what TargetReach says there
		var inv: Transform3D = root.global_transform.affine_inverse()
		var rk: Vector3 = inv * sites.sm.pad_xf(i).origin
		print("[faryard] base %d: site origin %s, rocket pad at site-local (%.1f, %.1f), Lumi at site-local %s" % [i, str(root.global_position.snapped(Vector3.ONE * 0.1)), rk.x, rk.z,
			str((inv * (so.w.get("patch") as Node3D).global_position).snapped(Vector3.ONE * 0.1)) if so.w.get("patch") else "-"])
		if DevHooks.has("faryard-probe-at"):  # a world point (x,y,z) in this site's metres
			var a: PackedStringArray = DevHooks.get_s("faryard-probe-at", "0,0,0").split(",")
			if a.size() == 3:
				print("[faryard] base %d: %s is at site-local %s" % [i, DevHooks.get_s("faryard-probe-at", ""), str((inv * Vector3(float(a[0]), float(a[1]), float(a[2]))).snapped(Vector3.ONE * 0.1))])
		var lm: Dictionary = sites.purpose.landmark(i)
		if not lm.is_empty():
			var tr_: TargetReach = TargetReach.for_world(so.w, true)
			var lp: Vector3 = root.global_transform.affine_inverse() * (lm["pos"] as Vector3)
			var d: Vector3 = (lm["pos"] as Vector3).normalized()
			print("[faryard] base %d landmark at site-local (%.1f, %.1f, %.1f); why '%s', escapes %s, open spot %.1f m off" % [i, lp.x, lp.y, lp.z,
				tr_.why(d) if tr_ else "?", str(tr_.escapes(d)) if tr_ else "?", tr_.open_spot(lm["pos"]).distance_to(lm["pos"]) if tr_ else -1.0])


## The yard's machines that stand (bin, scale, what is built) are obstacles for this base's
## robots: they route and unload round them like round the town's walls.
func _block(i: int) -> void:
	var crew: SphereCrew = so.crews.crew if so.get("crews") != null and so.crews else null
	var root: Node3D = _roots.get(i) as Node3D
	if crew == null or root == null or crew.surface == null:
		return
	crew.set_obstacles("faryard%d" % i, SphereObstacles.circles(root, crew.surface))


## [art-bases] The deck-edge lenses of base i's pad (OutpostPad.power_pad): on once its workbench is awake.
func _pad_lights(i: int, on: bool) -> void:
	var pf: Node = sm.prefab(i)
	if pf == null or not is_inside_tree():
		return
	for n: Node in get_tree().get_nodes_in_group(OutpostPad.GROUP):
		if n is MeshInstance3D and pf.is_ancestor_of(n):
			OutpostPad.power_pad(n as MeshInstance3D, on)

## [journey] The marked spot on base i's rocket pad where the first rocket is built.
func _rocket_spot(i: int, root: Node3D, ia: Interactables) -> void:
	var holder := Node3D.new()
	holder.name = "Spot_%s" % ROCKET
	root.add_child(holder)
	holder.global_transform = sm.pad_xf(i)
	BuildSpot.mark(holder, ROCKET, ROCKET_SIZE, func() -> bool: return Hub.rocket_built(),
		func() -> bool: return FarYard.rocket_wanted(planet, i), "shuttle")
	var e := Node3D.new()
	e.name = "E"
	e.position = Vector3(0, 0, ROCKET_SIZE.y * 0.5 + 0.9)
	holder.add_child(e)
	_e["%d:%s" % [i, ROCKET]] = e
	ia.mark_build(ia.register(e, ROCKET_REACH,
		func() -> String: return tr("E   Build the rocket here  (%s)") % Currencies.cost_text(YardBuilds.def("shuttle").get("cost", {})),
		func() -> void: build_rocket(i),
		func() -> bool: return is_instance_valid(e) and e.is_inside_tree() and not sites.hop.flying and FarYard.rocket_wanted(planet, i),
		func() -> Dictionary: return YardBuilds.def("shuttle").get("cost", {})))


## [journey] Pays for the first rocket and raises it on base i's pad (ShuttleBuild, through the
## Shuttle build's own event). False when it can't be paid: a short line says what it needs.
func build_rocket(i: int, free: bool = false) -> bool:
	if not FarYard.rocket_wanted(planet, i) and not free:
		return false
	var c: Dictionary = YardBuilds.def("shuttle").get("cost", {})
	if not free and not GameState.spend_all(c):
		Audio.play("blip", 0.7, -6.0)
		EventBus.toast.emit(tr("The rocket needs %s.") % Currencies.cost_text(c), "hint")
		return false
	GameState.orbit["rocket_site"] = i  # it stands here: the rocket's list flies from this pad
	YardBuilds.mark_built("shuttle")
	GameState.inc_stat("yard_builds")
	GameState.inc_stat("far_builds")
	print("[faryard] base %d: rocket built on the pad" % i)
	YardBuilds.events.built.emit("shuttle")  # Camp: ShuttleBuild raises it piece by piece
	built.emit(i, ROCKET)
	return true


## The E entry of base i's build spot `id` at its E point. A build: while it can be paid, E there
## is the spot's, not a bale's (Interactables.at_build).
func _register_spot(ia: Interactables, e: Node3D, i: int, id: String) -> void:
	var entry: Dictionary = ia.register(e, float((SPOTS[id] as Array)[4]),
		func() -> String: return _prompt(i, id),
		func() -> void: _use(i, id),
		func() -> bool: return is_instance_valid(e) and e.is_inside_tree() and not sites.hop.flying and (id == "locker" or not FarYard.is_built(i, id)) and FarYard.offered(id),
		func() -> Dictionary: return {} if FarYard.is_built(i, id) or FarYard.level_locked(planet, i, id) else FarYard.cost(planet, id))
	if id == SledPost.ID:
		entry["over_sled"] = true  # who rides up to buy it gets off beside the sled: E is the spot's, as at the rocket (HoverSled.takes_e)
	ia.mark_build(entry)


## The machine on its spot (hidden until built; the Bot Bay shows itself).
func _stand(i: int, id: String, holder: Node3D) -> void:
	var m: Node3D
	match id:
		"bench":
			# The same modelled workbench as the start yard's, whole from the day it is built.
			m = Node3D.new()
			m.name = "FieldBench"
			var fb := MeshInstance3D.new()
			fb.name = "Body"
			m.add_child(fb)
			_dress_bench(m)
			var sb := StaticBody3D.new()
			sb.collision_layer = 1
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(2.2, 1.0, 0.8)
			cs.shape = bs
			cs.position = Vector3(0, 0.5, 0)
			sb.add_child(cs)
			m.add_child(sb)
			YardArt.view_wall(m, Vector3(2.3, 2.15, 0.9), Vector3(0, 1.08, 0))
			var sign_mi: MeshInstance3D = MachineArt.sign_post("workbench", 2.3).mi(0.15, "Sign")
			sign_mi.position = Vector3(-1.4, 0, -0.3)
			m.add_child(sign_mi)
		"locker":
			m = Node3D.new()
			m.name = "Locker"
			YardModels.locker(m)
			YardArt.solid(m, Vector3(1.3, 2.2, 0.75), Vector3(0, 1.1, 0), "LockerSolid")
			YardArt.view_wall(m, Vector3(1.4, 2.4, 0.85), Vector3(0, 1.2, 0))
		"bot_bay":
			var bay := BotBay.new()
			holder.add_child(bay)
			bay.setup(so.w, str(i))
			bay.transform = Transform3D.IDENTITY
			bay.reseat()
			_models["%d:%s" % [i, id]] = bay
			return
		SledPost.ID:
			var post := SledPost.new()
			post.setup(sites, i)
			m = post
	holder.add_child(m)
	_models["%d:%s" % [i, id]] = m
	_show(m, FarYard.is_built(i, id))


static func _dress_bench(bench: Node3D) -> void:
	await YardArt.dress_bench(bench)
	if is_instance_valid(bench):
		YardArt.bench_state(bench, true, false)


static func _show(n: Node3D, on: bool) -> void:
	n.visible = on
	for c: Node in n.find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).disabled = not on


# --- E at a spot -----------------------------------------------------------------------------------

func _prompt(i: int, id: String) -> String:
	if FarYard.is_built(i, id):
		return tr("E   open locker") if id == "locker" else ""
	if FarYard.level_locked(planet, i, id):
		return "~ " + tr("%s: wake this base first.") % FarYard.title(id)
	var c: Dictionary = FarYard.cost(planet, id)
	return tr("E   Build here: %s  (%s)") % [FarYard.title(id), Currencies.cost_text(c)]


func _use(i: int, id: String) -> void:
	if FarYard.is_built(i, id):
		if id == "locker":
			var lk: LockerCabinet = so.w.get_node_or_null("LockerCabinet") as LockerCabinet
			if lk:
				lk.open()
		return
	build(i, id)


## Said for the first build away from home only. Three in ten seconds at every base came up on the
## message bar after the next one was already standing; the build itself and the card show it.
func _say_built(id: String) -> void:
	if Once.take("far_built"):
		EventBus.toast.emit(tr("Built: %s. It belongs to this base.") % FarYard.title(id), "info")


func _build_bin(i: int) -> bool:
	if FarYard.is_built(i, BIN):
		return false
	FarYard.mark_built(i, BIN)
	var dep: Depot = _depots.get(i) as Depot
	if dep:
		dep.set_standing(true, true)
	if _bays.has(i):
		_show(_bays[i], true)
	_block(i)
	_say_built(BIN)
	print("[faryard] base %d: built %s" % [i, BIN])
	built.emit(i, BIN)
	return true


## Pays for and builds base i's machine `id` (free: the dev hooks and old saves). False when it
## can't be paid: a short line says what it needs.
func build(i: int, id: String, free: bool = false) -> bool:
	if id == BIN:
		return _build_bin(i)
	if FarYard.is_built(i, id) or not SPOTS.has(id) or not has_room(i, id):
		return false
	if not free and (FarYard.level_locked(planet, i, id) or not FarYard.offered(id)):
		Audio.play("blip", 0.7, -6.0)
		return false
	var c: Dictionary = FarYard.cost(planet, id)
	if not free and not GameState.spend_all(c):
		Audio.play("blip", 0.7, -6.0)
		EventBus.toast.emit(tr("Building it needs %s.") % Currencies.cost_text(c), "hint")
		return false
	FarYard.mark_built(i, id)
	var m: Node3D = _models.get("%d:%s" % [i, id]) as Node3D
	if id == "bench":  # [art-bases] this base comes alive: the bench's lantern and the bin bay's lamp, one beat
		var bay_post: Node = (_bays.get(i) as Node).get_node_or_null("BayLamp") if _bays.has(i) else null
		if bay_post:
			bay_post.set_meta("bay_on", true)
			YardArt.flicker_on(self, bay_post, YardArt.FIX_DARK_S, true)
		if m:
			YardArt.flicker_on(self, m.get_node_or_null("Body/Lantern"), YardArt.FIX_DARK_S, true)
		var tw: Tween = create_tween()  # the pad's deck-edge lenses come on as the lamps hold
		tw.tween_interval(YardArt.FIX_DARK_S + 0.65)
		tw.tween_callback(func() -> void: _pad_lights(i, true))
	if m and id != "bot_bay":
		_show(m, true)
		# Raise the artwork only. Every purchase rescans the whole yard for
		# crew obstacles, including any machine still rising beside this one.
		var rise := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		for piece in m.get_children():
			if piece is MeshInstance3D:
				piece.scale.y = 0.05
				rise.tween_property(piece, "scale:y", 1.0, 0.5)
	if m:
		Vfx.burst("sparkle", m.global_position + m.global_basis.y * 1.0, Color(1.0, 0.8, 0.4), 0.6)
	if id == "bench":  # [sound] a base's workbench comes alive with its lamp (t = 0 is this call): its own sound, as at home
		Audio.play_turn_now("bench_on", 1.0, -3.0)
	else:
		Audio.play("hydraulic", 1.0, -6.0)
		Audio.play_turn("chime", 1.0, -4.0)  # [sound] takes its turn with the stingers
	GameState.inc_stat("far_builds")
	_block(i)
	_say_built(id)
	print("[faryard] base %d: built %s" % [i, id])
	built.emit(i, id)
	return true


## Dev: --faryard-look=PREFIX (a rendered run with --orbit-hop=N --hop-skip): at the first far
## base Lumi lands on, frames of what the player sees: Lumi by the rocket as after landing
## (PREFIX_rocket.png: the prompt, the base's name and WREN on one spot was play-tester item 22),
## the pad with its bin bay and marked spots (PREFIX_pad.png), then this base's Workbench, Locker,
## Bot Bay and Sled Post built (free) and each seen from in front of its spot (PREFIX_<id>.png); then quits.
## --faryard-look-wait=S: seconds after the yard is made before the first frame (the title fades).
func _dev_look(i: int) -> void:
	var pre: String = DevHooks.get_s("faryard-look", "screenshots/v10/faryard")
	var p: Patch = so.w.get("patch") as Patch
	var cam: Node = p.sphere_cam if p else null
	var root: Node3D = _roots[i] as Node3D
	var pad: Transform3D = sm.pad_xf(i)
	await DevHooks.wait_wall_for(DevHooks.get_f("faryard-look-wait", 8.0))
	if DevHooks.has("faryard-look-time"):  # [art-bases] the local time at THIS base (0 midnight, 0.5 noon, 0.735 dusk): each base has its own sun
		var sky: Variant = so.w.get("sky_director")
		if sky is SkyDirector and p:
			var t: float = DevHooks.get_f("faryard-look-time", 0.5)
			(sky as SkyDirector).time_of_day = t
			(sky as SkyDirector).spin = (sky as SkyDirector).phase_for(t, pad.origin)
			(sky as SkyDirector).frozen = true
		await DevHooks.wait_wall_for(3.0)
	var looks: Array = [["rocket", pad * Vector3(4.5, 0, 3.0), pad.origin],
		["pad", root.global_transform * Vector3(4.0, 0, 9.5), root.global_transform * Vector3(-6.0, 0, 1.0)]]
	if has_room(i, SledPost.ID):  # its marked spot, which shows only once a sled is owned
		GameState.upgrades[HoverSled.UPGRADE_ID] = maxi(1, GameState.level_of(HoverSled.UPGRADE_ID))
		var se: Node3D = _e["%d:%s" % [i, SledPost.ID]]
		var sh: Vector3 = (se.get_parent() as Node3D).global_position
		looks.append(["sled_spot", se.global_position + (se.global_position - sh).normalized() * 1.2, sh])
	for lk: Array in looks:
		_dev_stand(p, cam, lk[1], lk[2])
		await DevHooks.wait_wall_for(3.0)
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_%s.png" % [pre, lk[0]])
		print("[faryard] look %s: prompt '%s'" % [lk[0], str(p.prompt) if p else "-"])
	build(i, BIN, true)
	build(i, "bench", true)  # [art-bases] the same two views once this base's bench is awake (lantern, bin bay lamp)
	var fb0: Node = (_models.get("%d:bench" % i) as Node).get_node_or_null("Body/Lantern")
	for f: int in 600:  # the lamps' warm-up runs in game time: a software render takes many frames for 1.15 s
		if fb0 == null or bool(fb0.get_meta("yard_on", false)):
			break
		await get_tree().process_frame
	for lk: Array in looks:
		_dev_stand(p, cam, lk[1], lk[2])
		await DevHooks.wait_wall_for(4.0)
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_%s_awake.png" % [pre, lk[0]])
		var bm: Node = (_models.get("%d:bench" % i) as Node).get_node_or_null("Body/Lantern")
		var bp: Node = (_bays.get(i) as Node).get_node_or_null("BayLamp")
		var bl: Light3D = bp.get_node_or_null("BayLight") as Light3D if bp else null
		print("[faryard] awake %s: bench powered %s, bay on %s, bay light visible %s energy %.2f, paused %s" % [lk[0], str(bm.get_meta("yard_on", "?")) if bm else "-",
			str(bp.get_meta("bay_on", "?")) if bp else "-", str(bl.visible) if bl else "-", bl.light_energy if bl else -1.0, str(get_tree().paused)])
	for id: String in ORDER:
		build(i, id, true)
	await DevHooks.wait_wall_for(2.0)
	for id: String in ORDER:
		if not has_room(i, id):
			continue
		var e: Node3D = _e["%d:%s" % [i, id]]
		var h: Node3D = e.get_parent() as Node3D
		var out: Vector3 = e.global_position - h.global_position
		_dev_stand(p, cam, e.global_position + out.normalized() * 1.2, h.global_position)
		await DevHooks.wait_wall_for(3.0)
		await RenderingServer.frame_post_draw
		DevHooks.save_viewport("%s_%s.png" % [pre, id])
		print("[faryard] look %s: prompt '%s'" % [id, str(p.prompt) if p else "-"])
	get_tree().quit()


## Dev: --faryard-reach[=S] [--faryard-reach-quit] (headless, with --orbit-hop=N --hop-skip): S s
## (default 3) after base i's yard is made, every spot's E point and the bin: TargetReach's verdict
## there with colliders (Lumi ignored) and whether open ground leads out, and SiteReach.free_at
## (Lumi's box fits, the prefab's colliders); then every machine built (free) and checked again,
## so a built machine can't wall another's E point in. [faryard] reach lines; quits 1 on a failure
## with -quit.
func _dev_reach(i: int) -> void:
	await get_tree().create_timer(DevHooks.get_f("faryard-reach", 3.0)).timeout
	var bad: int = 0
	for pass_: String in ["spots", "built"]:
		if pass_ == "built":
			build(i, BIN, true)
			for id: String in ORDER:
				build(i, id, true)
			for k: int in 4:
				await get_tree().physics_frame
		var tr_: TargetReach = TargetReach.for_world(so.w, true, so.w.get("patch"))
		var p: SitePrefab = sm.prefab(i)
		var inv: Transform3D = (_roots[i] as Node3D).global_transform.affine_inverse()
		var pts: Array = [["bin", (_depots[i] as Depot).bin_world()]]
		for id: String in ORDER:
			if has_room(i, id):
				pts.append([id, spot_point(i, id)])
		for e: Array in pts:
			if e[1] == null:
				print("[faryard] reach %s base %d %s: NO POINT" % [pass_, i, e[0]])
				bad += 1
				continue
			var wp: Vector3 = e[1]
			var d: Vector3 = wp.normalized()
			var why: String = tr_.why(d) if tr_ else "?"
			var esc: bool = tr_.escapes(d) if tr_ else false
			var l: Vector3 = inv * wp
			var fits: bool = SiteReach.free_at(p, so.globe.terrain, l) if p else false
			var ok: bool = why == "" and esc and fits
			var off: float = -1.0
			if e[0] == "bin" and tr_:  # the bin is solid: open ground that leads out must lie beside it
				off = tr_.open_spot(wp).distance_to(so.globe.terrain.ground(d))
				ok = off <= 2.5
			if not ok:
				bad += 1
			print("[faryard] reach %s base %d %s E at site-local (%.1f, %.1f): why='%s' escapes=%s box_fits=%s%s -> %s" % [pass_, i, e[0], l.x, l.z, why, esc, fits,
				" open ground %.1f m off" % off if off >= 0.0 else "", "ok" if ok else "FAIL"])
	print("[faryard] reach base %d (%s): %s" % [i, planet, "PASS" if bad == 0 else "FAIL (%d)" % bad])
	if DevHooks.has("faryard-reach-quit"):
		get_tree().quit(0 if bad == 0 else 1)


func _dev_stand(p: Patch, cam: Node, at: Vector3, look: Vector3) -> void:
	if p == null:
		return
	var g: Vector3 = so.globe.terrain.ground(at.normalized())
	var up: Vector3 = g.normalized()
	var fwd: Vector3 = look - g
	fwd = (fwd - up * fwd.dot(up)).normalized()
	p.place_on_sphere(g, fwd)
	if cam and cam.has_method("reset_frame"):
		cam.call("reset_frame", fwd)
