class_name LateRadio
extends Node
## One observation on the way from the last story step to a clean planet.
## Sample the ground, not the card. The card can be on a side job, and a paid
## departure or a saved best percentage isn't a change the player just saw.

const POLL_S := 0.25
const QUIET_S := 8.0
# Two percentage points in one sample is a survey jump, not a passing crew.
const JUMP := 0.02

var _world: Node
var _cues: Array[Dictionary] = []
var _clock := 0.0
var _last := -1.0
var _pending := -1
var _queued := -1
var _quiet := 0.0


func _ready() -> void:
	_world = get_parent()
	var g := _world.get("goals") as Goals
	if g != null:
		_cues = schedule(PlanetSteps.planet(), g.chain)
	set_process(not _cues.is_empty())


## Percentage rows may already have ordinary lines. Only paired radio_at
## entries are these calls. The key stays the same if the wording changes.
static func schedule(planet: String, goals: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for g: Dictionary in goals:
		if g.get("type") != "planet_pct" or not g.get("radio", false):
			continue
		var marks: Array = g.get("radio_at", [])
		var lines: Array = g.get("lines", [])
		if marks.size() != lines.size():
			continue
		for i: int in marks.size():
			var at := float(marks[i])
			if at > 0.5 and at < 1.0 and not str(lines[i]).strip_edges().is_empty():
				out.append({"at": at, "line": lines[i], "key": "late_radio_%s_%d" % [planet, roundi(at * 100.0)]})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.at) < float(b.at))
	return out


func _reset() -> void:
	_last = -1.0
	_pending = -1
	_quiet = 0.0


func _sample() -> void:
	var card := _world.get("objectives") as Objectives
	var sites := OrbitSites.of(_world)
	if Loader.active or _world.get("launching") == true or not sites or (sites.hop and sites.hop.flying) \
			or not card or card.chain.is_empty() or card.step < card.chain.size():
		_reset()
		return
	var share := sites.planet_fraction()
	var before := _last
	_last = share
	# No backlog on Continue, changing base, an abrupt survey correction or
	# the final clean cell. Only WREN's actual delivery touches the save.
	if before < 0.0 or share >= 1.0 - Homeward.SHARE_EPS or absf(share - before) > JUMP + Homeward.SHARE_EPS:
		_pending = -1
		_quiet = 0.0
		return
	if _pending >= 0 and share + Homeward.SHARE_EPS < float(_cues[_pending].at):
		_pending = -1
		_quiet = 0.0
	if share <= before:
		return
	for i: int in _cues.size():
		var c: Dictionary = _cues[i]
		if before + Homeward.SHARE_EPS < float(c.at) and share + Homeward.SHARE_EPS >= float(c.at):
			_pending = -1 if c.key in GameState.flags.get("wren_steps", []) else i
			_quiet = 0.0


func _can_talk(voice: Wren) -> bool:
	if InputGuard.away or not voice or not voice.heard() or not GameState.flags.get("wren_briefed", false):
		return false
	var card := _world.get("objectives") as Objectives
	if card._hold > 0.0 or card._chapter_due >= 0 or card._visiting_yard >= 0:
		return false
	var bar := Subtitles.current
	return is_instance_valid(bar) and bar.world == _world and not Subtitles.chat_up and bar.story_toast_ready() \
		and not StoryScene.taken(_world) and not Races.on_screen(_world) and not CdFinds.reading_first_card(_world)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	_clock += delta
	if _clock < POLL_S:
		return
	var dt := minf(_clock, 2.0 * POLL_S)
	_clock = 0.0
	var previous := _pending
	_sample()
	if _pending < 0 or _queued >= 0 or _pending != previous:
		return
	var voice := _world.get("wren") as Wren
	if not _can_talk(voice) or voice.queued() > 0:
		_quiet = 0.0
		return
	_quiet += dt
	if _quiet < QUIET_S:
		return
	_queued = _pending
	voice.speak(tr(str(_cues[_queued].line)), voice.stage(), false, _keep.bind(_queued), _said.bind(_queued))


## WREN can get a new direction, a film or a flight between polling and
## delivery. Relinquish the slot. A still-current line can wait in this node.
func _keep(i: int) -> bool:
	_sample()
	var voice := _world.get("wren") as Wren
	if i == _pending and _can_talk(voice) and voice.queued() == 1:
		return true
	_queued = -1
	_quiet = 0.0
	return false


func _said(i: int) -> void:
	_queued = -1
	_quiet = 0.0
	var said: Array = GameState.flags.get("wren_steps", [])
	var key: String = _cues[i].key
	if key not in said:
		said.append(key)
		GameState.flags["wren_steps"] = said
	_pending = -1
