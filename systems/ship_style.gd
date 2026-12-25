class_name ShipStyle
extends RefCounted
## [ui7] The ship's looks (data/ship_style.json): hull paint, trim and engine glow, changed only at
## the Locker (Rocket section). ShipModel reads paint_color(), trim_color() and glow_color() when
## it builds its materials. State: GameState.flags["ship_style"] = {paint, trim, glow, owned: []}.

const PATH: String = "res://data/ship_style.json"
const SLOTS: Array[String] = ["paints", "trims", "glows"]
const KEY: Dictionary = {"paints": "paint", "trims": "trim", "glows": "glow"}
## The ship's own colours (ShipModel's PEARL / ACCENT / GLOW) when nothing is chosen.
## [art-bases] The Settler livery (docs/ART_DIRECTION.md): shell white, one service-orange band; the
## line lights and engine glow are amber by default (cyan is Lumi's colour: a later Locker choice).
const DEFAULTS: Dictionary = {"paints": Color(0.85, 0.82, 0.77), "trims": Color(0.85, 0.47, 0.17), "glows": Color(1.0, 0.7, 0.26)}

static var _cfg: Dictionary = {}


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func st() -> Dictionary:
	var v: Variant = GameState.flags.get("ship_style")
	if not (v is Dictionary):
		v = {}
		GameState.flags["ship_style"] = v
	return v


static func items(slot: String) -> Array:
	return cfg().get(slot, [])


static func item(slot: String, id: String) -> Dictionary:
	for it: Dictionary in items(slot):
		if str(it["id"]) == id:
			return it
	return {}


static func worn(slot: String) -> String:
	var id: String = str(st().get(KEY[slot], ""))
	if id == "" and not items(slot).is_empty():
		id = str(items(slot)[0]["id"])
	return id


static func _owned() -> Array:
	var v: Variant = st().get("owned")
	if not (v is Array):
		v = []
		st()["owned"] = v
	return v


## Unlocked: free, the ship's Mk reached, bought, or its planet clean enough.
static func unlocked(slot: String, id: String) -> bool:
	var choice := item(slot, id)
	if choice.is_empty():
		return false
	var u: Dictionary = choice.get("unlock", {})
	if u.is_empty() or ("%s:%s" % [slot, id]) in _owned():
		return true
	if u.has("tier"):
		# Mk V and later are orbital drives, beyond the four local rocket tiers.
		return LockerCabinet.owned() and ShipTiers.look() >= int(u["tier"])
	if u.has("planet"):
		# The best share ever kept in the profile: open on every world from then on.
		return LockerCabinet.owned() and _clean_enough(u, Homeward.stored_pct(Homeward.planet_index(str(u["planet"]))))
	return false


static func _clean_enough(u: Dictionary, share: float) -> bool:
	return share >= float(u.get("clean", 1.0)) - Homeward.SHARE_EPS


## One line for the radio when planet k's clean share rose from `before` to `now` and that opened a
## look ("" for none). An older save that is past the mark already has the looks and hears nothing.
static func opened_line(k: int, before: float, now: float) -> String:
	if now <= before or not LockerCabinet.owned():
		return ""
	var names: PackedStringArray = []
	for slot: String in SLOTS:
		for it: Dictionary in items(slot):
			var u: Dictionary = it.get("unlock", {})
			if u.has("planet") and Homeward.planet_index(str(u["planet"])) == k and _clean_enough(u, now) and not _clean_enough(u, before):
				names.append(TranslationServer.translate(str(it["name"])))
	return "" if names.is_empty() else TranslationServer.translate("New at the Locker for your rocket: %s.") % " · ".join(names)


## How to get to the looks `slot` still keeps back ("" when nothing is left to open in this release).
static func more_text(slot: String) -> String:
	var hidden: Array = items(slot).filter(func(it: Dictionary) -> bool: return not listed(slot, str(it["id"])))
	for it: Dictionary in hidden:
		if (it.get("unlock", {}) as Dictionary).has("tier"):
			return TranslationServer.translate("A better rocket brings more looks.")
	for it: Dictionary in hidden:
		var u: Dictionary = it.get("unlock", {})
		var k: int = Homeward.planet_index(str(u.get("planet", "")))
		if k < 0 or not Homeward.planet_open(k):
			continue
		if Homeward.world_of(k) < 0:  # not landed there yet: no names ahead of time
			return TranslationServer.translate("Every planet has a color of its own for your rocket.")
		return TranslationServer.translate("Clean {pct}% of {planet} for the next look.").format({"pct": roundi(float(u.get("clean", 1.0)) * 100.0), "planet": Homeward.planet_name(k)})
	return ""


## Shown in the Locker: unlocked, or buyable right now (parts). Tier and planet locks stay hidden.
static func listed(slot: String, id: String) -> bool:
	return unlocked(slot, id) or item(slot, id).get("unlock", {}).has("parts")


static func price(slot: String, id: String) -> Dictionary:
	var u: Dictionary = item(slot, id).get("unlock", {})
	return {"parts": float(u["parts"])} if u.has("parts") and not unlocked(slot, id) else {}


static func buy(slot: String, id: String) -> bool:
	if not LockerCabinet.owned():
		return false
	var p: Dictionary = price(slot, id)
	if p.is_empty() or not GameState.spend_all(p):
		return false
	_owned().append("%s:%s" % [slot, id])
	return true


static func wear(slot: String, id: String) -> bool:
	if not LockerCabinet.owned() or not unlocked(slot, id):
		return false
	st()[KEY[slot]] = id
	return true


## A look this version does not know (a save from a newer one) shows the ship's own colour. The save
## keeps the id, so the newer version finds it again.
static func color(slot: String) -> Color:
	var it: Dictionary = item(slot, worn(slot))
	return Color.html(str(it["color"])) if it.has("color") else DEFAULTS[slot]


static func paint_color() -> Color:
	return color("paints")


static func trim_color() -> Color:
	return color("trims")


static func glow_color() -> Color:
	return color("glows")
