extends "res://planet/planets/rime/fun/piece.gd"
## The ice suns: a frame with five empty hooks on the snow outside Rime's home camp, a bench with three cake tins,
## and a lid with a recipe for a sun: water, a tin, something bright. The nights are long there, and the old crew
## wanted one sun each; then the wind took the bright things. A ribbon on every hook streams toward where its own
## one lies, some twenty steps off, often under the junk. Lumi brings them, fills a tin (round, star or flower: that
## is his choice), the ice sets, and the sun hangs itself on its hook. With all five up they turn in the wind, lay
## their colours on the snow by day and glow by night, and when the low northern lights (fun/lights.gd) stand over
## them they answer. E at the frame sets them swinging: every sun has its note and every shape its rhythm, so the
## tune is his own.
##
## Nothing is timed, nothing can be lost, and nothing here is asked for by the card. All of it is one key: E.
## Where it stands: looked for once near the home camp, from the planet's seed, and saved as soon as he has met it.
##
## state: {"at": [x, y, z, front x, y, z], "spots": [[x, y, z] a colour], "met", "hand": [colours he carries],
##         "suns": [[colour, shape], ..], "done": all five hang (paid), "answered": the lights came once for them}
## What moves counts as arrived at once in `state`; the picture follows. Colours and shapes: ice_suns_props.gd.
## Dev: --rime-suns[=how many hang] puts all of it before Lumi.

const Props := preload("res://planet/planets/rime/ice_suns_props.gd")
const Ground := preload("res://planet/planets/rime/fun/bot_ground.gd")
const Moment := preload("res://planet/planets/rime/fun/ice_moment.gd")
const Block := preload("res://planet/planets/rime/fun/ice_block.gd")

const COLOURS: int = 5
const REWARD: int = 300              # as much as a curiosity (data/eggs.json)

const LOOK_M: float = 420.0          # it is looked for when he is this near the camp
const YARD_M: float = 62.0           # the camp's own ground ends within this
const FROM_M := Vector2(76.0, 150.0)
const THINGS_M := Vector2(14.0, 34.0)
const TRIES: int = 400
const TRIES_A_TURN: int = 8
const HALF := Vector2(5.0, 2.6)      # the level snow it stands on
const ROOM_M: float = 6.0
const UP_M: float = 80.0
const DOWN_M: float = 95.0
const MEET_M: float = 15.0

const FRAME_X: float = -1.35
const HOOK_GAP: float = 0.92
const POST_X: float = 2.45           # from the frame's middle
const BENCH := Vector3(3.05, 0.0, -0.35)
const TIN_X: Array[float] = [2.23, 3.05, 3.87]
const TIN_Y: float = 0.5
const LID := Vector3(1.1, 0.3, 0.74)      # leaning on the frame's right foot

const SET_S: float = 1.3             # the water in the tin turns to ice
const RISE_S: float = 1.7            # and up it goes
const BEAT_S: float = 0.44
const NOTES: Array[int] = [5, 2, 0, -3, 0]  # semitones from D, from the first hook to the last

# l10n:begin
const JUNO_MET: String = "Five ribbons, five hooks, and nothing on them. Somebody stopped halfway."
const JUNO_FIRST: String = "It's a sun. It's a small one. It still counts."
const JUNO_DONE: String = "Five more suns than this place had this morning."
const JUNO_ANSWER: String = "Look up. I think the sky just answered."
# l10n:end

var placed: bool = false             # it has a place
var place := Transform3D()           # the middle of its level snow, +Z toward the camp
var spots: Array[Vector3] = []       # where the bright things lie, by colour

var _seed: int = 4471
var _rng := RandomNumberGenerator.new()
var _tries: int = 0
var _late: Array[Array] = []         # the late works' ground: [world -> work, middle, half size]
var _swept: bool = false
var _stand: Node3D                   # everything of it, null while he is far off
var _things: Array[Node3D] = []      # colour -> the thing in the snow, or null
var _ribbons: Array[MeshInstance3D] = []
var _hooks: Array[Node3D] = []       # colour -> what turns under its hook
var _discs: Dictionary = {}          # colour -> the sun
var _ices: Dictionary = {}           # colour -> its material
var _spills: Dictionary = {}         # colour -> [its light on the snow, the light's material]
var _kicks: Array[float] = []        # colour -> seconds since it was set swinging
var _told: Dictionary = {}           # colours he has been told lie under the junk
var _setting: Dictionary = {}        # {"c", "shape", "t"}: the sun that is being made
var _tune: Array[Array] = []         # [seconds left, colour, semitones, dB]
var _says: Array = []                # [seconds left, line]
var _t: float = 0.0
var _night: float = 0.0
var _voices: Array[AudioStreamPlayer] = []
var _stops: Array[float] = []
var _voice: int = 0


func setup(p_id: String, ctx: Dictionary, p_land: Node3D) -> void:
	super(p_id, ctx, p_land)
	_seed = int(ctx.get("seed", 4471))


# --- What he has done ------------------------------------------------------------------------------------

## The colours he carries.
func hand() -> Array:
	return state.get("hand", [])


## The suns that hang: [colour, shape].
func suns() -> Array:
	return state.get("suns", [])


func shape_of(c: int) -> int:
	for s: Array in suns():
		if int(s[0]) == c:
			return int(s[1])
	return -1


func is_found(c: int) -> bool:
	return shape_of(c) >= 0 or hand().any(func(h: Variant) -> bool: return int(h) == c)


func found() -> int:
	return hand().size() + suns().size()


func total() -> int:
	return COLOURS


func is_done() -> bool:
	return bool(state.get("done", false))


## The first time anything of it is kept, its place is kept with it: it never moves again.
func keep() -> void:
	if placed and not state.has("at"):
		var d: Vector3 = place.origin.normalized()
		var z: Vector3 = place.basis.z
		state["at"] = [d.x, d.y, d.z, z.x, z.y, z.z]
		state["spots"] = spots.map(func(p: Vector3) -> Array:
			var q: Vector3 = p.normalized()
			return [q.x, q.y, q.z])
	super()


func _wake() -> void:
	_rng.seed = hash([_seed, "ice_suns"])
	_tidy()
	var at: Array = state.get("at", [])
	var list: Array = state.get("spots", [])
	if at.size() == 6 and list.size() == COLOURS:
		spots.clear()
		for p: Array in list:
			spots.append(ground(Vector3(p[0], p[1], p[2])))
		_settle(Vector3(at[0], at[1], at[2]), Vector3(at[3], at[4], at[5]))
	if DevHooks.has("rime-suns"):
		_dev.call_deferred()


## Whole numbers come back from a save as floats, and no colour is ever there twice.
func _tidy() -> void:
	var seen: Dictionary = {}
	var hang: Array = []
	for s: Variant in suns():
		if s is Array and (s as Array).size() == 2 and _new_colour(int(s[0]), seen):
			hang.append([int(s[0]), clampi(int(s[1]), 0, TIN_X.size() - 1)])
	var carried: Array = []
	for h: Variant in hand():
		if _new_colour(int(h), seen):
			carried.append(int(h))
	if state.has("suns"):
		state["suns"] = hang
	if state.has("hand"):
		state["hand"] = carried


func _new_colour(c: int, seen: Dictionary) -> bool:
	if c < 0 or c >= COLOURS or seen.has(c):
		return false
	seen[c] = true
	return true


# --- Where it stands -----------------------------------------------------------------------------------------

func _tend() -> void:
	if land == null or hubs.is_empty() or not bool(land.call("is_settled")):
		return
	var here: Vector3 = lumi().global_position
	if not placed:
		if _tries < TRIES and (hubs[0] * terrain.R).distance_to(here) < LOOK_M:
			_look_for_place()
		return
	var m: float = place.origin.distance_to(here)
	if _stand == null:
		if m < UP_M:
			_put_up()
		return
	if m > DOWN_M:
		_take_down()
		return
	_tell_crew()
	_tend_things(here)
	_light()
	_meet(m)
	_ask_the_lights(m)


## A few places a turn, the near ones first. The same planet gives the same place.
func _look_for_place() -> void:
	if not _others_settled():
		return
	for k: int in TRIES_A_TURN:
		if _tries >= TRIES:
			push_warning("[rime-suns] no room for the ice suns near the home camp")
			return
		var u: float = float(_tries) / TRIES
		_tries += 1
		var dir: Vector3 = _off(hubs[0], _rng.randf() * TAU, lerpf(FROM_M.x, FROM_M.y - 14.0, u) + _rng.randf() * 14.0)
		if not _frame_fits(dir, lerpf(0.4, 0.85, u)):
			continue
		var list: Array[Vector3] = _find_spots(dir)
		if list.size() == COLOURS:
			spots = list
			_settle(dir, hubs[0] * terrain.R - ground(dir))
			return


func _off(dir: Vector3, a: float, m: float) -> Vector3:
	var f: Basis = SphereGrid.frame(dir)
	return (dir.normalized() + (f.x * cos(a) + f.z * sin(a)) * (m / terrain.R)).normalized()


## The level snow lies on the highest ground under it.
func _settle(dir: Vector3, front: Vector3) -> void:
	var up: Vector3 = dir.normalized()
	var z: Vector3 = front.slide(up).normalized()
	var b := Basis(up.cross(z).normalized(), up, z)
	var top: float = -INF
	for i: int in 9:
		for j: int in 5:
			top = maxf(top, ground(up * terrain.R + b.x * (i - 4) * 0.25 * HALF.x + b.z * (j - 2) * 0.5 * HALF.y).dot(up))
	place = Transform3D(b, up * (top + 0.02))
	placed = true


func _frame_fits(dir: Vector3, level_m: float) -> bool:
	var mid: Vector3 = ground(dir)
	if not _off_the_yards(dir, ROOM_M) or not _level(dir, ROOM_M, level_m) or _taken_ground(mid, ROOM_M):
		return false
	return not bool(land.call("line_near", dir, ROOM_M + 4.0)) and _reachable(mid)


## One place for each bright thing, all round the frame. Fewer than five when there is no room.
func _find_spots(dir: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var turn: float = _rng.randf() * TAU
	for c: int in COLOURS:
		for k: int in 24:
			var a: float = turn + TAU * c / COLOURS + _rng.randf_range(-0.4, 0.4) * (1.0 + k / 10.0)
			var at: Vector3 = _off(dir, a, lerpf(THINGS_M.x, THINGS_M.y, _rng.randf()))
			var p: Vector3 = ground(at)
			if out.any(func(q: Vector3) -> bool: return q.distance_to(p) < 9.0):
				continue
			if _off_the_yards(at, 1.0) and _level(at, 1.2, 0.35) and not _taken_ground(p, 2.5) and not bool(land.call("line_near", at, 3.0)) and _reachable(p):
				out.append(p)
				break
		if out.size() <= c:
			break
	return out


func _off_the_yards(dir: Vector3, r: float) -> bool:
	return not hubs.any(func(h: Vector3) -> bool: return h.angle_to(dir) * terrain.R < YARD_M + r)


## Dry, off every building ground and lane, and level enough. (spot_free() refuses a base's whole site, 150 m of
## it; here only its building ground is refused, as for the ice from the sky.)
func _level(dir: Vector3, r: float, most_m: float) -> bool:
	var up: Vector3 = dir.normalized()
	var mid: Vector3 = ground(dir)
	for k: int in 13:
		var p: Vector3 = up if k == 0 else _off(up, TAU * k / 6.0, r if k < 7 else r * 0.5)
		var c: int = grid.cell_at(p)
		if c < 0 or cells.state[c] == 5 or cells.has_flag(c, SphereCells.F_HUB) or (keep_out != null and keep_out.blocks(p)):
			return false
		if absf((ground(p) - mid).dot(up)) > most_m:
			return false
	return true


## The other pieces that look for ground near the camp have theirs, and the old huts stand.
func _others_settled() -> bool:
	var blocks: Node3D = _sibling("ice_blocks")
	if blocks != null:
		for p: Array in blocks.get("PLACES"):
			if int(p[1]) == 0 and not (blocks.get("_spots") as Dictionary).has(p[0]):
				return false
	var posts: Outposts = world.get("outposts") as Outposts
	return posts == null or not posts.building


## Something else of Rime's stands within r metres of p, or will: the late works are built from fixed plans.
func _taken_ground(p: Vector3, r: float) -> bool:
	var blocks: Node3D = _sibling("ice_blocks")
	if blocks != null:
		for spot: Variant in (blocks.get("_spots") as Dictionary).values():
			if spot is Transform3D and (spot as Transform3D).origin.distance_to(p) < r + 6.0:
				return true
	var sky: Node3D = _sibling("sky_ice")
	if sky != null:
		for b: Dictionary in (sky.get("state") as Dictionary).get("list", []):
			var d: Array = b["p"]
			if ground(Vector3(d[0], d[1], d[2])).distance_to(p) < r + 5.0:
				return true
	var posts: Outposts = world.get("outposts") as Outposts
	if posts != null and posts.items.any(func(o: Node3D) -> bool: return o.global_position.distance_to(p) < r + 9.0):
		return true
	return _on_late_works(p, r + 1.0)


func _on_late_works(p: Vector3, r: float) -> bool:
	if _late.is_empty():
		var home: Transform3D = _home()
		for d: Dictionary in LateWorks.defs("rime"):
			var dir: Vector3 = (home * Vector3(float(d["pos"][0]), 0.0, float(d["pos"][1]))).normalized()
			var z: Vector3 = (home.origin.normalized() - dir).slide(dir).normalized()
			for plot: Array in LateWorks.plots(d):
				_late.append([Transform3D(Basis(dir.cross(z), dir, z), ground(dir)).affine_inverse(), plot[0], plot[1]])
	return _late.any(func(w: Array) -> bool:
		var q: Vector3 = (w[0] as Transform3D) * p - (w[1] as Vector3)
		var half: Vector2 = w[2]
		return absf(q.x) < half.x + r and absf(q.z) < half.y + r)


func _globe() -> OrbitPlanet:
	var orbit: Variant = world.get("orbit")
	return orbit.get("globe") as OrbitPlanet if orbit != null else null


## The camp's own frame, which the late works are measured from.
func _home() -> Transform3D:
	var globe: OrbitPlanet = _globe()
	if globe != null and not globe.sites.is_empty():
		return globe.sites[0]["transform"]
	return Transform3D(SphereGrid.frame(hubs[0]), ground(hubs[0]))


func _reachable(p: Vector3) -> bool:
	var field: SphereField = world.get("field") as SphereField
	return field == null or TargetReach.for_field(field).reach(p) == ""


## Another of Rime's pieces that are only for fun (fun/fun.gd), or null.
func _sibling(what: String) -> Node3D:
	var fun: Node = _fun()
	return (fun.get("pieces") as Dictionary).get(what) as Node3D if fun != null else null


func _fun() -> Node:
	var fun: Node = get_tree().get_first_node_in_group("planet_fun") if is_inside_tree() else null
	return fun if fun != null and fun.get("pieces") is Dictionary else null


# --- Standing there ------------------------------------------------------------------------------------------------

func _put_up() -> void:
	_stand = Node3D.new()
	_stand.name = "IceSuns"
	add_child(_stand)
	_stand.global_transform = place
	_sweep()
	_lay_snow()
	for s: float in [-1.0, 1.0]:
		_mesh(Props.post(), Vector3(FRAME_X + s * POST_X, 0, 0))
	_mesh(Props.rail(POST_X * 2.0 + 0.5), Vector3(FRAME_X, Props.RAIL_M, 0))
	_mesh(Props.bench(), BENCH)
	_mesh(Props.jug(), Vector3(4.55, 0, 0.1), Basis(Vector3.UP, -0.7))
	_solid(Vector3(FRAME_X - POST_X, 1.2, 0), Vector3(0.18, 2.4, 1.0))
	_solid(Vector3(FRAME_X + POST_X, 1.2, 0), Vector3(0.18, 2.4, 1.0))
	_solid(BENCH + Vector3(0, 0.25, 0), Vector3(2.6, 0.5, 0.8))
	var lid: Node3D = _mesh(Props.lid(), LID, Basis.from_euler(Vector3(-0.3, 0.2, 0.0)))
	usable(lid, 1.25, tr("read the lid"), _read)
	for k: int in TIN_X.size():
		var tin: Node3D = _mesh(Props.tin(k), Vector3(TIN_X[k], TIN_Y, BENCH.z))
		tin.name = "Tin%d" % k
		usable(tin, 1.6, [tr("fill the round tin"), tr("fill the star tin"), tr("fill the flower tin")][k], fill.bind(k), can_fill)
	_things.clear()
	_ribbons.clear()
	_hooks.clear()
	_kicks.clear()
	for c: int in COLOURS:
		var at := Vector3(hook_x(c), Props.RAIL_M, 0)
		_mesh(Props.hook(), at)
		_ribbons.append(_mesh(Props.ribbon(c), at + Vector3(0, -0.02, 0.07)))
		var turn := Node3D.new()
		turn.name = "Hook%d" % c
		turn.position = at
		_stand.add_child(turn)
		_hooks.append(turn)
		_things.append(null)
		_kicks.append(99.0)
	for s: Array in suns():
		_hang(int(s[0]), int(s[1]))
	var swing := Node3D.new()
	swing.name = "Swing"
	swing.position = Vector3(FRAME_X, 0, 0.3)
	_stand.add_child(swing)
	usable(swing, 2.3, tr("set the suns swinging"), play, can_play)
	_tend_things(lumi().global_position)
	_light()
	_move_all()


static func hook_x(c: int) -> float:
	return FRAME_X + (c - (COLOURS - 1) * 0.5) * HOOK_GAP


func _mesh(mesh: Mesh, at: Vector3, turned := Basis.IDENTITY, on: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.transform = Transform3D(turned, at)
	(on if on != null else _stand).add_child(mi)
	return mi


func _solid(at: Vector3, size: Vector3) -> void:
	var body: StaticBody3D = _stand.get_node_or_null("Solid")
	if body == null:
		body = StaticBody3D.new()
		body.name = "Solid"
		body.collision_layer = PhysLayers.PROP
		body.collision_mask = 0
		_stand.add_child(body)
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	cs.position = at
	body.add_child(cs)


## Level snow with a low lip, down to the ground all round: the same as under the frozen moments (fun/ice_block.gd).
func _lay_snow() -> void:
	var snow: Block = Block.new()
	snow.name = "Snow"
	snow.moment = Moment.new()
	snow.moment.id = "ice_suns"
	snow.add_child(snow.moment)
	snow.half = Vector3(HALF.x, 1.0, HALF.y)
	_stand.add_child(snow)
	var inv: Transform3D = place.affine_inverse()
	snow.call("_make_snow", func(q: Vector2) -> float: return (inv * ground(place * Vector3(q.x, 0, q.y))).y)


## No trash on the ground it stands on. All round it, it stays.
func _sweep() -> void:
	if _swept:
		return
	_swept = true
	var r: float = HALF.length()
	land.call("clear_disc", place.origin.normalized(), r + 2.5)
	for p: Vector3 in spots:  # no boulder on a bright thing
		land.call("clear_disc", p.normalized(), 3.0)
	var globe: OrbitPlanet = _globe()
	if globe == null or keep_out == null or globe.field == null:
		return
	keep_out.add_clear_box(place, HALF + Vector2.ONE * 0.8, true)
	globe.field.bare = keep_out.bare_ground
	for c: int in globe.field.clear_piles_near(place.origin, r):
		globe.junk_view.piles_changed(c)
	var sites: OrbitSites = OrbitSites.of(world)
	if sites != null:
		sites.sweep_ground(place.origin, r + 2.0)


## The robots drive round it.
func _tell_crew() -> void:
	var c: SphereCrew = Ground.crew(self)
	if c == null or c._site_obs.has("ice_suns"):
		return
	var ring: Array = []
	for x: float in [-3.4, 0.0, 3.4]:
		ring.append([(place * Vector3(x, 0, 0)).normalized(), 2.4])
	c.set_obstacles("ice_suns", ring, false)


func _take_down() -> void:
	for n: Node3D in _things:
		if n != null:
			unusable(n)
			n.queue_free()
	for n: Node in _stand.get_children():
		if n is Node3D:
			unusable(n as Node3D)
	_stand.queue_free()
	_stand = null
	_things.clear()
	_ribbons.clear()
	_hooks.clear()
	_discs.clear()
	_ices.clear()
	_spills.clear()
	_setting = {}
	_tune.clear()
	_says = []


# --- The bright things ----------------------------------------------------------------------------------------------

func _tend_things(here: Vector3) -> void:
	for c: int in COLOURS:
		if _things[c] != null or is_found(c):
			continue
		if uncovered(c):
			_lay(c)
		elif not _told.has(c) and here.distance_to(spots[c]) < 3.5 and not quiet():
			_told[c] = true
			say(tr("The ribbon points right here. It must be under the junk."), "hint")


## No junk lies on it: its hex is clean, or the pieces round it are gone.
func uncovered(c: int) -> bool:
	var cell: int = grid.cell_at(spots[c].normalized())
	if not cells.is_dirty(cell):
		return true
	var field: SphereField = world.get("field") as SphereField
	if field == null:
		return false
	var near: PackedInt32Array = field.pieces_in(cell)
	if near.is_empty():
		return false  # not laid out yet
	for pid: int in near:
		if field.piece_alive[pid] == 1 and field.piece_pos[pid].distance_to(spots[c]) < 1.5:
			return false
	return true


func _lay(c: int) -> void:
	var n := Node3D.new()
	n.name = "Bright%d" % c
	add_child(n)
	n.global_transform = Transform3D(SphereGrid.frame(spots[c].normalized()).rotated(spots[c].normalized(), c * 1.3), spots[c] + spots[c].normalized() * 0.01)
	_mesh(Props.thing(c), Vector3.ZERO, Basis.IDENTITY, n)
	var tail: MeshInstance3D = _mesh(Props.ribbon(c), Vector3(0, 0.12, 0), Basis.IDENTITY, n)  # the end that tore off
	tail.name = "Tail"
	_things[c] = n
	usable(n, 1.8, _bright_words(c), take.bind(c))


func _bright_words(c: int) -> String:
	match c:
		0:
			return tr("take the red berries")
		1:
			return tr("take the blue buttons")
		2:
			return tr("take the orange peel")
		3:
			return tr("take the green twig")
	return tr("take the yellow wool")


func take(c: int) -> void:
	if is_found(c) or _things[c] == null:
		return
	(state.get_or_add("hand", []) as Array).append(c)
	keep()
	unusable(_things[c])
	_things[c].queue_free()
	_things[c] = null
	var model: Node = lumi().get("model") as Node
	if model != null and model.has_method("pet_reach"):
		model.call("pet_reach", 0.9)
	sound("ri_snow_pat", "thud", 1.35, -20.0)
	_note(NOTES[c], -5.0)
	if found() == 1:
		say(tr("Something bright. There's a frame with empty hooks near here."), "hint")
	else:
		say(tr("Bright things found: %d / %d") % [found(), COLOURS], "hint")


# --- The bench ------------------------------------------------------------------------------------------------------

func _read() -> void:
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if viewer == null:
		return
	var orbit: Node = world.get("orbit") as Node
	if orbit != null and orbit.has_method("set_input"):
		orbit.call("set_input", false)
	viewer.show_doc({"kind": "note", "header": tr("O N   T H E   L I D   O F   A   C A K E   T I N"), "title": tr("How to make a sun"),
		"body": tr("The nights here are long, so the kitchen has a plan.\n\n1. Water in a tin.\n2. Something bright in the water.\n3. Leave it outside. It's cold enough. It's always cold enough.\n4. Hang it up.\n\nThere are five of us, so five hooks. One sun each.\n\nP.S. The wind took the bright things. The ribbons still point after them.\nP.P.S. The cake was very good.")})


func can_fill() -> bool:
	return _stand != null and _setting.is_empty() and not hand().is_empty()


## The first bright thing he carries goes into tin number `shape`.
func fill(shape: int) -> void:
	if not can_fill():
		return
	var c: int = int(hand().pop_front())
	(state.get_or_add("suns", []) as Array).append([c, shape])
	if suns().size() == COLOURS and not is_done():
		state["done"] = true  # paid here and now, whatever happens to the picture
		GameState.award_scaled_cubes(float(REWARD))
	keep()
	_hang(c, shape)
	_hooks[c].get_node("String").visible = false
	_setting = {"c": c, "shape": shape, "t": 0.0}
	sound("ri_ice_melts", "ice_crack", 1.5, -16.0)
	_set_sun(0.0)


func _hang(c: int, shape: int) -> void:
	var line: MeshInstance3D = _mesh(Props.string_(), Vector3.ZERO, Basis.IDENTITY, _hooks[c])
	line.name = "String"
	var disc := Node3D.new()
	disc.name = "Sun"
	_hooks[c].add_child(disc)
	disc.transform = Transform3D(Props.HANG, Vector3(0, -Props.DROP_M, 0))
	_mesh(Props.inside(c), Vector3.ZERO, Basis.IDENTITY, disc)
	var look: StandardMaterial3D = Props.ice_look(c)
	var ice: MeshInstance3D = _mesh(Props.ice(shape), Vector3.ZERO, Basis.IDENTITY, disc)
	ice.material_override = look
	ice.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light: StandardMaterial3D = Props.spill_look(c)
	var spill: MeshInstance3D = _mesh(Props.spill(shape), Vector3(hook_x(c), 0.012 + 0.003 * c, 0))
	spill.name = "Spill%d" % c
	spill.material_override = light
	spill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spill.visible = false
	_discs[c] = disc
	_ices[c] = look
	_spills[c] = [spill, light]


## The new sun sets in its tin, then goes up to its hook.
func _set_sun(delta: float) -> void:
	if _setting.is_empty():
		return
	var c: int = _setting["c"]
	var t: float = float(_setting["t"]) + delta
	_setting["t"] = t
	var disc: Node3D = _discs[c]
	var tin := Transform3D(Basis.IDENTITY, Vector3(TIN_X[int(_setting["shape"])], TIN_Y + 0.065, BENCH.z))
	var hung := Transform3D(Props.HANG, Vector3(hook_x(c), Props.RAIL_M - Props.DROP_M, 0))
	var k: float = smoothstep(0.0, 1.0, clampf((t - SET_S) / RISE_S, 0.0, 1.0))
	var at: Vector3 = tin.origin.lerp(hung.origin, k) + Vector3(0, 0.5, 0.45) * sin(k * PI)
	var full: float = lerpf(0.86, 1.0, smoothstep(0.0, SET_S, t))
	disc.transform = _hooks[c].transform.affine_inverse() * Transform3D(tin.basis.slerp(hung.basis, k).scaled_local(Vector3(full, lerpf(0.25, 1.0, smoothstep(0.0, SET_S, t)), full)), at)
	if t < SET_S + RISE_S:
		return
	disc.transform = Transform3D(Props.HANG, Vector3(0, -Props.DROP_M, 0))
	_hooks[c].get_node("String").visible = true
	_setting = {}
	_ring(c, -2.0)
	_light()
	if suns().size() == 1:
		_says = [1.4, tr(JUNO_FIRST)]
	elif suns().size() == COLOURS:
		_all_hang()


func _all_hang() -> void:
	play(1.2)
	say("%s   %s" % [tr("All five suns are up. They stay."), L10nFmt.reward("cubes", REWARD)], "story")
	_says = [1.2 + COLOURS * BEAT_S + 1.2, tr(JUNO_DONE)]
	var model: PatchModel = lumi().get("model") as PatchModel
	if model != null:
		model.set_happy(1.0)
		get_tree().create_timer(5.0).timeout.connect(func() -> void:
			if is_instance_valid(model):
				model.set_happy(0.5))


# --- The tune -----------------------------------------------------------------------------------------------------

func can_play() -> bool:
	return _stand != null and _setting.is_empty() and _tune.is_empty() and not suns().is_empty()


## The suns swing and ring, from the first hook to the last. A round one rings once, a star twice, quickly, and a
## flower opens into the note above.
func play(after_s: float = 0.0) -> void:
	if not can_play():
		return
	var beat: float = after_s
	for c: int in COLOURS:
		var shape: int = shape_of(c)
		if shape < 0:
			continue
		_tune.append([beat, c, NOTES[c], 0.0])
		if shape == Props.STAR:
			_tune.append([beat + BEAT_S * 0.33, c, NOTES[c], -3.0])
		elif shape == Props.FLOWER:
			_tune.append([beat + BEAT_S * 0.5, c, NOTES[c] + 12, -5.0])
		beat += BEAT_S


func _ring(c: int, louder_db: float) -> void:
	_kicks[c] = 0.0
	_note(NOTES[c], louder_db)


func _play_on(delta: float) -> void:
	for i: int in range(_tune.size() - 1, -1, -1):
		_tune[i][0] = float(_tune[i][0]) - delta
		if float(_tune[i][0]) <= 0.0:
			_kicks[int(_tune[i][1])] = 0.0
			_note(int(_tune[i][2]), float(_tune[i][3]))
			_tune.remove_at(i)


## A note in tune (Audio.play() turns each one a little), from the bell the singing ice uses (fun/ice_song.gd): it is
## followed by others in its file, so only its first stroke is let through.
func _note(semitones: int, louder_db: float) -> void:
	var ours: bool = Audio.has_sound("ri_ice_note")
	var from: Array = Audio.streams_of("ri_ice_note" if ours else "tidewell_lamps")
	if from.is_empty():
		return
	if _voices.is_empty():
		for i: int in 6:
			var v := AudioStreamPlayer.new()
			v.bus = SoundCfg.bus_of("ri_ice_note")
			add_child(v)
			_voices.append(v)
			_stops.append(0.0)
	_voice = (_voice + 1) % _voices.size()
	var pitch: float = pow(2.0, semitones / 12.0)
	var p: AudioStreamPlayer = _voices[_voice]
	p.stream = from[0]
	p.pitch_scale = pitch
	p.volume_db = -11.0 + louder_db - maxf(semitones, 0) * 0.4
	p.play()
	_stops[_voice] = 0.0 if ours else 0.84 / pitch


func _fade_voices(delta: float) -> void:
	for i: int in _voices.size():
		if _stops[i] > 0.0:
			_stops[i] -= delta
			if _stops[i] <= 0.12:
				_voices[i].volume_db -= delta * 260.0
			if _stops[i] <= 0.0:
				_voices[i].stop()


# --- Every frame ----------------------------------------------------------------------------------------------------

func _live(delta: float) -> void:
	_fade_voices(delta)
	if _stand == null:
		return
	_t += delta
	_set_sun(delta)
	_play_on(delta)
	_move_all(delta)
	_glow()
	if not _says.is_empty():
		_says[0] = float(_says[0]) - delta
		if float(_says[0]) <= 0.0:
			if not quiet() and Glim.is_found():
				Subtitles.say(str(_says[1]), "glim")
			_says = []


func _move_all(delta: float = 0.0) -> void:
	var calm: float = 0.25 if Settings.reduced_motion else 1.0
	for c: int in COLOURS:
		var wave: float = sin(_t * 3.1 + c * 1.3) * 0.11 * calm
		if is_found(c):  # nothing left to point at
			_ribbons[c].basis = Basis(Vector3.BACK, -PI * 0.5 + wave * 0.5)
		else:
			_ribbons[c].basis = _toward(c) * Basis.from_euler(Vector3(0, wave, -0.14 + wave * 0.4))
		if _things[c] != null:
			(_things[c].get_node("Tail") as Node3D).basis = Basis.from_euler(Vector3(0, 0.6 + sin(_t * 1.7 + c) * 0.35 * calm, 0.55 + wave)) * Basis.from_scale(Vector3.ONE * 0.75)
		_kicks[c] += delta
		if _discs.has(c) and int(_setting.get("c", -1)) != c:
			var swing: float = exp(-_kicks[c] * 0.9) * 0.34 * calm
			_hooks[c].rotation = Vector3(sin(_kicks[c] * 4.2) * swing, (sin(_t * 0.37 + c * 1.7) * 0.4 + sin(_kicks[c] * 2.4) * swing * 2.0) * calm, 0.0)
		else:
			_hooks[c].rotation = Vector3.ZERO


## +X to where colour c lies.
func _toward(c: int) -> Basis:
	var v: Vector3 = place.affine_inverse() * spots[c] - _hooks[c].position
	var x := Vector3(v.x, 0, v.z).normalized()
	return Basis(x, Vector3.UP, x.cross(Vector3.UP))


# --- Light ------------------------------------------------------------------------------------------------------------

## By day the sun comes through them and lays their colours on the snow, by night they shine a little themselves.
func _light() -> void:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	_night = 1.0 - smoothstep(0.03, 0.35, sky.daylight) if sky != null else 0.0
	var to_sun: Vector3 = Vector3.UP
	if sky != null and sky.sun != null:
		to_sun = (place.basis.inverse() * sky.sun.global_basis.z).normalized()
	var day: float = (1.0 - _night) * smoothstep(0.1, 0.4, to_sun.y)
	for c: int in _spills:
		var spill: MeshInstance3D = _spills[c][0]
		var from := Vector3(hook_x(c), Props.RAIL_M - Props.DROP_M, 0)
		var off: Vector3 = to_sun * (from.y / maxf(to_sun.y, 0.3)) * (1.0 - _night)
		spill.position.x = clampf(from.x - off.x, -HALF.x + 0.5, HALF.x - 0.5)
		spill.position.z = clampf(from.z - off.z, -HALF.y + 0.5, HALF.y - 0.5)
		(_spills[c][1] as StandardMaterial3D).albedo_color.a = maxf(0.6 * day, 0.35 * _night)
		spill.visible = maxf(day, _night) > 0.02 and int(_setting.get("c", -1)) != c


## How strongly the low northern lights stand over them, 0 to 1.
func _northern() -> float:
	var lights: Node3D = _sibling("lights")
	return clampf(float(lights.get("strength")), 0.0, 1.0) if lights != null else 0.0


func _glow() -> void:
	if _ices.is_empty():
		return
	var north: float = _northern()
	for c: int in _ices:
		var g: float = 0.3 * _night
		if north > 0.0:  # one after the other, as the light goes through the sky
			g += north * (0.65 + 0.45 * sin(_t * 0.9 - c * 1.1) * (0.4 if Settings.reduced_motion else 1.0))
		(_ices[c] as StandardMaterial3D).emission_energy_multiplier = g
		(_spills[c][1] as StandardMaterial3D).emission_energy_multiplier = g * 0.6


## The first night he stands by all five, the low lights come for them (once; after that they come as they like).
func _ask_the_lights(m: float) -> void:
	if not is_done() or bool(state.get("answered", false)) or not _setting.is_empty() or not _tune.is_empty() or not _says.is_empty() or m > 25.0 or quiet():
		return
	var fun: Node = _fun()
	var lights: Node3D = _sibling("lights")
	if lights == null or not bool(lights.get("ready_")) or str(fun.get("passing")) != "" or not bool(lights.call("can_start")):
		return
	if bool(fun.call("start", "lights")):
		state["answered"] = true
		keep()
		_says = [11.0, tr(JUNO_ANSWER)]


func _meet(m: float) -> void:
	if m > MEET_M or bool(state.get("met", false)) or quiet():
		return
	state["met"] = true
	keep()
	if suns().is_empty():
		_says = [0.8, tr(JUNO_MET)]


# --- Dev ----------------------------------------------------------------------------------------------------------------

func _dev() -> void:
	while Loader.active or not bool(land.call("is_settled")):
		await get_tree().process_frame
	await get_tree().create_timer(3.0).timeout
	var here: Vector3 = lumi().global_position
	var up: Vector3 = up_at(here)
	var ahead: Vector3 = (-lumi().global_basis.z).slide(up).normalized()
	if _stand != null:
		_take_down()
	_swept = false
	state = {}
	spots.clear()
	for c: int in COLOURS:
		spots.append(ground(here + ahead.rotated(up, (c - 2) * 0.5) * 3.2))
	_settle((here + ahead * 9.0).normalized(), -ahead)
	var list: Array = []
	for c: int in clampi(int(DevHooks.get_f("rime-suns", 0.0)), 0, COLOURS):
		list.append([c, c % TIN_X.size()])
	state["suns"] = list
	state["done"] = list.size() == COLOURS
	print("[rime-suns] at %s, %d hang" % [place.origin, list.size()])
