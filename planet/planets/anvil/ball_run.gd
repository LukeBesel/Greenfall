extends Node3D
## The ball run at Furnace Row: a big marble run which the children of the furnace crews built from
## scrap. It is for fun only: it is not on the card, no story step waits for it and nothing counts down.
##
## 1. The magnet is empty. The arrow on its mast points to a small flag, and under the trash there lies
##    the steel ball. When that hex is clean (Lumi or his robots did it), E picks it up.
## 2. E under the magnet puts it back, and E sends it up. It rolls from plate to plate, and every plate
##    rings its note of a short tune.
## 3. The eight chutes point anywhere. E at a post turns its chute by a quarter. A ball that finds no
##    plate drops beside the run and rolls home by itself. A short cut into the bowl is fine too.
## 4. All eight plates on one trip: the rust goes, the lamps stay lit, and from then on the ball goes
##    round by itself whenever Lumi is near. The chutes can still be turned.
##
## Its shape and its rules: ball_run_track.gd. One trip of the ball: ball_run_ride.gd. Its looks:
## ball_run_props.gd. hooks.gd puts it into the world.
##
## Saved: GameState.flags[STATE] = {"at": the run's place, "spot": [x, y, z, hex] of the lost ball,
## "ball": "lost", "held" or "home", "turns": the eight chutes, "done", "said": the lines Lumi has heard}.
## A trip under way is not saved: after a load the ball waits under the magnet.

const Track := preload("res://planet/planets/anvil/ball_run_track.gd")
const Ride := preload("res://planet/planets/anvil/ball_run_ride.gd")
const Props := preload("res://planet/planets/anvil/ball_run_props.gd")

const STATE: String = "anvil_ball_run"
const SITE: int = 2                              # Furnace Row
const GIFT: Dictionary = {"cubes": 1500.0, "parts": 15.0}  # waking this base gives 5000 and 40
const VOICE: String = "an_ball_run_plate"
const TUNE: Array[int] = [7, 4, 2, 4, 7, 9, 7, 4]  # half tones over C, plate by plate
const LAST_NOTE: int = 0                         # the bowl

const POLL_S: float = 0.4
const BUILD_M: float = 260.0
const CLEAR_M: float = 340.0
const HELLO_M: float = 60.0
const POST_USE_M: float = 1.9
const LIFT_USE_M: float = 2.4
const BALL_USE_M: float = 2.8
const IN_WAY_M: float = 0.95
const TURN_SPEED: float = 4.2                    # radians a second
const IDLE_S: float = 14.0                       # so long the ball rests before it goes up by itself
const IDLE_M: float = 55.0
const PARADE_S: float = 0.34                     # from plate to plate when the run comes back to life
## Where the run may stand, from the base's middle: outside the 65 m its own jobs use.
const FROM_M: float = 74.0
const TO_M: float = 90.0
const UNEVEN_M: float = 0.7
const APART_M: float = 18.0                      # from Lumi
const HEX_M: float = 6.0
const BALL_NEAR_M: float = 15.0
const BALL_FAR_M: float = 46.0
const BASE_M: float = 66.0                       # the ball lies outside this: the base's rocks and its own job (65 m) are inside

var ctx: Dictionary = {}                         # core/planet_hooks.gd
var world: Node
var yard: Node3D                                 # the run, while Lumi is near
var ride: Ride

var _state: Dictionary = {}
var _wait: float = 0.0
var _posts: Array[Node3D] = []                   # what turns
var _feet: Array[Node3D] = []
var _lamps: Array[Node3D] = []
var _rest: Dictionary = {}                       # "mast", "bowl", "pad", "whirl"
var _todo: Array[Callable] = []                  # built one a frame
var _used: Array[Node3D] = []                    # what has a prompt
var _magnet: Node3D
var _rope: Node3D
var _arrow: Node3D
var _ball: Node3D                                # on the run or at its magnet
var _find: Node3D                                # flag and ball at the place where it was lost
var _hand: Node3D                                # over Lumi's head
var _parade: float = -1.0                        # seconds since the run came back to life
var _painted: int = 0
var _idle: float = 0.0
var _hunt: Array[int] = []                       # hexes the lost ball may lie in, best first


func _init() -> void:
	name = "BallRun"


func _ready() -> void:
	if world == null:
		world = get_parent()
	setup()


## Reads the save. A value that makes no sense is put right here.
func setup() -> void:
	var kept: Variant = GameState.flags.get(STATE)
	_state = kept if kept is Dictionary else {}
	if not (_state.get("at") is Array and (_state["at"] as Array).size() == 9):
		_state.erase("at")
	if not (_state.get("spot") is Array and (_state["spot"] as Array).size() == 4):
		_state.erase("spot")
	if not (_state.get("turns") is Array and (_state["turns"] as Array).size() == Track.POSTS):
		_state["turns"] = Track.START.duplicate()
	if not str(_state.get("ball", "")) in ["lost", "held", "home"]:
		_state["ball"] = "lost"
	if not _state.get("said") is Array:
		_state["said"] = []
	_state["done"] = bool(_state.get("done", false))
	if _state["done"]:
		_state["ball"] = "home"
	ride = Ride.new()
	ride.turns = _state["turns"]
	if _state.has("at"):
		_reserve()


func _keep() -> void:
	GameState.flags[STATE] = _state


func _lumi() -> Node3D:
	return world.get("patch") as Node3D


func is_done() -> bool:
	return _state["done"]


func ball_is(where: String) -> bool:
	return str(_state["ball"]) == where


# --- The ground --------------------------------------------------------------------------------------

## Once Lumi is at Furnace Row and the base stands: a level place beside it, kept for good.
func _find_ground() -> void:
	var sites: OrbitSites = OrbitSites.of(world)
	if sites == null or sites.purpose == null or sites.purpose.site != SITE:
		return
	if sites.sm.prefab(SITE) == null or not sites.sm.prefab(SITE).is_built:
		return
	var spot: Dictionary = pick_ground(sites.sm.sites[SITE]["transform"], ctx["terrain"], ctx["grid"], ctx["cells"],
			_taken(), ctx.get("keep_out") as YardKeepOut, _lumi().global_position)
	if spot.is_empty():
		_wait = 10.0  # looking for ground takes a moment: not again at once
		return
	keep_place(spot["xf"])
	print("[ball run] it stands %.0f m from Furnace Row, ground even to %.2f m" % [
			place().origin.distance_to(sites.sm.pad_xf(SITE).origin), spot["uneven"]])
	_reserve()
	_clear_ground(sites)


func keep_place(xf: Transform3D) -> void:
	_state["at"] = [xf.origin.x, xf.origin.y, xf.origin.z, xf.basis.z.x, xf.basis.z.y, xf.basis.z.z, xf.basis.y.x, xf.basis.y.y, xf.basis.y.z]
	_keep()


func place() -> Transform3D:
	var a: Array = _state["at"]
	var up := Vector3(float(a[6]), float(a[7]), float(a[8]))
	var z := Vector3(float(a[3]), float(a[4]), float(a[5]))
	return Transform3D(Basis(up.cross(z), up, z).orthonormalized(), Vector3(float(a[0]), float(a[1]), float(a[2])))


## What stands here already and must stay free: whatever takes E, the outposts, the old TV, and what the
## save knows of this base (after Continue it may not stand there yet when the run looks for its ground).
func _taken() -> PackedVector3Array:
	var out := PackedVector3Array()
	var use: Interactables = world.get("interactables") as Interactables
	if use != null:
		for e: Dictionary in use._items:
			if is_instance_valid(e["node"]) and (e["node"] as Node3D).is_inside_tree():
				out.append((e["node"] as Node3D).global_position)
	var posts: Outposts = world.get("outposts") as Outposts
	if posts != null and posts.hub_index == SITE:
		for s: Dictionary in posts.spots:
			out.append((ctx["terrain"] as SphereTerrain).ground((ctx["grid"] as SphereGrid).centers[int(s["hex"])]))
	var tv: Dictionary = VisionTvs.saved_spot(SITE)
	if not tv.is_empty() and int(tv["hex"]) >= 0:
		out.append((ctx["terrain"] as SphereTerrain).ground((ctx["grid"] as SphereGrid).centers[int(tv["hex"])]))
	out.append_array(saved_spots(OrbitSites.of(world).sm.sites[SITE]["transform"]))
	return out


## The spots of the base's own job and of the finds still hidden here, as the save has them.
static func saved_spots(base: Transform3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for step: Dictionary in HubPlan.chain("anvil", SITE):
		var spots: Variant = HubPlan.job_peek(SITE, str(step["id"])).get("spots") if step["do"] == "job" else null
		for s: Array in spots if spots is Array else []:
			out.append(Vector3(float(s[0]), float(s[1]), float(s[2])))
	var finds: Variant = GameState.flags.get("treasure_spots")
	for d: Dictionary in Treasures.all("anvil") + Treasures.cds("anvil"):
		var find: Variant = (finds as Dictionary).get(str(d["id"])) if finds is Dictionary else null
		if int(d.get("site", -1)) == SITE and find is Dictionary and not Treasures.is_kept(str(d["id"])):
			var at: Array = (find as Dictionary).get("pos", [])
			if at.size() == 3:  # in the base's own frame
				out.append(base * Vector3(float(at[0]), float(at[1]), float(at[2])))
	return out


## The best level place round a base: {"xf", "uneven"}, {} when there is none. Its front looks at the base.
static func pick_ground(pad: Transform3D, terrain: SphereTerrain, grid: SphereGrid, cells: SphereCells, taken: PackedVector3Array,
		keep: YardKeepOut = null, lumi := Vector3.INF) -> Dictionary:
	var best: Dictionary = {}
	var best_score: float = INF
	var up: Vector3 = pad.basis.y.normalized()
	for t: int in 32:
		var out: Vector3 = pad.basis * Vector3(sin(TAU * t / 32.0), 0.0, cos(TAU * t / 32.0))
		var m: float = FROM_M
		while m <= TO_M:
			var mid: Vector3 = terrain.ground((pad.origin + out * m).normalized())
			var here: Vector3 = mid.normalized()
			var z: Vector3 = (-out).slide(here).normalized()
			var xf := Transform3D(Basis(here.cross(z), here, z).orthonormalized(), mid)
			m += 4.0
			if up.dot(here) < 0.5 or (lumi != Vector3.INF and lumi.distance_to(mid) < APART_M):
				continue
			var inv: Transform3D = xf.affine_inverse()
			var free: bool = true
			for p: Vector3 in taken:
				var q: Vector3 = inv * p
				if absf(q.x) < Track.HALF.x + 3.0 and absf(q.z) < Track.HALF.y + 3.0:
					free = false
					break
			if not free:
				continue
			var low: float = INF
			var high: float = -INF
			var c: int = grid.cell_at(here)
			for i: int in 25:
				@warning_ignore("integer_division")
				var d: Vector3 = (xf * Vector3(Track.HALF.x * (i % 5 - 2) / 2.0, 0.0, Track.HALF.y * (i / 5 - 2) / 2.0)).normalized()
				c = grid.cell_at_from(d, c)
				free = free and cells.state[c] != OrbitPlanet.WATER and (keep == null or not keep.blocks(d))
				var h: float = (inv * terrain.ground(d)).y
				low = minf(low, h)
				high = maxf(high, h)
				if not free or high - low > UNEVEN_M:
					free = false
					break
			var score: float = (high - low) * 10.0 + (m - FROM_M) * 0.1
			if free and score < best_score:
				best_score = score
				best = {"xf": xf, "uneven": high - low}
	return best


## Junk and plants keep off it. Soft: Lumi and the robots walk there.
func _reserve() -> void:
	var keep: YardKeepOut = ctx.get("keep_out") as YardKeepOut
	if keep != null:
		keep.add_world("anvil_ball_run", [[place(), Rect2(-Track.HALF, Track.HALF * 2.0)]], true)


## The hexes under it become the base's own ground: not cleaned by anyone, not counted, not paid.
func _clear_ground(sites: OrbitSites) -> void:
	var grid: SphereGrid = ctx["grid"]
	var cells: SphereCells = ctx["cells"]
	var inv: Transform3D = place().affine_inverse()
	for c: int in grid.cells_within(place().origin.normalized(), Track.HALF.length() + HEX_M * 2.0):
		var q: Vector3 = inv * (ctx["terrain"] as SphereTerrain).ground(grid.centers[c])
		if absf(q.x) < Track.HALF.x + HEX_M and absf(q.z) < Track.HALF.y + HEX_M and cells.state[c] != OrbitPlanet.WATER \
				and not cells.has_flag(c, SphereCells.F_HUB):
			sites.sm._clear_cell(c)


func _sweep_ground() -> void:
	var field: SphereField = world.get("field") as SphereField
	var sites: OrbitSites = OrbitSites.of(world)
	if field == null or sites == null:
		return
	var view: Object = world.get("view")
	var changed: PackedInt32Array = field.clear_piles_near(place().origin, Track.HALF.length())
	if view != null and view.has_method("piles_changed"):
		for c: int in changed:
			view.call("piles_changed", c)
	sites.sweep_ground(place().origin, Track.HALF.length())


## The hex the ball lies in: on this base's land but outside its yard, a short walk from the run, dirty if
## there is one, and a place Lumi can get to. Two hexes a turn are tried. With none at all the ball lies at
## its magnet.
func _find_spot() -> void:
	var field: SphereField = world.get("field") as SphereField
	var sites: OrbitSites = OrbitSites.of(world)
	if field == null or sites == null:
		return
	if _hunt.is_empty():
		var base := PackedVector3Array([(sites.sm.sites[SITE]["transform"] as Transform3D).origin, sites.sm.pad_xf(SITE).origin])
		_hunt = hexes_for_ball(field, sites.sm.regions[SITE], place().origin, _taken(), base)
	var reach: TargetReach = TargetReach.for_field(field)
	for k: int in 2:
		if _hunt.is_empty():
			_state["ball"] = "home"
			_state["spot"] = [0.0, 0.0, 0.0, -1]
			_keep()
			return
		var c: int = _hunt.pop_front()
		var at: Vector3 = field.terrain.ground(field.hex_center(c).normalized())
		if reach.reach(at) == "":
			_state["spot"] = [at.x, at.y, at.z, c]
			_keep()
			return


## `base`: the middle of the base and its pad.
static func hexes_for_ball(field: SphereField, region: PackedInt32Array, from: Vector3, taken: PackedVector3Array,
		base := PackedVector3Array()) -> Array[int]:
	var score: Dictionary[int, float] = {}
	for c: int in region:
		if field.is_water(c) or field.hex_hub[c] != 0:
			continue
		var at: Vector3 = field.terrain.ground(field.hex_center(c).normalized())
		var far: float = at.distance_to(from)
		if far < BALL_NEAR_M or far > BALL_FAR_M:
			continue
		var free: bool = true
		for p: Vector3 in taken:
			free = free and p.distance_to(at) > 7.0
		for p: Vector3 in base:
			free = free and p.distance_to(at) > BASE_M
		if free:
			score[c] = absf(far - 26.0) + (1000.0 if field.is_clean(c) else 0.0)
	var out: Array[int] = []
	out.assign(score.keys())
	out.sort_custom(func(a: int, b: int) -> bool: return score[a] < score[b] or (score[a] == score[b] and a < b))
	return out


func spot_at() -> Vector3:
	var s: Array = _state["spot"]
	return Vector3(float(s[0]), float(s[1]), float(s[2]))


## Nothing lies on the ball any more.
func spot_clean() -> bool:
	var hex: int = int((_state["spot"] as Array)[3])
	var field: HexField = world.get("field") as HexField
	return hex < 0 or field == null or field.is_clean(hex)


# --- Building it up and taking it down ---------------------------------------------------------------

func _build() -> void:
	yard = Node3D.new()
	yard.name = "Yard"
	add_child(yard)
	yard.global_transform = place()
	_sweep_ground()
	_make_voice()
	ride = Ride.new()
	ride.turns = _state["turns"]
	_painted = Track.POSTS if is_done() else 0
	_parade = -1.0
	_idle = 0.0
	for n: int in Track.POSTS:
		var f: Vector2 = Track.foot(n)
		var hold := Node3D.new()
		hold.position = Vector3(f.x, 0.0, f.y)
		hold.rotation.y = _angle(n)
		yard.add_child(hold)
		_posts.append(hold)
		var stand := Node3D.new()
		stand.position = Vector3(f.x, ground_y(f.x, f.y), f.y)
		yard.add_child(stand)
		_feet.append(stand)
		_lamps.append(null)
		_use_at(stand.position, POST_USE_M, _post_prompt.bind(n), turn_chute.bind(n))
		_todo.append(_dress_post.bind(n))
	for part: String in ["mast", "bowl", "pad", "whirl"]:
		_todo.append(_dress.bind(part))
	_solids()
	_magnet = Props.magnet()
	_magnet.rotation.y = -PI * 0.25
	yard.add_child(_magnet)
	_rope = Props.rope()
	yard.add_child(_rope)
	_ball = Props.ball()
	yard.add_child(_ball)
	_use_at(Vector3(Track.PAD.x, ground_y(Track.PAD.x, Track.PAD.y), Track.PAD.y), LIFT_USE_M, _lift_prompt, use_lift)
	if is_done():
		_add_light()
	_draw_ride()
	_show_ball()


func _clear() -> void:
	var use: Interactables = world.get("interactables") as Interactables
	for n: Node3D in _used:
		if use != null and is_instance_valid(n):
			use.unregister(n)
	_used.clear()
	_todo.clear()
	_posts.clear()
	_feet.clear()
	_lamps.clear()
	_rest.clear()
	if is_instance_valid(_find):
		_find.queue_free()
	_find = null
	_arrow = null
	yard.queue_free()
	yard = null


func _exit_tree() -> void:
	if yard != null and is_instance_valid(world):
		_clear()


## The ground under a point of the run, in the run's own frame.
func ground_y(x: float, z: float) -> float:
	var xf: Transform3D = place()
	return (xf.affine_inverse() * (ctx["terrain"] as SphereTerrain).ground((xf * Vector3(x, 0.0, z)).normalized())).y


func _use_at(at: Vector3, radius: float, words: Callable, on_use: Callable) -> void:
	var n := Node3D.new()
	yard.add_child(n)
	n.position = at
	_register(n, radius, words, on_use)


func _register(n: Node3D, radius: float, words: Callable, on_use: Callable, only_when := Callable()) -> Dictionary:
	var use: Interactables = world.get("interactables") as Interactables
	if use == null:
		return {}
	var entry: Dictionary = use.register(n, radius, words, on_use)
	use.mark_build(entry, true, INF, only_when)
	_used.append(n)
	return entry


## A post in rust or in fresh paint, whatever it is by now.
func _dress_post(n: int) -> void:
	var fresh: bool = n < _painted
	for old: Node in _posts[n].get_children() + _feet[n].get_children():
		old.queue_free()
	_posts[n].add_child(Props.post(n, fresh))
	_feet[n].add_child(Props.foot(n, fresh))
	_lamps[n] = Props.lamp(n)
	_lamps[n].visible = fresh or ride.rung.has(n)
	_posts[n].add_child(_lamps[n])


func _dress(part: String) -> void:
	var fresh: bool = _painted >= Track.POSTS
	if _rest.has(part):
		(_rest[part] as Node3D).queue_free()
	var node: Node3D
	match part:
		"mast":
			node = Props.mast(fresh)
			node.position = Vector3(Track.MAST.x, 0.0, Track.MAST.y)
			node.rotation.y = -PI * 0.25
		"bowl":
			node = Props.bowl(fresh)
			node.position = Vector3(Track.foot(Track.BOWL).x, 0.0, Track.foot(Track.BOWL).y)
		"pad":
			node = Props.pad(fresh)
			node.position = Vector3(Track.PAD.x, ground_y(Track.PAD.x, Track.PAD.y), Track.PAD.y)
		_:
			node = Props.whirl(fresh)
			node.position = Vector3(Track.MAST.x, Props.BEAM_M + 1.5, Track.MAST.y)
			node.rotation.y = PI * 0.25
	_rest[part] = node
	yard.add_child(node)


func _solids() -> void:
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.collision_layer = PhysLayers.PROP
	body.collision_mask = 0
	for n: int in Track.POSTS + 1:
		var pole := CylinderShape3D.new()
		pole.radius = 0.7 if n == Track.BOWL else 0.34
		pole.height = 3.0
		_solid(body, pole, Track.foot(n), 0.5)
	var mast := BoxShape3D.new()
	mast.size = Vector3(1.1, 4.0, 1.1)
	_solid(body, mast, Track.MAST, 1.0)
	yard.add_child(body)


func _solid(body: StaticBody3D, shape: Shape3D, at: Vector2, up_m: float) -> void:
	var hold := CollisionShape3D.new()
	hold.shape = shape
	hold.position = Vector3(at.x, up_m, at.y)
	body.add_child(hold)


func _add_light() -> void:
	var light: OmniLight3D = Props.light()
	light.position = Vector3(0.0, 4.2, 1.0)
	yard.add_child(light)


## The ball wherever it is now: by its flag, over Lumi's head, or on the run.
func _show_ball() -> void:
	_ball.visible = ball_is("home")
	if ball_is("lost") and _state.has("spot") and _find == null:
		_put_find()
	elif not ball_is("lost"):
		if is_instance_valid(_arrow):
			_arrow.queue_free()
		_arrow = null


func _put_find() -> void:
	var at: Vector3 = spot_at()
	var up: Vector3 = at.normalized()
	var z: Vector3 = (yard.global_position - at).slide(up).normalized()
	_find = Node3D.new()
	_find.name = "LostBall"
	add_child(_find)
	_find.global_transform = Transform3D(Basis(up.cross(z), up, z).orthonormalized(), at)
	var flag: Node3D = Props.flag()
	flag.position = Vector3(-0.9, 0.0, -0.4)
	_find.add_child(flag)
	var ball: Node3D = Props.ball()
	ball.name = "Ball"
	ball.position.y = Ride.R - 0.04
	ball.rotation = Vector3(0.5, 0.3, 0.9)
	ball.visible = spot_clean()
	_find.add_child(ball)
	_register(_find, BALL_USE_M, _find_prompt, pick_up, spot_clean)["low"] = true  # what the base's work needs keeps E beside it
	_arrow = Props.arrow()
	_arrow.position = Vector3(Track.MAST.x, 2.7, Track.MAST.y)
	var to: Vector3 = yard.to_local(at) - _arrow.position
	_arrow.rotation.y = atan2(-to.z, to.x)
	yard.add_child(_arrow)


# --- Every frame ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if world == null or _lumi() == null or not _lumi().is_inside_tree():
		return
	_carry()
	if yard != null:
		if not _todo.is_empty():
			(_todo.pop_front() as Callable).call()
		_turn_chutes(delta)
		play(minf(delta, 0.1))
		_parade_on(delta)
		_go_by_itself(delta)
	_wait -= delta
	if _wait <= 0.0:
		_wait = POLL_S
		_look()


## A few times a second: is Lumi near, is the ball's hex clean.
func _look() -> void:
	if not _state.has("at"):
		if not ctx.is_empty():
			_find_ground()
		return
	var far: float = _lumi().global_position.distance_to(place().origin)
	if yard == null:
		if far < BUILD_M:
			_build()
		return
	if far > CLEAR_M:
		_clear()
		return
	if far < HELLO_M:
		_say("seen", tr("A ball run. The children of the furnace crews built it from scrap, and the foreman wrote it down as a machine."))
	if not ball_is("lost"):
		return
	if not _state.has("spot"):
		_find_spot()
		if _state.has("spot"):
			_show_ball()
	elif _find != null:
		var ball: Node3D = _find.get_node("Ball")
		if not ball.visible and spot_clean():
			ball.visible = true
			Vfx.burst("sparkle", ball.global_position, Props.LAMP_GLOW, 0.8)
			Audio.play_at("clink", ball.global_position, 0.7, -5.0, 0.0, "", 16.0, 70.0)


func _say(key: String, text: String) -> void:
	var said: Array = _state["said"]
	if said.has(key):
		return
	said.append(key)
	_keep()
	var w: Wren = world.get("wren") as Wren
	if w != null and w.awake():
		w.speak(text, w.stage())
	else:
		EventBus.toast.emit(text, "story")


# --- The lost ball -------------------------------------------------------------------------------------

func _find_prompt() -> String:
	return "E   " + tr("pick up the steel ball") if spot_clean() else "~ " + tr("Something round and heavy lies under this trash")


func pick_up() -> void:
	if not ball_is("lost") or not _state.has("spot") or not spot_clean():
		return
	_state["ball"] = "held"
	_keep()
	Audio.play("clink", 0.75, -4.0)
	if is_instance_valid(_find):
		var use: Interactables = world.get("interactables") as Interactables
		if use != null:
			use.unregister(_find)
		_used.erase(_find)
		_find.queue_free()
	_find = null
	_show_ball()
	_carry()


## The ball over Lumi's head, above his bales if he has any.
func _carry() -> void:
	if not ball_is("held"):
		if is_instance_valid(_hand):
			_hand.queue_free()
		_hand = null
		return
	if _hand == null:
		_hand = Props.ball()
		add_child(_hand)
	var lumi: Node3D = _lumi()
	_hand.visible = lumi.is_visible_in_tree()  # not while he sits in the rocket
	var p: Patch = lumi as Patch
	if p == null:
		_hand.global_transform = lumi.global_transform.translated_local(Vector3(0, 1.4 + Ride.R, 0))
		return
	var seat: Transform3D = CarryPoint.frame(p.model, p)
	var at: Vector3 = seat * CarryPoint.of(p.model, p)
	for c: JunkCube in p.carried:
		at.y += c.size
	_hand.global_transform = p.global_transform * Transform3D(seat.basis.orthonormalized(), at + Vector3(0, Ride.R, 0))


# --- The magnet ----------------------------------------------------------------------------------------

func _lift_prompt() -> String:
	if ball_is("held"):
		return "E   " + tr("put the ball under the magnet")
	if ball_is("lost"):
		return "~ " + tr("The magnet has no ball. Its arrow points to a small flag.")
	return "E   " + tr("send the ball up") if ride.at == Ride.REST else "~ " + tr("The ball is on its way")


func use_lift() -> void:
	if ball_is("held"):
		_state["ball"] = "home"
		_keep()
		_carry()
		_show_ball()
		Audio.play("an_light_ring_set", 1.3, -7.0)
		_say("goal", tr("Eight plates, eight notes. They tried to make the ball ring every one of them on a single trip."))
	elif ball_is("home") and ride.at == Ride.REST:
		_send()


func _send() -> void:
	_idle = 0.0
	ride.send()
	if not is_done():
		for lamp: Node3D in _lamps:
			if lamp != null:
				lamp.visible = false
	Audio.play_at("an_light_chain", _at(Vector3(Track.PAD.x, 3.0, Track.PAD.y)), 1.15, -9.0, 0.02, "", 14.0, 60.0)


## The tune is back: the ball goes up by itself now and then while Lumi is about.
func _go_by_itself(delta: float) -> void:
	if not is_done() or ride.at != Ride.REST or _parade >= 0.0:
		return
	_idle += delta
	if _idle >= IDLE_S and _todo.is_empty() and _lumi().global_position.distance_to(yard.global_position) < IDLE_M and not StoryScene.busy(world):
		_send()


# --- The chutes ----------------------------------------------------------------------------------------

func _post_prompt(n: int) -> String:
	return "~ " + tr("The ball is on this chute. Let it pass.") if ride.holds(n) else "E   " + tr("turn the chute")


func turn_chute(n: int) -> void:
	if ride.holds(n):
		return
	var turns: Array = _state["turns"]
	turns[n] = posmod(int(turns[n]) - 1, 4)
	_keep()
	Audio.play_at("an_train_points", _at(Vector3(_feet[n].position.x, 1.0, _feet[n].position.z)), 1.25, -8.0, 0.03, "", 14.0, 60.0)


## The angle at which chute n points where the save says.
func _angle(n: int) -> float:
	return -PI * 0.5 * int((_state["turns"] as Array)[n])


func _turn_chutes(delta: float) -> void:
	ride.turning = 0
	for n: int in _posts.size():
		var left: float = angle_difference(_posts[n].rotation.y, _angle(n))
		if absf(left) < 0.002:
			continue
		var by: float = minf(absf(left), TURN_SPEED * delta)
		# Always round the same way, also when E is pressed twice quickly.
		_posts[n].rotation.y += by if left > 0.0 or absf(left) > PI * 0.99 else -by
		if absf(angle_difference(_posts[n].rotation.y, _angle(n))) >= 0.002:
			ride.turning |= 1 << n


# --- A trip of the ball ----------------------------------------------------------------------------------

func play(delta: float) -> void:
	if not ball_is("home"):
		return
	ride.blocked = _in_the_way()
	var was: Vector3 = ride.ball
	for e: Array in ride.step(delta, ground_y):
		match str(e[0]):
			"grab":
				Audio.play_at("an_light_ring_set", _at(ride.ball), 1.4, -8.0, 0.02, "", 14.0, 60.0)
			"ring":
				_ring(int(e[1]))
			"miss":
				_say("miss", tr("It finds its own way home, it always did. Turn a chute and send it up again."))
			"bounce":
				Audio.play_at("thud", _at(ride.ball), 1.5, linear_to_db(float(e[1])) - 8.0, 0.05, "", 14.0, 60.0)
			"bowl":
				_note(LAST_NOTE, ride.ball, -6.0)
				_arrive()
			"home":
				Audio.play_at("clink", _at(ride.ball), 0.7, -12.0, 0.03, "", 14.0, 50.0)
	_draw_ride()
	_spin_ball(ride.ball - was)


## All eight on one trip is what the run is for. Fewer: a short cut, which is fine.
func _arrive() -> void:
	if ride.rung.size() >= Track.POSTS:
		if not is_done():
			_finish()
	elif not is_done():
		_say("short", tr("A short cut. The children allowed those on Sundays. Some plates are still waiting for their note."))


func _finish() -> void:
	_state["done"] = true
	_keep()
	_parade = 0.0
	_painted = 0
	var got: Array[String] = HubPlan.grant(GIFT, STATE)
	EventBus.toast.emit(tr("All eight notes. The ball run plays its tune again.") + "  " + "  ".join(got), "goal")  # a "reward" line is never shown (Subtitles.CUT_KINDS)
	Audio.play("fanfare", 1.0, -9.0)


## The rust goes, plate by plate, and the lamps come on for good.
func _parade_on(delta: float) -> void:
	if _parade < 0.0:
		return
	_parade += delta
	if _painted < Track.POSTS and _parade > PARADE_S * (_painted + 1):
		_painted += 1
		_dress_post(_painted - 1)
		var at: Vector3 = Ride.top(_painted - 1)
		_note(TUNE[_painted - 1], at, -9.0)
		Vfx.burst("sparkle", _at(at), Props.LAMP_GLOW, 0.8)
	elif _painted >= Track.POSTS:
		_parade = -1.0
		for part: String in ["mast", "bowl", "pad", "whirl"]:
			_todo.append(_dress.bind(part))
		_add_light()
		_note(LAST_NOTE, Ride.top(Track.BOWL), -8.0)
		_say("done", tr("It makes nothing at all, Lumi. I have been watching it for some time now."))


func _ring(n: int) -> void:
	_note(TUNE[n], ride.ball, -5.0)
	if _lamps[n] != null and not _lamps[n].visible:
		_lamps[n].visible = true
		Vfx.burst("sparkle", _at(ride.ball), Props.LAMP_GLOW, 0.4)


func _note(half_tones: int, at: Vector3, db: float) -> void:
	Audio.play_at(VOICE, _at(at), pow(2.0, half_tones / 12.0), db, 0.0, "", 18.0, 90.0)


## A steel plate on a rubber foot: a clear note that dies away soon. Made here, there is no file.
static func _make_voice() -> void:
	if Audio.has_sound(VOICE):
		return
	var b: PackedFloat32Array = Audio._buf(1.8)
	Audio._strike(b, 0.002, [Vector3(523.25, 1.0, 3.0), Vector3(524.6, 0.3, 3.2), Vector3(1444.0, 0.3, 6.5), Vector3(2826.0, 0.1, 13.0)], 0.002)
	Audio.override(VOICE, [Audio._wav(Audio._fit(b, -9.0, 0.3))])


func _at(p: Vector3) -> Vector3:
	return yard.global_transform * p


## Lumi stands where the ball wants to roll: it waits a moment.
func _in_the_way() -> bool:
	if ride.at != Ride.HOME:
		return false
	var to: Vector3 = yard.to_local(_lumi().global_position) - ride.ball
	var ahead := Vector2(to.x, to.z)
	return absf(to.y) < 1.6 and ahead.length() < IN_WAY_M and ahead.dot(ride.heading) > 0.0


func _draw_ride() -> void:
	_ball.position = ride.ball
	_magnet.position = ride.magnet
	var top: float = ride.magnet.y + 0.9
	_rope.position = Vector3(ride.magnet.x, Props.BEAM_M, ride.magnet.z)
	_rope.scale.y = maxf(Props.BEAM_M - top, 0.05)
	if is_done() and _rest.has("whirl"):
		(_rest["whirl"] as Node3D).rotate_object_local(Vector3.BACK, 1.1 * get_process_delta_time())


func _spin_ball(by: Vector3) -> void:
	var flat := Vector3(by.x, 0.0, by.z)
	if flat.length() > 0.0005 and ride.at != Ride.LIFT:
		_ball.basis = (Basis(Vector3.UP.cross(flat).normalized(), flat.length() / Ride.R) * _ball.basis).orthonormalized()
