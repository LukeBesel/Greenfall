extends RefCounted
## Dev: the rest of Planet 1 with real keys and clicks, from an earned save of the opening
## (tools/walk_opening.gd's --walk-opening-crew leg) to free play after the ending. The five towns are
## played with the steps of tools/walk_opening_garden.gd and walk_opening_route.gd, with shopping in between.
## Run with --full-run --ending-auto --save-dir=NAME (never --fresh, never a --walk-* flag: those make
## the ending's screens close themselves). No money, flag or place is set here.
## It cleans at the marker, buys what the wallet allows at the local bench and Bot Bay (research with
## the Seedling and Drip line, both robots, base levels, the Request Board), claims requests, quits
## and continues at --full-run-reload=5,10,14 percent, answers WREN's call, flies home, watches the
## ending (--full-run-skip skips the film with Esc) and keeps playing after it.
## --full-run-stop=PCT saves and stops there. A walk that gets stuck is printed as SLIP and tried again,
## at most MAX_SLIPS times.
## --pad-only: the same run on a controller alone (tools/pad_only.gd).
## --full-run-spender: a player who buys badly. Every cube and Part goes into whatever costs most and is not
## asked for, at every stop, with nothing kept back for the next town.
## --full-run-random=SECONDS: that long of random keys and clicks (tools/random_player.gd) before each town
## and at every whole percent, then the normal player goes on. --full-clean: tools/full_clean.gd.
## --rusher[=tools|crew|leave]: a player in a hurry (tools/rusher.gd).

const Towns := preload("res://tools/walk_opening_garden.gd")
const Route := preload("res://tools/walk_opening_route.gd")
const RandomPlayer := preload("res://tools/random_player.gd")
const Rusher := preload("res://tools/rusher.gd")
const TAG := "[full-run]"
const MAX_SLIPS: int = 12
const RESEARCH: Array[String] = ["soil_survey", "water_testing", "salvage_logic", "big_tanks", "seedling_blueprint", "drip_blueprint"]
const LUMI: Array[String] = ["scoop_speed", "compartment_size", "scoop_width", "tread_speed", "multi_lock", "lift_strength", "carry_stack"]
const CREW: Array[String] = ["bot_scoopie_scoop_rate", "bot_haulbug_speed", "bot_haulbug_carry", "bot_scoopie_efficiency"]
const WANT: Dictionary = {"seedling": 2, "drip": 2, "scoopie": 2, "haulbug": 2}  ## robots at the local base
const WANT_HOME: Dictionary = {"scoopie": 5, "haulbug": 2}  ## and at home while the west bank is cleaned

const WANT_WIDE: Dictionary = {"scoopie": 8, "haulbug": 3, "seedling": 2, "drip": 2}  ## tools/full_clean.gd

static var _slips: Array[String] = []
static var _reserve: Dictionary = {}  # kept back for the next base while optional things are bought
static var _skip_buys: Dictionary = {}  # what would not buy, until the next percent
static var _never_buys: Dictionary = {}  # --full-run-spender: what has no button at this point
static var shop_wide: bool = false  ## tools/full_clean.gd: more robots and the last base levels


static func run_dev(so: SliceOrbit) -> void:
	if WalkOpening._active:  # the world rebuilt after Continue
		WalkOpening._next_so = so
		return
	WalkOpening._active = true
	WalkOpening._full = true
	WalkOpening._reloads = true
	WalkOpening._ts = maxf(Engine.time_scale, 1.0)
	WalkOpening._tree = so.w.get_tree()
	PadOnly.start(WalkOpening._tree)
	EventBus.cube_made.connect(WalkOpening._measure_press)
	EventBus.toast.connect(func(t: String, _k: String) -> void: WalkOpening._toasts.append(t))
	Rusher.attach(WalkOpening._tree)
	await Loader.wait_done()
	if not await WalkOpening._bind(so):
		print("%s FAIL: no Lumi" % TAG)
		WalkOpening._tree.quit(1)
		return
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and WalkOpening._ob.revealed, 60.0)
	if DevHooks.has("shore-escape") or DevHooks.has("shore-sweep") or DevHooks.has("shore-walk-home"):
		await ShoreEscape.run()
		WalkOpening._tree.quit(0)
		return
	if DevHooks.has("random-soak"):  # a long sitting of random keys, leaving at bad moments (tools/random_soak.gd)
		await (load("res://tools/random_soak.gd") as GDScript).call("run")
		WalkOpening._release_all()
		print("%s %s" % [TAG, "PASS" if WalkOpening._fails.is_empty() else "FAIL: " + "; ".join(WalkOpening._fails)])
		WalkOpening._tree.quit(0 if WalkOpening._fails.is_empty() else 1)
		return
	await _play()
	WalkOpening._release_all()
	PadOnly.finish()
	WalkOpening._check(VerdanceEnding.onward_done() or DevHooks.has("full-run-stop") or DevHooks.has("full-run-towns"), "the run reached free play after the ending")
	_save("end")
	if DevHooks.has("slow-player"):
		print("%s slow player: %.1f min of pauses and wrong turns in this process" % [TAG, WalkOpening._lingered / 60.0])
	print("%s %.1f min  end: %s" % [TAG, FullRunLog.now_min(), FullRunLog.status(WalkOpening._so)])
	Rusher.report()
	for s: String in _slips:
		print("%s slip: %s" % [TAG, s])
	print("%s %s" % [TAG, "PASS" if WalkOpening._fails.is_empty() else "FAIL: " + "; ".join(WalkOpening._fails)])
	WalkOpening._tree.quit(0 if WalkOpening._fails.is_empty() else 1)


static func _fleet() -> SphereFleet:
	return WalkOpening._w.get("fleet") as SphereFleet


static func _pct() -> float:
	return WalkOpening._so.sites.planet_fraction()


static func _at() -> int:
	return WalkOpening._so.sites.purpose.site


static func _here() -> void:
	var so := WalkOpening._so
	Towns._site = so.sites.purpose.site
	Towns._town = HubPlan.hub_name(so.sites.purpose.planet, Towns._site)
	Towns._local_cell = int(so.globe.sites[Towns._site]["cell"])
	Towns._last_t = Towns._now()


## True when nothing failed. A failure becomes a slip (told in the report), up to MAX_SLIPS.
static func _ok(what: String) -> bool:
	if WalkOpening._fails.is_empty():
		return true
	if _slips.size() >= MAX_SLIPS:
		return false
	_slips.append("%.1f min, %s: %s" % [FullRunLog.now_min(), what, "; ".join(WalkOpening._fails)])
	print("%s SLIP %s" % [TAG, _slips[-1]])
	WalkOpening._fails.clear()
	return true


## Clears what failed and says so, without counting it: for steps with another way round.
static func forgive(what: String) -> void:
	if not WalkOpening._fails.is_empty():
		print("%s %.1f min, let go, %s: %s" % [TAG, FullRunLog.now_min(), what, "; ".join(WalkOpening._fails)])
		WalkOpening._fails.clear()
		for i: int in 3:
			if bool(WalkOpening._w.call("any_modal_open")):
				await WalkOpening._key_tap(KEY_ESCAPE)


## Random keys, then back to the town Lumi was in, as a player who finds their feet again would go.
static func _mischief(label: String) -> void:
	var s: float = DevHooks.get_f("full-run-random", 0.0)
	if s <= 0.0:
		return
	var at: int = _at()
	await RandomPlayer.run(s, label)
	if not _ok("random keys"):
		return
	if _at() != at:
		print("%s random keys took Lumi from town %d to %d" % [TAG, at, _at()])
		await fly_to(at)
		_ok("the flight back")
	_here()


## The rocket's list to an open town, from wherever Lumi stands.
static func fly_to(site: int) -> void:
	var sites := WalkOpening._so.sites
	await Towns._board(sites.rocket_site())
	if not WalkOpening._fails.is_empty():
		return
	var town: String = HubPlan.hub_name(sites.purpose.planet, site)
	var button: Button = WalkTravel._fly_button(sites.picker, town)
	WalkOpening._check(button != null and not button.disabled, "the rocket's list flies to %s" % town)
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._click(button)
	await Towns._landing(site)


static func _save(label: String) -> void:
	SaveManager.save_game()
	SaveManager.finish_write()
	print("%s checkpoint %s at %.1f min" % [TAG, label, FullRunLog.now_min()])


## Buys what is worth it now, at most `most` things.
static func _shop_all(most: int = 8) -> void:
	await _release_ready()
	if DevHooks.has("full-run-spender"):
		most = 40
	for i: int in most:
		var o: Dictionary = _next_buy()
		if o.is_empty():
			return
		await _shop(o)
		if DevHooks.has("full-run-spender"):
			_note_spent(o)
		if not _ok("shopping"):
			return
	if DevHooks.has("full-run-spender"):
		print("%s spender leaves with %s" % [TAG, FullRunLog.status(WalkOpening._so)])


## A finished robot still waiting in this Bay: the first try to let it out missed. A player would go back.
static func _release_ready() -> void:
	var site: int = _at() if _at() > 0 else -1
	var bay := BotBay.of(WalkOpening._w, str(site) if site > 0 else BotBay.HOME)
	var order: Dictionary = _fleet().bay_orders().get(bay.key, {}) if bay != null else {}
	if order.is_empty() or float(order.get("left", 0.0)) > 0.0:
		return
	await Towns._walk(bay.stand_point(), "the Bot Bay", 4.0)
	await WalkOpening._open_bay(site)
	await WalkOpening._click_tag("build_" + str(order["type"]), site)
	await WalkOpening._close_bay(site)
	_ok("release")


## The five towns after home. False when a town could not be finished.
static func _towns() -> bool:
	var stop: int = int(DevHooks.get_f("full-run-towns", 6.0))
	for order: int in range(2, 7):
		var site: int = WalkOpening._ob.plan_site(order)
		if HubPlan.woken(site):
			continue
		if order > stop:
			return true
		DevHooks.args["walk-opening-route"] = str(order)  # the borrowed steps clean on while they save up
		await _mischief("before base %d" % order)
		for attempt: int in 4:
			_here()
			_plan_reserve(order)
			_skip_buys.clear()
			if order == 2:
				await _home_side()
			elif HubPlan.woken(_at()):
				await _shop_all()
			if not _ok("before base %d" % order):
				return false
			Towns._site = site
			Towns._town = HubPlan.hub_name(WalkOpening._so.sites.purpose.planet, site)
			Towns._local_cell = int(WalkOpening._so.globe.sites[site]["cell"])
			Towns._local_sales = 0
			Towns._home_sales = 0
			var fleet := _fleet()
			var report := func(hub: int, value: float) -> void:
				if hub == fleet.crew.hub_cell:
					Towns._home_sales += 1
				elif hub == Towns._local_cell and value > 0.0:
					Towns._local_sales += 1
			fleet.crew.hub_bale_cashed.connect(report)
			match order:
				2:
					Towns.before_walk = _depot_before_walk
					await Towns._play(fleet)
				3:
					await Towns._gantry(fleet)
				_:
					await Route._route(fleet, order)
			fleet.crew.hub_bale_cashed.disconnect(report)
			WalkOpening._check(HubPlan.woken(site), "base %d, %s, is awake" % [order, Towns._town])
			if WalkOpening._fails.is_empty():
				break
			if not _ok("base %d, try %d" % [order, attempt + 1]):
				return false
			for scr: Array in [["upgrades", "bench"]]:  # a list left open by the step that gave up
				if (WalkOpening._w.get(scr[0]) as UpgradesScreen).is_open:
					await WalkOpening._close_bench()
			await WalkOpening._close_bay(site)
			await RandomPlayer._settle("base %d" % order)  # any other list, such as the home Bay's
			await _clear_bale()
			WalkOpening._fails.clear()
		if not HubPlan.woken(site):
			WalkOpening._check(false, "base %d did not wake in 4 tries" % order)
			return false
		_save("base%d" % order)
		if DevHooks.has("full-run-town-reloads"):
			await _reload("base %d" % order)
			if not _ok("reload"):
				return false
	DevHooks.args.erase("walk-opening-route")  # the ending's screens close themselves for a --walk-* run
	return true


## The next town's workbench, Bot Bay, two robots and wake, and what the way there asks for.
static func _plan_reserve(order: int) -> void:
	var planet: String = WalkOpening._so.sites.purpose.planet
	var hub := WalkOpening._w.get("hub") as Hub
	var fleet := _fleet()
	_reserve = {"cubes": 0.0, "parts": 0.0}
	var bills: Array[Dictionary] = [HubPlan.wake_cost(planet), FarYard.cost(planet, "bench"), FarYard.cost(planet, "bot_bay")]
	for model: String in ["scoopie", "haulbug"]:
		bills.append({"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()})
	if hub.level < order - 1:
		bills.append(hub.level_def(order - 1).get("cost", {}))
	if order == 6:
		bills.append(RocketTiers.next_def().get("cost", {}))
	if order == 2:  # the Workshop comes first; the crew earns the rest long before Garden Row
		bills = [hub.level_def(2).get("cost", {}) if hub.level < 2 else {}]
	for b: Dictionary in bills:
		for k: String in b:
			_reserve[k] = float(_reserve.get(k, 0.0)) + float(b[k])


## Juno's offer (glim_guide "hub_fly_2/depot"): back over the bridge for the Depot when it is affordable.
static func _depot_before_walk() -> void:
	if DevHooks.has("full-run-spender"):
		return
	var hub := WalkOpening._w.get("hub") as Hub
	var price: Dictionary = hub.level_def(3).get("cost", {})
	if hub.level != 2 or not GameState.can_afford_all(price):
		return
	# The card asks as soon as the Depot itself is covered, and its beam then stands at the workbench: a
	# script that walked on after that beam circled the yard for 25 minutes.
	var asked: bool = (WalkOpening._w.get("objectives") as Objectives).current().has("_depot_row")
	if not asked and not GameState.can_afford_all(GlimDirector.GuideVoice._depot_budget(hub)):
		print("%s the Depot waits: Garden Row comes first" % TAG)
		return
	if Bellford.on_east(WalkOpening._p.global_position):
		await Towns._cross("west")
		_ok("back over the bridge for the Depot")  # a slip here must not keep the shop from paying
	await _shop({"kind": "bench", "tab": "patch", "id": "hub_level", "price": price})
	_ok("the Depot before the walk")


## A bale beside a machine takes the E meant for it. Carry it off and set it down, as a player would.
static func _clear_bale() -> void:
	var p := WalkOpening._p
	if p.carried.is_empty() and p.nearest_loose_cube() != null:
		await WalkOpening._tap("interact")
		await WalkOpening._secs(0.6)
	if p.carried.is_empty():
		return
	var from: Vector3 = p.global_position
	for key: String in ["move_forward", "move_left", "move_back", "move_right"]:
		WalkOpening._hold_action(key, true)
		await WalkOpening._secs(2.5)
		WalkOpening._release_all()
		if WalkOpening._flat(p.global_position - from).length() > 8.0:
			break
	await WalkOpening._secs(0.6)
	await WalkOpening._tap("interact")
	await WalkOpening._secs(0.6)
	var off: float = WalkOpening._flat(p.global_position - from).length()
	await Towns._walk(from, "the spot he left with the bale")
	print("%s carried a bale %.0f m out of the way, still held: %s" % [TAG, off, str(not p.carried.is_empty())])


## Bellford's west bank, up to the bridge, with the home bench and Bot Bay in use.
static func _home_side() -> void:
	var bf := Bellford.inst
	if _at() != 0 or bf == null or Bellford.bridge_fixed() or not Bellford.crossing_due():
		return
	Towns._site = WalkOpening._ob.plan_site(2)
	var ten: int = -1
	while Bellford.share("west") < bf.west_needed() and WalkOpening._fails.is_empty():
		await _shop_all()
		if not WalkOpening._fails.is_empty():
			return
		if bf.totals.west.x / 10 != ten:
			ten = bf.totals.west.x / 10
			_plan_reserve(2)
			_skip_buys.clear()
		var goal: int = bf.totals.west.x + 10
		await Towns._clean_until(func() -> bool: return Bellford.share("west") >= bf.west_needed() or bf.totals.west.x >= goal or not _next_buy().is_empty(), "west bank to %d" % goal)
		if not _ok("west bank"):
			return
		print("%s %.1f min  west bank %d of %d" % [TAG, FullRunLog.now_min(), bf.totals.west.x, ceili(bf.west_needed() * bf.totals.west.y - 0.001)])
		if DevHooks.has("full-run-early-reload") and not GameState.flags.has("ending_called") and bf.totals.west.x >= 40:
			DevHooks.args.erase("full-run-early-reload")
			await _reload("the west bank")
			if not is_instance_valid(WalkOpening._so) or not _ok("reload"):
				return
			bf = Bellford.inst
	# A careless buyer can stand here short of the bridge's Parts. They come from clean blocks.
	var price: Dictionary = bf.cost()
	var had: int = bf.totals.west.x
	await Towns._clean_until(func() -> bool: return GameState.can_afford_all(price), "the bridge's Parts")
	if bf.totals.west.x > had:
		print("%s %.1f min  %d blocks more for the bridge's Parts" % [TAG, FullRunLog.now_min(), bf.totals.west.x - had])
	if not _ok("the bridge's Parts"):
		return
	_save("west bank")


## --full-run-income: what the crews earn in 60 game seconds before a quit, across it, and after it.
static func _income() -> void:
	for turn: String in ["before the quit", "after Continue", "later"]:
		var line: PackedStringArray = []
		for i: int in 13:
			line.append("%.0f s %d" % [Towns._now(), int(GameState.get_currency("cubes").to_float())])
			await WalkOpening._secs(5.0)
		print("%s income %s: %s" % [TAG, turn, ", ".join(line)])
		if turn == "before the quit":
			var last: Array = []
			var note := func() -> void: last.append([Towns._now(), int(GameState.get_currency("cubes").to_float())])
			EventBus.game_saved.connect(note)
			await _quit("income")
			EventBus.game_saved.disconnect(note)
			print("%s income saves %s, first look %.0f s %d" % [TAG, str(last), Towns._now(), int(GameState.get_currency("cubes").to_float())])


static func _play() -> void:
	await WalkOpening._secs(3.0)
	if DevHooks.has("full-run-income"):
		await _income()
		return
	if DevHooks.has("full-clean"):
		await (load("res://tools/full_clean.gd") as GDScript).call("run")
		return
	if not await _towns():
		return
	_reserve = {}
	_here()
	if HubPlan.restored_main("verdance") < HubPlan.main_total("verdance"):
		return
	var gate: float = Homeward.leave_pct(0)
	var stop: float = DevHooks.get_f("full-run-stop", 100.0) / 100.0
	var reloads: Array[float] = []
	for s: String in DevHooks.get_s("full-run-reload", "").split(",", false):
		reloads.append(float(s) / 100.0)
	WalkOpening._check(Homeward.current_planet() == 0 and gate > 0.0 and HubPlan.restored_main("verdance") == HubPlan.main_total("verdance"),
		"an earned Verdance save with its main bases awake (%d of %d)" % [HubPlan.restored_main("verdance"), HubPlan.main_total("verdance")])
	if not WalkOpening._fails.is_empty():
		return
	print("%s start: gate %.0f%%, ends here %s, blocker '%s'" % [TAG, gate * 100.0, Homeward.ends_here(), Homeward.departure_blocker(0)])
	var saved_at: int = floori(_pct() * 100.0)
	while _pct() < gate:
		if _pct() >= stop:
			SaveManager.save_game()
			SaveManager.finish_write()
			return
		var goal: float = minf(_pct() + 0.0025, gate)
		await Towns._clean_until(func() -> bool: return _pct() >= goal or not _next_buy().is_empty() or _card_tv() != null or _card_robot() != "", "to %.2f%%" % (goal * 100.0))
		if not _ok("cleaning"):
			return
		if _card_tv() != null:
			await _watch_tv()
			if not _ok("the old TV"):
				return
		if _card_robot() != "":
			await _release(_card_robot())
			if not _ok("the finished robot"):
				return
		var n: int = 0
		while not _next_buy().is_empty() and n < 6:
			n += 1
			var o: Dictionary = _next_buy()
			await _shop(o)
			if DevHooks.has("full-run-spender"):
				_note_spent(o)
			if not _ok("shopping"):
				return
		if floori(_pct() * 100.0) > saved_at:
			saved_at = floori(_pct() * 100.0)
			_skip_buys.clear()
			SaveManager.save_game()
			SaveManager.finish_write()
			print("%s checkpoint %d%% at %.1f min" % [TAG, saved_at, FullRunLog.now_min()])
			await _mischief("%d%%" % saved_at)
			if not WalkOpening._fails.is_empty():
				return
		if not reloads.is_empty() and _pct() >= reloads[0]:
			reloads.pop_front()
			await _reload("%.1f%%" % (_pct() * 100.0))
			if not _ok("reload"):
				return
	await _ending()


## What the goal card asks for beside its own meter.
static func _card() -> Dictionary:
	return WalkOpening._ob.current().get("_launch_work", {})


## The old TV the goal card leads to now, or null.
static func _card_tv() -> VisionTvs:
	if Rusher.on() or _card().get("cue", "") != "vision":
		return null
	return WalkOpening._so.hub_frame.node(VisionTvs.HOST_KEY) as VisionTvs


## The finished robot the goal card asks Lumi to let out at the local Bot Bay, or "".
static func _card_robot() -> String:
	var order: Dictionary = _fleet().bay_orders().get(str(_at()), {})
	if order.is_empty() or float(order.get("left", 0.0)) > 0.0:
		return ""
	return str(order.type)


static func _release(model: String) -> void:
	var at: int = _at() if _at() > 0 else -1
	await Towns._walk(BotBay.of(WalkOpening._w, str(_at()) if _at() > 0 else BotBay.HOME).stand_point(), "the Bot Bay", 4.0)
	await WalkOpening._open_bay(at)
	if WalkOpening._fails.is_empty():
		await WalkOpening._click_tag("build_" + model, at)
		WalkOpening._check(_card_robot() == "", "the finished %s is out of the Bay at %.1f min" % [model, FullRunLog.now_min()])
	await WalkOpening._close_bay(at)


static func _watch_tv() -> void:
	var host := _card_tv()
	var id: String = host.vision_id
	await Towns._walk(host.tv.global_position, "the old TV", 2.0)
	if WalkOpening._fails.is_empty():
		await WalkOpening._tap("interact")
		await WalkOpening._wait(func() -> bool: return VisionTvs.is_found(id) and not StoryScene.busy(WalkOpening._w), 90.0)
	WalkOpening._check(VisionTvs.is_found(id), "watched the old TV '%s' at %.2f%%, %.1f min" % [id, _pct() * 100.0, FullRunLog.now_min()])


# --- Buying ------------------------------------------------------------------------------------

static func _with_reserve(price: Dictionary) -> Dictionary:
	var out: Dictionary = _reserve.duplicate()
	for k: String in price:
		out[k] = float(out.get(k, 0.0)) + float(price[k])
	return out


static func _can(price: Dictionary) -> bool:
	return GameState.can_afford_all(price)


## The next thing worth buying that the wallet covers: {kind, tab, id, price}, or {}.
static func _next_buy() -> Dictionary:
	if DevHooks.has("full-run-spender"):
		return _worst_buy()
	if Rusher.on():
		return Rusher.next_buy(func(price: Dictionary) -> bool: return _can(_with_reserve(price)), _skip_buys, _local)
	var out: Array[Dictionary] = []
	var w := WalkOpening._w
	var hub := w.get("hub") as Hub
	var fleet := _fleet()
	if Contracts.unlocked() and BenchTiers.tab_open("contracts") and Contracts.count_state("done") > 0:
		out.append({"kind": "claim", "tab": "contracts", "id": "claim", "price": {}})
	if BenchTiers.can_buy(w):
		out.append({"kind": "bench", "tab": "patch", "id": "bench_tier", "price": BenchTiers.next_cost()})
	if hub.level < 5 and _can(hub.level_def(hub.level + 1).get("cost", {})):
		out.append({"kind": "bench", "tab": "patch", "id": "hub_level", "price": hub.level_def(hub.level + 1)["cost"]})
	if BenchTiers.tab_open("research"):
		for id: String in RESEARCH:
			if Research.can_start(id):
				out.append({"kind": "bench", "tab": "research", "id": id, "price": {"cubes": Research.cost(id).to_float()}})
				break
	var bay := BotBay.of(w, str(_at()) if _at() > 0 else BotBay.HOME)
	if bay != null and not fleet.bay_orders().has(bay.key):
		var want: Dictionary = WANT_WIDE if shop_wide else WANT_HOME if _at() == 0 else WANT
		for model: String in want:
			# --full-run-card-robots: at the river, only a robot the goal card asks for (a player who hires nobody unasked).
			if DevHooks.has("full-run-card-robots") and _at() == 0 and not Bellford.bridge_fixed() \
					and _card().get("bay", "") != "build_" + model and not (model == "haulbug" and WalkOpening._ob.current().get("id") == "haul"):
				continue
			if fleet.can_build(model) and _local(model) < int(want[model]):
				out.append({"kind": "robot", "id": "build_" + model, "price": {"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()}})
	if bay != null:
		for model: String in ["scoopie", "haulbug", "seedling", "drip"]:
			var req: Dictionary = fleet.tier_requirements(model) if fleet.count(model) > 0 else {}
			if req.get("ok", false):
				out.append({"kind": "bay", "id": "tier_" + model, "price": {"cubes": req.cost.to_float(), "parts": req.parts.to_float()}})
		for id: String in CREW:
			if GameState.level_of(id) < Economy.upgrade_max(id) and _can({"cubes": Economy.upgrade_cost(id).to_float()}):
				out.append({"kind": "bay", "id": id, "price": {"cubes": Economy.upgrade_cost(id).to_float()}})
	# --full-run-robots-first: no Lumi upgrades before the bridge, to compare what they are worth there.
	for id: String in ([] as Array[String] if DevHooks.has("full-run-robots-first") and _at() == 0 and not Bellford.bridge_fixed() else LUMI):
		if GameState.level_of(id) < Economy.upgrade_max(id) and _can({"cubes": Economy.upgrade_cost(id).to_float()}):
			out.append({"kind": "bench", "tab": "patch", "id": id, "price": {"cubes": Economy.upgrade_cost(id).to_float()}})
	for o: Dictionary in out:
		if not _skip_buys.has(o["id"]) and _can(o["price"] if str(o["id"]) in ["bench_tier", "hub_level", "claim"] else _with_reserve(o["price"])):
			return o
	return {}


## --full-run-spender: the dearest thing on offer that no goal asks for.
static func _worst_buy() -> Dictionary:
	var out: Array[Dictionary] = []
	var fleet := _fleet()
	var bay := BotBay.of(WalkOpening._w, str(_at()) if _at() > 0 else BotBay.HOME)
	for id: String in Economy.upgrade_defs:
		var bot: bool = id.begins_with("bot_")
		if GameState.level_of(id) >= Economy.upgrade_max(id) or (bot and bay == null):
			continue
		out.append({"kind": "bay" if bot else "bench", "tab": "patch", "id": id, "price": {"cubes": Economy.upgrade_cost(id).to_float()}})
	if BenchTiers.tab_open("research"):
		for id: String in Research.ids():
			if Research.can_start(id):
				out.append({"kind": "bench", "tab": "research", "id": id, "price": {"cubes": Research.cost(id).to_float()}})
	if bay != null:
		for model: String in Economy.robot_order:
			if not fleet.bay_orders().has(bay.key) and fleet.can_build(model):
				out.append({"kind": "robot", "id": "build_" + model, "price": {"cubes": fleet.build_cost(model).to_float(), "parts": fleet.build_parts(model).to_float()}})
			var req: Dictionary = fleet.tier_requirements(model) if fleet.count(model) > 0 else {}
			if req.get("ok", false):
				out.append({"kind": "bay", "id": "tier_" + model, "price": {"cubes": req.cost.to_float(), "parts": req.parts.to_float()}})
	var best: Dictionary = {}
	var top: float = -1.0
	for o: Dictionary in out:
		var worth: float = float(o["price"].get("cubes", 0.0)) + 50.0 * float(o["price"].get("parts", 0.0))
		if worth > top and _can(o["price"]) and not _never_buys.has(o["id"]) and not _skip_buys.has(o["id"]):
			top = worth
			best = o
	return best


## A click that found no button is this player's own slip: that thing is not on offer yet.
static func _note_spent(o: Dictionary) -> void:
	if WalkOpening._fails.is_empty():
		_skip_buys.erase(o["id"])
		return
	print("%s spender could not buy %s: %s" % [TAG, o["id"], WalkOpening._fails[0].left(160)])
	WalkOpening._fails.clear()
	_never_buys[o["id"]] = true


static func _local(model: String) -> int:
	var n: int = 0
	for u: Dictionary in _fleet().crew.hub_robots(int(WalkOpening._so.globe.sites[_at()]["cell"])):
		if str(u["type"]) == model:
			n += 1
	return n


static func _shop(o: Dictionary) -> void:
	var id: String = str(o["id"])
	_skip_buys[id] = true  # one try each per percent, so a price that will not take cannot hold the run
	var before: String = _state(id)
	var bay := BotBay.of(WalkOpening._w, str(_at()) if _at() > 0 else BotBay.HOME)
	match str(o["kind"]):
		"robot":
			await Towns._walk(bay.stand_point(), "the Bot Bay", 4.0)
			await WalkOpening._open_bay(_at() if _at() > 0 else -1)
			if WalkOpening._fails.is_empty():
				await Towns._pay(o["price"], id, WalkOpening._click_tag.bind(id, _at() if _at() > 0 else -1))
				await WalkOpening._collect_order(id.trim_prefix("build_"), _at() if _at() > 0 else -1)
			await WalkOpening._close_bay(_at() if _at() > 0 else -1)
		"bay":
			await Towns._walk(bay.stand_point(), "the Bot Bay", 4.0)
			await WalkOpening._open_bay(_at() if _at() > 0 else -1)
			if WalkOpening._fails.is_empty():
				await Towns._pay(o["price"], id, WalkOpening._click_tag.bind(id, _at() if _at() > 0 else -1))
			await WalkOpening._close_bay(_at() if _at() > 0 else -1)
		_:
			await Towns._walk(WalkOpening._w.call("bench_pos"), "the workbench", 3.0)
			await WalkOpening._open_bench()
			if WalkOpening._fails.is_empty():
				await _tab(str(o["tab"]))
				if id == "claim":
					var panel := (WalkOpening._w.get("upgrades") as UpgradesScreen)._panel as ContractsPanel
					var button: Button = panel.first_button() if panel else null
					WalkOpening._check(button != null, "the finished request has a Claim button")
					if button:
						await WalkOpening._click(button)
				else:
					await Towns._pay(o["price"], id, WalkOpening._click_tag.bind(id))
			await WalkOpening._close_bench()
	var after: String = _state(id)
	WalkOpening._check(after != before, "%s: %s -> %s" % [id, before, after])
	if id == "hub_level" and before == "base level 1":
		_plan_reserve(2)
	if after != before:
		if o["kind"] in ["bay", "robot"] or id in LUMI:
			_skip_buys.erase(id)
		FullRunLog.bought(id)


## What buying `id` changes.
static func _state(id: String) -> String:
	if id == "claim":
		return "%d requests claimed" % int(GameState.stats.get("contracts_done", 0))
	if id == "bench_tier":
		return "workbench tier %d" % BenchTiers.tier()
	if id == "hub_level":
		return "base level %d" % (WalkOpening._w.get("hub") as Hub).level
	if id in RESEARCH:
		return Research.status(id)
	if id.begins_with("build_"):
		return "%d built" % _fleet().count(id.trim_prefix("build_"))
	if id.begins_with("tier_"):
		return "tier %d" % _fleet().tier_of(id.trim_prefix("tier_"))
	if Research.ids().has(id):
		return Research.status(id)
	return "level %d" % GameState.level_of(id)


## Clicks the workbench tab `id`.
static func _tab(id: String) -> void:
	var scr := WalkOpening._w.get("upgrades") as UpgradesScreen
	if scr._tab == id:
		return
	for i: int in UpgradesScreen.TABS.size():
		if str(UpgradesScreen.TABS[i]["id"]) == id:
			await WalkOpening._click(scr._tab_buttons[i] as Control)
	await WalkOpening._secs(0.6)
	WalkOpening._check(scr._tab == id, "the workbench shows its %s tab" % id)


# --- Save, quit, continue ----------------------------------------------------------------------

## Everything the player owns, as text to compare.
static func _books() -> Dictionary:
	var out: Dictionary = FullRunLog.owned(WalkOpening._so)
	var counts: Vector2i = WalkOpening._so.sites.sm.planet_counts()
	out["clean"] = counts.x
	out["regions"] = counts.y
	out["cubes"] = roundi(GameState.get_currency("cubes").to_float())
	out["Parts"] = roundi(GameState.get_currency("parts").to_float())
	out["site"] = WalkOpening._so.sites.purpose.site
	out["card"] = str(WalkOpening._ob.current().get("id", ""))
	out["research done"] = str(Research.done_list())
	for t: String in Economy.robot_order:
		out["n_" + t] = _fleet().count(t)
	for id: String in Economy.upgrade_defs:
		out["up_" + id] = GameState.level_of(id)
	return out


## Esc, the pause menu's Quit, then Continue on the title. (WalkOpening._quit_and_continue counts game
## seconds, which are too short under the loading screen at a high speed.)
static func _quit(label: String) -> void:
	WalkOpening._release_all()
	var pm := WalkOpening._w.get("pause_menu") as PauseMenu
	await WalkOpening._tap("pause")
	await _until(func() -> bool: return pm.is_open, 5.0)
	WalkOpening._check(pm.is_open, "%s: Esc opens the pause menu" % label)
	if not pm.is_open:
		return
	await _real(0.5)
	for a: String in ["fresh", "objective", "orbit"]:  # a restart has no dev flags
		DevHooks.args.erase(a)
	DevHooks.args["menu"] = "title"
	WalkOpening._next_so = null
	for b: Node in pm.find_children("*", "Button", true, false):
		if (b as Button).text == TranslationServer.translate("Quit") and (b as Button).is_visible_in_tree():
			await WalkOpening._click(b as Control)
			break
	var title := func() -> bool:
		var sc: Node = WalkOpening._tree.current_scene
		return sc != null and sc.get("_continue") is Button and (sc.get("_continue") as Button).is_visible_in_tree() and not Loader.busy()
	await _until(title, 90.0)
	WalkOpening._check(title.call(), "%s: the title offers Continue" % label)
	if not title.call():
		return
	await _real(2.0)
	await WalkOpening._click(WalkOpening._tree.current_scene.get("_continue") as Control)
	DevHooks.args.erase("menu")
	await _until(func() -> bool: return WalkOpening._next_so != null, 180.0)
	WalkOpening._check(WalkOpening._next_so != null, "%s: Continue loads the game" % label)
	if WalkOpening._next_so == null:
		return
	await WalkOpening._bind(WalkOpening._next_so)
	WalkOpening._next_so = null
	await Loader.wait_done()
	await _real(1.0)


static func _reload(label: String) -> void:
	await WalkOpening._secs(2.0)
	# The books as they stood when Quit wrote the save: the crews work on until that click.
	var last: Array[Dictionary] = [{}]
	var note := func() -> void:
		if is_instance_valid(WalkOpening._w) and WalkOpening._w.is_inside_tree() and is_instance_valid(WalkOpening._so):
			last[0] = _books()
	EventBus.game_saved.connect(note)
	await _quit(label)
	EventBus.game_saved.disconnect(note)
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._wait(func() -> bool: return WalkOpening._input_on() and WalkOpening._ob.revealed, 60.0)
	_here()
	var now: Dictionary = _books()
	var was: Dictionary = last[0]
	var diff: PackedStringArray = []
	for k: String in was:
		var same: bool = was[k] == now.get(k)
		if k in ["cubes", "Parts", "clean"]:  # the crews have worked for the seconds since: more is right, less is a loss
			same = int(now[k]) >= int(was[k])
		elif k == "site" and int(was[k]) < 0:  # saved between two bases: the game starts at the nearest
			same = true
		if not same:
			diff.append("%s %s -> %s" % [k, str(was[k]), str(now.get(k))])
	print("%s reload at %s: %d -> %d cubes, %s" % [TAG, label, int(was.get("cubes", 0)), int(now["cubes"]), FullRunLog.status(WalkOpening._so)])
	WalkOpening._check(not was.is_empty() and diff.is_empty() and WalkOpening._input_on(),
		"reload at %s: %d things the same after Continue%s" % [label, was.size(), "" if diff.is_empty() else "; CHANGED: " + ", ".join(diff)])


# --- The ending --------------------------------------------------------------------------------

static func _find(kind: Variant) -> Node:
	for n: Node in WalkOpening._tree.root.find_children("*", "", true, false):
		if is_instance_of(n, kind) and not n.is_queued_for_deletion():
			return n
	return null


static func _ending() -> void:
	if VerdanceEnding.onward_done():
		await _free_play()
		return
	print("%s %.1f min  %.2f%% clean, the way onward: blocker '%s'" % [TAG, FullRunLog.now_min(), _pct() * 100.0, Homeward.departure_blocker(0)])
	if Rusher.on() and Rusher.mode() == "leave" and VerdanceEnding.step() == "":
		await Rusher.leave_now()
	if VerdanceEnding.owes_rest():  # closed after the film: the numbers, credits or card come back
		print("%s the save still owes the end of the ending, from step '%s'" % [TAG, VerdanceEnding.step()])
		await _after_film()
		return
	await WalkOpening._wait(func() -> bool: return Homeward.beat_done(StoryArc.exit_beat(0)), 180.0)
	WalkOpening._check(Homeward.beat_done(StoryArc.exit_beat(0)), "WREN says his exit lines")
	SaveManager.save_game()
	SaveManager.finish_write()
	await WalkOpening._wait(func() -> bool: return bool(GameState.flags.get(EndingWatch.CALLED, false)) or VerdanceEnding.playing, 180.0)
	WalkOpening._check(bool(GameState.flags.get(EndingWatch.CALLED, false)) or VerdanceEnding.playing, "WREN calls Lumi home")
	if not WalkOpening._fails.is_empty():
		return
	print("%s %.1f min  the call home came" % [TAG, FullRunLog.now_min()])
	if not VerdanceEnding.playing and Towns._site != 0:
		await WalkOpening._secs(4.0)
		var sites := WalkOpening._so.sites
		await Towns._open_rocket(sites.rocket_site())
		if not WalkOpening._fails.is_empty():
			return
		var button: Button = WalkTravel._fly_button(sites.picker, sites.site_name(0))
		WalkOpening._check(button != null and not button.disabled, "the rocket offers the flight home (%s)" % sites.site_name(0))
		if button == null:
			return
		await WalkOpening._click(button)
		await Towns._landing(0)
		print("%s %.1f min  landed at home" % [TAG, FullRunLog.now_min()])
		if not _ok("the landing at home"):
			return
	await WalkOpening._wait(func() -> bool: return VerdanceEnding.playing, 120.0)
	WalkOpening._check(VerdanceEnding.playing, "the ending film starts at Landing Yard")
	if not WalkOpening._fails.is_empty():
		return
	print("%s %.1f min  the film plays" % [TAG, FullRunLog.now_min()])
	if Rusher.on():
		await Rusher.through_the_ending()
		print("%s %.1f min  free play after the ending: %s" % [TAG, FullRunLog.now_min(), FullRunLog.status(WalkOpening._so)])
		if WalkOpening._fails.is_empty():
			await _free_play()
		return
	if DevHooks.has("full-run-skip"):
		await WalkOpening._secs(4.0)
		await WalkOpening._key_tap(KEY_ESCAPE)
	await _after_film()


## The ending's numbers: they wait for a press. False when the run cannot go on from here.
static func _numbers() -> bool:
	var stats := _find(EndingStats) as EndingStats
	WalkOpening._check(stats != null, "the numbers follow the film")
	if stats == null:
		return false
	await _real(6.0)
	var said: PackedStringArray = []
	for l: Node in stats.find_children("*", "Label", true, false):
		said.append((l as Label).text)
	print("%s the numbers: %s" % [TAG, " | ".join(said)])
	WalkOpening._check(is_instance_valid(stats) and not stats.is_queued_for_deletion(), "the numbers wait for the player")
	if DevHooks.has("full-run-quit-at-numbers"):  # the game is killed here; the next start must go on with the numbers
		print("%s killed at the numbers, step '%s'" % [TAG, VerdanceEnding.step()])
		OS.kill(OS.get_process_id())
		return false
	await WalkOpening._key_tap(KEY_ENTER)
	return true


static func _after_film() -> void:
	await WalkOpening._wait(func() -> bool: return _find(EndingStats) != null or _find(CreditsRoll) != null, 400.0)
	if _find(EndingStats) != null or _find(CreditsRoll) == null:  # else the save was left at the credits
		if not await _numbers():
			return
	await _until(func() -> bool: return _find(CreditsRoll) != null, 20.0)
	WalkOpening._check(_find(CreditsRoll) != null, "the credits follow the numbers")
	if not WalkOpening._fails.is_empty():
		return
	if DevHooks.has("full-run-credits"):  # let them roll to the end
		await _until(func() -> bool: return _find(CreditsRoll) == null, 400.0)
	else:
		await _real(5.0)
		await WalkOpening._key_tap(KEY_ENTER)
	await _until(func() -> bool: return _find(CreditsRoll) == null and _find(ToBeContinued) != null and _next_card() != null, 30.0)
	var card := _next_card()
	WalkOpening._check(card != null, "the next planet's card follows the credits")
	if card == null:
		return
	await _real(2.5)
	print("%s the card: %s | %s" % [TAG, card._title.text, card._line.text.replace("\n", " / ")])
	var stay: Button = null
	for b: Node in card.find_children("*", "Button", true, false):
		if (b as Button).text == card.tr(ToBeContinued.STAY):
			stay = b
	WalkOpening._check(stay != null, "the card offers to keep playing")
	if stay == null:
		return
	await WalkOpening._click(stay)
	await _until(func() -> bool: return VerdanceEnding.onward_done() and WalkOpening._input_on() and not WalkOpening._tree.paused, 30.0)
	WalkOpening._check(VerdanceEnding.onward_done() and WalkOpening._input_on() and not WalkOpening._tree.paused, "free play: Lumi moves again and the game runs")
	print("%s %.1f min  free play after the ending: %s" % [TAG, FullRunLog.now_min(), FullRunLog.status(WalkOpening._so)])
	if not WalkOpening._fails.is_empty():
		return
	await _free_play()


static func _next_card() -> ToBeContinued:
	for n: Node in WalkOpening._tree.root.find_children("*", "", true, false):
		if n is ToBeContinued and (n as ToBeContinued).is_open:
			return n
	return null


## Two minutes of ordinary work, then a quit and a Continue: the ending must not come again.
static func _free_play() -> void:
	_here()
	var t: float = FullRunLog.now_min()
	var bales: int = int(GameState.stats.get("cubes_made", 0))
	# The card asks for the Mk V drive now, so no hex is outlined: work on the nearest junk instead.
	while FullRunLog.now_min() - t < 4.0 and int(GameState.stats.get("cubes_made", 0)) < bales + 2:
		var f := WalkOpening._w.get("field") as SphereField
		var p := WalkOpening._p
		if not Pace.automatic_press() and p.compartment.fill >= p.capacity() * 0.9:
			await WalkOpening._tap("cube")
			await WalkOpening._secs(2.0)
			continue
		var pid: int = WalkOpening._liftable(f, -1, true)
		if pid >= 0:
			await WalkOpening._scoop_piece(f, pid)
			continue
		var best: int = -1
		for c: int in WalkOpening._so.sites.sm.regions[_at()]:
			if f.removed_fraction(c) < 0.5 and (best < 0 or p.global_position.distance_to(f.hex_center(c)) < p.global_position.distance_to(f.hex_center(best))):
				best = c
		if best < 0:
			break
		await Towns._walk(f.hex_center(best), "junk to clean in free play", 8.0)
	WalkOpening._check(int(GameState.stats.get("cubes_made", 0)) > bales, "Lumi presses bales in free play")
	await _reload("free play")
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._secs(30.0)
	WalkOpening._check(not VerdanceEnding.playing and VerdanceEnding.onward_done() and _next_card() == null, "after Continue the ending does not come back")


## Real seconds: the ending's screens keep their own clock, whatever the game's speed.
static func _real(s: float) -> void:
	await WalkOpening._tree.create_timer(s, true, false, true).timeout


static func _until(done: Callable, s: float) -> void:
	var t0: int = Time.get_ticks_msec()
	while not bool(done.call()) and Time.get_ticks_msec() - t0 < s * 1000.0:
		await _real(0.25)
