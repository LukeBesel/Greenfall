class_name PlaceLines
extends Node
## [place] WREN's line about each base (data/place_lines.json: planet id -> hub id -> kind -> line),
## one detail a resident could point at. Each is said once per save, at the base Lumi is at:
## - first_clean: the first hex cleaned in the base's region after Lumi arrived, at least
##   FIRST_CLEAN_AFTER_TITLE_S after the last arrival title went up;
## - night: the first night Lumi spends at the base (Glim.is_night on the local time under him),
##   once he has been there STAY_S;
## - half: when the base's region is half clean (SiteManager.region_clean).
## Calm (owner: no message bursts): one place line per GAP_S game seconds at most; never while the
## arrival title is up or within TITLE_QUIET_S of it; never within WREN_QUIET_S of another WREN line;
## only while WREN is awake. A line whose moment comes while it is held waits and is said later
## (a night line waits for a night: "The lamp is still on" is a night thing). first_clean is dropped
## once the region is half clean: the half line covers it.
## Said lines live in GameState.flags["place_said"] ("verdance/garden_row/night"), so in the save.
## decide() is the whole rule on a plain observation: tests drive it without the globe.
## Use: PlaceLines.attach(hub_purpose) once HubPurpose exists (planet/sites/orbit_sites.gd).
## Dev: --place-log prints the base Lumi is at whenever it changes.

const DATA_PATH := "res://data/place_lines.json"
const FLAG := "place_said"
const KINDS: Array[String] = ["night", "first_clean", "half"]  # in this order when several are due: a night passes
const POLL_S: float = 1.0
const GAP_S: float = 180.0
const TITLE_QUIET_S: float = 20.0
const FIRST_CLEAN_AFTER_TITLE_S: float = 25.0
const WREN_QUIET_S: float = 15.0
const STAY_S: float = 30.0
const HALF: float = 0.5

var lines: Dictionary = {}
var planet: String = "verdance"
var hp: HubPurpose
var now: float = 0.0          # game seconds since this node started
var last_said: float = -INF   # when the last place line was said (game s)
var _t: float = 0.0
var _hub: int = -1            # the site Lumi is at (-1: none)
var _arrived_t: float = 0.0   # when Lumi came to _hub
var _cleaned: bool = false    # a hex of _hub's region came clean since he arrived
var _title_was_up: bool = false
var _title_shown_t: float = -INF  # when the last arrival title went up
var _title_last_t: float = -INF   # when it was last seen on screen
var _wren_t: float = -INF         # WREN's last line out
var _wren_hooked: bool = false


static func attach(p_hp: HubPurpose) -> PlaceLines:
	var p := PlaceLines.new()
	p.name = "PlaceLines"
	p.hp = p_hp
	p.planet = p_hp.planet
	p_hp.add_child(p)
	return p


func _ready() -> void:
	load_lines()
	if hp == null or hp.sm == null or for_planet(planet).is_empty():
		set_process(false)
		return
	EventBus.hex_cleaned.connect(_on_hex)


func load_lines(path: String = DATA_PATH) -> void:
	lines = Economy.read_json(path)


func for_planet(p: String) -> Dictionary:
	var d: Variant = lines.get(p, {})
	return d if d is Dictionary else {}


## The base's lines ({kind: English line}), {} when it has none.
func hub_lines(p: String, hub_id: String) -> Dictionary:
	var d: Variant = for_planet(p).get(hub_id, {})
	return d if d is Dictionary else {}


static func key(p: String, hub_id: String, kind: String) -> String:
	return "%s/%s/%s" % [p, hub_id, kind]


static func said(p: String, hub_id: String, kind: String) -> bool:
	var a: Variant = GameState.flags.get(FLAG, [])
	return a is Array and (a as Array).has(key(p, hub_id, kind))


static func _mark(k: String) -> void:
	var a: Variant = GameState.flags.get(FLAG, [])
	var arr: Array = (a as Array) if a is Array else []
	if not arr.has(k):
		arr.append(k)
	GameState.flags[FLAG] = arr


## The rule. o: {planet, hub (hub id, "" for none), now, awake, title_up, title_last_t,
## title_shown_t, wren_t, night, stay_s, cleaned, clean}. Returns the kind to say now ("" for none);
## a returned kind is marked said (flags) and starts the spacing.
func decide(o: Dictionary) -> String:
	var p: String = str(o.get("planet", planet))
	var hub: String = str(o.get("hub", ""))
	var mine: Dictionary = hub_lines(p, hub) if hub != "" else {}
	if mine.is_empty():
		return ""
	var t: float = float(o.get("now", now))
	if not bool(o.get("awake", false)) or bool(o.get("title_up", false)):
		return ""
	if t - float(o.get("title_last_t", -INF)) < TITLE_QUIET_S or t - last_said < GAP_S:
		return ""
	if t - float(o.get("wren_t", -INF)) < WREN_QUIET_S:
		return ""
	for kind: String in KINDS:
		if not mine.has(kind) or said(p, hub, kind) or not _due(kind, p, hub, o, t):
			continue
		_mark(key(p, hub, kind))
		last_said = t
		return kind
	return ""


func _due(kind: String, p: String, hub: String, o: Dictionary, t: float) -> bool:
	match kind:
		"night":
			return bool(o.get("night", false)) and float(o.get("stay_s", 0.0)) >= STAY_S
		"first_clean":
			return bool(o.get("cleaned", false)) and float(o.get("clean", 0.0)) < HALF and not said(p, hub, "half") \
				and t - float(o.get("title_shown_t", -INF)) >= FIRST_CLEAN_AFTER_TITLE_S
		"half":
			return float(o.get("clean", 0.0)) >= HALF
	return false


# --- On the globe -------------------------------------------------------------------------------

func _process(delta: float) -> void:
	now += delta
	_t += delta
	if _t < POLL_S:
		return
	_t = 0.0
	var wren: Variant = hp.so.w.get("wren")
	if wren is Wren and not _wren_hooked:  # WREN is made after the sites (scenes/slice_orbit.gd _build_story)
		_wren_hooked = true
		(wren as Wren).line_out.connect(func(_text: String, _st: int) -> void: _wren_t = now)
	var title_up: bool = hp.title_node() != null
	if title_up:
		if not _title_was_up:
			_title_shown_t = now
		_title_last_t = now
	_title_was_up = title_up
	var i: int = _hub_now()
	if i != _hub:
		_hub = i
		_arrived_t = now
		_cleaned = false
		if DevHooks.has("place-log"):
			print("[place] at %s (site %d)" % [_hub_id(i), i])
	if i < 0:
		return
	var hub: String = _hub_id(i)
	if hub == "":
		return
	var sky: Variant = hp.so.w.get("sky_director")
	var o: Dictionary = {
		"planet": planet, "hub": hub, "now": now,
		"awake": wren is Wren and (wren as Wren).awake(),
		"title_up": title_up, "title_last_t": _title_last_t, "title_shown_t": _title_shown_t,
		"wren_t": _wren_t,
		"night": sky is SkyDirector and Glim.is_night((sky as SkyDirector).time_of_day),
		"stay_s": now - _arrived_t,
		"cleaned": _cleaned,
		"clean": hp.sm.region_clean(i),
	}
	var kind: String = decide(o)
	if kind == "":
		return
	(wren as Wren).speak(tr(str(hub_lines(planet, hub)[kind])), (wren as Wren).stage())
	print("[place] said %s (game %.0f s, title %.0f s ago, %.0f s at the base)" % [key(planet, hub, kind), now, now - _title_shown_t, now - _arrived_t])


func _hub_id(i: int) -> String:
	return str(HubPlan.entry(planet, i).get("id", "")) if i >= 0 else ""


## The base Lumi is at: HubPurpose's (the hub frame's), else the nearest site when he stands in its
## region; -1 in flight or between bases.
func _hub_now() -> int:
	if hp.sites == null or hp.sites.hop.flying:
		return -1
	if hp.site >= 0:
		return hp.site
	var sm: SiteManager = hp.sm
	var n: int = sm.nearest
	var lumi: Variant = hp.so.w.get("patch")
	if n < 0 or n >= sm.regions.size() or sm.grid == null or not (lumi is Node3D):
		return -1
	return n if sm.regions[n].has(sm.grid.cell_at((lumi as Node3D).global_position)) else -1


func _on_hex(cell: int, _p: Vector3, _b: BigNum) -> void:
	if _hub >= 0 and not _cleaned and _hub < hp.sm.regions.size() and hp.sm.regions[_hub].has(cell):
		_cleaned = true
