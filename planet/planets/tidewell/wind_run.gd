extends Node3D
## The big wind: the harbour's old storm warning comes over the radio at the Pan Light, the light
## Ruth kept. Lumi makes five islands ready in the order the player picks on the storm chart, sits
## the night out at the light and looks next morning for what the sea has washed up.
## The storm is weather only: it never touches what has been cleaned or built.
##
## The card's steps are in route.json ("trail": "mail", "part": "wind"); mail_run.gd passes its
## questions on. The parts: wind_work.gd (the islands' work), wind_sky.gd (the weather),
## wind_watch.gd (the night), wind_shore.gd (the morning), wind_chart.gd (the storm chart),
## wind_board.gd (what stands at the light's foot). Numbers: wind_run.json.
## Saved: GameState.flags["tw_wind"] = {order: [site..] made ready, next: the site picked on the
## chart (-1: none), done: {site: [unit id..]}, places: {site: ..} (wind_work.gd), watch: flocks and
## boats brought in, finds: [k..] and beach: [..] (wind_shore.gd)}. The card counts GameState.stats
## tw_wind_warn, tw_wind_1 to 5 (units of the island in hand), tw_wind_watch, tw_wind_shore, tw_wind_lamp.

const MailRun := preload("res://planet/planets/tidewell/mail_run.gd")
const DIR: String = "res://planet/planets/tidewell/"
const STATE: String = "tw_wind"
const WARN: String = "tw_wind_warn"
const WATCH: String = "tw_wind_watch"
const SHORE: String = "tw_wind_shore"
const LAMP: String = "tw_wind_lamp"
const ANSWERED: String = "tw_harbour_answered"
const POLL_S: float = 0.3

signal unit_finished(site: int, id: String)
signal site_ready(site: int)

var cfg: Dictionary = {}
var mail: Node3D                 # mail_run.gd
var ready_: bool = false
var state: Dictionary = {}
var work: Node3D
var sky: Node
var watch: Node
var shore: Node3D
var chart: CanvasLayer
var board: Node3D
var _wait: float = 0.0


func _init() -> void:
	name = "WindRun"
	cfg = JSON.parse_string(FileAccess.get_file_as_string(DIR + "wind_run.json"))


func world() -> Node:
	return get_parent()


func lumi() -> Patch:
	return world().get("patch") as Patch


func purpose() -> HubPurpose:
	var sites: OrbitSites = OrbitSites.of(world())
	return sites.purpose if sites != null else null


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = POLL_S
	if GameState.flags.get(ANSWERED, false) and not GameState.flags.has(STATE):
		_skip()  # an older save whose story is over
		return
	if mail != null and mail.left_out:
		_skip()
		return
	if mail == null or not mail.ready_ or purpose() == null:
		return
	if not ready_:
		if GameState.flags.has(STATE) or mail.steps_to(WARN) <= 0:
			_begin()
		return
	_tend()


# --- The story ------------------------------------------------------------------------------------

static func stat(key: String) -> int:
	return int(GameState.stats.get(key, 0))


## "warn", "ready", "watch", "shore", "lamp" or "over".
func phase() -> String:
	if stat(WARN) < 1:
		return "warn"
	if order().size() < rows().size():
		return "ready"
	if stat(WATCH) < 1:
		return "watch"
	if stat(SHORE) < shore_count():
		return "shore"
	return "lamp" if stat(LAMP) < 1 else "over"


func rows() -> Array:
	return cfg["sites"]


func row(site: int) -> Dictionary:
	for r: Dictionary in rows():
		if int(r["site"]) == site:
			return r
	return {}


func units() -> int:
	return int(cfg["units"])


func shore_count() -> int:
	return int(shore.call("count")) if shore != null else 1


## The islands made ready, in the player's order.
func order() -> Array:
	return state.get("order", [])


func is_ready(site: int) -> bool:
	return order().any(func(v: Variant) -> bool: return int(v) == site)


func waiting() -> Array[int]:
	var out: Array[int] = []
	for r: Dictionary in rows():
		if not is_ready(int(r["site"])):
			out.append(int(r["site"]))
	return out


## The island in hand: the one Lumi stands on while it waits for him, else the one picked on the
## chart, else the first that waits. -1 when all are ready.
func site_now() -> int:
	var left: Array[int] = waiting()
	if left.is_empty():
		return -1
	var here: int = purpose().site
	if here in left:
		return here
	var picked: int = int(state.get("next", -1))
	return picked if picked in left else left[0]


func pick(site: int) -> void:
	state["next"] = site
	_keep()


func unit_done(site: int, id: String) -> bool:
	return ((state["done"] as Dictionary).get(str(site), []) as Array).has(id)


func units_done(site: int) -> int:
	return ((state["done"] as Dictionary).get(str(site), []) as Array).size()


## One thing tied down, latched or lit. The last one makes the island ready.
func finish_unit(site: int, id: String) -> void:
	if unit_done(site, id) or is_ready(site):
		return
	var done: Dictionary = state["done"]
	if not done.has(str(site)):
		done[str(site)] = []
	(done[str(site)] as Array).append(id)
	GameState.stats["tw_wind_%d" % (order().size() + 1)] = units_done(site)
	unit_finished.emit(site, id)
	if units_done(site) >= units():
		(state["order"] as Array).append(site)
		state["next"] = -1
		site_ready.emit(site)
		_after_island()
	_keep()


func _keep() -> void:
	GameState.flags[STATE] = state


func save() -> void:
	_keep()


func _skip() -> void:
	for key: String in [WARN, WATCH, LAMP]:
		GameState.stats[key] = 1
	for i: int in rows().size():
		GameState.stats["tw_wind_%d" % (i + 1)] = units()
	GameState.stats[SHORE] = 99
	MailRun.pass_by(get_parent())
	set_process(false)


func _begin() -> void:
	state = GameState.flags.get(STATE, {})
	for k: String in ["order", "finds", "beach"]:
		state[k] = state.get(k, [])
	for k: String in ["done", "places"]:
		state[k] = state.get(k, {})
	state["next"] = int(state.get("next", -1))
	state["watch"] = int(state.get("watch", 0))
	state["order"] = (state["order"] as Array).map(func(v: Variant) -> int: return int(v))
	sky = _part("wind_sky.gd")
	work = _part("wind_work.gd")
	watch = _part("wind_watch.gd")
	shore = _part("wind_shore.gd")
	chart = _part("wind_chart.gd")
	board = _part("wind_board.gd")
	_keep()
	ready_ = true


func _part(file: String) -> Node:
	var n: Node = (load(DIR + file) as GDScript).new()
	n.set("run", self)
	add_child(n)
	return n


## The next island is asked for as soon as one is ready, once the praise has been read.
func _after_island() -> void:
	Audio.play("tidewell_bell", 0.9, -5.0)
	await get_tree().create_timer(3.5).timeout
	if waiting().size() > 1:
		open_chart()
	elif waiting().size() == 1:
		pick(waiting()[0])


func open_chart() -> void:
	if phase() == "ready":
		chart.call("open")


# --- The weather ----------------------------------------------------------------------------------

func _tend() -> void:
	match phase():
		"warn": sky.set("level", 0.0)
		"ready": sky.set("level", float(cfg["level"]["warn"]) + float(cfg["level"]["each"]) * order().size())
		"watch": sky.set("level", 1.0 if bool(watch.get("running")) else 0.75)
		_: sky.set("level", 0.0)


# --- The light ------------------------------------------------------------------------------------

## The Pan Light at the home base {pos, top, up}, {} until the base stands.
func light() -> Dictionary:
	return purpose().landmark(0)


func at_home() -> bool:
	return (mail.hubs[0] * mail.lane.radius).distance_to(lumi().global_position) < float(cfg["home_m"])


## E at the board by the light's foot (wind_board.gd shows the words).
func use_board() -> void:
	match phase():
		"warn": _warn()
		"ready": open_chart()
		"watch": watch.call("play")
		"lamp": shore.call("hang_lantern")


func _warn() -> void:
	GameState.stats[WARN] = 1
	_keep()
	open_chart()


## The night is over (wind_watch.gd calls it).
func morning() -> void:
	GameState.stats[WATCH] = 1
	_keep()


## Ruth's lantern hangs on its hook (wind_shore.gd calls it).
func finish() -> void:
	GameState.stats[LAMP] = 1
	_keep()


## An E spot of the chapter's: before a bale lying there, never from the boat's wheel.
func use_spot(node: Node3D, reach: float, words: Variant, on_use: Callable, enabled: Callable = Callable()) -> void:
	var use: Interactables = world().get("interactables") as Interactables
	use.mark_build(use.register(node, reach, words, on_use,
		func() -> bool: return not mail.boat.aboard and (not enabled.is_valid() or bool(enabled.call()))), true)


func free_spot(node: Node3D) -> void:
	(world().get("interactables") as Interactables).unregister(node)


# --- For the card and the test player ---------------------------------------------------------------

func active() -> bool:
	return ready_ and phase() != "over"


## See mail_run.gd, parts: the boat waits at home.
func boat_stop() -> int:
	return (mail.cfg["stops"] as Array).size() - 1 if active() else -1


## The base to fly to first, -1 when Lumi is there.
func trail_site() -> int:
	var sites: OrbitSites = OrbitSites.of(world())
	if not ready_ or sites == null or not sites.rocket_unlocked():
		return -1
	if phase() == "ready":
		var site: int = site_now()
		return -1 if purpose().site == site else site
	return -1 if at_home() else 0


## {"pos": Vector3, "hex": int, "way": Vector3 (where to stand first)}; {} for nothing.
func focus() -> Dictionary:
	match phase():
		"ready": return work.call("focus")
		"shore": return shore.call("focus")
		"over": return {}
	return board.call("focus")


func trail_target() -> Variant:
	if not ready_:
		return null
	if trail_site() >= 0:
		var sites: OrbitSites = OrbitSites.of(world())
		return sites.rocket_spot.global_position if sites.rocket_spot.visible else null
	return focus().get("pos")


func trail_hex() -> int:
	return -1 if not ready_ or trail_site() >= 0 else int(focus().get("hex", -1))


func trail_way() -> Variant:
	var to: Variant = trail_target()
	return focus().get("way", to) if ready_ and trail_site() < 0 else to


## The night at the lamp: the test player turns the light with the walking keys, as a player does.
var _turning: bool = false

func trail_play() -> bool:
	var on: bool = ready_ and bool(watch.get("running"))
	if on or _turning:
		var w: float = float(watch.call("want")) if on else 0.0
		for pair: Array in [["move_right", w], ["move_left", -w]]:
			if float(pair[1]) > 0.05:
				Input.action_press(pair[0], minf(float(pair[1]), 1.0))
			else:
				Input.action_release(pair[0])
	_turning = on
	return on
