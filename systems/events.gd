class_name WorldEvents
extends Node3D
## World events director (data/events.json). Every few minutes of play (only while playing: no
## menus, cinematics or rocket flights) one small event starts somewhere near Patch, announced by
## a toast, a WREN line, the EventHUD banner + marker and a pin in Command view:
##   supply_drop       a crate parachutes onto junk; clear the junk around it to open it
##   rain_shower       rain keeps every plant watered (2 min), puddles shimmer
##   robot_hiccup      a robot of the crew stops and hiccups; walk over and press E, it works on
##   wildlife_visit    a rare animal visits a Sustained/Thriving hex; press E for a photo
##   runaway_trolley, duck_parade, lost_balloon   small passers-by (systems/event_visitors.gd):
##                     only to look at or join in for a moment, no clock on screen ("calm" in the data)
## Nothing is ever lost: an event that times out just ends. Rewards scale with progress (see
## progress_cubes) so they stay a spike, never a flood. Also owns the cleaning streak (Streak)
## and the per-bale streak bonus, applied by Patch when a bale is pressed. The Salvage Surge (a
## glowing hex, 3x bales on a 2 min clock) was removed at the owner's word (8 Dec 2026).
## Persistent bits live in GameState.flags["events"]: {next_in, recent, done{id: n}, active}.
## [v15qa] `active` is the running event (id, time left, where): a save made during an event loads
## back into the same event with the time it had left. Before, the event was dropped and its
## countdown stayed at 0, so a new random event (toast, WREN line) started at every load.

signal event_started(id: String)
signal event_ended(id: String, handled: bool)
signal streak_tier_up(tier: int)

var _streak_heard: int = 0  # [sound] the highest step of the running streak that has chimed

const PATH: String = "res://data/events.json"

static var _cfg: Dictionary = {}

var world: Node
var rng := RandomNumberGenerator.new()
var streak: Streak
var hud: EventHUD
## The running event ({} when none): id, name, color, left, dur, hint, progress, pos, plus per-event data.
var active: Dictionary = {}
var _props: Array[Node] = []
var _anim_t: float = 0.0
var _sync_t: float = 0.0
var _tick_t: float = 0.0
var _bale_vol: float = 0.0
var _dev_event_t: float = -1.0
var _resume: Dictionary = {}  # [v15qa] the saved event being put back ({} outside resume_saved)
var _misses: int = 0  # tries in a row that found a place for nothing new
var _thought: String = ""  # Lumi's thought about the small event that just ended, until it is shown
var _thought_t: float = 0.0
var _loaded: bool = false  # [v15qa] the save's event was looked at (once, on the first tick of play)


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return _cfg


static func defs() -> Array:
	return cfg().get("events", [])


static func def(id: String) -> Dictionary:
	for e: Dictionary in defs():
		if str(e["id"]) == id:
			return e
	return {}


static func sched() -> Dictionary:
	return cfg().get("schedule", {})


## Gap before the next event (r in 0..1).
static func next_delay(r: float, s: Dictionary) -> float:
	var ev: Array = s.get("every_s", [240, 480])
	return lerpf(float(ev[0]), float(ev[1]), clampf(r, 0.0, 1.0))


## Weighted pick among eligible ids, skipping as many of the last `no_repeat` events as possible:
## with few kinds to choose from the newest ones stay out longest, so one never follows itself while
## another can come.
static func pick_event(event_defs: Array, eligible: Dictionary, recent: Array, r: float, no_repeat: int = 2) -> String:
	for skip: int in range(maxi(no_repeat, 0), -1, -1):
		var tail: Array = recent.slice(maxi(0, recent.size() - skip))
		var pool: Array = []
		var total: float = 0.0
		for e: Dictionary in event_defs:
			var id: String = str(e["id"])
			if not eligible.get(id, false) or id in tail:
				continue
			pool.append(e)
			total += float(e.get("weight", 1.0)) * CradleMode.event_weight(id)  # [late] world modifiers
		if pool.is_empty():
			continue
		var x: float = clampf(r, 0.0, 0.999999) * total
		for e: Dictionary in pool:
			x -= float(e.get("weight", 1.0)) * CradleMode.event_weight(str(e["id"]))  # [late]
			if x < 0.0:
				return str(e["id"])
		return str(pool[-1]["id"])
	return ""


## Which events can run given a snapshot of the game: {junk_hexes, planted, robots,
## max_hex_level}.
static func eligible_ids(ctx: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for e: Dictionary in defs():
		var id: String = str(e["id"])
		var req: Dictionary = e.get("requires", {})
		var ok: bool = true
		if int(req.get("planted", 0)) > int(ctx.get("planted", 0)):
			ok = false
		if int(req.get("robots", 0)) > int(ctx.get("robots", 0)):
			ok = false
		if int(req.get("hex_level", 0)) > int(ctx.get("max_hex_level", 0)):
			ok = false
		if str(req.get("flag", "")) != "" and not bool((ctx.get("flags", GameState.flags) as Dictionary).get(str(req["flag"]), false)):
			ok = false  # [pace] needs an unlock (has_baler, ...: Pace.sync_flags)
		if id == "supply_drop" and int(ctx.get("junk_hexes", 0)) <= 0:
			ok = false
		if not bool(e.get("enabled", true)):
			ok = false  # [pace] no spontaneous reward crates (owner playtest #2): supplies are found, never dropped
		if PlanetCfg.current_or() in (e.get("not_on", []) as Array):
			ok = false  # no rain on a frozen moon or in a foundry
		if e.has("only_on") and not PlanetCfg.current_or("verdance") in (e["only_on"] as Array):
			ok = false
		out[id] = ok
	return out


## Cube reward that tracks progress: about `secs` of current income, never below a floor that
## grows with lifetime earnings.
static func scaled_cubes(rate: float, earned: float, secs: float, frac: float, min_cubes: float) -> float:
	return maxf(min_cubes, maxf(rate * secs, earned * frac))


static func progress_cubes(secs: float) -> float:
	var rw: Dictionary = cfg().get("reward", {})
	var earned := GameState.production_earnings()
	var share := secs / 90.0
	# One big sale reads as a very high rate for a few seconds. Limit the payment to a share of
	# everything sold here so far, so a Request stays near 1 to 3 minutes of steady income.
	var cap := maxf(float(rw.get("cap_min_cubes", 1000)), earned * float(rw.get("cap_earned_frac", 0.05))) * share
	var pay := scaled_cubes(GameState.income_rate(), earned, secs, float(rw.get("earned_frac", 0.004)) * share, float(rw.get("min_cubes", 40)))
	return round(minf(pay, maxf(cap, float(rw.get("min_cubes", 40)))))


static func persist_state() -> Dictionary:
	var v: Variant = GameState.flags.get("events")
	if not (v is Dictionary):
		v = {"next_in": float(sched().get("first_after_s", 210)), "recent": [], "done": {}}
		GameState.flags["events"] = v
	return v


# --- Node ---------------------------------------------------------------------------------------

func _ready() -> void:
	DevHooks.seed_rng(rng, "events")
	streak = Streak.new(cfg().get("streak", {}))
	persist_state()
	hud = EventHUD.new()
	hud.events = self
	add_child(hud)
	if world and world.get("wren") != null:
		var wl: Dictionary = cfg().get("wren", {})
		for k: String in wl:
			world.wren.lines[k] = wl[k]
	EventBus.cube_made.connect(_on_cube_made)
	Settings.changed.connect(_refresh_hint)  # [O199] a rebind mid-event: the banner names the new key
	Settings.input_device_changed.connect(_refresh_hint)  # and the pad's button after a device switch
	_dev_hooks.call_deferred()


## [O199] The running event's hint names the key bound now ({interact} resolved again).
func _refresh_hint(_pad: bool = false) -> void:
	if active.is_empty() or not active.has("hint"):
		return
	active["hint"] = Tutorial.glyphs(tr(str(def(str(active["id"])).get("hud", ""))))


func _dev_hooks() -> void:
	if DevHooks.has("requests-done"):  # [money] (was --tokens): N finished requests on the reward track
		var c: Contracts = world.get("contracts") as Contracts if world else null
		if c:
			c.count_done(int(DevHooks.get_f("requests-done", 10.0)))
	if DevHooks.has("streak"):
		streak.add_scoop(DevHooks.get_f("streak", 90.0))
		streak.grace_s = 1.0e9  # held for screenshots
	if DevHooks.has("trinkets"):
		var n: int = int(DevHooks.get_f("trinkets", 8.0))
		var i: int = 0
		for t: Dictionary in Collection.defs():
			if i % 2 == 0 and Collection.count() < n:
				Collection.grant(str(t["id"]), true)
			i += 1
	if DevHooks.has("livery"):
		var lid: String = DevHooks.get_s("livery", "livery_neon")
		if not (lid in Contracts.owned()):
			Contracts.owned().append(lid)
		GameState.flags["livery"] = lid
	if DevHooks.has("event"):
		_dev_event_t = DevHooks.get_f("event-at", 3.0)
	if DevHooks.has("event-every"):
		persist_state()["next_in"] = DevHooks.get_f("event-every", 20.0)


## --event-look[=M]: screenshot helper, puts Patch M metres from the event, facing it.
func _dev_look(at: Vector3, dist: float) -> void:
	var p: Patch = world.patch
	if OrbitUp.on_globe():
		var u: Vector3 = at.normalized()
		var from_dir: Vector3 = SphereMath.tangent_dir(p.global_position - at, u)
		p.place_on_sphere(_gp(at + from_dir * dist), -from_dir)
		if world.get("orbit") != null and world.orbit.cam != null and world.orbit.cam.has_method("snap"):
			world.orbit.cam.snap()
		return
	# Stand between the base and the event, looking outward (the base's sheds stay behind the camera).
	var d: Vector3 = at
	d.y = 0.0
	d = d.normalized() if d.length() > 0.1 else Vector3.FORWARD
	var spot: Vector3 = at - d * dist
	p.global_position = Vector3(spot.x, _ground(spot.x, spot.z) + 0.2, spot.z)
	p.rotation.y = atan2(-d.x, -d.z)
	if world.get("cam") != null:
		world.cam.yaw = p.rotation.y
		world.cam.snap()


func _paused() -> bool:
	if world == null:
		return true
	# Behind the loading screen (warm-up and fade: the new scene already runs) the play clock,
	# the crew and the Bay stand still; a saved event keeps its time left and none starts.
	if Loader.active:
		return true
	if bool(world.get("launching")):
		return true
	if StoryScene.busy(world):  # a story film: an event ran out unseen behind the ending
		return true
	# [O223] A rocket hop between bases is a rocket flight too: the clock waits, as it does for a
	# launch to another planet (that world's save keeps the event as it was).
	var sites := OrbitSites.of(world)
	if sites and sites.hop and sites.hop.flying:
		return true
	if world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
		return true
	var intro: Variant = world.get("intro")
	return intro != null and (intro as Node).has_method("busy") and bool(intro.call("busy"))


func _process(delta: float) -> void:
	_anim_t += delta
	var fleet: Fleet = world.get("fleet") as Fleet if world else null
	Liveries.animate(fleet, _anim_t)
	_sync_t += delta
	if _sync_t > 1.0:
		_sync_t = 0.0
		Liveries.sync(fleet)
	# Wall clock (DevHooks._elapsed): on software rendering game time crawls.
	if _dev_event_t >= 0.0 and DevHooks._elapsed >= _dev_event_t:
		_dev_event_t = -1.0
		var id: String = DevHooks.get_s("event", "supply_drop")
		print("[events] dev start %s -> %s" % [id, str(start(id, true))])
		if DevHooks.has("event-look") and active.get("pos") is Vector3:
			_dev_look(active["pos"], DevHooks.get_f("event-look", 9.0))
	if _paused():
		_keep_hold(delta)
		return
	streak.tick(delta)
	_think_aloud(delta)
	if not _loaded:
		_loaded = true
		resume_saved()
	if streak.points <= 0.0:
		_streak_heard = 0  # [sound] the streak is over: the next one chimes from its first step again
	if not active.is_empty():
		active["left"] = float(active["left"]) - delta
		_update_active(delta)
		_keep_saved()
		return
	if float(GameState.stats.get("hexes_cleaned", 0)) < float(sched().get("min_hexes", 2)) and not DevHooks.has("event-every"):
		return
	if _quiet_step() and not DevHooks.has("event-every"):  # [v8seed] no event over a teaching step (the first seed)
		return
	var st: Dictionary = persist_state()
	st["next_in"] = float(st.get("next_in", 0.0)) - delta
	if float(st["next_in"]) <= 0.0:
		if not start_random():
			st["next_in"] = float(sched().get("retry_s", 40))


## [v8seed] True on a story step listed in schedule.quiet_steps (data/events.json): an event
## banner over "plant the first seed" is noise while the player learns a new tool.
func _quiet_step() -> bool:
	var ob: Objectives = world.get("objectives") as Objectives if world else null
	return ob != null and str(ob.current().get("id", "")) in (sched().get("quiet_steps", ["seed"]) as Array)


func context() -> Dictionary:
	var f: HexField = world.field
	var junk: int = 0
	for h: int in OrbitUp.hexes(f, world.patch.global_position):  # [orbB]
		if f.hex_hub[h] == 0 and not f.is_water(h) and not f.is_clean(h):
			junk += 1
	var planted: int = 0
	var g: Garden = world.get("garden") as Garden
	if g:
		for sp: int in g.slot_species:
			if sp >= 0:
				planted += 1
	var lvl: int = 0
	var hl: HexLevels = world.get("hex_levels") as HexLevels
	if hl:
		for h: Variant in hl.levels:
			lvl = maxi(lvl, int(hl.levels[h]))
	return {"junk_hexes": junk, "planted": planted, "robots": _hiccup_robots().size(), "max_hex_level": lvl}


func start_random() -> bool:
	var st: Dictionary = persist_state()
	var elig: Dictionary = eligible_ids(context())
	var recent: Array = st.get("recent", [])
	var newest: String = str(recent[-1]) if not recent.is_empty() else ""
	var tried: bool = false
	while true:
		var id: String = pick_event(defs(), elig, recent, rng.randf(), int(sched().get("no_repeat", 2)))
		if id == "":
			break
		# Every other kind found no place just now: look again in a moment rather than play the same
		# one twice in a row (but not for ever).
		if id == newest and tried and _misses < int(sched().get("repeat_after", 3)):
			break
		if start(id):
			_misses = 0
			return true
		elig[id] = false  # no spot fits it here
		tried = true
	_misses += 1
	return false


const COMPASS: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]


## English compass name (stable for logic and tests); compass_label() is the display copy.
static func compass(p: Vector3) -> String:
	# +X east, -Z north (CityLayout: x east, z south).
	var a: float = rad_to_deg(atan2(p.x, -p.z))
	return COMPASS[int(round(fposmod(a, 360.0) / 45.0)) % 8]


## [i18n] Translated compass direction for messages ("%s of you").
static func compass_label(p: Vector3) -> String:
	# TRANSLATORS: compass directions fill "%s of you" ("north of you").
	var labels: Array[String] = [TranslationServer.translate("north"), TranslationServer.translate("north-east"),
		TranslationServer.translate("east"), TranslationServer.translate("south-east"),
		TranslationServer.translate("south"), TranslationServer.translate("south-west"),
		TranslationServer.translate("west"), TranslationServer.translate("north-west")]
	return labels[COMPASS.find(compass(p))]


## Starts an event now. force skips the requirements (dev hooks, tests).
func start(id: String, force: bool = false) -> bool:
	if not active.is_empty() or world == null:
		return false
	var d: Dictionary = def(id)
	if d.is_empty():
		return false
	active = {"id": id, "name": tr(str(d.get("name", id))), "color": Color.html(str(d.get("color", "#ffffff"))),
		"left": float(d.get("duration_s", 120)), "dur": float(d.get("duration_s", 120)), "hint": Tutorial.glyphs(tr(str(d.get("hud", "")))),  # [v9d] the player's interact key, not a fixed E
		"progress": "", "pos": null, "calm": bool(d.get("calm", false)), "clock": bool(d.get("clock", true))}
	var ok: bool = false
	var arg: String = ""
	match id:
		"supply_drop": ok = _start_supply(d, force)
		"rain_shower": ok = _start_rain(d, force)
		"robot_hiccup": ok = _start_hiccup(d, force)
		"wildlife_visit": ok = _start_wildlife(d, force)
		_: ok = _start_visitor(d)
	if not ok:
		_clear_props()
		active = {}
		return false
	# The running event itself is not saved (its props and timers live in the scene). Its start
	# sets the wait for the next one, or a save made now would load with the countdown still at
	# zero and start a new event the moment the game opens. _finish sets it again from the end.
	persist_state()["next_in"] = next_delay(rng.randf(), sched())
	if active.get("pos") is Vector3:
		arg = compass_label((active["pos"] as Vector3) - world.patch.global_position)
	if id == "robot_hiccup":
		arg = str(active.get("robot_name", "A robot"))
	# A passing shower has no action to take. Its timed growth bonus
	# already appears on the HUD, leaving the radio free for WREN.
	if id != "rain_shower":
		var toast: String = Tutorial.glyphs(tr(str(d.get("toast", d.get("name", id)))))
		EventBus.toast.emit(toast % arg if "%s" in toast else toast, "story")
		Audio.play("blip", 1.25, -4.0)
		Audio.play("chime", 1.5, -8.0)
	if world.get("wren") != null:
		world.wren.say("event_" + id, 1.0, true, {"robot": str(active.get("robot_name", "")), "animal": str(active.get("animal_name", ""))})
	GameState.inc_stat("ev_events_started")
	persist_state()["active"] = _saved_event()
	print("[events] started %s" % id)
	event_started.emit(id)
	return true


func _finish(handled: bool, text: String = "") -> void:
	if active.is_empty():
		return
	var id: String = str(active["id"])
	var calm: bool = bool(active.get("calm", false))
	_clear_props()
	active = {}
	var st: Dictionary = persist_state()
	st.erase("active")
	st["next_in"] = next_delay(rng.randf(), sched())
	var recent: Array = st.get("recent", [])
	recent.append(id)
	st["recent"] = recent.slice(maxi(0, recent.size() - 4))
	if handled:
		var done: Dictionary = st.get("done", {})
		done[id] = int(done.get(id, 0)) + 1
		st["done"] = done
		GameState.inc_stat("ev_events_done")
		if world.get("wren") != null and not calm:
			world.wren.say("event_won", 0.4)
	if text != "":
		EventBus.toast.emit(text, "reward")  # [v4calm] item 49: no payout summaries
	print("[events] ended %s handled=%s  %s" % [id, str(handled), text])
	event_ended.emit(id, handled)


# --- The running event in the save [v15qa] ------------------------------------------------------

const SAVED_KEYS: Array[String] = ["hex", "took", "n0", "landed", "robot_name", "slot", "animal_id", "along", "phase"]


## What a save keeps of the running event: plain numbers and strings (the save is JSON).
func _saved_event() -> Dictionary:
	var out: Dictionary = {"id": str(active["id"]), "left": float(active["left"])}
	for k: String in SAVED_KEYS:
		if active.has(k):
			out[k] = active[k]
	for k: String in ["pos", "goal", "from", "to"]:
		if active.get(k) is Vector3:
			var p: Vector3 = active[k]
			out[k] = [p.x, p.y, p.z]
	return out


## Every frame of a running event: the time left and the counts in the save follow the event.
func _keep_saved() -> void:
	if active.is_empty():
		return
	var st: Dictionary = persist_state()
	var rec: Variant = st.get("active")
	if not (rec is Dictionary) or str((rec as Dictionary).get("id", "")) != str(active["id"]):
		st["active"] = _saved_event()
		return
	rec["left"] = float(active["left"])
	for k: String in ["took", "landed", "along", "phase"]:
		if active.has(k):
			rec[k] = active[k]


static func _saved_v3(rec: Dictionary, key: String, fallback: Vector3) -> Vector3:
	var a: Variant = rec.get(key)
	if a is Array and (a as Array).size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback


## Called once when play starts after a load. Puts the save's running event back (same event, same
## place, the time it had left; no toast, no WREN line, not counted as a new event). An event that
## cannot be put back (its robot is gone, its hex is clean, under 2 s left) is dropped quietly and
## the next one comes after the usual gap. A save from before [v15qa] made during an event has a
## countdown at 0 and no event: it waits the usual gap too. Returns true if an event runs again.
func resume_saved() -> bool:
	var st: Dictionary = persist_state()
	var rec: Variant = st.get("active")
	st.erase("active")
	if not active.is_empty() or world == null:
		return false
	if not (rec is Dictionary):
		if float(st.get("next_in", 0.0)) <= 0.0 and not DevHooks.has("event-every"):
			st["next_in"] = next_delay(rng.randf(), sched())
			print("[events] old save: an event was running; the next one comes in %d s" % int(st["next_in"]))
		return false
	var saved: Dictionary = rec
	var id: String = str(saved.get("id", ""))
	var d: Dictionary = def(id)
	var left: float = float(saved.get("left", 0.0))
	var ok: bool = false
	# A legacy save can hold an event that has since been switched off (data/events.json
	# enabled:false: supply_drop) or removed (rare_part_signal). It is dropped like one that cannot come back.
	if not d.is_empty() and bool(d.get("enabled", true)) and left >= 2.0:
		active = {"id": id, "name": tr(str(d.get("name", id))), "color": Color.html(str(d.get("color", "#ffffff"))),
			"left": left, "dur": float(d.get("duration_s", 120)), "hint": Tutorial.glyphs(tr(str(d.get("hud", "")))),
			"progress": "", "pos": null, "calm": bool(d.get("calm", false)), "clock": bool(d.get("clock", true))}
		_resume = saved
		match id:
			"supply_drop": ok = _start_supply(d, false)
			"rain_shower": ok = _start_rain(d, false)
			"robot_hiccup": ok = _start_hiccup(d, false)
			"wildlife_visit": ok = _start_wildlife(d, false)
			_: ok = _start_visitor(d)
		_resume = {}
	if not ok:
		_clear_props()
		active = {}
		st["next_in"] = next_delay(rng.randf(), sched())
		print("[events] saved %s not resumed (left %.0f s); the next one comes in %d s" % [id, left, int(st["next_in"])])
		return false
	st["active"] = _saved_event()
	print("[events] resumed %s with %.0f s left" % [id, left])
	event_started.emit(id)
	return true


## Ends the running event without a reward (dev / tests / district change).
func cancel() -> void:
	_finish(false, "")


func _clear_props() -> void:
	for n: Node in _props:
		if is_instance_valid(n):
			n.queue_free()
	_props.clear()
	if world and world.get("interactables") != null:
		for k: String in ["animal", "anchor", "visitor"]:
			var v: Variant = active.get(k)
			if is_instance_valid(v) and v is Node3D:
				world.interactables.unregister(v)
	var c: SphereCrew = crew()
	if c != null and active.get("unit") is Dictionary:
		c.hold(active["unit"], 0.0)  # it works on from the next tick
	if hud:
		hud.set_rain(false)
	var gd: Variant = world.get("garden") if world else null
	if gd is Garden:
		(gd as Garden).rain_mult = 1.0  # [v13goals]


func _keep(n: Node) -> Node:
	_props.append(n)
	return n


func _ground(x: float, z: float) -> float:
	var layout: CityLayout = world.field.layout
	return clampf(layout.height_at(x, z), 0.0, 0.3) if layout else 0.0


func _gp(p: Vector3) -> Vector3:
	if world.field is SphereField:  # [orbB] the globe's ground under p
		return (world.field as SphereField).terrain.ground(p.normalized())
	return Vector3(p.x, _ground(p.x, p.z), p.z)


## [orbB] Stand a placed prop upright on the local ground (keeps its yaw); no-op on the flat game.
func _upright(n: Node3D) -> void:
	if OrbitUp.on_globe():
		var sc: Vector3 = n.scale
		n.global_basis = SphereGrid.frame(n.global_position.normalized()) * Basis(Vector3.UP, n.rotation.y)
		n.scale = sc


func _update_active(delta: float) -> void:
	_tick_t += delta
	match str(active["id"]):
		"supply_drop": _update_supply()
		"rain_shower": _update_rain(delta)
		"robot_hiccup": _update_hiccup(delta)
		"wildlife_visit": _update_wildlife(delta)
		_: _update_visitor(delta)


# --- Patch hooks -------------------------------------------------------------------------------

## Patch is pulling in a piece (called before the field forgets it).
func on_patch_take(_pid: int, vol: float) -> void:
	_bale_vol += vol
	var up: int = streak.add_scoop()
	# A request can open mid-sweep. Credit a held tier on the first
	# pickup after posting, even when a full streak cannot climb higher.
	var tier := streak.tier()
	if tier > 0:
		Contracts.note_peak("streak", tier)
	if up > 0:
		_on_streak_up(up)


## Close one load without breaking a live streak. Loose scrap goes to
## the bin at its posted rate and cannot lend its peak to a future bale.
func finish_load() -> float:
	_bale_vol = 0.0
	return streak.take_bale_peak()


## Bale bonus: best streak tier while filling. Returns the new info.
func apply_bale_bonus(info: Dictionary) -> Dictionary:
	var sb := finish_load()
	var mult: float = 1.0 + sb
	if mult <= 1.0001:
		return info
	var out: Dictionary = info.duplicate()
	out["value"] = (info["value"] as BigNum).mul_f(mult)
	out["streak_bonus"] = sb
	return out


func _on_cube_made(info: Dictionary) -> void:
	if str(info.get("dominant", "")) == "metal":
		GameState.inc_stat("ev_metal_bales")


func _on_streak_up(tier: int) -> void:
	streak_tier_up.emit(tier)
	# [sound] Heard only when this streak reaches a step it has not reached yet, a step higher in
	# pitch each time. A streak that sags a tier and is scooped back up (every few seconds in a
	# long scoop) chimed each time: 58 chimes in a 15-minute scoop walk, one every 6 s on average.
	if tier > _streak_heard:
		_streak_heard = tier
		Audio.play_scale("chime", tier + 2, -8.0)
	# [fx] Art director's review 2: "STREAK x1 +3%" over Lumi with a ring read as an arcade. The HUD's
	# streak readout (ui/event_hud.gd) already shows the tier and the bonus; the chime says it went up.
	var best: float = float(GameState.stats.get("best_streak_tier", 0))
	if tier > best:
		GameState.stats["best_streak_tier"] = tier
	if tier >= streak.max_tier:
		GameState.inc_stat("max_streaks")
		if Collection.grant("streak_medal") or rng.randf() < 0.3:
			if world.get("wren") != null:
				world.wren.say("streak_max", 1.0)


# --- Rewards -----------------------------------------------------------------------------------

func _range_i(v: Variant) -> int:
	if v is Array:
		return rng.randi_range(int(v[0]), int(v[1]))
	return int(v)


func _roll_rarity(lo: int, hi: int) -> int:
	var rar: Array = Economy.parts.get("rarities", [])
	hi = mini(hi, rar.size() - 1)
	var total: float = 0.0
	for i: int in range(lo, hi + 1):
		total += float(rar[i].get("weight", 1.0))
	var x: float = rng.randf() * total
	for i: int in range(lo, hi + 1):
		x -= float(rar[i].get("weight", 1.0))
		if x <= 0.0:
			return i
	return hi


## Grants an event reward and shows it at `at`. Returns a summary ("+120 cubes  +8 bolts ...").
func _pay(rw: Dictionary, at: Vector3, source: String) -> String:
	var bits: Array[String] = []
	if rw.has("income_s"):
		var c: float = progress_cubes(float(rw["income_s"]))
		GameState.award_scaled_cubes(c)
		bits.append(Currencies.local_amount(c, "", true))  # [planets-money] "+120 glass"
	if rw.has("parts"):  # [money] bolts/materials are Parts now
		var b: int = _range_i(rw["parts"])
		GameState.add_currency("parts", BigNum.from_float(b))
		bits.append(L10nFmt.reward("parts", b))
	if rw.has("seeds") and GameState.flags.get("seeds_unlocked", false):
		var s: int = _range_i(rw["seeds"])
		GameState.add_currency("seeds", BigNum.from_float(s))
		bits.append(tr("+%d seeds") % s)
	var n_parts: int = int(rw.get("part_items", 0))  # robot part items (the Builder / recipes)
	if rw.has("part_rarity"):
		n_parts = maxi(n_parts, 1)
	for k: int in n_parts:
		var r: int = _roll_rarity(int(rw.get("part_min_rarity", 0)), 4)
		if rw.has("part_rarity"):
			var pr: Array = rw["part_rarity"]
			r = int(pr[0]) if rng.randf() < 0.75 else int(pr[1])
		var t: int = rng.randi() % maxi(Economy.parts.get("types", [1]).size(), 1)
		RobotParts.salvage(t, r)  # [ui2] a found robot part pays Parts
		bits.append(RobotParts.gain_text(r))
	if rng.randf() < float(rw.get("trinket_chance", 0.0)):
		var tid: String = Collection.roll(source, rng.randf())
		if tid != "" and Collection.grant(tid):
			bits.append(tr(str(Collection.def(tid).get("name", tid))))
	var text: String = "  ".join(bits)
	if text != "":
		Vfx.float_text(at + OrbitUp.up(at) * 1.6, text, Color(0.75, 1.0, 0.85), 0.55, 1.6)
	Audio.play("coin", 1.1, -4.0)
	return text


# --- Spot pickers ------------------------------------------------------------------------------

## Junk hexes with at least `min_alive` pieces, sorted by distance to Patch (within max_d if possible).
func _junk_hexes(min_alive: int, min_d: float, max_d: float) -> Array[int]:
	var f: HexField = world.field
	var pp: Vector3 = world.patch.global_position
	var out: Array[int] = []
	for h: int in OrbitUp.hexes(f, world.patch.global_position):  # [orbB]
		if f.hex_hub[h] != 0 or f.is_water(h) or f.is_clean(h):
			continue
		var alive: int = 0
		for pid: int in f.hex_pieces[h]:
			alive += f.piece_alive[pid]
		if alive < min_alive:
			continue
		var d: float = OrbitUp.ground_dist(pp, f.hex_center(h))  # [orbB]
		if d >= min_d and d <= max_d:
			out.append(h)
	out.sort_custom(func(a: int, b: int) -> bool: return f.hex_center(a).distance_to(pp) < f.hex_center(b).distance_to(pp))
	return out


## A spot on junk (a live piece) with at least min_n pieces within radius, not too close to Patch.
func _junk_spot(radius: float, min_n: int, min_d: float, max_d: float, force: bool) -> Dictionary:
	var f: HexField = world.field
	var pp: Vector3 = world.patch.global_position
	var hexes: Array[int] = _junk_hexes(min_n, 0.0, max_d + f.hex_size)
	if hexes.is_empty() and force:
		hexes = _junk_hexes(1, 0.0, 9999.0)
	for h: int in hexes.slice(0, 6):
		var pids: PackedInt32Array = f.hex_pieces[h]
		for k: int in 10:
			var pid: int = pids[rng.randi() % pids.size()]
			if f.piece_alive[pid] == 0:
				continue
			var p: Vector3 = f.piece_pos[pid]
			var d: float = OrbitUp.ground_dist(pp, p)  # [orbB]
			if (d < min_d or d > max_d) and not force:
				continue
			var zone: PackedInt32Array = f.pieces_within(p, radius)
			if zone.size() >= min_n or (force and zone.size() > 0):
				return {"pos": _gp(p), "zone": zone, "hex": h}
	return {}


# --- Supply drop -------------------------------------------------------------------------------

func _start_supply(d: Dictionary, force: bool) -> bool:
	var r: float = float(d.get("zone_radius", 4.0))
	var spot: Dictionary = {}
	if _resume.is_empty():
		spot = _junk_spot(r, 10, 10.0, 45.0, force)
	elif _resume.get("pos") is Array:  # [v15qa] the saved crate: the junk round the same spot
		var at: Vector3 = _saved_v3(_resume, "pos", Vector3.ZERO)
		spot = {"pos": at, "zone": world.field.pieces_within(at, r)}
	if spot.is_empty():
		return false
	var pos: Vector3 = spot["pos"]
	active["pos"] = pos
	active["zone"] = spot["zone"]
	active["n0"] = int(_resume.get("n0", (spot["zone"] as PackedInt32Array).size()))
	active["landed"] = false
	var col: Color = active["color"]
	var root := Node3D.new()
	root.name = "SupplyDrop"
	add_child(root)
	_keep(root)
	root.global_position = pos
	_upright(root)  # [orbB]
	var ring: MeshInstance3D = EventProps.zone_ring(r, col)
	root.add_child(ring)
	var beacon: Node3D = EventProps.beacon(col, 30.0, 0.3)
	root.add_child(beacon)
	var crate: Node3D = EventProps.crate()
	crate.scale = Vector3.ONE * 1.4
	root.add_child(crate)
	var chute: Node3D = EventProps.parachute()
	chute.position = Vector3(0, 0.62, 0)
	crate.add_child(chute)
	# --event-land (screenshots): start just above the junk and drift down slowly.
	var low: bool = DevHooks.has("event-land")
	if bool(_resume.get("landed", false)):  # [v15qa] it had landed: it stands on the junk, the chute is gone
		crate.position = Vector3(0, 0.12, 0)
		chute.visible = false
		active["crate"] = crate
		active["chute"] = chute
		active["landed"] = true
		return true
	crate.position = Vector3(0, 1.3 if low else 30.0, 0)
	crate.rotation.y = rng.randf() * TAU
	active["crate"] = crate
	active["chute"] = chute
	var tw := crate.create_tween()
	tw.tween_property(crate, "position:y", 0.12, 90.0 if low else 8.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(_supply_landed)
	return true


func _supply_landed() -> void:
	if active.get("id", "") != "supply_drop":
		return
	active["landed"] = true
	var pos: Vector3 = active["pos"]
	Vfx.burst("dust", pos + OrbitUp.up(pos) * 0.2, Color(0.7, 0.66, 0.6, 0.7), 1.6)
	Audio.play("thud", 0.8, -2.0)
	Calm.shake_at(self, 0.08, pos)
	var chute: Node3D = active.get("chute")
	if is_instance_valid(chute):
		var tw := chute.create_tween()
		tw.set_parallel(true)
		tw.tween_property(chute, "scale", Vector3(1.3, 0.05, 1.3), 1.2).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(chute, "position", Vector3(1.4, 0.1, 0.4), 1.2)
		tw.chain().tween_interval(3.0)
		tw.chain().tween_property(chute, "scale", Vector3(0.01, 0.01, 0.01), 0.8)


func _update_supply() -> void:
	var crate: Node3D = active.get("crate")
	var chute: Node3D = active.get("chute")
	if is_instance_valid(chute) and not bool(active["landed"]):
		chute.rotation.z = sin(_anim_t * 1.3) * 0.12
		chute.rotation.x = cos(_anim_t * 1.1) * 0.08
	var zone: PackedInt32Array = active["zone"]
	var alive: int = 0
	for pid: int in zone:
		alive += world.field.piece_alive[pid]
	var need: int = maxi(1, int(ceil(int(active["n0"]) * 0.08)))
	active["progress"] = tr("%d pieces of trash left around the crate") % maxi(alive - need, 0)
	if bool(active["landed"]) and alive <= need:
		var pos: Vector3 = active["pos"]
		if is_instance_valid(crate):
			var lid: Node3D = crate.get_node_or_null("Lid")
			if lid:
				var tw := lid.create_tween()
				tw.tween_property(lid, "rotation_degrees:x", -115.0, 0.35).set_trans(Tween.TRANS_BACK)
			# The crate stays a moment after the event ends, then sinks away.
			_props.erase(crate.get_parent())
			var root: Node3D = crate.get_parent()
			var tw2 := root.create_tween()
			tw2.tween_interval(6.0)
			tw2.tween_property(root, "scale", Vector3(0.01, 0.01, 0.01), 0.6)
			tw2.tween_callback(root.queue_free)
			var beacon: Node = root.get_node_or_null("Beacon")
			if beacon:
				beacon.queue_free()
			var ring: Node = root.get_node_or_null("ZoneRing")
			if ring:
				ring.queue_free()
		Vfx.burst("big_sparkle", pos + OrbitUp.up(pos) * 0.8, Color(0.5, 0.95, 1.0))
		Vfx.burst("confetti", pos + OrbitUp.up(pos) * 1.0, Color.WHITE, 0.6)
		Audio.play("fanfare", 1.15, -6.0)
		var got: String = _pay(def("supply_drop").get("reward", {}), pos, "supply_drop")
		_finish(true, tr("Supply crate opened: %s") % got)
	elif float(active["left"]) <= 0.0:
		_finish(false, tr("The supply crate's beacon timed out and a drone hauled it back up. Another will come."))


# --- Rain shower -------------------------------------------------------------------------------

func _start_rain(_d: Dictionary, _force: bool) -> bool:
	var rain: Node3D = EventProps.rain()
	add_child(rain)
	_keep(rain)
	EventProps.place_rain(rain, world.patch.global_position)
	active["rain"] = rain
	active["pos"] = null
	active["watered"] = 0
	# Puddles on open ground around Patch.
	var pp: Vector3 = world.patch.global_position
	var puddles: Array = []
	var frame := rain.global_basis
	for k: int in 9:
		var p: Vector3 = pp + frame * Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * rng.randf_range(2.5, 14.0)
		if world.field.layout and world.field.layout.surface_at(p.x, p.z) == CityLayout.Surface.BUILDING:
			continue
		if puddles.any(func(o: MeshInstance3D) -> bool: return o.global_position.distance_to(_gp(p)) < 2.6):
			continue  # two that overlap would show their outlines
		var radius: float = rng.randf_range(0.5, 1.3)
		var pd: MeshInstance3D = EventProps.puddle(radius)
		add_child(pd)
		pd.global_position = _gp(p) + OrbitUp.up(p) * 0.03
		pd.rotation.y = rng.randf() * TAU
		_upright(pd)  # [orbB]
		pd.scale = Vector3(0.01, 1, 0.01)
		pd.create_tween().tween_property(pd, "scale", Vector3(radius, 1, radius * randf_range(0.55, 0.9)), 6.0)
		puddles.append(pd)
	active["puddles"] = puddles
	active["rain_at"] = world.patch.global_position
	_light_puddles()
	hud.set_rain(true)
	return true


## [v13goals] How much faster clean ground greens while it rains.
const RAIN_GROW: float = 2.0
## The shower covers 22 m each way: it only has to follow Lumi in steps.
const RAIN_STEP_M: float = 1.0
const RAIN_SKY_S: float = 2.0  # how often the puddles take the sky's colours
var _rain_sky_t: float = 0.0


func _light_puddles() -> void:
	_rain_sky_t = 0.0
	var dir := world.get("sky_director") as SkyDirector
	var sky: Sky = dir.env.sky if dir and dir.env else null
	if sky:
		EventProps.light_puddles(SphereWater.sky_params(sky.sky_material as ShaderMaterial, get_viewport().get_camera_3d()))
	else:
		EventProps.light_puddles({})


func _update_rain(delta: float) -> void:
	var rain: Node3D = active.get("rain")
	var at: Vector3 = world.patch.global_position
	if is_instance_valid(rain) and at.distance_to(active.get("rain_at", Vector3.INF)) > RAIN_STEP_M:
		active["rain_at"] = at
		EventProps.place_rain(rain, at)
	_rain_sky_t += delta
	if _rain_sky_t > RAIN_SKY_S:
		_light_puddles()
	if AutoGrow.on():  # [v13goals] nothing gets thirsty: the rain makes the green come up faster
		var ga: Garden = world.get("garden") as Garden
		if ga:
			ga.rain_mult = RAIN_GROW
	elif _tick_t > 1.0:
		_tick_t = 0.0
		var g: Garden = world.get("garden") as Garden
		if g:
			for s: int in g.slot_species.size():
				if g.slot_species[s] >= 0 and g.slot_water[s] < 30.0:
					g.water(s, 30.0 - g.slot_water[s])
					active["watered"] = int(active["watered"]) + 1
	if float(active["left"]) <= 0.0:
		# Puddles linger and dry slowly after the rain.
		for pd: Variant in active.get("puddles", []):
			if is_instance_valid(pd):
				var tw := (pd as Node3D).create_tween()
				tw.tween_interval(10.0)
				tw.tween_property(pd, "scale", Vector3(0.01, 1, 0.01), 12.0)
				tw.tween_callback((pd as Node).queue_free)
		var got: String = _pay(def("rain_shower").get("reward", {}), world.patch.global_position, "rain_shower")
		_finish(true, tr("The rain moves on. The ground soaked it up: %s") % got)


# --- Robot hiccup ------------------------------------------------------------------------------
# A robot of the globe's crew (SphereCrew) near Lumi. It is only held (SphereCrew.hold): its job, load
# and route stay, the hold is asked for again every frame, and when the event ends in any way the
# robot goes on from where it stood.

const HIC_GAPS: Array[float] = [1.7, 1.3, 0.45, 2.4, 1.6, 0.4, 0.4, 2.8]  # s: never quite when you expect it


func crew() -> SphereCrew:
	var fleet: SphereFleet = world.get("fleet") as SphereFleet if world else null
	return fleet.crew if fleet != null and is_instance_valid(fleet.crew) else null


## Crew robots that have a body now.
func near_robots() -> Array[Dictionary]:
	var c: SphereCrew = crew()
	return c.near_units() if c != null else ([] as Array[Dictionary])


## Robots that could get the hiccups: in walking distance on dry land, nearest first, busy ones before
## those that already stand about.
func _hiccup_robots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var c: SphereCrew = crew()
	if c == null:
		return out
	var pp: Vector3 = world.patch.global_position
	var reach: float = float(def("robot_hiccup").get("near_m", 90.0))
	var dist: Dictionary = {}
	for u: Dictionary in c.near_units():
		var b: SphereBot = u["bot"]
		if is_same(u, c.rescue) or str(u["mode"]) in ["passenger", "hello"] or str(u["type"]) in SphereRobotKinds.AFLOAT:
			continue
		var d: float = OrbitUp.ground_dist(pp, b.global_position)
		if d > reach or c.cells.state[c.unit_cell(u)] == 5 or (c.crossing != null and c.crossing.on_deck(b.dir)):
			continue
		dist[int(u["slot"])] = d + (0.0 if CrewTalk.busy(u) else 1000.0)
		out.append(u)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(dist[int(a["slot"])]) < float(dist[int(b["slot"])]))
	return out


func _start_hiccup(_d: Dictionary, _force: bool) -> bool:
	var u: Dictionary = {}
	if _resume.is_empty():
		var able: Array[Dictionary] = _hiccup_robots()
		if able.is_empty():
			return false
		u = able[rng.randi() % mini(3, able.size())]
	elif crew() != null:  # [v15qa] the saved hiccup: the same robot, if it is still here
		for r: Dictionary in crew().robots():
			if str(r["name"]) == str(_resume.get("robot_name", "")) and (u.is_empty() or int(r["slot"]) == int(_resume.get("slot", -1))):
				u = r
	if u.is_empty():
		return false
	active["unit"] = u
	active["robot_name"] = str(u["name"])
	active["slot"] = int(u["slot"])
	active["pos"] = crew().surface.ground(crew().unit_dir(u))
	active["gone_t"] = 0.0
	active["hics"] = 0
	_tick_t = 0.0
	var anchor := Node3D.new()  # E's own spot: the robot's body may be made anew
	anchor.name = "HiccupSpot"
	add_child(anchor)
	_keep(anchor)
	anchor.global_position = active["pos"]
	active["anchor"] = anchor
	crew().hold(u, 1.0)
	if world.get("interactables") != null:
		world.interactables.register(anchor, 2.8, tr("E   fix %s's hiccup") % str(u["name"]), _fix_hiccup, _e_is_free)["low"] = true
	return true


## A screen is open: the robot waits with everything else. A flight or a launch lets it go.
func _keep_hold(_delta: float) -> void:
	if str(active.get("id", "")) != "robot_hiccup" or not _loaded:
		return
	var sites := OrbitSites.of(world)
	if bool(world.get("launching")) or (sites and sites.hop and sites.hop.flying):
		_finish(false)
	elif crew() != null:
		crew().hold(active["unit"], 1.0)


func _update_hiccup(delta: float) -> void:
	var c: SphereCrew = crew()
	var u: Dictionary = active["unit"]
	# Moved to another base, taken apart or a new crew: whatever happened to it, it is not ours any more.
	if c == null or int(u["slot"]) >= c.robots().size() or not is_same(c.robots()[int(u["slot"])], u) or str(u["mode"]) in ["passenger", "hello"]:
		_finish(false)
		return
	if u["bot"] == null:  # out of view (or not in it yet, just after a load)
		active["gone_t"] = float(active["gone_t"]) + delta
		if float(active["gone_t"]) > 6.0:
			_finish(false)
		return
	active["gone_t"] = 0.0
	c.hold(u, 1.0)
	var bot: SphereBot = u["bot"]
	active["pos"] = bot.global_position
	(active["anchor"] as Node3D).global_position = bot.global_position
	if _tick_t > HIC_GAPS[int(active["hics"]) % HIC_GAPS.size()]:
		_tick_t = 0.0
		active["hics"] = int(active["hics"]) + 1
		_hic(bot)
	var d: float = OrbitUp.ground_dist(bot.global_position, world.patch.global_position)
	active["progress"] = tr("%s is %d m away") % [str(active["robot_name"]), int(d)]
	if d > float(def("robot_hiccup").get("drop_m", 160.0)):
		_finish(false)
	elif float(active["left"]) <= 0.0:
		_finish(false, tr("%s shook off its hiccups on its own. It looks embarrassed.") % str(active["robot_name"]))


## Hic! A little hop, a puff and a squeak.
func _hic(bot: SphereBot) -> void:
	var up: Vector3 = bot.dir
	var top: Vector3 = bot.global_position + up * (BotBadge.top_of(bot.visual) if bot.visual else 1.0)
	Audio.play_at("squeak", bot.global_position, rng.randf_range(1.3, 1.6), -10.0, 0.04, "", 8.0, 60.0)
	if OrbitUp.ground_dist(bot.global_position, world.patch.global_position) > 45.0:
		return
	Vfx.burst("steam", top, Color(0.9, 0.9, 0.9, 0.5), 0.5)
	Vfx.float_text(top + up * 0.25, tr("Hic!"), Color(1.0, 0.95, 0.85), 0.5, 0.5)
	if bot.visual:
		var high: float = 0.05 if Settings.reduced_motion else rng.randf_range(0.14, 0.26)
		var tw := bot.visual.create_tween()
		tw.tween_property(bot.visual, "position:y", high, 0.09).set_ease(Tween.EASE_OUT)
		tw.tween_property(bot.visual, "position:y", 0.0, 0.2).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _fix_hiccup() -> void:
	if str(active.get("id", "")) != "robot_hiccup" or (active["unit"] as Dictionary)["bot"] == null:
		return
	var bot: SphereBot = active["unit"]["bot"]
	var robot_name: String = str(active["robot_name"])
	Vfx.burst("sparkle", bot.global_position + bot.dir * 1.0, Color(1.0, 0.75, 0.35), 0.9)
	Audio.play("servo", 1.0, -4.0)
	Audio.play("ding", 1.2, -6.0)
	if bot.visual is RobotVisual:
		(bot.visual as RobotVisual).nod(0.0 if Settings.reduced_motion else 1.0)
	# One last small one, already on its way.
	var tw := bot.create_tween()
	tw.tween_interval(3.0)
	tw.tween_callback(_hic.bind(bot))
	var got: String = _pay(def("robot_hiccup").get("reward", {}), bot.global_position, "robot_hiccup")
	_finish(true, tr("%s is fixed and back to work. %s") % [robot_name, got])


## A small event never takes E from the workbench, the seed tin, the composter or a memory shard
## (SliceOrbit.try_interact asks the interactables first).
func _e_is_free() -> bool:
	var at: Vector3 = world.patch.global_position
	if world.has_method("near_bench") and bool(world.call("near_bench")):
		return false
	var tin: Variant = world.get("first_seed")
	if tin is FirstSeed and (tin as FirstSeed).near_tin(at):
		return false
	var heap: Variant = world.get("composter")
	if heap is Composter and (heap as Composter).near(at):
		return false
	var sh: Variant = world.get("shards")
	return not (sh is ShardSystem and (sh as ShardSystem).nearby(at) >= 0)


# --- Passers-by (systems/event_visitors.gd) ------------------------------------------------------

const VISITOR_FAR_M: float = 120.0


func _start_visitor(d: Dictionary) -> bool:
	var v: EventVisitor = EventVisitor.make(str(d["id"]))
	if v == null:
		return false
	var walk: Dictionary = d.get("walk", {})
	var ends: Array[Vector3] = []
	if _resume.is_empty():
		ends = find_walk(walk)
	elif _resume.get("from") is Array and _resume.get("to") is Array:  # the same line, as far along as it was
		ends = [_saved_v3(_resume, "from", Vector3.UP), _saved_v3(_resume, "to", Vector3.UP)]
	if ends.size() < 2:
		v.free()
		return false
	active["from"] = ends[0]
	active["to"] = ends[1]
	active["visitor"] = v
	add_child(v)
	_keep(v)
	v.setup(self, walk, ends[0], ends[1], float(_resume.get("along", 0.0)), int(_resume.get("phase", 0)))
	active["along"] = v.along
	active["phase"] = v.phase
	active["pos"] = v.spot()
	if d.has("use") and world.get("interactables") != null:
		world.interactables.register(v, 2.4, tr(str(d["use"])), v.use, func() -> bool: return v.can_use() and _e_is_free())["low"] = true
	return true


func _update_visitor(delta: float) -> void:
	var v: EventVisitor = active["visitor"]
	v.step(delta)
	active["along"] = v.along
	active["phase"] = v.phase
	active["pos"] = v.spot()
	if OrbitUp.ground_dist(v.spot(), world.patch.global_position) > VISITOR_FAR_M:
		_finish(false)
		return
	if not v.done and float(active["left"]) > 0.0:
		return
	var id: String = str(active["id"])
	_props.erase(v)  # it goes on by itself and leaves when nobody looks
	v.leave()
	if v.handled:
		var rw: Dictionary = def(id).get("reward", {})
		if not rw.is_empty():
			_pay(rw, v.spot(), id)
		var lines: Array = (cfg().get("thoughts", {}) as Dictionary).get(id, [])
		if not lines.is_empty():
			_thought = str(lines[int((persist_state().get("done", {}) as Dictionary).get(id, 0)) % lines.size()])
			_thought_t = 14.0
	_finish(v.handled)


## Lumi's thought about it, as soon as nobody else is speaking; dropped if that takes too long.
func _think_aloud(delta: float) -> void:
	if _thought == "":
		return
	_thought_t -= delta
	var chat: Variant = world.get_node_or_null("Banter")
	if _thought_t <= 0.0 or (_thought_t < 13.0 and chat is Banter and (chat as Banter).remark(_thought)):
		_thought = ""


## A straight clear line on the ground beside Lumi: both ends, or nothing. walk: length [least, most],
## beside [least, most] m from Lumi, tidy = no trash on it. The start is out of sight if it can be.
func find_walk(walk: Dictionary) -> Array[Vector3]:
	var none: Array[Vector3] = []
	var f: SphereField = world.field as SphereField if world else null
	var free: TargetReach = TargetReach.for_world(world, true) if f != null else null
	if free == null:
		return none
	var here: Vector3 = f.terrain.ground(world.patch.global_position)
	var fr: Basis = SphereGrid.frame(here.normalized())
	var length: Array = walk.get("length", [12, 24])
	var beside: Array = walk.get("beside", [3, 9])
	var half: int = int(float(length[1]) * 0.5) + 6
	var trash: Dictionary = {}
	if bool(walk.get("tidy", true)):
		for pid: int in f.pieces_within(here, half + float(beside[1])):
			var v: Vector3 = f.piece_pos[pid] - here
			trash[Vector2i(roundi(v.dot(fr.x)), roundi(v.dot(fr.z)))] = true
	var lines: Array = []  # [score, middle offset, direction, first m, last m]
	var turn: float = rng.randf() * PI
	for k: int in 12:
		var a: float = turn + k * PI / 12.0
		var dir := Vector2(cos(a), sin(a))
		for j: int in 6:
			var off: float = lerpf(float(beside[0]), float(beside[1]), (j % 3) / 2.0) * (1.0 if j < 3 else -1.0)
			var mid := Vector2(-dir.y, dir.x) * off
			var run: Vector2i = _longest(-half, half, func(t: int) -> bool: return _swept(trash, mid + dir * t))
			var m: int = run.y - run.x
			if m >= int(length[0]):
				lines.append([minf(m, float(length[1])) - absf(off) * 0.4 - absf(run.x + run.y) * 0.2 + rng.randf() * 4.0, mid, dir, run.x, run.y])
	lines.sort_custom(func(x: Array, y: Array) -> bool: return float(x[0]) > float(y[0]))
	for line: Array in lines.slice(0, 8):
		var on := func(t: float) -> Vector3:
			var p: Vector2 = (line[1] as Vector2) + (line[2] as Vector2) * t
			return f.terrain.ground((here + fr.x * p.x + fr.z * p.y).normalized())
		var run: Vector2i = _longest(int(line[3]), int(line[4]), func(t: int) -> bool: return free.is_free((on.call(float(t)) as Vector3).normalized()))
		var m: int = run.y - run.x
		if m < int(length[0]):
			continue
		if m > int(length[1]):  # the part nearest to Lumi
			run.x = clampi(-int(length[1]) / 2, run.x, run.y - int(length[1]))
			run.y = run.x + int(length[1])
		var a: Vector3 = on.call(float(run.x))
		var b: Vector3 = on.call(float(run.y))
		var cam: Camera3D = get_viewport().get_camera_3d()
		var a_seen: bool = cam != null and cam.is_position_in_frustum(a)
		var b_seen: bool = cam != null and cam.is_position_in_frustum(b)
		if (a_seen and not b_seen) or (a_seen == b_seen and a.distance_to(here) < b.distance_to(here)):
			return [b, a]
		return [a, b]
	return none


## The longest stretch from a to b on which ok(metre) holds: (first, last), or (0, 0).
static func _longest(a: int, b: int, ok: Callable) -> Vector2i:
	var best := Vector2i.ZERO
	var start_t: int = a
	for t: int in range(a, b + 2):
		if t > b or not bool(ok.call(t)):
			if t - 1 - start_t > best.y - best.x:
				best = Vector2i(start_t, t - 1)
			start_t = t + 1
	return best


static func _swept(trash: Dictionary, p: Vector2) -> bool:
	if trash.is_empty():
		return true
	for x: int in [floori(p.x), ceili(p.x)]:
		for y: int in [floori(p.y), ceili(p.y)]:
			if trash.has(Vector2i(x, y)):
				return false
	return true


# --- Wildlife visit ----------------------------------------------------------------------------

func _start_wildlife(d: Dictionary, force: bool) -> bool:
	var hl: HexLevels = world.get("hex_levels") as HexLevels
	var need: int = int(d.get("requires", {}).get("hex_level", 4))
	var best: int = -1
	var best_l: int = -1
	var pp: Vector3 = world.patch.global_position
	if hl:
		for h: Variant in hl.levels:
			var l: int = int(hl.levels[h])
			if l >= need and (best < 0 or l > best_l or (l == best_l and world.field.hex_center(int(h)).distance_to(pp) < world.field.hex_center(best).distance_to(pp))):
				best = int(h)
				best_l = l
	if not _resume.is_empty():  # [v15qa] the saved visit: the same hex
		best = int(_resume.get("hex", -1))
		if best < 0 or best >= world.field.hex_hub.size():
			return false
	if best < 0 and force:
		var f: HexField = world.field
		var near: float = INF
		for h: int in OrbitUp.hexes(f, world.patch.global_position):  # [orbB]
			if f.is_water(h) or f.hex_hub[h] != 0:
				continue
			var dd: float = f.hex_center(h).distance_to(pp)
			if dd > 8.0 and dd < near and (f.is_clean(h) or near == INF):
				near = dd
				best = h
	if best < 0:
		return false
	var animals: Array = cfg().get("animals", [])
	var pick: Dictionary = {}
	for a: Dictionary in animals:
		if not Collection.has("photo_" + str(a["id"])):
			pick = a
			break
	if pick.is_empty():
		pick = animals[rng.randi() % animals.size()]
	for a: Dictionary in animals:  # [v15qa] the saved visit: the same animal
		if str(a["id"]) == str(_resume.get("animal_id", "")):
			pick = a
	var c: Vector3 = world.field.hex_center(best)
	var at: Vector3 = _gp(c + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * world.field.hex_size * 0.35)
	if _resume.get("pos") is Array:  # [v15qa] where it stood
		at = _gp(_saved_v3(_resume, "pos", at))
	var an: Node3D = EventProps.animal(str(pick.get("body", "fox")), Color.html(str(pick["color"])), Color.html(str(pick["glow"])))
	add_child(an)
	_keep(an)
	an.global_position = at
	_upright(an)  # [orbB]
	an.scale = Vector3.ONE * 0.01
	an.create_tween().tween_property(an, "scale", Vector3.ONE, 0.6).set_trans(Tween.TRANS_BACK)
	Vfx.burst("sparkle", at + OrbitUp.up(at) * 0.6, Color.html(str(pick["glow"])), 0.6)
	active["animal"] = an
	active["animal_id"] = str(pick["id"])
	active["animal_name"] = tr(str(pick["name"]))
	active["animal_body"] = str(pick.get("body", "fox"))
	active["hex"] = best
	active["pos"] = at
	active["goal"] = at
	active["name"] = tr("Wildlife Visit: %s") % tr(str(pick["name"]))
	world.interactables.register(an, 3.4, tr("E   take a photo of the %s") % tr(str(pick["name"])), _photo)
	return true


func _update_wildlife(delta: float) -> void:
	var an: Node3D = active.get("animal")
	if not is_instance_valid(an):
		_finish(false)
		return
	var goal: Vector3 = active["goal"]
	var to: Vector3 = goal - an.global_position
	if OrbitUp.on_globe():  # [orbB] along the ground
		var u: Vector3 = an.global_position.normalized()
		to -= u * to.dot(u)
	else:
		to.y = 0.0
	var body: Node3D = an.get_node("Body")
	var hop: bool = str(active["animal_body"]) in ["hare", "hedgehog"]
	if to.length() > 0.25:
		var spd: float = 1.3 if hop else 0.8
		an.global_position += to.normalized() * minf(spd * delta, to.length())
		if OrbitUp.on_globe():  # [orbB] on the ground, facing where it walks
			an.global_position = _gp(an.global_position)
			var sc: Vector3 = an.scale
			an.global_basis = an.global_basis.orthonormalized().slerp(Basis.looking_at(-to.normalized(), an.global_position.normalized()), minf(delta * 4.0, 1.0)).orthonormalized()
			an.scale = sc
		else:
			an.global_position.y = _ground(an.global_position.x, an.global_position.z)
			an.rotation.y = lerp_angle(an.rotation.y, atan2(-to.x, -to.z), minf(delta * 4.0, 1.0))
		body.position.y = absf(sin(_anim_t * (9.0 if hop else 6.0))) * (0.12 if hop else 0.03)
	else:
		body.position.y = lerpf(body.position.y, 0.0, minf(delta * 6.0, 1.0))
		body.rotation.x = sin(_anim_t * 0.9) * 0.05  # grazing / sniffing
	var tail: Node3D = body.get_node_or_null("Tail")
	if tail:
		tail.rotation.y = sin(_anim_t * 3.0) * 0.4
	if _tick_t > rng.randf_range(3.0, 6.0):
		_tick_t = 0.0
		var c: Vector3 = world.field.hex_center(int(active["hex"]))
		active["goal"] = _gp(c + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * world.field.hex_size * 0.45)
	active["pos"] = an.global_position
	active["progress"] = tr("%s, %d m away") % [str(active["animal_name"]), int(an.global_position.distance_to(world.patch.global_position))]
	if float(active["left"]) <= 0.0:
		_animal_leave(an)
		_finish(false, tr("The %s wandered off. It'll be back somewhere green.") % str(active["animal_name"]))


func _animal_leave(an: Node3D) -> void:
	_props.erase(an)
	if world.get("interactables") != null:
		world.interactables.unregister(an)
	var away: Vector3 = an.global_position + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 6.0
	var tw := an.create_tween()
	tw.tween_property(an, "global_position", away, 2.5)
	tw.parallel().tween_property(an, "scale", Vector3.ONE * 0.01, 2.5).set_ease(Tween.EASE_IN)
	tw.tween_callback(an.queue_free)


func _photo() -> void:
	if active.get("id", "") != "wildlife_visit":
		return
	var an: Node3D = active.get("animal")
	if not is_instance_valid(an):
		return
	hud.flash()
	Audio.play("click", 0.7, 0.0)
	Audio.play("ding", 1.5, -6.0)
	var aid: String = str(active["animal_id"])
	var first: bool = Collection.grant("photo_" + aid)
	GameState.inc_stat("photos_taken")
	var rw: Dictionary = (def("wildlife_visit").get("reward", {}) as Dictionary).duplicate()
	rw.erase("trinket_chance")
	var got: String = _pay(rw, an.global_position, "wildlife_visit")
	_animal_leave(an)
	_finish(true, (tr("Snap! The %s is in your Collection. %s") if first else tr("Snap! Another lovely shot of the %s. %s")) % [str(active.get("animal_name", "visitor")), got])


# --- Queries for the HUD and Command view --------------------------------------------------------

func marker_pos() -> Variant:
	if active.is_empty():
		return null
	return active.get("pos")


func time_left() -> float:
	return float(active.get("left", 0.0))
