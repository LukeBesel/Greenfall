extends Node3D
## The fitters' breakfast round after Pipe Bend wakes. This node is a single
## low-priority handle. Never move or unregister the original repair handles.
## Save only the next stop and metres of warmth along the *existing* pipe.

const Job := preload("res://planet/planets/rime/jobs/rime_job.gd")
const Props := preload("res://planet/planets/rime/jobs/pulse_props.gd")
const SITE := 15
const KEY := "pulse_walk"
const RACK := "pipe_toast_rack"
const START := 0
const COIL := 6
const RETURN := 7
const DONE := 8
const REACH := 2.65
const COIL_REACH := 4.8

var _job: Job
var _book: Interactables
var _stops: Array
var _marks := PackedFloat32Array([0.0])
var _coil: Vector3
var _mat: ShaderMaterial
var _words: Dictionary
var _next := -1
var _front := 0.0
var _rack := false
var _poll := 0.0
var _invited := false
var _way := ""  # the direction given last, taken back once it is old
var _approaching := false


## No entry on old saves, even on a fully repaired pipe. A check is a
## checkpoint only once Lumi touches the warm joint, never just on arrival.
static func stage(s: Dictionary) -> int:
	var n: Variant = s.get("next", START)
	if not (n is int or n is float) or not is_finite(float(n)) or n < START or n > DONE:
		return START
	return int(n) if float(n) == floorf(float(n)) else START


static func resume_front(s: Dictionary, marks: PackedFloat32Array) -> float:
	var i := stage(s)
	if i <= START or i > COIL:
		return 0.0
	var m: Variant = s.get("m")
	if not (m is int or m is float) or not is_finite(float(m)):
		return marks[i - 1]
	return clampf(float(m), marks[i - 1], marks[i])


static func advance(s: Dictionary, stop: int, warm: bool) -> bool:
	if stop < START or stop >= DONE or stop != stage(s):
		return false
	if stop > START and stop <= COIL and not warm:
		return false
	s["next"] = stop + 1
	s.erase("m")
	return true


## 153 m of pipe in about two minutes, then a walk back to the rack.
## If Lumi gets there first the heat closes the gap. It waits at each joint.
static func flow(at: float, goal: float, near_handle: bool, delta: float) -> float:
	return move_toward(at, goal, (1.55 if near_handle else 1.15) * maxf(delta, 0.0))


func setup(job: Job, stops: Array, joints: PackedFloat32Array, end_m: float, coil: Vector3, mat: ShaderMaterial) -> void:
	visible = false
	_job = job
	_stops = stops
	_marks.append_array(joints)
	_marks.append(end_m)
	_coil = coil
	_mat = mat
	_words = PlanetFiles.read("rime", "pulse_walk.json")
	if _words.get("checks", []).size() != COIL - 1:
		set_process(false)
		return
	_book = job.world.get("interactables") as Interactables
	var entry := _book.register(self, REACH, _prompt, _use, _enabled)
	entry["low"] = true


func _exit_tree() -> void:
	Subtitles.withdraw(_way)
	if is_instance_valid(_book):
		_book.unregister(self)


func _free_to_walk() -> bool:
	if Loader.active or InputGuard.away or PlanetCfg.current_or() != "rime" or not HubPlan.woken(SITE):
		return false
	var world := _job.world
	if not is_instance_valid(world) or world.get("building") == true or world.get("launching") == true:
		return false
	var frame := world.get_node_or_null("HubFrame") as HubFrame
	var sites := OrbitSites.of(world)
	if frame == null or frame.hub != SITE or frame._switching or frame._pinned or sites == null:
		return false
	if (sites.hop != null and sites.hop.flying) or (sites.sled != null and sites.sled.mounted):
		return false
	var base := sites.purpose
	if base == null or base.site != SITE or base.planet != "rime" \
			or not is_instance_valid(base.jobs) or base.jobs != _job.jobs \
			or base.jobs.get("game") != _job or base.jobs.get("_laying_out") != false:
		return false
	# Let the last thaw and the whole wake play out first.
	if base.title_node() != null or (base.moment != null and base.moment.playing()) \
			or _mat.get_shader_parameter("calm") != 1.0:
		return false
	var pilot := _job.lumi() as Patch
	if not is_instance_valid(pilot) or pilot.cine_hold or pilot.hands_busy or pilot.has_meta("aboard") or not pilot.carried.is_empty():
		return false
	var story := world.get("objectives") as Objectives
	if story != null and story.step >= 0 and story.step < story.chain.size() and story.chain[story.step].has("trail"):
		return false
	return not (_job.reading() or StoryScene.taken(world) or Races.on_screen(world) or Surprises.holds(world))


## The live rack, or its original point on the same patch of ground after
## collection. Never spawn a second find. The first lever covers old saves
## where even the marked hex is gone.
static func rack_point(host: Treasures, world: Node, spots: Variant) -> Vector3:
	if not is_instance_valid(host) or not host.is_inside_tree() or host.is_queued_for_deletion() \
			or host.world != world or host.planet != "rime" or host.hub_index != SITE:
		return Vector3.INF
	# An uncollected rack may be buried. The saved coordinates alone never
	# give away a find or make the round finish at an invisible object.
	if not Treasures.is_kept(RACK):
		for item: Dictionary in host.placed:
			if item.get("id") != RACK:
				continue
			var obj: Variant = item.get("node")
			if is_instance_valid(obj) and obj is Node3D and obj.is_inside_tree() \
					and not obj.is_queued_for_deletion() and obj.is_visible_in_tree() and host._shown(item):
				return obj.global_position
		return Vector3.INF
	if not (spots is Dictionary and spots.get(RACK) is Dictionary):
		return Vector3.INF
	var spot: Dictionary = spots[RACK]
	var pos: Variant = spot.get("pos")
	if spot.get("hub") != SITE or not pos is Array or pos.size() < 3:
		return Vector3.INF
	for i: int in 3:
		if not (pos[i] is int or pos[i] is float) or not is_finite(float(pos[i])):
			return Vector3.INF
	return host.to_global(Vector3(float(pos[0]), float(pos[1]), float(pos[2])))


func _target(s: Dictionary) -> void:
	_next = stage(s)
	_front = resume_front(s, _marks)
	if _next == DONE:
		visible = false
		set_process(false)
		return
	if _next == RETURN:
		var frame := _job.world.get_node("HubFrame") as HubFrame
		var at := rack_point(frame.node("Treasures") as Treasures, _job.world, GameState.flags.get("treasure_spots"))
		_rack = at.is_finite()
		global_position = at if _rack else (_stops[0] as Node3D).global_position
		_approaching = _distance() > 20.0
	elif _next == COIL:
		global_position = _coil
	else:
		global_position = (_stops[_next] as Node3D).global_position
	visible = _next != COIL


func _process(delta: float) -> void:
	_poll -= delta
	if _poll <= 0.0:
		_poll = 0.2
		if not _free_to_walk():
			visible = false
			_next = -1
			return
		var saved := HubPlan.job_peek(SITE, KEY)
		if _next != stage(saved):
			_target(saved)
		if _next == DONE:
			return
		if not _invited and (_next != START or _distance() < 25.0):
			_invited = true
			_guide(tr(str(_words["hint"])) if _next == START else "")
		elif _next == RETURN and _approaching and _distance() < 12.0:
			# After collection there is no glint to steer by on the last few metres.
			_approaching = false
			if _distance() > REACH and _rack and Treasures.is_kept(RACK):
				_guide("")
	if _next < 1 or _next > COIL or InputGuard.away or Loader.active:
		return
	var gap := _distance()
	var goal := _marks[_next]
	var old := _front
	_front = flow(_front, goal, gap < 5.0, delta)
	# Checkpoint whole metres en route, then exactly at the joint. Never
	# write through a stale handle as the pilot changes planets.
	if floori(old) != floori(_front) or (old < goal and _front >= goal):
		if not _free_to_walk():
			_next = -1
			visible = false
			return
		var s := HubPlan.job_peek(SITE, KEY)
		if stage(s) != _next:
			return
		s["m"] = _front
	_mat.set_shader_parameter("front", _front + 0.35)
	_mat.set_shader_parameter("heat", 0.34 if Settings.calm_light() else 0.64)
	if _next == COIL and _front >= goal and gap < COIL_REACH and _free_to_walk():
		_accept()


func _distance() -> float:
	var p := _job.lumi().global_position
	return (global_position - p).slide(p.normalized()).length()


func _enabled() -> bool:
	return visible and _next >= START and _next < DONE and _next != COIL and _free_to_walk() \
			and stage(HubPlan.job_peek(SITE, KEY)) == _next


func _warm() -> bool:
	return _next == START or _next == RETURN or _front >= _marks[_next]


func _prompt() -> String:
	# "E " and "~ " are HUD prompt types. The HUD inserts the current glyph.
	if _next == START:
		return "E   " + tr(str(_words["prompt"]))
	if _next == RETURN:
		var key := "note" if Treasures.is_kept(RACK) else "finish"
		return "E   " + tr(str(_words[key]["prompt"]))
	if not _warm():
		return "~ " + tr(str(_words["check"]["hint"])) % ceili(_marks[_next] - _front)
	return "E   " + tr(str(_words["check"]["prompt"])) % _next


func _use() -> void:
	if _enabled() and _warm() and _distance() < REACH:
		_accept()


func _accept() -> void:
	var stop := _next
	var s := HubPlan.job_state(SITE, KEY)
	if not advance(s, stop, _warm()):
		return
	_target(s)
	_invited = true
	if stop == START:
		Props.pull(_stops[0])
		_job.sound("ri_pulse_lever", "clunk", 0.85, -7.0)
		_guide(tr(str(_words["text"])))
	elif stop < COIL:
		_job.sound("ri_pulse_through", "ding", 0.82 + stop * 0.05, -9.0)
		_guide(tr(str(_words["checks"][stop - 1]["text"])))
	elif stop == COIL:
		_mat.set_shader_parameter("heat", 0.0)
		_guide(tr(str(_words["coil" if _rack else "stand"]["text"])))
	else:
		_job.sound("ri_pulse_end", "chime", 0.85, -8.0)
		if Treasures.is_kept(RACK):
			var d := Treasures.def(RACK)
			if not d.is_empty():
				if _job.world.get("doc_view") is DocumentView:
					_job.read(tr(str(d["owner"])), tr(str(d["name"])), tr(str(d["note"])))
				else:
					EventBus.toast.emit(tr(str(d["note"])), "story")
				return
		EventBus.toast.emit(tr(str(_words["finish"]["text"])), "story")


## The two pipe runs can lie across a gap. One bearing at each stop,
## including on return from a save, leaves the flight card and beam alone.
func _guide(line: String) -> void:
	var label: String
	if _next == START or (_next == RETURN and not _rack):
		label = tr(str(_words["stand"]["label"]))
	elif _next == RETURN:
		label = tr(str(Treasures.def(RACK)["name"]))
	elif _next == COIL:
		label = tr(str(_words["coil"]["label"]))
	else:
		label = tr(str(_words["checks"][_next - 1]["label"]))
	var p := _job.lumi().global_position
	var way := SphereGrid.frame(p.normalized()).inverse() * (global_position - p)
	var tip := label
	if _distance() >= REACH:
		tip += "  " + tr("%d m %s") % [roundi(_distance()), WorldEvents.compass_label(way)]
	Subtitles.withdraw(_way)
	_way = tip if line.is_empty() else line + "  " + tip
	EventBus.toast.emit(_way, "story")
