extends FunPart
## The gardens that are not on the counting robot's list. He counted 215 and told no one; these came
## up after Lumi cleaned. From the end of the story on (a fifth of the planet clean) one turns up at
## each base as its own land gets cleaner, grown in something the foundry left behind, and each wants
## one small kindness done by hand. Then it blooms, gets the next number on a little slate and stays.
## Found by the petals that drift from it, by a green light at night and by a word from Juno; the
## chalkboard at Cinder Gate keeps the list. After ten there is a shelf of pots at Lantern Court,
## after all twenty a bench at Pipe Orchard. Numbers and texts: data/planets/anvil/fun/gardens.json.
## Looks: gardens_kit.gd.
##
## Saved: {"found": [sites, in the order they were looked after], "open": 1, "sat": 1, "shelf": 1,
## "shelf_at": [x, y, z]}.

const Kit := preload("res://planet/planets/anvil/fun/gardens_kit.gd")
const HOME: int = 0
const SHELF_SITE: int = 19
const BENCH_SITE: int = 18
const SHELF_FROM: int = 10
const REACH_M: float = 3.0
const NEAR_M: float = 14.0  # inside this what Lumi does without E is watched every frame
const ASK_AGAIN_S: float = 25.0
const OUT_OF_SIGHT_M: float = 38.0  # a garden never pops up in front of him
const STILL_M: float = 3.4
const STILL_SPEED: float = 0.35
const BLOOM_S: float = 5.0
const CARRY_UP_M: float = 1.25
const DUSK: float = 0.775
const SEAT := Vector3(0.45, 0.47, 0.0)
const WAYS: Array[String] = ["past", "before", "left", "right", "behind"]

var cfg: Dictionary = AnvilFun.data("gardens")
## Dev and tests: as if a fifth of the planet were clean and every base past its share.
var forced: bool = false

var _visit: int = 0  # counts arrivals: what was begun in an earlier one stops
var _site: int = -1
var _raising: bool = false
var _ask_s: float = 0.0  # until the land is searched again: a search with no room costs forty tries
var _garden: Node3D
var _made: Dictionary = {}
var _grown: Array[Node3D] = []
var _petals: MultiMeshInstance3D
var _wisp: MeshInstance3D
var _guests: Array[MultiMeshInstance3D] = []
var _clots: Array[Node3D] = []
var _lamp: OmniLight3D
var _thing: Node3D
var _load: Node3D
var _board: Node3D
var _bench: Node3D
var _step: int = 0
var _trips: int = 0
var _busy: bool = false  # something is moving: one touch at a time
var _still_s: float = 0.0
var _turn: float = 0.0
var _turn_from := Vector3.ZERO
var _in_air: bool = false
var _seen_s: float = 0.0
var _told: bool = false  # Juno has said where, this visit
var _hinted: bool = false
var _talk: Array = []  # beats that wait for a quiet moment
var _sit_s: float = -1.0
var _sit_from: float = -1.0


# --- What is known -----------------------------------------------------------------------------

func st() -> Dictionary:
	return AnvilFun.state("gardens")


## The sites whose garden has been looked after, in that order. (A loaded save has them as floats.)
func found() -> Array[int]:
	var out: Array[int] = []
	for v: Variant in st().get("found", []):
		out.append(int(v))
	return out


static func number_of(list: Array[int], i: int, counted: int) -> int:
	return counted + 1 + list.find(i)


func def(i: int) -> Dictionary:
	return cfg["gardens"].get(str(i), {})


## Whether base i's garden has come up.
static func is_due(planet: float, from: float, own: float, at_share: float) -> bool:
	return planet >= from and own >= at_share


## The late game has begun. Kept once it has: a new way of counting the planet must not close it.
func is_open() -> bool:
	if forced or int(st().get("open", 0)) > 0 or not found().is_empty():
		return true
	if fun.purpose == null or fun.purpose.sm.planet_fraction() < float(cfg["from"]):
		return false
	st()["open"] = 1
	return true


func has_garden(i: int) -> bool:
	if def(i).is_empty() or not is_open():
		return false
	return forced or found().has(i) or is_due(1.0, 0.0, fun.share(i), float(def(i)["at"]))


# --- Coming and going ----------------------------------------------------------------------------

func on_arrive(i: int) -> void:
	_visit += 1
	_site = i
	_told = false
	_hinted = false
	_seen_s = 0.0
	_forget()
	if has_garden(i):
		_raise(i, false)
	if not is_open():
		return
	if i == HOME:
		_show_board()
	if i == SHELF_SITE and found().size() >= SHELF_FROM:
		_show_shelf()


func on_leave(_i: int) -> void:
	_visit += 1
	_stand_up()
	_site = -1
	_forget()


## Nothing of the last base is held on to (the nodes themselves go with drop_kept).
func _forget() -> void:
	if is_instance_valid(_load):
		_load.queue_free()
	_load = null
	_garden = null
	_petals = null
	_wisp = null
	_thing = null
	_board = null
	_bench = null
	_lamp = null
	_made = {}
	_grown.clear()
	_guests.clear()
	_clots.clear()
	_talk.clear()
	_raising = false
	_ask_s = 0.0
	_busy = false
	_step = 0
	_trips = 0
	_still_s = 0.0
	_turn = 0.0
	_turn_from = Vector3.ZERO
	_sit_s = -1.0
	set_process(false)


func _ready() -> void:
	set_process(false)


## Finds the garden's place and builds it. in_view: Lumi is about, so it waits for him to be far off.
func _raise(i: int, in_view: bool) -> void:
	_raising = true
	var visit: int = _visit
	var spot: Dictionary = await fun.find_spot(i, "garden", {"near": cfg["near_m"], "far": cfg["far_m"], "clean": true})
	if visit != _visit:
		return
	_raising = false
	if spot.is_empty():
		_ask_s = ASK_AGAIN_S  # no clean, open ground yet
		return
	if in_view and fun.lumi().global_position.distance_to(spot["pos"]) < OUT_OF_SIGHT_M:
		return
	var is_done: bool = found().has(i)
	fun.make_room(spot["pos"], 4.5)
	_garden = keep(Node3D.new(), AnvilFun.stand(spot["pos"], fun.pad(i)))
	_garden.name = "Garden%d" % i
	_step = _steps(i) if is_done else 0
	_build(i, is_done)
	if not is_done:
		await get_tree().process_frame
		if visit != _visit:
			return
		await _set_task(i, visit)
	if visit == _visit and i == BENCH_SITE and is_done and _all_found():
		_show_bench()


func _all_found() -> bool:
	return found().size() >= (cfg["gardens"] as Dictionary).size()


## The garden's body, its parts, plants, petals and light.
func _build(i: int, is_done: bool) -> void:
	for old: Node in _garden.get_children():
		_garden.remove_child(old)
		old.queue_free()
	_grown.clear()
	_guests.clear()
	_clots.clear()
	_lamp = null
	_made = Kit.make(i, is_done)
	var tints: Array[Color] = _tints(i)
	_garden.add_child(_made["node"])
	for part: Dictionary in _made["parts"]:
		var node: Node3D = part["node"]
		_garden.add_child(node)
		node.transform = _pose(part, _step)
		if not (part["beds"] as Array).is_empty():
			_plant(node, part["beds"], tints)
	_plant(_garden, _made["beds"], tints)
	for box: Array in Kit.solids(i):
		_solid(_garden, box[0], box[1], PhysLayers.PROP)
	_petals = Kit.petals(tints[0])
	_garden.add_child(_petals)
	_wisp = Kit.wisp()
	_garden.add_child(_wisp)
	if i == 7:  # the work lamp: in their faces, then on the ground
		_lamp = _glow(Vector3(1.3, 1.6, 0.6) if not is_done else Vector3(2.0, 0.9, 0.95), 1.6 if not is_done else 0.7)
	if is_done:
		_settle(i)


func _plant(on: Node3D, beds: Array, tints: Array[Color]) -> void:
	var grown: Node3D = Kit.plants(beds, tints)
	on.add_child(grown)
	Kit.grow(grown, 1.0 if found().has(_site) else 0.0)
	_grown.append(grown)


func _tints(i: int) -> Array[Color]:
	var out: Array[Color] = []
	for hex: String in def(i)["bloom"]:
		out.append(Color(hex))
	return out


static func _pose(part: Dictionary, step: int) -> Transform3D:
	var poses: Array = part["poses"]
	return poses[clampi(step, 0, poses.size() - 1)]


func _glow(at: Vector3, energy: float) -> OmniLight3D:
	var light: OmniLight3D = Kit.Props._light(at, Kit.Props.LAMP_GLOW)
	light.light_energy = energy
	light.omni_range = 5.0
	_garden.add_child(light)
	return light


static func _solid(on: Node3D, centre: Vector3, size: Vector3, layer: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	body.position = centre
	on.add_child(body)


## A garden that has been looked after: its number, visitors, and only a petal now and then.
func _settle(i: int) -> void:
	var slate: Node3D = Kit.plate(number_of(found(), i, int(cfg["counted"])))
	_garden.add_child(slate)
	slate.position = Vector3(-1.15, 0, 1.35)
	slate.rotation.y = 0.2
	(_petals.material_override as ShaderMaterial).set_shader_parameter("share", 0.3)
	for night: bool in [false, true]:
		var flock: MultiMeshInstance3D = Kit.guests(night, 6 if night else 3, _tints(i))
		_garden.add_child(flock)
		_guests.append(flock)
	if i == 14 and _lamp == null:
		_lamp = _glow(Vector3(-1.0, 1.65, 0.3), 1.2)
	_by_the_clock()


# --- What it asks for -----------------------------------------------------------------------------

## How many steps the kindness has.
func _steps(i: int) -> int:
	var d: Dictionary = def(i)
	match str(d["act"]):
		"press": return int(d["steps"])
		"hop": return int(d["times"])
		"carry": return int(d["trips"])
		"circle": return int(d["halves"])
		"walk": return 4
	return 1


func _set_task(i: int, visit: int) -> void:
	match str(def(i)["act"]):
		"press":
			on_use(_garden, REACH_M, _prompt, _press, _can_press)
		"carry":
			on_use(_garden, REACH_M, _put_prompt, _put_down, func() -> bool: return _open_task() and _load != null)
			var place: Dictionary = await fun.find_spot(i, "garden_thing", {"near": 10.0, "far": 130.0, "by": _garden.global_position, "by_m": 24.0})
			if visit != _visit or not is_instance_valid(_garden):
				return
			var at: Vector3 = _garden.global_position + _garden.global_basis.x * 6.0  # no open ground about: right beside it
			if not place.is_empty():
				at = place["pos"]
			at = fun.field().terrain.ground(at.normalized())
			fun.make_room(at)
			_thing = keep(Node3D.new(), AnvilFun.stand(at, _garden.global_position))
			_dress_thing()
			on_use(_thing, 2.6, _prompt, _pick_up, _can_pick_up)
		"walk":
			for k: int in _steps(i):
				var clot: Node3D = Kit.clot(k)
				_garden.add_child(clot)
				clot.position = Kit.clot_at(k)
				_clots.append(clot)


func _prompt() -> String:
	return tr(str(def(_site)["prompt"]))


func _put_prompt() -> String:
	return tr(str(def(_site)["put"]["prompt"]))


## The garden stands and still wants something.
func _open_task() -> bool:
	return is_instance_valid(_garden) and not _busy and not found().has(_site)


func _can_press() -> bool:
	return _open_task() and _load == null


func _can_pick_up() -> bool:
	return _open_task() and _load == null and fun.lumi().carried.is_empty()


func _press() -> void:
	if not _can_press():
		return
	fun.lumi().model.pet_reach(1.3)
	Audio.play_at(_touch_sound(), _garden.global_position, 0.9 + 0.08 * _step, -5.0)
	_advance()


func _touch_sound() -> String:
	match _site:
		0: return "thud"
		2, 18: return "squeak"
		3: return "groan"
		4, 6: return "clunk"
		9: return "servo"
	return "click"


## One step on: the parts move over to where that step leaves them, and after the last it blooms.
func _advance() -> void:
	_step += 1
	_busy = true
	var secs: float = 1.6 if _site in [3, 4, 10] else 0.9
	if str(def(_site)["act"]) == "carry":
		secs = 0.3  # what he brought must not be gone for a moment
	var move: Tween = _garden.create_tween().set_parallel()
	for part: Dictionary in _made["parts"]:
		var node: Node3D = part["node"]
		var from: Transform3D = node.transform
		var to: Transform3D = _pose(part, _step)
		if not from.is_equal_approx(to):
			var arc: float = 0.55 if from.origin.distance_to(to.origin) > 0.5 and _site != 3 and _site != 16 else 0.0
			move.tween_method(func(k: float) -> void:
				var t: Transform3D = from.interpolate_with(to, k)
				t.origin.y += arc * sin(k * PI)
				node.transform = t
			, 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	move.tween_interval(secs)
	if _site == 7:
		move.tween_property(_lamp, "position", Vector3(2.0, 0.9, 0.95), secs)
		move.tween_property(_lamp, "light_energy", 0.7, secs)
	move.chain().tween_callback(_stepped)


func _stepped() -> void:
	_busy = false
	if _step >= _steps(_site):
		_bloom()


func _pick_up() -> void:
	if not _can_pick_up():
		return
	_load = Kit.load_of(_site)
	fun.lumi().add_child(_load)
	_load.position = Vector3(0, CARRY_UP_M, 0)
	Audio.play_at("thud" if _site in [1, 12] else "clunk", _thing.global_position, 1.2, -6.0)
	_dress_thing()


func _put_down() -> void:
	if _load == null or not _open_task():
		return
	_load.queue_free()
	_load = null
	_trips += 1
	Audio.play_at("steam_breath" if _site == 17 else "thud", _garden.global_position, 1.1, -7.0)
	fun.lumi().model.pet_reach(1.3)
	_dress_thing()
	_advance()


func _dress_thing() -> void:
	for old: Node in _thing.get_children():
		_thing.remove_child(old)
		old.queue_free()
	var trips: int = int(def(_site)["trips"])
	var left: int = trips - _trips
	_thing.add_child(Kit.thing(_site, _load != null or left <= 0, maxi(0, left - (1 if _load != null else 0))))


# --- Without E: standing still, hopping, walking -----------------------------------------------------

func _process(delta: float) -> void:
	if _sit_s >= 0.0:
		_sitting(delta)
		return
	if not _open_task():
		return
	var him: Patch = fun.lumi()
	var rel: Vector3 = _garden.global_transform.affine_inverse() * him.global_position
	match str(def(_site)["act"]):
		"still":
			var calm: bool = Vector2(rel.x, rel.z).length() < STILL_M and him.velocity.length() < STILL_SPEED and fun.free_to_play()
			_still_s = _still_s + delta if calm else maxf(0.0, _still_s - 2.0 * delta)
			_guest(delta)
			if _still_s >= float(def(_site)["secs"]):
				_advance()
		"hop":
			var up: bool = not him.sphere_motor.grounded
			if _in_air and not up and Vector2(rel.x - 1.75, rel.z - 0.95).length() < 1.3:
				Audio.play_at("steam_breath" if _step == 2 else "clunk", _garden.global_position, 0.9 + 0.1 * _step, -6.0)
				_advance()
			_in_air = up
		"walk":
			_kick(rel)
		"circle":
			_wind(Vector3(rel.x, 0, rel.z), delta)


## The one that has to be waited for: it comes lower and nearer the stiller he is, and then it lands.
func _guest(_delta: float) -> void:
	if _guests.is_empty():
		var lone: MultiMeshInstance3D = Kit.guests(false, 1, _tints(_site))
		_garden.add_child(lone)
		_guests.append(lone)
	var k: float = clampf(_still_s / float(def(_site)["secs"]), 0.0, 1.0)
	_guests[0].position = Vector3(0, lerpf(1.5, 0.2, smoothstep(0.0, 1.0, k)), 0)


## Each clot of stones he walks through rolls out of the gutter.
func _kick(rel: Vector3) -> void:
	for clot: Node3D in _clots:
		if clot.has_meta("gone") or absf(clot.position.x - rel.x) > 0.75 or absf(rel.z) > 0.95:
			continue
		clot.set_meta("gone", true)
		_step += 1
		Audio.play_at("crunch", clot.global_position, 1.0 + 0.06 * _step, -5.0)
		Vfx.burst("dust", clot.global_position, FxPalette.dust(0.35), 0.5)
		var side: float = -0.85 if rel.z > 0.0 else 0.85
		var roll: Tween = clot.create_tween()
		roll.tween_property(clot, "position", Vector3(clot.position.x + 0.2, 0.02, side), 0.6).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		if _step >= _clots.size():
			_busy = true
			roll.tween_callback(_stepped)
		return


## He has the end of the ribbon as long as he goes round: half a turn takes one loop off. Either way
## round will do, and stepping away loses nothing.
func _wind(rel: Vector3, _delta: float) -> void:
	if rel.length() > 4.2 or rel.length() < 0.3:
		_turn_from = Vector3.ZERO
		return
	if _turn_from != Vector3.ZERO:
		var more: float = _turn_from.signed_angle_to(rel, Vector3.UP)
		_turn += more
		var rings: Array = _made["parts"]
		if _step < rings.size():
			(rings[rings.size() - 1 - _step]["node"] as Node3D).rotate(Vector3.UP, more * 0.6)
	_turn_from = rel
	if absf(_turn) >= PI:
		_turn = 0.0
		Audio.play_at("servo", _garden.global_position, 1.1 + 0.1 * _step, -7.0)
		_advance()


# --- In bloom ---------------------------------------------------------------------------------------

func _bloom() -> void:
	var i: int = _site
	var list: Array = st().get("found", [])
	list.append(i)
	st()["found"] = list
	var n: int = list.size()
	_busy = false
	set_process(false)
	_build(i, true)
	var visit: int = _visit
	_open_up(0.0)
	var open: Tween = _garden.create_tween()
	open.tween_method(_open_up, 0.0, 1.0, BLOOM_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	var sound: String = "an_fun_bloom" if Audio.has_sound("an_fun_bloom") else "chime"
	Audio.play_at(sound, _garden.global_position, 0.8, -8.0)
	_talk = []
	if n == 1:
		_talk.append(cfg["first"])
	_talk.append(def(i)["after"])
	if n == SHELF_FROM:
		_talk.append(cfg["ten"])
	if _all_found():
		_talk.append(cfg["twenty"])
	if visit != _visit:
		return
	if is_instance_valid(_board):
		_show_board()
	if i == BENCH_SITE and _all_found():
		_show_bench()


func _open_up(k: float) -> void:
	for grown: Node3D in _grown:
		if is_instance_valid(grown):
			Kit.grow(grown, k)


# --- Every 0.4 s -------------------------------------------------------------------------------------

func tick(dt: float) -> void:
	if _site < 0:
		return
	_ask_s = maxf(0.0, _ask_s - dt)
	if _garden == null and not _raising and _ask_s <= 0.0 and has_garden(_site):
		_raise(_site, true)
	if _board == null and _site == HOME and _ask_s <= 0.0 and is_open():
		_show_board()
	if _bench == null and _site == BENCH_SITE and _garden != null and found().has(BENCH_SITE) and _all_found():
		_show_bench()
	_by_the_clock()
	if not _talk.is_empty():
		if fun.chat(_talk[0]):
			_talk.pop_front()
	elif is_instance_valid(_garden) and not found().has(_site):
		_point_out(dt)
	if _sit_s >= 0.0:
		return
	var close: bool = is_instance_valid(_garden) and fun.lumi().global_position.distance_to(_garden.global_position) < NEAR_M
	set_process(close and not found().has(_site) and str(def(_site)["act"]) in ["still", "hop", "walk", "circle"])


func _by_the_clock() -> void:
	if not is_instance_valid(_garden):
		return
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var night: bool = sky != null and Glim.is_night(sky.time_of_day)
	var is_done: bool = found().has(_site)
	if night and not is_done and not _wisp.visible:
		_wisp.visible = true
		_wisp.create_tween().tween_property(_wisp.material_override, "shader_parameter/amount", 1.0, 4.0)
	elif not night or is_done:
		_wisp.visible = false
		(_wisp.material_override as ShaderMaterial).set_shader_parameter("amount", 0.0)
	if is_done and _guests.size() == 2:
		_guests[0].visible = not night
		_guests[1].visible = night


## One line about where it is, once a visit; nothing when he is there already. Beside one that has no
## key to press, a thought of Lumi's says what it might want.
func _point_out(dt: float) -> void:
	var away: float = fun.lumi().global_position.distance_to(_garden.global_position)
	if away < 9.0:
		_told = true
		_seen_s += dt
		if not _hinted and _seen_s > 2.5 and def(_site).has("hint"):
			_hinted = fun.chat(def(_site)["hint"])
		return
	if _told:
		return
	var mark: Dictionary = fun.landmark(_site)
	if mark.is_empty():
		return
	var way: String = way_to(fun.pad(_site), mark["pos"], _garden.global_position)
	var line: String = tr(str(cfg["where"][way]["juno"])) % tr(str(fun.base(_site)["landmark"]["name"]))
	_told = fun.chat([{"juno": line}])


## Where a spot lies for someone at the pad who looks at the landmark: one of WAYS.
static func way_to(pad: Vector3, mark: Vector3, spot: Vector3) -> String:
	var up: Vector3 = pad.normalized()
	var ahead: Vector3 = (mark - pad).slide(up)
	var there: Vector3 = (spot - pad).slide(up)
	var turn: float = rad_to_deg(ahead.signed_angle_to(there, up))
	if absf(turn) < 35.0:
		return "past" if there.length() > ahead.length() else "before"
	if absf(turn) > 135.0:
		return "behind"
	return "left" if turn > 0.0 else "right"


# --- The chalkboard at Cinder Gate --------------------------------------------------------------------

func _show_board() -> void:
	var visit: int = _visit
	var spot: Dictionary = {"pos": _board.global_position} if is_instance_valid(_board) else {}
	if spot.is_empty():
		if _raising:
			return
		_raising = true
		spot = await fun.find_spot(HOME, "garden_board", {"near": 13.0, "far": 30.0})
		if visit != _visit:
			return
		_raising = false
		if spot.is_empty():
			_ask_s = ASK_AGAIN_S
			return
	if not is_instance_valid(_board):
		fun.make_room(spot["pos"])
		_board = keep(Node3D.new(), AnvilFun.stand(spot["pos"], fun.pad(HOME)))
		on_use(_board, 2.6, tr(str(cfg["board"]["prompt"])), read_board)
		_solid(_board, Vector3(0, 1.1, 0), Vector3(3.1, 2.2, 0.2), PhysLayers.PROP)
	else:
		var old: Node = _board.get_node_or_null("Look")
		if old:
			_board.remove_child(old)
			old.queue_free()
	var rows := PackedStringArray()
	for i: int in found():
		rows.append("%d  %s" % [number_of(found(), i, int(cfg["counted"])), tr(str(def(i)["name"]))])
	var look: Node3D = Kit.board(tr(str(cfg["board"]["title"])), rows, _other_hand())
	look.name = "Look"
	_board.add_child(look)


## What somebody else has written under the list.
func _other_hand() -> String:
	if _all_found():
		return tr(str(cfg["board"]["all"]["line"]))
	return tr(str(cfg["board"]["ten"]["line"])) if found().size() >= SHELF_FROM else ""


## Bases whose garden is up and waits, by name: at most three, so that it stays a rumour.
func waiting() -> Array[String]:
	var out: Array[String] = []
	for key: String in cfg["gardens"]:
		var i: int = int(key)
		if out.size() < 3 and not found().has(i) and has_garden(i):
			out.append(tr(str(fun.base(i)["name"])))
	return out


func board_text() -> String:
	var words: Dictionary = cfg["board"]
	var lines := PackedStringArray()
	for i: int in found():
		lines.append(tr(str(words["row"]["line"])) % [number_of(found(), i, int(cfg["counted"])), tr(str(def(i)["name"])), tr(str(fun.base(i)["name"]))])
	if lines.is_empty():
		lines.append(tr(str(words["empty"]["body"])))
	var others: Array[String] = waiting()
	if not others.is_empty():
		lines.append("\n" + tr(str(words["seen"]["line"])) % ", ".join(others))
	if _other_hand() != "":
		lines.append("\n" + tr(str(words["hand"]["line"])) % _other_hand())
	return "\n".join(lines)


func read_board() -> void:
	fun.read({"kind": "note", "header": cfg["board"]["header"], "title": cfg["board"]["title"], "body": board_text()})


# --- Lantern Court's shelf ------------------------------------------------------------------------------

func _show_shelf() -> void:
	var kept: Array = st().get("shelf_at", [])
	if kept.is_empty():
		var visit: int = _visit
		await get_tree().physics_frame  # the base's walls are solid only from the next step on
		await get_tree().physics_frame
		if visit != _visit:
			return
		var mark: Dictionary = await wait_for_landmark(SHELF_SITE)
		if mark.is_empty() or visit != _visit:
			return
		var free: Vector3 = _by_the_lantern(mark["pos"])
		if free == Vector3.ZERO:
			return
		kept = [free.x, free.y, free.z]
		st()["shelf_at"] = kept
	var spot: Dictionary = {"pos": Vector3(kept[0], kept[1], kept[2])}
	fun.make_room(spot["pos"], 4.0)
	var shelf: Node3D = keep(Node3D.new(), AnvilFun.stand(spot["pos"], fun.pad(SHELF_SITE)))
	shelf.add_child(Kit.shelf(found().slice(0, 20), cfg))
	_solid(shelf, Vector3(0, 0.6, 0), Vector3(3.6, 1.2, 1.2), PhysLayers.PROP)
	if int(st().get("shelf", 0)) == 0:
		st()["shelf"] = 1
		_talk.append(cfg["shelf"]["arrive"])


## Open paving near the great lantern, wide enough for the shelf and out of the way of everything with
## a key: find_spot() keeps to the land outside a base, and this belongs in the court.
func _by_the_lantern(foot: Vector3) -> Vector3:
	var pad: Vector3 = fun.pad(SHELF_SITE)
	var up: Vector3 = foot.normalized()
	var reach: TargetReach = TargetReach.for_world(world, true)
	var things: Interactables = world.get("interactables") as Interactables
	var taken: Array[Vector3] = fun._taken(SHELF_SITE)
	for far: float in [8.0, 11.0, 14.0, 18.0, 23.0]:
		for turn: float in [0.6, -0.6, 1.2, -1.2, 1.9, -1.9, 2.6, -2.6, 0.0, PI]:
			var at: Vector3 = fun.field().terrain.ground((foot + (pad - foot).slide(up).normalized().rotated(up, turn) * far).normalized())
			var stand: Transform3D = AnvilFun.stand(at, pad)
			if at.distance_to(pad) < 16.0 or not things.nearest(at).is_empty() or taken.any(func(t: Vector3) -> bool: return t.distance_to(at) < 5.0):
				continue
			if [Vector3.ZERO, Vector3(1.9, 0, 0), Vector3(-1.9, 0, 0), Vector3(0, 0, 1.8)].all(func(o: Vector3) -> bool: return reach.is_free((stand * o).normalized())):
				return at
	return Vector3.ZERO


# --- The bench at Pipe Orchard ----------------------------------------------------------------------------

func _show_bench() -> void:
	if is_instance_valid(_bench) or not is_instance_valid(_garden):
		return
	# In front of the pipes and looking at them, with the pad's side at its back.
	var at: Vector3 = fun.field().terrain.ground((_garden.global_transform * Vector3(0.2, 0, 4.2)).normalized())
	_bench = keep(Node3D.new(), AnvilFun.stand(at, _garden.global_position))
	_bench.add_child(Kit.bench(tr(str(cfg["bench"]["note"]))))
	_solid(_bench, Vector3(0, 0.23, 0), Vector3(2.4, 0.46, 0.55), PhysLayers.WORLD)  # the seat holds him
	on_use(_bench, 2.4, tr(str(cfg["bench"]["prompt"])), sit_down, func() -> bool: return _sit_s < 0.0)


## He takes the free place. Nothing holds him there: walking off ends it, and the evening stays.
func sit_down() -> void:
	if not is_instance_valid(_bench) or _sit_s >= 0.0:
		return
	var him: Patch = fun.lumi()
	him.place_on_sphere(_bench.global_transform * SEAT, _bench.global_basis.z, true)
	Audio.play_at("thud", _bench.global_position, 1.4, -14.0)
	Audio.play("anvil_birds", 1.0, -10.0)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var now: float = sky.time_of_day if sky else 0.0
	_sit_from = now if now > 0.27 and now < DUSK - 0.01 else -1.0  # by night the night is the evening
	_sit_s = 0.0
	st()["sat"] = 1
	_talk = [cfg["bench"]["sit"]]
	set_process(true)


func _sitting(delta: float) -> void:
	var him: Patch = fun.lumi()
	if not is_instance_valid(_bench) or him.global_position.distance_to(_bench.global_transform * SEAT) > 0.8:
		_stand_up()
		return
	_sit_s += delta
	him.model.crouch(0.75 * smoothstep(0.0, 1.2, _sit_s))
	var whole: float = float(cfg["bench"]["secs"])
	if _sit_from >= 0.0 and _sit_s <= whole:
		var sky: SkyDirector = world.get("sky_director") as SkyDirector
		sky.time_of_day = lerpf(_sit_from, DUSK, smoothstep(0.0, 1.0, _sit_s / whole))
	elif _sit_s > whole:
		_sit_from = -1.0
		him.model.set_happy(0.6)


func _stand_up() -> void:
	if _sit_s < 0.0:
		return
	_sit_s = -1.0
	_sit_from = -1.0
	var him: Patch = fun.lumi()
	if him and him.model:
		him.model.set_happy(0.0)
	set_process(false)


# --- Dev ------------------------------------------------------------------------------------------------

static func looks() -> Dictionary:
	var data: Dictionary = AnvilFun.data("gardens")
	var out: Dictionary = {}
	for key: String in data["gardens"]:
		for is_done: bool in [false, true]:
			var i: int = int(key)
			var root := Node3D.new()
			var made: Dictionary = Kit.make(i, is_done)
			var tints: Array[Color] = []
			for hex: String in data["gardens"][key]["bloom"]:
				tints.append(Color(hex))
			root.add_child(made["node"])
			var sets: Array = [[root, made["beds"]]]
			for part: Dictionary in made["parts"]:
				root.add_child(part["node"])
				(part["node"] as Node3D).transform = _pose(part, 9 if is_done else 0)
				sets.append([part["node"], part["beds"]])
			for one: Array in sets:
				var grown: Node3D = Kit.plants(one[1], tints)
				(one[0] as Node3D).add_child(grown)
				Kit.grow(grown, 1.0 if is_done else 0.0)
			if is_done:
				var slate: Node3D = Kit.plate(216 + i)
				slate.position = Vector3(-1.15, 0, 1.35)
				root.add_child(slate)
			elif data["gardens"][key]["act"] == "carry":
				var thing: Node3D = Kit.thing(i, false, 2)
				thing.position = Vector3(2.2, 0, 1.2)
				root.add_child(thing)
				var over: Node3D = Kit.load_of(i)
				over.position = Vector3(2.2, 1.7, 0)
				root.add_child(over)
			out["%d%s" % [i, "b" if is_done else "a"]] = root
	var signs := Node3D.new()  # what gives a garden away from far off
	signs.add_child(Kit.petals(Color("#ef7f5a")))
	var wisp: MeshInstance3D = Kit.wisp()
	wisp.visible = true
	(wisp.material_override as ShaderMaterial).set_shader_parameter("amount", 1.0)
	signs.add_child(wisp)
	signs.add_child(Kit.guests(true, 6, [Color.WHITE] as Array[Color]))
	signs.add_child(Kit.guests(false, 3, [Color("#e9e3f5"), Color("#f2c14e")] as Array[Color]))
	out["signs"] = signs
	var rows := PackedStringArray()
	var order: Array = []
	for k: int in 20:
		rows.append("%d  %s" % [216 + k, data["gardens"][str(k)]["name"]])
		order.append(k)
	out["board"] = Kit.board(str(data["board"]["title"]), rows, str(data["board"]["all"]["line"]))
	out["shelf"] = Kit.shelf(order, data)
	out["bench"] = Kit.bench(str(data["bench"]["note"]))
	return out


## Plays base i as someone would who follows Juno's word. --gardens-found=N: N others were found before.
func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var things: Interactables = world.get("interactables") as Interactables
	var before: int = int(DevHooks.get_f("gardens-found", 0.0))
	print("[fun] planet %.3f, base %.3f, open %s, found %s, waiting %s" % [
		fun.purpose.sm.planet_fraction(), fun.share(i), is_open(), found(), waiting()])
	if DevHooks.has("gardens-look"):  # only what a save brought back
		await get_tree().create_timer(6.0).timeout
		if found().is_empty():
			bad.append("the save knows of none (start with --planet-start=none)")
		if found().has(i) and (not is_instance_valid(_garden) or _guests.size() != 2):
			bad.append("the garden that was looked after is not there")
		if found().has(i) and is_instance_valid(_garden) and _open_task():
			bad.append("it asks again")
		return bad
	if DevHooks.has("gardens-old"):  # a save from before all this, that far along everywhere
		return await _play_old(DevHooks.get_f("gardens-old", 0.65))
	forced = true
	if before > 0 and found().is_empty():
		var list: Array = []
		for key: String in cfg["gardens"]:
			if list.size() < before and int(key) != i:
				list.append(int(key))
		st()["found"] = list
		on_leave(i)
		drop_kept()
		on_arrive(i)
	for k: int in 80:
		if is_instance_valid(_garden) and not _raising:
			break
		await get_tree().create_timer(0.5).timeout
	if not is_instance_valid(_garden):
		return ["no garden came up"]
	if found().has(i):
		return ["it was looked after already"]
	await get_tree().create_timer(1.0).timeout
	print("[fun] garden %d m from the pad, %s" % [int(_garden.global_position.distance_to(fun.pad(i))),
		way_to(fun.pad(i), fun.landmark(i)["pos"], _garden.global_position)])
	await _look(snap, "far", Vector3(3, 5, 17))
	await _look(snap, "before", Vector3(1.4, 2.3, 5.2))
	var him: Patch = fun.lumi()
	var act: String = def(i)["act"]
	var t0: int = Time.get_ticks_msec()
	match act:
		"press":
			await _walk_to(_garden.global_transform * Vector3(0.3, 0, 1.9))
			for k: int in _steps(i):
				if things.nearest(him.global_position).get("node") != _garden:
					bad.append("E does not reach it (step %d)" % k)
				things.try_use(him.global_position)
				await get_tree().create_timer(2.0).timeout
		"carry":
			for k: int in _steps(i):
				await _walk_to(_thing.global_transform * Vector3(0, 0, 1.7))
				things.try_use(him.global_position)
				if _load == null:
					bad.append("could not pick it up")
				await get_tree().create_timer(0.5).timeout
				await _walk_to(_garden.global_transform * Vector3(0.3, 0, 1.9))
				if k == 0:
					await _look(snap, "carry", Vector3(2.6, 2.3, 4.8))
				things.try_use(him.global_position)
				await get_tree().create_timer(1.6).timeout
		"still":
			await _walk_to(_garden.global_transform * Vector3(0.3, 0, 2.0))
			await get_tree().create_timer(float(def(i)["secs"]) + 3.0).timeout
		"hop":
			await _walk_to(_garden.global_transform * Vector3(1.75, 0, 1.1))
			for k: int in _steps(i):
				him.sphere_motor.step(him, Vector3.ZERO, 0.016, false, true)
				await get_tree().create_timer(2.2).timeout
		"walk":
			for k: int in 14:
				await _walk_to(_garden.global_transform * Vector3(1.2 + k * 0.4, 0, 0.7))
				await get_tree().create_timer(0.15).timeout
			await get_tree().create_timer(1.0).timeout
		"circle":
			for k: int in 44:
				await _walk_to(_garden.global_transform * (Vector3(0, 0, 2.2).rotated(Vector3.UP, k * 0.27)))
				await get_tree().create_timer(0.12).timeout
			await get_tree().create_timer(1.5).timeout
	if not found().has(i):
		bad.append("it did not bloom (step %d of %d)" % [_step, _steps(i)])
		return bad
	await get_tree().create_timer(BLOOM_S + 0.6).timeout
	print("[fun] %s took %.0f s, number %d" % [act, (Time.get_ticks_msec() - t0) / 1000.0 - BLOOM_S, number_of(found(), i, int(cfg["counted"]))])
	if things.nearest(_garden.global_position).get("node") == _garden:
		bad.append("it still asks for something")
	await _look(snap, "after", Vector3(1.4, 2.3, 5.2))
	if i == HOME:
		if not is_instance_valid(_board):
			bad.append("no chalkboard")
		else:
			await _walk_to(_board.global_transform * Vector3(0, 0, 1.8))
			if things.nearest(him.global_position).get("node") != _board:
				bad.append("E does not reach the board")
			await _look(snap, "board", Vector3(0.6, 1.9, 4.2), _board)
			print("[fun] board: ", board_text().replace("\n", " | "))
	if i == BENCH_SITE and _all_found():
		bad.append_array(await _play_bench(snap))
	if i == SHELF_SITE and before >= SHELF_FROM:
		var shelf: bool = false
		for k: int in 20:
			for node: Node in _kept:
				if is_instance_valid(node) and node.get_child_count() == 2 and node != _garden and node != _thing:
					shelf = true
					print("[fun] shelf %d m from the lantern" % int((node as Node3D).global_position.distance_to(fun.landmark(i)["pos"])))
					await _look(snap, "shelf", Vector3(1.0, 1.9, 4.4), node as Node3D)
					break
			if shelf:
				break
			await get_tree().create_timer(0.5).timeout
		if not shelf:
			bad.append("no shelf")
	return bad


## Nothing is forced here: a planet that is far along must give one garden a visit, and one word about it.
func _play_old(want: float) -> Array[String]:
	var bad: Array[String] = []
	Glim.set_found()  # whoever has come this far has Juno
	var clean: GDScript = load("res://planet/planets/anvil/fun/fun_play.gd") as GDScript
	for i: int in fun.purpose.sm.regions.size():
		clean.call("_clean", fun, i, want)
		await get_tree().process_frame
	await get_tree().create_timer(8.0).timeout
	var said: int = 0
	var up: bool = false
	var banter: Banter = world.get_node("Banter") as Banter
	for k: int in 1000:  # the notices of all that cleaning go first
		if not up and not banter.playing.is_empty() and banter.playing["id"] == "anvil_fun":
			said += 1
			print("[fun] said: ", banter.playing["beats"])
		up = not banter.playing.is_empty()
		await get_tree().create_timer(0.2).timeout
	var here: int = get_children().filter(func(n: Node) -> bool: return n.name.begins_with("Garden") and not n.is_queued_for_deletion()).size()
	var due: bool = fun.share(_site) >= float(def(_site)["at"])
	print("[fun] planet %.3f, base %.3f (wants %.2f), gardens here %d, words %d, open %s, waiting %s" % [
		fun.purpose.sm.planet_fraction(), fun.share(_site), float(def(_site)["at"]), here, said, is_open(), waiting()])
	if here != (1 if due else 0):
		bad.append("%d gardens here" % here)
	if said > 1:
		bad.append("%d remarks in one visit" % said)
	if not is_open():
		bad.append("not open")
	return bad


func _play_bench(snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var him: Patch = fun.lumi()
	var things: Interactables = world.get("interactables") as Interactables
	if not is_instance_valid(_bench):
		return ["no bench"]
	await _walk_to(_bench.global_transform * Vector3(0.3, 0, -1.3))
	await _look(snap, "bench", Vector3(1.8, 1.9, 3.4), _bench)
	if things.nearest(him.global_position).get("node") != _bench:
		bad.append("E does not reach the bench")
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	sky.time_of_day = 0.5
	await get_tree().create_timer(0.5).timeout
	things.try_use(him.global_position)
	await get_tree().create_timer(3.0).timeout
	var seat: float = (him.global_position - _bench.global_position).dot(him.up())
	print("[fun] he sits %.2f m up, sitting for %.1f s" % [seat, _sit_s])
	if _sit_s < 1.0 or seat < 0.3:
		bad.append("he does not stay on the seat")
	await get_tree().create_timer(19.0).timeout
	print("[fun] the clock says %.3f" % sky.time_of_day)
	if absf(sky.time_of_day - DUSK) > 0.02:
		bad.append("no evening")
	await _look(snap, "evening", Vector3(2.4, 2.0, -4.2), _bench)
	await _walk_to(_bench.global_transform * Vector3(0.4, 0, 1.6))
	await get_tree().create_timer(0.5).timeout
	if _sit_s >= 0.0:
		bad.append("he cannot leave")
	return bad


func _walk_to(at: Vector3) -> void:
	fun.lumi().place_on_sphere(at, (_garden.global_position - at).slide(at.normalized()))
	await get_tree().physics_frame
	await get_tree().physics_frame


func _look(snap: Callable, name_: String, from: Vector3, of: Node3D = null) -> void:
	if not DevHooks.has("fun-shots"):
		return
	var on: Node3D = of if of else _garden
	var was: Camera3D = get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50.0
	cam.look_at_from_position(on.global_transform * from, on.global_transform * Vector3(0, 0.7, 0), on.global_basis.y)
	cam.make_current()
	await snap.call(name_)
	cam.queue_free()
	if is_instance_valid(was):
		was.make_current()
