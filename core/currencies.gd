class_name Currencies
extends RefCounted
## [money] The single source of truth for currencies (data/currencies.json): exactly Cubes and
## Parts ([v13goals] Seeds went with planting: a legacy id now, worth nothing outside a save). Everything else is a legacy id that maps onto one of them at a fixed rate, so
## `GameState.add_currency("bolts", x)` from older code (or another branch mid-merge) still works:
## it becomes Parts at the table's rate and warns once per id in debug builds. Saves use the same
## table (SaveManager.migrate, version 2).

const PATH: String = "res://data/currencies.json"
const CUBES: String = "cubes"
const PARTS: String = "parts"
const SEEDS: String = "seeds"  ## [v13goals] a legacy id (old saves, old data): see data/currencies.json
const IDS: Array[String] = [CUBES, PARTS]

static var _cfg: Dictionary = {}
static var _warned: Dictionary = {}
## Tests turn the debug warning off so expected alias calls don't spam the log.
static var warn_legacy: bool = true


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		var f := FileAccess.open(PATH, FileAccess.READ)
		if f:
			var v: Variant = JSON.parse_string(f.get_as_text())
			if v is Dictionary:
				_cfg = v
	return _cfg


## What a robot crew's sale of `value` pays on `planet` ("" = the one Lumi
## is on): all of it before the ending, less on a full wallet after it (after_ending in the data).
static func crew_pay(value: float, planet: String = "") -> float:
	if not VerdanceEnding.over():
		return value
	if planet == "":
		planet = planet_id()
	return eased_pay(value, GameState.get_currency(CUBES).to_float(), planet)


## Two payments in a row give the same as one of their sum, so short trips add up to a long one.
static func eased_pay(value: float, balance: float, planet: String) -> float:
	var c: Dictionary = cfg().get("after_ending", {})
	if planet != str(c.get("planet", "")) or value <= 0.0:
		return value
	return ease_over(value, balance, float(c["full_until"]), float(c["ease"]))


## `value` in full while the balance is under `full_until`, then less and less above it. At
## full_until + 3 x `e` a sale pays a quarter.
static func ease_over(value: float, balance: float, full_until: float, e: float) -> float:
	var full: float = clampf(full_until - balance, 0.0, value)
	var over: float = e + maxf(0.0, balance + full - full_until)
	var rest: float = 2.0 * e * (value - full)
	return full + rest / (sqrt(over * over + rest) + over)


static func ids() -> Array[String]:
	return IDS


static func is_currency(id: String) -> bool:
	return id in IDS


static func is_legacy(id: String) -> bool:
	return (cfg().get("legacy", {}) as Dictionary).has(id)


## A currency's display entry (name, short, icon, color, desc). [planets-money] "cubes" gives the
## current planet's money (local_def), so every name, icon and colour that reads through here
## follows the planet.
static func def(id: String) -> Dictionary:
	if id == CUBES:
		return local_def()
	return _base_def(id)


static func _base_def(id: String) -> Dictionary:
	for c: Dictionary in cfg().get("currencies", []):
		if str(c["id"]) == id:
			return c
	return {}


# --- [planets-money] Each planet's own money -------------------------------------------------
# Each planet is its own world save, so the "cubes" balance already is that planet's money. Only
# what the player sees changes: data/currencies.json "local" gives each planet its own name, icon,
# colour and words (Ochre: Glass, Tidewell: Salt, Rime: Ice, Anvil: Ingots). Verdance, Cradle Mode
# worlds and any planet not listed keep Cubes. The id stays "cubes" in saves, costs and code.

const VERDANCE: String = "verdance"
static var _local: Dictionary = {}  # planet id -> merged display entry


## The planet whose money the player sees now: the globe's planet (PlanetCfg.use_planet, which
## --orbit-planet also sets), else the profile's current world, else Verdance. Safe with no
## profile or world loaded (tests, title screen).
static func planet_id() -> String:
	if PlanetCfg.current != "":
		return PlanetCfg.current
	return world_planet()


## The planet of a profile world record (`w`; empty = the profile's current world, if one is
## loaded). Worlds without a system planet (Cradle Mode) use Verdance's money.
static func world_planet(w: Dictionary = {}) -> String:
	if w.is_empty():
		if CradleMode.profile.is_empty():
			return VERDANCE
		w = CradleMode.current_world()
	var v: Variant = w.get("planet", "")
	if v is int or v is float:
		v = Homeward.planet_def(int(v)).get("id", "")
	var id: String = str(v)
	return id if id != "" else VERDANCE


## The cubes entry as planet `planet` shows it ("" = the current planet): its own name, short
## name, unit word, icon, colour and desc. Unknown planets get Verdance's Cubes.
static func local_def(planet: String = "") -> Dictionary:
	var pid: String = planet if planet != "" else planet_id()
	if _local.has(pid):
		return _local[pid]
	var out: Dictionary = _base_def(CUBES).duplicate()
	var over: Variant = (cfg().get("local", {}) as Dictionary).get(pid)
	if over is Dictionary and not pid.begins_with("_"):
		out.merge(over as Dictionary, true)
	out["id"] = CUBES
	out["money"] = str(out.get("money", CUBES))
	_local[pid] = out
	return out


## The planet's money word set for counted text (L10nFmt): cubes, glass, salt, ice or ingots.
static func local_money(planet: String = "") -> String:
	return str(local_def(planet).get("money", CUBES))


## "Cubes" / "Glass" / "Salt" / "Ice" / "Ingots" (translated): the money's name, for titles.
static func local_name(planet: String = "") -> String:
	return TranslationServer.translate(str(local_def(planet).get("name", "Cubes")))


## The money inside a sentence, translated: "cubes", "glass", "salt", "ice", "ingots"
## ("Not enough %s").
static func local_unit(planet: String = "") -> String:
	return TranslationServer.translate(str(local_def(planet).get("unit", "cubes")))


## HudIcons kind of the planet's money (cube, glass, salt, ice, ingot).
static func local_icon(planet: String = "") -> String:
	return str(local_def(planet).get("icon", "cube"))


static func local_color(planet: String = "") -> Color:
	return Color.html(str(local_def(planet).get("color", "#f4ecd8")))


## True where the money is Verdance's Cubes (the metal cube on the HUD).
static func local_is_cubes(planet: String = "") -> bool:
	return local_money(planet) == CUBES


## "12 glass" / "1 ingot": an amount of planet `planet`'s money ("" = the current planet).
static func local_amount(v: float, planet: String = "", plus: bool = false) -> String:
	return L10nFmt.amount(CUBES, v, plus, planet)


## Player-facing name (translated at display time).
static func display_name(id: String) -> String:
	return TranslationServer.translate(str(def(canonical(id)).get("name", id.capitalize())))


static func short_name(id: String) -> String:
	return TranslationServer.translate(str(def(canonical(id)).get("short", id.to_upper())))


## HudIcons kind for a currency (legacy ids get their new currency's icon).
static func icon(id: String) -> String:
	return str(def(canonical(id)).get("icon", "part"))


## The currency an id is paid in now ("bolts" -> "parts"). Unknown ids pass through unchanged.
static func canonical(id: String) -> String:
	if id in IDS:
		return id
	var l: Dictionary = (cfg().get("legacy", {}) as Dictionary).get(id, {})
	return str(l.get("to", id)) if not l.is_empty() else id


## New units per old unit (1 for the three currencies and unknown ids).
static func rate(id: String, for_save: bool = false) -> float:
	if id in IDS:
		return 1.0
	var l: Dictionary = (cfg().get("legacy", {}) as Dictionary).get(id, {})
	if l.is_empty():
		return 1.0
	if for_save and l.has("save"):
		return float(l["save"])
	return float(l.get("rate", 1.0))


## Resolves a (possibly legacy) id + amount to [currency id, amount in that currency].
static func resolve(id: String, amount: float) -> Array:
	if id in IDS:
		return [id, amount]
	if is_legacy(id):
		_warn(id)
		return [canonical(id), amount * rate(id)]
	return [id, amount]


static func _warn(id: String) -> void:
	if not warn_legacy or not OS.is_debug_build() or _warned.has(id):
		return
	_warned[id] = true
	push_warning("[money] legacy currency '%s' is now '%s' (x%s); update the caller" % [id, canonical(id), str(rate(id))])


## A cost/reward dictionary with legacy keys folded into the three currencies
## ({"cubes": 100, "sheet_metal": 20, "bolts": 4} -> {"cubes": 100, "parts": 40}).
## Keys that aren't currencies at all (e.g. "research_tier") are kept as they are.
static func fold(d: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for k: Variant in d:
		var id: String = str(k)
		var v: Variant = d[k]
		if not (v is float or v is int) or not (id in IDS or is_legacy(id)):
			out[id] = v
			continue
		var c: String = canonical(id)
		out[c] = float(out.get(c, 0.0)) + float(v) * rate(id)
	return out


## Short cost line in the three currencies, fixed order, consistent glyphs: "1.2K cubes · 40 parts".
static func cost_text(cost: Dictionary, mult: float = 1.0, exact: bool = false) -> String:
	var f: Dictionary = fold(cost)
	var bits: Array[String] = []
	for id: String in IDS:
		var v: float = float(f.get(id, 0.0)) * mult
		if v <= 0.0:
			continue
		bits.append(L10nFmt.amount(id, price_units(v) if exact else display_price(v), false, "", exact))
	return "  ·  ".join(bits)


# --- [v10ui] What the player HAS: one text for every screen ---------------------------------
# Owner, playtest 3: "Counts are showing different numbers here on the top right and left" (the
# HUD rounded 23.6 to 24, the card floored it to 23). Every place that shows how much of a
# currency the player has goes through have_text(): whole units, rounded DOWN (you never see a
# cube you cannot spend). Costs keep amount_text() (rounded up).

static var _hud_shown: float = 0.0
static var _hud_parts_held: float = 0.0  # found Parts still flying into the counter
static var _hud_frame: int = -10


## Correct only floating-point noise at a whole-unit boundary. The wallet
## comparison uses the same tolerance. A genuine shortfall stays short.
static func snap_amount(v: float, scale: float = 0.0) -> float:
	var nearest := roundf(v)
	return nearest if absf(v - nearest) <= maxf(absf(v), scale) * BigNum.COMPARE_EPS else v


static func have_units(v: float) -> float:
	return floorf(snap_amount(maxf(v, 0.0)))


## Capture immediately after a sale or clean, including any whole unit
## completed by fractional credit from an earlier payment.
static func local_gain(paid: float) -> float:
	var balance := GameState.get_currency(CUBES).to_float()
	if balance < 1.0e15:
		# Undoing a large payment retains the precision of the larger number.
		var before := snap_amount(balance - paid, balance)
		return have_units(balance) - have_units(before)
	return have_units(paid)


## Above the exact wallet range, leave room for both sides of a comparison
## and the multiplication that converts a displayed tick back to units.
const DISPLAY_EPS := BigNum.COMPARE_EPS * 0.25


## Group whole units for a purchase decision. The corner and list badges
## keep their compact format. Avoid int conversion on astronomical totals.
static func exact_text(v: float) -> String:
	var units := have_units(v)
	if units >= 1.0e15:
		# Keep the wallet's precision when grouping all digits would be unwieldy.
		var number := BigNum.from_float(units)
		var tidy := roundf(number.mantissa * 1.0e14) / 1.0e14
		var places := 14 if absf(tidy - number.mantissa) <= number.mantissa * DISPLAY_EPS else 15
		if Settings.number_format != BigNum.Format.SCIENTIFIC:
			places -= number.exponent % 3
		return number.format(Settings.number_format, places)
	var digits := str(int(units))
	for i: int in range(digits.length() - 3, 0, -3):
		digits = digits.insert(i, "\u00a0")  # Nonbreaking space in the workbench fonts.
	return digits


## The amount as the player sees it: floored to whole units, then the number format.
static func have_text(v: float) -> String:
	return Settings.fmt(BigNum.from_float(display_balance(v)))


## How much of `id` to show right now. Cubes and Parts follow the HUD counter while it is on screen
## (it counts up as they land), so the card never runs ahead of the corner; else the real amount.
static func shown(id: String) -> float:
	var on_hud := Engine.get_process_frames() - _hud_frame <= 1
	if id == "cubes" and on_hud:
		return _hud_shown
	var have_now := GameState.get_currency(id).to_float()
	return maxf(0.0, have_now - _hud_parts_held) if id == PARTS and on_hud else have_now


## The HUD counter reports what it is showing this frame (ui/currency_cluster.gd).
static func hud_shows(v: float, parts_held: float = 0.0) -> void:
	_hud_shown = v
	_hud_parts_held = parts_held
	_hud_frame = Engine.get_process_frames()


## "23" for what the player has of a currency now (HUD, card, bench, Bot Bay, panels).
static func have(id: String) -> String:
	return have_text(shown(id))


## [O109] The balance in exact digits ("1 499"), for a line that also shows a compact price: a short
## balance never reads the same as the price ("1.5K cubes (have 1.5K)"). Same shown value as have().
static func have_exact(id: String) -> String:
	return exact_text(shown(id))


## A scaled price is payable in whole units. Ignore roundoff near an integer.
static func price_units(v: float) -> float:
	return ceilf(snap_amount(v))


## [v10ui] How many more are needed for a price of `need`: the price (rounded up, as it is shown)
## minus the balance as it is shown (rounded down). 49.6 cubes and a price of 55: "49", "need 6".
static func missing(id: String, need: float) -> float:
	return maxf(0.0, price_units(need) - have_units(GameState.get_currency(id).to_float()))


## First outstanding balance, in the same order as the price row.
static func need_text(price: Dictionary, exact: bool = false) -> String:
	var cost := fold(price)
	for cid: String in IDS:
		var need: float = float(cost.get(cid, 0.0))
		var left := missing(cid, need)
		if left > 0.0:
			var amount := L10nFmt.amount(cid, left, false, "", true) if exact else amount_text(cid, left)
			return TranslationServer.translate("You still need %s.") % amount
	return ""


static func missing_text(id: String, need: float) -> String:
	return Settings.fmt(BigNum.from_float(display_price(missing(id, need))))


## "23 cubes": what the player has, with its unit.
## A paused shop can spend the full payment before its last cube lands.
static func have_amount_text(id: String, spendable: bool = false) -> String:
	var balance := GameState.get_currency(id).to_float() if spendable else shown(id)
	return L10nFmt.amount(id, display_balance(balance))


## "1.2K cubes" / "40 parts" / "3 seeds" (whole units, rounded up so a cost is never under-read).
static func amount_text(id: String, v: float) -> String:
	return L10nFmt.amount(id, display_price(v))


## The same two decimal places as BigNum.format. A wallet can only lose
## digits and a cost can only gain them. Use the actual tick, not an
## approximate comparison of scaled values (one unit at 600T still counts).
static func _compact(units: float, up: bool) -> float:
	if units < 1000.0 or not is_finite(units):
		return units
	var e: int = BigNum.from_float(units).exponent
	var scale: int = e if Settings.number_format == BigNum.Format.SCIENTIFIC else int(floor(e / 3.0)) * 3
	var step := pow(10.0, scale - 2)
	var tick := roundf(units / step)
	var candidate := tick * step
	# Above the whole-unit wallet, powers of ten can themselves be imprecise.
	# Allow less than half a comparison's tolerance on either side of a tick.
	if units >= 1.0e15 and absf(candidate - units) <= units * DISPLAY_EPS:
		return units
	if up and candidate < units:
		return (tick + 1.0) * step
	if not up and candidate > units:
		return (tick - 1.0) * step
	return candidate


## Compact balances and payouts never advertise an unearned unit.
static func display_balance(v: float) -> float:
	return _compact(have_units(v), false)


## Compact prices and shortfalls never promise a discount.
static func display_price(v: float) -> float:
	return _compact(price_units(v), true)


## Save migration: folds a serialized currencies dict ({id: [mantissa, exp]}) into the three.
## Returns {currencies: {...}, into: {target: amount}} where `into` holds balances that have a
## non-currency home (old compost -> the compost press hopper).
static func migrate_serialized(cur: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var into: Dictionary = {}
	for k: Variant in cur:
		var id: String = str(k)
		var amt: BigNum = BigNum.from_serialized(cur[k]) if cur[k] is Array else BigNum.from_float(float(cur[k]))
		if id in IDS:
			out[id] = (BigNum.from_serialized(out[id]) if out.has(id) else BigNum.zero()).add(amt).serialize()
			continue
		var l: Dictionary = (cfg().get("legacy", {}) as Dictionary).get(id, {})
		if l.is_empty():
			continue  # unknown ids are dropped (nothing reads them)
		if l.has("into"):
			var t: String = str(l["into"])
			into[t] = float(into.get(t, 0.0)) + amt.to_float()
			continue
		var c: String = str(l.get("to", CUBES))
		var conv: BigNum = amt.mul_f(rate(id, true))
		out[c] = (BigNum.from_serialized(out[c]) if out.has(c) else BigNum.zero()).add(conv).serialize()
	return {"currencies": out, "into": into}
