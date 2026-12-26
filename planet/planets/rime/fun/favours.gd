extends "res://planet/planets/rime/fun/piece.gd"
## A note on a pennant and three numbered stands at each of six yards. No card, clock or
## exclusive job. A visit owns only the scenery and interaction anchors. The save owns the
## contents of all six tables, including anything in hand when Lumi flew away.

const Rules := preload("res://planet/planets/rime/fun/favour_rules.gd")
const Words := preload("res://planet/planets/rime/fun/favour_words.gd")
const Props := preload("res://planet/planets/rime/fun/favour_props.gd")
const Ground := preload("res://planet/planets/rime/fun/bot_ground.gd")
const PATH := "res://planet/planets/rime/fun/favours.json"
const OFFSETS := [Vector2(-2.4, 0), Vector2.ZERO, Vector2(2.4, 0), Vector2(-1.2, 2.8)]
const NOTE := 3
const TRIES := 160
const PER_POLL := 4
const HINT_S := 6.0
const HINT_AGAIN_S := 240.0

var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PATH))
var words := Words.new()
var _owner_flags: Dictionary
var _key := ""
var _site := -1
var _candidate := -1
var _anchors: Array[Node3D] = []
var _trays: Array[Node3D] = []
var _load: Node3D
var _visit := 0
var _welcome := 0.0
var _hint_t := 0.0
var _told: Dictionary = {}


func _wake() -> void:
	_owner_flags = GameState.flags


func _after_story() -> bool:
	var card := world.get("objectives") as Objectives
	return card != null and not card.chain.is_empty() and card.step >= card.chain.size()


## Some notes hang out before the story is over (favours.json "opens": from this step, and up to that
## one), so that there is something to do between two long chapters.
func _open(key: String) -> bool:
	if key == "" or _after_story():
		return key != ""
	var span: Array = (cfg.get("opens", {}) as Dictionary).get(key, [])
	var card := world.get("objectives") as Objectives
	if span.is_empty() or card == null or card.chain.is_empty():
		return false
	var from := _step_of(card, str(span[0]))
	var to := _step_of(card, str(span[1])) if span.size() > 1 else card.chain.size()
	return from >= 0 and card.step >= from and card.step < to


static func _step_of(card: Objectives, id: String) -> int:
	for i: int in card.chain.size():
		if str((card.chain[i] as Dictionary).get("id", "")) == id:
			return i
	return -1


func _available() -> bool:
	return _clear() and (_after_story() or _open(_key if _site >= 0 else _at(site_near(float(cfg["visit_m"])))))


## Nothing else has the stage. The first step of a chapter only invites, so a note may hang out beside
## the ones in "beside".
func _clear() -> bool:
	if not is_same(GameState.flags, _owner_flags) or stage_taken():
		return false
	var trail := trail_step()
	if trail != "" and not trail in (cfg.get("beside", []) as Array):
		return false
	var player := lumi() as Patch
	return (player == null or not player.cine_hold) and not Races.on_screen(world) and not Surprises.holds(world)


func _at(site: int) -> String:
	for key: String in cfg["sites"]:
		if int(cfg["sites"][key]) == site:
			return key
	return ""


func _tend() -> void:
	if not is_same(GameState.flags, _owner_flags) or not (_after_story() or (_open(_key) if _site >= 0 else cfg.has("opens"))):
		if _site >= 0:
			_leave()
		return
	if _site >= 0 and lumi().global_position.distance_to(hubs[_site] * terrain.R) > float(cfg["leave_m"]):
		_leave()
	if not _clear():
		_drop()
		return
	if not _anchors.is_empty():
		_carry()
	if land != null and not bool(land.call("is_settled")):
		return
	var site := site_near(float(cfg["visit_m"]))
	if site < 0:
		return
	if _site >= 0 and site != _site:
		_leave()
	if _site < 0:
		var fav := _at(site)
		if fav == "" or not woken(site) or not _open(fav):
			_point_to_next()
			return
		_key = fav
		_site = site
		_candidate = int(_record().get("spot", -1))
	if _anchors.is_empty():
		_look()
	elif _done():
		_point_to_next()
	elif not _told.has(_key):
		_welcome += POLL_S
		if _welcome >= 3.0:
			_told[_key] = true
			say(tr("A note from the crew. Look for the red pennant."), "hint")


## From a base with nothing (more) to do: where the next note hangs. Each is named once a visit, one at a
## time. With none open the hint is kept for later.
func _point_to_next() -> void:
	_hint_t += POLL_S
	if _hint_t < HINT_S:
		return
	for key: String in cfg["sites"]:
		var site := int(cfg["sites"][key])
		if not _told.has("to_" + key) and woken(site) and _open(key) and not bool(state.get(key, {}).get("done", false)):
			_told["to_" + key] = true
			_hint_t = -HINT_AGAIN_S
			say(tr("The crew at %s left a note on a red pennant.") % HubPlan.hub_name("rime", site), "hint")
			return


func _record() -> Dictionary:
	return state.get(_key, {})


func _done() -> bool:
	return bool(_record().get("done", false))


func _row() -> Array:
	return _record().get("row", Rules.FIRST[_key])


# --- The yard ------------------------------------------------------------------------------------

## Save the index of a deterministic search, never a transform from another globe. On each visit
## recheck the old pitch first. New buildings may have taken it. No state depends on its location.
func _look() -> void:
	var up := hubs[_site]
	var pad := Transform3D(SphereGrid.frame(up), ground(up))
	var sites := Ground.sites(self)
	if sites != null:
		var yard: SitePrefab = sites.sm.prefab(_site)
		if yard == null or not yard.is_built:
			return
		pad = yard.global_transform
	var reach := TargetReach.for_world(world)
	for trial: int in PER_POLL:
		if _candidate < 0 or _candidate >= TRIES:
			_candidate = 0
		var m := lerpf(float(cfg["near_m"]), float(cfg["far_m"]), float(_candidate) / (TRIES - 1))
		var angle: float = _candidate * 2.399963 + _site
		var offset := Vector3(sin(angle), 0, cos(angle)) * m
		if RimeHubSite._off_lane(offset.x, offset.z) > 6.2:
			var frames := _frames(pad * offset, pad.origin, reach)
			if not frames.is_empty():
				_stand(frames)
				return
		_candidate += 1


## A small level patch for each table, with a clear place to stand in front. Snow can be higher
## than the terrain here. Use the very same ground probes as Rime's snow robots.
func _frames(at: Vector3, pad: Vector3, reach: TargetReach) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	var up := at.normalized()
	var front := (pad - at).slide(up).normalized()
	var right := up.cross(front).normalized()
	if front == Vector3.ZERO or (land != null and bool(land.call("line_near", up, 5.0))):
		return []
	for q: Vector2 in OFFSETS:
		var spot := at + right * q.x + front * q.y
		var dir := spot.normalized()
		var cell := grid.cell_at(dir)
		if cell < 0 or cells.state[cell] == 5 or cells.is_dirty(cell) or (keep_out != null and keep_out.blocks(dir)):
			return []
		var floor_hit := Ground.floor_at(self, spot)
		if floor_hit.is_empty() or (floor_hit["normal"] as Vector3).dot(dir) < 0.95:
			return []
		var p: Vector3 = floor_hit["pos"]
		if not Ground.open_air(self, p, 1.15) or not Ground.no_station(self, p, 4.0):
			return []
		var face := front.slide(dir).normalized()
		var frame := Transform3D(Basis(dir.cross(face), dir, face), p)
		for x: float in [-0.55, 0.55]:
			for z: float in [-0.29, 0.29]:
				var foot := Ground.floor_at(self, frame * Vector3(x, 0, z))
				if foot.is_empty() or absf(((foot["pos"] as Vector3) - p).dot(dir)) > 0.16:
					return []
		var approach := Ground.floor_at(self, p + face * 1.15)
		if approach.is_empty() or absf(((approach["pos"] as Vector3) - p).dot(dir)) > 0.4:
			return []
		if not Ground.open_air(self, approach["pos"] as Vector3, 0.55):
			return []
		out.append(frame)
	if reach != null and reach.reach(out[1].origin + front * 1.15) != "":
		return []
	return out


func _stand(frames: Array[Transform3D]) -> void:
	for k: int in frames.size():
		var anchor := Props.post() if k == NOTE else Props.stand(k)
		add_child(anchor)
		anchor.global_transform = frames[k]
		_anchors.append(anchor)
		usable(anchor, float(cfg["reach_m"]), _prompt.bind(k), _press.bind(k, _visit), _enabled.bind(k, _visit))
	_refresh()


func _refresh() -> void:
	for old: Node3D in _trays:
		old.free()
	_trays.clear()
	for k: int in 3:
		var tray := Props.tray(_key, _row(), k)
		_anchors[k].add_child(tray)
		_trays.append(tray)
	Props.set_done(_anchors[NOTE], _done())
	_drop()
	_carry()


## Only the model travels on Lumi. A race, a flight or leaving the yard puts it away.
func _carry() -> void:
	if _anchors[NOTE].global_position.distance_to(lumi().global_position) > 12.0:
		_drop()
	elif _load == null:
		_load = Props.carried(_key, _row())
		if _load != null:
			lumi().add_child(_load)
			_load.position = Vector3(0, 1.25, 0)


func _drop() -> void:
	if is_instance_valid(_load):
		_load.free()
	_load = null


func _leave() -> void:
	_drop()
	_visit += 1
	for anchor: Node3D in _anchors:
		unusable(anchor)
		anchor.queue_free()
	_anchors.clear()
	_trays.clear()
	_key = ""
	_site = -1
	_welcome = 0.0


func _exit_tree() -> void:
	_drop()
	if is_instance_valid(world) and is_instance_valid(world.get("interactables")):
		for anchor: Node3D in _anchors:
			if is_instance_valid(anchor):
				unusable(anchor)


# --- Notes and moves -----------------------------------------------------------------------------

func _enabled(k: int, visit: int) -> bool:
	if visit != _visit or k < 0 or k >= _anchors.size() or (k != NOTE and _done()):
		return false
	return _anchors[k].global_position.distance_to(lumi().global_position) < 4.0 and _available()


func _prompt(k: int) -> String:
	if _done():
		return tr("read the thank-you note")
	if k == NOTE or not _record().has("row"):
		return tr("read the crew's note")
	return words.action(_key, _row(), k)


func _press(k: int, visit: int) -> void:
	if not _enabled(k, visit):
		return
	_told[_key] = true
	if _done():
		say(words.thanks(_key))
		return
	if not _record().has("row"):
		state[_key] = {"spot": _candidate, "row": (Rules.FIRST[_key] as Array).duplicate()}
		keep()
		k = NOTE
	if k == NOTE:
		say(words.note(_key))
		sound("ui_page")
		return
	if not Rules.move(_key, _row(), k):
		say(words.note(_key), "hint")
		sound("ui_refused")
		return
	var record := _record()
	record["spot"] = _candidate
	record["done"] = Rules.complete(_key, _row())
	keep()
	if _done():
		# A save or a second interaction triggered by the wallet must see the completed job.
		var reward := int(cfg["reward"])
		GameState.award_scaled_cubes(float(reward))
		say("%s   %s" % [words.thanks(_key), L10nFmt.reward("cubes", reward)])
		sound("ui_new")
		_told.erase("next")
		_welcome = 0.0
	else:
		sound("ui_place")
	_refresh()
