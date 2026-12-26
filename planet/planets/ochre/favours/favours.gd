extends Node3D
## A small job at each of Ochre's last six bases, from its own wake onwards.
## Each press writes a plain array in this planet's flags. The hub may go
## away between any two presses, including while Lumi holds a bag or lens.
const Rules := preload("res://planet/planets/ochre/favours/favour_rules.gd")
const Words := preload("res://planet/planets/ochre/favours/favour_words.gd")
const Ground := preload("res://planet/planets/ochre/favours/favour_ground.gd")
const Props := preload("res://planet/planets/ochre/favours/favour_props.gd")
const BUSY := &"town_favour_busy"
const REACH := 2.45
const POLL := 0.25

var _world: Node
var _site := -1
var _flag := ""
var _flags: Dictionary
var _words := Words.new()
var _row: Array
var _started := false
var _stands: Array[Node3D] = []
var _places: Array[Transform3D] = []
var _trial := 0
var _visit := 0
var _content_id := 0
var _poll := 0.0
var _introduced := false
var _reading := 0.0


static func hub(frame: Node3D, ctx: Dictionary) -> Node:
	var site: Variant = ctx.get("hub")
	var world: Variant = ctx.get("world")
	if ctx.get("planet") != "ochre" or not site is int or site not in Rules.JOBS:
		return null
	if not is_instance_valid(frame) or not frame is HubFrame or (frame as HubFrame).hub != site:
		return null
	if not world is Node or not is_instance_valid(world):
		return null
	var host := new()
	host._world = world
	host._site = site
	host._flag = "ochre_favour_%d" % site
	host._flags = GameState.flags
	host._started = host._flags.has(host._flag)
	host._row = Rules.read(site, host._flags.get(host._flag))
	frame.add_child(host)
	host.add_to_group(Surprises.GROUP)
	return host


## Story asides only ask. Looking at the card cannot start a job or make a save.
func aside() -> String:
	if not _ready_to_use() or Rules.done(_site, _row) or is_in_group(BUSY):
		return ""
	return _words.title(_site)


func _live() -> bool:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(_world) or not _world.is_inside_tree():
		return false
	if _world.is_queued_for_deletion() or not is_same(GameState.flags, _flags):
		return false
	if PlanetCfg.current_or("ochre") != "ochre" or not HubPlan.woken(_site):
		return false
	var f := get_parent() as HubFrame
	return f != null and f.hub == _site and not f._switching and not f._pinned


## Ochre can rebuild the entire base in one frame. A new content node on
## the very same SitePrefab is still a new floor and needs new probes.
func _floor_id() -> int:
	var sites := OrbitSites.of(_world)
	if sites == null:
		return get_parent().get_instance_id()
	if not is_instance_valid(sites.sm):
		return 0
	var yard := sites.sm.prefab(_site)
	if not is_instance_valid(yard) or not yard.is_built or not is_instance_valid(yard.content):
		return 0
	return yard.content.get_instance_id() if yard.content.is_inside_tree() else 0


func _available() -> bool:
	if not _live() or Loader.active or _world.get("building") == true or _world.get("launching") == true:
		return false
	var pilot: Variant = _world.get("patch")
	if not is_instance_valid(pilot) or not pilot.is_inside_tree() or pilot.has_meta("aboard"):
		return false
	if pilot is Patch:
		var lumi := pilot as Patch
		if lumi.cine_hold or lumi.hands_busy or not lumi.carried.is_empty():
			return false
	var sites := OrbitSites.of(_world)
	if sites != null and ((sites.hop != null and sites.hop.flying) or (sites.sled != null and sites.sled.mounted)):
		return false
	if sites != null and sites.purpose != null and sites.purpose.title_node() != null:
		return false
	var party := get_parent().get_node_or_null("TownEvenings") as TownEvenings
	if party != null and party.dance_t >= 0.0:
		return false
	if _world.has_method("any_modal_open") and _world.call("any_modal_open"):
		return false
	# Races.on_screen also covers YardGames and the results of either.
	return not StoryScene.taken(_world) and not Races.on_screen(_world) and not Surprises.holds(_world, self)


func _ready_to_use() -> bool:
	if _stands.size() != Rules.stands(_site) + 1 or not _available() or _floor_id() != _content_id:
		return false
	for stand: Node3D in _stands:
		if not is_instance_valid(stand) or stand.is_queued_for_deletion() or not stand.is_visible_in_tree():
			return false
	return true


func _physics_process(delta: float) -> void:
	_reading = maxf(0.0, _reading - delta)
	_poll -= delta
	if _poll > 0.0:
		return
	_poll = POLL
	_tend()


func _tend() -> void:
	var floor_id := _floor_id() if _live() else 0
	if _content_id != floor_id:
		_leave()
		_content_id = floor_id
	if floor_id == 0:
		return
	if not _waiting():
		if is_in_group(BUSY) and (not _ready_to_use() or not _near_work()):
			remove_from_group(BUSY)
		if not _introduced and not _started:
			_welcome()
		return
	if not _available() or not is_instance_valid(_world.get("interactables")):
		return
	var pilot := _world.get("patch") as Node3D
	if pilot.global_position.distance_to(global_position) > 100.0:
		return
	var land := _world.get_node_or_null("OchreLand") as OchreHinter
	if land != null and not land.is_settled():
		return
	_layout()


func _near_work() -> bool:
	var pilot := _world.get("patch") as Node3D
	# The space between two stands belongs to the walk too.
	return pilot.global_position.distance_to(global_position) < 37.0


## Keep the one invitation for a player who can see it, even if the
## last stand went up while the game was running in the background.
func _can_welcome(distance: float) -> bool:
	return not InputGuard.away and not _introduced and not _started and distance <= 55.0


func _welcome() -> void:
	var bar := Subtitles.current
	if not is_instance_valid(bar) or bar.world != _world or not _ready_to_use() or not bar.story_toast_ready():
		return
	var pilot := _world.get("patch") as Patch
	if pilot == null or pilot.thermal.needs_gauge() or Surprises.on(_world) != "":
		return
	var to_note: Vector3 = _stands[-1].global_position - pilot.global_position
	if not _can_welcome(to_note.length()):
		return
	_introduced = true
	var here := tr("%d m %s") % [roundi(to_note.length()), WorldEvents.compass_label(global_basis.inverse() * to_note)]
	_tell("%s   %s" % [_words.title(_site), here])


## Only the line being read holds other surprises. There is no deadline
## on an action, on walking away or on returning to the job.
func surprise_on() -> bool:
	return _reading > 0.0 and _live()


func _tell(line: String) -> void:
	_reading = Subtitles.duration_for(line)
	EventBus.toast.emit(line, "story")


func _waiting() -> bool:
	return _stands.size() <= Rules.stands(_site)


## Bound the work per physics tick. No prompts until every stand is there.
func _layout() -> void:
	var total := Rules.stands(_site) + 1
	_poll = 0.0
	if _places.size() < total:
		for tries: int in 3:
			var at := Ground.offset(_site, _places.size(), total, _trial)
			var place: Variant = Ground.find_stand(self, _world, _site, at, _places)
			if place is Transform3D:
				_places.append(place)
				_trial = 0
				return
			_trial += 1
			if _trial >= Ground.TRIES:
				_places.clear()
				_trial = 0
				_poll = 5.0
				return
		return
	var k := _stands.size()
	var stand := Props.stand(k, k == total - 1)
	stand.visible = false
	add_child(stand)
	stand.global_transform = _places[k]
	_stands.append(stand)
	_paint(k)
	if _waiting():
		return
	var use := _world.get("interactables") as Interactables
	for i: int in total:
		_stands[i].visible = true
		var e := use.register(_stands[i], REACH, _prompt.bind(i), _press.bind(i, _visit), _enabled.bind(i, _visit))
		e["low"] = true  # never claim the interaction ahead of a build or story target


func _paint(k: int) -> void:
	var stand := _stands[k]
	var old := stand.get_node_or_null("Tray")
	if old != null:
		old.free()
	stand.add_child(Props.display(_site, _row, k))


func _enabled(k: int, visit: int) -> bool:
	if visit != _visit or k < 0 or k >= _stands.size() or not _ready_to_use():
		return false
	var pilot := _world.get("patch") as Node3D
	if _stands[k].global_position.distance_to(pilot.global_position) >= REACH + 0.45:
		return false
	if k == Rules.stands(_site) or not _started:
		return true
	if Rules.done(_site, _row):
		return false
	if _site == Rules.LENSES and _row[k] == 2:
		return false
	if _site == Rules.BAGS:
		return _row[k] < 6 if Rules.held(_row) else _row[k] > 0
	return true


func _prompt(k: int) -> String:
	# The registry prefix is the HUD's interact token (tests/test_keys_in_text.gd).
	if Rules.done(_site, _row):
		return "E   " + tr("read the thank-you note")
	if not _started or k == Rules.stands(_site):
		return "E   " + tr("read the crew's note")
	return "E   " + _words.action(_site, _row, k)


func _press(k: int, visit: int) -> void:
	if not _enabled(k, visit):
		return
	if Rules.done(_site, _row):
		_tell(_words.thanks(_site))
		return
	if not _started or k == Rules.stands(_site):
		_started = true
		_flags[_flag] = _row.duplicate()
		_tell(_words.note(_site))
		return
	var next := Rules.move(_site, _row, k)
	if next == _row:
		EventBus.toast.emit(_words.note(_site), "hint")
		return
	var old := _row
	_row = next
	_flags[_flag] = _row.duplicate()
	var done := Rules.done(_site, _row)
	if done:
		if is_in_group(BUSY):
			remove_from_group(BUSY)
	elif not is_in_group(BUSY):
		add_to_group(BUSY)
	for j: int in Rules.stands(_site):
		if Props.changed(_site, old, _row, j):
			_paint(j)
	if done:
		_paint(Rules.stands(_site))
		_tell(_words.thanks(_site))
	var sound := "ui_new" if done else "ui_place"
	if Audio.has_sound(sound):
		Audio.play(sound, 1.0, -8.0)


func _leave() -> void:
	_visit += 1
	_reading = 0.0
	if is_in_group(BUSY):
		remove_from_group(BUSY)
	var use: Variant = _world.get("interactables") if is_instance_valid(_world) else null
	for stand: Node3D in _stands:
		if is_instance_valid(stand):
			if is_instance_valid(use):
				use.unregister(stand)
			stand.queue_free()
	_stands.clear()
	_places.clear()
	_trial = 0


func _exit_tree() -> void:
	_leave()
