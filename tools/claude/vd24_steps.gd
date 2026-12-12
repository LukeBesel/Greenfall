extends RefCounted
## VD24 (issue #98): the Bot Fabricator (SIMULATED unlock on Verdance: --fabricator
## --fabricator-build) delivers robots with three yards staged (FORCED with SphereCrew.spawn):
##   yard H (the home base, site 0): one Haul Bug, no cleaner (an unpaired hauler);
##   yard C (the nearest far hub, woken free): one Scoopie, no hauler (an unpaired cleaner);
##   yard F (the next far hub, woken free): a full crew, 3 Scoopies + 1 Haul Bug.
## The line runs for real (BotFabricator.tick), one build per tick of build_s seconds (accelerated).
## Deliveries 1-4 with the yards as staged. Then the distant yard F "unloads": its Haul Bug sells a
## FORCED load at its depot (delivery 5), and then F's crew is taken off the planet (FORCED, the
## records erased; delivery 6), the "distant yard emptied" case. For each delivery: the type, the
## site index and name of the hub it joined, whether that hub is woken / one of the three yards,
## its distance from the hub's pad, the robots per hub after it. Lines: [vd24] ...

const TAG: String = "[vd24]"

var tree: SceneTree
var so: SliceOrbit
var w: Node
var crew: SphereCrew
var fab: BotFabricator
var planet: String = "verdance"
var yards: Dictionary = {}  # site index -> label
var cell_site: Dictionary = {}  # hub cell -> site index
var notes: Array[String] = []


func run(p_tree: SceneTree) -> void:
	tree = p_tree
	for k: int in 600:
		so = _find_so(tree.root)
		if so != null and so.w != null and so.sites != null and so.sites.sm != null:
			break
		await tree.create_timer(0.5).timeout
	w = so.w
	for k: int in 480:
		if not bool(w.get("building")) and w.get("patch") != null and not BuildBudget.active():
			break
		await tree.create_timer(0.5).timeout
	await tree.create_timer(4.0).timeout
	GameState.flags["onboard_brief"] = true
	GameState.flags["tutorial_step"] = Tutorial.STEPS.size()
	for cur: String in ["cubes", "parts"]:
		GameState.currencies[cur] = BigNum.from_float(1.0e9)
	crew = (so.get("crews") as Object).get("crew") as SphereCrew
	fab = BotFabricator.of(w)
	if fab == null:
		print("%s FAIL no Fabricator (run with --fabricator --fabricator-build)" % TAG)
		tree.quit(2)
		return
	fab.set_process(false)  # the probe drives its line
	var sm: SiteManager = so.sites.sm
	planet = sm.planet_id
	var gsites: Array = so.globe.get("sites")
	for i: int in gsites.size():
		cell_site[int(gsites[i]["cell"])] = i
	print("%s planet %s: %d hubs in the globe's sites (the list spawn_on_globe counts), %d in SiteManager; crew hub_cell %d; fleet cap %d; robots now %d" % [TAG, planet, gsites.size(), sm.sites.size(), crew.hub_cell, fab.cap_now(), crew.units.size()])
	# The two far yards: the two nearest hubs to home that HubPlan knows.
	var home: Vector3 = sm.pad_xf(0).origin
	var far: Array = []
	for i: int in range(1, sm.sites.size()):
		if not HubPlan.entry(planet, i).is_empty():
			far.append([sm.pad_xf(i).origin.distance_to(home), i])
	far.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var c_i: int = int(far[0][1])
	var f_i: int = int(far[1][1])
	for i: int in [c_i, f_i]:
		var ok: bool = so.sites.purpose.wake(i, true) if so.sites.purpose else false
		print("%s woke hub %d %s (free, forced): %s, woken %s, %.0f m from home" % [TAG, i, HubPlan.hub_name(planet, i), str(ok), str(HubPlan.woken(i)), sm.pad_xf(i).origin.distance_to(home)])
	yards = {0: "H unpaired hauler", c_i: "C unpaired cleaner", f_i: "F full crew"}
	_stage(0, ["haulbug"])
	_stage(c_i, ["scoopie"])
	_stage(f_i, ["scoopie", "scoopie", "scoopie", "haulbug"])
	_counts("staged")
	print("%s mix %s, queue %s, upcoming %s" % [TAG, str(fab.mix()), str(fab.queue()), str(fab.upcoming(6))])
	for n: int in range(1, 5):
		await _deliver(n)
	# The distant yard F unloads: its Haul Bug sells a load at its own depot.
	var fh: int = int(gsites[f_i]["cell"]) if f_i < gsites.size() else -1
	var w0: float = (GameState.currencies["cubes"] as BigNum).to_float()
	for u: Dictionary in crew.units:
		if int(u["hub"]) == fh and str(u["role"]) == "haul":
			u["carry"] = [500.0, 500.0]
			var ok: bool = crew._find_haul(u, crew.grid.cell_at(crew.unit_dir(u)))
			print("%s F's hauler %s loaded (forced) and sent to its depot cell %d: %s" % [TAG, u["name"], crew.depot_of(fh), str(ok)])
			for k: int in 600:
				if (u["carry"] as Array).is_empty():
					break
				await tree.create_timer(0.5).timeout
			print("%s F's hauler unloaded: carry %s, wallet %+.2f" % [TAG, str(u["carry"]), (GameState.currencies["cubes"] as BigNum).to_float() - w0])
	_counts("after F unloaded")
	await _deliver(5)
	# The distant yard F is emptied (its robots erased from the crew: forced).
	var gone: Array = []
	for k: int in range(crew.units.size() - 1, -1, -1):
		var u: Dictionary = crew.units[k]
		if int(u["hub"]) == fh:
			gone.append(str(u["name"]))
			if u["bot"] != null:
				(u["bot"] as Node).queue_free()
				crew._near_n -= 1
			crew.units.remove_at(k)
	print("%s F emptied (forced): %s taken off" % [TAG, str(gone)])
	_counts("after F emptied")
	await _deliver(6)
	print("%s ---- notes" % TAG)
	for s: String in notes:
		print("%s NOTE %s" % [TAG, s])
	print("%s DONE" % TAG)
	tree.quit(0)


func _find_so(n: Node) -> SliceOrbit:
	if n is SliceOrbit:
		return n
	for c: Node in n.get_children():
		var r: SliceOrbit = _find_so(c)
		if r:
			return r
	return null


func _hub_cell(i: int) -> int:
	return int((so.globe.get("sites") as Array)[i]["cell"])


func _stage(i: int, types: Array) -> void:
	var hc: int = _hub_cell(i)
	var at: int = crew.depot_of(hc) if i == 0 else hc
	for t: String in types:
		var u: Dictionary = crew.spawn(t, 1, at, hc)
		print("%s staged %s %s at site %d (%s)" % [TAG, u["name"], t, i, yards.get(i, "")])


func _counts(what: String) -> Dictionary:
	var per: Dictionary = {}
	for u: Dictionary in crew.units:
		var s: int = int(cell_site.get(int(u["hub"]), -1))
		if not per.has(s):
			per[s] = {}
		per[s][str(u["type"])] = int(per[s].get(str(u["type"]), 0)) + 1
	var parts: Array[String] = []
	var keys: Array = per.keys()
	keys.sort()
	for s: int in keys:
		parts.append("site %d%s %s" % [s, " [%s]" % yards[s] if yards.has(s) else "", str(per[s])])
	print("%s robots per hub (%s): %s" % [TAG, what, "; ".join(parts)])
	return per


func _deliver(n: int) -> void:
	var before: Dictionary = {}
	for u: Dictionary in crew.units:
		before[str(u["name"])] = true
	var nxt: Array[String] = fab.upcoming(1)
	var made0: int = fab.built_count()
	var bs: float = float(BotFabricator.cfg().get("build_s", 30.0))
	fab.tick(0.01)  # starts (pays)
	fab.tick(bs + 0.01)  # finishes: spawn_fn -> spawn_on_globe
	await tree.process_frame
	var new_u: Dictionary = {}
	for u: Dictionary in crew.units:
		if not before.has(str(u["name"])):
			new_u = u
	if new_u.is_empty():
		print("%s delivery %d: nothing delivered (status '%s', built %d -> %d)" % [TAG, n, fab.status_line(), made0, fab.built_count()])
		notes.append("delivery %d: nothing delivered" % n)
		return
	var s: int = int(cell_site.get(int(new_u["hub"]), -1))
	var sm: SiteManager = so.sites.sm
	var pad: Vector3 = sm.pad_xf(s).origin if s >= 0 and s < sm.sites.size() else Vector3.ZERO
	var p: Vector3 = crew.surface.ground(crew.unit_dir(new_u))
	var home_d: float = sm.pad_xf(0).origin.distance_to(p)
	var line: String = "delivery %d: %s %s (next was '%s') joined site %d '%s' (%s, woken %s), placed %.0f m from that hub's pad, %.0f m from home, %s" % [n, new_u["name"], new_u["type"], nxt[0] if not nxt.is_empty() else "",
		s, HubPlan.hub_name(planet, s) if s >= 0 else "?", yards.get(s, "NOT one of the three yards"), str(s == 0 or HubPlan.woken(s)), pad.distance_to(p) if pad != Vector3.ZERO else -1.0, home_d,
		"near" if new_u["bot"] != null else "a far record"]
	print("%s %s" % [TAG, line])
	if not yards.has(s):
		notes.append(line)
	_counts("after delivery %d" % n)
