class_name Glim
extends RefCounted
## [buddy] Glim, the little lantern bot that follows Lumi: pure state and rules (data/glim.json).
## State lives in GameState.flags["glim"] (saved with the game):
##   {found: bool, tiers: {track_id: int}, shells, glows, tops, designs, hats, hat_initial: String, owned: [look keys]}
## The scene side is systems/glim/glim_director.gd (bot, scanner, magnet, panel).

const FLAG: String = "glim"
const SLOTS: Array[String] = ["shells", "glows", "tops"]
const DEFAULT_LOOK: Dictionary = {"shells": "pearl", "glows": "matched", "tops": "none", "designs": "lantern", "hats": ""}


class HatEvents extends RefCounted:
	signal changed
	signal found_nearby(id: String, center: Vector3)


static var hat_events := HatEvents.new()
static var _letter := RegEx.create_from_string(r"^\p{L}$")

## Player-facing reasons and hints returned in English below (translated where shown).
# l10n:begin
const STRINGS: Array[String] = ["Find Juno first", "Maxed", "Needs %s %d", "Buy for %s", "Buy %d Juno upgrades", "Clean %d hexes", "Scan %d times with Juno", "Juno", "Find the small lantern robot in the trash"]
# l10n:end

static var _data: Dictionary = {}
## Dev / tests: every look counts as unlocked.
static var dev_all: bool = false


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open("res://data/glim.json", FileAccess.READ)
		if f:
			var d: Variant = JSON.parse_string(f.get_as_text())
			if d is Dictionary:
				_data = d
	return _data


static func st() -> Dictionary:
	var s: Variant = GameState.flags.get(FLAG)
	if not (s is Dictionary):
		s = {}
		GameState.flags[FLAG] = s
	var d: Dictionary = s
	if not d.has("found"):
		# Older profiles may only have the completed repair flag. Do not
		# shortcut a purchased repair whose wake-up scene is still pending.
		d["found"] = bool(GameState.flags.get("glim_repaired", false)) and not bool(GameState.flags.get("glim_repair_pending", false))
	if not (d.get("tiers") is Dictionary):
		d["tiers"] = {}
	if not (d.get("owned") is Array):
		d["owned"] = []
	for slot: String in DEFAULT_LOOK:
		if not d.has(slot):
			d[slot] = DEFAULT_LOOK[slot]
	return d


static func is_found() -> bool:
	return bool(st()["found"])


static func set_found(v: bool = true) -> void:
	st()["found"] = v
	if v:
		remember_designs()


# --- Discovery ------------------------------------------------------------------------------

## Glim turns up in the junk once Lumi has played long enough AND scooped enough pieces.
static func ready_to_find(time_played_s: float, pieces: int) -> bool:
	var f: Dictionary = data().get("found", {})
	return time_played_s >= float(f.get("min_time_s", 300.0)) and pieces >= int(f.get("min_pieces", 25))


## Clock speed while Glim is still lost: longer days, quicker nights (planet/sky_director.gd).
static func clock_mult(time_of_day: float) -> float:
	if is_found():
		return 1.0
	var c: Dictionary = data().get("clock", {})
	return float(c.get("night_before", 1.5)) if is_night(time_of_day) else float(c.get("day_before", 0.6))


static func is_night(time_of_day: float) -> bool:
	return time_of_day < 0.24 or time_of_day > 0.76


# --- Upgrade tracks -------------------------------------------------------------------------

static func tracks() -> Array:
	return data().get("tracks", [])


static func track(id: String) -> Dictionary:
	for t: Variant in tracks():
		if str((t as Dictionary).get("id", "")) == id:
			return t
	return {}


static func tier(id: String) -> int:
	return int((st()["tiers"] as Dictionary).get(id, 0))


static func max_tier(id: String) -> int:
	return (track(id).get("tiers", []) as Array).size()


static func total_tiers() -> int:
	var n: int = 0
	for t: Variant in tracks():
		n += tier(str((t as Dictionary)["id"]))
	return n


## The track's value dict at its current tier (index 0 = not upgraded).
static func values(id: String) -> Dictionary:
	var v: Array = track(id).get("values", [])
	if v.is_empty():
		return {}
	return v[clampi(tier(id), 0, v.size() - 1)]


static func value(id: String, key: String, fallback: float = 0.0) -> float:
	return float(values(id).get(key, fallback))


## Cost of the next tier ({} when maxed).
static func next_cost(id: String) -> Dictionary:
	var tiers: Array = track(id).get("tiers", [])
	var t: int = tier(id)
	if t >= tiers.size():
		return {}
	return (tiers[t] as Dictionary).get("cost", {})


## "" when the track can be bought now (ignoring money), else why not (English, tr() at display).
static func block_reason(id: String) -> String:
	if not is_found():
		return "Find Juno first"
	if track(id).is_empty():
		return "Unknown"
	if tier(id) >= max_tier(id):
		return "Maxed"
	var req: Dictionary = track(id).get("requires", {})
	for k: String in req:
		if tier(k) < int(req[k]):
			return "Needs %s %d" % [str(track(k).get("name", k)), int(req[k])]
	return ""


static func can_buy(id: String) -> bool:
	return block_reason(id) == "" and GameState.can_afford_all(next_cost(id))


static func buy(id: String) -> bool:
	if block_reason(id) != "":
		return false
	if not GameState.spend_all(next_cost(id)):
		return false
	(st()["tiers"] as Dictionary)[id] = tier(id) + 1
	remember_designs()
	GameState.inc_stat("upgrades_bought")
	EventBus.upgrade_bought.emit("glim_" + id, tier(id))
	return true


## The Music upgrade: Glim carries the found CDs (the "tunes" helper's library gates its
## play-anywhere quick-select on this).
static func has_music() -> bool:
	return is_found() and tier("music") >= 1


## [tunes] What's playing from the found-CD library ("" = nothing), and its tempo. Looked up by
## class name (Tunes.now_playing() / Tunes.bpm()) so this works with or without that branch;
## falls back to the radio / music track override.
static func song_playing() -> String:
	var t: Script = _tunes()
	if t:
		return str(t.call("now_playing"))
	return Audio.get_music_track() if Audio.has_method("get_music_track") else ""


static func song_bpm() -> float:
	var t: Script = _tunes()
	if t and _has_static(t, "bpm"):
		return maxf(40.0, float(t.call("bpm")))
	return 100.0


static var _tunes_script: Variant = false


static func _tunes() -> Script:
	if _tunes_script is bool:
		_tunes_script = null
		for c: Dictionary in ProjectSettings.get_global_class_list():
			if str(c.get("class", "")) == "Tunes":
				_tunes_script = load(str(c["path"]))
				break
	var s: Script = _tunes_script as Script
	return s if s and _has_static(s, "now_playing") else null


static func _has_static(s: Script, fn: String) -> bool:
	for m: Dictionary in s.get_script_method_list():
		if str(m.get("name", "")) == fn:
			return true
	return false


# --- Looks ----------------------------------------------------------------------------------

static func looks(slot: String) -> Array:
	return data().get(slot, [])


static func look(slot: String, id: String) -> Dictionary:
	for l: Variant in looks(slot):
		if str((l as Dictionary).get("id", "")) == id:
			return l
	return {}


static func key_of(slot: String, id: String) -> String:
	return "%s:%s" % [slot, id]


static func can_style() -> bool:
	return is_found() and Later.of("res://systems/camp/locker_cabinet.gd").owned()


static func _target_met(u: Dictionary) -> bool:
	# A matching Lumi design earned on an earlier world also qualifies.
	if u.has("design") and Designs.is_unlocked(str(u["design"])):
		return true
	if u.has("scans"):
		return int(GameState.stats.get("glim_scans", 0)) >= int(u["scans"])
	if u.has("glim_tier"):
		return total_tiers() >= int(u["glim_tier"])
	if u.has("hexes"):
		return int(GameState.stats.get("hexes_cleaned", 0)) >= int(u["hexes"])
	return u.is_empty() or u.has("cost")


## Base equipment and previously owned items travel with Glim. New looks
## need a physical Locker, even when the milestone was reached earlier.
static func look_unlocked(slot: String, id: String) -> bool:
	if slot == "hats":
		return hat_owned(id)
	var l: Dictionary = look(slot, id)
	if l.is_empty() or not DEFAULT_LOOK.has(slot):
		return false
	if id == DEFAULT_LOOK[slot] or key_of(slot, id) in (st()["owned"] as Array):
		return true
	if not can_style():
		return false
	var u: Dictionary = l.get("unlock", {})
	return dev_all or (not u.has("cost") and _target_met(u))


## English hint for a locked look (tr() at display; may contain one %d).
static func unlock_hint(slot: String, id: String) -> Array:
	var u: Dictionary = look(slot, id).get("unlock", {})
	if u.has("cost") and _target_met(u):
		return ["Buy for %s", Currencies.cost_text(u["cost"])]
	if u.has("scans"):
		return ["Scan %d times with Juno", int(u["scans"])]
	if u.has("glim_tier"):
		return ["Buy %d Juno upgrades", int(u["glim_tier"])]
	if u.has("hexes"):
		return ["Clean %d hexes", int(u["hexes"])]
	return ["", null]


static func for_sale(slot: String, id: String) -> bool:
	var u: Dictionary = look(slot, id).get("unlock", {})
	return slot in SLOTS and can_style() and u.has("cost") and _target_met(u) and not look_unlocked(slot, id)


static func buy_look(slot: String, id: String) -> bool:
	if not for_sale(slot, id):
		return false
	var u: Dictionary = look(slot, id)["unlock"]
	if not GameState.spend_all(u["cost"]):
		return false
	(st()["owned"] as Array).append(key_of(slot, id))
	return true


static func wear(slot: String, id: String) -> bool:
	if not can_style() or not look_unlocked(slot, id):
		return false
	if st().get(slot) == id:
		return true
	st()[slot] = id
	if slot == "hats":
		hat_events.changed.emit()
	return true


static func worn(slot: String) -> String:
	var id: String = str(st()[slot])
	return id if not look(slot, id).is_empty() else str(DEFAULT_LOOK[slot])


## Factory tints belong to their shells. The other light colours remain
## separate Locker unlocks which can override a finish on any outfit.
static func light_for(shell: String, glow: String) -> Color:
	if glow == "matched":
		return Color.html(str(look("shells",shell).get("light","#00defd")))
	return Color.html(str(look("glows",glow).get("color","#4de0ff")))


## Resolve the pair by ID, independently of translated display names.
static func paired_shell(lumi: String) -> String:
	for item: Dictionary in looks("shells"):
		if item.has("pair") and item["pair"] == lumi:
			return item.id
	return ""


static func worn_color(slot: String) -> Color:
	if slot == "glows":
		return light_for(worn("shells"),worn("glows"))
	return Color.html(str(look(slot, worn(slot)).get("color", "#ffffff")))


## Flight designs never change a track, spend currency or overwrite a paint slot.
static func designs() -> Array:
	return looks("designs")


static func design_unlocked(id: String) -> bool:
	return look_unlocked("designs", id)


static func design_hint(id: String) -> String:
	if design_unlocked(id):
		return ""
	var hint := unlock_hint("designs", id)
	return TranslationServer.translate(str(hint[0])) % [hint[1]] if hint[0] != "" else ""


## Save earned looks on the same list as bought colours. Old saves qualify on
## load. Browsing locked designs and the developer preview never grant them.
static func remember_designs() -> void:
	if dev_all or not can_style():
		return
	var owned: Array = st()["owned"]
	for slot: String in DEFAULT_LOOK:
		if slot == "hats":
			continue  # Only debris finds grant hats.
		for d: Dictionary in looks(slot):
			var requirement: Dictionary = d.get("unlock", {})
			if requirement.is_empty() or requirement.has("cost"):
				continue
			var id := str(d["id"])
			var key := key_of(slot, id)
			var legacy_worn := slot in SLOTS and worn(slot) == id
			if key not in owned and (legacy_worn or _target_met(requirement)):
				owned.append(key)


static func equipped_design() -> String:
	var id := worn("designs")
	return id if design_unlocked(id) else str(DEFAULT_LOOK["designs"])


static func equip_design(id: String) -> bool:
	if not can_style() or not design_unlocked(id):
		return false
	remember_designs()
	return wear("designs", id)


## Hats sit over the fitted top. Taking one off restores the previous top.
static func hats() -> Array:
	return looks("hats")


## Single designs keep their old IDs. Color variants share a shape and use
## the same find, while the equipped slot always records the exact color.
static func hat_families() -> Dictionary:
	var groups := {}
	for hat: Dictionary in hats():
		var family := str(hat.get("shape", hat["id"]))
		if not groups.has(family):
			groups[family] = []
		groups[family].append(hat["id"])
	return groups


static func hat_owned(id: String) -> bool:
	if id == "":
		return true
	var item := look("hats", id)
	if item.is_empty():
		return false
	var owned: Array = st()["owned"]
	if key_of("hats", id) in owned:
		return true
	if item.has("shape"):
		for hat: Dictionary in hats():
			if hat.get("shape") == item["shape"] and key_of("hats", hat["id"]) in owned:
				return true
	return false


static func equipped_hat() -> String:
	var id := worn("hats")
	return id if hat_owned(id) else ""


static func equip_hat(id: String) -> bool:
	return wear("hats", id)


## A shared initial stays with Juno through color changes and removing the hat.
## Validate before rendering either a Locker preview or a value from an old save.
static func clean_initial(value: String) -> String:
	var letter := value.strip_edges()
	if letter.length() != 1 or _letter.search(letter) == null:
		return ""
	return letter.to_upper()


static func hat_initial() -> String:
	var saved: Variant = st().get("hat_initial")
	return clean_initial(saved) if saved is String else ""


static func set_hat_initial(value: String) -> bool:
	if not can_style():
		return false
	var initial := clean_initial(value)
	if initial.is_empty() and not value.strip_edges().is_empty():
		return false
	var saved: Variant = st().get("hat_initial", "")
	if not (saved is String) or saved != initial:
		st()["hat_initial"] = initial
		hat_events.changed.emit()
	return true
