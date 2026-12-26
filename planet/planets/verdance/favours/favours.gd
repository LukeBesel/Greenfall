class_name VerdanceFavours
extends Node3D
## One optional repair at a later Verdance yard. HubFrame owns the visit.
## The player's flags own only completed actions and a few candidate indices.
## Home keeps TownClock and none of these projects can move a story step.

const Rules := preload("res://planet/planets/verdance/favours/rules.gd")
const Plot := preload("res://planet/planets/verdance/favours/plot.gd")
const Objects := preload("res://planet/planets/verdance/favours/keepsakes.gd")
const Tables := preload("res://planet/planets/verdance/favours/workplaces.gd")
const BUSY := &"town_favour_busy"
const USE_M := 2.85
const POLL_S := 0.25

var _world: Node
var _site := -1
var _job: Dictionary
var _owner: Dictionary
var _yard: SitePrefab
var _use: Interactables
var _stage := -1
var _wait := 0.0
var _saying := 0.0
var _way := ""  # the direction given last
var _introduced := false
var _plot: Plot
var _trial := -1
var _places: Array[Transform3D] = []
var _indices: Array[int] = []
var _anchors: Array[Node3D] = []
var _actions := {}
var _links: Array[Dictionary] = []
var _visit := 0


static func hook(frame: Node3D, ctx: Dictionary) -> Node:
	var i := int(ctx["hub"])
	var job := Rules.for_site(i)
	if job.is_empty() or ctx.get("planet", "") != "verdance" or not is_instance_valid(ctx.get("world")):
		return null
	var host := VerdanceFavours.new()
	host._job = job
	host._site = i
	host._world = ctx["world"]
	host._owner = GameState.flags
	frame.add_child(host)
	host.add_to_group(Surprises.GROUP)
	return host


func _same_yard() -> bool:
	var frame := get_parent() as HubFrame
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(_world) \
			and not _world.is_queued_for_deletion() and is_same(_owner, GameState.flags) \
			and frame != null and frame.hub == _site and not frame._switching and not frame._pinned \
			and PlanetSteps.planet() == "verdance" and HubPlan.woken(_site)


func _available() -> bool:
	if not _same_yard() or Loader.active or not is_instance_valid(_yard) or not _yard.is_built \
			or _yard.stage != _stage or _world.get("launching") == true or _world.get("building") == true:
		return false
	var pilot := _world.get("patch") as Patch
	if not is_instance_valid(pilot) or pilot.cine_hold or not pilot.carried.is_empty() or pilot.has_meta("aboard"):
		return false
	var sites := OrbitSites.of(_world)
	if sites == null or (sites.hop and sites.hop.flying) or (sites.purpose and sites.purpose.title_node()):
		return false
	var party := get_parent().get_node_or_null("TownEvenings") as TownEvenings
	if party and party.dance_t >= 0.0:
		return false
	return not StoryScene.taken(_world) and not Races.on_screen(_world) \
			and not YardGames.on_screen(_world) and not Surprises.holds(_world, self)


## Only the beat that was just played occupies the story channel.
func surprise_on() -> bool:
	return _saying > 0.0 and _same_yard()


func aside() -> String:
	if _actions.is_empty() or not _available():
		return ""
	return tr(str(_job["title"]))


func _saved() -> Dictionary:
	return Rules.record(_owner, _job)


func _physics_process(delta: float) -> void:
	_saying = maxf(0.0, _saying - delta)
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = POLL_S
	if not _same_yard() or Loader.active:
		return
	var sites := OrbitSites.of(_world)
	if not sites or not sites.sm:
		return
	var yard: SitePrefab = sites.sm.prefab(_site)
	if not yard or not yard.is_built:
		return
	if _yard != yard or _stage != yard.stage:
		_clear()
		_yard = yard
		_stage = yard.stage
		_wait = 1.0
		return
	if _plot == null:
		_use = _world.get("interactables") as Interactables
		if not _use or not _world.get("field") is SphereField:
			return
		_plot = Plot.new()
		_plot.survey(self, _world, _site, yard)
	if _assembling() or _actions.is_empty() or not _available():
		return
	var pilot := _world.get("patch") as Patch
	var distance := pilot.global_position.distance_to(_anchors[0].global_position)
	var active := _saved().has("steps")
	if active != is_in_group(BUSY):
		if active:
			add_to_group(BUSY)
		else:
			remove_from_group(BUSY)
	# Once per visit, while the yard is quiet and the player is near the pad.
	if _near_note(distance) and not pilot.thermal.needs_gauge() and Surprises.on(_world) == "":
		var bar := Subtitles.current
		if is_instance_valid(bar) and bar.world == _world and bar.story_toast_ready():
			_introduced = true
			_tell(_direction() if active else tr("A note by the orange flag") + "   " + _bearing(0))


## Survey and assembly may continue in the background. Keep the single
## invitation until the player is back to read it.
func _near_note(distance: float) -> bool:
	return not InputGuard.away and not _introduced and distance < 55.0


## Put the note back first. At Tank Hill the finished window box also
## stays in town, at its original station even though the tools are gone.
func _assembling() -> bool:
	var count := 1 if _saved().get("done", false) else 4
	if _places.size() < count:
		_look(_places.size())
		return true
	if _anchors.size() < count:
		_put(_anchors.size())
		return true
	if _anchors.size() == 1 and _job["id"] == "vf_tap" and _trial < Plot.TRIES:
		if _places.size() == 1:
			_look(3)
		else:
			_put(3)
	return false


func _look(slot: int) -> void:
	var old: Variant = _saved().get("spots", [])
	var i := _trial
	if i < 0 and old is Array and slot < old.size() and (old[slot] is int or old[slot] is float):
		i = int(old[slot])
	if i < 0 or i >= Plot.TRIES:
		i = 0
	var q := Plot.candidate(_site, slot, i)
	var spot: Variant = _plot.try_at(q, _places, i >= 128)
	_wait = 0.0
	if spot != null:
		_places.append(spot)
		_indices.append(i)
		_trial = -1
		return
	_trial += 1
	# Running out of room for the window box must never remove a readable note.
	if _trial >= Plot.TRIES and _anchors.is_empty():
		# The town may still be changing. Do not erase a half-finished repair.
		_clear()
		_wait = 8.0


func _put(station: int) -> void:
	var k := _anchors.size()
	# Wait for Lumi to step off the footprint when a save loads him here.
	var pilot := _world.get("patch") as Patch
	if not is_instance_valid(pilot) or pilot.global_position.distance_to(to_global(_places[k].origin)) < 1.65:
		return
	var anchor := Node3D.new()
	anchor.transform = _places[k]
	add_child(anchor)
	_anchors.append(anchor)
	var kind := str(_job["stands"][station])
	var saved := _saved()
	var prop := Objects.build(kind, saved) if k == 0 else Tables.build(kind, saved.get("done", false) == true)
	prop.name = "Object"
	anchor.add_child(prop)
	_solid(anchor, kind)
	var flag := MeshInstance3D.new()
	flag.name = "Flag"
	flag.mesh = CrewFinds._flag()
	flag.scale = Vector3.ONE * 1.55
	flag.position = Vector3(-1.0 if k else 1.07, -0.11, -0.18)
	flag.hide()
	anchor.add_child(flag)
	var e := _use.register(anchor, USE_M, _prompt.bind(k), _press.bind(k, _visit, ""), _enabled.bind(k, _visit))
	_links.append(e)
	e["low"] = true  # a job, a build or a ride always wins the button
	if saved.get("done", false) or _anchors.size() == 4:
		_obstacles(true)
		_refresh()
	_wait = 0.0


func _solid(anchor: Node3D, kind: String) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	var shape := BoxShape3D.new()
	match kind:
		"tree": shape.size = Vector3(0.31, 1.53, 0.31)
		"clock", "nest", "whistle", "compass": shape.size = Vector3(0.5, 2.0, 0.5)
		"board": shape.size = Vector3(2.15, 2.2, 0.2)
		"piano": shape.size = Vector3(1.65, 1.12, 0.78)
		"tap": shape.size = Vector3(1.3, 0.9, 1.12)
		"valve": shape.size = Vector3(0.85, 1.0, 0.51)
		_: shape.size = Vector3(1.39, 0.97, 0.74)
	var hit := CollisionShape3D.new()
	hit.shape = shape
	hit.position.y = shape.size.y * 0.5
	body.add_child(hit)
	anchor.add_child(body)


func _obstacles(on: bool) -> void:
	var so := _world.get("orbit") as SliceOrbit if is_instance_valid(_world) else null
	var crew: SphereCrew = so.crews.crew if so and so.crews else null
	if not crew:
		return
	var footprints := []
	if on:
		for anchor: Node3D in _anchors:
			footprints.append([crew.surface.up_at(anchor.global_position), 1.12])
	crew.set_obstacles(str(_job["id"]), footprints, false)


func _refresh() -> void:
	_actions.clear()
	for step: Dictionary in Rules.choices(_job, _saved()):
		_actions[int(step["at"])] = step
	for k: int in _anchors.size():
		# A queued use of the previous label must not advance another step.
		_links[k]["use"] = _press.bind(k, _visit, _shown(k))
		(_anchors[k].get_node("Flag") as MeshInstance3D).visible = _actions.has(k)


func _thanks(k: int) -> bool:
	return k == 0 and _actions.is_empty() and _saved().get("done", false) == true


func _enabled(k: int, visit: int) -> bool:
	if _visit != visit:
		return false
	if _actions.is_empty():
		return _thanks(k) and _available()
	return (k == 0 or _actions.has(k)) and _available()


func _prompt(k: int) -> String:
	var label: String
	if _actions.has(k):
		label = tr(str(_actions[k]["prompt"]))
	else:
		label = tr("read the thank-you note") if _thanks(k) else tr("read the repair note")
	# Registry marker only. HUD._prompt_text resolves the current device
	# and binding. A preformatted button here makes the HUD drop the line.
	return "E   " + label


func _bearing(k: int) -> String:
	var pilot := _world.get("patch") as Patch
	var way := _anchors[k].position - to_local(pilot.global_position)
	return tr("%d m %s") % [roundi(way.length()), WorldEvents.compass_label(way)]


## Pick the nearest legal next action, leaving all valid flags up.
func _direction() -> String:
	var pilot := _world.get("patch") as Patch
	var best := -1
	var nearest := INF
	for k: int in _actions:
		var dist := _anchors[k].global_position.distance_squared_to(pilot.global_position)
		if dist < nearest:
			best = k
			nearest = dist
	if best < 0:
		return ""
	var action := tr(str(_actions[best]["prompt"]))
	return action if nearest < USE_M * USE_M else action + "   " + _bearing(best)


## Quick hands finish the next step while this one's line still waits for the bar: the older direction goes.
func _tell(line: String) -> void:
	_saying = 4.0
	Subtitles.withdraw(_way)
	_way = "" if _actions.is_empty() else line  # the note at the end stays, it is no direction
	EventBus.toast.emit(line, "story")


func _shown(k: int) -> String:
	# A queued request for directions cannot turn into a second closing line.
	if _thanks(k):
		return "thanks"
	return str(_actions[k]["id"]) if _actions.has(k) else ""


func _press(k: int, visit: int, shown: String) -> void:
	if shown != _shown(k) or not _enabled(k, visit):
		return
	_introduced = true
	if not _actions.has(k):
		_tell(tr(str(_job["body"])) if _thanks(k) else _direction())
		return
	var first := not _saved().has("steps")
	if not Rules.take(_owner, _job, k, shown):
		return
	var saved := _saved()
	saved["spots"] = _indices.duplicate()
	_refresh()
	var done := bool(saved["done"])
	if done or shown in ["vf_kite_down", "vf_nest_roof", "vf_tap_water"]:
		_replace(0, Objects.build(str(_job["stands"][0]), saved))
	if done and shown == "vf_tap_pour":
		_replace(k, Tables.build("plants", true))
	if done:
		if is_in_group(BUSY):
			remove_from_group(BUSY)
		_tell(tr(str(_job["body"])))
		Audio.play("ui_new")
	else:
		if not is_in_group(BUSY):
			add_to_group(BUSY)
		var note := tr(str(_job["text"])) + "\n" if first else ""
		_tell(note + _direction())
		Audio.play("ui_page" if first else "ui_place")


func _replace(k: int, model: Node3D) -> void:
	var root := _anchors[k]
	var old := root.get_node("Object")
	root.remove_child(old)
	old.queue_free()
	model.name = "Object"
	root.add_child(model)


func _clear(leaving: bool = false) -> void:
	_visit += 1
	Subtitles.withdraw(_way)
	_way = ""
	if is_in_group(BUSY):
		remove_from_group(BUSY)
	if not _anchors.is_empty():
		_obstacles(false)
	for anchor: Node3D in _anchors:
		if is_instance_valid(_use) and is_instance_valid(anchor):
			_use.unregister(anchor)
		if not leaving and is_instance_valid(anchor):
			anchor.queue_free()
	_anchors.clear()
	_links.clear()
	_actions.clear()
	_indices.clear()
	_places.clear()
	_plot = null
	_trial = -1


func _exit_tree() -> void:
	_clear(true)
