extends Node3D
## Optional open-country encounter: a small robot pest out in the dirty land of Verdance.
## It belongs to one dirty hex (`cell`, its home and the key of its reward for good), never owns any
## of that hex's pieces, and has no body, so it cannot obstruct Lumi, Juno or the crew.
## When Lumi comes near it rears up, walks at him across hexes, bumps him (a small shove, a little
## loose junk out of the chest), backs off, and goes home at the end of its leash, at a yard, a road
## or water. Two tossed tins end it and it pays once, whatever happened to its hex meanwhile.
## It only picks on a Lumi who can answer (scoop out, hands free), Juno names it the first time, and
## one that was sent home a few times without a tin thrown loses interest and folds away.
## There is one node and so at most one beetle at a time. Numbers: data/scrap_beetles.json.
## Saved in GameState.flags: scrap_beetle_<cell> (paid), beetle_fight (a fight under way, so
## Continue brings it back), beetle_spill (loose junk lying about) and beetle_met (Juno's line was said).

const ACCENT := Color("#ffbd48")
const CYAN := Color("#50ffdf")
const FIGHT := "beetle_fight"
const SPILL := "beetle_spill"
const MET := "beetle_met"
const WAIT := "beetle_wait"
const SCAN_S := 0.75
const STEER_S := 0.2
const TURNS: Array[float] = [0.0, 0.55, -0.55, 1.1, -1.1, 1.7, -1.7]
const STUCK_S := 2.0
const TOSS_COS := 0.72  # how squarely the view must face it for a toss (wider with easier puzzles)
const RIDE_M := 0.57
## Its body near, further off and far: the same named parts on the same pivots. docs/ART_LOG.md, slot 38.
const RIGS: Array[String] = ["res://assets/critters/beetle/beetle.glb", "res://assets/critters/beetle/beetle_mid.glb", "res://assets/critters/beetle/beetle_far.glb"]

enum Mood { REST, NOTICE, HUNT, BACK, HOME }

static var cfg: Dictionary = {}

var sites: OrbitSites
var lumi: Patch
var cell := -1
var hits := 0
var mood := Mood.REST
var bumps := 0
var trips := 0         # times it went home since it turned up or was last hit
var home := Vector3.ZERO
var _clock := 0.0
var _scan := 0.0
var _wait := 0.0:      # play time before the next beetle may turn up, kept in the save
	set(v):
		_wait = v
		GameState.flags[WAIT] = maxf(v, 0.0)
var _recover := 0.0
var _mood_t := 0.0
var _calm := 0.0       # leaves Lumi alone for this long
var _stuck := 0.0
var _steer := 0.0
var _heading := Vector3.ZERO
var _face := Vector3.ZERO
var _gait := 0.0
var _pace := 0.0       # how fast it walks right now (m/s)
var _size := 0.0       # it unfolds when it turns up and folds away when it leaves
var _leaving := false
var _beetle: Node3D
var _rig: Node3D       # what is seen, under _beetle: only this moves to keep the shoes on the ground
var _under: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]  # ground under each shoe, over the plane it stands on
var _legs: Array[Node3D] = []
var _feelers: Array[Node3D] = []
var _eyes: Array[StandardMaterial3D] = []
var _tip: Label3D
var _tin: Node3D
var _flight := -1.0
var _from := Vector3.ZERO
var _spills: Array[Dictionary] = []  # {type, vol, at, node, t: seconds of flight left (-1 = lying)}
var _spill_scan := 0.0
var _box: PhysicsShapeQueryParameters3D


static func num(key: String) -> float:
	return float(_cfg().get(key, 0.0))


static func _cfg() -> Dictionary:
	if cfg.is_empty():
		cfg = Economy.read_json("res://data/scrap_beetles.json")
	return cfg


static func attach(owner_sites: OrbitSites, player: Patch) -> void:
	if owner_sites.has_node("ScrapBeetles"):
		return
	var encounter := new()
	encounter.name = "ScrapBeetles"
	encounter.sites = owner_sites
	encounter.lumi = player
	owner_sites.add_child(encounter)


static func claim(flags: Dictionary, id: int) -> bool:
	var key := "scrap_beetle_%d" % id
	if id < 0 or flags.has(key):
		return false
	# No settlement receipt: it pays cubes, which are this world's own like the flag. (When it paid
	# Parts it wrote one, and an older world file then found its beetle marked paid, cubes unpaid.)
	flags[key] = true
	return true


## What a beetle pays, in cubes (Lucas: money, never Parts). It follows trade_mult like a flight's
## price, so it stays a small treat early and late.
static func reward() -> float:
	return Hub.nice(num("reward_cubes") * Hub.trade_mult())


static func arc(a: Vector3, b: Vector3, up: Vector3, t: float) -> Vector3:
	return a.lerp(b, t) + up * (4.0 * t * (1.0 - t) * clampf(a.distance_to(b) * 0.14, 0.7, 2.0))


static func in_reach(offset: Vector3, forward: Vector3) -> bool:
	return offset.length() <= num("toss_range_m") and forward.dot(offset.normalized()) > (cos(PuzzleHelp.wider(acos(TOSS_COS))) if PuzzleHelp.easier() else TOSS_COS)


## How long it sits up before it comes: the time to turn to it or walk away.
static func notice_s() -> float:
	return PuzzleHelp.wider(num("notice_s"))


func _ready() -> void:
	_wait = maxf(num("first_wait_s"), float(GameState.flags.get(WAIT, 0.0)))
	# Read in the background, so the first beetle does not stop the game. The far body wears the same
	# pictures and is quick after it (both at once would wait on each other's).
	if BuildBudget.threads_ok():
		ResourceLoader.load_threaded_request(RIGS[0])
	_restore_spills()


## Dev and tests: the next scan may bring a beetle.
func skip_wait() -> void:
	_wait = 0.0
	_scan = 0.0


func _physics_process(delta: float) -> void:
	_scan -= delta
	if cell < 0 and _scan > 0.0 and _spills.is_empty():
		return
	if not is_instance_valid(lumi) or not lumi.is_inside_tree():
		return
	if not _awake():
		if _tip:
			_tip.hide()
		return
	if not _spills.is_empty():
		_tend_spills(delta)
	if cell < 0:
		if _scan > 0.0:
			return
		_scan = SCAN_S
		_wait -= SCAN_S
		if not _resume_fight() and _wait <= 0.0:
			_find()
		if cell < 0:
			return
	_live(delta)


## False during films, titles, menus and screens, while Lumi drives or flies, and whenever his keys are taken.
func _awake() -> bool:
	var so := sites.so
	if not so.cam or so.cam.view != "follow" or lumi.cine_hold or lumi.process_mode == Node.PROCESS_MODE_DISABLED:
		return false
	if lumi.input and lumi.input.get("enabled") == false:  # Garden Mode, the telescope, a repair: his keys are taken
		return false
	var hud := so.w.get("hud") as HUD
	if hud and (not hud.visible or hud.all_held()):
		return false
	var sled := lumi.get_node_or_null("HoverSled") as HoverSled
	if sled and sled.mounted:
		return false
	return not so.w.call("any_modal_open") and not so.any_screen_open()


## Lumi took it on (a tin in the air counts), or it is already after him.
func _engaged() -> bool:
	return hits > 0 or _flight >= 0.0 or mood != Mood.REST


func _live(delta: float) -> void:
	# A tin in the air always lands. A started fight outlives its hex: the reward belongs to the
	# kill. Only an untouched, resting beetle leaves restored ground.
	if _flight < 0.0 and global_position.distance_to(lumi.global_position) > num("leave_m"):
		GameState.flags.erase(FIGHT)  # Lumi walked away from it
		_clear()
		return
	_leaving = (not _engaged() and not sites.so.globe.cells.is_dirty(cell)) or _bored()
	_size = move_toward(_size, 0.0 if _leaving else 1.0, delta * 1.6)
	if _leaving and _size <= 0.0:
		_clear()
		return
	_clock += delta
	_recover = maxf(0.0, _recover - delta)
	_calm = maxf(0.0, _calm - delta)
	_think(delta)
	_pose(delta)
	_toss(delta)


# --- Its mind ---------------------------------------------------------------------------------

func _set_mood(m: Mood) -> void:
	mood = m
	_mood_t = 0.0
	_stuck = 0.0
	_steer = 0.0


func _think(delta: float) -> void:
	_mood_t += delta
	_pace = 0.0
	var to_lumi := (lumi.global_position - global_position).slide(global_basis.y)
	match mood:
		Mood.REST:
			_turn(to_lumi, 2.0, delta)
			if not _leaving and _calm <= 0.0 and to_lumi.length() < num("notice_m") and _may_hunt() and _fair_game() and not Hotbar.radio_active():
				_notice()
		Mood.NOTICE:
			_turn(to_lumi, 7.0, delta)
			if _mood_t >= notice_s():
				_set_mood(Mood.HUNT)
		Mood.HUNT:
			if not _may_hunt() or to_lumi.length() > num("lose_m") or _stuck > STUCK_S:
				_go_home()
			elif to_lumi.length() <= num("bump_m"):
				_bump(to_lumi)
			elif _recover <= 0.0:
				_walk(to_lumi, minf(num("walk_mps"), lumi.stat("move_speed") * 0.7), delta)
		Mood.BACK:
			if _mood_t < 1.5:
				_walk(-to_lumi, num("home_mps"), delta, true)
			else:
				_turn(to_lumi, 3.0, delta)
			if _mood_t >= num("back_s"):
				if bumps >= int(num("bumps")) or not _may_hunt():
					_go_home()
				else:
					_set_mood(Mood.HUNT)
		Mood.HOME:
			var way := (home - global_position).slide(global_basis.y)
			if way.length() < 0.5 or _stuck > STUCK_S * 2.0:  # boxed in: it rests where it is
				bumps = 0
				_set_mood(Mood.REST)
			elif _calm <= 0.0 and to_lumi.length() < num("notice_m") * 0.7 and _may_hunt() and _fair_game() and not Hotbar.radio_active():
				bumps = 0
				_notice()
			else:
				_walk(way, num("home_mps"), delta)


## Lumi is somewhere a beetle goes: near its home, on dry open ground.
func _may_hunt() -> bool:
	var at := lumi.global_position
	return at.distance_to(home) < num("leash_m") and global_position.distance_to(home) < num("leash_m") and not off_limits(at)


## Lumi could toss scrap at it: the scoop is out and he carries nothing. A beetle never starts on a
## Lumi who is planting, watering or hauling bales (one already after him carries on).
func _fair_game() -> bool:
	return lumi.tool == Patch.Tool.SCOOP and lumi.carried.is_empty()


## Sent home a few times and no tin ever thrown: it is back at rest and folds away for this outing.
func _bored() -> bool:
	return mood == Mood.REST and hits == 0 and _flight < 0.0 and trips >= int(num("trips"))


func _notice() -> void:
	_set_mood(Mood.NOTICE)
	if not GameState.flags.has(MET):  # once per save: what it is, and that it is optional
		GameState.flags[MET] = true
		Subtitles.say(tr("A scrap beetle. Toss some scrap at it for cubes, or just walk away."), "glim")
	Audio.play_at("squeak", global_position, 1.5, -12.0)
	Audio.play_at("servo", global_position, 1.25, -14.0)


func _go_home() -> void:
	trips += 1
	_calm = num("rest_s")
	_set_mood(Mood.HOME)


func _bump(to_lumi: Vector3) -> void:
	bumps += 1
	_set_mood(Mood.BACK)
	var up := global_basis.y
	var way := to_lumi.normalized() if to_lumi.length() > 0.05 else _face
	Audio.play_at("clunk", global_position, 1.3, -9.0)
	Vfx.burst("dust", global_position + _face * 1.2 + up * 0.3, FxPalette.dust(0.4), 0.6)
	if lumi.model:
		lumi.model.squash(0.25)
	lumi.rumble(0.12, 0.2, 0.08)
	if lumi.sphere_motor:
		# Through his own motor, so walls and the shore stop him as they always do.
		lumi.sphere_motor.hv += way * num("push_mps")
	_spill(way)


# --- Walking ----------------------------------------------------------------------------------

## Ground no beetle sets foot on: water, a base's yard, reserved building ground, a road into a base.
func off_limits(at: Vector3) -> bool:
	var globe := sites.so.globe
	var c := globe.grid.cell_at(at.normalized())
	if globe.cells.state[c] == OrbitPlanet.WATER or globe.cells.has_flag(c, SphereCells.F_HUB) or globe.cells.has_flag(c, SphereCells.F_SITE):
		return true
	return globe.terrain.on_service_road(at, 1.5) or _near_base(at, num("yard_clear_m") - num("leash_m"))


func _near_base(at: Vector3, r: float) -> bool:
	for s: Dictionary in sites.sm.sites:
		if at.distance_to((s["transform"] as Transform3D).origin) < r:
			return true
	return false


func _turn(to: Vector3, rate: float, delta: float) -> void:
	var up := global_basis.y
	var want := to.slide(up)
	if want.length_squared() < 0.01:
		return
	var a := _face.signed_angle_to(want, up)
	_face = _face.rotated(up, a * minf(delta * rate, 1.0)).slide(up).normalized()


## One step over the ground towards `to`, round what stands in the way.
func _walk(to: Vector3, speed: float, delta: float, backwards := false) -> void:
	var up := global_basis.y
	_steer -= delta
	if _steer <= 0.0:
		_steer = STEER_S
		_heading = _clear_way(to.slide(up).normalized())
	if _heading == Vector3.ZERO:
		_stuck += delta
		_turn(to, 4.0, delta)
		return
	_stuck = maxf(0.0, _stuck - delta * 0.5)
	_turn(-_heading if backwards else _heading, 5.0, delta)
	_pace = -speed if backwards else speed
	_stand_at(global_position + _heading.slide(up).normalized() * speed * delta)


func _clear_way(wish: Vector3) -> Vector3:
	var up := global_basis.y
	for turn: float in TURNS:
		var dir := wish.rotated(up, turn)
		var at := sites.so.globe.terrain.ground((global_position + dir * 1.5).normalized())
		if absf(at.length() - global_position.length()) < 1.0 and not off_limits(at) and _fits(at, dir):
			return dir
	return Vector3.ZERO


func _stand_at(at: Vector3) -> void:
	var globe := sites.so.globe
	var up := at.normalized()
	var pt := globe.terrain.ground(up)
	var tilt := globe.terrain.ground_normal(up)
	_face = _face.slide(tilt).normalized() if _face.slide(tilt).length() > 0.01 else SphereGrid.frame(up).z
	global_transform = Transform3D(Basis(tilt.cross(_face), tilt, _face), pt)
	for i: int in _legs.size():
		var foot := (_cfg()["shoes"] as Array)[i][0] as Array
		var spot := global_transform * (_legs[i].position + Vector3(foot[0], 0.0, foot[2])).slide(Vector3.UP)
		_under[i] = to_local(globe.terrain.ground(spot.normalized())).y


## Nothing solid (heaps, props, walls, bales, robots) stands in the space a beetle takes up.
func _fits(at: Vector3, face: Vector3) -> bool:
	if _box == null:
		var fit: Array = _cfg()["fit_m"]
		var shape := BoxShape3D.new()
		shape.size = Vector3(fit[0], fit[1], fit[2])
		_box = PhysicsShapeQueryParameters3D.new()
		_box.shape = shape
		_box.collision_mask = PhysLayers.SOLID | PhysLayers.CUBE | PhysLayers.ROBOT
	var up := sites.so.globe.terrain.ground_normal(at.normalized())
	var z := face.slide(up).normalized()
	_box.transform = Transform3D(Basis(up.cross(z), up, z), at + up * (0.35 + (_box.shape as BoxShape3D).size.y * 0.5))
	return get_world_3d().direct_space_state.intersect_shape(_box, 1).is_empty()


# --- Looks ------------------------------------------------------------------------------------

func _pose(delta: float) -> void:
	var walking := absf(_pace) > 0.01
	_gait += _pace * delta * 4.2
	var rear := 0.0
	if mood == Mood.NOTICE:  # the tell: it sits up, feelers high, eyes bright
		rear = sin(clampf(_mood_t / notice_s(), 0.0, 1.0) * PI)
	var lunge := maxf(0.0, 1.0 - _mood_t / 0.25) if mood == Mood.BACK else 0.0
	_beetle.scale = Vector3.ONE * maxf(_size, 0.01)
	_beetle.position = Vector3(0.0, (RIDE_M + rear * 0.22 + _recover * 0.6) * _size + (absf(sin(_gait)) * 0.06 if walking else sin(_clock * 3.0) * 0.03), lunge * 0.35)
	_beetle.rotation = Vector3(-_recover - rear * 0.42 + lunge * 0.2, 0.0, sin(_gait) * 0.05 if walking else 0.0)
	for i: int in _legs.size():
		var side := -1.0 if i < 3 else 1.0
		var step := _gait + PI * (i % 2)
		if walking:
			_legs[i].rotation = Vector3(0.0, -side * sin(step) * 0.42, side * maxf(0.0, cos(step)) * 0.38)
		else:
			var front := rear if i % 3 == 2 else 0.0
			_legs[i].rotation = Vector3(0.0, -side * front * 0.5, side * (front * 0.7 + maxf(0.0, sin(_clock * 1.7 + i * 2.1) - 0.9)))
	for i: int in _feelers.size():
		_feelers[i].rotation = Vector3(-0.5 * rear + sin(_clock * 2.3 + i * 1.7) * 0.09, 0.0, 0.0)
	_foot()
	var glow := 0.3 + rear * 0.6 + (0.15 if mood == Mood.HUNT else 0.0)
	for mat: StandardMaterial3D in _eyes:
		mat.emission_energy_multiplier = glow


## A bump or a leap tips the body, which would push shoes into the ground: the seen body (not the
## beetle's place, aim point or free space) rises or sinks until its lowest shoe just stands.
func _foot() -> void:
	_rig.position = Vector3.ZERO
	var low := lowest_shoe()
	_rig.position = _beetle.basis.inverse() * (Vector3.UP * -low)


## Height of the lowest shoe corner over the ground under it, in metres (tests too).
func lowest_shoe() -> float:
	var low := INF
	var seat := _beetle.transform * _rig.transform
	for i: int in _legs.size():
		var leg := seat * _legs[i].transform
		for at: Array in (_cfg()["shoes"] as Array)[i]:
			low = minf(low, (leg * Vector3(at[0], at[1], at[2])).y - _under[i])
	return low


# --- The toss ---------------------------------------------------------------------------------

func _toss(delta: float) -> void:
	var up := global_basis.y
	var aim := _beetle.global_position
	if _flight >= 0.0:
		_tip.hide()
		_flight = minf(1.0, _flight + delta / num("toss_s"))
		_tin.global_position = arc(_from, aim, up, _flight)
		_tin.rotation.x = _flight * TAU
		if _flight >= 1.0:
			_impact(aim)
		return
	var cam := get_viewport().get_camera_3d()
	var start := lumi.global_position + lumi.up() * 0.8
	var ready := cam and lumi.tool == Patch.Tool.SCOOP and lumi._scoop_ready() and in_reach(aim - start, (-cam.global_basis.z).slide(up).normalized())
	if ready:
		var ray := PhysicsRayQueryParameters3D.create(start, aim, PhysLayers.SOLID, [lumi.get_rid()])
		ready = get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	_tip.visible = ready
	if ready:
		_tip.text = tr("Hold %s to toss scrap  ·  %d/%d") % [Settings.glyph("scoop"), hits, int(num("hits"))]
		if _recover <= 0.0 and lumi.input and lumi.input.scoop_held():
			_from = start
			_flight = 0.0
			_tin.global_position = start
			_tin.show()
			Audio.play("blip", 1.25, -14.0)


func _impact(at: Vector3) -> void:
	_tin.hide()
	_flight = -1.0
	_recover = 0.32
	hits += 1
	trips = 0
	Vfx.burst("sparkle", at, ACCENT, 0.55)
	Audio.play("clunk", 1.5 if hits == 1 else 1.2, -10.0)
	if hits < int(num("hits")):
		GameState.flags[FIGHT] = {"cell": cell, "hits": hits}
		return
	GameState.flags.erase(FIGHT)
	if claim(GameState.flags, cell):
		var pay := reward()
		GameState.award_scaled_cubes(pay)  # a find's reward, not production: it must not raise the next Request's pay
		Audio.play("coin", 1.15, -5.0, 0.0)
		CoinFlight.receipt(at, pay)
		CoinFlight.fly(at, pay)
		EventBus.toast.emit(tr("Scrap beetle cleared!"), "info")
		Vfx.ring(at, 1.8, CYAN)
	_clear()
	var wait: Array = _cfg()["wait_s"]
	_wait = randf_range(float(wait[0]), float(wait[1]))


func _clear() -> void:
	cell = -1
	hits = 0
	bumps = 0
	trips = 0
	_set_mood(Mood.REST)
	_recover = 0.0
	_calm = 0.0
	_flight = -1.0
	_leaving = false
	_wait = num("missed_wait_s")
	if _tin:
		_tin.hide()
		_tip.hide()
	hide()


# --- Where one turns up -----------------------------------------------------------------------

func _find() -> void:
	var globe := sites.so.globe
	var here := lumi.global_position
	if _near_base(here, num("yard_clear_m") - num("look_m")):
		return
	var near := Array(globe.grid.cells_within(here.normalized(), num("look_m")))
	var centers := globe.grid.centers
	var up := here.normalized()
	near.sort_custom(func(a: int, b: int) -> bool: return centers[a].distance_squared_to(up) < centers[b].distance_squared_to(up))
	for id: int in near:
		# Stable sparse encounters across all Verdance yards and Continue.
		if hash(id) % int(num("one_in")) != 0 or GameState.flags.has("scrap_beetle_%d" % id) or not globe.cells.is_dirty(id):
			continue
		if globe.terrain.ground(globe.grid.centers[id]).distance_to(here) < num("not_nearer_m"):
			continue
		var spot := _spot(id)
		if spot != Vector3.ZERO:
			_appear(id, spot)
			return


## A fight that was under way when the game was saved goes on, dirty hex or not.
func _resume_fight() -> bool:
	var fight: Variant = GameState.flags.get(FIGHT)
	if not fight is Dictionary:
		return false
	var globe := sites.so.globe
	var id := int(fight.get("cell", -1))
	if id < 0 or id >= globe.grid.cell_count() or GameState.flags.has("scrap_beetle_%d" % id):
		GameState.flags.erase(FIGHT)
		return false
	var centre := globe.terrain.ground(globe.grid.centers[id])
	if centre.distance_to(lumi.global_position) > num("leave_m") - 5.0:
		return false
	var spot := _spot(id)
	_appear(id, spot if spot != Vector3.ZERO else centre)
	hits = clampi(int(fight.get("hits", 1)), 0, int(num("hits")) - 1)
	_calm = 2.0
	return true


func _appear(id: int, spot: Vector3) -> void:
	if not _beetle:
		_model()
	cell = id
	home = spot
	_size = 0.0
	_face = (lumi.global_position - spot).slide(spot.normalized()).normalized()
	_stand_at(spot)
	show()


## A free, level, dry place in this hex, the centre first; ZERO when there is none (or the hex's
## heaps are not laid yet, so nobody can tell).
func _spot(id: int) -> Vector3:
	var globe := sites.so.globe
	if globe.field and globe.field.materialized[id] == 0:
		return Vector3.ZERO
	if sites.is_track_cell(id):
		return Vector3.ZERO
	var centre := globe.terrain.ground(globe.grid.centers[id])
	var frame := SphereGrid.frame(globe.grid.centers[id])
	for ring: float in _cfg()["spot_rings_m"]:
		for k: int in (6 if ring > 0.0 else 1):
			var at := globe.terrain.ground((centre + frame.x.rotated(frame.y, k * TAU / 6.0) * ring).normalized())
			if globe.grid.cell_at(at.normalized()) == id and _open_ground(at):
				return at
	return Vector3.ZERO


func _open_ground(pt: Vector3) -> bool:
	if off_limits(pt) or _near_base(pt, num("yard_clear_m")):
		return false
	var globe := sites.so.globe
	var frame := SphereGrid.frame(pt.normalized())
	for dir: Vector3 in [frame.x, -frame.x, frame.z, -frame.z]:
		var side := globe.terrain.ground((pt + dir * 2.0).normalized())
		if globe.cells.state[globe.grid.cell_at(side.normalized())] == OrbitPlanet.WATER or absf(side.length() - pt.length()) > 0.8:
			return false
	return not _on_heap(pt) and _fits(pt, frame.z)


## Low heaps have no collider, so ask the field.
func _on_heap(pt: Vector3) -> bool:
	var field := sites.so.globe.field
	if field == null:
		return false
	for c: int in field.hexes_near(pt, 1):
		if field.hex_piles[c].is_empty():
			continue
		var at := field.cell_local(c, pt)
		for heap: Vector4 in field.hex_piles[c]:
			if at.distance_to(Vector2(heap.x, heap.y)) < heap.z + 1.0:
				return true
	return false


# --- Junk a bump shakes loose -----------------------------------------------------------------

## A little of what fills most of the chest, onto the ground beside Lumi. Never money or Parts.
func _spill(way: Vector3) -> void:
	var chest := lumi.compartment
	if chest.fill < 1.0 or lumi._cubing > 0.0 or _spills.size() >= int(num("spill_pieces_max")):
		return
	var type_id := ""
	for t: String in chest.contents:
		if type_id == "" or float(chest.contents[t]) > float(chest.contents[type_id]):
			type_id = t
	var vol := minf(minf(chest.fill * num("spill_share"), num("spill_max")), float(chest.contents[type_id]))
	chest.contents[type_id] = float(chest.contents[type_id]) - vol
	if chest.contents[type_id] <= 0.0001:
		chest.contents.erase(type_id)
	chest.fill = maxf(0.0, chest.fill - vol)
	_show_chest()
	var up := lumi.up()
	var side := way.rotated(up, PI * 0.5 * (1.0 if randf() < 0.5 else -1.0)).rotated(up, randf_range(-0.4, 0.4))
	var at := lumi.global_position + side * 1.1
	if off_limits(at):
		at = lumi.global_position
	at = sites.so.globe.terrain.ground(at.normalized())
	var piece := _lay_spill(type_id, vol, at)
	_save_spills()
	var node: Node3D = piece["node"]
	var from := lumi.global_position + up * 0.8
	var rest := node.global_position
	var tw := node.create_tween()
	tw.tween_method(func(t: float) -> void: node.global_position = arc(from, rest, up, t), 0.0, 1.0, 0.4)
	tw.tween_callback(Audio.pile.bind(type_id, 0.2, rest))


func _show_chest() -> void:
	var cap := lumi.capacity()
	lumi._show_chest(cap)
	EventBus.compartment_changed.emit(lumi.compartment.fill, cap)


func _lay_spill(type_id: String, vol: float, at: Vector3) -> Dictionary:
	var node := MeshInstance3D.new()
	node.top_level = true
	node.visibility_range_end = 60.0
	add_child(node)
	var up := at.normalized()
	var lift := 0.0
	var best := INF
	for m: Dictionary in (Economy.junk_types[type_id] as Dictionary).get("models", []):  # a thing of about that size
		var off := absf(float(m["vol"]) - vol)
		if off < best and AssetLib.has_mesh(str(m["id"])):
			best = off
			node.mesh = AssetLib.model_mesh(str(m["id"]))
			lift = -AssetLib.model_aabb(str(m["id"])).position.y
	if node.mesh == null:
		node.mesh = ProcMesh.rounded_box(Vector3(0.24, 0.14, 0.2), 0.03, 1)
		lift = 0.07
	node.global_transform = Transform3D(SphereGrid.frame(up).rotated(up, fposmod(vol * 97.0, TAU)), at + up * lift)
	var piece := {"type": type_id, "vol": vol, "at": at, "node": node, "t": -1.0}
	_spills.append(piece)
	return piece


## The scoop takes a spilled piece back like any other: same reach, same room in the chest. It was
## paid and counted when it was first picked up, so it only goes back in.
func _tend_spills(delta: float) -> void:
	for piece: Dictionary in _spills.duplicate():
		if piece["t"] < 0.0:
			continue
		piece["t"] -= delta
		if piece["t"] <= 0.0:
			_spills.erase(piece)
			lumi.compartment.add(piece["type"], piece["vol"])
			_save_spills()
			_show_chest()
			Audio.play("clink", 1.0, -9.0, 0.04, "scoop")
	_spill_scan -= delta
	if _spill_scan > 0.0:
		return
	_spill_scan = 0.1
	if lumi.tool != Patch.Tool.SCOOP or not lumi._scoop_ready() or not lumi.input or not (lumi.input.scoop_held() or Pace.auto_collect()):
		return
	var mouth := lumi.scoop_origin()
	var ahead := lumi.forward()
	for piece: Dictionary in _spills:
		var gap: Vector3 = ((piece["at"] as Vector3) - mouth).slide(lumi.up())
		var z := gap.dot(ahead)
		if piece["t"] >= 0.0 or z < -0.6 or z > lumi.stat("scoop_reach") or gap.slide(ahead).length() > lumi.stat("scoop_width") * 0.5 + maxf(z, 0.0) * 0.25:
			continue
		if not lumi.compartment.can_accept(lumi.capacity()):
			return
		lumi.compartment.reserve(piece["vol"])
		piece["t"] = 0.4
		var node: MeshInstance3D = piece["node"]
		if lumi.pickup_fx:
			lumi.model.scoop_take(0.3, 0.4)
			lumi.pickup_fx.launch(node.mesh, node.global_transform, 0.4, false, Color.html(str(Economy.junk_types[piece["type"]].get("cube_color", "#888888"))))
		node.queue_free()
		return


## A piece stays in the save until it is really back in the chest.
func _save_spills() -> void:
	if _spills.is_empty():
		GameState.flags.erase(SPILL)
		return
	var out: Array = []
	for piece: Dictionary in _spills:
		var at: Vector3 = piece["at"]
		out.append([piece["type"], piece["vol"], at.x, at.y, at.z])
	GameState.flags[SPILL] = out


func _restore_spills() -> void:
	var saved: Variant = GameState.flags.get(SPILL)
	if not saved is Array:
		return
	for row: Variant in saved:
		if row is Array and row.size() == 5 and Economy.junk_types.has(row[0]) and float(row[1]) > 0.0:
			_lay_spill(row[0], float(row[1]), Vector3(row[2], row[3], row[4]))


# --- Its body ---------------------------------------------------------------------------------

func _model() -> void:
	_beetle = Node3D.new()
	add_child(_beetle)
	_rig = Node3D.new()
	_beetle.add_child(_rig)
	var parts := {}  # part name -> its pivot, shared by its meshes
	var metal: StandardMaterial3D = null
	var eyes: StandardMaterial3D = null
	var tips: StandardMaterial3D = null
	for level: int in RIGS.size():
		var scene := (ResourceLoader.load_threaded_get(RIGS[level]) if ResourceLoader.load_threaded_get_status(RIGS[level]) == ResourceLoader.THREAD_LOAD_LOADED else load(RIGS[level])) as PackedScene
		var from := scene.instantiate()
		for n: Node in from.find_children("*", "MeshInstance3D", true, false):
			var src: MeshInstance3D = n
			var part := str(src.name)
			if not parts.has(part):
				var pivot := Node3D.new()
				pivot.name = part
				pivot.position = Vector3.ZERO if part == "Body" else src.position
				_rig.add_child(pivot)
				parts[part] = pivot
			var seen := MeshInstance3D.new()
			seen.mesh = src.mesh
			seen.visibility_range_begin = [0.0, num("mid_from_m"), num("far_from_m")][level]
			seen.visibility_range_end = [num("mid_from_m"), num("far_from_m"), 0.0][level]
			if part.begins_with("Feeler"):
				seen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if metal == null:  # one set for both bodies; the eyes are this beetle's alone, for its warning flash
				metal = _metal(src.mesh.surface_get_material(0))
				eyes = _lamp(metal, 0.3)
				tips = _lamp(metal, 0.4)
				_eyes.append(eyes)
			seen.set_surface_override_material(0, metal)
			if seen.mesh.get_surface_count() > 1:
				seen.set_surface_override_material(1, eyes if part == "Body" else tips)
			(parts[part] as Node3D).add_child(seen)
		from.free()
	for i: int in 6:
		_legs.append(parts["Leg%d" % (i + 1)])
	_feelers.assign([parts["FeelerL"], parts["FeelerR"]])
	_tip = Label3D.new()
	_tip.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_tip.fixed_size = true
	_tip.font_size = 32
	_tip.pixel_size = 0.0014
	_tip.outline_size = 10
	_tip.position.y = 2.0
	_tip.hide()
	add_child(_tip)
	_tin = Node3D.new()
	add_child(_tin)
	_tin.hide()
	var can := CylinderMesh.new()
	can.height = 0.4
	can.top_radius = 0.15
	can.bottom_radius = 0.14
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("#dc4633")
	can.material = red
	var body := MeshInstance3D.new()
	body.mesh = can
	_tin.add_child(body)
	for side: int in [-1, 1]:
		_part(_tin, Vector3.UP * 0.2 * side, Vector3(0.32, 0.04, 0.32), Color.SILVER)


## The file's metal in the settings the junk already wears, so the beetle brings no new shader.
func _metal(from: StandardMaterial3D) -> StandardMaterial3D:
	var mat: StandardMaterial3D = from.duplicate()
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return mat


## A lamp lens: it glows in the colours painted on it. (Its shader is the one plain lamps have.)
func _lamp(from: StandardMaterial3D, energy: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = from.albedo_texture
	mat.roughness = 0.3
	mat.emission_enabled = true
	mat.emission_texture = from.albedo_texture
	mat.emission = Color.BLACK
	mat.emission_energy_multiplier = energy
	return mat


func _part(parent: Node3D, pos: Vector3, dims: Vector3, tint: Color) -> void:
	var shell := SphereMesh.new()
	shell.radial_segments = 14
	shell.rings = 8
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.metallic = 0.4
	mat.roughness = 0.35
	shell.material = mat
	var part := MeshInstance3D.new()
	part.mesh = shell
	part.position = pos
	part.scale = dims
	parent.add_child(part)
