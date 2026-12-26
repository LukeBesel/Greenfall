class_name PlanetNews
extends Node
## An occasional report from a different, already charted planet.
## Time belongs to this visit. Only a report that starts on the bar is saved.

const DATA := "res://data/planet_news.json"
const FIRST_S := 300.0
const BETWEEN_S := 660.0
const QUIET_S := 10.0
const POLL_S := 1.0

var _voice: Wren
var _world: Node
var _here := ""
var _flags: Dictionary
var _reports: Array[Dictionary] = []
var _clock := 0.0
var _wait := FIRST_S
var _queued := false


func _ready() -> void:
	name = "PlanetNews"
	_voice = get_parent() as Wren
	_world = _voice.world
	_here = PlanetSteps.planet()
	_flags = GameState.flags
	_read(Economy.read_json(DATA) if FileAccess.file_exists(DATA) else {})


func _read(data: Dictionary) -> void:
	_reports.clear()
	var planets: Variant = data.get("planets")
	var rows: Variant = planets.get(_here) if planets is Dictionary else null
	if rows is Array:
		for row: Variant in rows:
			if row is Dictionary and row.get("id") is String and row.get("text") is String and row.get("from") is String \
					and str(row.id).begins_with("news_" + _here + "_") and not str(row.text).strip_edges().is_empty():
				_reports.append(row)
	set_process(not _reports.is_empty())


func _eligible(row: Dictionary) -> bool:
	if row.id in GameState.flags.get("wren_steps", []) or row["from"] == _here:
		return false
	var k := Homeward.planet_index(str(row["from"]))
	return k >= 0 and Homeward.planet_open(k) and Homeward.discovered(k)


func _settled() -> bool:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_world) \
			or not _world.is_inside_tree() or _world.is_queued_for_deletion() \
			or _world.get("wren") != _voice or _voice.world != _world or _voice.is_queued_for_deletion() \
			or Loader.active or _world.get("launching") == true or PlanetSteps.planet() != _here:
		return false
	var card := _world.get("objectives") as Objectives
	return is_instance_valid(card) and not card.chain.is_empty() and card.step >= card.chain.size()


## A note left half finished at a different base should not silence this one.
func _favour(site: int) -> bool:
	if _world.get_tree().get_first_node_in_group(&"town_favour_busy"):
		return true
	match _here:
		"tidewell":
			var book: Dictionary = GameState.flags.get("tw_fun", {}).get("favours", {})
			return book.get("open", "") != "" or not book.get("thanks", []).is_empty()
		"anvil":
			var record: Dictionary = GameState.flags.get("anvil_fun", {}).get("favours", {}).get(str(site), {})
			return record.get("begun", false) and not record.get("done", false)
		"rime":
			# The active pennant knows its key until Lumi leaves its yard.
			for host: Node in _world.get_tree().get_nodes_in_group("planet_fun"):
				var pieces: Variant = host.get("pieces")
				var note: Node = pieces.get("favours") as Node if pieces is Dictionary else null
				if is_instance_valid(note):
					var entry: Dictionary = GameState.flags.get("rime_fun_favours", {}).get(note.get("_key"), {})
					if entry.has("row") and not entry.get("done", false):
						return true
	return false


func _working(card: Objectives, sites: OrbitSites) -> bool:
	if card._hold > 0.0 or card._chapter_due >= 0 or card._visiting_yard >= 0 or card._ending_now() \
			or WorldParcels.offer or MuseumGuide.offer or BloomFinale.wrapping_up:
		return true
	var site := sites.purpose.site if sites.purpose else -1
	if (site > 0 and not HubPlan.woken(site)) or _favour(site):
		return true
	# Automatically accepted requests count ordinary play indefinitely.
	# A timed request or a specific task on Lumi's card has priority.
	if not Contracts.auto_accept:
		for slot: Dictionary in GameState.flags.get("contracts", {}).get("slots", []):
			if slot.get("state") == "active":
				return true
	if not card._home_route.is_empty():
		return card._home_route.get("type") != "planet_pct"
	var gi := card._goal_index()
	if gi < 0:
		return false
	var goal: Dictionary = card.goals().chain[gi]
	if goal.has("trail") or goal.get("key") in ["hubs_woken", "hubs_seen"]:
		return true
	var job: Dictionary = card._launch_work(str(goal.get("id", "")))
	return job.get("cue") in ["request", "claim", "release", "assembling"] or job.get("requests", false)


func _clear(waiting: int) -> bool:
	var bar := Subtitles.current
	if InputGuard.away or not _voice.heard() or _voice.queued() != waiting or _voice._cooldown > 0.0 or not GameState.flags.get("wren_briefed", false) \
			or not is_instance_valid(bar) or bar.is_queued_for_deletion() or bar.world != _world \
			or not _voice.line_out.is_connected(bar.show_line) or Subtitles.chat_up or not bar.story_toast_ready():
		return false
	var sites := OrbitSites.of(_world)
	if not is_instance_valid(sites) or (sites.hop and sites.hop.flying) or _world.get_tree().paused or _world.get("building") == true \
			or StoryScene.taken(_world) or Races.on_screen(_world) or CdFinds.reading_first_card(_world):
		return false
	var here := Homeward.planet_index(_here)
	if here < 0 or Homeward.current_planet() != here:
		return false
	var pilot := _world.get("patch") as Patch
	if pilot and (pilot.cine_hold or pilot.thermal.needs_gauge()):
		return false
	var home := HomewardDirector.of(_world)
	var juno := GlimDirector.of(_world)
	var chat := _world.get_node_or_null("Banter") as Banter
	if juno and (juno._moment or (juno.panel and juno.panel.is_open) or (juno.scan and juno.scan.active())):
		return false
	if (home and (home._busy or not home._queue.is_empty())) or (chat and not chat.playing.is_empty()) \
			or Surprises.on(_world) != "":
		return false
	return not _working(_world.get("objectives") as Objectives, sites)


func _process(delta: float) -> void:
	if _reports.is_empty() or _queued or delta <= 0.0:
		return
	if InputGuard.away:
		_clock = 0.0
		_wait = maxf(_wait, QUIET_S)
		return
	_clock += delta
	if _clock < POLL_S:
		return
	var dt := minf(_clock, 2.0 * POLL_S)
	_clock = 0.0
	if not _settled() or not is_same(_flags, GameState.flags):
		_flags = GameState.flags
		_wait = FIRST_S
		return
	# Only the last ten seconds need the full screen, job and radio checks.
	if _wait <= QUIET_S and not _clear(0):
		_wait = QUIET_S
		return
	_wait -= dt
	if _wait > 0.0:
		return
	for row: Dictionary in _reports:
		if _eligible(row):
			var line := tr(str(row.text))
			if line.strip_edges().is_empty():
				continue
			_queued = true
			_voice.speak(line, _voice.stage(), false, _keep.bind(row), _said.bind(str(row.id), line))
			return
	_wait = 60.0  # A newly charted source can open another report later.


## Another direction, a flight or a new task can arrive before WREN runs.
func _keep(row: Dictionary) -> bool:
	if _settled() and is_same(_flags, GameState.flags) and _clear(1) and _eligible(row):
		return true
	_queued = false
	_wait = QUIET_S
	return false


func _said(key: String, line: String) -> void:
	_queued = false
	_wait = QUIET_S
	var bar := Subtitles.current
	if not is_same(_flags, GameState.flags) or not is_instance_valid(bar) or bar.world != _world \
			or bar._cur.get("speaker") != "wren" or bar._cur.get("line") != line:
		return
	var said: Array = GameState.flags.get("wren_steps", [])
	if key not in said:
		said.append(key)
		GameState.flags["wren_steps"] = said
	_wait = BETWEEN_S
