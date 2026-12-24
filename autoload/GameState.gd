extends Node
## Owns the persistent game state as plain data. Presentation nodes read from it.
## Runs the fixed-rate simulation tick (10 Hz) independent of frame rate.

const SIM_HZ: float = 10.0
const SAVE_VERSION: int = 7  # v7: planting dropped (seeds -> cubes, planting robots -> Scoopies; owner item 117); v6: away / offline earnings dropped, research and rocket cells on the play clock (item 110); [money] v2: three currencies (cubes, parts, seeds); [pace] v3: Baler / Lift Strength upgrades; [ui2] v4: robot part items -> Parts; v5: the Ledger dropped (item 105)
const RATE_WINDOW_S: float = 60.0
const RATE_TICKS := int(RATE_WINDOW_S * SIM_HZ)

enum Credit { INCOME, AWAY_INCOME, SCALED_REWARD, REFUND, CREW_SALE }

var currencies: Dictionary = {}  # id -> BigNum
var upgrades: Dictionary = {}  # id -> int level
var stats: Dictionary = {}  # id -> float / Dictionary
var flags: Dictionary = {}  # id -> Variant (milestones, tutorial, easter eggs)
## Opaque per-system blobs (field, player, loose cubes, ...). Systems write and read their own key.
var world: Dictionary = {}
## Legacy robot part items ({type, rarity}); [ui2] always folded into Parts (RobotParts.fold_items).
var parts: Array = []
## Per-hub district state. `world` is always districts[current_hub].
var districts: Dictionary = {}
var current_hub: int = 0
## Whole-planet state (PlanetData.to_dict()).
var planet_state: Dictionary = {}
## [orbB] The walkable globe's state (scenes/slice_orbit.gd: schema, cells, sites, positions as
## direction + height). Empty until an --orbit run saves; the flat keys above are left alone.
var orbit: Dictionary = {}
## [orbB] On the globe `world` is the hub site's own dict (inside `orbit`), like a district's on the
## flat game; the flat district's dict waits here, and saves keep writing it unchanged.
var flat_world: Variant = null
## Set while switching districts: the next scene load uses the in-memory state (not saved).
var reload_in_memory: bool = false
## [oldsaves] Top-level keys of the loaded save this build does not know (a later build wrote them,
## then the save came back here through Steam Cloud). Written back as they were, never read.
var unknown_keys: Dictionary = {}
const KNOWN_KEYS: Array[String] = ["version", "created_unix", "saved_unix", "currencies", "income_ticks", "crew_sale_ticks",
	"upgrades", "stats", "flags", "world", "parts", "districts", "current_hub", "planet_state", "orbit", "campaign_parts"]  # the last: CampaignParts.stamp
## When this save was made and last written, by the system clock. For display and for picking the
## newer file only (the title's "last played", Steam Cloud). The game NEVER works out what
## happened "since" them: a save loads as it was saved, whatever the clock says (owner item 110).
var created_unix: float = 0.0
var saved_unix: float = 0.0

var _sim_accum: float = 0.0
## Local production determines request prices. Only sales made by workers
## feed the automatic rate beside the wallet. Both use the same clock.
var _income_log: Array[Vector2] = []
var _crew_sales: Array[Vector2] = []
var _clock: float = 0.0
## The logs hold ticks in Vector2, whole numbers only up to 2^24 (466 h in one sitting): the clock
## starts again long before that.
const CLOCK_REBASE_TICKS: int = 1 << 20


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	new_game()


func new_game() -> void:
	currencies = {"cubes": BigNum.zero(), "parts": BigNum.zero()}  # [money] [v13goals] no seeds
	upgrades = {}
	stats = {
		"cubes_made": 0, "pure_cubes": 0, "perfect_cubes": 0, "lumpy_cubes": 0,
		"junk_removed": {}, "hexes_cleaned": 0, "distance_m": 0.0, "time_played": 0.0,
		"cubes_earned_total": [0.0, 0], "cubes_cashed": 0, "upgrades_bought": 0,
	}
	flags = {}
	world = {}
	parts = []
	districts = {0: world}
	current_hub = 0
	planet_state = {}
	orbit = {}  # [orbB]
	flat_world = null  # [orbB]
	unknown_keys = {}
	created_unix = Time.get_unix_time_from_system()
	saved_unix = 0.0
	_income_log.clear()
	_crew_sales.clear()


var _loader: Node = null


func _physics_process(delta: float) -> void:
	# [v6pace] The play clock and the sim stand still behind the loading screen. The staged world
	# build runs over many frames now, so the clock ran through all of it: 11 s for a player, and
	# 1.5 to 4 game minutes on an 8x autoplay (v5play's "the start got 2.5 minutes slower").
	if _loader == null:
		_loader = get_node_or_null("/root/Loader")
	if _loader != null and bool(_loader.get("active")):
		return
	_sim_accum += delta
	var step: float = 1.0 / SIM_HZ
	while _sim_accum >= step:
		_sim_accum -= step
		_clock += step
		if _income_tick() >= CLOCK_REBASE_TICKS:
			_rebase_clock()
		stats["time_played"] = float(stats.get("time_played", 0.0)) + step
		EventBus.sim_tick.emit(step)


# --- Currency -----------------------------------------------------------------

## [money] Exactly three currencies (core/currencies.gd, data/currencies.json): cubes, parts, seeds.
## Retired ids ("bolts", "data", "compost", ...) still work through the legacy alias layer: they
## read and write the new currency at the table's rate (and warn once in debug builds).
func get_currency(id: String) -> BigNum:
	if not Currencies.is_currency(id) and Currencies.is_legacy(id):
		var r: Array = Currencies.resolve(id, 1.0)
		var per: float = float(r[1])
		return get_currency(str(r[0])).mul_f(1.0 / per) if per > 0.0 else BigNum.zero()
	if not currencies.has(id):
		currencies[id] = BigNum.zero()
	return currencies[id]


func add_currency(id: String, amount: BigNum) -> void:
	_credit_currency(id, amount, Credit.INCOME)


## One payment, whether a Haul Bug sold directly or used the belt.
func add_crew_sale(amount: BigNum) -> void:
	_credit_currency("cubes", amount, Credit.CREW_SALE)


## A landing receipt can cover many hours of crew production. Count all
## that work toward earnings without compressing it into one local sale.
func add_away_cubes(value: float) -> void:
	if value > 0.0:
		_credit_currency("cubes", BigNum.from_float(value), Credit.AWAY_INCOME)


## Requests, events and levels pay a multiple of income. They count in
## earned totals, but paying one must not increase the next one's price.
func award_scaled_cubes(value: float) -> void:
	if value > 0.0:
		_credit_currency("cubes", BigNum.from_float(value), Credit.SCALED_REWARD)


## Older saves have no breakdown. Preserve the existing earnings floor
## until the first scaled award separates production from lifetime income.
func production_earnings() -> float:
	return BigNum.from_serialized(stats.get("cubes_produced_total", stats.get("cubes_earned_total"))).to_float()


## Return a payment to the wallet without reporting the same money as
## fresh income in the Codex, achievement totals or the recent rate.
func refund_currency(id: String, amount: BigNum) -> void:
	if amount.mantissa > 0.0:
		_credit_currency(id, amount, Credit.REFUND)


func _credit_currency(id: String, amount: BigNum, kind: Credit) -> void:
	if not is_finite(amount.to_float()):  # a division by nothing somewhere: the balance would stay endless for good
		push_warning("[money] a payment of %s without an end was dropped" % id)
		return
	if not Currencies.is_currency(id) and Currencies.is_legacy(id):  # [money]
		var per: float = float(Currencies.resolve(id, 1.0)[1])
		if per <= 0.0:
			return
		_credit_currency(Currencies.canonical(id), amount.mul_f(per), kind)
		return
	_change_balance(id, amount, false)
	if kind != Credit.REFUND and id == "cubes" and amount.mantissa > 0.0:
		var total: BigNum = BigNum.from_serialized(stats.get("cubes_earned_total", [0.0, 0]))
		stats["cubes_earned_total"] = total.add(amount).serialize()
		if kind == Credit.SCALED_REWARD:
			if not stats.has("cubes_produced_total"):
				stats.cubes_produced_total = total.serialize()
		elif stats.has("cubes_produced_total"):
			var produced := BigNum.from_serialized(stats.cubes_produced_total)
			stats.cubes_produced_total = produced.add(amount).serialize()
		if kind == Credit.INCOME or kind == Credit.CREW_SALE:
			var tick := _income_tick()
			_record_income(_income_log, tick, amount.to_float())
			if kind == Credit.CREW_SALE:
				_record_income(_crew_sales, tick, amount.to_float())
	EventBus.currency_changed.emit(id, currencies[id])


func can_afford(id: String, amount: BigNum) -> bool:
	if not Currencies.is_currency(id) and Currencies.is_legacy(id):  # [money]
		return get_currency(Currencies.canonical(id)).gte(amount.mul_f(float(Currencies.resolve(id, 1.0)[1])))
	var balance := get_currency(id)
	if balance.exponent < 15 and amount.exponent < 15:
		# [O109] Below 1e15 the wallet is a double: compare the snapped values exactly. BigNum's
		# relative tolerance (4e-15 of the larger) exceeds a whole unit above 2.5e14 and waived it.
		return Currencies.snap_amount(balance.to_float()) >= Currencies.snap_amount(amount.to_float())
	return balance.gte(amount)


func spend(id: String, amount: BigNum) -> bool:
	if not Currencies.is_currency(id) and Currencies.is_legacy(id):  # [money]
		return spend(Currencies.canonical(id), amount.mul_f(float(Currencies.resolve(id, 1.0)[1])))
	if not can_afford(id, amount):
		return false
	_change_balance(id, amount, true)
	EventBus.currency_changed.emit(id, currencies[id])
	return true


## Keep ordinary unit prices exact through subtraction. Subtracting the
## normalized mantissas of two large totals can turn the last unit into
## 0.99999999. Retain BigNum arithmetic beyond whole-number precision.
func _change_balance(id: String, amount: BigNum, debit: bool) -> void:
	var balance := get_currency(id)
	if balance.exponent >= 15 or amount.exponent >= 15:
		var next := balance.sub(amount) if debit else balance.add(amount)
		currencies[id] = BigNum.zero() if next.mantissa < 0.0 else next
		return
	var delta := Currencies.snap_amount(amount.to_float()) * (-1.0 if debit else 1.0)
	if id in WHOLE:
		_keep_whole(id, delta)
		return
	var total := Currencies.snap_amount(balance.to_float()) + delta
	currencies[id] = BigNum.from_float(maxf(Currencies.snap_amount(total), 0.0))


## [v10pace] Owner: "How can i have a fraction of seeds." Seeds and Parts are whole things, but
## their sources pay fractions (a bloom's seed_yield 0.5 x multipliers, 0.3 Parts per scooped metal
## unit, the compost press, scaled prices). The balance is always a whole number; what is left over
## is carried out of sight (flags.whole_carry) and joins the next gain, so nothing is lost.
const WHOLE: Array[String] = ["parts"]


func _keep_whole(id: String, delta: float = 0.0) -> void:
	if not (id in WHOLE):
		return
	var b: BigNum = currencies[id]
	if b.exponent >= 15:
		return
	if not (flags.get("whole_carry") is Dictionary):
		flags["whole_carry"] = {}
	var carry: Dictionary = flags["whole_carry"]
	# A small fraction stays independent of the whole balance, including
	# when a large payment or a save/load leaves that fraction untouched.
	var v := Currencies.snap_amount(b.to_float())
	var whole := floorf(v) + floorf(delta)
	var held: Variant = carry.get(id, 0.0)
	var pending := (v - floorf(v)) + (delta - floorf(delta)) + (float(held) if SaveManager._number(held) else 0.0)
	var completed := Currencies.have_units(pending)
	carry[id] = maxf(pending - completed, 0.0)
	currencies[id] = BigNum.from_float(maxf(whole + completed, 0.0))


## [money] Cost dictionaries ({"cubes": 1500, "parts": 40}, legacy keys folded): affordable / pay.
func can_afford_all(cost: Dictionary, mult: float = 1.0) -> bool:
	var f: Dictionary = Currencies.fold(cost)
	for id: String in Currencies.IDS:
		if float(f.get(id, 0.0)) > 0.0 and not can_afford(id, BigNum.from_float(float(f[id]) * mult)):
			return false
	return true


## For paid orders whose receipt is already staged by the caller. A
## currency listener may save or place another order immediately. Expose
## both balance changes together, without muting unrelated events.
func settle_order(cost: Dictionary, refund: bool = false) -> bool:
	var folded := Currencies.fold(cost)
	if not refund and not can_afford_all(folded):
		return false
	var changed: Array[String] = []
	for id: String in Currencies.IDS:
		var units := float(folded.get(id, 0.0))
		if units > 0.0:
			_change_balance(id, BigNum.from_float(units), not refund)
			changed.append(id)
	for id: String in changed:
		EventBus.currency_changed.emit(id, get_currency(id))
	return true


func spend_all(cost: Dictionary, mult: float = 1.0) -> bool:
	if not can_afford_all(cost, mult):
		return false
	var f: Dictionary = Currencies.fold(cost)
	for id: String in Currencies.IDS:
		if float(f.get(id, 0.0)) > 0.0:
			spend(id, BigNum.from_float(float(f[id]) * mult))
	return true


func add_all(reward: Dictionary, mult: float = 1.0) -> void:
	var f: Dictionary = Currencies.fold(reward)
	for id: String in Currencies.IDS:
		if float(f.get(id, 0.0)) != 0.0:
			add_currency(id, BigNum.from_float(float(f[id]) * mult))


func _income_tick() -> int:
	return roundi(_clock * SIM_HZ)


func _rebase_clock() -> void:
	var tick := _income_tick()
	_trim_income(_income_log, tick)
	_trim_income(_crew_sales, tick)
	var back := float(tick - RATE_TICKS)
	for samples: Array[Vector2] in [_income_log, _crew_sales]:
		for i: int in samples.size():
			samples[i].x -= back
	_clock = RATE_TICKS / SIM_HZ


func _trim_income(samples: Array[Vector2], tick: int) -> void:
	var cutoff := tick - RATE_TICKS
	while not samples.is_empty() and samples[0].x < cutoff:
		samples.pop_front()


## A farm can deliver many bales within one 10 Hz tick. Combine them
## without losing a small payment when the sum exceeds Vector2 precision.
func _record_income(samples: Array[Vector2], tick: int, value: float) -> void:
	_trim_income(samples, tick)
	var sample := Vector2(tick, value)
	if not sample.is_finite() or value <= 0.0:
		return
	while not samples.is_empty() and samples[-1].x == sample.x:
		var prior: Vector2 = samples.pop_back()
		value += prior.y
	sample.y = value
	samples.append(sample)
	if sample.y != value:
		samples.append(Vector2(tick, value - sample.y))


## Average income per second over the recent window (cash-ins are bursty).
func income_rate() -> float:
	return _rate(_income_log)


func crew_sale_rate() -> float:
	return _rate(_crew_sales)


func _rate(samples: Array[Vector2]) -> float:
	var tick := _income_tick()
	_trim_income(samples, tick)
	if samples.is_empty():
		return 0.0
	var total: float = 0.0
	for e: Vector2 in samples:
		total += e.y
	var span := clampf((tick - samples[0].x) / SIM_HZ, 10.0, RATE_WINDOW_S)
	return total / span


## At most one age and amount per tick. Moving to another planet or
## closing the game freezes this world's window until it is active again.
func _save_income(samples: Array[Vector2]) -> Array:
	var tick := _income_tick()
	_trim_income(samples, tick)
	var out := []
	for entry: Vector2 in samples:
		var age := tick - int(entry.x)
		if not out.is_empty() and out[-2] == age:
			out[-1] += entry.y
		else:
			out.append(age)
			out.append(entry.y)
	return out


## This is a quote history only. Loading it never credits the wallet.
## Older saves and incomplete histories start with the lifetime floor.
func _load_income(d: Dictionary) -> void:
	if stats.has("cubes_produced_total"):
		var p: Variant = stats.cubes_produced_total
		var earned := BigNum.from_serialized(stats.get("cubes_earned_total")).to_float()
		if not p is Array or p.size() != 2 or not SaveManager._number(p[0]) or not SaveManager._number(p[1]) \
				or p[0] < 0.0 or production_earnings() > earned * 1.000001:
			stats.erase("cubes_produced_total")
	_load_samples(_income_log, d.get("income_ticks"))
	_load_samples(_crew_sales, d.get("crew_sale_ticks"))
	# Every worker sale must be part of the same tick's total. Discard only
	# the optional HUD history if a damaged save says otherwise.
	if not _crew_sales.is_empty():
		var totals := _save_income(_income_log)
		var crew := _save_income(_crew_sales)
		var j := 0
		for i: int in range(0, crew.size(), 2):
			while j < totals.size() and totals[j] > crew[i]:
				j += 2
			if j >= totals.size() or totals[j] != crew[i] or crew[i + 1] > totals[j + 1] * 1.000001:
				_crew_sales.clear()
				break


func _load_samples(samples: Array[Vector2], raw: Variant) -> void:
	samples.clear()
	if not raw is Array or raw.size() > 2 * (RATE_TICKS + 1) or raw.size() % 2 != 0:
		return
	var previous := RATE_TICKS + 1
	var total := 0.0
	for i: int in range(0, raw.size(), 2):
		var age: Variant = raw[i]
		var value: Variant = raw[i + 1]
		if not SaveManager._number(age) or age < 0 or age >= previous or age != int(age) \
				or not SaveManager._number(value) or value <= 0.0:
			return
		previous = int(age)
		total += float(value)
	if not is_finite(total) or total > production_earnings() * 1.000001:
		return
	var tick := _income_tick()
	for i: int in range(0, raw.size(), 2):
		_record_income(samples, tick - int(raw[i]), float(raw[i + 1]))


# --- Stats --------------------------------------------------------------------

## Counters last a whole game, so one NaN or endless step must not take the count with it.
func inc_stat(id: String, amount: float = 1.0) -> void:
	if not is_finite(amount):
		push_warning("[stats] %s: a step that is not a number was dropped" % id)
		return
	stats[id] = float(stats.get(id, 0.0)) + amount


func add_junk_removed(type_id: String, volume: float) -> void:
	if not is_finite(volume):
		push_warning("[stats] junk_removed.%s: a step that is not a number was dropped" % type_id)
		return
	var d: Dictionary = stats.get("junk_removed", {})
	d[type_id] = float(d.get(type_id, 0.0)) + volume
	stats["junk_removed"] = d


## [orbB] Make `d` the active per-hub dict (the globe's start site); the flat one is kept for saves.
func use_orbit_world(d: Dictionary) -> void:
	if flat_world == null:
		flat_world = world
	world = d


func _districts_for_save() -> Dictionary:
	districts[current_hub] = world if flat_world == null else flat_world  # [orbB]
	var out: Dictionary = {}
	for k: int in districts:
		out[str(k)] = (districts[k] as Dictionary).duplicate(true)
	return out


## Switch the active district (call after the current scene has persisted into `world`).
func switch_hub(i: int) -> void:
	if flat_world != null:  # [orbB] the globe's hub dict is not a flat district
		world = flat_world
		flat_world = null
	districts[current_hub] = world
	current_hub = i
	if not districts.has(i):
		districts[i] = {}
	world = districts[i]


func level_of(upgrade_id: String) -> int:
	return int(upgrades.get(upgrade_id, 0))


# --- Serialization ------------------------------------------------------------

func to_dict() -> Dictionary:
	var cur: Dictionary = {}
	for k: String in currencies:
		cur[k] = (currencies[k] as BigNum).serialize()
	# The stamp is for the title screen and Steam Cloud ("which file is newer"), nothing else.
	# [O110] Never behind the stamp this game was loaded with: a clock set back, or a computer
	# whose clock is behind the one that wrote the loaded save, still writes the newer file.
	saved_unix = Time.get_unix_time_from_system() if not is_finite(saved_unix) else maxf(Time.get_unix_time_from_system(), saved_unix + 1.0)
	# [O055] A read-only garden (Garden.persist_sparse, made fresh for each save and never changed
	# after) is shared with the save thread, not deep-copied: on a planted planet the copy was
	# 100+ ms of the autosave's frame. The copy keeps its key and place. So are the globe's crew and
	# hex levels (SliceOrbit.persist_save): 18,000 hexes and 3,000 robots on a finished planet.
	var kept: Dictionary = {}
	for k: String in SHARED_ORBIT:
		if orbit.get(k) is Dictionary and (orbit[k] as Dictionary).is_read_only():
			kept[k] = orbit[k]
			orbit[k] = null
	var d: Dictionary = _garden_shared(cur)
	for k: String in kept:
		orbit[k] = kept[k]
		d["orbit"][k] = kept[k]
	return d


const SHARED_ORBIT: Array[String] = ["robots", "hex_levels"]


func _garden_shared(cur: Dictionary) -> Dictionary:
	var gd: Variant = world.get("garden")
	if gd is Dictionary and (gd as Dictionary).is_read_only():
		world["garden"] = null
		var d: Dictionary = _to_dict(cur)
		world["garden"] = gd
		var hubs: Array = [d["world"]]
		hubs.append_array((d["districts"] as Dictionary).values())
		if (d["orbit"] as Dictionary).get("hub_worlds") is Dictionary:
			hubs.append_array((d["orbit"]["hub_worlds"] as Dictionary).values())
		for h: Variant in hubs:
			if h is Dictionary and (h as Dictionary).has("garden") and h["garden"] == null:
				h["garden"] = gd
		return d
	return _to_dict(cur)


func _to_dict(cur: Dictionary) -> Dictionary:
	return {  # (a later build's own keys ride along: they never replace one of these)
		"version": SAVE_VERSION,
		"created_unix": created_unix,
		"saved_unix": saved_unix,
		"currencies": cur,
		"income_ticks": _save_income(_income_log),
		"crew_sale_ticks": _save_income(_crew_sales),
		"upgrades": upgrades.duplicate(true),
		"stats": stats.duplicate(true),
		"flags": flags.duplicate(true),
		"world": (world if flat_world == null else (flat_world as Dictionary)).duplicate(true),  # [orbB]
		"parts": parts.duplicate(true),
		"districts": _districts_for_save(),
		"current_hub": current_hub,
		"planet_state": planet_state.duplicate(true),
		"orbit": orbit.duplicate(true),  # [orbB]
	}.merged(unknown_keys.duplicate(true))


## [oldsaves] Levels above today's maximum were paid for in a build that sells more of them (a later
## one, or one from before a balance pass). They work as the maximum here and are remembered
## (flags.levels_over), so a build that knows them again gives them back.
func _keep_levels(saved: Dictionary) -> void:
	var over: Dictionary = flags["levels_over"] if flags.get("levels_over") is Dictionary else {}
	for k: String in upgrades:
		var most: int = Economy.upgrade_max(k) if Economy.upgrade_defs.has(k) else -1
		var paid: int = maxi(int(saved.get(k, 0)), int(over.get(k, 0)))
		if most < 0 or (paid <= most and not over.has(k)):
			continue
		upgrades[k] = mini(paid, most)
		if paid > most:
			over[k] = paid
		else:
			over.erase(k)
	if over.is_empty():
		flags.erase("levels_over")
	else:
		flags["levels_over"] = over


func from_dict(d: Dictionary) -> void:
	new_game()
	created_unix = float(d.get("created_unix", created_unix))
	saved_unix = float(d.get("saved_unix", 0.0))
	for k: Variant in d:
		if not (k in KNOWN_KEYS):
			unknown_keys[k] = d[k]
	var cur: Dictionary = d.get("currencies", {})
	for k: String in cur:
		if Currencies.is_currency(k):  # [money] migrate() already folded legacy ids
			currencies[k] = BigNum.from_serialized(cur[k])
		else:
			add_currency(k, BigNum.from_serialized(cur[k]))
	var ups: Dictionary = d.get("upgrades", {})
	for k: String in ups:
		upgrades[k] = int(ups[k])
		# [O015] A level the data no longer allows (a balance pass lowered max_level, a damaged
		# or edited save) grants only the maximum. Unknown ids are kept as they are.
		if Economy.upgrade_defs.has(k) and Economy.upgrade_max(k) >= 0:
			upgrades[k] = clampi(int(upgrades[k]), 0, Economy.upgrade_max(k))
	var st: Dictionary = d.get("stats", {})
	for k: String in st:
		if not (st[k] is float and not is_finite(st[k])):
			stats[k] = st[k]
	# JSON writes NaN as null: a kind of junk saved that way counts from 0 again, alone.
	var kinds: Dictionary = stats["junk_removed"] if stats["junk_removed"] is Dictionary else {}
	stats["junk_removed"] = kinds
	for k: Variant in kinds.keys():
		if not SaveManager._number(kinds[k]):
			kinds.erase(k)
	_load_income(d)
	flags = (d.get("flags", {}) as Dictionary).duplicate(true)
	_keep_levels(ups)
	if flags.get("cat_friend", false) and not flags.has("pet_friends"):
		flags["legacy_cats"] = true
	world = (d.get("world", {}) as Dictionary).duplicate(true)
	parts = (d.get("parts", []) as Array).duplicate(true)
	current_hub = int(d.get("current_hub", 0))
	planet_state = (d.get("planet_state", {}) as Dictionary).duplicate(true)
	orbit = (d.get("orbit", {}) as Dictionary).duplicate(true)  # [orbB]
	for id: String in WHOLE:  # [v10pace] an older save's 2.5 seeds: 2 on screen, the half carried
		if currencies.has(id):
			_keep_whole(id)
	flat_world = null
	districts = {}
	var ds: Dictionary = d.get("districts", {})
	for k: Variant in ds:
		districts[int(str(k))] = (ds[k] as Dictionary).duplicate(true)
	if districts.has(current_hub):
		world = districts[current_hub]
	else:
		districts[current_hub] = world
