extends "res://planet/planets/tidewell/fun_part.gd"
## The salt yard at Saltpan Landing, where the first ten minutes are played: what the salters left
## lying (fun_yard_props.gd), three surprises that come while Lumi works (a barrel with a tenant, a
## forecast, a hut with breakfast laid) and a few things to try with E. The more of the planet is
## clean, the more of the yard is put right. Nobody says by whom; the washing does.
## Saved in mine(): t (play seconds here), next (the earliest for the next surprise), seen {id: true},
## scoops, sold, robot, look (0..3), tips, knocks, heard, marks, told {id: true}.

const Props := preload("res://planet/planets/tidewell/fun_yard_props.gd")
const DATA: String = "res://planet/planets/tidewell/fun_yard.json"
const HOME: int = 0
const KEEP_M: float = 230.0    # the yard stands while Lumi is within this of it
const UNSEEN_M: float = 24.0   # a thing changes its look while he is at least this far away
const DECK_AT := Vector3(-21.0, 1.9, -13.0)  # the stilt deck (sites.gd _site_stilts)
const DECK_YAW: float = 0.6
const LOOKED: Array[String] = ["rack0", "rack1", "barrow", "nets", "boat", "line"]
## From which look on each of them is put right.
const RIGHT_AT: Dictionary = {"nets": 1, "rack0": 1, "rack1": 1, "barrow": 2, "boat": 2, "line": 3}
const HOLE := Vector3(-0.92, 0.3, -0.1)  # the hole in the upturned boat
const CRAB_MPS: float = 1.15

var root: Node3D
var _cfg: Dictionary = {}
var _things: Dictionary = {}   # id -> Node3D
var _shown: Dictionary = {}    # id -> put right?
var _building: bool = false
var _site: TideSite
var _crab: Node3D
var _crab_from := Vector3.ZERO
var _crab_way := Vector3.ZERO
var _crab_s: float = -1.0      # seconds since it left, -1 = at home or not met
var _hide: float = 0.0
var _tw: Dictionary = {}       # id -> Tween
var _lines: Array = []         # a chat that waits for a free moment
var _lines_for: float = 0.0
var _clock: float = 0.0


func _ready() -> void:
	_cfg = JSON.parse_string(FileAccess.get_file_as_string(DATA))
	EventBus.junk_scooped.connect(_on_scooped)
	EventBus.cube_made.connect(_on_bale)
	EventBus.robot_built.connect(_on_robot)
	set_process(false)


func _exit_tree() -> void:
	_clear()


func _on_scooped(_type: String, _at: Vector3) -> void:
	if fun.ready_ and fun.site() == HOME and int(mine().get("scoops", 0)) < 1000:
		mine()["scoops"] = int(mine().get("scoops", 0)) + 1


func _on_bale(_info: Dictionary) -> void:
	if fun.ready_ and fun.site() == HOME:
		mine()["bale"] = true


func _on_robot(_name: String) -> void:
	if fun.ready_ and fun.site() == HOME:
		mine()["robot"] = true


# --- Standing the yard up ---------------------------------------------------------------------------

func poll(dt: float) -> void:
	var far: float = fun.near_m(fun.pad(HOME))
	if root == null:
		if far < KEEP_M * 0.8 and not _building:
			_build()
		return
	if _building:
		return
	if far > KEEP_M or not is_instance_valid(_site):
		_clear()
		return
	_dress()
	if fun.site() != HOME:
		return
	if fun.at_ease():
		mine()["t"] = float(mine().get("t", 0.0)) + dt
	_say_waiting(dt)
	_surprise()
	_notice()


func _clear() -> void:
	set_process(false)
	for id_: String in _tw:
		if is_instance_valid(_tw[id_]):
			(_tw[id_] as Tween).kill()
	_tw.clear()
	for n: Node in _things.values():
		if fun != null and is_instance_valid(fun.world):
			fun.forget(n as Node3D)
	_things.clear()
	_shown.clear()
	_lines.clear()
	_crab = null
	_crab_s = -1.0
	if is_instance_valid(root):
		_tell_crew(false)
		root.queue_free()
	root = null


func _build() -> void:
	var prefab: SitePrefab = fun.purpose.sm.prefab(HOME)
	if prefab == null or not prefab.is_built or prefab.content == null:
		return
	_site = null
	for n: Node in [prefab.content] + prefab.content.find_children("*", "", true, false):
		if n is TideSite:
			_site = n
			break
	if _site == null:
		return
	_building = true
	var made := Node3D.new()
	made.name = "SaltYard"
	add_child(made)
	made.global_transform = prefab.global_transform
	root = made
	for k: int in (_cfg["crusts"] as Array).size():
		var c: Array = _cfg["crusts"][k]
		var crust: Node3D = Props.crust(k, Vector2(c[2], c[3]))
		crust.position = Vector3(c[0], 0.012, c[1])
		root.add_child(crust)
		await get_tree().process_frame
		if root != made:
			_building = false
			return
	for what: String in LOOKED + ["radio", "gauge", "hammock", "clutter", "hut", "crab"]:
		_stand(what)
		await get_tree().process_frame
		if root != made:
			_building = false
			return
	_uses()
	_tell_crew(true)
	_building = false
	set_process(true)


## Puts a thing in its place, in the look the yard has now.
func _stand(what: String) -> void:
	var right: bool = _look() >= int(RIGHT_AT.get(what, 9))
	var n: Node3D
	match what:
		"rack0", "rack1":
			n = Props.rack(int(what.right(1)), right)
		"barrow":
			n = Props.barrow(right)
		"nets":
			n = Props.nets(right)
		"boat":
			n = Props.boat(right)
		"line":
			n = Props.line(right)
		"radio":
			n = Props.radio()
		"gauge":
			n = Props.gauge()
		"hammock":
			n = Props.hammock()
		"clutter":
			n = Props.clutter()
		"hut":
			n = Props.hut()
		"crab":
			n = Props.crab_barrel()
	n.name = what.to_pascal_case()
	if what == "hut":
		var on: Array = _cfg["hut"]
		var turn := Basis(Vector3.UP, DECK_YAW)
		n.transform = Transform3D(turn, DECK_AT + turn * Vector3(on[0], 0, on[1]))
	else:
		var at: Array = _cfg["at"][what]
		n.transform = KitMesh.xf(Vector3(at[0], 0, at[1]), Vector3(0, float(at[2]) + (180.0 if what == "boat" and right else 0.0), 0))
	root.add_child(n)
	_things[what] = n
	_shown[what] = right
	match what:
		"hut":
			if _seen("hut"):
				(n.get_node("Door") as Node3D).rotation.y = -DOOR_OPEN
				(n.get_node("Lamp") as Node3D).visible = true
		"crab":
			_crab = n
			n.position.y = TidewellEnv.SEA_Y
			n.visible = _seen("crab")
		"gauge":
			if int(mine().get("marks", 0)) > 0:
				n.add_child(Props.lumi_mark())
		"hammock":
			for k: int in mini(int(mine().get("tips", 0)), 2):
				_drop(k, false)
		"boat":
			if not right and int(mine().get("knocks", 0)) >= 4:
				_card(false)


## The crew drives round what stands on the yard.
func _tell_crew(on: bool) -> void:
	var so: SliceOrbit = fun.world.get("orbit") as SliceOrbit if fun != null and is_instance_valid(fun.world) else null
	var crew: SphereCrew = so.crews.crew if so != null and so.crews != null else null
	if crew == null or crew.surface == null:
		return
	var solid: Array = []
	if on:
		for what: String in _things:
			if what != "hut":
				solid.append_array(SphereObstacles.circles(_things[what], crew.surface))
	crew.set_obstacles("tw_yard", solid, false)


# --- The yard comes right ------------------------------------------------------------------------------

## 0 as it was left .. 3 lived in.
func _look() -> int:
	var clean: float = fun.clean_share(HOME)
	var awake: int = 0
	for i: int in range(1, 12):
		if fun.awake(i):
			awake += 1
	var out: int = int(mine().get("look", 0))
	for k: int in (_cfg["looks"] as Array).size():
		var need: Dictionary = _cfg["looks"][k]
		if clean >= float(need.get("clean", 9.0)) or awake >= int(need["awake"]):
			out = maxi(out, k + 1)
	mine()["look"] = out
	return out


## One thing at a time, while Lumi is not beside it.
func _dress() -> void:
	var look: int = _look()
	for what: String in LOOKED:
		if bool(_shown[what]) == (look >= int(RIGHT_AT[what])):
			continue
		var old: Node3D = _things[what]
		if fun.near_m(old.global_position) < UNSEEN_M:
			continue
		if _tw.has(what) and is_instance_valid(_tw[what]):
			(_tw[what] as Tween).kill()
		fun.forget(old)
		root.remove_child(old)
		old.queue_free()
		_stand(what)
		if what == "boat":
			_use_boat()
		_tell_crew(true)
		return


## Lumi or Juno remarks on it, once each.
func _notice() -> void:
	if not _lines.is_empty() or not fun.may_speak():
		return
	for e: Array in [["nets", [{"lumi": "Somebody mended the nets."}, {"juno": "I thought that was you."}]],
			["boat", [{"juno": "The boat is the right way up."}, {"lumi": "And painted."}, {"juno": "There's a claw print in the blue."}]],
			["line", [{"lumi": "A jumper with ten sleeves."}, {"juno": "Small. But busy."}]]]:
		if bool(_shown[e[0]]) and not _told(e[0]) and fun.near_m((_things[e[0]] as Node3D).global_position) < 8.0:
			_tell(str(e[0]), e[1])
			return


func _told(what: String) -> bool:
	return bool((mine().get("told", {}) as Dictionary).get(what, false))


func _seen(what: String) -> bool:
	return bool((mine().get("seen", {}) as Dictionary).get(what, false))


func _mark(list: String, what: String) -> void:
	if not mine().get(list) is Dictionary:
		mine()[list] = {}
	(mine()[list] as Dictionary)[what] = true


## A chat that is held once a game. It waits a little for a free moment and is dropped after that.
func _tell(what: String, beats: Array) -> void:
	if _told(what):
		return
	_mark("told", what)
	_lines = beats
	_lines_for = 25.0
	_say_waiting(0.0)


func _say_waiting(dt: float) -> void:
	if _lines.is_empty():
		return
	_lines_for -= dt
	var bar: Subtitles = Subtitles.current
	if fun.at_ease() and is_instance_valid(bar) and not bar.needs_bar() and fun.chat("yard", _lines):
		_lines = []
	elif _lines_for <= 0.0:
		_lines = []


# --- The surprises ---------------------------------------------------------------------------------------

func _surprise() -> void:
	var m: Dictionary = mine()
	if float(m.get("t", 0.0)) < float(m.get("next", _cfg["first_s"])) or not _lines.is_empty() or not fun.may_speak():
		return
	var bale: bool = bool(m.get("bale", false))
	if not _seen("crab") and int(m.get("scoops", 0)) >= int(_cfg["scoops"]) and _crab_goes():
		_came_off("crab")
	elif not _seen("radio") and bale and fun.near_m((_things["radio"] as Node3D).global_position) < 34.0:
		_came_off("radio")
		_forecast()
		_tell("radio", [{"juno": "That Tuesday was twenty years ago."}, {"lumi": "I don't see any chairs."}, {"juno": "So nobody took them in."}])
	elif not _seen("hut") and (bale or bool(m.get("robot", false))) and fun.near_m((_things["hut"] as Node3D).global_position) < 21.0:
		_came_off("hut")
		_open_hut()
		_tell("hut", [{"juno": "That door just opened."}, {"lumi": "It smells of toast."}])


func _came_off(what: String) -> void:
	_mark("seen", what)
	mine()["next"] = float(mine().get("t", 0.0)) + float(_cfg["gap_s"])
	fun.spoke(30.0)


const DOOR_OPEN: float = 1.95


func _open_hut() -> void:
	var hut: Node3D = _things["hut"]
	var door: Node3D = hut.get_node("Door")
	Audio.play_at("groan" if not Audio.has_sound("tw_fun_door") else "tw_fun_door", door.global_position, 1.7, -9.0)
	var lamp: OmniLight3D = hut.get_node("Lamp")
	var full: float = lamp.light_energy
	lamp.light_energy = 0.0
	lamp.visible = true
	var tw: Tween = _tween("hut")
	tw.tween_property(door, "rotation:y", -0.35, 1.1).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.5)
	tw.tween_property(door, "rotation:y", -DOOR_OPEN, 2.2).set_trans(Tween.TRANS_SINE)
	tw.parallel().tween_property(lamp, "light_energy", full, 2.2)


func _tween(what: String) -> Tween:
	if _tw.has(what) and is_instance_valid(_tw[what]):
		(_tw[what] as Tween).kill()
	_tw[what] = create_tween()
	return _tw[what]


# --- The barrel that is taken ------------------------------------------------------------------------------

## Water deep enough for the barrel at a place on the site.
func _afloat(at: Vector3) -> bool:
	if Vector2(at.x, at.z).length() > 44.0 or _site.bed_at(at.x, at.z).x > TidewellEnv.SEA_Y - 0.22:
		return false
	for d: Vector3 in _site._decks:
		if Vector2(at.x - d.x, at.z - d.y).length() < d.z:
			return false
	return true


## One of the red barrels before Lumi turns out to be let: it gets up and moves off. False while
## there is no open water in front of him.
func _crab_goes() -> bool:
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return false
	var inv: Transform3D = root.global_transform.affine_inverse()
	var me: Vector3 = inv * fun.lumi.global_position
	var ahead: Vector3 = inv.basis * -cam.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var best: float = 0.35
	for k: int in 24:
		var way := Vector3(cos(TAU * k / 24.0), 0, sin(TAU * k / 24.0))
		var side: float = way.dot(ahead)
		if side <= best:
			continue
		for r: float in [6.0, 7.5, 9.0]:
			var from := Vector3(me.x, TidewellEnv.SEA_Y, me.z) + way * r
			var clear: bool = true
			for s: float in [0.0, 3.0, 6.0, 9.0]:
				clear = clear and _afloat(from + way * s)
			if clear:
				best = side
				_crab_from = from
				_crab_way = way
				break
	if best <= 0.35:
		return false
	_crab_s = 0.0
	_crab.visible = true
	_crab.position = _crab_from
	Audio.play_at("tidewell_fish", root.to_global(_crab_from), 1.1, -8.0)
	_tell("crab", [{"lumi": "That barrel is leaving."}, {"juno": "It has curtains, Lumi."}, {"lumi": "Sorry. Didn't know it was taken."}])
	return true


func _process(delta: float) -> void:
	_clock += delta
	if not is_instance_valid(_crab) or not _crab.visible:
		return
	var at: Vector3
	var face: Vector3
	var pace: float = 0.0
	if _crab_s >= 0.0:
		_crab_s += delta
		var gone: float = 0.0
		if _crab_s > 3.0:  # a look round first
			pace = clampf((_crab_s - 3.0) / 1.5, 0.0, 1.0)
			gone = minf((_crab_s - 3.0) * CRAB_MPS, 9.0)
			if gone >= 9.0:
				pace = 0.0
		at = _crab_from + _crab_way * gone
		face = -_crab_way  # it goes backwards, its eyes on Lumi
		if _crab_s > 25.0 and fun.near_m(root.to_global(at)) > 32.0:
			_crab_s = -1.0
	else:
		var home: Array = _cfg["at"]["crab"]
		at = Vector3(home[0], TidewellEnv.SEA_Y, home[1])
		var me: Vector3 = root.to_local(fun.lumi.global_position)
		face = Vector3(me.x - at.x, 0, me.z - at.z)
		if face.length() > 30.0 or face.length() < 0.5:
			face = Vector3(0, 0, -1)
	var far: float = fun.near_m(root.to_global(at))
	if far > 70.0:
		return
	var yaw: float = lerp_angle(_crab.rotation.y, atan2(face.x, face.z), 1.0 - exp(-delta * 1.4)) if _crab_s != 0.0 else atan2(face.x, face.z)
	_crab.position = at + Vector3(0, 0.035 * sin(_clock * 1.7) + 0.03 * pace * absf(sin(_clock * 7.0)), 0)
	_crab.rotation = Vector3(0.05 * sin(_clock * 1.3), yaw, 0.07 * sin(_clock * 1.1) + 0.09 * pace * sin(_clock * 7.0))
	# It draws in when Lumi comes close, and looks out again when he has gone.
	_hide = move_toward(_hide, 1.0 if far < 3.4 else 0.0, delta * (3.0 if far < 3.4 else 0.5))
	var crab: Node3D = _crab.get_node("Crab")
	crab.position = Vector3(0, -0.1 + 0.012 * sin(_clock * 2.3), 0.36 - 0.42 * _hide)
	(crab.get_node("ClawR") as Node3D).rotation.z = 0.25 + 0.35 * sin(_clock * 2.6) * (1.0 - _hide)
	(crab.get_node("ClawL") as Node3D).rotation.z = -0.15 - 0.12 * sin(_clock * 1.9 + 1.0) * (1.0 - _hide)


# --- Things to try -----------------------------------------------------------------------------------------

func _uses() -> void:
	fun.usable(_things["hammock"], 2.3, func() -> String: return tr("try the hammock") if int(mine().get("tips", 0)) == 0 else tr("try the hammock again"), _try_hammock, _idle.bind("hammock"))
	fun.usable(_things["gauge"], 2.0, func() -> String: return tr("measure Lumi") if int(mine().get("marks", 0)) == 0 else tr("measure Lumi again"), _measure)
	fun.usable(_things["radio"], 2.2, func() -> String: return tr("hear the forecast"), _forecast, func() -> bool: return _seen("radio") and _radio_free())
	fun.usable(_things["hut"], 2.6, func() -> String: return tr("read the note"), _read_note, func() -> bool: return _seen("hut"))
	_use_boat()


func _use_boat() -> void:
	fun.usable(_things["boat"], 2.7, func() -> String: return tr("knock on the boat") if not bool(_shown["boat"]) else tr("rock the boat"), _knock, _idle.bind("boat"))


func _idle(what: String) -> bool:
	return not (_tw.has(what) and is_instance_valid(_tw[what]) and (_tw[what] as Tween).is_running())


func _sound(name_: String, else_: String, at: Vector3, pitch: float = 1.0, db: float = -4.0) -> void:
	Audio.play_at(name_ if Audio.has_sound(name_) else else_, at, pitch, db)


## It turns over with whatever is in it, twice; then it has made up its mind about Lumi, mostly.
func _try_hammock() -> void:
	var n: int = int(mine().get("tips", 0))
	mine()["tips"] = n + 1
	var bed: Node3D = _things["hammock"].get_node("Swing")
	var at: Vector3 = bed.global_position
	_sound("tw_fun_hammock", "whoosh", at, 0.8, -10.0)
	var tw: Tween = _tween("hammock")
	var way: float = 1.0 if n % 2 == 0 else -1.0
	bed.rotation.x = 0.0
	tw.tween_property(bed, "rotation:x", 0.4 * way, 0.45).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bed, "rotation:x", -0.5 * way, 0.7).set_trans(Tween.TRANS_SINE)
	if n % 4 == 2:  # it holds
		for k: int in 4:
			tw.tween_property(bed, "rotation:x", (0.32 - k * 0.07) * way * (1.0 if k % 2 == 0 else -1.0), 0.75).set_trans(Tween.TRANS_SINE)
		tw.tween_property(bed, "rotation:x", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
		_tell("hammock2", [{"lumi": "It held. Nobody move."}])
		return
	tw.tween_property(bed, "rotation:x", (PI + 0.25) * way, 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if n < 2:
		tw.tween_callback(_drop.bind(n, true))
	tw.tween_callback(func() -> void: _sound("tw_fun_flop", "thud", at, 1.3, -8.0))
	tw.tween_property(bed, "rotation:x", (PI - 0.2) * way, 0.4).set_trans(Tween.TRANS_SINE)
	tw.tween_interval(0.7)
	tw.tween_property(bed, "rotation:x", TAU * way + 0.3 * way, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bed, "rotation:x", TAU * way - 0.15 * way, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_property(bed, "rotation:x", TAU * way, 0.5).set_trans(Tween.TRANS_SINE)
	if n == 0:
		_tell("hammock", [{"lumi": "It threw a boot at me."}, {"juno": "A right one. Those are rare."}])


## What had been lying in it: a boot, then a pillow.
func _drop(k: int, falls: bool) -> void:
	var bed: Node3D = _things["hammock"]
	var n: Node3D = Props.boot() if k == 0 else Props.pillow()
	bed.add_child(n)
	var to := Vector3(0.35, 0.0, 0.75) if k == 0 else Vector3(-0.5, 0.0, -0.8)
	var turn := Vector3(0, 0.7, PI * 0.5) if k == 0 else Vector3(0, PI - 0.3, 0)
	if k == 0:
		to.y = 0.09
	if not falls:
		n.position = to
		n.rotation = turn
		return
	n.position = Vector3(to.x, 0.95, to.z * 0.3)
	var tw: Tween = n.create_tween()
	tw.tween_property(n, "position", to, 0.42).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(n, "rotation", turn, 0.42)


## Lumi's own line among the children's.
func _measure() -> void:
	var n: int = int(mine().get("marks", 0))
	mine()["marks"] = n + 1
	var at: Vector3 = (_things["gauge"] as Node3D).to_global(Props.LUMI_MARK)
	_sound("tw_fun_scratch", "tick", at, 0.8, -5.0)
	if n == 0:
		_things["gauge"].add_child(Props.lumi_mark())
		_tell("gauge", [{"juno": "One metre thirty."}, {"lumi": "Taller than Pim was at four."}])
	elif n == 1:
		_tell("gauge2", [{"juno": "Still one metre thirty."}, {"lumi": "I felt taller."}])
	elif n == 2:
		_tell("gauge3", [{"lumi": "And on tiptoe?"}, {"juno": "You don't have toes."}])


## As many knocks come back as Lumi gave, and in the end an answer in writing.
func _knock() -> void:
	var boat: Node3D = _things["boat"]
	var at: Vector3 = boat.to_global(HOLE)
	if bool(_shown["boat"]):
		var rock: Tween = _tween("boat")
		_sound("tw_fun_creak", "hull_flex", at, 1.4, -10.0)
		for a: float in [0.05, -0.045, 0.03, -0.015, 0.0]:
			rock.tween_property(boat, "rotation:z", a, 0.5).set_trans(Tween.TRANS_SINE)
		_tell("rock", [{"lumi": "It floats."}, {"juno": "It's on blocks."}, {"lumi": "It would float."}])
		return
	var n: int = int(mine().get("knocks", 0))
	mine()["knocks"] = n + 1
	var tw: Tween = _tween("boat")
	var knocks: int = n % 3 + 1
	for k: int in knocks:
		tw.tween_callback(func() -> void: _sound("tw_fun_knock", "thunk", at, 1.25, -5.0))
		tw.tween_interval(0.3)
	tw.tween_interval(0.9)
	for k: int in knocks:
		if n == 2 and k == 2:
			tw.tween_interval(1.6)  # it had to think about the third
		tw.tween_callback(func() -> void: _sound("tw_fun_knock_back", "thunk", at, 1.9, -9.0))
		tw.tween_interval(0.26)
	if n == 0:
		_tell("knock", [{"lumi": "Something knocked back."}])
	elif n == 3:
		tw.tween_callback(_card.bind(true))


func _card(slides: bool) -> void:
	var boat: Node3D = _things["boat"]
	if boat.has_node("Card") or bool(_shown["boat"]):
		return
	var n: Node3D = Props.card()
	n.name = "Card"
	boat.add_child(n)
	var out := Vector3(HOLE.x - 0.12, HOLE.y - 0.12, HOLE.z)
	n.rotation.y = -PI * 0.5
	n.position = out
	if slides:
		n.position = out + Vector3(0.55, 0, 0)
		n.create_tween().tween_property(n, "position", out, 1.1).set_trans(Tween.TRANS_SINE)


# --- The forecast and the note -----------------------------------------------------------------------------

func _radio_free() -> bool:
	var bar: Subtitles = Subtitles.current
	return _idle("radio") and is_instance_valid(bar) and not bar.needs_bar()


static func forecasts() -> Array[String]:
	return [
		"Harbour forecast for Tuesday. High water at six. Please take the chairs in.",
		"Harbour forecast. Fog until ten. After that, the same fog.",
		"Harbour forecast. A light breeze. If you have lost a blue hat, it is on our roof.",
		"Harbour forecast. Rain in the east. We asked, and it is not ours.",
		"Harbour forecast. The tide has gone out. It did not say when it would be back.",
		"Harbour forecast. Tomorrow will be like today, but with eggs.",
	]


## The set tells what it has told since that Tuesday. Once the yard is lived in, somebody new reads it.
func _forecast() -> void:
	var n: int = int(mine().get("heard", 0))
	mine()["heard"] = n + 1
	var all: Array[String] = forecasts()
	var text: String = all[n % all.size()]
	if int(_shown["line"]) == 1 and n % 2 == 0:
		text = "Harbour forecast. Click. Click click. Clear water. Click."
	var set_: Node3D = _things["radio"]
	var needle: Node3D = set_.get_node("Needle")
	_sound("tw_fun_forecast", "radio", set_.global_position + set_.global_basis.y * 2.0, 0.9, -5.0)
	var tw: Tween = _tween("radio")
	for a: float in [0.2, -0.5, -0.2, -0.6]:
		tw.tween_property(needle, "rotation:z", a, 0.8).set_trans(Tween.TRANS_SINE)
	tw.tween_property(needle, "rotation:z", deg_to_rad(50.0), 1.0).set_trans(Tween.TRANS_SINE)
	Subtitles.say(tr(text))


func _read_note() -> void:
	fun.page(tr("ON THE TABLE"), tr("Back in ten minutes"), tr("Gone to see why the tide is late.\n\nSit down and start without us. The blue mug leaks, so drink fast. The eggs are made of tin. Nobody has noticed yet.\n\nBack in ten minutes."), "letter")
	if not _told("note"):
		fun.gift((_things["hut"] as Node3D).to_global(Props.NOTE_AT), 20.0, 3)
		_tell("note", [{"lumi": "They said ten minutes."}, {"juno": "I'll keep the toast warm."}])


# --- The preview ------------------------------------------------------------------------------------------

func _at(what: String) -> Vector3:
	return (_things[what] as Node3D).global_position


func _shot(p: Node, name_: String, what: String, from: Vector3, look := Vector3(0, 0.8, 0)) -> void:
	var n: Node3D = _things[what]
	await p.pic(name_, n.to_global(look), n.to_global(from))


## No heads-up display in the pictures: they are of the yard.
func _bare() -> void:
	for n: Node in get_tree().root.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false


func _skip(p: Node) -> void:
	mine()["t"] = float(mine().get("t", 0.0)) + 400.0
	await p.until(func() -> bool: return _lines.is_empty(), 30.0)
	await p.seconds(9.0)
	fun._quiet_until = 0.0


func demo(p: Node) -> void:
	p.say("the yard stands", await p.until(func() -> bool: return root != null and not _building, 40.0))
	if root == null:
		return
	var part: String = DevHooks.get_s("yard-pics", "all")
	if p.resuming():
		await _demo_resumed(p)
		return
	if p.pictures():
		_bare()
	var f: Transform3D = root.global_transform
	if p.pictures() and part in ["all", "yard"]:
		await p.pic("top", f * Vector3(1, 0, 0), f * Vector3(1, 44, 12))
		await p.pic("from_pod", f * Vector3(13, 0.5, 0), f * Vector3(-4, 3.4, 5))
		await p.pic("from_bin", f * Vector3(-18, 2.2, -11), f * Vector3(-5, 3.2, -1))
		await p.pic("south", f * Vector3(4, 0.5, 13), f * Vector3(0, 3.6, 2))
	print("[yard] clean share %.2f, look %d, tris %d" % [fun.clean_share(HOME), _look(), _tris()])
	await _demo_ways(p)
	await _demo_surprises(p)
	await _demo_uses(p)
	if DevHooks.has("tw-fun-save"):
		p.save_and_quit()
		return
	await p.awake_all(range(6 + 1))
	mine()["told"] = {}
	await p.stand_at(f * Vector3(-10, 0, 40), 0.1)
	var t0: float = p.now()
	await p.until(func() -> bool: return LOOKED.all(func(w: String) -> bool: return bool(_shown[w])), 25.0)
	p.say("everything is put right once six bases are awake (%.0f s)" % (p.now() - t0), LOOKED.all(func(w: String) -> bool: return bool(_shown[w])))
	if p.pictures() and part in ["all", "right"]:
		await p.pic("right_all", f * Vector3(13, 0.5, 2), f * Vector3(-2, 3.6, 4))
		await _shot(p, "right_boat", "boat", Vector3(3.4, 1.9, 1.6))
		await _shot(p, "right_line", "line", Vector3(1.2, 1.6, 3.6), Vector3(0.8, 1.5, 0))
		await _shot(p, "right_nets", "nets", Vector3(0.6, 1.9, 5.4), Vector3(0, 1.2, 0))
		await _shot(p, "right_barrow", "barrow", Vector3(1.8, 1.7, 2.6), Vector3(0, 0.4, 0))
	await p.stand_at(_at("boat"), 2.2, f * Vector3(8, 0, 2))
	p.say("the boat can be rocked: '%s'" % p.prompt(), p.prompt().contains("rock the boat"))
	await p.press()
	await p.seconds(3.0)
	# Off to another island and back: it goes and it comes again.
	if await p.fly(1):
		p.say("the yard is gone while Lumi is away", root == null)
		await p.fly(HOME)
		p.say("and stands again, in order", await p.until(func() -> bool: return root != null and not _building, 40.0) and bool(_shown["boat"]) and _seen("hut"))


func _tris() -> int:
	var n: int = 0
	for m: Node in root.find_children("*", "MeshInstance3D", true, false):
		var mesh: Mesh = (m as MeshInstance3D).mesh
		for s: int in mesh.get_surface_count():
			n += mesh.surface_get_array_index_len(s) / 3
	return n


## Nothing solid of ours within reach of a build spot, the Museum, the Pan Light or the lanes.
func _demo_ways(p: Node) -> void:
	var bad: PackedStringArray = []
	var hall: Rect2 = Museum.ground("tidewell").grow(0.8)
	var inv: Transform3D = root.global_transform.affine_inverse()
	for body: Node in root.find_children("*", "StaticBody3D", true, false):
		if _things["hut"].is_ancestor_of(body):
			continue
		var b := body as StaticBody3D
		var size: Vector3 = ((b.get_child(0) as CollisionShape3D).shape as BoxShape3D).size
		var at: Transform3D = inv * b.global_transform
		for cx: float in [-0.5, 0.0, 0.5]:
			for cz: float in [-0.5, 0.0, 0.5]:
				var q: Vector3 = at * Vector3(size.x * cx, 0, size.z * cz)
				var who: String = "%s (%.1f, %.1f)" % [b.get_parent().name, q.x, q.z]
				for nm: String in VerdanceSite.START_YARD_ANCHORS:
					var a: Vector3 = VerdanceSite.START_YARD_ANCHORS[nm][0]
					if Vector2(a.x - q.x, a.z - q.z).length() < (1.0 if nm.begins_with("lamps") else 2.4):
						bad.append(who + " by " + nm)
				if hall.has_point(Vector2(q.x, q.z)):
					bad.append(who + " on the Museum's ground")
				if Vector2(q.x - 3.0, q.z - 25.0).length() < 10.5:
					bad.append(who + " by the Pan Light")
				if absf(q.x) < 2.6 and q.z < 8.0 or absf(q.x - 2.0) < 3.6 and q.z > 10.0 or q.x > 9.0 and absf(q.z) < 1.2:
					bad.append(who + " in a lane")
	p.say("build spots, Museum, Pan Light and lanes are free %s" % ", ".join(bad), bad.is_empty())
	var home: Array = _cfg["at"]["crab"]
	p.say("the barrel's own berth is water (bed %.2f)" % _site.bed_at(home[0], home[1]).x, _afloat(Vector3(home[0], 0, home[1])))


func _demo_surprises(p: Node) -> void:
	var f: Transform3D = root.global_transform
	var part: String = DevHooks.get_s("yard-pics", "all")
	fun._quiet_until = 0.0
	await p.stand_at(f * Vector3(14, 0, 22), 6.5, f * Vector3(12, 0, 8))
	for k: int in 8:
		EventBus.junk_scooped.emit("metal", fun.lumi.global_position)
	p.say("nothing happens in the first seconds", not _seen("crab"))
	mine()["t"] = 100.0
	p.say("a barrel turns out to be taken", await p.until(func() -> bool: return _seen("crab"), 20.0))
	await p.seconds(1.5)
	if p.pictures() and part in ["all", "crab"]:
		await _shot(p, "crab_near", "crab", Vector3(0.5, 0.65, 1.7), Vector3(0, 0.15, 0.2))
		await p.pic("crab_play")
	var from: Vector3 = _crab.position
	await p.seconds(8.0)
	p.say("and moves off (%.1f m)" % from.distance_to(_crab.position), from.distance_to(_crab.position) > 3.0)
	_on_bale({})
	p.say("not the next one at once", not _seen("radio") and not _seen("hut"))
	await _skip(p)
	await p.stand_at(f * Vector3(8, 0, 0), 1.0)
	p.say("the set gives its forecast", await p.until(func() -> bool: return _seen("radio"), 30.0))
	await _skip(p)
	await p.stand_at(_at("gauge"), 4.0)
	p.say("the hut opens", await p.until(func() -> bool: return _seen("hut"), 40.0))
	await p.seconds(5.0)
	if p.pictures() and part in ["all", "hut"]:
		await _shot(p, "hut_front", "hut", Vector3(1.6, 2.2, 5.6), Vector3(0, 1.2, 0))
		await _shot(p, "hut_table", "hut", Vector3(0.55, 1.75, 1.45), Vector3(0.4, 0.75, -0.4))


func _demo_uses(p: Node) -> void:
	var f: Transform3D = root.global_transform
	var part: String = DevHooks.get_s("yard-pics", "all")
	var hut: Node3D = _things["hut"]
	fun.lumi.global_position = hut.to_global(Vector3(0.5, 0.6, 1.5))
	await p.seconds(1.5)
	p.say("the note can be read: '%s'" % p.prompt(), p.prompt().contains("read the note"))
	await p.press()
	var page: DocumentView = fun.world.get("doc_view")
	p.say("it is open", page.is_open)
	page.close_doc()
	await p.seconds(1.0)
	await p.stand_at(_at("hammock"), 1.5)
	for k: int in 3:
		p.say("hammock %d: '%s'" % [k + 1, p.prompt()], p.prompt().contains("try the hammock"))
		await p.press()
		if k == 0 and p.pictures() and part in ["all", "uses"]:
			await p.seconds(1.1)
			await _shot(p, "hammock_tips", "hammock", Vector3(1.4, 1.9, 4.2))
		await p.until(_idle.bind("hammock"), 15.0)
	p.say("a boot and a pillow lie under it", (_things["hammock"] as Node3D).find_children("*", "Label3D", true, false).size() == 1)
	if p.pictures() and part in ["all", "uses"]:
		await _shot(p, "hammock_after", "hammock", Vector3(-0.6, 1.8, -3.2), Vector3(0, 0.6, 0))
	await p.stand_at(_at("boat"), 2.1, f * Vector3(13, 0, 2))
	for k: int in 4:
		p.say("boat %d: '%s'" % [k + 1, p.prompt()], p.prompt().contains("knock on the boat"))
		await p.press()
		await p.until(_idle.bind("boat"), 15.0)
	await p.seconds(1.5)
	p.say("the lodger has answered in writing", (_things["boat"] as Node3D).has_node("Card"))
	if p.pictures() and part in ["all", "uses"]:
		await _shot(p, "boat_card", "boat", Vector3(-2.7, 1.2, 0.5), Vector3(-0.7, 0.35, 0))
	await p.stand_at(_at("gauge"), 1.5)
	p.say("gauge: '%s'" % p.prompt(), p.prompt().contains("measure Lumi"))
	await p.press()
	await p.press()
	p.say("Lumi's line is on it", int(mine()["marks"]) == 2)
	if p.pictures() and part in ["all", "uses"]:
		await _shot(p, "gauge", "gauge", Vector3(0.5, 1.7, 2.3), Vector3(0, 1.4, 0))
	await p.stand_at(_at("radio"), 1.7)
	await p.until(func() -> bool: return p.prompt().contains("forecast"), 25.0)
	p.say("forecast: '%s'" % p.prompt(), p.prompt().contains("hear the forecast"))
	var heard: int = int(mine()["heard"])
	await p.press()
	p.say("the next forecast is another one", int(mine()["heard"]) == heard + 1)
	if p.pictures() and part in ["all", "uses"]:
		await _shot(p, "radio", "radio", Vector3(0.8, 1.7, 2.3), Vector3(0, 1.3, 0))


func _demo_resumed(p: Node) -> void:
	p.say("the hut is still open", _seen("hut") and absf((_things["hut"].get_node("Door") as Node3D).rotation.y) > 1.0)
	p.say("the barrel is in its berth", _crab.visible and _crab_s < 0.0)
	p.say("boot and pillow lie there, the card is out", (_things["hammock"] as Node3D).get_child_count() >= 6 and (_things["boat"] as Node3D).has_node("Card"))
	p.say("Lumi's line is on the gauge", int(mine()["marks"]) == 2)
	await p.seconds(3.0)
	p.say("no surprise comes twice", (mine()["seen"] as Dictionary).size() == 3 and int(mine()["knocks"]) == 4)
