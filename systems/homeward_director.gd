class_name HomewardDirector
extends Node
## [home] Wires Homeward (systems/homeward.gd) into a district: measures the current planet's
## restoration every few seconds (stored in the profile), plays the planet beats (arrival memo,
## half-way intercept, restored: relic + Heirloom pick + WREN), dresses a fixed planet (its env
## script and sound theme when those helpers are merged), keeps the interplanetary rocket tier,
## builds the Homeward launch complex and the last-seed bed at Verdance's Cradle Returns, and
## routes the rocket's interplanetary flights (automation/rocket.gd calls start_flight / travel).
## Attached by systems/late_director.gd. Dev hooks:
##   --open=system            open the solar-system map
##   --planet-start=ochre     start fresh on a campaign planet by ID (CradleMode.boot)
##   --planet-restore[=S]     fast-forward: this planet restored S seconds in (default 3)
##   --look-back[=S]          this planet's look back (story/finish/look_back.gd) S seconds in (default 3)
##   --system-done            every planet restored, all relics, Mk VI drive (the ending is next)
##   --drive=N                set the interplanetary drive tier (5, 6, 7)
##   --cradle-answered        skip "The Cradle Answers" (as if it had played)
##   --cradle-answers[=S]     play "The Cradle Answers" S seconds in
##   --homecoming[=S]         play the Homecoming ending S seconds in (no rocket launch needed)
##   --home-ready             Mk VII built and the last seed planted (launch home from the map)
##   --home-sample            shots: Verdance and Ochre restored, Tidewell half, Mk VI
##   --system-zoom=K          with --open=system: glide in to planet K (--system-zoom-at=S)
##   --home-shots=T1,T2,..    screenshots of the Homeward cinematics at cinematic time T (game seconds),
##                            saved as screenshots/<--home-shot-name>_<i>.png; quits after the last
##   --fly-planet=N[,S]       launch the rocket to system planet N after S seconds (no checks)

const CHECK_S: float = 3.0
const RENEWAL_VOICE_DUE := "verdance_lights_voice_pending"
const OCHRE_VOICE_DUE := "ochre_return_voice_pending"
const ARRIVAL_DUE := {"ochre": OCHRE_VOICE_DUE, "verdance": "verdance_return_voice_pending"}
const OrbitEmblem := preload("res://ui/orbit_emblem.gd")
const BED_OFFSET := Vector3(10.5, 0.0, 4.5)  # [ship] clear of the Mk VII landing pad (radius ~8.7)

## Keep the north-south lane open, clear of the ship hull and its disembark spot.
const YARD_BED_OFFSET := Vector3(-2.5, 0.0, 8.0)

var world: Node
var map: SystemMap
var _t: float = 0.0
var _bed: Node3D
var _complex: Node3D
var _queue: Array[String] = []
var _busy: bool = false
## [planet-hooks] The planet whose finish moment is playing (-1: none), and the longest it may take.
var _finishing: int = -1
var _moment: Node
const FINISH_MAX_S: float = 60.0
const FILM_READY_PCT: float = 0.95  # the shaders and the unseen set take an old Mac up to 2.5 minutes
## The planet whose look back is up (-1: none).
var _looking: int = -1
var finish_max_s: float = FINISH_MAX_S  # tests shorten it
## WREN explains the slower crews of a later planet once they are down to this share of their speed.
const LATE_TOLD: float = 0.85
var _opening_letter := false
var _letters: Array[Dictionary] = []
var _letter_age := 0.0
var _welcoming := ""
var _arrival_notice := ""
var tbc: ToBeContinued  # [end] the end card (ui/to_be_continued.gd)


static func attach(slice: Node) -> HomewardDirector:
	var d := HomewardDirector.new()
	d.name = "HomewardDirector"
	d.world = slice
	slice.add_child(d)
	d._setup()
	d._watch_departure()
	return d


static func of(slice: Node) -> HomewardDirector:
	return slice.get_node_or_null("HomewardDirector") as HomewardDirector if slice else null


func _setup() -> void:
	map = SystemMap.shared(world)  # [v5text] on the round game the orbit set-up already made it
	var g: Variant = world.get("globe")
	if g is GlobeView:
		(g as GlobeView).open_system = func() -> void: map.open_map(true)
	_dev_hooks()
	tbc = ToBeContinued.new()  # [v7play]
	tbc.name = "ToBeContinued"
	add_child(tbc)
	# [v9c] Lumi's input is off while the card is up and comes back through the modal close, so the
	# key that closes the card can't also act in the world (E by the rocket opened its list at once).
	tbc.opened.connect(func() -> void:
		var orb: Variant = world.get("orbit") if world else null
		if orb is SliceOrbit:
			(orb as SliceOrbit).set_input(false))
	tbc.closed.connect(func() -> void:
		var orb: Variant = world.get("orbit") if world else null
		if orb is SliceOrbit and not (orb as SliceOrbit).overlay_open() and not (orb as SliceOrbit).any_modal_open():
			(orb as SliceOrbit).on_modal_closed())
	if DevHooks.get_s("open", "") == "tbc":  # dev: --open=tbc shows the card
		tbc.open_card.call_deferred()
	# Saves from before Homeward that already reached the Cradle: the answer counts as heard.
	if not Homeward.answered() and Homeward.current_planet() == 0 and GameState.flags.get("cradle_returned", false) \
			and (GameState.flags.get("bloom_finale_seen", false) or GameState.flags.get("cradle_answered", false)):
		Homeward.state()["answered"] = true
		GameState.flags["cradle_answered"] = true
		Homeward.save()
	# Fresh and migrated starts can reach the director without a game_loaded signal.
	CradleMode.restore_rocket()
	Homeward.mirror_stats()
	# The loader captured the first-flight stamp before this scene existed.
	GameState.flags.erase("home_first_orbit")
	_restore_records()
	_dress_planet.call_deferred()
	_build_home_site.call_deferred()
	_restore_arrival()
	if DevHooks.get_s("open", "") == "system":
		_dev_open_map.call_deferred()


func _restore_arrival() -> void:
	if GameState.flags.has("home_arrived_planet"):
		var k: int = int(GameState.flags["home_arrived_planet"])
		GameState.flags.erase("home_arrived_planet")
		_schedule_arrival(k)
	elif ARRIVAL_DUE.has(_pid()) and Homeward.beat_done(ARRIVAL_DUE[_pid()]):
		_arrival_beat.call_deferred(Homeward.current_planet())
	elif Homeward.current_planet() > 0 and (not Homeward.beat_done("%s_arrive" % _pid()) \
			or SignalTower.tier() > 0 and not Homeward.beat_done("%s_arc_arrive" % _pid())):
		get_tree().create_timer(8.0, false).timeout.connect(func() -> void: _arrival_beat(Homeward.current_planet()))


## Deferred from _setup (--open=system) as a method: the engine drops it if this node is freed first (tests/test_deferred_calls.gd).
func _dev_open_map() -> void:
	map.open_map()
	if DevHooks.has("system-zoom"):  # dev: --system-zoom=K glides in to planet K
		get_tree().create_timer(DevHooks.get_f("system-zoom-at", 2.0), true, false, true).timeout.connect(func() -> void:
			map._select(int(DevHooks.get_f("system-zoom", 1.0)), true))


func _pid(k: int = -1) -> String:
	return str(Homeward.planet_def(Homeward.current_planet() if k < 0 else k).get("id", ""))


func _dev_hooks() -> void:
	var s: Dictionary = Homeward.state()
	if DevHooks.has("cradle-answered"):
		s["answered"] = true
		GameState.flags["cradle_answered"] = true
	if DevHooks.has("drive"):
		s["drive"] = int(DevHooks.get_f("drive", 5.0))
	if DevHooks.has("system-done"):
		for k: int in Homeward.planets().size():
			(s["pct"] as Dictionary)[str(Homeward.planet_def(k)["id"])] = 1.0
			var rid: String = str(Homeward.planet_def(k).get("relic", ""))
			if rid != "" and not (rid in Homeward.relics()):
				Homeward.relics().append(rid)
		s["answered"] = true
		GameState.flags["cradle_answered"] = true
		s["drive"] = maxi(int(s.get("drive", 0)), 6)
	if DevHooks.has("home-sample"):  # shots: a campaign under way (Verdance and Ochre done, Tidewell half)
		s["answered"] = true
		GameState.flags["cradle_answered"] = true
		s["drive"] = maxi(int(s.get("drive", 0)), 6)
		for kv: Array in [["verdance", 1.0], ["ochre", 1.0], ["tidewell", 0.55], ["rime", 0.12]]:
			(s["pct"] as Dictionary)[kv[0]] = kv[1]
		for rid: String in ["ochre_glass"]:
			if not (rid in Homeward.relics()):
				Homeward.relics().append(rid)
		if Homeward.world_of(3) < 0:
			for k: int in [1, 2, 3]:
				Homeward.make_planet_world(k)
		CradleMode.profile["current"] = 0
		Homeward.mirror_stats()
	if DevHooks.has("home-pct"):  # [sysmap2] dev: --home-pct=verdance:1,ochre:0.3 sets planet restoration
		for kv: String in DevHooks.get_s("home-pct", "").split(","):
			var parts: PackedStringArray = kv.split(":")
			if parts.size() == 2 and Homeward.planet_index(parts[0]) >= 0:
				(s["pct"] as Dictionary)[parts[0]] = clampf(float(parts[1]), 0.0, 1.0)
	if DevHooks.has("home-ready"):
		s["drive"] = 7
		GameState.flags["home_last_seed"] = true
	if DevHooks.has("planet-restore"):
		get_tree().create_timer(DevHooks.get_f("planet-restore", 3.0), false).timeout.connect(func() -> void:
			var k: int = Homeward.current_planet()
			if k >= 0:
				(Homeward.state()["pct"] as Dictionary)[_pid()] = 0.999
				_on_restored(Homeward.store_current(1.0)))
	if DevHooks.has("look-back"):
		get_tree().create_timer(DevHooks.get_f("look-back", 3.0), false).timeout.connect(func() -> void:
			LookBack.play(world, Homeward.current_planet()))
	if DevHooks.has("cradle-answers"):
		get_tree().create_timer(DevHooks.get_f("cradle-answers", 3.0), false).timeout.connect(func() -> void:
			var c := CradleAnswers.new()
			c.world = world
			world.add_child(c)
			c.play())
	if DevHooks.has("fly-planet") and not GameState.flags.get("home_dev_flown", false):  # dev: --fly-planet=N[,S]
		var spec: PackedStringArray = DevHooks.get_s("fly-planet", "1").split(",")
		get_tree().create_timer(float(spec[1]) if spec.size() > 1 else 4.0, false).timeout.connect(func() -> void:
			GameState.flags["home_dev_flown"] = true
			_launch(world, Homeward.PLANET_BASE - int(spec[0])))
	if DevHooks.has("homecoming"):
		get_tree().create_timer(DevHooks.get_f("homecoming", 3.0), false).timeout.connect(func() -> void:
			Homecoming.play_now(world))


# --- Planet look and sound -----------------------------------------------------------------

func _dress_planet() -> void:
	var k: int = Homeward.current_planet()
	if k < 0:
		return
	var id: String = _pid()
	if PlanetCfg.current != "" and PlanetCfg.current != id:  # [v7planet] the globe is another planet (--orbit-planet): its sound, no campaign env
		Audio.call("set_planet_theme", PlanetCfg.current)
		return
	if Audio.has_method("set_planet_theme"):
		Audio.call("set_planet_theme", id)
	if k == 0 or world.get("field") == null:
		return
	var path: String = "res://planet/planets/%s/env.gd" % id
	var reg: Dictionary = registry_entry(id)  # data/planets.json (the planet art helpers), if merged
	if reg.has("env"):
		path = str(reg["env"])
	if ResourceLoader.exists(path):
		var scr: GDScript = load(path) as GDScript
		if scr:
			if world.has_meta("planet_env_applied"):  # [main] WorldLookView may have run it already
				return
			world.set_meta("planet_env_applied", true)
			scr.call("apply", world, world.field, Frontiers.def(Frontiers.world_kind(world)))  # [main] envs take the kind def (Dictionary), not its id
			print("[home] planet env %s applied" % path)


## A planet's own block of the planet data ({} for an unknown id).
static func registry_entry(id: String) -> Dictionary:
	var e: Variant = PlanetFiles.planets().get(id, {})
	return e if e is Dictionary else {}


# --- Restoration -----------------------------------------------------------------------------

## [v6pace] Owner note 58: the moment the way onward opens (the planet's leave gate, Homeward
## .system_open), WREN says the planet's own line first (planets[k].leave.toast in the data), as
## part of v6story's exit beat, so it is said once.
func _leave_line(k: int = -1) -> void:
	if k < 0:
		k = Homeward.current_planet()
	var lv: Variant = Homeward.leave_def(k)
	print("[home] leave gate open on %s at %.1f min" % [str(Homeward.planet_def(k).get("id", "")), float(GameState.stats.get("time_played", 0.0)) / 60.0])
	if not (lv is Dictionary) or str((lv as Dictionary).get("toast", "")) == "":
		return
	var line: String = tr(str((lv as Dictionary)["toast"]))
	var wv: Variant = world.get("wren") if world else null
	var w: Wren = wv as Wren if wv is Wren else null
	if w != null and w.awake():
		w.speak(line, w.stage(), true)
	else:
		EventBus.toast.emit(line, "story")

## [away] Measure the planet % on the next frame (landing: the crews' away work just cleaned cells).
func check_soon() -> void:
	_t = CHECK_S


var _watch: SiteManager
var _seen_revision := -1
var _seen_cells := 0


func _watch_departure() -> void:
	var sites := OrbitSites.of(world)
	if sites and sites.sm and not sites.sm.before_footprints.is_connected(_check_departure):
		_watch = sites.sm
		_watch.before_footprints.connect(_check_departure)


## Keep the periodic survey for regular progress. Only run an early
## checkpoint when the live globe first reaches its departure threshold.
func _check_departure() -> void:
	if not is_instance_valid(_watch) or not _watch.cells or world.get("launching") == true:
		return
	var cells := _watch.cells
	if _seen_revision == cells.survey_revision and _seen_cells == cells.get_instance_id():
		return
	_seen_revision = cells.survey_revision
	_seen_cells = cells.get_instance_id()
	var k := Homeward.current_planet()
	if k < 0 or _watch.planet_id != _pid(k):
		return
	var need := Homeward.leave_pct(k)
	if need <= 0.0 or Homeward.stored_pct(k) >= need - Homeward.SHARE_EPS:
		return
	var counts := _watch.live_counts()
	if counts.y > 0 and counts.x >= ceili(counts.y * need - 1e-9):
		record_survey(float(counts.x) / counts.y)


func _process(delta: float) -> void:
	if not _letters.is_empty():
		_turn_letter(delta)
	_check_departure()
	_t += delta
	if _t < CHECK_S:
		return
	_t = 0.0
	# Crews can still move in the departing scene, after its last save.
	# Only their work up to the boarding checkpoint belongs to this slot.
	if world and world.get("launching") == true:
		return
	_mark_leave_story(Homeward.current_planet())
	record_survey(Homeward.measure_current())
	if _film_near(Homeward.current_planet()) and not ShaderPreheat.film_begun(_pid()):
		ShaderPreheat.film(_pid())


## Nearly clean, and its film has not played: time to get it ready.
func _film_near(k: int) -> bool:
	return k >= 0 and not Loader.active and Homeward.stored_pct(k) >= FILM_READY_PCT and not Homeward.ends_here() \
		and not Homeward.beat_done(_finish_seen(k)) and ShaderPreheat.film_pending(_pid(k))


## The card has come to the step this planet's way onward belongs to (Homeward.leave_story_told).
func _mark_leave_story(k: int) -> void:
	if k < 1 or Homeward.leave_story_told(k):
		return
	var card: Objectives = world.get("objectives") as Objectives if world else null
	if card == null:
		return
	var step := str(Homeward.leave_def(k)["story"])
	for i: int in card.chain.size():
		if str(card.chain[i]["id"]) == step:
			if card.step >= i:
				Homeward.mark_beat(Homeward.leave_story_beat(k))
			return


func record_survey(share: float) -> void:
	if Homeward.current_planet() < 0:
		return
	var before: float = Homeward.stored_pct(Homeward.current_planet())
	var got: Array[int] = Homeward.store_current(share)
	var now: float = Homeward.stored_pct(Homeward.current_planet())
	var limit := FreePlay.limit_line(Homeward.current_planet())  # [last-tenth] the count has stopped: say why
	if limit != "":
		EventBus.toast.emit(limit, "story")
	var looks := ShipStyle.opened_line(Homeward.current_planet(), before, now)
	if looks != "":
		EventBus.toast.emit(looks, "story")
	if Audio.has_method("set_restoration"):
		Audio.call("set_restoration", now)
	var chart: float = float(Homeward.cfg().get("chart_at", 0.5))
	if Homeward.current_planet() > 0 and before < chart and now >= chart:
		_queue.append("half")
		Homeward.mark_beat(_half_due(Homeward.current_planet()))  # the survey is saved already: owed until it is told
	# [v6story] The exit beat: the way onward has just opened (whatever the gate is).
	# [v7arc] Any planet (data/story_arc.json): its fuel and power go into the home meters here.
	var k: int = Homeward.current_planet()
	if Homeward.ends_here():  # [end] the game ends here: no exit beat, no way onward
		_on_restored(got)
		ending_tick()
		return
	# An old best of 100% can predate the Wend letter. It cannot cross
	# the threshold again. Require the whole active survey and tools,
	# since a closed release could reach that best without them.
	if k == 0 and before >= 1.0 and share >= 1.0 and not Homeward.beat_done(Homeward.GREEN_LOG) \
			and not Homeward.beat_done(Homeward.GREEN_SHOWN) and Homeward.cap_for(0) >= 1.0:
		var sites := OrbitSites.of(world)
		if sites and sites.sm and sites.sm.planet_id == "verdance" and sites.sm.planet_fraction() >= 1.0:
			Homeward.mark_beat(Homeward.GREEN_LOG)
			_restore_records()
	# Older saves: already past the first planet's exit. [v7play] A drive built with the six stations
	# awake is not "past": the beat is still owed (the drive could be bought in the seconds before
	# this check, e.g. right after a reload), so it is spoken, not marked silently.
	var past: bool = k == 0 and not Homeward.first_repair_route() and (Homeward.answered() or (Homeward.drive() >= 5 and not StoryArc.leave_open(0)))
	# [O063] Once the next planet has been visited the news is stale: credit the meters silently.
	var stale: bool = k > 0 and k + 1 < Homeward.planets().size() and Homeward.world_of(k + 1) >= 0
	if not ("exit" in _queue) and not Homeward.beat_done(StoryArc.exit_beat(k)) and (past or StoryArc.leave_open(k)):
		if past or stale:
			Homeward.mark_beat(StoryArc.exit_beat(k))
		else:
			_queue.append("exit")
	_owed_exits(k)
	_late_word(k, now)
	_on_restored(got)
	_pump()


## Where a planet's robots slow down in Lumi's sight too (SphereCrew.late_pace_at "pace"), WREN says why,
## once per planet and after the way onward, so nobody takes it for a fault.
func _late_word(k: int, clean: float) -> void:
	if k <= 0 or clean > 0.9 or "late" in _queue or Homeward.beat_done("%s_late" % _pid(k)):
		return
	if SphereCrew.late_pace_at(_pid(k), clean, "pace") < LATE_TOLD and SignalTower.tier() > 0:
		_queue.append("late")


## [O063] A later planet's way onward can open while Lumi is elsewhere: its crews' away work
## crosses the gate, or the beat was queued at boarding and died with the scene. Rime is then
## charted and launchable, so say the chart (and add the meters) at the next quiet moment wherever
## Lumi is. Once the planet after it has been visited the news is stale: credit it silently.
func _owed_exits(here: int) -> void:
	for j: int in range(1, Homeward.planets().size()):
		var key: String = "exit:%d" % j
		if j == here or Homeward.world_of(j) < 0 or Homeward.beat_done(StoryArc.exit_beat(j)) or key in _queue:
			continue
		if Homeward.leave_pct(j) <= 0.0 or not StoryArc.leave_open(j):
			continue
		if j + 1 < Homeward.planets().size() and Homeward.world_of(j + 1) >= 0:
			Homeward.mark_beat(StoryArc.exit_beat(j))
		else:
			_queue.append(key)


# --- [end] The ending ------------------------------------------------------------------------
# Owner, 8 Dec: the game is this one planet. While the next planet is closed (Homeward.ends_here)
# the planet's leave gate (Verdance: six stations awake) does not open a way onward. It calls the
# Cradle home, in three steps, each waiting for a quiet moment (nothing modal, nobody speaking):
#   1. WREN says closed.home_line once (flags.ending_called) and the objective card shows
#      closed.home_step with the beam on the home base (story/objectives.gd ending_step).
#   2. With Lumi at the home base, on foot: the ending film (story/verdance_ending.gd, the Cradle
#      comes home). It sets flags.verdance_ending_seen only when it has played through (or was
#      skipped to its end), so a quit replays it. It ends on its own title and credits: no card.
#   3. After it: free play. Only a save that saw the old finale (flags.bloom_finale_seen without
#      the film) gets the line and then the end card (ui/to_be_continued.gd), wherever Lumi is.
# Every save lands here the same way: the gate open and the card not yet closed means the ending
# is owed, whatever the save did before (an old drive, the old exit beat, the old card).

## Lumi counts as home within this many metres of the home base's beam spot.
const HOME_R: float = 14.0


## Where the "Go home" beam stands: the home base's signal tower, else its workbench. Null when
## neither is there yet.
static func ending_spot(w: Node) -> Variant:
	if w == null:
		return null
	var tower: Node3D = w.get_node_or_null("SignalTower") as Node3D
	if tower != null:
		return tower.global_position
	return w.call("bench_pos") if w.has_method("bench_pos") else null


## Lumi stands at the home base (hub 0), on foot, near the beam spot.
static func at_home(w: Node) -> bool:
	var os_: OrbitSites = OrbitSites.of(w) if w else null
	if os_ == null or os_.purpose == null or os_.purpose.site != 0 or (os_.hop and os_.hop.flying):
		return false
	var p: Node3D = w.get("patch") as Node3D
	var spot: Variant = ending_spot(w)
	return p != null and spot is Vector3 and OrbitUp.ground_dist(p.global_position, spot) <= HOME_R


## Nothing is on screen or being said, so a story moment can start.
func _calm() -> bool:
	if tbc == null or tbc.is_open or _busy or not _queue.is_empty() or not _quiet() or BloomFinale.wrapping_up:
		return false
	var wr: Wren = world.get("wren") as Wren
	if wr != null and wr.queued() > 0:
		return false
	var subs: Subtitles = Subtitles.current
	return not (subs and is_instance_valid(subs) and subs.is_busy())


## One step of the ending per call (every CHECK_S). Returns what it did: "" (nothing), "call",
## "finale" or "card" (the walks and tests read it).
func ending_tick() -> String:
	if not Homeward.ending_open() or not _calm():
		return ""
	if not GameState.flags.get("ending_called", false):
		GameState.flags["ending_called"] = true
		var line: String = str(Homeward.closed_cfg().get("home_line", ""))
		if line != "":
			StoryArc.speak(world, [tr(line)] as Array[String])
		print("[end] the stations call the Cradle home at %.1f min" % (float(GameState.stats.get("time_played", 0.0)) / 60.0))
		return "call"
	# The one ending film (story/verdance_ending.gd: the Cradle comes home; it ends on its own title
	# and credits, so no end card follows it). Seen: the ending is behind us, the card counts as closed.
	if VerdanceEnding.seen():
		GameState.flags["bloom_finale_seen"] = true
		GameState.flags[ToBeContinued.seen_flag()] = true
		return "seen"
	if GameState.flags.get("bloom_finale_seen", false):  # a save that saw the old finale: the card, once
		return "card" if maybe_show_tbc() else ""
	if not at_home(world):
		return ""
	return "film" if VerdanceEnding.play(world) != null else ""


## [end] The end card: the ending is on offer, the finale has played and nothing else is on screen
## or being spoken. Once per save; a quit before it shows it on the next load.
func maybe_show_tbc() -> bool:
	if not Homeward.ending_open() or not GameState.flags.get("bloom_finale_seen", false) or not _calm():
		return false
	# The map (M) and the rocket's list don't pause the game (not in _quiet): the card waited for
	# nothing and came up over them, and the key that closed it gave Lumi's controls back under the
	# still open screen (tests/test_end_card_overlay.gd).
	var orb: Variant = world.get("orbit") if world else null
	if orb is SliceOrbit and (orb as SliceOrbit).overlay_open():
		return false
	tbc.open_card()
	return true


## Each planet keeps its own Codex. Restore documents from their recorded
## beats even when the pilot left before the next world checkpoint.
func _restore_records() -> void:
	for id: String in Homeward.cfg().get("docs", {}):
		if Homeward.beat_done(id):
			Codex.unlock("homeward:" + id)
	# A map or a flight can hold the reading until after the scene exits.
	# Credit only the stored survey milestones. Keep the voice, rewards and
	# arrival records separate from reading a recovered letter.
	var chart := float(Homeward.cfg().get("chart_at", 0.5))
	for k: int in range(1, Homeward.planets().size()):
		if Homeward.stored_pct(k) >= chart:
			Codex.unlock("homeward:%s_half" % _pid(k))
		if Homeward.restored(k):
			Codex.unlock("homeward:%s_restored" % _pid(k))
	# The celebration itself is proof for a completed older profile
	# missing only its letter. Never consume a pending first celebration.
	if Homeward.restored(0) and Homeward.beat_done(Homeward.GREEN_SHOWN) and not Homeward.beat_done(Homeward.GREEN_LOG):
		Codex.unlock("homeward:" + Homeward.GREEN_LOG)
	# [O140] A later planet's finish moment stays owed across a quit (see _on_restored).
	var here := Homeward.current_planet()
	if here > 0 and Homeward.restored(here) and Homeward.beat_done(_restored_due(here)) \
			and not Homeward.beat_done("%s_restored" % _pid(here)) and "restored:%d" % here not in _queue:
		_queue.append("restored:%d" % here)
	if Homeward.current_planet() == 0 and Homeward.restored(0) and Homeward.beat_done(Homeward.GREEN_LOG) \
			and not Homeward.beat_done(Homeward.GREEN_SHOWN) and "restored:0" not in _queue:
		_queue.append("restored:0")
	_owed_words(here)


## What WREN still owes after a quit: the halfway reply of this planet, and exit lines cut short.
## The beats themselves are in the profile the moment they happen, so nothing else brings them back.
func _owed_words(here: int) -> void:
	if Homeward.beat_done(Homecoming.CREDITS_DUE) and "credits" not in _queue:
		_queue.push_front("credits")
	if here > 0 and Homeward.beat_done(_half_due(here)) and "half" not in _queue:
		_queue.append("half")
	if here > 0 and Homeward.beat_done(_late_due(here)) and "late" not in _queue:
		_queue.append("late")
	for k: int in Homeward.planets().size():
		if not Homeward.beat_done(_exit_due(k)) or "words:%d" % k in _queue:
			continue
		if k + 1 < Homeward.planets().size() and Homeward.world_of(k + 1) >= 0:
			_told(_exit_due(k))  # flown on already: old news
		else:
			_queue.append("words:%d" % k)


## Profile beats: planet k passed its halfway mark and WREN has not answered yet; he has not
## finished the lines of planet k's exit beat.
func _half_due(k: int) -> String:
	return "%s_half_due" % _pid(k)


func _late_due(k: int) -> String:
	return "%s_late_due" % _pid(k)


func _exit_due(k: int) -> String:
	return "%s_voice_due" % StoryArc.exit_beat(k)


func _told(due: String) -> void:
	if Homeward.beat_done(due):
		(Homeward.state()["beats"] as Array).erase(due)
		Homeward.save()


## StoryArc.speak, and `due` is settled when she comes to the last line.
func _speak_owed(lines: Array[String], due: String) -> void:
	var wr := world.get("wren") as Wren
	if wr == null or lines.is_empty():
		StoryArc.speak(world, lines)
		_told(due)
		return
	for i: int in lines.size():
		wr.speak(lines[i], wr.stage(), true, Callable(), _told.bind(due) if i == lines.size() - 1 else Callable())


## [O140] Profile beat: planet k (k > 0) reached 100% and its restored moment has not played yet.
func _restored_due(k: int) -> String:
	return "%s_restored_due" % _pid(k)


func _on_restored(got: Array[int]) -> void:
	for k: int in got:
		if k == 0 and Homeward.beat_done(Homeward.GREEN_LOG):
			_restore_records()
		else:
			# [O140] store_current has already saved the survey, relic and pick. Save the moment
			# as owed too: Continue crosses 100% behind the loading screen, and the queue below
			# waits for a quiet frame that a quit there never reaches.
			if k > 0 and not Homeward.ends_here() and not Homeward.beat_done("%s_restored" % _pid(k)):
				Homeward.mark_beat(_restored_due(k))
			_queue.append("restored:%d" % k)
	_pump()


func _quiet() -> bool:
	if Loader.active or SaveManager.in_flight():
		return false
	if world.has_method("any_modal_open") and world.any_modal_open():
		return false
	if bool(world.get("launching")) or StoryScene.busy(world) or StoryScene.juno_open(world):
		return false
	if map and map.is_open:
		return false
	# Local shuttle hops leave the world running. The final block can
	# be cleared in those seconds, or behind the rocket and map overlays.
	var orbit := world.get("orbit") as SliceOrbit
	if orbit:
		if orbit.overlay_open():
			return false
		if orbit.sites and orbit.sites.hop and orbit.sites.hop.flying:
			return false
	return true


func _pump() -> void:
	if _busy or not is_instance_valid(world):
		return
	if _queue.is_empty():
		if Homeward.beat_done(RENEWAL_VOICE_DUE) or Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE):
			_send_renewal_line()
		return
	if not _quiet():
		return
	if _queue.front() == "restored:0" and Homeward.beat_done(Homeward.GREEN_LOG) and not _renewal_turn():
		return
	var b: String = _queue.pop_front()
	_busy = true
	if b == "half":
		_doc_beat("%s_half" % _pid(), "home_half")
	elif b == "credits":  # closed while they rolled
		await Homecoming.roll_credits(world)
	elif b.begins_with("words:"):
		_exit_words(int(b.get_slice(":", 1)))
	elif b == "late":
		var why: Array[String] = [tr("The loose trash is gone. What's left lies deeper, so every robot needs longer now. Each new robot still helps.")]
		if not Homeward.beat_done(_late_due(Homeward.current_planet())):
			(Homeward.state()["beats"] as Array).append(_late_due(Homeward.current_planet()))
		Homeward.mark_beat("%s_late" % _pid())
		_speak_owed(why, _late_due(Homeward.current_planet()))
	elif b == "exit":  # [v6story]
		_exit_beat(Homeward.current_planet())
	elif b.begins_with("exit:"):  # [O063] an owed exit from another planet
		_exit_beat(int(b.get_slice(":", 1)))
	elif b.begins_with("restored:"):
		var k: int = int(b.get_slice(":", 1))
		if k == Homeward.current_planet() and _film_near(k):  # what is missing is made with the game in view, not behind the film's black
			await ShaderPreheat.film(_pid(k))
			if not is_instance_valid(world) or not _quiet():
				_queue.push_front(b)
				_busy = false
				return
		if _play_finish(k):
			return  # the rest of the moment follows it
		_restored_beat(k)
	_busy = false


## [v7arc] A planet's exit beat (owner items 58, 72): its fuel and power go into the home meters,
## WREN says the planet's leave toast (v6pace), then how far home is, the planet's leave lines and
## the reason to fly on (data/story_arc.json), each once. The meters are a toast only when her lines are off.
func _exit_beat(k: int) -> void:
	if not Homeward.beat_done(_exit_due(k)):
		(Homeward.state()["beats"] as Array).append(_exit_due(k))  # saved with the beat itself
	Homeward.mark_beat(StoryArc.exit_beat(k))
	_exit_words(k)


func _exit_words(k: int) -> void:
	_leave_line(k)  # [v6pace]
	var m: Vector2i = StoryArc.meter()
	_speak_owed(StoryArc.exit_lines(k, m), _exit_due(k))
	if world.get("wren") == null or not Settings.subtitles_enabled:  # else WREN has just said these numbers
		EventBus.toast.emit(StoryArc.format_meter(m), "story")
	print("[arc] %s exit: %s" % [_pid(k), StoryArc.format_meter(m)])


func _codex_notice(doc: Dictionary) -> String:
	if doc.is_empty():
		return ""
	var journal := tr("Codex  [%s]") % Settings.glyph("open_juno")
	return "%s  ·  %s" % [journal, tr(str(doc["title"]))]


## Shows a planet document (data/homeward.json docs) once per profile.
func _doc_beat(key: String, wren_key: String, report: Array[String] = []) -> void:
	var again: bool = wren_key == "home_half" and Homeward.beat_done(_half_due(Homeward.current_planet()))
	if Homeward.beat_done(key) and not again:
		return
	Homeward.mark_beat(key)
	var doc: Dictionary = (Homeward.cfg().get("docs", {}) as Dictionary).get(key, {})
	Codex.unlock("homeward:" + key)
	# One personal reply to the recovered record. Do not pull the player
	# out of the yard or interrupt the line to open a document.
	var reply: Array[String] = []
	if wren_key == "home_half":
		reply = StoryArc._lines(Homeward.current_planet(), "half")
	if not reply.is_empty():
		PatchModel.sing_at(world)
		_speak_owed(reply, _half_due(Homeward.current_planet()))
	elif world.get("wren") != null and wren_key != "":  # [v7arc] "" when the story arc spoke already
		world.wren.say(wren_key, 1.0, true)
		if again:
			_told(_half_due(Homeward.current_planet()))
	# Let the pilot choose when to read. An automatic pause here cut into
	# WREN's directions back to the ship seconds after touchdown.
	if not doc.is_empty() and (key.ends_with("_arrive") or not reply.is_empty()):
		var notice := _codex_notice(doc)
		var radio := world.get("wren") as Wren
		if key == "ochre_arrive" and _welcoming == "ochre":
			_arrival_notice = notice
		elif key.ends_with("_arrive") and radio and radio.heard() and radio.queued() > 0 and is_instance_valid(Subtitles.current):
			# Let WREN's directions reach the bar before the optional Codex notice.
			radio.line_out.connect(func(_line: String, _stage: int) -> void: EventBus.toast.emit(notice, "story"), CONNECT_ONE_SHOT)
		else:
			EventBus.toast.emit(notice, "story")
		return
	if not doc.is_empty() and world.get("doc_view") != null and DisplayServer.get_name() != "headless":
		_queue_letter(doc)
	if not doc.is_empty():
		var note := tr("Intercepted: %s") % tr(str(doc.get("title", "")))
		if report.is_empty():
			EventBus.toast.emit(note, "story")
		else:
			report.append(note)  # follows the restoration and relic


## The paper pauses the game. The old three-second timer opened it over
## WREN's first line, or discarded it if the player had opened the map.
## The Codex already has the letter. Only showing the page waits here.
func _queue_letter(doc: Dictionary) -> void:
	_letters.append(doc)
	_opening_letter = true


func _turn_letter(delta: float) -> void:
	if _letters.is_empty() or delta <= 0.0:
		return
	_letter_age += delta
	if _letter_age < 3.0 or not _quiet():
		return
	var bar := Subtitles.current
	if is_instance_valid(bar) and bar.world == world and (Subtitles.chat_up or not bar.story_toast_ready()):
		return
	var radio := world.get("wren") as Wren
	if radio and radio.heard() and radio.queued() > 0:
		return
	var doc: Dictionary = _letters.pop_front()
	_opening_letter = not _letters.is_empty()
	_letter_age = 0.0
	world.doc_view.show_doc(doc)


func _schedule_arrival(k: int) -> void:
	var sites := OrbitSites.of(world)
	if _pid(k) == "ochre" and sites and sites.hop and not Loader.flight_destination.is_empty():
		# A skipped approach can be over before the timer fires. At that
		# point Lumi can already be boarding for home. Record the memo at
		# touchdown, while the town title still holds the radio.
		sites.hop.hopped.connect(_arrival_beat.bind(k).unbind(1), CONNECT_ONE_SHOT)
		return
	if _pid(k) != "ochre" and Homeward.beat_done(OCHRE_VOICE_DUE):
		_acknowledge_return("ochre")  # Flying away already demonstrates the route.
	if _pid(k) == "verdance" and not Homeward.beat_done("verdance_arc_arrive") and sites and sites.hop and not Loader.flight_destination.is_empty():
		# Even a skipped descent checkpoints at touchdown. Save the pending
		# welcome then, but let the crew report take the first radio slot.
		sites.hop.hopped.connect(Homeward.mark_beat.bind(ARRIVAL_DUE.verdance).unbind(1), CONNECT_ONE_SHOT)
	get_tree().create_timer(6.0, false).timeout.connect(_arrival_beat.bind(k))


func _arrival_beat(k: int) -> void:
	if k < 0:
		return
	# The arrival timer also runs while the world streams. A long warmup
	# must not spend the first welcome or open a document over the flight.
	await Loader.wait_done()
	var sites := OrbitSites.of(world)
	if sites and sites.hop and sites.hop.flying:
		await sites.hop.hopped
		if sites.hop._out_tw:
			await get_tree().create_timer(HubHop.CANOPY_OPEN_S + HubHop.BOARD_S, false).timeout
	# [v7arc] WREN's arrival lines for this planet (data/story_arc.json), on the first rocket landing.
	var arc: Array[String] = StoryArc.arrive_lines(k)
	var pid := _pid(k)
	var akey := "%s_arc_arrive" % pid
	if not arc.is_empty() and not Homeward.beat_done(akey) and _welcoming.is_empty():
		# Only a first touchdown, never a retry of a queued radio line.
		if not (Homeward.beat_done("%s_arrive" % pid) if k > 0 else Homeward.beat_done(ARRIVAL_DUE[pid])):
			PatchModel.sing_at(world)
		var wr := world.get("wren") as Wren
		if wr:
			wr.after_scene()  # includes the welcome owed until the signal tower stands
		if k > 0 and wr and not wr.awake():
			pass  # silent on a new planet until its signal tower stands: signal_up says them then
		elif ARRIVAL_DUE.has(pid) and wr and wr.awake() and Settings.subtitles_enabled and is_instance_valid(Subtitles.current):
			_welcoming = pid
			Homeward.mark_beat(ARRIVAL_DUE[pid])
			for n: int in arc.size():
				wr.speak(arc[n], wr.stage(), true, Callable(), _return_line_started if n == arc.size() - 1 else Callable())
		else:
			_acknowledge_return(pid)
			StoryArc.speak(world, arc)
	if k == 0:
		return
	var d: Dictionary = Homeward.planet_def(k)
	var arrival := "%s_arrive" % str(d["id"])
	if not Homeward.beat_done(arrival):
		if arc.is_empty():
			EventBus.toast.emit(tr("%s: %s") % [Homeward.planet_name(k), tr(str(d.get("twist", "")))], "story")
		_doc_beat(arrival, "" if not arc.is_empty() else "home_arrive")


## This planet's signal tower stands: WREN's welcome, if he still owes it (Wren.on_signal_raised).
func signal_up() -> void:
	var k := Homeward.current_planet()
	if k > 0 and Homeward.beat_done("%s_arrive" % _pid(k)):
		_arrival_beat(k)


## An arrival title can pause the radio for several seconds. Credit the
## explanation only when its last page has actually cleared the bar.
func _return_line_started() -> void:
	if is_instance_valid(Subtitles.current):
		Subtitles.current.line_done.connect(_arrival_line_done)
	else:
		_acknowledge_return(_welcoming)


func _acknowledge_return(pid: String) -> void:
	_welcoming = ""
	if ARRIVAL_DUE.has(pid):
		(Homeward.state()["beats"] as Array).erase(ARRIVAL_DUE[pid])
	Homeward.mark_beat("%s_arc_arrive" % pid)


func _arrival_line_done(speaker: String) -> void:
	var task := world.get("objectives") as Objectives
	if not _welcoming.is_empty():
		if speaker != "wren":
			return
		_acknowledge_return(_welcoming)
		# Juno gets the next radio slot to explain the tools or show the first scoop.
		if not _arrival_notice.is_empty() and task and Glim.is_found() and not task.guide_off() and Settings.subtitles_enabled:
			return
	elif speaker != "glim":
		return
	Subtitles.current.line_done.disconnect(_arrival_line_done)
	# The memo is already in the Codex. Its optional prompt belongs only to this job.
	if not _arrival_notice.is_empty() and _quiet() and _pid() == "ochre" and (not task or task.current().get("id") == "ochre_depot"):
		EventBus.toast.emit(_arrival_notice, "story")
	_arrival_notice = ""


func _renewal_turn() -> bool:
	var sites := OrbitSites.of(world)
	if sites and sites.purpose and sites.purpose.title_node():
		return false
	var subs := Subtitles.current
	return not Subtitles.film_holds_toasts and not (is_instance_valid(subs) and (subs.is_busy() or subs.hushed()))


## A flight or Quit can close the scene after the title, while WREN's
## subtitle is still waiting. Let the letter and its receipt finish first.
func _renewal_line_ready(five: bool) -> bool:
	if Homeward.done() or GameState.flags.get("home_last_seed", false) or Homeward.ends_here():
		return false
	if five != Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE):
		return false
	if five:
		var subs := Subtitles.current
		if _opening_letter or (is_instance_valid(subs) and subs.is_busy("toast:story")):
			return false
		if Homeward.current_planet() < 0 or not Homeward.all_restored():
			return false
	elif Homeward.current_planet() != 0 or not Homeward.restored(0) or not Homeward.beat_done(RENEWAL_VOICE_DUE):
		return false
	# Leave the report pending through a full radio window. It can
	# become obsolete while waiting, for example at the last seed.
	var bar := Subtitles.current
	if Settings.subtitles_enabled and is_instance_valid(bar) and not bar.guide_ready():
		return false
	return _quiet() and _renewal_turn()


func _send_renewal_line() -> void:
	if Homeward.done() or GameState.flags.get("home_last_seed", false):
		_renewal_spoken()  # The invitation at the planted seed takes over.
		return
	var five := Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE)
	var voice := world.get("wren") as Wren
	if voice and voice.awake() and voice.queued() == 0 and _renewal_line_ready(five):
		var line := tr("I left one light on for you, Lumi. You lit up five whole worlds.") if five \
				else tr("I left one light on for you, Lumi. You lit up a whole planet.")
		voice.speak(line, voice.stage(), true, _renewal_line_ready.bind(five), _renewal_started.bind(five))


func _renewal_started(five: bool) -> void:
	var bar := Subtitles.current
	# Continue during the report should restore only the unfinished voice.
	if Settings.subtitles_enabled and is_instance_valid(bar) and bar.on_read("wren", _renewal_finished.bind(five)):
		return
	_renewal_finished(five)


func _renewal_finished(five: bool) -> void:
	if five == Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE):
		_renewal_spoken()


func _renewal_spoken() -> void:
	(Homeward.state()["beats"] as Array).erase(RENEWAL_VOICE_DUE)
	(Homeward.state()["beats"] as Array).erase(Homeward.SYSTEM_VOICE_DUE)
	Homeward.save()


func _renewal_cheer() -> void:
	if Settings.reduced_motion:
		return
	var companion := GlimDirector.of(world)
	if companion and is_instance_valid(companion.bot):
		companion.bot.celebrate()
	var pilot := world.get("patch") as Patch
	if pilot and Settings.last_input_pad:
		pilot.rumble(0.16, 0.09, 0.15)


## [planet-hooks] The planet's own finish moment (core/planet_hooks.gd), before its toast, relic and
## letter. False when it has none. The moment stays owed until those are given, so a quit in the
## middle plays it again.
func _play_finish(k: int) -> bool:
	if k < 0 or k != Homeward.current_planet() or Homeward.ends_here() or Homeward.beat_done(_finish_seen(k)):
		return false
	if k == 0 and Homeward.beat_done(Homeward.GREEN_SHOWN):  # an older save: its moment was given before there was a film
		return false
	FinishAhead.stop()
	var sites := OrbitSites.of(world)
	var show: Node = PlanetHooks.run(_pid(k), "finish", world, {"planet": _pid(k), "index": k, "lumi": world.get("patch"),
		"site": sites.sm.nearest if sites and sites.sm else 0})
	if show == null:
		return false
	print("[home] planet %d %s finish moment" % [k, _pid(k)])
	_finishing = k
	_moment = show
	if show.has_signal("finished"):
		show.connect("finished", _finish_over.bind(k), CONNECT_ONE_SHOT)
	else:
		push_error("The finish moment of %s has no signal finished" % _pid(k))
	get_tree().create_timer(finish_max_s, false).timeout.connect(_finish_late.bind(k))
	return true


## The time limit is for a moment that never says it is over. A film that still has the screen plays to its
## end, and one that waits for its turn (behind the open map) still gets it: Rime's waits up to 18 s for WREN
## before it begins, and the look back then broke into its last shot.
func _finish_late(k: int) -> void:
	var waits: bool = is_instance_valid(_moment) and _moment.has_method("waits") and _moment.call("waits")
	if _finishing == k and (waits or StoryScene.busy(world)):
		get_tree().create_timer(1.0, false).timeout.connect(_finish_late.bind(k))
		return
	_finish_over(k)


## Profile beat: this planet's film and look back have played through or were skipped. Verdance's title
## can be put off after them (_renewal_visible), and must not bring the film with it again.
func _finish_seen(k: int) -> String:
	return "%s_finish_seen" % _pid(k)


## The film is over: the planet as it was and as it is, with what this save did there
## (story/finish/look_back.gd), then the toast, relic and letter.
func _finish_over(k: int) -> void:
	if _finishing != k:
		return
	_finishing = -1
	var back: Node = LookBack.play(world, k)
	if back == null:
		_moment_over(k)
		return
	_looking = k
	back.connect("finished", _moment_over.bind(k), CONNECT_ONE_SHOT)


func _moment_over(k: int) -> void:
	_looking = -1
	var radio := world.get("wren") as Wren
	if radio:
		radio.after_scene()  # the look back pauses the world while it holds the radio
	Homeward.mark_beat(_finish_seen(k))
	_restored_beat(k)
	_busy = false


func _restored_beat(k: int) -> void:
	if k == 0 and Homeward.beat_done(Homeward.GREEN_SHOWN):
		return
	var d: Dictionary = Homeward.planet_def(k)
	if Homeward.ends_here():  # [end] the finale and the end card said it; no "System: 20%" toast
		print("[home] planet %d %s restored" % [k, str(d["id"])])
		return
	var renewed := k == 0 and Homeward.beat_done(Homeward.GREEN_LOG)
	if renewed:
		# Recall the first sprout. Leave a chosen song alone, and keep
		# the feedback on the reward slider when music is disabled.
		if Audio.music_enabled and Settings.music_volume > 0.0 and Tunes.now_playing() == "" \
				and not Audio.is_music_hushed() and not Audio.is_score_muted():
			Audio.music_sting("first_sprout")
		else:
			Audio.play("chime", 0.9, -6.0)
	else:
		Audio.play("fanfare", 0.9, -4.0)
		if world.get("patch") != null:
			var at := (world.patch as Node3D).global_position
			Vfx.burst("big_sparkle", at + WorldUp.at(world, at) * 1.5, Color(0.7, 1.0, 0.6))
	var line: String = tr("%s is restored. System: %d%%.") % [Homeward.planet_name(k), int(floor(Homeward.system_pct() * 100.0 + 0.0001))]
	var rid: String = str(d.get("relic", ""))
	if rid != "":
		line += "  " + tr("Relic: %s. Heirloom pick +1 (Ark Bridge).") % tr(str(Homeward.relic_def(rid).get("name", rid)))
	if renewed:
		var sites := OrbitSites.of(world)
		if sites and sites.purpose:
			# Let the title point to WREN's letter without pausing the celebration.
			var letter: Dictionary = Homeward.cfg().get("docs", {}).get(Homeward.GREEN_LOG, {})
			sites.purpose.show_renewal(_codex_notice(letter))
			var title := sites.purpose.title_node()
			if title and sites.sm and sites.sm.planet_id == "verdance" and sites.sm.nearest >= 0:
				var lamps := sites.sm._power_of(sites.sm.nearest) as SitePower.SiteLights
				var pilot := world.get("patch") as Node3D
				if lamps and is_instance_valid(lamps.life) and pilot and pilot.is_inside_tree():
					lamps.life.welcome_home(title, pilot.global_position)
			if title:
				# The first frame is transparent. Keep this job while the leaf
				# opens. The current title holds _renewal_turn, and dismissing
				# it cancels its tween so the next quiet moment can retry.
				_queue.push_front("restored:0")
				var beat := title.create_tween()
				beat.tween_interval(OrbitEmblem.LEAF_OPEN_S)
				beat.tween_callback(_renewal_cheer)
				beat.tween_interval(OrbitEmblem.LEAF_FULL_S - OrbitEmblem.LEAF_OPEN_S)
				beat.tween_callback(_renewal_visible.bind(title))
				return
	# Record the restoration now, even on an immediate quit. Let the
	# queued voice take the first slot before either notice can start.
	var report: Array[String] = [line]
	var radio := world.get("wren") as Wren
	var before := radio.queued() if radio else 0
	_finish_restoration(k, renewed, report)
	if radio and radio.heard() and radio.queued() > before and is_instance_valid(Subtitles.current):
		radio.line_out.connect(_post_restoration.bind(report).unbind(2), CONNECT_ONE_SHOT)
	else:
		_post_restoration(report)


func _post_restoration(report: Array[String]) -> void:
	for notice: String in report:
		EventBus.toast.emit(notice, "story")


func _renewal_visible(title: Control) -> void:
	if title.is_queued_for_deletion() or not title.is_visible_in_tree() or not _quiet():
		return
	if Homeward.current_planet() != 0 or not Homeward.restored(0):
		return
	_queue.erase("restored:0")
	if not Homeward.beat_done(Homeward.GREEN_SHOWN):
		_finish_restoration(0, true)


func _finish_restoration(k: int, renewed: bool, report: Array[String] = []) -> void:
	if renewed:
		if not Homeward.all_restored() and not Homeward.beat_done(RENEWAL_VOICE_DUE):
			# Save the unheard line with the title. Delivery waits for a working local mast.
			(Homeward.state()["beats"] as Array).append(RENEWAL_VOICE_DUE)
		Homeward.mark_beat(Homeward.GREEN_SHOWN)
	var d := Homeward.planet_def(k)
	print("[home] planet %d %s restored (system %.0f%%)" % [k, str(d["id"]), Homeward.system_pct() * 100.0])
	if k > 0:
		# A single report for the fifth world. The card follows the pilot
		# through the trip back, the ship purchase and planting the seed.
		(Homeward.state()["beats"] as Array).erase(_restored_due(k))
		_doc_beat("%s_restored" % str(d["id"]), "" if Homeward.beat_done(Homeward.SYSTEM_VOICE_DUE) else "home_restored", report)
		Homeward.save()


# --- Travel (automation/rocket.gd hooks) ------------------------------------------------------

## The rocket's flight view: true when Homeward handles it (a planet trip or the home launch).
static func start_flight(w: Node, to_hub: int, dur: float) -> bool:
	if to_hub > Homeward.PLANET_BASE:
		return false
	var d: HomewardDirector = of(w)
	if to_hub == Homeward.HOME:
		var r: Variant = w.get("rocket")
		if r is Rocket:
			(r as Rocket).call("_end_cinematic")
			(r as Rocket).visible = false
		Homecoming.play_now(w)
		return true
	if d and d.map:
		d.map.fly(Homeward.current_planet(), Homeward.PLANET_BASE - to_hub, dur + 1.0)
	return true


## The rocket's hand-off after the flight: true when Homeward travels instead of a district hop.
static func travel(w: Node, to_hub: int) -> bool:
	if to_hub > Homeward.PLANET_BASE:
		return false
	if to_hub == Homeward.HOME:
		return true
	return Homeward.travel_to_planet(Homeward.PLANET_BASE - to_hub, w.get_tree())


static func launch_planet(w: Node, k: int) -> bool:
	if SystemMap.launch_blocker(w, k) != "":
		EventBus.toast.emit(SystemMap.launch_blocker(w, k), "info")
		return false
	return _launch(w, Homeward.PLANET_BASE - k)


static func _launch(w: Node, target: int) -> bool:
	if w == null:  # [planets] nothing to fly from (a test, a map opened with no world)
		return false
	if bool(w.get("launching")):
		return false
	if OrbitSites.of(w):  # [orbD] on a walkable globe: lift off from the hub's pad, then switch worlds
		OrbitSites.of(w).launch_planet(target)
		return true
	if w.get("rocket") == null and w.has_method("_place_rocket"):
		w.call("_place_rocket", false)
	var r: Variant = w.get("rocket")
	if not (r is Rocket):
		return false
	print("[home] launch to %s" % ("the Cradle" if target == Homeward.HOME else Homeward.planet_name(Homeward.PLANET_BASE - target)))
	(r as Rocket).launch(target)
	return true


## Mk VII built and the last seed planted, at the Homeward complex.
static func home_ready(w: Node) -> bool:
	var here: bool = Homeward.at_home_site(w)
	return Homeward.drive() >= 7 and bool(GameState.flags.get("home_last_seed", false)) and here and not Homeward.done()


static func launch_home(w: Node) -> bool:
	if not home_ready(w):
		return false
	return _launch(w, Homeward.HOME)


## The first launch card and WREN share the explanation of what Lumi
## can bring back to finish restoring Verdance.
const EXIT_BEAT: String = "verdance_exit"
static func exit_lines(key: String) -> Array[String]:
	var ls: Array = ((Economy.read_json("res://data/story_reasons.json") as Dictionary).get("exit", {}) as Dictionary).get(key, [])
	var translated: Array[String] = []
	for line: String in ls:
		translated.append(TranslationServer.translate(line))
	return translated


static func say_exit(w: Node, key: String) -> int:
	var wr: Wren = w.get("wren") as Wren if w else null
	if wr == null:
		return 0
	var ls := exit_lines(key)
	for line: String in ls:
		wr.speak(line, wr.stage(), true)
	return ls.size()


static func on_drive_built(w: Node, shown_on_map: bool = false) -> void:
	var d: HomewardDirector = of(w)
	if d:
		d._build_home_site()
	if Homeward.drive() == 5 and Homeward.current_planet() == 0 and not Homeward.beat_done("verdance_drive"):  # [v6story]
		Homeward.mark_beat("verdance_drive")
		# The map pauses objectives. Launch saves Verdance before the next
		# tick, so finish the active drive goal here while still at the pad.
		var ob := w.get("objectives") as Objectives if w else null
		var task := ob.current() if ob else {}
		if task.get("id") == "home_drive_5" and task.has("_goal") and ob.value_of(task) >= ob.target_of(task):
			ob.complete()
		if d and not Homeward.beat_done(StoryArc.exit_beat(0)) and StoryArc.leave_open(0):  # [v7play] the exit beat first, if still owed
			d._queue.erase("exit")
			d._exit_beat(0)
		if not shown_on_map:
			say_exit(w, "drive_built")


# --- The Homeward complex ----------------------------------------------------------------------

func _build_home_site() -> void:
	if Homeward.drive() < 7 or _complex != null or _bed != null:
		return
	var sites: OrbitSites = OrbitSites.of(world)
	if sites:
		# The globe retains site zero even when loading a save from a distant
		# base. Parent to the yard for streaming, never to the planet centre.
		# Its parked rocket replaces the old flat district's separate gantry.
		if Homeward.current_planet() != 0 or sites.sm == null or sites.sm.planet_id != str(Homeward.planet_def(0)["id"]):
			return
		if GameState.flags.get("home_last_seed", false):
			Homeward.mark_beat(Homeward.SEED_BEAT)  # planted before the profile kept it
		var yard: SitePrefab = sites.sm.prefab(0)
		if yard:
			_build_bed(yard, yard.anchor_local("rocket_pad") * Transform3D(Basis(), YARD_BED_OFFSET))
		return
	if not Homeward.at_home_site(world):
		return
	_complex = Node3D.new()
	_complex.name = "HomewardComplex"
	world.add_child(_complex)
	var pad: Vector3 = Rocket.PAD_POS
	var steel: StandardMaterial3D = Mats.metal("dark_steel")
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.9, 0.9, 0.88)
	white.roughness = 0.3
	var green: StandardMaterial3D = Mats.lamp(Color(0.55, 1.0, 0.6), 2.2)
	# Four tall service towers with green beacons and a ring gantry around the pad.
	for i: int in 4:
		var a: float = PI * 0.25 + i * PI * 0.5
		var p: Vector3 = pad + Vector3(cos(a), 0, sin(a)) * 12.5  # [ship] outside the Mk VII's wings
		var tower := MeshInstance3D.new()
		tower.mesh = ProcMesh.box(Vector3(1.2, 26.0, 1.2))
		tower.material_override = steel
		tower.position = p + Vector3(0, 13.0, 0)
		_complex.add_child(tower)
		for h: float in [8.0, 16.0, 24.0]:
			var band := MeshInstance3D.new()
			band.mesh = ProcMesh.box(Vector3(1.5, 0.35, 1.5))
			band.material_override = white
			band.position = p + Vector3(0, h, 0)
			_complex.add_child(band)
		var lamp := MeshInstance3D.new()
		lamp.mesh = ProcMesh.sphere(0.45, 10, 6)
		lamp.material_override = green
		lamp.position = p + Vector3(0, 26.6, 0)
		_complex.add_child(lamp)
	var ring := MeshInstance3D.new()
	ring.mesh = ProcMesh.torus(12.1, 12.9, 64, 6)  # [ship]
	ring.material_override = white
	ring.position = pad + Vector3(0, 18.0, 0)
	ring.scale = Vector3(1, 0.5, 1)
	_complex.add_child(ring)
	var glow := MeshInstance3D.new()
	glow.mesh = ProcMesh.torus(12.4, 12.6, 64, 4)  # [ship]
	glow.material_override = green
	glow.position = pad + Vector3(0, 18.25, 0)
	glow.scale = Vector3(1, 0.3, 1)
	_complex.add_child(glow)
	_build_bed(world, Transform3D(Basis(), Rocket.PAD_POS + BED_OFFSET))
	print("[home] Homeward launch complex built")


## The last-seed bed beside the pad: E plants the last seed, then E launches home.
func _build_bed(parent: Node, at: Transform3D) -> void:
	if _bed != null or world.get("interactables") == null:
		return
	_bed = Node3D.new()
	_bed.name = "LastSeedBed"
	parent.add_child(_bed)
	_bed.transform = at
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.95, 0.8, 0.2)  # a yellow fence, like Class 4B's school garden
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.18, 0.12, 0.08)
	soil.roughness = 1.0
	var bed := MeshInstance3D.new()
	bed.mesh = ProcMesh.box(Vector3(2.0, 0.25, 2.0))
	bed.material_override = soil
	bed.position = Vector3(0, 0.12, 0)
	_bed.add_child(bed)
	for i: int in 4:
		var rail := MeshInstance3D.new()
		rail.mesh = ProcMesh.box(Vector3(2.3 if i < 2 else 0.1, 0.4, 0.1 if i < 2 else 2.3))
		rail.material_override = wood
		rail.position = Vector3(0 if i < 2 else (1.15 if i == 2 else -1.15), 0.35, (1.15 if i == 0 else -1.15) if i < 2 else 0.0)
		_bed.add_child(rail)
	var sprout := Node3D.new()
	sprout.name = "Sprout"
	sprout.position = Vector3(0, 0.245, 0)
	sprout.visible = bool(GameState.flags.get("home_last_seed", false))
	_bed.add_child(sprout)
	# The same curled seed leaves carried back to the vault in Lumi's tray.
	var stem := MeshInstance3D.new()
	stem.mesh = ProcMesh.cyl(0.022, 0.034, 0.52, 8)
	stem.material_override = Mats.lamp(Color(0.46, 0.69, 0.18), 0.3)
	stem.position.y = 0.26
	sprout.add_child(stem)
	var blade := SpaceStage.seed_leaf_mesh()
	var green := Mats.lamp(Color(0.28, 0.72, 0.12), 0.55)
	green.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i: int in 2:
		var leaf := MeshInstance3D.new()
		leaf.name = "Leaf%d" % i
		leaf.mesh = blade
		leaf.material_override = green
		leaf.position.y = 0.52
		leaf.rotation = Vector3(0, 0.34 + PI * i, 0.42 + 0.17 * i)
		leaf.scale = Vector3.ONE * (0.57 - 0.08 * i)
		sprout.add_child(leaf)
	world.interactables.register(_bed, 2.4, func() -> String:
		return tr("E   launch home") if GameState.flags.get("home_last_seed", false) else tr("E   plant the last seed"),
		_use_bed, func() -> bool: return not Homeward.done() and Homeward.drive() >= 7)


func _use_bed() -> void:
	if not GameState.flags.get("home_last_seed", false):
		GameState.flags["home_last_seed"] = true
		Homeward.mark_beat(Homeward.SEED_BEAT)
		var sprout := _bed.get_node("Sprout") as Node3D
		sprout.visible = true
		if not Settings.reduced_motion:
			sprout.scale = Vector3.ONE * 0.08
			var grow := sprout.create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			grow.tween_property(sprout, "scale", Vector3.ONE, 0.65)
			for i: int in 2:
				var leaf := sprout.get_node("Leaf%d" % i) as Node3D
				var spread := leaf.rotation.z
				leaf.rotation.z = 1.35
				grow.tween_property(leaf, "rotation:z", spread, 0.52).set_delay(0.16 + i * 0.07)
		Vfx.burst("big_sparkle", _bed.to_global(Vector3(0, 0.6, 0)), Color(0.6, 1.0, 0.6), 0.8)
		Audio.play("chime", 1.0, -4.0)
		GameState.inc_stat("last_seed")
		EventBus.toast.emit(tr("The last seed is in the ground. Everything is ready. Press {interact} again here to launch home."), "story")
		if world.get("wren") != null:
			world.wren.say("home_last_seed", 1.0, true)
		return
	launch_home(world)


# --- Dev: cinematic screenshots -------------------------------------------------------------------

static var _shot_clock: float = 0.0
static var _shot_i: int = 0


## Called each frame by the Homeward cinematics with their frame delta (game time, so slow
## software rendering still frames the same moment).
static func shot_tick(dt: float) -> void:
	if not DevHooks.has("home-shots"):
		return
	_shot_clock += dt
	var times: PackedStringArray = DevHooks.get_s("home-shots", "").split(",", false)
	if _shot_i < times.size() and _shot_clock >= float(times[_shot_i]):
		DevHooks.save_viewport("screenshots/%s_%d.png" % [DevHooks.get_s("home-shot-name", "home_cine"), _shot_i])
		_shot_i += 1
		if _shot_i >= times.size():
			Engine.get_main_loop().quit()
