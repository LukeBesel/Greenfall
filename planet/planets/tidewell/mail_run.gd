extends Node3D
## The last mail: the chapter before Tidewell's harbour radio is answered. At the home base's water
## lies the old mail boat with seven letters nobody brought. Lumi gets it going and sails its round:
## Coral Reach, North Quay, the Old Ferry Dock, the Ore Barge, Pim's Hill, the big bell out at sea and
## home again. The boat's bow
## clears the lane, sunken bell buoys along it are righted so that they ring again, and sacks lost
## overboard are fished out. Nothing is timed; the boat waits wherever Lumi leaves it. The legs stand
## between the outer islands on the card, and each has its own things in the water ("finds"): lunch
## boxes, ferry seats, lamps to light, toy boats that sail round, flags for the mast.
##
## The card's steps are in route.json with "trail": "mail": part "boat" (get it going), then part
## "leg" with "leg": 0.. . Each counts in GameState.stats[key]; a leg counts its spots and its letter.
## Numbers: mail_run.json. The boat: mail_boat.gd, its lane: mail_lane.gd, looks: mail_props.gd,
## words: mail_words.gd.
## Saved: GameState.flags[STATE] = {"docks": [cell..], "lanes": [[cell..]..], "done": ["leg:spot"..],
## "read": [leg..], "at": [x, y, z], "look": [x, y, z]}.

const Boat := preload("res://planet/planets/tidewell/mail_boat.gd")
const Lane := preload("res://planet/planets/tidewell/mail_lane.gd")
const Props := preload("res://planet/planets/tidewell/mail_props.gd")
const Words := preload("res://planet/planets/tidewell/mail_words.gd")
const PATH: String = "res://planet/planets/tidewell/mail_run.json"
const STATE: String = "tw_mail"
const BOAT_STEP: String = "tw_mail_boat"
const ANSWERED: String = "tw_harbour_answered"
const POLL_S: float = 0.3
const DOCK_WITHIN_M: float = 420.0
const DOCK_TRIES: int = 3
const BESIDE_M: float = 6.2      # from a landing's middle to the boat lying at it
const AHEAD_STEPS: int = 5       # so many steps before the boat the lanes are looked for
const BACK_M: float = 700.0      # further than this from the boat, the card sends Lumi to a base by it

var hubs: Array[Vector3] = []
## Later chapters that use the boat: a route step's "part" -> the node that answers for it with
## trail_site(), trail_target(), trail_hex(), trail_way() and boat_stop(), the landing (index into
## "stops") where the boat waits for Lumi while the chapter is on, -1 for none (grove_run.gd).
const NOWHERE := "nowhere"  # a goal that comes about by itself on any shore (route.json): no marker
var parts: Dictionary = {}
var field_out: Node              # outskirts_field.gd, for what stands in the sea
var cfg: Dictionary = {}
var lane: RefCounted
var boat: Node3D
var ready_: bool = false
var left_out: bool = false       # there is no round on this sea: the later chapters are out too

var _world: Node
var _grid: SphereGrid
var _r: float = 1.0
var _state: Dictionary = {}
var _lines: Array[PackedVector3Array] = []
var _along: Array[PackedFloat32Array] = []
var _things: Dictionary = {}     # "leg:spot" or "stop:n" -> Node3D
var _rung: Dictionary = {}       # the buoys the boat is passing now
var _floats: MultiMeshInstance3D
var _floats_leg: int = -1
var _wait: float = 0.0
var _laying: bool = false
var _ashore: bool = false       # the last letter is read: Lumi leaves the wheel by himself
var _ahead: Dictionary = {}     # the round, looked for before the story asks for it


func _init() -> void:
	name = "MailRun"
	add_to_group("planet_trail")
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0 or _laying:
		return
	_wait = POLL_S
	if _world == null:
		_world = get_parent()
	if _world.get("objectives") == null or _world.get("interactables") == null or OrbitSites.of(_world) == null:
		return
	if not open():
		if _ahead.is_empty() and steps_to(BOAT_STEP) <= AHEAD_STEPS:
			_think_ahead()
		return
	if not ready_:
		_lay_out()
		return
	_tend()


# --- The story ------------------------------------------------------------------------------------

func legs() -> int:
	return (cfg["spots"] as Array).size()


func spots_of(leg: int) -> int:
	return int((cfg["spots"] as Array)[leg])


static func key_of(leg: int) -> String:
	return "tw_mail_leg_%d" % (leg + 1)


## Whether the story has come to the mail boat. Before that nothing of it is seen.
func open() -> bool:
	return GameState.flags.has(STATE) or steps_to(BOAT_STEP) <= 0


## Steps on the card before the one with this id.
func steps_to(id: String) -> int:
	var steps: Objectives = _world.get("objectives") as Objectives
	for i: int in steps.chain.size():
		if steps.chain[i].get("id") == id:
			return i - steps.step
	return 1 << 20


func _step() -> Dictionary:
	var steps: Objectives = _world.get("objectives") as Objectives
	if steps == null or steps.step >= steps.chain.size():
		return {}
	var def: Dictionary = steps.chain[steps.step]
	return def if str(def.get("trail")) == "mail" else {}


## The leg the round is on: 0 also before the boat runs, legs() when all letters are delivered.
func leg_now() -> int:
	for leg: int in legs():
		if int(GameState.stats.get(key_of(leg), 0)) < spots_of(leg) + 1:
			return leg
	return legs()


func _done(id: String) -> bool:
	return (_state["done"] as Array).has(id)


func _read(leg: int) -> bool:
	return (_state["read"] as Array).any(func(v: Variant) -> bool: return int(v) == leg)


func _count(leg: int) -> void:
	var n: int = 1 if _read(leg) else 0
	for k: int in spots_of(leg):
		n += 1 if _done("%d:%d" % [leg, k]) else 0
	GameState.stats[key_of(leg)] = n
	_keep()


func _keep() -> void:
	if boat != null:
		var at: Vector3 = boat.spot().normalized()
		var look: Vector3 = -boat.global_basis.z
		_state["at"] = [at.x, at.y, at.z]
		_state["look"] = [look.x, look.y, look.z]
	GameState.flags[STATE] = _state


## An older save that has answered the radio already, or a sea without a way: the mail is out.
func _skip() -> void:
	_laying = false
	left_out = true
	GameState.stats[BOAT_STEP] = 1
	for leg: int in legs():
		GameState.stats[key_of(leg)] = spots_of(leg) + 1
	pass_by(get_parent())
	set_process(false)


## A chapter that is left out is passed at once: its cards don't come up one after the other. When
## the card is not there yet, it is passed as soon as the step before it is done.
static func pass_by(world: Node) -> void:
	var card: Objectives = world.get("objectives") as Objectives if world != null else null
	if card == null:
		return
	_pass(card)
	card.completed.connect(func(_i: int) -> void: _pass(card))


static func _pass(card: Objectives) -> void:
	var def: Dictionary = card.current() if card.revealed else {}
	if def.has("trail") and card.value_of(def) >= card.target_of(def):
		card._catch_up()


# --- The round ------------------------------------------------------------------------------------

## A slow computer looks for the lanes for a while: it does so during the last island, and the boat
## is there as soon as the card asks for it. Nothing of this is saved or seen.
func _think_ahead() -> void:
	_laying = true
	_look_at_sea()
	var found: Dictionary = await _plan()
	if not lane.here(self):
		_laying = false
		return
	_ahead = found
	if _ahead.is_empty():
		_ahead = {"none": true}  # asked once more when it is the boat's turn
	_laying = false


func _look_at_sea() -> void:
	var globe: OrbitPlanet = _world.get("orbit").get("globe")
	_grid = globe.grid
	_r = globe.terrain.R
	lane = Lane.new()
	lane.setup(_grid, globe.cells, _r)
	if field_out != null and field_out.has_method("solid_circles_near"):
		lane.solids = field_out.solid_circles_near


func _lay_out() -> void:
	_laying = true
	_look_at_sea()
	_state = GameState.flags.get(STATE, {})
	if not _state.has("lanes"):
		if GameState.flags.get(ANSWERED, false):
			_skip()
			return
		var found: Dictionary = _ahead if _ahead.has("lanes") else await _plan()
		if not lane.here(self):
			_laying = false
			return
		if found.is_empty():
			push_warning("[tw-mail] no way over the sea; the mail is left out")
			_skip()
			return
		_state = found
	for k: String in ["done", "read"]:
		_state[k] = _state.get(k, [])
	for cells: Array in _state["lanes"]:
		_add_line(Lane.line(_grid, cells))
	_build_boat()
	GameState.flags[STATE] = _state
	ready_ = true
	_laying = false


func _add_line(pts: PackedVector3Array) -> void:
	var m := PackedFloat32Array([0.0])
	for i: int in range(1, pts.size()):
		m.append(m[i - 1] + pts[i - 1].angle_to(pts[i]) * _r)
	_lines.append(pts)
	_along.append(m)


## The moorings and the lanes between them. The lane past the big bell is one, cut in two.
func _plan() -> Dictionary:
	var stops: Array = cfg["stops"]
	var docks: Array = []
	var lanes: Array = []
	var here: int = -1
	for c: int in lane.moorings(hubs[int(stops[0])], DOCK_WITHIN_M, 1):
		here = c
	if here < 0:
		return {}
	var home: int = here
	docks.append(here)
	var halves: bool = false
	for i: int in range(1, stops.size()):
		if int(stops[i]) < 0:
			halves = true
			continue
		var tries := PackedInt32Array([home]) if int(stops[i]) == int(stops[0]) else lane.moorings(hubs[int(stops[i])], DOCK_WITHIN_M, DOCK_TRIES) as PackedInt32Array
		var way := PackedInt32Array()
		for to: int in tries:
			way = await lane.find(here, to, get_tree())
			if not lane.here(self):
				return {}
			if not way.is_empty():
				break
		if way.size() < 8:
			print("[tw-mail] no lane to stop %d (moorings %s)" % [i, tries])
			return {}
		if halves:
			@warning_ignore("integer_division")
			var mid: int = way.size() / 2
			docks.append(way[mid])
			lanes.append(Array(way.slice(0, mid + 1)))
			lanes.append(Array(way.slice(mid)))
		else:
			lanes.append(Array(way))
		halves = false
		here = way[way.size() - 1]
		docks.append(here)
	return {"docks": docks, "lanes": lanes}


func length_m(leg: int) -> float:
	return _along[leg][_along[leg].size() - 1]


func dir_at(leg: int, m: float) -> Vector3:
	var along: PackedFloat32Array = _along[leg]
	var hi: int = clampi(along.bsearch(m), 1, along.size() - 1)
	return _lines[leg][hi - 1].slerp(_lines[leg][hi], clampf((m - along[hi - 1]) / maxf(along[hi] - along[hi - 1], 0.001), 0.0, 1.0)).normalized()


## A frame on the sea `m` metres along a leg, `side` metres to the right of it, -Z the way on.
func _on_lane(leg: int, m: float, side: float = 0.0) -> Transform3D:
	var up: Vector3 = dir_at(leg, m)
	var look: Vector3 = (dir_at(leg, m + 6.0) - dir_at(leg, m - 6.0)).slide(up).normalized()
	if side != 0.0:
		up = (up + look.cross(up) * side / _r).normalized()
		look = look.slide(up).normalized()
	return Transform3D(SphereMath.basis_from_up_fwd(up, look), up * boat_sea(up))


func boat_sea(dir: Vector3) -> float:
	return (_world.get("orbit").get("globe") as OrbitPlanet).terrain.ground(dir).length() - SphereWater.BELOW_LAND


## What lies at a spot: "bell" or "lamp" (a buoy to put right), else something to haul aboard.
func kind_of(leg: int, k: int) -> String:
	return str(((cfg["finds"] as Array)[leg] as Array)[k])


func is_buoy(leg: int, k: int) -> bool:
	return kind_of(leg, k) in ["bell", "lamp"]


## How many of the same kind come before it on the round.
func nth_of(leg: int, k: int) -> int:
	var kind: String = kind_of(leg, k)
	var n: int = (cfg["finds"][leg] as Array).slice(0, k).count(kind)
	for l: int in leg:
		n += (cfg["finds"][l] as Array).count(kind)
	return n


## Strings of flags hauled in so far: the boat wears them.
func flags_up() -> int:
	var n: int = 0
	for leg: int in legs():
		for k: int in spots_of(leg):
			n += 1 if kind_of(leg, k) == "flags" and _done("%d:%d" % [leg, k]) else 0
	return n


func spot_xf(leg: int, k: int) -> Transform3D:
	return _on_lane(leg, length_m(leg) * (k + 1) / (spots_of(leg) + 1), float(cfg["side_m"]) * (1.0 if k % 2 == 0 else -1.0))


## Where the boat lies at a stop.
func dock_xf(stop: int) -> Transform3D:
	return _on_lane(stop - 1, length_m(stop - 1)) if stop > 0 else _on_lane(0, 0.0)


## The landing at a stop lies beside the boat, on the side of the shore; its letter box looks at it.
func landing_xf(stop: int) -> Transform3D:
	var at: Transform3D = dock_xf(stop)
	var up: Vector3 = at.origin.normalized()
	var side: Vector3 = at.basis.x
	var site: int = int((cfg["stops"] as Array)[stop])
	if site >= 0 and (hubs[site] * _r - at.origin).dot(side) < 0.0:
		side = -side
	var dir: Vector3 = (at.origin + side * (BESIDE_M + (3.0 if site < 0 else 0.0))).normalized()
	return Transform3D(SphereMath.basis_from_up_fwd(dir, side.slide(dir).normalized()), dir * boat_sea(dir))


# --- The boat -------------------------------------------------------------------------------------

func _build_boat() -> void:
	boat = Boat.new()
	boat.world = _world
	boat.lumi = _world.get("patch") as Patch
	boat.cfg = cfg["boat"]
	boat.lane = lane
	boat.running = int(GameState.stats.get(BOAT_STEP, 0)) > 0
	boat.flags = flags_up()
	add_child(boat)
	if _state.get("at") is Array:
		var a: Array = _state["at"]
		var l: Array = _state["look"]
		boat.moor(Vector3(a[0], a[1], a[2]), Vector3(l[0], l[1], l[2]))
	else:
		_moor_at(0)
	var use: Interactables = _world.get("interactables") as Interactables
	var e: Dictionary = use.register(boat, float(boat.cfg["board_m"]), _boat_prompt, _use_boat, func() -> bool: return not _hopping())
	use.mark_build(e, true)
	e["low"] = true  # a buoy or a letter box in reach comes first
	e["over_sled"] = true  # ridden up to the boat, the sled leaves E to the wheel (HoverSled.takes_e)


func _hopping() -> bool:
	if not is_instance_valid(_world) or _world.get("launching") == true:
		return true
	var sites: OrbitSites = OrbitSites.of(_world)
	return sites != null and sites.hop != null and sites.hop.flying


func _moor_at(stop: int) -> void:
	var at: Transform3D = dock_xf(stop)
	boat.moor(at.origin, -at.basis.z)


# Interactables still calls _use_boat with a hidden prompt.
func _can_step_off() -> bool:
	return not Races.running(_world) and boat.lumi.sphere_motor.hv.length() < 3.0


func _boat_prompt() -> String:
	if boat.aboard:
		return tr("%s   step off") % "E" if _can_step_off() else ""
	return tr("%s   get the mail boat going") % "E" if not boat.running else tr("%s   take the wheel") % "E"


func _use_boat() -> void:
	if boat.aboard:
		if _can_step_off():
			boat.leave(self)
			_keep()
		return
	if not boat.running:
		boat.running = true
		GameState.stats[BOAT_STEP] = 1
		Audio.play("tw_mail_engine_start")
	var sites: OrbitSites = OrbitSites.of(_world)
	if sites != null and sites.sled != null and sites.sled.mounted:
		sites.sled.dismount()  # ridden up to the pier: one ride at a time
	boat.board()
	_keep()


# --- What stands along the lane -------------------------------------------------------------------

func _tend() -> void:
	var lumi: Vector3 = boat.lumi.global_position
	var leg: int = leg_now()
	if boat.aboard:
		_keep()
		var viewer: DocumentView = _world.get("doc_view") as DocumentView
		if _hopping() or (_ashore and (viewer == null or not viewer.is_open)):
			boat.leave(self)
			_ashore = false
	elif boat.global_position.distance_to(lumi) > BACK_M * 0.5:
		var stop: int = _stop_by(lumi)  # the boat comes round to the landing Lumi has flown to
		if stop >= 0:
			_moor_at(stop)
			_keep()
	var see: float = float(cfg["see_m"])
	for l: int in legs():
		for k: int in spots_of(l):
			var id: String = "%d:%d" % [l, k]
			var near: bool = l <= leg and spot_xf_near(l, k).distance_to(lumi) < see
			if near and not _things.has(id):
				_put(id, l, k)
			elif not near and _things.has(id):
				_drop(id)
	for stop: int in range(1, (cfg["stops"] as Array).size()):
		var id: String = "stop:%d" % stop
		var near: bool = stop <= leg + 1 and dock_xf(stop).origin.distance_to(lumi) < see
		if near and not _things.has(id):
			_put_landing(id, stop)
		elif not near and _things.has(id):
			_drop(id)
	_ring_in_passing()
	_tend_floats(leg)


## The bells that stand again ring as the boat goes by, once each time.
func _ring_in_passing() -> void:
	for id: String in _things:
		if id.begins_with("stop:"):
			continue
		var at: PackedStringArray = id.split(":")
		var near: bool = boat.aboard and boat.spot().distance_to((_things[id] as Node3D).global_position) < float(cfg["ring_m"])
		if near and not _rung.has(id) and _done(id) and kind_of(int(at[0]), int(at[1])) == "bell":
			Audio.play("tw_mail_buoy_bell")
		if near:
			_rung[id] = true  # also one just raised: it has rung already
		else:
			_rung.erase(id)


func spot_xf_near(leg: int, k: int) -> Vector3:
	return dir_at(leg, length_m(leg) * (k + 1) / (spots_of(leg) + 1)) * _r


## The landing the boat may come to: where the leg now asked for starts, or home on the last one.
func _stop_by(p: Vector3) -> int:
	var stop: int = recall_stop()
	var site: int = int((cfg["stops"] as Array)[stop])
	return stop if (hubs[site] * _r).distance_to(p) < 340.0 else -1


func recall_stop() -> int:
	var stops: Array = cfg["stops"]
	var leg: int = leg_now()
	for part: Node in parts.values() if leg >= legs() else []:
		var at: int = part.call("boat_stop")
		if at >= 0:
			return at
	if leg >= legs() or int(stops[leg]) < 0:  # from the big bell on: no base there, the lane's other end is home
		return stops.size() - 1
	return leg


func _put(id: String, leg: int, k: int) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_transform = spot_xf(leg, k)
	_things[id] = n
	var done: bool = _done(id)
	var kind: String = kind_of(leg, k)
	if not is_buoy(leg, k):
		if done:
			return
		var look: Node3D = Props.find(kind)
		n.add_child(look)
		if kind == "toy":
			_sail_round(n, look)
		_use(n, func() -> String: return Words.prompt(kind) % "E", _haul.bind(id, leg, k))
		return
	n.add_child(Props.buoy(leg + k, done, 1.0, kind == "lamp"))
	_lean(n, 0.0 if done else _tilt(kind))
	if not done:
		_use(n, func() -> String: return Words.prompt(kind) % "E", _right.bind(id, leg, k))


## A lamp buoy only hangs askew: it is dark, not sunk.
func _tilt(kind: String) -> float:
	return 0.2 if kind == "lamp" else 1.0


## A toy boat goes round and round by itself.
func _sail_round(n: Node3D, look: Node3D) -> void:
	look.position = Vector3(float(cfg["toy_round_m"]), 0.0, 0.0)
	var hub := Node3D.new()
	n.add_child(hub)
	look.reparent(hub, false)
	look.rotation.y = PI  # bow first
	hub.create_tween().set_loops().tween_property(hub, "rotation:y", TAU, float(cfg["toy_round_s"])).from(0.0)


func _put_landing(id: String, stop: int) -> void:
	var n := Node3D.new()
	add_child(n)
	n.global_transform = landing_xf(stop)
	_things[id] = n
	var leg: int = stop - 1
	_dress_landing(n, stop)
	if not _read(leg):
		var last: bool = stop == (cfg["stops"] as Array).size() - 1
		var words := func() -> String: return (tr("%s   open the letter box") if last else tr("%s   post the letter")) % "E"
		_use(n, words, _post.bind(id, stop), float(cfg["landing_m"]))


func _dress_landing(n: Node3D, stop: int) -> void:
	for old: Node in n.get_children():
		old.queue_free()
	var filled: bool = _read(stop - 1)
	n.add_child(Props.great_bell(true, filled) if int((cfg["stops"] as Array)[stop]) < 0 else Props.landing(filled))


## `words` is asked for each time it is shown: the thing outlives a change of the language.
func _use(n: Node3D, words: Callable, on_use: Callable, reach: float = float(cfg["use_m"])) -> void:
	var use: Interactables = _world.get("interactables") as Interactables
	use.mark_build(use.register(n, reach, words, on_use, func() -> bool: return boat.aboard), true)  # E before a bale lying there


func _drop(id: String) -> void:
	var n: Node3D = _things[id]
	(_world.get("interactables") as Interactables).unregister(n)
	n.queue_free()
	_things.erase(id)


## 1: lying on its side, half under; 0: upright.
func _lean(n: Node3D, k: float) -> void:
	var look: Node3D = n.get_child(0)
	look.rotation = Vector3(0.12 * k, 0.0, deg_to_rad(74.0) * k)
	look.position.y = -0.3 * k


func _right(id: String, leg: int, k: int) -> void:
	if _done(id):
		return
	(_state["done"] as Array).append(id)
	var n: Node3D = _things[id]
	(_world.get("interactables") as Interactables).unregister(n)
	n.get_child(0).free()
	var lamp: bool = kind_of(leg, k) == "lamp"
	n.add_child(Props.buoy(leg + k, true, 1.0, lamp))
	var from: float = _tilt(kind_of(leg, k))
	_lean(n, from)
	Audio.play("an_light_lamp" if lamp else "tw_mail_buoy_up")
	Vfx.burst("puff", n.global_position, Color(0.9, 0.97, 1.0, 0.8), 2.0)
	var tw: Tween = n.create_tween()
	tw.tween_method(func(v: float) -> void: _lean(n, v), from, 0.0, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if not lamp:
		tw.tween_callback(func() -> void: Audio.play("tw_mail_buoy_bell"))
	_count(leg)


func _haul(id: String, leg: int, k: int) -> void:
	if _done(id):
		return
	(_state["done"] as Array).append(id)
	var n: Node3D = _things[id]
	(_world.get("interactables") as Interactables).unregister(n)
	Audio.play("tw_mail_haul")
	var from: Transform3D = n.global_transform
	var tw: Tween = n.create_tween()
	tw.tween_method(func(v: float) -> void:
		var to: Vector3 = boat.lumi.global_position + boat.lumi.up() * 0.4
		n.global_transform = Transform3D(from.basis.scaled(Vector3.ONE * lerpf(1.0, 0.45, v)), from.origin.lerp(to, v) + from.basis.y * sin(v * PI) * 2.2), 0.0, 1.0, 0.8)
	tw.tween_callback(func() -> void:
		Audio.play("tw_mail_haul_in")
		for c: Node in n.get_children():
			c.queue_free())
	_tell(leg, k)
	_count(leg)
	boat.flags = flags_up()


## What it was, or what is in the sack.
func _tell(leg: int, k: int) -> void:
	var kind: String = kind_of(leg, k)
	var lines: PackedStringArray = Words.postcards() if kind == "sack" else Words.finds(kind)
	var line: String = lines[nth_of(leg, k) % lines.size()]
	EventBus.toast.emit(tr("A postcard: %s") % line if kind == "sack" else line, "info")


func _post(id: String, stop: int) -> void:
	var leg: int = stop - 1
	if _read(leg):
		return
	(_state["read"] as Array).append(leg)
	var n: Node3D = _things[id]
	(_world.get("interactables") as Interactables).unregister(n)
	_dress_landing(n, stop)
	Audio.play("tw_mail_post")
	if int((cfg["stops"] as Array)[stop]) < 0:
		Audio.play("tw_mail_north_bell")
	_count(leg)
	_ashore = leg_now() >= legs()
	_show_letter(leg)


func _show_letter(leg: int) -> void:
	var viewer: DocumentView = _world.get("doc_view") as DocumentView
	if viewer == null:
		return
	_world.get("orbit").call("set_input", false)
	var letter: Dictionary = Words.letters()[leg]
	viewer.show_doc({"kind": "letter", "header": "A   L E T T E R", "title": letter["title"], "body": letter["body"]})


# --- Finished for the player (PuzzleHelp) -----------------------------------------------------------

## A leg of the round, from anywhere on the planet. Getting the boat going is one press at the boat.
func can_skip_step(def: Dictionary) -> bool:
	return ready_ and boat != null and not _laying and str(def.get("part")) == "leg" \
		and int(def.get("leg", -1)) == leg_now() and not _hopping()


func skip_step(def: Dictionary) -> void:
	if can_skip_step(def):
		skip_leg(leg_now())


## Every bell rings, every sack is aboard, the letter is posted and read, and the boat lies at the leg's
## end, with Lumi at the wheel if he was. If he was ashore it comes to the landing the rocket flies to.
func skip_leg(leg: int) -> void:
	for k: int in spots_of(leg):
		var id: String = "%d:%d" % [leg, k]
		if _done(id):
			continue
		(_state["done"] as Array).append(id)
		if not is_buoy(leg, k):
			_tell(leg, k)
		if _things.has(id):
			_drop(id)  # _tend puts it back as it looks when done
	if not _read(leg):
		(_state["read"] as Array).append(leg)
	var landing: String = "stop:%d" % (leg + 1)
	if _things.has(landing):
		_drop(landing)
	_count(leg)
	boat.flags = flags_up()
	_bring_boat(leg + 1 if boat.aboard else recall_stop())
	_keep()
	_ashore = boat.aboard and leg_now() >= legs()
	Audio.play("tidewell_bell", 0.9, -5.0)
	_show_letter(leg)


func _bring_boat(stop: int) -> void:
	if boat.aboard:
		var at: Transform3D = dock_xf(stop)
		boat.carry(at.origin, -at.basis.z)
	else:
		_moor_at(stop)


## Cork floats show the lane of the leg the round is on.
func _tend_floats(leg: int) -> void:
	if leg == _floats_leg:
		return
	_floats_leg = leg
	if _floats != null:
		_floats.queue_free()
		_floats = null
	if leg >= legs():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Props.float_mesh()
	var every: float = float(cfg["float_every_m"])
	mm.instance_count = int(length_m(leg) / every)
	for i: int in mm.instance_count:
		mm.set_instance_transform(i, _on_lane(leg, (i + 0.5) * every, 3.4 if i % 2 == 0 else -3.4))
	_floats = MultiMeshInstance3D.new()
	_floats.multimesh = mm
	_floats.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floats)


# --- For the card and the test player ---------------------------------------------------------------

func _part(def: Dictionary) -> Node:
	return parts.get(str(def.get("part", "")))


## The round is over: Lumi leaves the wheel by himself, if he is at it.
func go_ashore() -> void:
	_ashore = boat.aboard


## The base to fly to when Lumi is far from the boat (-1: no flight).
func trail_site(def: Dictionary) -> int:
	if def.get("part") == NOWHERE:
		return -1
	if _part(def) != null:
		return _part(def).call("trail_site")
	var sites: OrbitSites = OrbitSites.of(_world) if _world != null else null
	if not ready_ or boat.aboard or sites == null or not sites.rocket_unlocked():
		return -1
	var p: Vector3 = boat.lumi.global_position
	if boat.global_position.distance_to(p) < BACK_M:
		return -1
	var site: int = int((cfg["stops"] as Array)[recall_stop()])
	return -1 if (hubs[site] * _r).distance_to(p) < 340.0 else site


## What comes next: the boat, the first spot left on this leg, then its letter box.
func trail_target(def: Dictionary) -> Variant:
	if def.get("part") == NOWHERE:
		return null
	if _part(def) != null:
		return _part(def).call("trail_target")
	if not ready_:
		return null
	if trail_site(def) >= 0:
		var sites: OrbitSites = OrbitSites.of(_world)
		return sites.rocket_spot.global_position if sites.rocket_spot.visible else null
	if not boat.aboard:
		return boat.global_position
	var leg: int = leg_now()
	if leg >= legs():
		return null
	var k: int = _next_spot(leg)
	return spot_xf(leg, k).origin if k >= 0 else dock_xf(leg + 1).origin


func _next_spot(leg: int) -> int:
	for k: int in spots_of(leg):
		if not _done("%d:%d" % [leg, k]):
			return k
	return -1


func trail_hex(def: Dictionary) -> int:
	return int(_part(def).call("trail_hex")) if _part(def) != null else -1


func trail_press(_def: Dictionary) -> bool:
	return ready_


## The test player's hand on something a chapter gives the player to work: true while it has it.
func trail_play(def: Dictionary, _delta: float) -> bool:
	var part: Node = _part(def)
	return part != null and part.has_method("trail_play") and bool(part.call("trail_play"))


## Aboard, the way to the marker follows the lane: the point to steer for now.
func trail_way(def: Dictionary) -> Variant:
	if _part(def) != null:
		return _part(def).call("trail_way")
	var to: Variant = trail_target(def)
	if not ready_ or not boat.aboard or not to is Vector3:
		return to
	var p: Vector3 = boat.lumi.global_position
	if p.distance_to(to) < 40.0:
		return to
	var leg: int = leg_now()
	var k: int = _next_spot(leg)
	var goal: float = length_m(leg) * (k + 1) / (spots_of(leg) + 1) if k >= 0 else length_m(leg)
	var at: float = _nearest_m(leg, p)
	var on: float = clampf(goal - at, -28.0, 28.0)
	return dir_at(leg, at + on) * p.length()


func _nearest_m(leg: int, p: Vector3) -> float:
	var dir: Vector3 = p.normalized()
	var best: int = 0
	for i: int in _lines[leg].size():
		if _lines[leg][i].distance_squared_to(dir) < _lines[leg][best].distance_squared_to(dir):
			best = i
	return _along[leg][best]
