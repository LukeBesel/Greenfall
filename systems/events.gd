class_name WorldEvents
extends Node3D
## World events director (data/events.json). Every few minutes of play (only while playing: no
## menus, cinematics or rocket flights) one small event starts somewhere near Patch, announced by
## a toast, a WREN line, the EventHUD banner + marker and a pin in Command view:
##   supply_drop       a crate parachutes onto junk; clear the junk around it to open it
##   rain_shower       rain keeps every plant watered (2 min), puddles shimmer
##   robot_hiccup      a helper robot freezes; walk over and press E to fix it
##   wildlife_visit    a rare animal visits a Sustained/Thriving hex; press E for a photo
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


## How long an event runs. Easier puzzles leave more time for the ones that want something done; a
## shower is only weather.
static func time_of(d: Dictionary) -> float:
	var s: float = float(d.get("duration_s", 120))
	return s if str(d.get("id", "")) == "rain_shower" else PuzzleHelp.wider(s)


static func sched() -> Dictionary:
	return cfg().get("schedule", {})


## Gap before the next event (r in 0..1).
static func next_delay(r: float, s: Dictionary) -> float:
	var ev: Array = s.get("every_s", [240, 480])
	return lerpf(float(ev[0]), float(ev[1]), clampf(r, 0.0, 1.0))


## Weighted pick among eligible ids, skipping the last `no_repeat` events when possible.
static func pick_event(event_defs: Array, eligible: Dictionary, recent: Array, r: float, no_repeat: int = 2) -> String:
	var tail: Array = recent.slice(maxi(0, recent.size() - no_repeat))
	for pass_i: int in 2:
		var pool: Array = []
		var total: float = 0.0
		for e: Dictionary in event_defs:
			var id: String = str(e["id"])
			if not eligible.get(id, false) or (pass_i == 0 and id in tail):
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
	if world.get("launching") == true:
		return true
	if StoryScene.busy(world):  # a story film: an event ran out unseen behind the ending
		return true
	# [O223] A rocket hop between bases is a rocket flight too: the clock waits, as it does for a
	# launch to another planet (that world's save keeps the event as it was).
	var sites := OrbitSites.of(world)
	if sites and sites.hop and sites.hop.flying:
		return true
	# The survey map, rocket list and goals hide the event too. They leave the
	# world running for the crew, but not the time Lumi has to reach the event.
	if world.has_method("any_screen_open"):
		if bool(world.call("any_screen_open")):
			return true
	elif world.has_method("any_modal_open") and bool(world.call("any_modal_open")):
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
		return
	streak.tick(delta)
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
	if Surprises.holds(world):  # one small surprise at a time (systems/marks/surprises.gd)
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
	var fleet: Fleet = world.get("fleet") as Fleet
	return {"junk_hexes": junk, "planted": planted, "robots": fleet.robot_total() if fleet else 0, "max_hex_level": lvl}


func start_random() -> bool:
	var st: Dictionary = persist_state()
	var elig: Dictionary = eligible_ids(context())
	# Try the weighted pick first, then anything eligible (a pick can fail if no spot fits).
	var first: String = pick_event(defs(), elig, st.get("recent", []), rng.randf(), int(sched().get("no_repeat", 2)))
	if first != "" and start(first):
		return true
	for e: Dictionary in defs():
		var id: String = str(e["id"])
		if id != first and elig.get(id, false) and start(id):
			return true
	return false


const COMPASS: Array[String] = ["north", "north-east", "east", "south-east", "south", "south-west", "west", "north-west"]


## English compass name (stable for logic and tests); compass_label() is the display copy.
static func compass(p: Vector3) -> String:
	# +X east, -Z north (CityLayout: x east, z south).
	var a: float = rad_to_deg(atan2(p.x, -p.z))
	return COMPASS[int(round(fposmod(a, 360.0) / 45.0)) % 8]


## The way from one place to another as x east, z south: on the round planet of the ground at `here`,
## the same north the heading tape shows (Waypoint._track_nav), not the world's own axes.
static func bearing(here: Vector3, there: Vector3) -> Vector3:
	var way := there - here
	return SphereGrid.frame(here).inverse() * way if OrbitUp.on_globe() else way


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
		"left": time_of(d), "dur": time_of(d), "hint": Tutorial.glyphs(tr(str(d.get("hud", "")))),  # [v9d] the player's interact key, not a fixed E
		"progress": "", "pos": null}
	var ok: bool = false
	var arg: String = ""
	match id:
		"supply_drop": ok = _start_supply(d, force)
		"rain_shower": ok = _start_rain(d, force)
		"robot_hiccup": ok = _start_hiccup(d, force)
		"wildlife_visit": ok = _start_wildlife(d, force)
	if not ok:
		_clear_props()
		active = {}
		return false
	# The running event itself is not saved (its props and timers live in the scene). Its start
	# sets the wait for the next one, or a save made now would load with the countdown still at
	# zero and start a new event the moment the game opens. _finish sets it again from the end.
	persist_state()["next_in"] = next_delay(rng.randf(), sched())
	if active.get("pos") is Vector3:
		arg = compass_label(bearing(world.patch.global_position, active["pos"]))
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
	# A timeout has no reward to float at the prop. Give its last position
	# and the reason to the event card before the prop and marker go away.
	if not handled and text != "" and is_instance_valid(hud):
		hud.explain_end(active, text)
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
		if world.get("wren") != null:
			world.wren.say("event_won", 0.4)
	if handled and text != "":
		EventBus.toast.emit(text, "reward")  # [v4calm] item 49: no payout summaries
	print("[events] ended %s handled=%s  %s" % [id, str(handled), text])
	event_ended.emit(id, handled)


# --- The running event in the save [v15qa] ------------------------------------------------------

const SAVED_KEYS: Array[String] = ["hex", "took", "n0", "landed", "robot_name", "animal_id"]


## What a save keeps of the running event: plain numbers and strings (the save is JSON).
func _saved_event() -> Dictionary:
	var out: Dictionary = {"id": str(active["id"]), "left": float(active["left"])}
	for k: String in SAVED_KEYS:
		if active.has(k):
			out[k] = active[k]
	for k: String in ["pos", "goal"]:
		if active.get(k) is Vector3:
			_save_point(out, k)
	return out


## Reuse the JSON arrays while a visitor is walking. GameState copies them when it saves.
func _save_point(rec: Dictionary, key: String) -> void:
	var p: Vector3 = active[key]
	var xyz: Variant = rec.get(key)
	if xyz is Array and (xyz as Array).size() == 3:
		xyz[0] = p.x
		xyz[1] = p.y
		xyz[2] = p.z
	else:
		rec[key] = [p.x, p.y, p.z]


## Every frame of a running event: keep the time, counts and the visitor's walk current.
func _keep_saved() -> void:
	if active.is_empty():
		return
	var st: Dictionary = persist_state()
	var rec: Variant = st.get("active")
	if not (rec is Dictionary) or str((rec as Dictionary).get("id", "")) != str(active["id"]):
		st["active"] = _saved_event()
		return
	rec["left"] = float(active["left"])
	if active["id"] == "wildlife_visit":
		_save_point(rec, "pos")
		_save_point(rec, "goal")
	for k: String in ["took", "landed"]:
		if active.has(k):
			rec[k] = active[k]


static func _saved_v3(rec: Dictionary, key: String, fallback: Vector3) -> Vector3:
	var a: Variant = rec.get(key)
	if a is Array and (a as Array).size() == 3:
		for coord: Variant in a:
			if not (coord is float or coord is int):
				return fallback
		var p := Vector3(float(a[0]), float(a[1]), float(a[2]))
		if p.is_finite():
			return p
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
			"left": left, "dur": maxf(time_of(d), left), "hint": Tutorial.glyphs(tr(str(d.get("hud", "")))),
			"progress": "", "pos": null}
		_resume = saved
		match id:
			"supply_drop": ok = _start_supply(d, false)
			"rain_shower": ok = _start_rain(d, false)
			"robot_hiccup": ok = _start_hiccup(d, false)
			"wildlife_visit": ok = _start_wildlife(d, false)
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
		for k: String in ["animal", "robot", "anchor"]:
			var v: Variant = active.get(k)
			if is_instance_valid(v) and v is Node3D:
				world.interactables.unregister(v)
	var crew: Variant = active.get("crew")
	if is_instance_valid(crew) and is_same((crew as SphereCrew).hiccup, active.get("unit")):
		(crew as SphereCrew).end_hiccup()
	var r: Variant = active.get("robot")
	if is_instance_valid(r) and r is Robot:
		(r as Robot).set_physics_process(true)
		var m: Node = (r as Robot).get_node_or_null("Hiccup")
		if m:
			m.queue_free()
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
		_finish(false, tr("The beacon timed out. A drone took the crate back."))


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
		_finish(true, tr("The rain moves on. It washed up: %s") % got)


# --- Robot hiccup ------------------------------------------------------------------------------

func _start_hiccup(_d: Dictionary, _force: bool) -> bool:
	var fleet: Fleet = world.get("fleet") as Fleet
	if fleet is SphereFleet:
		return _start_hiccup_round((fleet as SphereFleet).crew)
	if fleet == null or fleet.robots().is_empty():
		return false
	var pp: Vector3 = world.patch.global_position
	var bots: Array[Robot] = fleet.robots()
	bots.sort_custom(func(a: Robot, b: Robot) -> bool: return a.global_position.distance_to(pp) < b.global_position.distance_to(pp))
	var r: Robot = bots[rng.randi() % mini(3, bots.size())]
	if not _resume.is_empty():  # [v15qa] the saved hiccup: the same robot, if it is still here
		r = null
		for b: Robot in bots:
			if b.robot_name == str(_resume.get("robot_name", "")):
				r = b
		if r == null:
			return false
	r.set_physics_process(false)
	active["robot"] = r
	active["robot_name"] = r.robot_name
	active["pos"] = r.global_position
	var marker: Node3D = EventProps.hiccup_marker(active["color"])
	marker.position = Vector3(0, 2.2, 0)
	r.add_child(marker)
	active["marker"] = marker
	world.interactables.register(r, 2.8, func() -> String: return tr("E   fix %s's hiccup") % r.robot_name, _fix_hiccup)
	return true


## [late] The round planets' robots are SphereCrew's records, not Robot nodes, so this event could never
## start there: every one of 108 events in the logged full games was a rain shower. The robot stands
## still (SphereCrew.hiccup); the marker and the interact spot sit on an anchor of our own, because its
## body comes and goes with the distance.
const HICCUP_NEAR_M: float = 12.0
const HICCUP_FAR_M: float = 120.0
const SIGN_TOP_M: float = 0.9  # the upper rim of its sign over the robot's head

func _start_hiccup_round(crew: SphereCrew) -> bool:
	if crew == null or not crew.hiccup.is_empty():
		return false
	var pp: Vector3 = world.patch.global_position
	var pick: Array[Dictionary] = []
	for u: Dictionary in crew.robots():
		if not _resume.is_empty():
			if str(u["name"]) == str(_resume.get("robot_name", "")) and not crew.waits(u):
				pick = [u]
				break
			continue
		if u["bot"] == null or crew.waits(u) or str(u["mode"]) not in ["idle", "go", "work", "to_bale", "to_depot"] \
				or str(u["type"]) in SphereRobotKinds.AFLOAT:
			continue
		var at: Vector3 = (u["bot"] as SphereBot).global_position
		var m: float = at.distance_to(pp)
		if m < HICCUP_NEAR_M or m > HICCUP_FAR_M:
			continue
		if Bellford.active() and (Bellford.on_east(at) != Bellford.on_east(pp) or Bellford.inst.bridge.on_deck(at)):
			continue  # never across the river, nor in the way on the bridge
		pick.append(u)
	if pick.is_empty():
		return false
	pick.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return crew.unit_dir(a).angle_to(pp) < crew.unit_dir(b).angle_to(pp))
	var it: Dictionary = pick[rng.randi() % mini(3, pick.size())]
	crew.start_hiccup(it)
	var anchor := Node3D.new()
	anchor.name = "HiccupSpot"
	add_child(anchor)
	_keep(anchor)
	active["crew"] = crew
	active["unit"] = it
	active["anchor"] = anchor
	active["robot_name"] = str(it["name"])
	_place_hiccup()
	world.interactables.register(anchor, 2.8, tr("E   fix %s's hiccup") % str(it["name"]), _fix_hiccup)
	return true


func _place_hiccup() -> void:
	var crew: SphereCrew = active["crew"]
	var anchor: Node3D = active["anchor"]
	var bot := (active["unit"] as Dictionary)["bot"] as SphereBot
	var at: Vector3 = bot.global_position if bot else crew.surface.ground(crew.unit_dir(active["unit"]))
	# The robot's own sign holds the "!" (BotSign). The event's diamond stands over it (EventHUD).
	# On snow or sand the body and its sign are drawn higher than the globe's ground.
	var top: float = BotBadge.top_of(bot.visual) + SIGN_TOP_M + _drawn_up(bot) if bot and bot.visual else 2.2
	anchor.global_transform = Transform3D(SphereGrid.frame(at.normalized()), at)
	active["pos"] = at
	active["over_m"] = top


## How far a robot is drawn over the globe's ground (RobotVisual.floor_up).
static func _drawn_up(bot: SphereBot) -> float:
	var rv: RobotVisual = bot.visual as RobotVisual
	return rv.floor_up() if rv != null else 0.0


func _update_hiccup_round(delta: float) -> void:
	var crew: Variant = active.get("crew")
	if not is_instance_valid(crew) or not is_same((crew as SphereCrew).hiccup, active["unit"]):
		_finish(false)
		return
	_place_hiccup()
	var at: Vector3 = active["pos"]
	var m: float = at.distance_to(world.patch.global_position)
	if m > SphereCrew.DEMOTE_M:  # Lumi left for another base: it gets over it by itself
		_finish(false)
		return
	var bot := (active["unit"] as Dictionary)["bot"] as SphereBot
	if _tick_t > 1.6 and bot:
		_tick_t = 0.0
		Vfx.burst("steam", at + at.normalized(), Color(0.9, 0.9, 0.9, 0.5), 0.5)
		if m < 40.0:
			Audio.play("squeak", rng.randf_range(1.3, 1.6), -10.0)
		if bot.visual and not Settings.reduced_motion:
			var rest: float = _drawn_up(bot)
			var tw := bot.visual.create_tween()
			tw.tween_property(bot.visual, "position:y", rest + 0.18, 0.08)
			tw.tween_property(bot.visual, "position:y", rest, 0.18).set_trans(Tween.TRANS_BOUNCE)
	active["progress"] = tr("%s is %d m away") % [str(active["robot_name"]), int(m)]
	if float(active["left"]) <= 0.0:
		_finish(false, tr("%s shook off its hiccups on its own. It looks embarrassed.") % str(active["robot_name"]))


func _update_hiccup(delta: float) -> void:
	if active.has("unit"):
		_update_hiccup_round(delta)
		return
	var r: Variant = active.get("robot")
	if not is_instance_valid(r) or not (r is Robot):
		_finish(false)
		return
	var bot: Robot = r
	active["pos"] = bot.global_position
	var m: Node3D = active.get("marker")
	if is_instance_valid(m):
		m.position.y = 2.2 + sin(_anim_t * 3.0) * 0.12
		var ring: Node3D = m.get_node_or_null("Ring")
		if ring:
			ring.rotate_y(delta * 2.0)
	# Hic! A little hop, a puff and a squeak every so often.
	if _tick_t > 1.6:
		_tick_t = 0.0
		Vfx.burst("steam", bot.global_position + OrbitUp.up(bot.global_position) * 1.0, Color(0.9, 0.9, 0.9, 0.5), 0.5)
		Audio.play("squeak", rng.randf_range(1.3, 1.6), -10.0)
		if bot.visual:
			var tw := bot.visual.create_tween()
			tw.tween_property(bot.visual, "position:y", 0.18, 0.08)
			tw.tween_property(bot.visual, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_BOUNCE)
	var d: float = bot.global_position.distance_to(world.patch.global_position)
	active["progress"] = tr("%s is %d m away") % [bot.robot_name, int(d)]
	if float(active["left"]) <= 0.0:
		_finish(false, tr("%s shook off its hiccups on its own. It looks embarrassed.") % bot.robot_name)


func _fix_hiccup() -> void:
	if active.get("id", "") == "robot_hiccup" and active.has("unit"):
		var at: Vector3 = active["pos"]
		Vfx.burst("sparkle", at + at.normalized(), Color(1.0, 0.75, 0.35), 0.9)
		Audio.play("servo", 1.0, -4.0)
		Audio.play("ding", 1.2, -6.0)
		var paid: String = _pay(def("robot_hiccup").get("reward", {}), at, "robot_hiccup")
		_finish(true, tr("%s is fixed and back to work. %s") % [str(active["robot_name"]), paid])
		return
	var r: Variant = active.get("robot")
	if active.get("id", "") != "robot_hiccup" or not is_instance_valid(r) or not (r is Robot):
		return
	var bot: Robot = r
	world.interactables.unregister(bot)
	bot.set_physics_process(true)
	Vfx.burst("sparkle", bot.global_position + OrbitUp.up(bot.global_position) * 1.0, Color(1.0, 0.75, 0.35), 0.9)
	Audio.play("servo", 1.0, -4.0)
	Audio.play("ding", 1.2, -6.0)
	var got: String = _pay(def("robot_hiccup").get("reward", {}), bot.global_position, "robot_hiccup")
	_finish(true, tr("%s is fixed and back to work. %s") % [bot.robot_name, got])


# --- Wildlife visit ----------------------------------------------------------------------------

## How far off a visitor may stand: a walk that fits in the visit. The planet's greenest hex can be
## at another base, across the sea.
const VISIT_M: float = 120.0


## Both ends of a walk belong near this hex. A missing or damaged goal means graze in place.
func _visit_point(key: String, centre: Vector3, fallback: Vector3) -> Vector3:
	var p := _saved_v3(_resume, key, fallback)
	if p == fallback or (OrbitUp.on_globe() and p.is_zero_approx()):
		return fallback
	if OrbitUp.ground_dist(centre, p) > world.field.hex_size:
		return fallback
	return _gp(p)


func _start_wildlife(d: Dictionary, force: bool) -> bool:
	var hl: HexLevels = world.get("hex_levels") as HexLevels
	var need: int = int(d.get("requires", {}).get("hex_level", 4))
	var best: int = -1
	var best_l: int = -1
	var pp: Vector3 = world.patch.global_position
	if hl:
		for h: Variant in hl.levels:
			if _visit_full.has(int(h)):
				continue
			var l: int = int(hl.levels[h])
			if l >= need and OrbitUp.ground_dist(pp, world.field.hex_center(int(h))) <= VISIT_M and (best < 0 or l > best_l or (l == best_l and world.field.hex_center(int(h)).distance_to(pp) < world.field.hex_center(best).distance_to(pp))):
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
			if f.is_water(h) or f.hex_hub[h] != 0 or _visit_full.has(h):
				continue
			var dd: float = f.hex_center(h).distance_to(pp)
			if dd > 8.0 and dd < near and (f.is_clean(h) or near == INF):
				near = dd
				best = h
	if best < 0:
		_visit_full.clear()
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
	var at: Vector3 = _visit_spot(best, 0.35)
	if not _resume.is_empty():
		at = _visit_point("pos", c, c if at == Vector3.INF else at)
	elif at == Vector3.INF:  # a building fills that hex: on to the next best one
		_visit_full[best] = true
		if _visit_full.size() % VISIT_TRIES == 0:
			return false  # enough for one frame: the next try goes on from here
		return _start_wildlife(d, force)
	_visit_full.clear()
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
	active["goal"] = _visit_point("goal", c, at)
	active["name"] = tr("Wildlife Visit: %s") % tr(str(pick["name"]))
	world.interactables.register(an, 3.4, func() -> String: return tr("E   take a photo of the %s") % tr(str(pick["name"])), _photo)
	return true


## Hexes with no room for a visitor, until one is found that has.
var _visit_full: Dictionary = {}
## How many full hexes one start looks at.
const VISIT_TRIES: int = 8


## In a building, or in a hall Lumi built (its floor counts as bare ground, not as a building).
func _under_roof(ko: YardKeepOut, p: Vector3) -> bool:
	return ko.in_building(p) or ko.bare_ground(p)


## A random spot in the visitor's hex, within `share` of its size of the middle. On the globe a green
## hex can have a house on it: then further out (it may fill the middle), never inside one, and none
## on the straight way from `from`. Without such a spot the visitor stays at `from` (INF: no visit).
func _visit_spot(hex: int, share: float, from: Vector3 = Vector3.INF) -> Vector3:
	var c: Vector3 = world.field.hex_center(hex)
	var size: float = world.field.hex_size
	var f: SphereField = world.field as SphereField
	if f == null:
		return _gp(c + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * size * share)
	var ko: YardKeepOut = f.keep_out.get_object() as YardKeepOut if f.keep_out.is_valid() else null
	var b: Basis = SphereGrid.frame(c.normalized())
	for k: int in 24:
		var at: Vector3 = _gp(c + b * Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * size * lerpf(share, 0.7, minf(k / 8.0, 1.0)))
		if ko == null:
			return at
		# (One that stands in a building already, in an older save, may walk out of it.)
		var a: Vector3 = at if from == Vector3.INF or _under_roof(ko, from) else from
		var steps: int = maxi(ceili(a.distance_to(at) * 2.0), 1)
		var free: bool = true
		for i: int in steps + 1:
			free = free and not _under_roof(ko, a.lerp(at, float(i) / steps))
		if free:
			return at
	return from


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
		active["goal"] = _visit_spot(int(active["hex"]), 0.45, an.global_position)
	active["pos"] = an.global_position
	active["progress"] = tr("%s, %d m away") % [str(active["animal_name"]), int(an.global_position.distance_to(world.patch.global_position))]
	if float(active["left"]) <= 0.0:
		_animal_leave(an)
		_finish(false, tr("The %s wandered off. It'll be back somewhere green.") % str(active["animal_name"]))


func _animal_leave(an: Node3D) -> void:
	_props.erase(an)
	if world.get("interactables") != null:
		world.interactables.unregister(an)
	var off: Vector3 = Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized() * 6.0
	if OrbitUp.on_globe():  # along the ground there, not up into the air or down into it
		off = SphereGrid.frame(an.global_position.normalized()) * off
	var away: Vector3 = _gp(an.global_position + off)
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
