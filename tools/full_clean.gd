extends RefCounted
## Dev: after the ending, on to a fully clean Planet 1 (--full-run --full-clean on a save in free play).
## Same keys, prices and steps as tools/full_run.gd. The card asks for the next planet's drive by then, so
## this player picks its own work: buys what helps, wakes the four towns left when the wallet covers them,
## and cleans where the most is left. Prints a line per 5% and every 5 minutes, and stops with a list of what
## is left when nothing gets cleaner for STALL_MIN.
## --full-clean-tools hands over the other planets' tools at the start (STAGED: the ceilings of 68, 80, 90
## and 97% are gone), --full-clean-stop=PCT stops there, --full-clean-idle only watches the crews work.

const Run := preload("res://tools/full_run.gd")
const Towns := preload("res://tools/walk_opening_garden.gd")
const TAG := "[full-clean]"
const STALL_MIN: float = 20.0

static var _best: int = -1
static var _best_at: float = 0.0
static var _next_log: float = 0.0
static var _marks: Dictionary = {}


static func run() -> void:
	WalkOpening._check(VerdanceEnding.onward_done(), "the save is in free play after the ending")
	if not WalkOpening._fails.is_empty():
		return
	Run.shop_wide = true
	if DevHooks.has("full-clean-tools"):
		for t: Dictionary in Homeward.tech_defs():
			if str(t["id"]) not in Homeward.techs():
				Homeward.techs().append(str(t["id"]))
		print("%s STAGED: the four planets' tools are on board, ceiling %.0f%%" % [TAG, Homeward.cap_for(0) * 100.0])
	EventBus.toast.connect(func(t: String, k: String) -> void:
		if k in ["story", "crew_clean"]:
			print("%s %.1f min  said: %s" % [TAG, FullRunLog.now_min(), t]))
	var stop: float = DevHooks.get_f("full-clean-stop", 100.0) / 100.0
	_best_at = FullRunLog.now_min()
	while _watch() and Run._pct() < stop:
		if DevHooks.has("full-clean-idle"):
			await WalkOpening._secs(10.0)
			continue
		Run._here()
		_keep_for_next_town()
		for i: int in 6:
			var o: Dictionary = Run._next_buy() if Run._at() == 0 or FarYard.is_built(Run._at(), "bench") else {}
			if o.is_empty():
				break
			await Run._shop(o)
			await Run.forgive("shopping")
		await _wake_next()
		await Run.forgive("waking a town")
		await _go_where_needed()
		await Run.forgive("flying")
		var until: float = FullRunLog.now_min() + 2.5
		await _clean(until)
		Run._skip_buys.clear()
	_report()
	if Run._pct() >= 1.0:
		await _finish()


static func _watch() -> bool:
	var now: float = FullRunLog.now_min()
	var n: Vector2i = WalkOpening._so.sites.sm.planet_counts()
	if n.x > _best:
		_best = n.x
		_best_at = now
	var five: int = floori(Run._pct() * 20.0) * 5
	if not _marks.has(five):
		_marks[five] = now
		print("%s %.1f min  %d%% reached | recorded %.2f%% | %s" % [TAG, now, five, Homeward.stored_pct(0) * 100.0, FullRunLog.status(WalkOpening._so)])
		Run._save("%d%%" % five)
	if now >= _next_log:
		_next_log = now + 5.0
		var crew: SphereCrew = Run._fleet().crew
		var idle: int = 0
		var clean: int = 0
		for u: Dictionary in crew.robots():
			if str(u["role"]) == "clean":
				clean += 1
				if SphereCrew.task(u) in ["idle", "rest", ""]:
					idle += 1
		print("%s %.1f min  recorded %.2f%%, left by town %s, cleaners %d (%d without work) | %s" % [TAG, now, Homeward.stored_pct(0) * 100.0, str(_left()), clean, idle, FullRunLog.status(WalkOpening._so)])
	if now - _best_at > STALL_MIN:
		WalkOpening._check(false, "nothing got cleaner for %.0f min at %.2f%%" % [STALL_MIN, Run._pct() * 100.0])
		return false
	return true


## Town index -> blocks still dirty there.
static func _left() -> Dictionary:
	var sm: SiteManager = WalkOpening._so.sites.sm
	var out: Dictionary = {}
	for i: int in sm.sites.size():
		var n: int = 0
		for c: int in sm.regions[i]:
			if sm.cells.is_dirty(c) and sm.counts_for_pct(c, true):
				n += 1
		out[i] = n
	return out


## The next town comes before more tools: its wake, workbench, Bot Bay and first pair stay in the wallet.
static func _keep_for_next_town() -> void:
	var planet: String = WalkOpening._so.sites.purpose.planet
	var keep: Dictionary = {}
	if HubPlan.next_site(planet) >= 0:
		var fleet := Run._fleet()
		var bills: Array[Dictionary] = [HubPlan.wake_cost(planet), FarYard.cost(planet, "bench"), FarYard.cost(planet, "bot_bay")]
		for model: String in ["scoopie", "haulbug"]:
			bills.append({"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()})
		for b: Dictionary in bills:
			for k: String in b:
				keep[k] = float(keep.get(k, 0.0)) + float(b[k])
	Run._reserve = keep


static func _wake_next() -> void:
	var planet: String = WalkOpening._so.sites.purpose.planet
	var site: int = HubPlan.next_site(planet)
	if site < 0 or not GameState.can_afford_all(Run._reserve):
		return
	print("%s %.1f min  off to wake %s for %s" % [TAG, FullRunLog.now_min(), HubPlan.hub_name(planet, site), str(HubPlan.wake_cost(planet))])
	if Run._at() != site:  # an earlier try can have left Lumi there
		await Run.fly_to(site)
	if not WalkOpening._fails.is_empty():
		return
	Run._here()
	Towns._local_sales = 0
	DevHooks.args["walk-opening-route"] = "7"  # the borrowed steps clean on while they save up
	var fleet := Run._fleet()
	var report := func(hub: int, value: float) -> void:
		if hub == Towns._local_cell and value > 0.0:
			Towns._local_sales += 1
	fleet.crew.hub_bale_cashed.connect(report)
	# No outline leads here any more (the card asks for the Mk V drive): clean what this town asks for first.
	var hp := WalkOpening._so.sites.purpose
	var give_up: float = FullRunLog.now_min() + 12.0
	while hp.cleaned_here(site) < 6 and FullRunLog.now_min() < give_up:
		await _clean(FullRunLog.now_min() + 0.5)
	await Towns._station(fleet)
	fleet.crew.hub_bale_cashed.disconnect(report)
	DevHooks.args.erase("walk-opening-route")
	print("%s %.1f min  %s awake: %s" % [TAG, FullRunLog.now_min(), HubPlan.hub_name(planet, site), HubPlan.woken(site)])


## Off to the awake town with the most left, once this one is nearly done.
static func _go_where_needed() -> void:
	var left: Dictionary = _left()
	var here: int = Run._at()
	if int(left.get(here, 0)) > 40:
		return
	var best: int = here
	for i: int in left:
		if (i == 0 or HubPlan.woken(i)) and int(left[i]) > int(left[best]) + 20:
			best = i
	if best != here:
		await Run.fly_to(best)


## Nearest junk Lumi can lift, block after block, until the game minute `until`.
static func _clean(until: float) -> void:
	var f := WalkOpening._w.get("field") as SphereField
	var sm: SiteManager = WalkOpening._so.sites.sm
	var p := WalkOpening._p
	var skip: Dictionary = {}
	WalkOpening._skip.clear()
	while FullRunLog.now_min() < until and _watch():
		if not Pace.automatic_press() and p.compartment.fill >= p.capacity() * 0.9:
			await WalkOpening._tap("cube")
			await WalkOpening._secs(2.0)
			continue
		if Pace.automatic_press() and not p.compartment.can_accept(p.capacity()):
			await WalkOpening._frames(3)
			continue
		var pid: int = WalkOpening._liftable(f, -1, true)
		if pid >= 0:
			await WalkOpening._scoop_piece(f, pid)
			WalkOpening._fails.clear()
			continue
		var best: int = -1
		var near: float = INF
		for c: int in sm.regions[Run._at()]:
			if skip.has(c) or not sm.cells.is_dirty(c) or f.is_water(c) or f.locked.has(c):
				continue
			var d: float = p.global_position.distance_to(f.hex_center(c))
			if d < near:
				near = d
				best = c
		if best < 0:
			await WalkOpening._secs(10.0)
			continue
		skip[best] = true
		await Towns._walk(f.hex_center(best), "the next dirty block", 8.0)
		await Run.forgive("walking to a block")


static func _report() -> void:
	print("%s %.1f min  END %.2f%%, recorded %.2f%% | %s" % [TAG, FullRunLog.now_min(), Run._pct() * 100.0, Homeward.stored_pct(0) * 100.0, FullRunLog.status(WalkOpening._so)])
	print("%s times: %s" % [TAG, str(_marks)])
	var f := WalkOpening._w.get("field") as SphereField
	var sm: SiteManager = WalkOpening._so.sites.sm
	var n: int = 0
	for i: int in sm.sites.size():
		for c: int in sm.regions[i]:
			if sm.cells.is_dirty(c) and sm.counts_for_pct(c, true):
				n += 1
				if n <= 40:
					print("%s left: block %d at town %d, %.2f of %.2f junk, water %s, locked %s, %.0f m from the pad" % [TAG, c, i, f.hex_left[c], f.hex_total[c],
						f.is_water(c), f.locked.has(c), sm.grid.centers[c].distance_to(sm.grid.centers[int(sm.sites[i]["cell"])])])
	print("%s %d blocks left" % [TAG, n])


static func _finish() -> void:
	await WalkOpening._wait(func() -> bool: return Homeward.beat_done(Homeward.GREEN_SHOWN), 180.0)
	WalkOpening._check(Homeward.restored(0), "Verdance counts as restored")
	WalkOpening._check(Homeward.beat_done(Homeward.GREEN_SHOWN), "the finish moment played")
	WalkOpening._check(WalkOpening._input_on(), "Lumi takes input after the finish moment")
	print("%s after the finish: %s" % [TAG, FullRunLog.status(WalkOpening._so)])
