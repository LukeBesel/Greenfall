class_name CleanMarks
extends Node3D
## Something new at each "Clean N%" step, on every planet: the number on the card is also a thing in the
## world. data/planets/<id>/marks.json: {"marks": [{"id", "pct" (0..1), "site", "wren" or "juno" or "lumi": the
## line when it is first seen}]}; the thing itself is planet/planets/<id>/marks/<mark id>.gd (CleanMark).
## How to add one: docs/CLEAN_MARKS.md.
##
## A mark whose base is far away waits there, new, until Lumi comes: the card's step is done either way.
## Its optional "call" is said once, to invite him over.
## A save already past a mark finds it standing, without the moment. So does one whose robots passed several
## while the player was away: only the highest of those keeps its moment.
## Saved: GameState.flags["clean_marks"] = {"top": the highest share seen, "seen": [ids], "own": {id: {..}},
## "wait": [ids whose moment is still to come], "called": [ids], "planet": id}.
## Dev: --mark=<id> (tools/mark_preview.gd).

const STATE: String = "clean_marks"
const LINES: Array[String] = ["wren", "juno", "lumi"]
const TICK_S: float = 0.33
## Stands within NEAR_M of Lumi, freed past FREE_M. A base's own buildings come at 420 m.
const NEAR_M: float = 250.0
const FREE_M: float = 380.0
## Within this of stand_point() he sees it happen (a row's "see" replaces it).
const SEE_M: float = 90.0
## A mark this near its base stands on that base's ground: it waits until the base is built.
const BASE_M: float = 200.0
## After a load: what is passed in this time counts as passed while away, and nothing plays.
const SETTLE_S: float = 25.0
## Between two moments, and between two invitations (seconds of free play).
const GAP_S: float = 90.0
const CALL_GAP_S: float = 240.0
const LINE_S: float = 1.2      # the eye first, then the line
const LINE_WAIT_S: float = 20.0  # the step's own notice comes at the same time: the line waits for it, so long at most
const MAX_PLAY_S: float = 60.0  # a longer play() goes on, but no longer holds up the others
## Air this many times thicker than usual (Rime's ice fog, Tidewell's sea fog) hides a low mark: its moment waits
## until the fog is over, so long at most.
const FOG: float = 1.45
const FOG_WAIT_S: float = 260.0

var world: Node
var planet: String = ""
var dir: String = ""
var marks: Dictionary = {}      # id -> CleanMark, in the order of their shares
var playing_id: String = ""     # whose moment it is
var clock: float = 0.0          # seconds of free play since the load

var _t: float = 0.0
var _rows: Dictionary = {}      # id -> row
var _planning: bool = false
var _next: float = SETTLE_S
var _next_call: float = SETTLE_S
var _batch: Array[String] = []  # passed since the load, while SETTLE_S runs
var _play: CleanMark
var _play_t: float = 0.0
var _play_run: int = 0
var _play_over: bool = false
var _line_said: bool = false
var _fog_t: float = 0.0         # so long a moment has waited for clear air


func _init() -> void:
	add_to_group(Surprises.GROUP)


## A mark's moment is on: the game's other small surprises wait (Surprises).
func surprise_on() -> bool:
	return playing_id != ""


## After OrbitSites (the bases' places, the junk keep-out), before the first trash is laid (slice_orbit.gd).
static func attach(p_world: Node) -> CleanMarks:
	var m := CleanMarks.new()
	m.name = "CleanMarks"
	m.world = p_world
	p_world.add_child(m)
	var s: OrbitSites = OrbitSites.of(p_world)
	var dev: Node = DevHooks.tool("mark_preview").new() if DevHooks.has("mark") else null
	if s != null and s.sm != null:
		var id: String = s.sm.planet_id
		var other: String = str(dev.call("folder")) if dev != null else ""
		if other != "":
			m.setup(id, Economy.read_json(other + "/marks.json"), other + "/")
		else:
			m.setup(id, PlanetFiles.read(id, "marks.json"), "res://planet/planets/%s/marks/" % id)
	if dev != null:
		dev.set("marks", m)
		m.add_child(dev)
	return m


static func of(p_world: Node) -> CleanMarks:
	return p_world.get_node_or_null("CleanMarks") as CleanMarks if p_world != null else null


func setup(p_planet: String, data: Dictionary, p_dir: String) -> void:
	planet = p_planet
	dir = p_dir
	_rows = _read(data)
	_planning = true
	for id: String in _rows:
		_make(id)
	_planning = false
	set_process(not marks.is_empty())


## The rows that can be used, by share. A bad one is left out with a warning.
func _read(data: Dictionary) -> Dictionary:
	var good: Array[Dictionary] = []
	var ids: Array[String] = []
	var list: Variant = data.get("marks", [])
	if not list is Array:
		push_warning("[marks] %s: \"marks\" is not a list" % planet)
		return {}
	for v: Variant in list:
		var row: Dictionary = v if v is Dictionary else {}
		var id: String = str(row.get("id", ""))
		var pct: Variant = row.get("pct")
		if not id.is_valid_filename() or id in ids or not (pct is float or pct is int) or float(pct) <= 0.0 or float(pct) > 1.0:
			push_warning("[marks] %s: left out, needs an id of its own and a pct above 0, up to 1: %s" % [planet, str(v).left(120)])
			continue
		if row.has("site") and not (row["site"] is float or row["site"] is int):
			push_warning("[marks] %s: %s left out, its site is no number" % [planet, id])
			continue
		ids.append(id)
		good.append(row.duplicate(true))
	good.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["pct"]) < float(b["pct"]))
	var out: Dictionary = {}
	for row: Dictionary in good:
		out[str(row["id"])] = row
	return out


## A new node for a mark, planned. Without a script it is only its line, wherever Lumi is unless a base is named.
func _make(id: String) -> void:
	var row: Dictionary = _rows[id]
	var m: CleanMark = null
	var path: String = dir + id + ".gd"
	if ResourceLoader.exists(path):
		var gd := load(path) as GDScript
		var made: Variant = gd.new() if gd != null and gd.can_instantiate() else null
		m = made as CleanMark
		if m == null:
			push_warning("[marks] %s does not load as a CleanMark: only its line is left" % path)
			if made is Node:
				(made as Node).free()
	if m == null:
		m = CleanMark.new()
		row.get_or_add("site", -1)
	m.name = id.to_pascal_case()
	m.id = id
	m.pct = float(row["pct"])
	m.def = row
	m.marks = self
	m.world = world
	var s: OrbitSites = OrbitSites.of(world)
	if s != null and s.sm != null and m.site() >= s.sm.sites.size():
		push_warning("[marks] %s: %s left out, there is no base %d" % [planet, id, m.site()])
		m.free()
		marks.erase(id)
		return
	add_child(m)
	marks[id] = m
	m.plan()


# --- What the save keeps ---------------------------------------------------------------------------

static func st() -> Dictionary:
	if not GameState.flags.get(STATE) is Dictionary:
		GameState.flags[STATE] = {"top": 0.0, "seen": [], "own": {}}
	return GameState.flags[STATE]


static func state_of(id: String) -> Dictionary:
	var s: Dictionary = st()
	if not s.get("own") is Dictionary:
		s["own"] = {}
	var own: Dictionary = s["own"]
	if not own.get(id) is Dictionary:
		own[id] = {}
	return own[id]


static func _ids(key: String) -> Array:
	var s: Dictionary = st()
	if not s.get(key) is Array:
		s[key] = []
	return s[key]


## Its share has been reached (for good, also when the share falls again).
func reached(id: String) -> bool:
	return marks.has(id) and str(st().get("planet", "")) == planet \
		and (marks[id] as CleanMark).pct <= float(st().get("top", 0.0)) + Homeward.SHARE_EPS


# --- The share -------------------------------------------------------------------------------------

## The planet's clean share as the card counts it. Cheap: SiteManager keeps the sum until land changes.
func share() -> float:
	var s: OrbitSites = OrbitSites.of(world)
	return Goals.earned_departure(s.sm, s.planet_fraction()) if s != null and s.sm != null else 0.0


## Marks passed since the last look get their moment, one at a time: of several at once only the highest
## does. Everything a save has passed without a moment waiting (an older save, a mark added to the game
## later) is taken as seen.
func note_share(now: float) -> void:
	var s: Dictionary = st()
	var first: bool = str(s.get("planet", "")) != planet
	if first:
		s["planet"] = planet
		s["top"] = 0.0
	var was: float = float(s.get("top", 0.0))
	if now <= was and not first and clock > 0.0:
		return
	s["top"] = maxf(was, now)
	var seen: Array = _ids("seen")
	var wait: Array = _ids("wait")
	if clock > SETTLE_S:
		_batch.clear()
	var passed: bool = false
	for id: String in marks:
		if not reached(id) or id in seen or id in wait:
			continue
		if first or (marks[id] as CleanMark).pct <= was + Homeward.SHARE_EPS:
			seen.append(id)
		else:
			passed = true
			_batch.append(id)
			wait.append(id)
	if not passed:
		return
	var top_id: String = _batch.back()
	for id: String in _batch:
		if id != top_id and id in wait:
			wait.erase(id)
			seen.append(id)
	_batch.assign([top_id])
	print("[marks] %s reached at %.1f%%" % [top_id, float(s["top"]) * 100.0])


# --- Every tick ------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_t += delta
	if _t < TICK_S:
		return
	var dt: float = _t
	_t = 0.0
	if not world_up():
		return
	# Behind the loading picture only what the save has is put up: it stands before the picture goes.
	var more: bool = _stand_near(lumi_at()) if Loader.active else tick(dt)
	if more:
		_t = TICK_S  # more to put up: one a frame


## One look round. True: another mark near Lumi still has to be put up.
func tick(dt: float) -> bool:
	note_share(share())
	if play_free():
		clock += dt
	var pos: Vector3 = lumi_at()
	var more: bool = _stand_near(pos)
	_moments(pos, dt)
	return more


func world_up() -> bool:
	return world.get("building") != true and is_instance_valid(_lumi()) and _lumi().is_inside_tree()


func lumi_at() -> Vector3:
	return _lumi().global_position


func _lumi() -> Patch:
	return world.get("patch") as Patch


func _dist(m: CleanMark, pos: Vector3) -> float:
	var at: Variant = m.stand_point()
	return (at as Vector3).distance_to(pos) if at is Vector3 else 0.0


func _sees(m: CleanMark, pos: Vector3) -> bool:
	return _dist(m, pos) < float(m.def.get("see", SEE_M))


## The base's buildings and ground are there, if it stands on them.
func can_stand(m: CleanMark) -> bool:
	var at: Variant = m.stand_point()
	if m.site() < 0 or not at is Vector3 or (at as Vector3).distance_to(m.site_xf().origin) > BASE_M:
		return true
	var p: SitePrefab = m.sites().sm.prefab(m.site())
	return p != null and p.is_built and p.is_inside_tree()


func _stand_near(pos: Vector3) -> bool:
	var did: bool = false
	for id: String in marks.keys():
		if not reached(id):
			continue
		var m: CleanMark = marks[id]
		var d: float = _dist(m, pos)
		if m.standing:
			if d > FREE_M:
				_take_down(id)
			else:
				m.tend(pos)
		elif d < NEAR_M and can_stand(m) and not (id in _ids("wait") and _sees(m, pos)):  # right before his eyes: only with its moment
			if did:
				return true
			did = true
			_stand(m)
	return false


func _stand(m: CleanMark) -> void:
	m.plan()
	m.stand()
	m.standing = true


## Freed whole, so that nothing of a play() still waiting runs on. A fresh one takes its place.
func _take_down(id: String) -> void:
	(marks[id] as CleanMark).queue_free()
	_make(id)


# --- The moments -----------------------------------------------------------------------------------

func _moments(pos: Vector3, dt: float) -> void:
	if playing_id != "":
		_play_on(dt)
		return
	var wait: Array = _ids("wait")
	if wait.is_empty() or not (clock >= _next or clock >= _next_call) or not quiet():
		return
	for id: String in marks:
		var m: CleanMark = marks[id]
		if clock >= _next and id in wait and reached(id) and _sees(m, pos) and can_stand(m) and _can_say(m):
			if _fog_t < FOG_WAIT_S and foggy():
				_fog_t += dt
				return
			_fog_t = 0.0
			_start(m)
			return
	for id: String in marks:
		var m: CleanMark = marks[id]
		if clock >= _next_call and id in wait and reached(id) and str(m.def.get("call", "")) != "" and not id in _ids("called") and not _sees(m, pos):
			_ids("called").append(id)
			_next_call = clock + CALL_GAP_S
			m.tell(tr(str(m.def["call"])))
			return


func foggy() -> bool:
	var w: PlanetWeather = PlanetWeather.of(world)
	return w != null and w.thickness() > FOG


## Seen from here on, also when he leaves or quits in the middle of it.
func _start(m: CleanMark) -> void:
	_ids("wait").erase(m.id)
	_ids("seen").append(m.id)
	print("[marks] %s plays" % m.id)
	playing_id = m.id
	_play = m
	_play_t = 0.0
	_play_over = false
	_line_said = false
	_play_run += 1
	if not m.standing:
		_stand(m)
	_run(m, _play_run)


## Never awaited: with the mark freed in the middle of play() this never comes back.
func _run(m: CleanMark, run: int) -> void:
	await m.play()
	if run == _play_run:
		_play_over = true


func _play_on(dt: float) -> void:
	_play_t += dt
	var gone: bool = not is_instance_valid(_play) or _play.is_queued_for_deletion()
	if not gone and not _line_said and _play_t >= LINE_S and (_line_free() or _play_t >= LINE_S + LINE_WAIT_S):
		_line_said = true
		_say(_play)
	if gone or (_line_said and (_play_over and not _chatting(playing_id) or _play_t > MAX_PLAY_S)):
		playing_id = ""
		_play = null
		_next = clock + GAP_S


## Nothing is on the message bar or due there, and the mark's script has no line of its own up.
func _line_free() -> bool:
	var bar := Subtitles.current
	return (not is_instance_valid(bar) or not bar.needs_bar()) and not _chatting(playing_id)


## Its own line is still up in the thought bubble (CleanMark.chat).
func _chatting(id: String) -> bool:
	var b := world.get_node_or_null("Banter") as Banter
	return b != null and str(b.playing.get("id", "")) == "mark_" + id


## A line of WREN's waits for his tower.
func _can_say(m: CleanMark) -> bool:
	var w: Wren = world.get("wren") as Wren
	return str(m.def.get("wren", "")) == "" or (w != null and w.awake())


func _say(m: CleanMark) -> void:
	for who: String in LINES:
		var text: String = tr(str(m.def[who])) if str(m.def.get(who, "")) != "" else ""
		if text == "":
			continue
		if who == "wren":
			m.say(text)
		elif not m.chat([{who: text}]) and who == "juno":  # small talk switched off: the message bar has it
			m.tell(text)
		return


## Lumi is in the player's hands: no loading, screen, film, launch or flight.
func play_free() -> bool:
	if Loader.active or StoryScene.busy(world) or world.get("launching") == true or world.get("building") == true:
		return false
	if world.has_method("any_screen_open") and bool(world.call("any_screen_open")):
		return false
	var s: OrbitSites = OrbitSites.of(world)
	return s == null or s.hop == null or not s.hop.flying


## And he stands on the ground, nobody talks and no other small surprise is on: a moment would be seen.
func quiet() -> bool:
	if not play_free() or Subtitles.scene_up():
		return false
	var lumi: Patch = _lumi()
	if lumi == null or lumi.cine_hold or lumi.thermal.needs_gauge() or (lumi.sphere_motor != null and not lumi.sphere_motor.grounded):
		return false
	var sled := lumi.get_node_or_null("HoverSled") as HoverSled
	if sled != null and sled.mounted:
		return false
	var banter := world.get_node_or_null("Banter") as Banter
	if banter != null and not banter.playing.is_empty():
		return false
	var wren := world.get("wren") as Wren
	if wren != null and wren.queued() > 0:
		return false
	var juno := GlimDirector.of(world)
	if juno != null and (juno._moment or (juno.panel != null and juno.panel.is_open)):
		return false
	var bar := Subtitles.current
	return (not is_instance_valid(bar) or not bar.needs_bar()) and Surprises.on(world) == ""


# --- A mark's tools -------------------------------------------------------------------------------

## Trash already laid there (none at a load: this comes first) moves off, as for a building placed later. Only
## floating trash already laid stays where it is: on water this holds from plan() on, never later.
func keep_free(key: String, xf: Transform3D, half: Vector2) -> void:
	var s: OrbitSites = OrbitSites.of(world)
	if not _planning or s == null or s.so == null or s.so.globe == null:
		return
	var ko: YardKeepOut = s.so.globe.outskirts_keep_out()  # the start yard's own on a planet of towns
	if ko != null:
		ko.add_world(key, [[xf, Rect2(-half, half * 2.0)]], true)
		s.sweep_ground(xf.origin, half.length() + 12.0)


## Marked as a free build, so a bale beside it does not take E.
func use_at(mark: CleanMark, xf: Transform3D, words: Variant, on_use: Callable, radius: float) -> Node3D:
	var n := Node3D.new()
	mark.put(n, xf)
	var use := world.get("interactables") as Interactables
	if use != null:
		var text: Variant = words if words is Callable else (words as String) % "E"
		use.mark_build(use.register(n, radius, text, on_use), true)
	return n


func drop_use(n: Node3D) -> void:
	var use := world.get("interactables") as Interactables
	if use != null:
		use.unregister(n)
