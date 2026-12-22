class_name FullRunLog
extends Node
## Dev: a timeline of a long run (--full-run-log, and always with --full-run, tools/full_run.gd).
## It only watches. Every LOG_MIN game minutes, and at each first (sale, robot, base, percent), it
## prints a [full-run] line on the save's own play clock, so the legs of one save add up. A stretch
## of GAP_MIN game minutes with nothing bought, opened or woken is flagged. It hangs on the tree's
## root, so a reload of the world does not end it.

const TAG := "[full-run]"
const LOG_MIN: float = 3.0
const GAP_MIN: float = 6.0

static var _me: FullRunLog

var so: SliceOrbit
var _next: float = -1.0
var _last_buy: float = -1.0
var _last_what: String = "start"
var _flagged: bool = false
var _seen: Dictionary = {}
var _was: Dictionary = {}
var _t: float = 0.0
var _cubes: float = -1.0
var _made: float = 0.0
var _last_toast: String = ""


static func attach(p_so: SliceOrbit) -> void:
	if _me == null:
		_me = FullRunLog.new()
		_me.name = "FullRunLog"
		_me.process_mode = Node.PROCESS_MODE_ALWAYS
		p_so.w.get_tree().root.add_child.call_deferred(_me)
	_me.so = p_so


## A single payment of a tenth of the wallet or more (and over 5000), and what kind it was.
func _money(id: String, amount: BigNum) -> void:
	if id != "cubes":
		return
	var now: float = amount.to_float()
	var made: float = GameState.production_earnings()
	if now - _cubes > maxf(5000.0, _cubes * 0.1) and _cubes >= 0.0:
		print("%s %.1f min  one payment of %d cubes (%s), wallet was %d, last toast \"%s\"" % [TAG, now_min(), int(now - _cubes),
			"work" if made > _made else "reward", int(_cubes), _last_toast])
	_cubes = now
	_made = made


static func now_min() -> float:
	return float(GameState.stats.get("time_played", 0.0)) / 60.0


## Marks something new in the player's hands (a purchase, a base, a machine).
static func bought(what: String) -> void:
	if _me == null:
		return
	var t: float = now_min()
	if _me._last_buy >= 0.0 and t - _me._last_buy > GAP_MIN:
		print("%s GAP %.1f min with nothing bought or opened: %.1f to %.1f (%s, then %s)" % [TAG, t - _me._last_buy, _me._last_buy, t, _me._last_what, what])
	_me._last_buy = t
	_me._last_what = what
	_me._flagged = false


func _ready() -> void:
	EventBus.upgrade_bought.connect(func(id: String, lv: int) -> void: _event("%s %d" % [id, lv]))
	EventBus.robot_built.connect(func(n: String) -> void: _event("robot %s" % n))
	EventBus.research_completed.connect(func(id: String) -> void: print("%s %.1f min  research done: %s" % [TAG, now_min(), id]))
	EventBus.cube_cashed.connect(func(_v: BigNum, _p: Vector3) -> void: _first("first sale"))
	EventBus.currency_changed.connect(_money)
	EventBus.cube_made.connect(func(info: Dictionary) -> void:
		var v: Variant = info.get("value", 0.0)
		var worth: float = (v as BigNum).to_float() if v is BigNum else float(v)
		if worth > 5000.0:
			print("%s %.1f min  Lumi pressed a bale worth %d: %s" % [TAG, now_min(), int(worth), str(info).left(500)]))
	EventBus.toast.connect(func(t: String, _k: String) -> void: _last_toast = t)
	EventBus.hex_cleaned.connect(func(_h: int, _p: Vector3, _b: BigNum) -> void: _first("first clean hex"))


func _event(what: String) -> void:
	print("%s %.1f min  %s" % [TAG, now_min(), what])
	bought(what)


func _first(what: String) -> void:
	if not _seen.has(what):
		_seen[what] = true
		print("%s %.1f min  (this process) %s" % [TAG, now_min(), what])


static func _sold(hub: int, value: float) -> void:
	if value > 5000.0:
		print("%s %.1f min  the crew of hub %d sold a load for %d" % [TAG, now_min(), hub, int(value)])


## What the save holds that a player pays for or opens.
static func owned(p_so: SliceOrbit) -> Dictionary:
	var out: Dictionary = {"bench": BenchTiers.tier(), "tower": SignalTower.tier(), "base": int(GameState.world.get("hub_level", 1)),
		"rocket": RocketTiers.tier() if Hub.rocket_built() else 0, "woken": HubPlan.woken_count(_planet(p_so)),
		"research": str(Research.active_id()), "glim": bool(GameState.flags.get("glim_repaired", false)),
		"drive": Homeward.drive(), "requests claimed": int(GameState.stats.get("contracts_done", 0))}
	var fl: Fleet = p_so.w.get("fleet") as Fleet
	if fl:
		if fl is SphereFleet and (fl as SphereFleet).crew and not (fl as SphereFleet).crew.hub_bale_cashed.is_connected(_sold):
			(fl as SphereFleet).crew.hub_bale_cashed.connect(_sold)
		for t: String in Economy.robot_order:
			out["tier_" + t] = fl.tier_of(t)
	for i: int in HubPlan.entries(_planet(p_so)).size() + 1:
		for b: String in ["bench", "bot_bay"]:
			out["%s@%d" % [b, i]] = i > 0 and FarYard.is_built(i, b)
	return out


static func _planet(p_so: SliceOrbit) -> String:
	return p_so.sites.sm.planet_id


func _process(delta: float) -> void:
	_t += delta
	if _t < 1.0 or so == null or not is_instance_valid(so) or not is_instance_valid(so.w) or Loader.busy():
		return
	_t = 0.0
	if so.sites == null or so.sites.sm == null or so.w.get("objectives") == null or SaveManager.loading():
		return
	var t: float = now_min()
	if _next < 0.0:
		_next = t
		_last_buy = t
		_was = owned(so)
	var have: Dictionary = owned(so)
	for k: String in have:
		if have[k] != _was.get(k):
			if not (k == "research" and str(have[k]) == ""):
				_event("%s: %s -> %s  %s" % [k, _was.get(k), have[k], status(so)])
	_was = have
	var pct: float = so.sites.planet_fraction() * 100.0
	for m: int in [1, 5, 10, 13, 15, 16]:
		if pct >= m and not _seen.has(m):
			_seen[m] = true
			print("%s %.1f min  at or past %d%% clean" % [TAG, t, m])
	if not _flagged and t - _last_buy > GAP_MIN:
		_flagged = true
		print("%s %.1f min  FLAG: over %.0f min since anything was bought or opened (last: %s)  %s" % [TAG, t, GAP_MIN, _last_what, status(so)])
	if t >= _next:
		_next = t + LOG_MIN
		print("%s %.1f min  %s" % [TAG, t, status(so)])


static func status(p_so: SliceOrbit) -> String:
	var ob: Objectives = p_so.w.get("objectives") as Objectives
	var cur: Dictionary = ob.current() if ob else {}
	var fl: Fleet = p_so.w.get("fleet") as Fleet
	var bots: Array[String] = []
	if fl:
		for ty: String in Economy.robot_order:
			if fl.count(ty) > 0:
				bots.append("%s %d" % [ty, fl.count(ty)])
	var n: Vector2i = p_so.sites.sm.planet_counts()
	return "%.2f%% (%d/%d) | %d cubes %d Parts | %s | base %d, %d woken, at %d | card %s \"%s\"" % [p_so.sites.planet_fraction() * 100.0, n.x, n.y,
		int(GameState.get_currency("cubes").to_float()), int(GameState.get_currency("parts").to_float()), ", ".join(bots),
		int(GameState.world.get("hub_level", 1)), HubPlan.woken_count(p_so.sites.sm.planet_id), p_so.sites.purpose.site if p_so.sites.purpose else -1,
		str(cur.get("id", "")), str(cur.get("text", "")).replace("\n", " ")]
