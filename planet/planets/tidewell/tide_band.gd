extends Node3D
## The harbour band at North Quay: a thing to find and mend on a walk, with nothing to gain on time and
## nothing to lose. It is on no list, no card and no 100 %.
##
## Five posts with empty hooks and a notice stand at the water's edge. The wind took the instruments;
## each lies under the trash somewhere round the quay, below a little flag in its own colour. Lumi
## cleans the hex, picks it up (E; as many as he likes, piled on his head) and hangs them up at the
## stand (E, one after the other). Each one joins the tune. With the fifth the band is whole: bunting
## and bulbs, a reward that fell out of the tuba, and from then on it plays by itself when Lumi comes
## by. At the stand he asks for a tune or lets it rest; Mr. Haddow's deck chair can be turned round.
##
## Numbers and tunes: tide_band.json, music: tide_band_player.gd, looks: tide_band_props.gd, texts:
## tide_band_words.gd. Saved in GameState.flags.tw_band: stage and spots ([x, y, z, hex], laid out on
## the first visit), got / set (instruments found / back in the band), seen, tune, chair, paid.

const Props := preload("res://planet/planets/tidewell/tide_band_props.gd")
const Words := preload("res://planet/planets/tidewell/tide_band_words.gd")
const Player := preload("res://planet/planets/tidewell/tide_band_player.gd")
const PATH: String = "res://planet/planets/tidewell/tide_band.json"
const KEY: String = "tw_band"
const WATER: int = 5  # SphereCells state
const COUNT: int = Props.COUNT
const LEAST: int = 3  # fewer places than this for the instruments: no band here
const POLL_S: float = 0.4
const SETTLE_S: float = 2.0  # after landing, before it looks for its places
const SETTLE_MAX_S: float = 12.0
const TRIES: int = 40
const STAND_AT := Vector3(0, 0, 1.2)
const CHAIR_AT := Vector3(2.8, 0, 3.0)
const STAND_M: float = 3.4
const FIND_M: float = 2.8
const CHAIR_M: float = 1.9
const FLAG_AT := Vector3(1.0, 0, -0.5)
const TO_SEA: float = 0.2  # so many hex sizes from the middle of its hex toward the water
const CLEAR_M: float = 7.0  # free of other things to use, round the stage
const CARRY_UP_M: float = 1.15
const CARRY_SIZE: float = 0.7
const BARE_M: float = 5.0  # nothing is planted or grows so near the middle of the stage


## The stage: wild plants ask it before they grow there (CellVerdure.keep_ground).
class Stage:
	extends Node3D

	func grows_at(p: Vector3) -> bool:
		return Vector2(p.x, p.z).length() > BARE_M


var field_out: Node3D  # the pieces between the bases (outskirts_field.gd)
var mail: Node3D  # the mail round, whose boat he may be aboard (mail_run.gd)
var cfg: Dictionary = {}
var player: Node3D
var _purpose_: HubPurpose
var _wait: float = 0.0
var _here_s: float = 0.0
var _t: float = 0.0
var _busy: bool = false
var _up: bool = false
var _no_room: bool = false  # until he comes again
var _rest: float = 0.0
var _at: Transform3D  # the stage: +Z the listeners, -Z the sea
var _stage: Node3D
var _seats: Array[Node3D] = []
var _bounce: Array[float] = []
var _stand: Node3D
var _chair: Node3D
var _turning: bool = false
var _gull: Node3D
var _lights: Node3D
var _finds: Dictionary = {}  # instrument -> its place in the trash
var _pile: Node3D


func _init() -> void:
	name = "TideBand"
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	player = Player.new()
	player.name = "Player"
	player.set("cfg", cfg)
	add_child(player)
	player.connect("struck", func(k: int) -> void:
		if k < _bounce.size():
			_bounce[k] = 1.0)
	player.connect("ended", func() -> void: _rest = float(cfg["rest_s"]))


func _process(delta: float) -> void:
	_t += delta
	_sway(delta)
	_rest = maxf(_rest - delta, 0.0)
	_wait -= delta
	if _wait > 0.0 or _busy:
		return
	_wait = POLL_S
	if not _is_here():
		_here_s = 0.0
		_no_room = false
		if _up:
			_leave()
		return
	_here_s += POLL_S
	if _up:
		_look_about()
	elif not _no_room and (peek().has("stage") or _settled()):
		_arrive()


# --- Where it all is (a test puts its own small world here) ------------------------------------------

func _purpose() -> HubPurpose:
	if not is_instance_valid(_purpose_):
		var sites: OrbitSites = OrbitSites.of(get_parent())
		_purpose_ = sites.purpose if sites != null else null
	return _purpose_


## Lumi is at North Quay, and the quay stands.
func _is_here() -> bool:
	var p: HubPurpose = _purpose()
	if p == null or p.site != _site() or _use() == null or _lumi() == null or _field() == null:
		return false
	return _up or (p.sm.prefab(_site()) != null and not p.landmark(_site()).is_empty())


func _site() -> int:
	return int(cfg["site"])


func _use() -> Interactables:
	return get_parent().get("interactables") as Interactables


func _lumi() -> Node3D:
	return get_parent().get("patch") as Node3D


func _field() -> SphereField:
	return get_parent().get("field") as SphereField


func _pad() -> Vector3:
	return _purpose().sm.pad_xf(_site()).origin


func _region() -> PackedInt32Array:
	return PackedInt32Array(_purpose().sm.regions[_site()])


func _on_pad(c: int) -> bool:
	return _purpose().sm.cells.has_flag(c, SphereCells.F_HUB) or _field().hex_hub[c] != 0


## Hexes that belong to something else: the outposts, the old TV.
func _taken() -> Dictionary:
	var out: Dictionary = {}
	var posts: Outposts = get_parent().get("outposts") as Outposts
	if posts != null and posts.hub_index == _site():
		for s: Dictionary in posts.spots:
			out[int(s["hex"])] = true
	var tv: Dictionary = VisionTvs.saved_spot(_site())
	if not tv.is_empty():
		out[int(tv["hex"])] = true
	return out


## The base has had a moment to lay out its own things, so that the band keeps clear of them.
func _settled() -> bool:
	if _here_s < SETTLE_S:
		return false
	var posts: Outposts = get_parent().get("outposts") as Outposts
	return posts == null or posts.hub_index == _site() or _here_s > SETTLE_MAX_S


# --- What is saved -----------------------------------------------------------------------------------

static func peek() -> Dictionary:
	var v: Variant = GameState.flags.get(KEY)
	return v if v is Dictionary else {}


static func state() -> Dictionary:
	if not GameState.flags.get(KEY) is Dictionary:
		GameState.flags[KEY] = {}
	return GameState.flags[KEY]


## The instruments in a saved list ("got" or "set"). A loaded save has them as floats.
static func listed(key: String) -> Array[int]:
	var out: Array[int] = []
	for v: Variant in peek().get(key, []):
		if not int(v) in out:
			out.append(int(v))
	return out


static func carried() -> Array[int]:
	var back: Array[int] = listed("set")
	var out: Array[int] = []
	for k: int in listed("got"):
		if not k in back:
			out.append(k)
	return out


static func whole() -> bool:
	return listed("set").size() >= COUNT


static func _add(key: String, k: int) -> void:
	var now: Array[int] = listed(key)
	if not k in now:
		now.append(k)
	state()[key] = Array(now)


static func _hex_of(place: Array) -> int:
	return int(place[3])


static func _point(place: Array) -> Vector3:
	return Vector3(float(place[0]), float(place[1]), float(place[2]))


# --- Laying it out, once ------------------------------------------------------------------------------

## {stage, spots, home: the instruments there was no place for}, empty where the island has no room.
## One reach test a frame: each floods the ground round its point.
func _plan() -> Dictionary:
	var field: SphereField = _field()
	var reach: TargetReach = TargetReach.for_field(field)
	var pad: Vector3 = _pad()
	var taken: Dictionary = _taken()
	var region: Dictionary = {}
	var yard: Array[int] = []
	for c: int in _region():
		region[c] = true
		if _on_pad(c):
			yard.append(c)
	var dry: Dictionary = _ways(field, region, yard)
	var shore: Array[int] = []
	for c: int in region:
		var m: float = field.hex_center(c).distance_to(pad)
		if m >= float(cfg["stage_m"][0]) and m <= float(cfg["stage_m"][1]) and _is_free(field, c, taken) and _by_water(field, c):
			shore.append(c)
	# The nearest first; what is planted already comes after that, and last what lies over the water.
	var rank: Dictionary = {}
	for c: int in shore:
		rank[c] = field.hex_center(c).distance_to(pad) + (0.0 if dry.has(c) else 1000.0) + (300.0 if _is_planted(field, c) else 0.0)
	shore.sort_custom(func(a: int, b: int) -> bool: return float(rank[a]) < float(rank[b]))
	var stage: Array = []
	var sloping: Array = []
	for c: int in shore.slice(0, TRIES):
		await get_tree().process_frame
		if not _is_here():
			return {}
		var at: Vector3 = _stage_point(field, c)
		if _is_crowded(at, CLEAR_M) or reach.reach(at) != "":
			continue
		if _uneven(field, _stage_xf(field, c, at)) <= float(cfg["even_m"]):
			stage = [at.x, at.y, at.z, c]
			break
		if sloping.is_empty():
			sloping = [at.x, at.y, at.z, c]
	if stage.is_empty():
		stage = sloping
	if stage.is_empty():
		return {}
	var spots: Array = await _plan_spots(field, reach, _ways(field, region, [_hex_of(stage)] as Array[int]), taken, stage)
	if spots.size() < LEAST:
		return {}
	return {"stage": stage, "spots": spots, "home": range(spots.size(), COUNT)}  # a small island: the wind left those on their hooks


func _plan_spots(field: SphereField, reach: TargetReach, near: Dictionary, taken: Dictionary, stage: Array) -> Array:
	var from: Vector3 = _point(stage)
	var open: Array[int] = []
	for c: int in near:
		var m: float = field.hex_center(c).distance_to(from)
		if c != _hex_of(stage) and m >= float(cfg["find_m"][0]) and m <= float(cfg["find_m"][1]) and _is_free(field, c, taken):
			open.append(c)
	var out: Array = []
	var picked: Array[Vector3] = [from]
	var gap: float = float(cfg["gap_m"])
	while out.size() < COUNT and not open.is_empty():
		var c: int = _pick(field, open, picked, gap)
		if c < 0:
			gap *= 0.8  # a small island: closer together
			if gap < 9.0:
				break
			continue
		open.erase(c)
		await get_tree().process_frame
		if not _is_here():
			return []
		var at: Vector3 = field.terrain.ground(field.hex_center(c).normalized())
		if _is_crowded(at, 5.0) or reach.reach(at) != "":
			continue
		out.append([at.x, at.y, at.z, c])
		picked.append(at)
	return out


## The next place for an instrument: each a little farther from the stage than the last, spread round
## the quay, and under trash where there is any left.
func _pick(field: SphereField, open: Array[int], picked: Array[Vector3], gap: float) -> int:
	var want: float = lerpf(float(cfg["find_m"][0]) + 4.0, float(cfg["find_m"][1]) * 0.85, float(picked.size() - 1) / (COUNT - 1))
	var best: int = -1
	var best_score: float = INF
	for c: int in open:
		var at: Vector3 = field.hex_center(c)
		var room: float = INF
		for p: Vector3 in picked:
			room = minf(room, p.distance_to(at))
		if room < gap:
			continue
		var score: float = absf(at.distance_to(picked[0]) - want) - minf(room, 45.0) * 0.5 + (30.0 if field.is_clean(c) else 0.0) + (30.0 if _is_planted(field, c) else 0.0)
		if score < best_score:
			best_score = score
			best = c
	return best


func _is_free(field: SphereField, c: int, taken: Dictionary) -> bool:
	return not taken.has(c) and not field.is_water(c) and field.cells.state[c] != WATER and not _on_pad(c)


## Planted, growing or restored (SphereCells state).
static func _is_planted(field: SphereField, c: int) -> bool:
	return field.cells.state[c] in [2, 3, 4]


## Every hex of the region that can be walked to over land from one of these.
static func _ways(field: SphereField, region: Dictionary, from: Array[int]) -> Dictionary:
	var seen: Dictionary = {}
	var next: Array[int] = []
	for c: int in from:
		seen[c] = true
		next.append(c)
	while not next.is_empty():
		var c: int = next.pop_back()
		for n: int in field.grid.neighbors(c):
			if region.has(n) and not seen.has(n) and not field.is_water(n):
				seen[n] = true
				next.append(n)
	return seen


static func _by_water(field: SphereField, c: int) -> bool:
	for n: int in field.grid.neighbors(c):
		if field.is_water(n):
			return true
	return false


## From the middle of a shore hex to the sea.
static func _to_sea(field: SphereField, c: int) -> Vector3:
	var mid: Vector3 = field.hex_center(c)
	var out := Vector3.ZERO
	for n: int in field.grid.neighbors(c):
		if field.is_water(n):
			out += (field.hex_center(n) - mid).normalized()
	out = out.slide(mid.normalized())
	return out.normalized() if out.length() > 0.05 else SphereGrid.frame(mid.normalized()).z


static func _stage_point(field: SphereField, c: int) -> Vector3:
	return field.terrain.ground((field.hex_center(c) + _to_sea(field, c) * field.hex_size * TO_SEA).normalized())


static func _stage_xf(field: SphereField, c: int, at: Vector3) -> Transform3D:
	return _upright(at, -_to_sea(field, c))


## Upright at the point, +Z along `ahead`.
static func _upright(at: Vector3, ahead: Vector3) -> Transform3D:
	var up: Vector3 = at.normalized()
	var z: Vector3 = ahead.slide(up)
	z = z.normalized() if z.length() > 0.001 else SphereGrid.frame(up).z
	return Transform3D(Basis(up.cross(z).normalized(), up, z), at)


static func post_at(k: int) -> Vector3:
	return Vector3((k - 2) * 1.55, 0, -2.0 + absf(k - 2) * 0.5)


## How far the ground under the posts, the notice and the chair rises and falls.
static func _uneven(field: SphereField, xf: Transform3D) -> float:
	var low: float = INF
	var high: float = -INF
	for p: Vector3 in [post_at(0), post_at(2), post_at(4), STAND_AT, CHAIR_AT]:
		var y: float = _grounded(field, xf, p).y
		low = minf(low, y)
		high = maxf(high, y)
	return high - low


## A point of the stage, put down on the ground under it.
static func _grounded(field: SphereField, xf: Transform3D, p: Vector3) -> Vector3:
	return Vector3(p.x, (xf.affine_inverse() * field.terrain.ground((xf * p).normalized())).y, p.z)


## Something else to use, or a shack of the outskirts, stands here.
func _is_crowded(at: Vector3, m: float) -> bool:
	if _use().crowds(at, m):
		return true
	if field_out == null or not field_out.has_method("solid_circles_near"):
		return false
	for e: Array in field_out.call("solid_circles_near", at.normalized(), 25.0):
		if (e[0] as Vector3).angle_to(at) * at.length() < float(e[1]) + m * 0.6:
			return true
	return false


# --- Setting it up --------------------------------------------------------------------------------------

func _arrive() -> void:
	_busy = true
	if peek().has("stage") and not _fits(_field(), peek()["stage"]):
		state().erase("stage")  # a globe built anew: other hexes, so other places; what is found stays found
	if not peek().has("stage"):
		var found: Dictionary = await _plan()
		if not _is_here():
			_busy = false
			return  # flown on before it was done: laid out on the next visit
		if found.is_empty():
			_no_room = true
			_busy = false
			return
		state()["stage"] = found["stage"]
		state()["spots"] = found["spots"]
		for k: int in found["home"]:
			_add("got", k)
			_add("set", k)
		print("[tw-band] the stage and %d places" % (found["spots"] as Array).size())
	_set_up()
	_busy = false


## Whether a saved place still lies in the hex it was saved with.
static func _fits(field: SphereField, place: Array) -> bool:
	var c: int = _hex_of(place)
	return c >= 0 and c < field.hex_count() and not field.is_water(c) and field.hex_center(c).distance_to(_point(place)) < field.hex_size * 1.5


func _set_up() -> void:
	var field: SphereField = _field()
	var place: Array = peek()["stage"]
	_at = _stage_xf(field, _hex_of(place), _point(place))
	_stage = Stage.new()
	_stage.name = "Stage"
	add_child(_stage)
	_stage.global_transform = _at
	_bar_plants(_hex_of(place))
	for k: int in COUNT:
		var post: Node3D = Props.post(k)
		post.name = "Post%d" % k
		post.position = _grounded(field, _at, post_at(k))
		_stage.add_child(post)
		var seat := Node3D.new()
		seat.name = "Seat"
		seat.transform = Props.hang(k)
		post.add_child(seat)
		_seats.append(seat)
		_bounce.append(0.0)
		_dress(k)
	var ears: Array[Node3D] = []
	ears.assign(_seats)
	player.set("at", ears)
	_stand = Props.stand()
	_stand.name = "Notice"
	_stand.position = _grounded(field, _at, STAND_AT)
	_stage.add_child(_stand)
	_chair = Props.chair()
	_chair.name = "Chair"
	_chair.position = _grounded(field, _at, CHAIR_AT)
	_chair.rotation.y = PI if _is_turned() else 0.0
	_stage.add_child(_chair)
	var use: Interactables = _use()
	use.mark_build(use.register(_stand, STAND_M, _stand_prompt, _use_stand, func() -> bool: return _stage_clean() and _on_foot()), true, INF, func() -> bool: return not carried().is_empty())
	use.register(_chair, CHAIR_M, _chair_prompt, _use_chair, func() -> bool: return _stage_clean() and _on_foot() and not _turning)
	var got: Array[int] = listed("got")
	var spots: Array = peek()["spots"]
	for k: int in spots.size():
		if not k in got:
			_lay(k, spots[k])
	_up = true
	_dress_pile()
	_dress_whole()
	if _is_turned():
		_seat_gull()


## No tree grows up through the band: neither a wild one nor one the robots plant.
func _bar_plants(hex: int) -> void:
	var wild: CellVerdure = get_parent().get_node_or_null("CellVerdure") as CellVerdure
	if wild != null:
		wild.keep_ground(_stage, _at.origin, BARE_M)
	var garden: Garden = get_parent().get("garden") as Garden
	if garden == null or garden.keep_off.is_valid():
		return
	var middle: Vector3 = _at.origin
	garden.keep_off = func(p: Vector3) -> bool: return p.distance_to(middle) < BARE_M
	for slot: int in garden.hex_slots.get(hex, []):
		garden._paving.erase(slot)  # asked before the stage was known


## An instrument in the trash, with its flag.
func _lay(k: int, place: Array) -> void:
	var root := Node3D.new()
	root.name = "Find%d" % k
	add_child(root)
	root.global_transform = _upright(_point(place), _at.origin - _point(place))
	var thing: Node3D = Props.instrument(k)
	thing.name = "Thing"
	thing.rotation.y = 0.5 + 1.1 * k
	thing.visible = _field().is_clean(_hex_of(place))
	root.add_child(thing)
	var flag: Node3D = Props.flag(k)
	flag.name = "Flag"
	flag.position = FLAG_AT
	root.add_child(flag)
	_finds[k] = root
	var use: Interactables = _use()
	use.mark_build(use.register(root, FIND_M, func() -> String: return Words.pick_up(k) % "E", take.bind(k), can_take.bind(k)), true)  # before a bale lying there


func _leave() -> void:
	player.call("stop")
	player.set("at", [] as Array[Node3D])
	var use: Interactables = _use()
	for n: Node3D in [_stand, _chair]:
		if use != null and is_instance_valid(n):
			use.unregister(n)
	for k: int in _finds:
		if use != null:
			use.unregister(_finds[k])
		(_finds[k] as Node3D).queue_free()
	_finds.clear()
	for n: Node3D in [_stage, _pile]:
		if is_instance_valid(n):
			n.queue_free()
	_stage = null
	_stand = null
	_chair = null
	_gull = null
	_lights = null
	_pile = null
	_seats.clear()
	_bounce.clear()
	_turning = false
	_up = false


# --- Looks that follow the state ---------------------------------------------------------------------------

func _dress(k: int) -> void:
	for old: Node in _seats[k].get_children():
		old.queue_free()
	if not k in listed("set"):
		return
	_seats[k].add_child(Props.instrument(k))
	_seats[k].get_parent().add_child(Props.ropes(k))


## What he has found and not yet hung up, piled on Lumi's head.
func _dress_pile() -> void:
	if is_instance_valid(_pile):
		_pile.queue_free()
	_pile = null
	var have: Array[int] = carried()
	var lumi: Node3D = _lumi()
	if have.is_empty() or lumi == null:
		return
	_pile = Node3D.new()
	_pile.name = "BandPile"
	lumi.add_child(_pile)
	_pile.position = Vector3(0, CARRY_UP_M, 0)
	LoadOffLens.watch(_pile)
	var y: float = 0.0
	for k: int in have:
		var thing: Node3D = Props.instrument(k)
		thing.scale = Vector3.ONE * CARRY_SIZE
		thing.position.y = y
		thing.rotation.y = 0.35 * (k - 2)
		_pile.add_child(thing)
		y += Props.TALL[k] * CARRY_SIZE + 0.01


func _dress_whole() -> void:
	if not whole() or is_instance_valid(_lights):
		return
	var tops := PackedVector3Array()
	for k: int in COUNT:
		tops.append(_grounded(_field(), _at, post_at(k)) + Vector3(0, Props.POST_H - 0.02, 0))
	_lights = Props.bunting(tops)
	_lights.name = "Bunting"
	_stage.add_child(_lights)


func _sway(delta: float) -> void:
	if not _up:
		return
	var still: bool = Settings.reduced_motion
	for k: int in _seats.size():
		if _bounce[k] <= 0.0:
			continue  # it hangs still
		_bounce[k] = move_toward(_bounce[k], 0.0, delta * 5.0)
		var home: Transform3D = Props.hang(k)
		var b: float = 0.0 if still else _bounce[k]
		_seats[k].transform = home * Transform3D(Basis(Vector3.FORWARD, 0.05 * b * (1.0 if k % 2 == 0 else -1.0)).scaled(Vector3.ONE * (1.0 + 0.05 * b)), Vector3(0, 0.03 * b, 0))
	if is_instance_valid(_pile):
		_pile.rotation = Vector3.ZERO if still else Vector3(0.02 * sin(_t * 2.3), 0, 0.03 * sin(_t * 1.7))


# --- Coming by ----------------------------------------------------------------------------------------------

func _look_about() -> void:
	var spots: Array = peek().get("spots", [])
	for k: int in _finds:
		((_finds[k] as Node3D).get_node("Thing") as Node3D).visible = _field().is_clean(_hex_of(spots[k]))
	var away: float = _lumi().global_position.distance_to(_at.origin)
	if not peek().get("seen", false) and away < float(cfg["see_m"]):
		state()["seen"] = true
		EventBus.toast.emit(Words.seen(not _stage_clean()), "story")
	if bool(player.call("is_playing")):
		if away > float(cfg["leave_m"]) or _is_held():
			player.call("stop")
			_rest = minf(float(cfg["rest_s"]), 10.0)
	elif whole() and _rest <= 0.0 and away < float(cfg["hear_m"]) and _may_start():
		if bool(peek().get("paid", false)):
			_play(int(cfg["passes"]))
		else:
			_finish()  # laid out again where there was room for fewer: the last one hung there already


## A film, a race or the loading screen: the band is quiet and no page opens.
func _is_held() -> bool:
	return Loader.active or StoryScene.busy(get_parent()) or Races.running(get_parent())


## The map, the rocket's list, a menu or a letter is open.
func _is_covered() -> bool:
	var world: Node = get_parent()
	return world.has_method("any_screen_open") and bool(world.call("any_screen_open"))


## The band does not start on its own over any of those, a voice or a song on Juno's radio.
func _may_start() -> bool:
	return not _is_held() and not _is_covered() and not Audio.voice_busy() and Tunes.now_playing() == ""


## Aboard the mail boat E is for the boat. Every race on Tidewell is sailed, so this keeps the band out
## of them too.
func _on_foot() -> bool:
	var boat: Node3D = mail.get("boat") as Node3D if is_instance_valid(mail) else null
	return boat == null or not bool(boat.get("aboard"))


func _play(passes: int = 1) -> void:
	player.call("play", int(peek().get("tune", 0)), listed("set"), passes)


func _stage_clean() -> bool:
	return _up and _field().is_clean(_hex_of(peek()["stage"]))


func _is_turned() -> bool:
	return bool(peek().get("chair", false))


# --- E ------------------------------------------------------------------------------------------------------

func can_take(k: int) -> bool:
	return _up and _on_foot() and _finds.has(k) and not k in listed("got") and _field().is_clean(_hex_of(peek()["spots"][k]))


func take(k: int) -> void:
	if not can_take(k):
		return
	_add("got", k)
	var root: Node3D = _finds[k]
	var at: Vector3 = root.global_position
	_finds.erase(k)
	_use().unregister(root)
	root.queue_free()
	Audio.play("tw_mail_haul_in")
	Vfx.burst("dust", at + at.normalized() * 0.4, FxPalette.dust(0.4), 0.8)
	player.call("taste", k, at + at.normalized())
	_dress_pile()
	var line: String = Words.found(k) + "\n" + Words.count_found(listed("got").size(), COUNT)
	if not peek().get("seen", false):
		line += "\n" + Words.where()
	EventBus.toast.emit(line, "story")


func _stand_prompt() -> String:
	var have: Array[int] = carried()
	if not have.is_empty():
		return Words.hang_up(have[0]) % "E"
	if not whole():
		return Words.read_notice() % "E"
	if bool(player.call("is_playing")):
		return Words.ask_rest() % "E"
	return Words.ask_for(_next_tune()) % "E"


func _use_stand() -> void:
	if not _stage_clean():
		return
	if not carried().is_empty():
		hang_up(carried()[0])
	elif not whole():
		_read(Words.notice())
	elif bool(player.call("is_playing")):
		player.call("stop")
		_rest = float(cfg["rest_s"])
	else:
		state()["tune"] = _next_tune()
		_play()


## The band has two tunes and takes turns.
func _next_tune() -> int:
	return (int(peek().get("tune", 0)) + 1) % (cfg["tunes"] as Array).size()


func hang_up(k: int) -> void:
	if not _stage_clean() or not k in carried():
		return
	_add("set", k)
	_dress(k)
	_dress_pile()
	Audio.play("clunk", 1.1, -6.0)
	Vfx.burst("puff", _seats[k].global_position, FxPalette.dust(0.3), 0.6)
	if whole():
		_finish()
		return
	_play()
	EventBus.toast.emit(Words.count_back(listed("set").size(), COUNT), "info")


## The fifth instrument is back. Once.
func _finish() -> void:
	_dress_whole()
	if bool(peek().get("paid", false)):
		return
	state()["paid"] = true
	state()["tune"] = 0
	var gift: Dictionary = cfg["reward"]
	GameState.award_scaled_cubes(float(gift["cubes"]))
	GameState.add_currency("parts", BigNum.from_float(float(gift["parts"])))
	Audio.play("ding", 1.0, -6.0)
	_play(int(cfg["passes"]))
	EventBus.toast.emit(Words.together() + "\n" + Words.rattle(L10nFmt.rewards(gift)), "story")


func _chair_prompt() -> String:
	return (Words.turn_chair() if whole() and not _is_turned() else Words.read_chair()) % "E"


func _use_chair() -> void:
	if not _stage_clean():
		return
	if _is_turned():
		_read(Words.chair_after())
	elif whole():
		_turn_chair()
	else:
		_read(Words.chair_before())


## Round it goes: on the other side there is another letter, and a gull has been waiting for the seat.
func _turn_chair() -> void:
	state()["chair"] = true
	_turning = true
	Audio.play("sweep", 0.8, -6.0)
	var chair: Node3D = _chair
	var turn: Tween = chair.create_tween()
	turn.tween_property(chair, "rotation:y", PI, 0.9).set_trans(Tween.TRANS_SINE)
	turn.tween_interval(0.3)
	turn.tween_callback(_chair_turned)


## The letter on that side waits for the map to close. If he flies off meanwhile, E at the chair shows it later.
func _chair_turned() -> void:
	var chair: Node3D = _chair
	await StoryScene.screen_free(self, get_parent())
	if _chair == null or _chair != chair:
		return
	_turning = false
	if _is_held():  # a race or a flight began: the letter waits for the next E
		_seat_gull()
		return
	_read(Words.chair_after())
	_land_gull()


func _gull_seat() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, PI), Props.CHAIR_BAR).scaled_local(Vector3.ONE * Props.GULL_SIZE)


func _seat_gull() -> void:
	if is_instance_valid(_gull):
		_gull.queue_free()
	_gull = Props.gull(false)
	_gull.name = "Gull"
	_chair.add_child(_gull)
	_gull.transform = _gull_seat()


func _land_gull() -> void:
	if Settings.reduced_motion:
		_seat_gull()
		EventBus.toast.emit(Words.gull(), "story")
		return
	var bird: MultiMeshInstance3D = Props.gull(true)
	bird.name = "Gull"
	_chair.add_child(bird)
	_gull = bird
	var seat: Transform3D = _gull_seat()
	var from: Vector3 = seat.origin + Vector3(-3.0, 6.0, -13.0)  # from behind the chair, the way it looks
	bird.transform = Transform3D(seat.basis, from)
	var glide: Tween = bird.create_tween()
	glide.tween_method(func(f: float) -> void:
		bird.transform = Transform3D(seat.basis, from.lerp(seat.origin, f) + Vector3(0, 0.7 * sin(PI * f), 0))
		bird.multimesh.set_instance_custom_data(0, Color(f * 34.0, 0.12 + 0.6 * smoothstep(0.7, 0.95, f), Props.Shore.GULL_POSE, 0.5)), 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	glide.tween_callback(func() -> void:
		_seat_gull()
		Audio.play("gull", 1.0, -10.0)
		EventBus.toast.emit(Words.gull(), "story"))


func _read(doc: Dictionary) -> void:
	var viewer: DocumentView = get_parent().get("doc_view") as DocumentView
	if viewer == null:
		return
	var orbit: Node = get_parent().get("orbit") as Node
	if orbit != null and orbit.has_method("set_input"):
		orbit.call("set_input", false)
	Audio.play("tw_mail_page")
	viewer.show_doc(doc)
