class_name Banter
extends Node
## Lumi and Juno's small talk: now and then a thought bubble or a short, silly exchange, only for fun
## (data/banter.json has every line and the timing). Lumi never speaks, so his half is always a
## thought; Juno says his out loud. Random chats start about ten minutes in. A first spell of
## weather can draw a single observation of its own when play is quiet.
##
## It has the lowest rank of everything that talks. It starts only while the message bar is idle and
## play is free, holds small notices back for the few seconds it lasts (one line on screen at a time),
## and stops at once for WREN, a story line, a warning, a screen, a film, a flight or a world event.
## GameState.flags.banter {t, next, heard, seen, weather} travels with Lumi from planet to planet.
## Dev: --banter=ID skips the lesson and plays that moment as soon as nobody is speaking, then again and again.

const FLAG: String = "banter"
const TICK_S: float = 0.5
const IDLE_FROM_S: float = 12.0
const IDLE_TO_S: float = 40.0  # he dozes off at 45 s (LumiIdle)
const NEAR_M: float = 25.0
const HOPS: int = 5
## Seconds a passing thing stays worth a remark. A curiosity has its own notices and WREN's line first.
const FRESH: Dictionary = {"junk": 8.0, "cleaned": 20.0, "bale": 15.0, "egg": 90.0, "hops": 10.0}
const FRESH_S: float = 60.0
## A moment counts as heard once its last line has been up this long.
const HEARD_S: float = 0.8
const ASIDE_S: float = 1.6

var world: Node
var bubble: ThoughtBubble
## The moment on screen ({} = none) and its line.
var playing: Dictionary = {}
var beat: int = 0
var rng := RandomNumberGenerator.new()

static var _cfg: Dictionary = {}

var _fresh: Dictionary = {}  # tag -> play clock it goes stale at
var _wait: float = 0.0
var _quiet: float = 0.0
var _left: float = 0.0
var _shown: float = 0.0
var _cut_id: String = ""
var _hop_n: int = 0
var _in_air: bool = false
var _flying: bool = false
var _aside: bool = false  # the moment on screen came by at_once()
var _by: Node  # the surprise whose own line is on (line_of): it doesn't stop itself


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json("res://data/banter.json")
	return _cfg


static func moments() -> Array:
	return cfg().get("moments", [])


static func attach(p_world: Node) -> Banter:
	var b := Banter.new()
	b.name = "Banter"
	b.world = p_world
	p_world.add_child(b)
	return b


func _ready() -> void:
	add_to_group("banter")
	rng.randomize()
	bubble = ThoughtBubble.new()
	add_child(bubble)
	EventBus.junk_scooped.connect(func(type_id: String, _p: Vector3) -> void: note(type_id, FRESH["junk"]))
	EventBus.cube_made.connect(func(_i: Dictionary) -> void: note("bale", FRESH["bale"]))
	EventBus.upgrade_bought.connect(func(_id: String, _l: int) -> void: note("upgrade"))
	EventBus.robot_built.connect(func(_n: String) -> void: note("new_robot"))
	EventBus.easter_egg_found.connect(func(id: String) -> void: note("egg_" + id, FRESH["egg"]))
	EventBus.hex_cleaned.connect(_on_cleaned)
	var events := world.get("events") as WorldEvents if world else null
	if events:
		events.event_ended.connect(_on_event_ended)


func _exit_tree() -> void:
	stop()


# --- Memory -------------------------------------------------------------------------------------

static func st() -> Dictionary:
	var s: Variant = GameState.flags.get(FLAG)
	if not s is Dictionary:
		# A save from before this counts the play it already has, and gets a couple of minutes first.
		var t: float = float(GameState.stats.get("time_played", 0.0))
		s = {"t": t, "next": maxf(float(cfg().get("first_s", 600.0)), t + 120.0), "heard": 0, "seen": []}
		GameState.flags[FLAG] = s
	return s


## Back on a planet whose own save is older: what was heard elsewhere stays heard.
static func keep(from: Dictionary) -> void:
	if from.get(FLAG) is Dictionary:
		GameState.flags[FLAG] = (from[FLAG] as Dictionary).duplicate(true)


## Something just happened that they could remark on for the next `secs` seconds.
func note(tag_: String, secs: float = FRESH_S) -> void:
	_fresh[tag_] = float(st()["t"]) + secs


func _on_cleaned(_hex: int, at: Vector3, _bonus: BigNum) -> void:
	var lumi := _lumi()
	if lumi and lumi.global_position.distance_to(at) < NEAR_M:
		note("cleaned", FRESH["cleaned"])


func _on_event_ended(id: String, handled: bool) -> void:
	if id == "rain_shower":
		note("rained")
	elif id == "robot_hiccup" and handled:
		note("hiccup")


# --- Choosing -----------------------------------------------------------------------------------

## Whether a tag from data/banter.json holds now.
func tag(id: String) -> bool:
	var lumi := _lumi()
	if id.begins_with("near_"):
		return _near_place(id, lumi)
	match id:
		"juno":
			return Glim.is_found() and _juno() != null
		"idle":
			return lumi != null and lumi._idle_time > IDLE_FROM_S and lumi._idle_time < IDLE_TO_S
		"walking":
			return lumi != null and lumi._moving
		"full":
			return lumi != null and lumi.compartment.fill >= lumi.capacity() * 0.85
		"music":
			return Tunes.now_playing() != ""
		"night":
			var sky := world.get("sky_director") as SkyDirector
			return sky != null and Glim.is_night(sky.time_of_day)
		"tower":
			return SignalTower.tier() > 0
		"robots":
			return int(GameState.stats.get("robots_built", 0)) > 0
		"hauler":
			var fleet := world.get("fleet") as SphereFleet
			return fleet != null and fleet.crew_size("haul") > 0
		"verdance":
			return PlanetCfg.current_or("verdance") == "verdance"
		"greener":
			return int(GameState.stats.get("hexes_cleaned", 0)) >= 25
		"grounded":
			return OrbitSites.grounded()
	return float(_fresh.get(id, -1.0)) >= float(st()["t"])


## A near_<planet>_<site> reaction belongs at the landmark's wake point, even after
## it has been woken. Neither the rest of the yard nor a remembered visit counts.
func _near_place(id: String, lumi: Patch) -> bool:
	if not _live(world) or not _live(lumi):
		return false
	var sites := OrbitSites.of(world)
	if not _live(sites) or not _live(sites.hop) or sites.hop.flying:
		return false
	var hub := sites.purpose
	if not _live(hub) or hub.site < 0 or hub.planet != PlanetCfg.current:
		return false
	if id != "near_%s_%d" % [hub.planet, hub.site]:
		return false
	if not _live(hub.sm) or hub.sm != sites.sm or hub.sm.planet_id != hub.planet:
		return false
	# HubPurpose polls the frame. Don't talk about the previous hub between polls.
	if not _live(sites.so) or not _live(sites.so.hub_frame) or sites.so.hub_frame.hub != hub.site:
		return false
	var mark: Dictionary = hub.built_landmark(hub.site)
	return not mark.is_empty() and lumi.global_position.distance_to(mark["pos"]) <= HubPurpose.LANDMARK_REACH_M


static func _live(node: Node) -> bool:
	return is_instance_valid(node) and node.is_inside_tree() and not node.is_queued_for_deletion()


## Only a place chat must keep fitting. A passing event can expire mid-joke.
func _still_here(m: Dictionary) -> bool:
	if m.has("weather"):
		return _weather_here(m)
	if m.has("when"):
		for condition: String in m["when"]:
			if condition.begins_with("near_"):
				return fits(m)
	return true


## A local chat stays on its own planet. The earlier Verdance moments
## carry their planet as a tag. Neither should hold up a repeat elsewhere.
func _here(m: Dictionary) -> bool:
	if m.has("planet"):
		return str(m["planet"]) == PlanetCfg.current_or("verdance")
	return "verdance" not in m.get("when", []) or tag("verdance")


func fits(m: Dictionary) -> bool:
	if not _here(m):
		return false
	for t: Variant in m.get("when", []):
		var s := str(t)
		if tag(s.trim_prefix("!")) == s.begins_with("!"):
			return false
	return true


## The next moment, or {}: one about something that just happened goes first. `due`: the long gap is
## over, so anything may play.
func pick(due: bool) -> Dictionary:
	var seen: Array = st()["seen"]
	var first: bool = int(st()["heard"]) == 0
	var pool: Array = []
	var local: Array = []
	var react: Array = []
	var left: int = 0
	for m: Dictionary in moments():
		var again: bool = not m.get("react", false)
		if m["id"] in seen or m.get("aside", false) or not _here(m):
			continue
		left += 1 if again else 0
		if first and not m.get("first", false):
			continue
		if fits(m):
			if not again:
				react.append(m)
			elif m.has("planet"):
				local.append(m)
			else:
				pool.append(m)
	if left == 0:  # keep the last chat, one-off reactions and other worlds' history
		st()["seen"] = seen.filter(func(id: String) -> bool:
			var old: Dictionary = _by_id(id)
			return id == seen[-1] or bool(old.get("react", false)) or not _here(old))
	if not react.is_empty():
		return react[rng.randi() % react.size()]
	if pool.is_empty():  # the original chats get first pick
		pool = local
	return pool[rng.randi() % pool.size()] if due and not pool.is_empty() else {}


static func _by_id(id: String) -> Dictionary:
	for m: Dictionary in moments():
		if m["id"] == id:
			return m
	return {}


# --- When ---------------------------------------------------------------------------------------

## Play is free: no screen, film, flight, event, story step or lesson has the player.
func play_free() -> bool:
	return Settings.companion_chats and Settings.subtitles_enabled and hands_free()


## The same without the chat settings: a small thing may happen in the street (StreetWakes).
func scene_free() -> bool:
	return hands_free() and not Surprises.holds(world)


## The same, whether or not the player wants to read small talk (story/odd_finds.gd).
func hands_free() -> bool:
	if InputGuard.away or world == null or Loader.active:
		return false
	var lumi := _lumi()
	if lumi == null or lumi.cine_hold or not lumi.is_visible_in_tree() or lumi.thermal.needs_gauge():
		return false
	if (world.has_method("any_screen_open") and world.any_screen_open()) or world.get("launching") == true or world.get("building") == true:
		return false
	var sites := OrbitSites.of(world)
	if sites and sites.hop and sites.hop.flying:
		return false
	var events := world.get("events") as WorldEvents
	if events and (not events.active.is_empty() or events._quiet_step()):
		return false
	var tutorial := world.get("tutorial") as Tutorial
	if tutorial and not tutorial.done() and not _aside:  # an aside stands beside the lesson and never holds it up
		return false
	var wren := world.get("wren") as Wren
	if wren and wren.queued() > 0:
		return false
	var juno := GlimDirector.of(world)
	if juno and (juno._moment or (juno.panel and juno.panel.is_open)):
		return false
	return not Subtitles.scene_up() and not Surprises.holds(world, _by if is_instance_valid(_by) else null)


## Weather belongs to the sky in front of Lumi. Don't queue a line for later,
## or let it turn up in the ordinary draw after the sky has cleared.
func _weather_moment() -> Dictionary:
	var air := PlanetWeather.of(world)
	if not air or air.spell.is_empty() or air.strength < 0.5:
		return {}
	var id := "weather/%s/%s" % [air.planet, air.spell]
	var heard: Variant = st().get("weather")
	if heard is Dictionary and heard.has(id):
		return {}
	var line: Dictionary = cfg().get("weather", {}).get(air.planet, {}).get(air.spell, {})
	if line.is_empty():
		return {}  # includes the sandstorm borrowed by the race
	return {"id": id, "planet": air.planet, "weather": air.spell, "beats": [line], "aside": true}


func _weather_here(m: Dictionary) -> bool:
	var air := PlanetWeather.of(world)
	if not air or not _here(m) or air.planet != m["planet"] or air.spell != m["weather"]:
		return false
	if air.strength < 0.5 or (air.left <= 0.0 and air._held < 0.0) or not air._lent.is_empty():
		return false
	if Subtitles.race_holds or Subtitles.film_holds_toasts or Races.on_screen(world) or StoryScene.taken(world):
		return false
	var juno: bool = m["beats"][0].has("juno")
	if juno and not tag("juno"):
		return false
	var speaker: Node3D = _juno() if juno else _lumi()
	if not _live(speaker) or not speaker.is_visible_in_tree():
		return false
	var camera := speaker.get_viewport().get_camera_3d()
	var height := ThoughtBubble.JUNO_HEAD_M if juno else ThoughtBubble.LUMI_HEAD_M
	var anchor := speaker.global_position + speaker.global_basis.y.normalized() * height
	return camera != null and not camera.is_position_behind(anchor)


func _process(delta: float) -> void:
	# Keep the current beat. Advancing or cutting it here could mark it heard.
	if InputGuard.away:
		_quiet = 0.0
		return
	_watch()
	if not playing.is_empty():
		_play(delta)
		return
	_wait -= delta
	if _wait > 0.0:
		return
	var dt: float = TICK_S - _wait
	_wait = TICK_S
	if world == null or Loader.active:
		return
	var s := st()
	s["t"] = float(s["t"]) + dt
	if DevHooks.has("banter") and world.get("tutorial") is Tutorial and not (world.get("tutorial") as Tutorial).done():
		(world.get("tutorial") as Tutorial).skip()
	var bar := Subtitles.current
	_quiet = _quiet + dt if is_instance_valid(bar) and bar.story_toast_ready() and play_free() else 0.0
	if DevHooks.has("banter"):
		if play_free() and is_instance_valid(bar) and not bar.needs_bar():
			play(_by_id(DevHooks.get_s("banter", "")))
		return
	if _quiet < float(cfg().get("quiet_s", 4.0)):
		return
	var weather := _weather_moment()
	if not weather.is_empty():
		play(weather)
		if not playing.is_empty():
			return
	var due: bool = float(s["t"]) >= float(s["next"])
	# Something that just happened does not have to wait out the whole gap.
	var soon: bool = int(s["heard"]) > 0 and float(s["t"]) >= float(s.get("last", 0.0)) + float(cfg().get("react_gap_s", 360.0))
	if due or soon:
		play(pick(due))


## Things nobody signals: a run of hops, and stepping out of a flight.
func _watch() -> void:
	var lumi := _lumi()
	if lumi == null or lumi.model == null:
		return
	if lumi.model.air and not _in_air:
		_hop_n += 1
		if _hop_n >= HOPS:
			_hop_n = 0
			note("hops", FRESH["hops"])
	_in_air = lumi.model.air
	if lumi._idle_time > 2.0 or lumi._scoop_busy > 0.0:
		_hop_n = 0
	var sites := OrbitSites.of(world)
	var flying: bool = sites != null and sites.hop != null and sites.hop.flying
	if _flying and not flying:
		note("landed")
	_flying = flying


# --- On screen ----------------------------------------------------------------------------------

func play(m: Dictionary) -> void:
	if m.is_empty() or not _still_here(m):
		return
	playing = m
	print("[banter] %s at %.0f s" % [m["id"], float(st()["t"])])
	beat = -1
	Subtitles.chat_up = not _aside
	_next_beat()


## One thought about what has just happened in front of Lumi, even during the restart lesson. It plays
## once a game, only while nothing is on the message bar nor due within ASIDE_S, and ends the moment
## something comes up there: it holds back no notice. It leaves the clock of the other moments alone.
func at_once(id: String) -> bool:
	var m := _by_id(id)
	if m.is_empty() or not playing.is_empty() or id in (st()["seen"] as Array):
		return false
	_aside = true
	if play_free() and _bar_free(ASIDE_S):
		(st()["seen"] as Array).append(id)
		play(m)
	else:
		_aside = false
	return _aside


## Nothing is up, and what waits in line stays there for `secs` more by the bar's own pace.
func _bar_free(secs: float) -> bool:
	var bar := Subtitles.current
	if not is_instance_valid(bar) or not bar._cur.is_empty():
		return false
	return bar._queue.is_empty() or Subtitles.pace_wait(bar._queue[0], bar._starts, bar._last_hint, bar._clock) >= secs
## One thought of Lumi's about something odd in his hands (story/odd_finds.gd, story/odd_bales.gd). It is no
## small talk: nothing is ticked off, the next chat only waits a little. False: not now.
## `then`: the beats after it, {"lumi": text} or {"juno": text}.
func say(line: String, then: Array = []) -> bool:
	var bar := Subtitles.current
	if not playing.is_empty() or not play_free() or not is_instance_valid(bar) or bar.needs_bar():
		return false
	play({"id": "odd", "guest": true, "beats": [{"lumi": line}] + then})
	return true


## This moment has had its day (a later joke builds on it).
static func mark_seen(id: String) -> void:
	var seen: Array = st()["seen"]
	if not id in seen:
		seen.push_front(id)


## One line of theirs about something in the world (StreetWakes): {id, beats}. False while anybody
## speaks or play is not free. It counts as talk, so the next chat keeps its distance, but not as heard.
func aside(m: Dictionary) -> bool:
	var bar := Subtitles.current
	if not playing.is_empty() or not is_instance_valid(bar) or not bar.story_toast_ready() or not play_free():
		return false
	play(m.merged({"aside": true}))
	return true


## A line of a surprise's own while it is on (systems/marks/surprises.gd): {id, beats}. No small talk either:
## nothing is ticked off, the next chat only waits a little. False: not now, or nobody there to say it.
func line_of(by: Node, m: Dictionary) -> bool:
	var bar := Subtitles.current
	if not playing.is_empty() or not is_instance_valid(bar) or bar.needs_bar():
		return false
	_by = by
	if not play_free():
		_by = null
		return false
	play(m.merged({"guest": true}))
	return not playing.is_empty()


func _next_beat() -> void:
	beat += 1
	_shown = 0.0
	var b: Dictionary = playing["beats"][beat]
	var who: String = b.keys()[0]
	var text: String = tr(str(b[who]))
	var speaker: Node3D = _juno() if who == "juno" else _lumi()
	if speaker == null:
		stop()
		return
	_left = read_s(text) * Settings.subtitle_hold
	bubble.show_line(text, who, speaker)
	SaidLately.add(text, who)
	if who == "juno":
		Audio.play("speech", 1.78 * rng.randf_range(0.95, 1.05), Subtitles.CHIRP_DB, 0.0)
		if beat == (playing["beats"] as Array).size() - 1:
			_juno().celebrate(1.5)


## The bar's reading speed. "And?" may be quicker than the bar's shortest line: it is half the joke.
static func read_s(text: String) -> float:
	var s: float = Subtitles.duration_for(text)
	if s <= Subtitles.MIN_S:
		var cjk := not text.is_empty() and text.unicode_at(0) >= 0x2E80
		var per_char := Subtitles.MS_PER_CHAR_CJK if cjk else Subtitles.MS_PER_CHAR
		s = maxf(1.9, text.length() * per_char + Subtitles.BASE_S)
	return Subtitles.reading_time(text.length(), s, ThoughtBubble.FADE_S)


func _play(delta: float) -> void:
	st()["t"] = float(st()["t"]) + delta
	var bar := Subtitles.current
	if not _still_here(playing) or not play_free() or not is_instance_valid(bar) or (not _bar_free(0.0) if _aside else bar.needs_bar()):
		stop()
		return
	# A save during the thought already remembers it. An interruption before
	# HEARD_S leaves another chance while that same weather is visible.
	if playing.has("weather") and _shown < HEARD_S and _shown + delta >= HEARD_S:
		var s := st()
		if not s.get("weather") is Dictionary:
			s["weather"] = {}
		s["weather"][playing["id"]] = true
	_shown += delta
	_left -= delta
	if _left > 0.0:
		return
	if beat + 1 < (playing["beats"] as Array).size():
		_next_beat()
	else:
		stop()


## Ends the chat. Cut off before the punchline it may come back later, once.
func stop() -> void:
	Subtitles.chat_up = false
	_by = null
	if is_instance_valid(bubble):
		bubble.hide_line()
	if playing.is_empty():
		return
	if _aside:
		_aside = false
		playing = {}
		return
	var id: String = playing["id"]
	var s := st()
	if playing.has("guest"):
		var soon: float = float(s["t"]) + float(cfg().get("retry_s", 90.0))
		s["next"] = maxf(float(s["next"]), soon)
		s["last"] = maxf(float(s.get("last", 0.0)), soon - float(cfg().get("react_gap_s", 360.0)))
		playing = {}
		_quiet = 0.0
		return
	var told: bool = beat == (playing["beats"] as Array).size() - 1 and _shown >= HEARD_S
	var by_the_way: bool = playing.has("aside")
	playing = {}
	_quiet = 0.0
	if by_the_way:
		s["last"] = maxf(float(s.get("last", 0.0)), float(s["t"]) - float(cfg().get("react_gap_s", 360.0)) + float(cfg().get("retry_s", 90.0)))
		s["next"] = maxf(float(s["next"]), float(s["t"]) + float(cfg().get("retry_s", 90.0)))
		return
	if told or _cut_id == id:
		if not id in (s["seen"] as Array):
			(s["seen"] as Array).append(id)
		s["heard"] = int(s["heard"]) + 1
		s["last"] = s["t"]
		var gap: Array = cfg().get("gap_s", [480.0, 900.0])
		s["next"] = float(s["t"]) + rng.randf_range(float(gap[0]), float(gap[1]))
		_cut_id = ""
	else:
		_cut_id = id
		s["next"] = float(s["t"]) + float(cfg().get("retry_s", 90.0))
		s["last"] = float(s["t"]) - float(cfg().get("react_gap_s", 360.0)) + float(cfg().get("retry_s", 90.0))


func _lumi() -> Patch:
	return world.get("patch") as Patch if world else null


func _juno() -> GlimBot:
	var d := GlimDirector.of(world)
	return d.bot if d and is_instance_valid(d.bot) and not d.bot.broken else null
