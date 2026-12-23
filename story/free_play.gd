class_name FreePlay
extends RefCounted
## [last-tenth] After a planet's ending the card asks for the next drive, a long save-up. This is what
## Lumi can do meanwhile, in one line, and why the count on the map can stop before everything is clean.

const SAID := "cap_said"  # {planet id: the limit in % it was said for}


## The next town of planet `pid` without a crew, -1 when all are awake, not on the rocket's list yet
## or beyond what the rocket can keep.
static func next_town(pid: String) -> int:
	if not HubPlan.has_plan(pid) or HubPlan.at_limit(pid):
		return -1
	var site := HubPlan.next_site(pid)
	return site if site > 0 and HubPlan.listed(pid, site) else -1


## The second line under "Build the Mk V drive": towns first, one at a time, then the ground.
static func meanwhile(world: Node) -> String:
	var k := Homeward.current_planet()
	var sites := OrbitSites.of(world) if world else null
	if k < 0 or sites == null or sites.sm == null:
		return ""
	var pid := PlanetSteps.planet()
	var town := next_town(pid)
	if town > 0:
		return TranslationServer.translate("Or first start a crew at %s. The rocket goes there.") % HubPlan.hub_name(pid, town)
	var tool := waiting_for(k)
	var counts := sites.sm.live_counts()
	if counts.y == 0:
		return ""
	if not tool.is_empty():
		return (TranslationServer.translate("Or clean on. It counts once you have %s from %s.") if counts.x < counts.y
			else TranslationServer.translate("All clean here. Next, get %s on %s.")) % tool
	if counts.x < counts.y:
		return (TranslationServer.translate("Or clean on. The map marks what is still dirty.") if counts.x >= MARK_FROM * counts.y
			else TranslationServer.translate("Or clean on. Your crews go where trash is left."))
	return ""


## [tool, its planet] when planet k's count has stopped at a tool's limit, else [].
static func waiting_for(k: int) -> Array:
	var tool := Homeward.blocking_tech(k)
	if tool.is_empty() or Homeward.stored_pct(k) < Homeward.cap_for(k) - Homeward.SHARE_EPS:
		return []
	var from := Homeward.planet_index(str(Homeward.tech_def(tool).get("planet", "")))
	return [Homeward.tech_name(tool), Homeward.planet_name(from)] if from >= 0 else []


## Said once for each limit, when the count reaches it ("" otherwise).
static func limit_line(k: int) -> String:
	var tool := waiting_for(k)
	if tool.is_empty():
		return ""
	var pid := str(Homeward.planet_def(k).get("id", ""))
	var limit := roundi(Homeward.cap_for(k) * 100.0)
	var said: Dictionary = GameState.flags.get(SAID, {})
	if int(said.get(pid, 0)) == limit:
		return ""
	said[pid] = limit
	GameState.flags[SAID] = said
	return TranslationServer.translate("%s counts as %d%% clean for now. The rest needs %s from %s. Trash you clear still counts later.") \
		% [Homeward.planet_name(k), limit, tool[0], tool[1]]


## [last-tenth] From this share of a planet on, the map marks the ground still to clean.
const MARK_FROM := 0.9
const MARKS_MAX := 60

static var _spots: Array[Dictionary] = []
static var _left: Array[int] = []
static var _spots_key: Array = []


## The ground still dirty, joined into patches: [{"dir": unit vector, "n": blocks}], biggest first and
## at most MARKS_MAX, so the small ones appear as the big ones go. Empty before MARK_FROM.
static func last_spots(sm: SiteManager) -> Array[Dictionary]:
	if sm == null or sm.cells == null or sm.grid == null:
		return []
	var counts := sm.live_counts()
	var key: Array = [sm.get_instance_id(), sm.cells.get_instance_id(), sm.cells.survey_revision, counts]
	if key == _spots_key:
		return _spots
	_spots_key = key
	_spots = []
	_left = []
	if counts.x >= counts.y or counts.x < MARK_FROM * counts.y:
		return _spots
	var all_regions := sm.all_regions_count()
	var left := {}
	for i: int in sm.regions.size():
		var here := 0
		for c: int in sm.regions[i]:
			if sm.cells.is_dirty(c) and sm.counts_for_pct(c, all_regions):
				left[c] = true
				here += 1
		_left.append(here)
	while not left.is_empty():
		var first: int = left.keys()[0]
		left.erase(first)
		var patch: Array[int] = [first]
		var sum := Vector3.ZERO
		var i := 0
		while i < patch.size():
			sum += sm.grid.centers[patch[i]]
			for nb: int in sm.grid.neighbors(patch[i]):
				if left.erase(nb):
					patch.append(nb)
			i += 1
		# On a real block of the patch: the middle of a bent one can be clean.
		var mid := sum.normalized()
		var at := patch[0]
		for c: int in patch:
			if sm.grid.centers[c].distance_squared_to(mid) < sm.grid.centers[at].distance_squared_to(mid):
				at = c
		_spots.append({"dir": sm.grid.centers[at].normalized(), "n": patch.size()})
	_spots.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.n > b.n)
	if _spots.size() > MARKS_MAX:
		_spots.resize(MARKS_MAX)
	return _spots


## Hexes left round each base, by site, from the same moment on ([] before).
static func left_by_base(sm: SiteManager) -> Array[int]:
	last_spots(sm)
	return _left if sm != null else ([] as Array[int])
