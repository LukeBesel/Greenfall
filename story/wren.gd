class_name Wren
extends Node
## WREN: the ark Cradle's AI, whispering to Lumi over a failing relay. Speaks in short subtitled lines.
## Her memory returns with restoration (stage 0..2 pick the line pools); every line is shown clean
## on the one subtitle line (ui/subtitles.gd). Lines never repeat until a pool is exhausted.

signal line_started(text: String, stage: int)
## [onboard] What actually reaches the subtitles: line_started passes the signal gate first. With no
## Signal Tower (story/signal_tower.gd) WREN is silent: story lines sent meanwhile wait in a small
## backlog and come through when the tower is rebuilt. Intro lines and speak(force) always pass.
signal line_out(text: String, stage: int)

## [onboard] Tips, idle remarks and other chatter: much rarer, and never closer than this.
const CHATTER_MULT: float = 0.35
const CHATTER_GAP_S: float = 150.0
const BACKLOG_MAX: int = 6
const RETURN_GAP_S := 8.0
## [v4calm] Owner item 49 ("far too many messages"): reward chatter and stat remarks are cut. These
## triggers never speak; story beats, goals and warnings still do.
const MUTED: Array[String] = ["hex_clean", "perfect", "upgrade", "idle", "part_rare", "milestone", "streak_max", "egg_found", "bloom_milestone", "event_won"]
## [v4calm] Owner item 47: these speak once per save (Once flags), never again.
const ONCE: Array[String] = ["robot_built", "first_robot_hint", "globe", "greenhouse_built", "outpost_repaired", "outpost_upgraded"]

var lines: Dictionary = {}
var _queue: Array[Dictionary] = []
var _cooldown: float = 0.0
var _idle_said: bool = false
var world: Node
var _pass: Dictionary = {}  # [onboard] lines allowed through without a tower (her last message)
var _chatter_t: float = 0.0
var _yard_sale_s := 0.0
var _growth_s := 0.0
var _garden_site := -1
var _garden_s := 0.0
var _return_s := 0.0
var _since_start_s := -1.0  # from the first page through the last, negative between messages
var _last_start := 0
var _resting := false


func _ready() -> void:
	lines = Economy.read_json("res://data/wren_lines.json")
	line_started.connect(_gate)  # [onboard]
	if world:
		add_child(PlanetNews.new())
	var fleet := world.get("fleet") as SphereFleet if world else null
	if fleet and fleet.crew:
		fleet.crew.hub_bale_cashed.connect(_yard_sale.bind(fleet.crew.hub_cell))
	Story.grass_returned.connect(func() -> void:
		PatchModel.sing_at(world)
		say("first_grass", 1.0, true))
	EventBus.hex_cleaned.connect(_on_hex)
	EventBus.hex_level_changed.connect(_on_growth)
	EventBus.milestone_reached.connect(func(_id: String) -> void: say("milestone", 0.0, true))
	EventBus.cube_made.connect(func(info: Dictionary) -> void:
		if info.get("perfect", false):
			say("perfect", 0.35))
	EventBus.upgrade_bought.connect(func(_id: String, _l: int) -> void:
		say("upgrade", 0.3)
		if GameState.get_currency("parts").to_float() < 40.0 and int(GameState.stats.get("robots_built", 0)) <= 0 and not Once.done("wren_first_robot_hint"):  # [ui2] parts are a currency; [O196] spent when she says it, and only before a robot
			say("first_robot_hint", 1.0, true))
	EventBus.robot_built.connect(func(rname: String) -> void: say("robot_built", 1.0, true, {"robot": rname}))
	EventBus.part_found.connect(func(_t: int, rarity: int) -> void:
		if rarity >= 3:
			say("part_rare", 1.0, true))


## [onboard] She can talk once a Signal Tower carries her (was: after the first clean hex).
func awake() -> bool:
	return SignalTower.tier() > 0


## Her lines reach the player: the tower carries her and speech is not switched off in Settings.
## A notice that says the same thing stands in for her only when they do not.
func heard() -> bool:
	return awake() and Settings.subtitles_enabled


## [onboard] Clarity follows the relay signal: tower tier 1 crackly, 2 clearer, 3+ clear.
func stage() -> int:
	return clampi(SignalTower.tier() - 1, 0, 2)


## The radio follows what Lumi can see. A sale or a remote crew clearing
## a different town must never start this conversation.
func _on_hex(_h: int, p: Vector3, _b: BigNum) -> void:
	if not world or _garden_s > 0 or not awake() or PlanetCfg.current != "verdance":
		return
	var sites := OrbitSites.of(world)
	var pilot := world.get("patch") as Node3D
	if not sites or not sites.purpose or not pilot or pilot.global_position.distance_to(p) > 45.0:
		return
	var here := sites.purpose.site
	if here >= 0 and not garden_line(here).is_empty():
		_garden_site = here
		_garden_s = 18.0


func garden_line(site: int) -> String:
	if PlanetCfg.current != "verdance" or GameState.flags.get("wren_garden_%d" % site, false):
		return ""
	match HubPlan.entry("verdance", site).get("id", ""):
		"gantry_works":
			return tr("Lumi, you saved the seed tray when the rocket fell. I thought you’d reach for the controls.")
		"signal_heights":
			return tr("I heard you singing to those seeds again. Shall I send that tune to the other worlds?")
		"fairground":
			return tr("Lumi, that song you sing to the seeds… the Big Wheel used to play it every night.")
		"stack_works":
			return tr("You’ve marked five gardens on our flight chart, Lumi. One on every world. Let’s plant them.")
	return ""


func _garden_call(site: int) -> void:
	var line := garden_line(site)
	_garden_s = 0.0
	if line != "" and site == _garden_site and awake():
		speak(line, stage(), false, Callable(), func() -> void: GameState.flags["wren_garden_%d" % site] = true)


## Answer the first blade of grass during the long cleanup after Stack Works.
## A slower crew can already have 400 thriving blocks. Wait for a new hundred
## in play, so loading the yard never delivers a missed line.
func _on_growth(h: int, level: int) -> void:
	if level != HexLevels.MAX_LEVEL or GameState.flags.get("wren_growth_map", false):
		return
	var grown := int(GameState.stats.get("hex_lvl_5", 0))
	if grown < 400 or grown % 100 != 0 or not GameState.flags.get("beat_first_hex", false):
		return
	if not AutoGrow.on() or not _growth_map_ready():
		return
	var ground := (world.get("globe") as GlobeView).cells
	if h >= 0 and h < ground.n and CellVerdure.is_land_clean(ground.state[h]) and ground.green[h] > 0:
		_growth_s = 12.0


func _growth_map_ready() -> bool:
	if not world or world.get("building") or world.get("launching") or not awake() or not Homeward.first_repair_route():
		return false
	var map := world.get("globe") as GlobeView
	if not map or map.is_open or not map.planet or not map.cells or not map.shell or not map.progress_mode():
		return false
	var ob := world.get("objectives") as Objectives
	return ob != null and ob.current().get("id") == "pct_17"


## The yard scale is out of earshot on the far bank. Give the first
## crossing directions room, then listen for a real sale by the home crew.
func _working_across_wend() -> bool:
	if GameState.flags.get("wren_yard_sale", false) or GameState.flags.get(Bellford.FLAG_BANKS, false):
		return false
	if not Bellford.active() or not Bellford.bridge_fixed() or not awake():
		return false
	var ob := world.get("objectives") as Objectives
	var d := ob.current() if ob else {}
	if d.get("id") != "wend_east" or int(d.get("have", 0)) < 2 or int(d["have"]) >= int(d.get("need", 0)):
		return false
	var pilot := world.get("patch") as Node3D
	var geo := Bellford.inst.geo
	return pilot != null and pilot.is_inside_tree() and not geo.is_empty() \
		and BellfordRiver.in_east_town(geo, BellfordRiver.to_site(geo, pilot.global_position))


func _yard_sale(hub: int, amount: float, home: int) -> void:
	if hub == home and amount > 0.0 and _yard_sale_s <= 0.0 and _working_across_wend():
		_yard_sale_s = 12.0


## [onboard] Queue a scripted line (already translated), whether or not she is "awake" yet.
## force: passes even with no tower (her last message in the crash).
## [v6story] keep: when given, the line is dropped unsaid if keep() is false by the time its turn
## comes (a step line whose step is already done: she was still reading the lines before it).
## A cue runs as the line is spoken, after the modal and subtitle gates.
func speak(text: String, stage: int = 1, force: bool = false, keep: Callable = Callable(), cue: Callable = Callable()) -> void:
	if text != "":
		if force:
			_pass[text] = true
		var l: Dictionary = {"text": text, "stage": stage}
		if keep.is_valid():
			l["keep"] = keep
		if cue.is_valid():
			l["cue"] = cue
		_queue.append(l)


## Lines still waiting for their turn (a story moment waits until she has said them).
func queued() -> int:
	return _queue.size() + (1 if GameState.flags.has("wren_gantry") and awake() else 0)


## The crash at Gantry Works is still unanswered: her other lines wait behind it.
func _gantry_due() -> bool:
	return GameState.flags.has("wren_gantry") and awake() and PlanetCfg.current_or("verdance") == "verdance"


## The Gantry checkpoint is written before the arrival title gives the radio back.
## Resume the next unsent line on Continue. Older wrecks have no pending call.
func _gantry_report() -> void:
	if not GameState.flags.get("rocket_frame_bent", false):
		GameState.flags.erase("wren_gantry")
		return
	if not awake() or PlanetCfg.current_or("verdance") != "verdance" or Loader.active or Subtitles.film_holds_toasts:
		return
	if world and (world.get("building") or (world.has_method("any_screen_open") and world.any_screen_open())):
		return
	if _bar_busy() or (Settings.subtitles_enabled and is_instance_valid(Subtitles.current) and not Subtitles.current.guide_ready()):
		return
	if int(GameState.flags["wren_gantry"]) == 1:
		speak(tr("Lumi? There you are. Verdance's gravity is stronger than I calculated."), stage(), false, Callable(),
			func() -> void: GameState.flags["wren_gantry"] = 2)
	else:
		speak(tr("For orbit we need a stronger frame, guidance, a fuel cell and thrusters. One short hop at a time."), stage(), false, Callable(),
			func() -> void: GameState.flags.erase("wren_gantry"))
	_queue.back()["gantry"] = true


## [onboard] The signal gate between line_started and the subtitles.
func _gate(text: String, st: int) -> void:
	var intro: Variant = world.get("intro") if world else null
	var cine: bool = intro is Intro and (intro as Intro).busy()
	if awake() or cine or _pass.has(text):
		_pass.erase(text)
		line_out.emit(text, st)
		return
	var bl: Array = GameState.flags.get("wren_backlog", [])
	if not (text in bl):
		bl.append(text)
		while bl.size() > BACKLOG_MAX:
			bl.pop_front()
	GameState.flags["wren_backlog"] = bl


## [onboard] The tower went up a tier: first contact (or a clearer line).
## [clarity] No replay of what she couldn't send: the tower moment is ONE ordered sequence (this
## line, her two-line briefing, then the next step's line: story/objectives.gd _narrate). The missed
## lines were old news said on top of it, and pushed her first line off the bar.
func on_signal_raised(tier_: int) -> void:
	GameState.flags["wren_awake"] = true
	say("wake" if tier_ == 1 else "signal_up", 1.0, true)
	GameState.flags["wren_backlog"] = []
	var home := HomewardDirector.of(world as Node)
	if tier_ == 1 and home:
		home.signal_up()


## Queue a line from a trigger pool. chance < 1 lets frequent events stay sparse.
## [worlds2] stage_override >= 0 speaks from that signal stage (Cradle Mode worlds: WREN talks over the
## ark's own relay, clear from the first line).
func say(trigger: String, chance: float = 1.0, important: bool = false, vars: Dictionary = {}, stage_override: int = -1) -> void:
	if not awake() and stage_override < 0:  # [onboard] no tower, no WREN (other worlds: the ark's relay)
		return
	# New planets start with a fresh set of local flags, not a second crash.
	if trigger in ["robot_built", "first_robot_hint", "globe", "wake"] and PlanetCfg.current_or("verdance") != "verdance":
		return
	if trigger in MUTED or (trigger.begins_with("event_") and stage_override < 0):  # [v4calm] item 49 (events: their toast says it)
		return
	# [v4calm] item 47. [O196] Taken when the line is spoken (_process), not here: a save while it
	# waits (behind a modal or earlier lines), or an empty pool at this signal stage, spent it unsaid.
	if trigger in ONCE and (Once.done("wren_" + trigger) or _queue.any(func(q: Dictionary) -> bool: return q.get("once", "") == "wren_" + trigger)):
		return
	if not important:  # [onboard] chatter: much rarer, spaced out
		chance *= CHATTER_MULT
		if _chatter_t > 0.0:
			return
	if randf() > chance:
		return
	if not important and (_cooldown > 0.0 or _queue.size() > 1):
		return
	if not important:
		_chatter_t = CHATTER_GAP_S
	var pools: Array = lines.get(trigger, [])
	if pools.is_empty():
		return
	var st: int = mini(stage() if stage_override < 0 else stage_override, pools.size() - 1)
	var pool: Array = pools[st]
	if pool.is_empty():
		return
	var used_key: String = "wren_used_%s_%d" % [trigger, st]
	# JSON restores indices as floats, but Array membership compares types.
	var used: Array = GameState.flags.get(used_key, []).map(func(n: Variant) -> int: return int(n))
	var options: Array = []
	for i: int in pool.size():
		if not (i in used):
			options.append(i)
	if options.is_empty():
		# A large crew can plant several waves a minute. The gift still
		# carries the count. Save the radio for a new signal stage.
		if trigger == "ark_wave":
			return
		used = []
		options = range(pool.size())
	var pick: int = options[randi() % options.size()]
	used.append(pick)
	GameState.flags[used_key] = used
	var text: String = fill(tr(str(pool[pick])), {"name": GameState.flags.get("patch_name", "Lumi")}.merged(vars))
	if stage_override >= 0:
		_pass[text] = true
	_queue.append({"text": text, "stage": st if stage_override < 0 else stage_override})
	if trigger in ONCE:
		_queue.back()["once"] = "wren_" + trigger
	# A quick purchase can leave the frame repair or first hire receipt
	# waiting beneath the menu. Let the player see it before WREN reacts.
	if trigger in ["signal_up", "robot_built"]:
		_queue.back()["after_story"] = true


## {key} substitution in one pass: a robot's chosen name is inserted as typed, never scanned again.
static func fill(template: String, vars: Dictionary) -> String:
	var out := ""
	var i := 0
	while i < template.length():
		var a := template.find("{", i)
		var b := template.find("}", a + 1) if a >= 0 else -1
		if b < 0:
			break
		var key := template.substr(a + 1, b - a - 1)
		out += template.substr(i, a - i) + (str(vars[key]) if vars.has(key) else template.substr(a, b + 1 - a))
		i = b + 1
	return out + template.substr(i)


## [clarity] One line at a time: her next line waits until the bar has shown the one before it
## (toasts go ahead of speech on the bar, so her own timer alone let lines pile up and get dropped).
func _bar_busy() -> bool:
	# Boarding and story shots own the radio. Flight cues such as the
	# failed climb go straight to Subtitles. Ordinary calls wait here.
	if Subtitles.film_holds_toasts or Subtitles.race_holds:
		return true
	var s: Subtitles = Subtitles.current
	if CdFinds.reading_first_card(world):
		return true
	if not is_instance_valid(s):
		return false
	# The bar would insert speech ahead of the rest of a long notice.
	# Give its remaining pages the same turn as its first one.
	if _since_start_s >= 0.0 and s.needs_bar():
		return true
	return s.is_busy("wren") or s.is_busy("glim") \
		or (not _queue.is_empty() and _queue[0].get("after_story", false) and s.is_busy("toast:story"))


func _stale(l: Dictionary) -> bool:
	var k: Variant = l.get("keep")
	return k is Callable and (k as Callable).is_valid() and not bool((k as Callable).call())


func _room_for_moment() -> bool:
	return _cooldown <= 0.0 and _queue.is_empty() and not _bar_busy() \
		and is_instance_valid(Subtitles.current) and Subtitles.current.guide_ready()


## One radio window after a film or a landing. WREN is here even before
## his tower is up. The first slot belongs to the usual priority order.
func after_scene() -> void:
	_return_s = Subtitles.PACE_WINDOW_S


func _space_messages(delta: float) -> void:
	var bar := Subtitles.current
	if not is_instance_valid(bar) or bar.world != world:
		return
	# Cine, the look back, old TVs and HubHop all reserve the bar.
	# The first seed and the old finale just lower it with the HUD.
	if Subtitles.film_holds_toasts or (Subtitles.scene_up() and StoryScene.busy(world)):
		if _resting and bar.hushed():
			bar.hush(0.0)  # the next film owns its cue times
		_resting = false
		_since_start_s = -1.0
		_last_start = bar.starts_total
		after_scene()
		return
	if _return_s <= 0.0:
		return
	if not bar.line_done.is_connected(_word_read):
		bar.line_done.connect(_word_read)
	# A landing title may already cover the first page. Record the
	# start before waiting, and count only time on the visible bar.
	var paused := not bar.visible or Loader.active or bar.hushed()
	if _last_start != bar.starts_total:
		_last_start = bar.starts_total
		_since_start_s = 0.0
	elif not paused and _since_start_s >= 0.0:
		_since_start_s = _since_start_s + delta if bar.needs_bar() else -1.0
	if paused:
		return
	_resting = false
	# Drain a long welcome even at the longest subtitle setting.
	if _return_s > delta or (_queue.is_empty() and not bar.needs_bar()):
		_return_s = maxf(0.0, _return_s - delta)
		if _return_s == 0.0:
			_since_start_s = -1.0
			bar.line_done.disconnect(_word_read)


## Only after the final page. Pausing here keeps every waiting line in
## priority order, with its receipt and the full time to read it.
func _word_read(speaker: String) -> void:
	var bar := Subtitles.current
	if not is_instance_valid(bar) or bar.world != world or Subtitles.film_holds_toasts or Subtitles.scene_up():
		return
	if _since_start_s < 0.0 or not Subtitles.is_paced({"speaker": speaker}):
		return
	var remaining := RETURN_GAP_S - _since_start_s
	_since_start_s = -1.0
	if remaining > 0.0 and not bar.hushed():
		_resting = true
		bar.hush(remaining)


func _process(delta: float) -> void:
	_space_messages(delta)
	_cooldown = maxf(0.0, _cooldown - delta)
	_chatter_t = maxf(0.0, _chatter_t - delta)
	var modal: bool = world != null and world.has_method("any_modal_open") and bool(world.call("any_modal_open"))
	while not _queue.is_empty() and _stale(_queue[0]):  # [v6story] a step line that came too late
		_queue.pop_front()
	var crashed := _gantry_due()
	if crashed and not modal and _cooldown <= 0.0 and (_queue.is_empty() or not _queue[0].get("gantry", false)):
		_gantry_report()
		if not _queue.is_empty() and _queue.back().get("gantry", false):
			_queue.push_front(_queue.pop_back())
	# These optional moments never queue behind a scene or block a new job.
	if _garden_s > 0.0:
		_garden_s -= delta
		if _garden_s > 0.0 and _garden_s < 15.0 and not modal and _room_for_moment():
			var sites := OrbitSites.of(world)
			_garden_call(sites.purpose.site if sites and sites.purpose else -1)
	if _yard_sale_s > 0.0:
		_yard_sale_s -= delta
		if not _working_across_wend():
			_yard_sale_s = 0.0
		elif _yard_sale_s > 0.0 and not modal and _room_for_moment():
			_yard_sale_s = 0.0
			GameState.flags["wren_yard_sale"] = true
			speak(tr("I can hear your crew from orbit, Lumi. The yard scale just rang."), stage())
	if _growth_s > 0.0:
		_growth_s -= delta
		if modal or not world or (world.has_method("any_screen_open") and world.any_screen_open()):
			_growth_s = 0.0
		elif _growth_s > 0.0 and _room_for_moment():
			_growth_s = 0.0
			if _growth_map_ready() and Settings.binding("open_globe", Settings.last_input_pad):
				GameState.flags["wren_growth_map"] = true
				speak(tr("Remember that first blade of grass, Lumi? Look at your map now [%s].") % Settings.glyph("open_globe"), stage())
	# "Half charged. You're glowing" came before "Lumi? There you are." in the wreck: she finds him first.
	var waits: bool = crashed and not _queue.is_empty() and not _queue[0].get("gantry", false)
	if _cooldown <= 0.0 and not _queue.is_empty() and not modal and not waits and not _bar_busy():  # [v2guide] nothing during modals
		var l: Dictionary = _queue.pop_front()
		if not l.has("once") or Once.take(str(l["once"])):  # [O196] a once line is spent as it is spoken
			line_started.emit(l["text"], int(l["stage"]))
			var cue: Callable = l.get("cue", Callable())
			if cue.is_valid() and awake():
				cue.call()
			_cooldown = Subtitles.total_time(str(l["text"]), Subtitles.hold_now()) + 0.6  # [intro2] the line is fully read before the next
	# Idle remark once per idle stretch.
	if world and world.patch:
		var idle: float = world.patch._idle_time
		if idle > 50.0 and not _idle_said:
			_idle_said = true
			say("idle", 1.0)
		elif idle < 1.0:
			_idle_said = false
