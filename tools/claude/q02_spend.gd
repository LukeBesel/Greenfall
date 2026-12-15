extends RefCounted
## Q02 (issue #98): the opening played by a free spender, measured beside the sensible bot.
## Loaded by tools/autoplay.gd only when the run has --autoplay-spend=plan|free:
##   plan  the usual bot (no change to what it buys), with the Q02 meters below;
##   free  a player who spends freely: every bench visit starts with a "free pass" that buys the
##         cheapest affordable thing, again and again, until nothing is affordable: any listed,
##         unmaxed upgrade (useful or not, no reserve for the card, the next robot or the base)
##         and the bot's next robot (cubes + Parts, the Bots tab open). He walks back to the bench
##         whenever an upgrade is affordable. The usual shopping (the card's step, research, base
##         levels, bench tiers, Glim, stations) then runs on whatever is left. Only what the
##         workbench shows him is bought (see _open_upgrades).
##   useful  the same free spender, but only upgrades the bot calls useful (_useful_upgrade: no
##         upgrades for robots he does not own yet, no belt / baler-station upgrades without them).
## Meters (report key "q02"): the value of each sold bale; every 60 game s a sample of what two
## bales buy (count of upgrades priced at two bales or less, the cheapest upgrade, the first or
## next Scoopie and the card's cube price, each in bales); how long each card step stayed up; the
## free pass's purchases.

var bot: Object
var free: bool = false
var useful_only: bool = false
var _bales: Array[float] = []
var _samples: Array = []
var _sample_t: float = -999.0
var _card: String = ""
var _card_t: float = 0.0
var _cards: Array = []
var _bought: Array = []
var _free_spent: float = 0.0


func _init(p_bot: Object) -> void:
	bot = p_bot
	var mode: String = DevHooks.get_s("autoplay-spend", "plan")
	free = mode in ["free", "useful"]
	useful_only = mode == "useful"
	EventBus.cube_cashed.connect(_on_cashed)
	print("[q02] spend mode: %s" % mode)


func _now() -> float:
	return float(GameState.stats.get("time_played", 0.0))


func _on_cashed(v: BigNum, _p: Vector3) -> void:
	_bales.append(v.to_float())
	if _bales.size() == 2:
		_sample("2nd_bale")


## What one bale sells for now: the mean of the last three sold (0 before the first).
func bale_value() -> float:
	if _bales.is_empty():
		return 0.0
	var n: int = mini(3, _bales.size())
	var s: float = 0.0
	for i: int in range(_bales.size() - n, _bales.size()):
		s += _bales[i]
	return s / float(n)


## Upgrades the workbench shows and sells right now (unlocked, not maxed): Lumi's and the machines'
## (ui/bench_lists.gd upgrades), and robot upgrades only for a type he owns once the Bots tab is
## open (ui/bench_bots.gd). Economy.is_unlocked alone also passes robot upgrades with no robot.
func _open_upgrades() -> Array[String]:
	var out: Array[String] = []
	var fleet: Fleet = bot.world.get("fleet") as Fleet
	for id: String in Economy.upgrade_order:
		if not Economy.is_unlocked(id) or Economy.is_maxed(id):
			continue
		var rt: String = str(Economy.upgrade_defs[id].get("robot", ""))
		if rt != "" and (fleet == null or not BenchTiers.tab_open("bots") or fleet.count(rt) == 0):
			continue
		out.append(id)
	return out


## Called by the bot's _manage once a game second.
func tick() -> void:
	var w: Node = bot.world
	var ob: Objectives = w.get("objectives") as Objectives
	var key: String = str(ob.current().get("id", "")) if ob else ""  # the step id (bench steps have no key)
	if key != _card:
		if _card != "":
			_cards.append([_card, snappedf(_card_t / 60.0, 0.1), snappedf((_now() - _card_t) / 60.0, 0.1)])
		_card = key
		_card_t = _now()
		print("[q02] %5.1f min card -> %s" % [_now() / 60.0, key])
	if _now() - _sample_t >= 60.0:
		_sample("")


func _sample(tag: String) -> void:
	if tag == "":
		_sample_t = _now()
	var w: Node = bot.world
	var bv: float = bale_value()
	var two: float = bv * 2.0
	var cubes: float = GameState.get_currency("cubes").to_float()
	var n_le: int = 0
	var cheapest: float = INF
	for id: String in _open_upgrades():
		var c: float = Economy.upgrade_cost(id).to_float()
		cheapest = minf(cheapest, c)
		if two > 0.0 and c <= two:
			n_le += 1
	var scoop_c: float = -1.0
	var scoop_p: float = -1.0
	if w.get("fleet") != null and Economy.robots.has("scoopie"):
		scoop_c = (w.fleet as Fleet).build_cost("scoopie").to_float()
		scoop_p = (w.fleet as Fleet).build_parts("scoopie").to_float()
	var card_c: float = float(bot._card_cost().get("cubes", 0.0))
	var s: Dictionary = {"t_min": snappedf(_now() / 60.0, 0.1), "tag": tag, "bales_sold": _bales.size(), "bale": snappedf(bv, 0.1),
		"cubes": snappedf(cubes, 1.0), "parts": snappedf(GameState.get_currency("parts").to_float(), 1.0),
		"upgrades_bought": int(GameState.stats.get("upgrades_bought", 0)), "upg_le_2bales": n_le,
		"cheapest_upg_bales": snappedf(cheapest / bv, 0.1) if bv > 0.0 and cheapest < INF else -1.0,
		"scoopie_bales": snappedf(scoop_c / bv, 0.1) if bv > 0.0 and scoop_c >= 0.0 else -1.0, "scoopie_parts": scoop_p,
		"card": _card, "card_cubes": card_c, "card_bales": snappedf(card_c / bv, 0.1) if bv > 0.0 else -1.0,
		"robots": (w.fleet as Fleet).robot_total() if w.get("fleet") != null else 0, "hub": int(w.hub.level) if w.get("hub") else 0}
	_samples.append(s)
	print("[q02] sample %s" % JSON.stringify(s))


## What the free spender looks at: every open upgrade, or (useful) the bot's useful ones.
func _shop_upgrades() -> Array[String]:
	if not useful_only:
		return _open_upgrades()
	var out: Array[String] = []
	for id: String in _open_upgrades():
		if bot._useful_upgrade(id):
			out.append(id)
	return out


## True when a free spender would walk back to the bench (any upgrade affordable).
func any_affordable() -> bool:
	for id: String in _shop_upgrades():
		if GameState.can_afford("cubes", Economy.upgrade_cost(id)):
			return true
	return false


## The free spender at the bench: cheapest affordable thing first, until nothing is affordable.
func free_pass() -> void:
	var w: Node = bot.world
	var fleet: Fleet = w.get("fleet") as Fleet
	var guard: int = 0
	while guard < 60:
		guard += 1
		var best: String = ""
		var best_c: float = INF
		for id: String in _shop_upgrades():
			var c: float = Economy.upgrade_cost(id).to_float()
			if c < best_c and GameState.can_afford("cubes", Economy.upgrade_cost(id)):
				best_c = c
				best = id
		var robot: String = ""
		if fleet != null and BenchTiers.tab_open("bots"):
			robot = str(bot._next_robot())
			if robot != "" and fleet.can_build(robot) and fleet.build_cost(robot).to_float() < best_c:
				best_c = fleet.build_cost(robot).to_float()
				best = "robot:" + robot
		if best == "":
			return
		if best.begins_with("robot:"):
			var at: Vector3 = w.upgrades.build_at.call() if w.upgrades.build_at.is_valid() else Vector3(-1.4, 0, 2.2)
			var bay: BotBay = BotBay.of(w)
			if bay and bay.visible:
				at = bay.build_point()
			if fleet.build(robot, at) == null:
				return
		elif Economy.buy_upgrade(best, 1) == 0:
			return
		_free_spent += best_c
		_bought.append([snappedf(_now() / 60.0, 0.1), best, snappedf(best_c, 1.0)])
		print("[q02] %5.1f min free buy %s for %.0f" % [_now() / 60.0, best, best_c])


func report() -> Dictionary:
	var cards: Array = _cards.duplicate()
	if _card != "":
		cards.append([_card, snappedf(_card_t / 60.0, 0.1), snappedf((_now() - _card_t) / 60.0, 0.1)])
	return {"mode": DevHooks.get_s("autoplay-spend", "plan"), "bale_values": _bales.slice(0, 40), "bales_sold": _bales.size(), "samples": _samples,
		"card_steps": cards, "free_buys": _bought, "free_spent": snappedf(_free_spent, 1.0)}
