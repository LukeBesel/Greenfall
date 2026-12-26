extends "res://planet/planets/tidewell/fun_part.gd"
## The game by bottle: two keepers of old Tidewell who were not speaking played chess by message in
## a bottle. Once two bases are awake their bottles wash up, one a visit and each on another island;
## the first six come during the chapters, the rest once the harbour radio is answered. The board
## stands at Corran Rig: when Lumi walks up to it, it catches up with the letters, and after the
## last bottle he makes the move nobody sent.
##
## Saved: mine() = {found: [site, ..] in the order of the letters, shown: moves made on the board,
## table: [x, y, z], mate, note, said: [..]}. Words: fun_chess_words.gd, looks: fun_chess_props.gd.

const IN_THE_GAME: bool = true
const Words := preload("res://planet/planets/tidewell/fun_chess_words.gd")
const Props := preload("res://planet/planets/tidewell/fun_chess_props.gd")
const BOARD_SITE: int = 2
const FIRST_AWAKE: int = 2       # bases awake (home not counted) before the first bottle
const EARLY: int = 6             # so many bottles before the radio is answered, one more a base
const BOTTLES: int = 12
const LAST_MOVE: String = "c3d5"
const KING_FALLS: String = "e7"
const ARRIVE_S: float = 6.0      # a visit is so old before something washes up
const NOT_AT_HIS_FEET_M: float = 20.0
const TRIES: int = 40
const DRIFT_M: float = 6.5
const DRIFT_S: float = 9.0
const OPEN_M: float = 2.4
const BOARD_M: float = 3.1
const PLAY_M: float = 7.0        # so near, the board catches up
const CLINK_M: float = 75.0
const CLINK_S: float = 5.6
const CLEAR_M: float = 12.0      # from landings and other things' places
const OFF_WAY_M: float = 7.0
const LOOK_AGAIN_S: float = 20.0 # without a place for a bottle or the board: how long until the next look
const BOTTLE_PAY_S: float = 25.0
const MATE_PAY_S: float = 90.0

var bottle: Node3D
var table: Node3D
var moving: bool = false         # pieces are on their way
var _visit: int = 0              # counts arrivals: what was begun in an earlier one is dropped
var _since: float = 0.0
var _busy: bool = false          # looking for a place
var _nowhere: float = 0.0        # seconds until it looks for a place for the bottle again
var _no_table: float = 0.0       # the same for the board
var _from: int = -1              # the island the bottle lies on
var _opened: bool = false        # this visit's bottle has been read
var _ashore: bool = false
var _inland: bool = false        # left by the last tide, away from the water
var _clink: float = 0.0
var _after: int = 0              # the letter just read, for what is said once the page is closed
var _men: Dictionary = {}        # square -> piece
var _kinds: Dictionary = {}      # "wp" -> its first piece, the others are its copies
var _taken: Dictionary = {"w": 0, "b": 0}
var _slate: Node3D
var _lamp: Node3D
var _tern: Node3D
var _roll: Node3D
var _look_next: bool = true
var _film: Tween


# --- What is saved ----------------------------------------------------------------------------------

func found() -> Array[int]:
	var out: Array[int] = []
	for v: Variant in mine().get("found", []):
		out.append(int(v))  # a loaded save has them as floats
	return out


func shown() -> int:
	return int(mine().get("shown", 0))


func mated() -> bool:
	return bool(mine().get("mate", false))


func bases_awake() -> int:
	var n: int = 0
	for i: int in range(1, purpose_sites()):
		n += 1 if fun.awake(i) else 0
	return n


func purpose_sites() -> int:
	return mini(BOTTLES, fun.purpose.sm.regions.size())


func begun() -> bool:
	return bases_awake() >= FIRST_AWAKE


## Whether the next letter may wash up here.
func due(at: int) -> bool:
	var had: Array[int] = found()
	if at < 0 or at >= purpose_sites() or at in had or had.size() >= BOTTLES or not begun():
		return false
	if Fun.story_told():
		return true
	return had.size() < EARLY and bases_awake() >= FIRST_AWAKE + had.size()


# --- Coming and going ---------------------------------------------------------------------------------

func came(_site: int) -> void:
	_visit += 1
	_since = 0.0
	_opened = false
	_nowhere = 0.0
	_no_table = 0.0


func left(_site: int) -> void:
	_visit += 1
	_drop_bottle()
	if is_instance_valid(table):
		fun.forget(table)
		table.queue_free()
	table = null
	_men.clear()
	_kinds.clear()
	_slate = null
	_lamp = null
	_tern = null
	_roll = null
	moving = false
	if _film != null:
		_film.kill()
	_film = null


## It looks for a place, a bottle drifts in, or the pieces move.
func on_now() -> bool:
	return _busy or moving or (bottle != null and not _ashore)


func poll(dt: float) -> void:
	var at: int = fun.site()
	if at < 0 or fun.purpose.sm.prefab(at) == null:
		return
	_since += dt
	_nowhere = maxf(_nowhere - dt, 0.0)
	_no_table = maxf(_no_table - dt, 0.0)
	if _after > 0 and fun.at_ease():
		_say_after()
	if _busy:
		return
	if at == BOARD_SITE and table == null and _no_table <= 0.0 and begun():
		_set_table()
		return
	if bottle == null and not _opened and _nowhere <= 0.0 and _since > ARRIVE_S and due(at) and fun.may_begin():
		_wash_up(at)
		return
	if bottle != null and not _opened:
		_call_out(dt)
	if table != null and not moving and shown() < found().size() and fun.near_m(table.global_position) < PLAY_M and fun.at_ease():
		_catch_up()


# --- The bottle -----------------------------------------------------------------------------------------

## Drifts in the last few metres and comes to rest at the water's edge.
func _wash_up(at: int) -> void:
	_busy = true
	var visit: int = _visit
	var place: Array[Vector3] = await _shore_place(visit)
	if visit == _visit and place.is_empty():
		place = await _far_place(at, visit)
	_busy = false
	if visit != _visit:
		return
	if place.is_empty():
		_nowhere = LOOK_AGAIN_S  # Lumi has walked on by then, and trash has gone
		print("[tw-chess] no place for a bottle at site %d yet" % at)
		return
	_from = at
	fun.make_room(place[0])
	_ashore = place.size() < 2  # a place without its stretch of sea
	_inland = _ashore
	bottle = Node3D.new()
	bottle.name = "Bottle"
	add_child(bottle)
	bottle.global_transform = Fun.stand(place[0], fun.pad(at) if _ashore else place[0] * 2.0 - place[1])
	bottle.add_child(Props.bottle(false, _inland))
	_clink = 1.0
	if not _ashore:
		bottle.global_position = place[1]
		var come: Tween = bottle.create_tween()
		come.tween_property(bottle, "global_position", place[0], DRIFT_S).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		come.tween_callback(func() -> void: _ashore = true)
	_rock()
	fun.usable(bottle, OPEN_M, func() -> String: return tr("open the bottle"), open_bottle, func() -> bool: return _ashore and not _opened)


## The base's own sea (sites.gd), null while it is not up.
func _sea() -> TideSite:
	var prefab: Node3D = fun.purpose.sm.prefab(fun.site())
	if prefab == null:
		return null
	for n: Node in prefab.find_children("TideSite_*", "", true, false):
		if n is TideSite:
			return n
	return null


## How far out the sea of a base reaches in a direction: ocean.gdshader's coast_m().
static func coast_r(way: Vector2, radius: float) -> float:
	var r: float = radius
	for k: int in 6:
		var p: Vector2 = way * r
		var wander: float = smoothstep(0.24, 0.76, _fbm3(p * 0.055 + Vector2.ONE * 17.0)) * 0.85 + _vnoise(p * 0.55 + Vector2.ONE * 5.0) * 0.15
		r = lerpf(r, radius * (0.995 - 0.115 * wander), 0.7)
	return r


static func _h21(p: Vector2) -> float:
	p = Vector2(fposmod(p.x * 123.34, 1.0), fposmod(p.y * 456.21, 1.0))
	p += Vector2.ONE * p.dot(p + Vector2.ONE * 45.32)
	return fposmod(p.x * p.y, 1.0)


static func _vnoise(p: Vector2) -> float:
	var i: Vector2 = p.floor()
	var f: Vector2 = p - i
	f = f * f * (Vector2.ONE * 3.0 - 2.0 * f)
	return lerpf(lerpf(_h21(i), _h21(i + Vector2.RIGHT), f.x), lerpf(_h21(i + Vector2.DOWN), _h21(i + Vector2.ONE), f.x), f.y)


static func _fbm3(p: Vector2) -> float:
	return _vnoise(p) * 0.55 + _vnoise(p * 2.07 + Vector2.ONE * 13.1) * 0.3 + _vnoise(p * 4.3 + Vector2.ONE * 7.7) * 0.15


## A place at the edge of the base's sea and where the bottle comes from: the nearest one to Lumi
## that is not at his feet. [] when there is none.
func _shore_place(visit: int) -> Array[Vector3]:
	var sea: TideSite = _sea()
	if sea == null:
		return []
	var ranked: Array[Array] = []
	for k: int in 60:
		var way := Vector2.from_angle(TAU * k / 60.0)
		var r: float = coast_r(way, sea.radius)
		var p: Vector3 = _on_ground(sea, way * r)
		var away: float = fun.near_m(p)
		if away > NOT_AT_HIS_FEET_M and p.distance_to(fun.pad(fun.site())) > CLEAR_M:
			ranked.append([away, p, way * (r - DRIFT_M)])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var reach: TargetReach = TargetReach.for_world(fun.world, true)
	for e: Array in ranked:
		var p: Vector3 = e[1]
		var off: Vector2 = e[2]
		if _covered(p) or not _is_clear(p) or sea.bed_at(off.x, off.y).x > -0.3:
			continue
		await StoryScene.frame(self)  # each reach test floods the ground round it
		if visit != _visit:
			return []
		if reach.reach(p) == "":
			return [p, sea.global_transform * Vector3(off.x, TideSite.SEA_Y - 0.1, off.y)]
	return []


func _on_ground(sea: TideSite, at: Vector2) -> Vector3:
	return fun.field.terrain.ground((sea.global_transform * Vector3(at.x, 0.0, at.y)).normalized())


## Without such a shore: a place the last high tide reached, near Lumi, on clean ground if there is
## some, out of his sight if it can be.
func _far_place(at: int, visit: int) -> Array[Vector3]:
	var cells: SphereCells = fun.purpose.sm.cells
	var here: Vector3 = fun.lumi.global_position
	var eye: Camera3D = get_viewport().get_camera_3d()
	var ranked: Array[Array] = []
	for c: int in fun.purpose.sm.regions[at]:
		if cells.state[c] == 5 or fun.field.is_water(c) or cells.has_flag(c, SphereCells.F_HUB) or fun.field.hex_hub[c] != 0:
			continue
		var p: Vector3 = fun.field.hex_center(c)
		var away: float = p.distance_to(here)
		if away < NOT_AT_HIS_FEET_M:
			continue
		if away > CLINK_M:
			away += 1000.0
		else:
			away += 0.0 if fun.field.is_clean(c) else 100.0
			if eye != null and eye.is_position_in_frustum(p):
				away += 30.0
		ranked.append([away, c])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var reach: TargetReach = TargetReach.for_world(fun.world, true)
	for k: int in mini(TRIES, ranked.size()):
		await StoryScene.frame(self)
		if visit != _visit:
			return []
		var p: Vector3 = fun.in_hex(int(ranked[k][1]))
		if reach.reach(p) == "" and _is_clear(p):
			return [p]
	return []


## It rolls a little in the wash, and the light along the glass comes and goes with it.
func _rock() -> void:
	var look: Node3D = bottle.get_child(0)
	var sheen: StandardMaterial3D = (look.get_node("Sheen") as MeshInstance3D).material_override
	var roll: Tween = look.create_tween().set_loops()
	for side: float in [1.0, -1.0]:
		roll.tween_property(look, "rotation:z", side * 0.07, 2.8).set_trans(Tween.TRANS_SINE)
		roll.parallel().tween_property(sheen, "emission_energy_multiplier", 1.5 if side > 0.0 else 0.15, 2.8).set_trans(Tween.TRANS_SINE)


## The clink against a stone, and Juno's remark at the first, the seventh and the last.
func _call_out(dt: float) -> void:
	var away: float = fun.near_m(bottle.global_position)
	_clink -= dt
	if _clink <= 0.0:
		_clink = CLINK_S
		if away < CLINK_M:
			_sound("tw_fun_bottle_clink", "ding", 1.95, -15.0, bottle.global_position)
	var k: int = found().size()
	var beats: Array = {
		0: [{"juno": "Something over there went clink."}, {"lumi": "Was it me?"}, {"juno": "Not this time."}],  # l10n
		EARLY: [{"juno": "That clink again. I thought they had stopped writing."}, {"lumi": "Maybe the sea is slow."}],  # l10n
		BOTTLES - 1: [{"juno": "Clink. That's number twelve."}, {"lumi": "Is it Hedda or Jory?"}, {"juno": "It's Jory's turn."}],  # l10n
	}.get(k, [])
	if beats.is_empty() or _said("clink%d" % k) or away > CLINK_M or not fun.may_speak():
		return
	if fun.chat("chess_%d" % k, beats):
		_say_once("clink%d" % k)


func open_bottle() -> void:
	if bottle == null or _opened or not _ashore:
		return
	_opened = true
	var had: Array[int] = found()
	var k: int = had.size()
	had.append(_from)
	mine()["found"] = had
	fun.forget(bottle)
	bottle.get_child(0).queue_free()
	bottle.add_child(Props.bottle(true, _inland))
	_sound("tw_fun_cork", "pop", 0.8, -6.0, bottle.global_position)
	fun.gift(bottle.global_position, BOTTLE_PAY_S)
	_draw_slate()
	_after = k + 1
	var letter: Dictionary = Words.bottles()[k]
	fun.page(Words.who_wrote(k), str(letter["title"]), str(letter["body"]))


func _drop_bottle() -> void:
	if is_instance_valid(bottle):
		fun.forget(bottle)
		bottle.queue_free()
	bottle = null


func _say_after() -> void:
	var k: int = _after
	_after = 0
	var rig: String = tr(HubPlan.hub_name(Fun.PLANET, BOARD_SITE))
	if k == 1:
		fun.note(tr("The board from the letter is still standing at %s.") % rig)
	elif k == EARLY and not Fun.story_told():
		fun.note(tr("Six bottles so far. The sea takes its time with the rest."))
	elif k == BOTTLES:
		fun.note(tr("That was the last bottle. The next move is yours, at %s.") % rig)


## Away from the mail's landings, the grove's islets, the song's places, the outposts and whatever
## else has E.
func _is_clear(p: Vector3, room_m: float = 5.0) -> bool:
	for run: Node in get_tree().get_nodes_in_group("planet_trail"):
		if run.has_method("dock_xf") and run.get("ready_") == true:
			for stop: int in range(1, 9):
				if stop < (run.get("cfg")["stops"] as Array).size() and (run.call("dock_xf", stop) as Transform3D).origin.distance_to(p) < CLEAR_M:
					return false
	for c: int in _taken_cells():
		if fun.field.hex_center(c).distance_to(p) < CLEAR_M:
			return false
	var posts: Outposts = fun.world.get("outposts") as Outposts
	if posts != null and posts.hub_index == fun.site():
		for s: Dictionary in posts.spots:
			if fun.field.hex_center(int(s["hex"])).distance_to(p) < CLEAR_M:
				return false
	for e: Dictionary in (fun.world.get("interactables") as Interactables)._items:
		var n: Variant = e["node"]
		if is_instance_valid(n) and n != bottle and n != table and (n as Node3D).is_inside_tree() and (n as Node3D).global_position.distance_to(p) < room_m:
			return false
	return true


func _taken_cells() -> Array[int]:
	var out: Array[int] = []
	var grove: Variant = GameState.flags.get("tw_grove")
	if grove is Dictionary:
		for islet: Dictionary in (grove as Dictionary).get("islets", []):
			for c: Variant in islet.get("cells", []):
				out.append(int(c))
	var song: Variant = GameState.flags.get("tw_song")
	if song is Dictionary:
		for c: Variant in (song as Dictionary).get("places", []):
			out.append(int(c))
	return out


# --- The board --------------------------------------------------------------------------------------------

## A free, level place on the dry side of Corran Rig's shore, off the way to its landmark; the same
## for good.
func _table_place(visit: int) -> Vector3:
	var saved: Variant = mine().get("table")
	if saved is Array:
		return Vector3(saved[0], saved[1], saved[2])
	var sea: TideSite = _sea()
	if sea == null:
		return Vector3.ZERO
	var pad: Vector3 = fun.pad(BOARD_SITE)
	var foot: Vector3 = fun.purpose.landmark(BOARD_SITE).get("pos", pad)
	var ranked: Array[Array] = []
	for k: int in 48:
		var way := Vector2.from_angle(TAU * k / 48.0)
		for dry: float in [4.5, 7.5, 11.0, 16.0]:
			var p: Vector3 = _on_ground(sea, way * (coast_r(way, sea.radius) + dry))
			if Geometry3D.get_closest_point_to_segment(p, pad, foot).distance_to(p) > OFF_WAY_M:
				ranked.append([p.distance_to(pad) + dry * 2.0, p])
	ranked.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var reach: TargetReach = TargetReach.for_world(fun.world, true)
	for k: int in ranked.size():
		if k % 3 == 0:
			await StoryScene.frame(self)
			if visit != _visit:
				return Vector3.ZERO
		var p: Vector3 = ranked[k][1]
		if _is_level(p, reach) and _is_clear(p, 8.0) and reach.reach(p + (pad - p).normalized() * 2.6) == "":
			mine()["table"] = [p.x, p.y, p.z]
			return p
	return Vector3.ZERO


## Open, dry, nearly level ground wide enough for the crate, the seats and Lumi round them.
func _is_level(p: Vector3, reach: TargetReach) -> bool:
	if reach.why_ground(p.normalized()) != "" or _covered(p):
		return false
	var frame: Basis = SphereGrid.frame(p.normalized())
	for r: float in [1.6, 3.2]:
		for k: int in 8:
			var q: Vector3 = fun.field.terrain.ground((p + (frame.x * cos(TAU * k / 8.0) + frame.z * sin(TAU * k / 8.0)) * r).normalized())
			if absf(q.length() - p.length()) > 0.11 * r or reach.why_ground(q.normalized()) != "" or _covered(q):
				return false
	return true


## Something solid stands on, or hangs low over, this point.
func _covered(p: Vector3) -> bool:
	var up: Vector3 = p.normalized()
	var ray := PhysicsRayQueryParameters3D.create(p + up * 9.0, p + up * 0.2, PhysLayers.SOLID)
	return not get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _set_table() -> void:
	_busy = true
	var visit: int = _visit
	var place: Vector3 = await _table_place(visit)
	if visit != _visit or place == Vector3.ZERO:
		_busy = false
		if visit == _visit:
			_no_table = LOOK_AGAIN_S
			print("[tw-chess] no place for the board yet")
		return
	fun.make_room(place, 4.0)
	var made := Node3D.new()
	made.name = "ChessTable"
	add_child(made)
	table = made
	made.global_transform = Fun.stand(place, place * 2.0 - fun.pad(BOARD_SITE))  # White's side to the pad
	made.add_child(Props.table())
	await StoryScene.frame(self)
	if visit != _visit:
		_busy = false
		return
	Props.TideProps.solid_box(made, Vector3.ZERO, Basis.IDENTITY, Vector3(0, Props.CRATE_H * 0.5, 0), Vector3(2.3, Props.CRATE_H, 1.96))
	_draw_slate()
	_light(mated(), false)
	var place_of: Dictionary = replay(shown())
	var codes: Dictionary = place_of["at"]
	for sq: String in codes:
		var fresh: bool = not _kinds.has(codes[sq])
		_men[sq] = _piece(str(codes[sq]))
		(_men[sq] as Node3D).position = Props.square(sq)
		if fresh:  # the others of its kind only share its mesh
			await StoryScene.frame(self)
			if visit != _visit:
				_busy = false
				return
	_taken = {"w": 0, "b": 0}
	for code: String in place_of["taken"]:
		var gone: Node3D = _piece(code)
		gone.position = _aside(code.left(1))
	if shown() >= BOTTLES:
		_lost_knight()
	if mated():
		_lay_king(_men[KING_FALLS], 1.0)
		_show_roll()
		_seat_tern()
	fun.usable(made, BOARD_M, _board_words, use_board, func() -> bool: return not moving and shown() == found().size(), func() -> bool: return last_move_due() or note_waits())
	_busy = false


## Where everything stands after `moves` moves: {at: {square: "wp"}, taken: ["bp", ..]}.
static func replay(moves: int) -> Dictionary:
	var at: Dictionary = Props.start()
	var taken: Array[String] = []
	var all: Array[Dictionary] = Words.bottles()
	for k: int in moves:
		var uci: String = str(all[k]["uci"])
		if at.has(uci.right(2)):
			taken.append(at[uci.right(2)])
		at[uci.right(2)] = at[uci.left(2)]
		at.erase(uci.left(2))
	if bool(Fun.state("chess").get("mate", false)):
		at[LAST_MOVE.right(2)] = at[LAST_MOVE.left(2)]
		at.erase(LAST_MOVE.left(2))
	return {"at": at, "taken": taken}


func _piece(code: String) -> Node3D:
	var p: Node3D
	if _kinds.has(code):
		p = (_kinds[code] as Node3D).duplicate()
	else:
		p = Props.piece(code.substr(1), code.left(1))
		_kinds[code] = p
	p.rotation = Vector3(0, PI if code.left(1) == "b" else 0.0, 0)
	p.set_meta("side", code.left(1))
	p.set_meta("duck", code == "wduck")
	table.add_child(p)
	return p


func _aside(side: String) -> Vector3:
	var at: Vector3 = Props.beside(side, int(_taken[side]))
	_taken[side] = int(_taken[side]) + 1
	return at


## The moves of the letters read since he was here last, one after the other.
func _catch_up() -> void:
	moving = true
	_film = create_tween()
	var all: Array[Dictionary] = Words.bottles()
	for k: int in range(shown(), found().size()):
		_film.tween_interval(0.5)
		_film.tween_callback(_start_move.bind(str(all[k]["uci"]), 0.95))
		_film.tween_interval(1.0)
		_film.tween_callback(func() -> void: mine()["shown"] = k + 1)
	if found().size() == BOTTLES:
		_film.tween_interval(0.5)
		_film.tween_callback(func() -> void:
			var knight: Node3D = _lost_knight()
			var to: Vector3 = knight.position
			knight.position = table.to_local(fun.lumi.global_position + fun.lumi.up() * 1.1)
			_hop(knight, to, 1.0))
		_film.tween_interval(1.1)
	_film.tween_callback(func() -> void: moving = false)


func _start_move(uci: String, secs: float) -> void:
	var to: String = uci.right(2)
	if _men.has(to):
		_hop(_men[to], _aside(str((_men[to] as Node3D).get_meta("side"))), secs)
	var man: Node3D = _men[uci.left(2)]
	_men.erase(uci.left(2))
	_men[to] = man
	_hop(man, Props.square(to), secs)


## Lifted, carried over and put down.
func _hop(man: Node3D, to: Vector3, secs: float) -> void:
	var from: Vector3 = man.position
	var high: float = 0.16 + from.distance_to(to) * 0.18
	var go: Tween = man.create_tween()
	go.tween_method(func(t: float) -> void: man.position = from.lerp(to, t) + Vector3.UP * high * sin(t * PI), 0.0, 1.0, secs).set_trans(Tween.TRANS_SINE)
	go.tween_callback(func() -> void:
		_sound("tw_fun_chess_put", "tick", 0.7, -5.0, man.global_position)
		if man.get_meta("duck", false):
			_sound("tw_fun_duck_soft", "rubber_duck", 1.1, -12.0, man.global_position))


## The knight that was in the last bottle, back beside the board.
func _lost_knight() -> Node3D:
	var knight: Node3D = _piece("wn")
	knight.position = Vector3(-Props.SIDE_X, Props.CRATE_H + 0.005, 0.5)
	knight.rotation.y = -0.5
	return knight


func _draw_slate() -> void:
	if not is_instance_valid(table):
		return
	if is_instance_valid(_slate):
		_slate.queue_free()
	_slate = Props.slate(found().size())
	table.add_child(_slate)


func _light(lit: bool, slowly: bool) -> void:
	if is_instance_valid(_lamp):
		_lamp.queue_free()
	_lamp = Props.lantern(lit)
	table.add_child(_lamp)
	_lamp.position = Props.LANTERN
	if lit and slowly:
		var light: OmniLight3D = _lamp.get_node("Light")
		var full: float = light.light_energy
		light.light_energy = 0.0
		_lamp.create_tween().tween_property(light, "light_energy", full, 3.5).set_trans(Tween.TRANS_SINE)


# --- Looking, and the last move -----------------------------------------------------------------------------

func last_move_due() -> bool:
	return shown() == BOTTLES and not mated()


func note_waits() -> bool:
	return mated() and not bool(mine().get("note", false))


func _board_words() -> String:
	if last_move_due():
		return tr("make the last move")
	if note_waits():
		return tr("read the note in the duck")
	if mated() and not _look_next:
		return tr("read Hedda's note again")
	return tr("look at the chess board")


func use_board() -> void:
	if moving or table == null:
		return
	if last_move_due():
		_mate()
		return
	if mated():
		var first: bool = not bool(mine().get("note", false))
		if first or not _look_next:
			mine()["note"] = true
			_look_next = true
			var note: Dictionary = Words.note()
			fun.page(tr("IN THE DUCK"), str(note["title"]), str(note["body"]))
			if first:
				fun.gift(table.global_position, MATE_PAY_S, 40)
			return
		_look_next = false
	fun.page(tr("THE BOARD"), _whose_turn(), _look_text())


func _whose_turn() -> String:
	if mated():
		return tr("White has won")
	return tr("White to move") if shown() % 2 == 0 else tr("Black to move")


func _look_text() -> String:
	var n: int = shown() + (1 if mated() else 0)
	var text: String = Words.look(n)
	if found().size() >= BOTTLES:
		return text
	if not Fun.story_told():
		return text + "\n\n" + Words.slate_waiting()
	var had: Array[int] = found()
	var names: PackedStringArray = []
	for i: int in purpose_sites():
		if not i in had:
			names.append(tr(HubPlan.hub_name(Fun.PLANET, i)))
	return text + "\n\n" + Words.slate_missing(", ".join(names))


## The duck goes to d5 and squeaks, the king lies down, the lantern comes on, and a tern takes the
## empty seat. Nothing holds the player; whoever leaves finds it all done.
func _mate() -> void:
	moving = true
	mine()["mate"] = true
	var king: Node3D = _men[KING_FALLS]
	_film = create_tween()
	_film.tween_callback(_start_move.bind(LAST_MOVE, 1.7))
	_film.tween_interval(3.0)
	_film.tween_method(func(t: float) -> void: _lay_king(king, t), 0.0, 1.0, 1.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_film.tween_callback(func() -> void: _sound("tw_fun_chess_king", "tick", 0.5, -4.0, king.global_position))
	_film.tween_interval(1.0)
	_film.tween_callback(func() -> void:
		_light(true, true)
		_sound("tw_fun_chess_lamp", "chime", 0.6, -14.0, _lamp.global_position)
		_seat_tern()
		_fly_in())
	_film.tween_interval(6.2)
	_film.tween_callback(func() -> void:
		_show_roll()
		_look_next = true
		moving = false
		if fun.at_ease():
			fun.chat("chess_mate", [{"juno": "So who won?"}, {"lumi": "Both of them, I think."}]))  # l10n


## Down on its side, over the edge of its foot, between the duck and the bishop.
func _lay_king(king: Node3D, t: float) -> void:
	king.position = Props.square(KING_FALLS) + Vector3(-0.0, 0.055 * t, -0.05 * t)
	king.rotation = Vector3(0.0, PI, 0.0)
	king.rotate_object_local(Vector3.RIGHT, PI * 0.5 * t)


func _show_roll() -> void:
	if is_instance_valid(_roll):
		return
	_roll = Props.roll()
	table.add_child(_roll)
	_roll.position = Props.square(LAST_MOVE.right(2)) + Vector3(0.0, 0.16, -0.12)


func _seat_tern() -> void:
	_tern = Props.tern()
	table.add_child(_tern)
	_tern.transform = _perch()
	_wings(false)


func _perch() -> Transform3D:
	return Transform3D(Basis(Vector3.UP, -0.12), Props.SEAT_BLACK + Vector3(0, Props.SEAT_H + 0.11, 0))


func _wings(out: bool) -> void:
	for w: Node in _tern.get_child(0).find_children("Wing*", "", true, false):
		(w as Node3D).visible = out


## In from the far side of the board, in a wide bend, and down.
func _fly_in() -> void:
	var seat: Transform3D = _perch()
	var bird: Node3D = _tern
	var wings: Array[Node] = bird.get_child(0).find_children("Wing*", "", true, false)
	var a := Vector3(-15.0, 9.0, -17.0)
	var b := Vector3(9.0, 5.0, -11.0)
	var c := Vector3(1.0, 1.7, -4.6)
	_wings(true)
	bird.position = a
	var come: Tween = bird.create_tween()
	come.tween_method(func(t: float) -> void:
		var here: Vector3 = a.bezier_interpolate(b, c, seat.origin, t)
		var ahead: Vector3 = a.bezier_derivative(b, c, seat.origin, minf(t, 0.985)).normalized()
		var level: float = smoothstep(0.8, 1.0, t)
		ahead = ahead.lerp(seat.basis.z, level).normalized()
		bird.transform = Transform3D(Basis(Vector3.UP.cross(ahead).normalized(), ahead.cross(Vector3.UP.cross(ahead).normalized()), ahead), here)
		for w: Node in wings:
			(w as Node3D).rotation.z = sin(t * 70.0) * lerpf(0.35, 0.6, level) * (1.0 if w.name.ends_with("L") else -1.0), 0.0, 1.0, 6.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	come.tween_callback(func() -> void:
		bird.transform = seat
		_wings(false))


# --- Small helpers -------------------------------------------------------------------------------------------

func _sound(wish: String, till_then: String, pitch: float, db: float, at: Vector3) -> void:
	if Audio.has_sound(wish):
		Audio.play_at(wish, at, 1.0, db + 6.0)
	else:
		Audio.play_at(till_then, at, pitch, db)


func _said(what: String) -> bool:
	return what in (mine().get("said", []) as Array)


func _say_once(what: String) -> void:
	var all: Array = mine().get("said", [])
	all.append(what)
	mine()["said"] = all


# --- tools/tw_fun_preview.gd -----------------------------------------------------------------------------------

func demo(p: Node) -> void:
	if p.pictures():
		await _demo_pictures(p)
		return
	if p.resuming():
		p.say("after the load: %d bottles, %d moves on the board" % [found().size(), shown()], found().size() == 3 and shown() == 3)
		p.say("it knows the islands they came from", 0 in found() and 1 in found() and 2 in found())
		if await p.fly(BOARD_SITE):
			await _demo_table(p, "")
			p.say("the board stands as it was left", _stands_right())
		await _demo_rest(p)
		return
	await p.seconds(ARRIVE_S + 2.0)
	p.say("no bottle before two bases are awake", bottle == null)
	await p.awake_all([1])
	await p.seconds(2.0)
	p.say("nor with one", bottle == null)
	await p.awake_all([1, 2])
	await _demo_bottle(p, 1, true)
	await p.seconds(3.0)
	p.say("one bottle a visit", not due(fun.site()) and bottle != null and _opened)
	await p.fly(1)
	await p.seconds(ARRIVE_S + 3.0)
	p.say("the second waits for a third base", bottle == null and not due(1))
	await p.awake_all([1, 2, 3, 4])
	await _demo_bottle(p, 2, true)
	await p.fly(BOARD_SITE)
	await _demo_table(p, "early")
	await _demo_bottle(p, 3, false)
	await p.stand_at(table.global_position, 3.0)
	await p.until(func() -> bool: return shown() == 3 and not moving, 20.0)
	p.say("the board has the three moves", _stands_right())
	if p.saving():
		p.save_and_quit()
		return
	await _demo_rest(p)


func _demo_rest(p: Node) -> void:
	await p.awake_all()
	for at: int in [3, 4, 5]:
		await p.fly(at)
		await _demo_bottle(p, found().size() + 1, at == 4)
	await p.fly(6)
	await p.seconds(ARRIVE_S + 3.0)
	p.say("the later half waits for the end of the story", bottle == null and found().size() == EARLY)
	p.story_told()
	for at: int in [6, 7, 8, 9, 10, 11]:
		await p.fly(at)
		if at == 11:
			p.say("one island left on the slate", _look_text().contains(tr(HubPlan.hub_name(Fun.PLANET, 11))) and not _look_text().contains(tr(HubPlan.hub_name(Fun.PLANET, 10))))
		await _demo_bottle(p, found().size() + 1, at % 3 == 0)
	p.say("twelve bottles on twelve islands", found().size() == BOTTLES)
	await _demo_mate(p)
	await p.fly(1)
	p.say("no thirteenth bottle", not due(1) and table == null and bottle == null)
	await p.fly(BOARD_SITE)
	await p.until(func() -> bool: return table != null and not _busy, 40.0)
	p.say("after flying back the king still lies and the tern sits", mated() and _stands_right() and is_instance_valid(_tern) and is_instance_valid(_roll))


func _demo_bottle(p: Node, nth: int, shot: bool) -> void:
	var there: bool = await p.until(func() -> bool: return bottle != null, 60.0)
	p.say("bottle %d washes up at site %d" % [nth, fun.site()], there)
	if not there:
		return
	await p.until(func() -> bool: return _ashore, 20.0)
	var at: Vector3 = bottle.global_position
	print("[tw-chess] site %d, %.0f m from the pad, clear %s, water %s" % [fun.site(), at.distance_to(fun.pad(fun.site())), _is_clear(at, 0.5), fun.field.is_water(fun.field.grid.cell_at_exact(at.normalized()))])
	await p.stand_at(at, 1.7)
	p.say("Lumi stands by it", fun.near_m(at) < OPEN_M)
	p.say("E is the bottle's, also with a bale beside it", _keeps_e())
	if shot:
		var up: Vector3 = at.normalized()
		await p.pic("bottle_%d_far" % nth, at, at - bottle.global_basis.z * 8.0 + bottle.global_basis.x * 4.0 + up * 3.2)
		await _demo_shot(p, "bottle_%d" % nth, 2.4, bottle)
	await p.press()
	p.say("letter %d is read" % nth, found().size() == nth)
	await _demo_page(p, "letter %d" % nth, "letter_%d" % nth if nth in [1, 11, 12] else "")
	await p.seconds(1.0)


func _keeps_e() -> bool:
	return (fun.world.get("interactables") as Interactables).at_build(fun.lumi.global_position, fun.lumi.up())


func _demo_page(p: Node, what: String, shot: String) -> void:
	var page: DocumentView = fun.world.get("doc_view")
	p.say("%s opens" % what, page.is_open)
	if shot != "":
		await p.pic(shot)
	page.close_doc()
	await p.seconds(0.6)


func _demo_table(p: Node, shot: String) -> void:
	p.say("the board is set up", await p.until(func() -> bool: return table != null and not _busy, 40.0))
	if table == null:
		return
	var reach: TargetReach = TargetReach.for_world(fun.world, true)
	print("[tw-chess] board %.0f m from the pad, clear %s, ground %s" % [table.global_position.distance_to(fun.pad(BOARD_SITE)), _is_clear(table.global_position, 0.0), reach.why_ground(table.global_position.normalized())])
	await p.stand_at(table.global_position, 2.7)
	p.say("Lumi can walk up to it", reach.reach(table.global_position + table.global_basis.z * 2.6) == "")
	p.say("the board catches up", await p.until(func() -> bool: return shown() == found().size() and not moving, 40.0))
	await p.seconds(0.6)
	p.say("every piece is where the game has it", _stands_right())
	if shot != "":
		await p.pic("board_%s_play" % shot)
		await _demo_shot(p, "board_" + shot, 2.1)
	if shown() < BOTTLES:
		p.say("a look at the board leaves E to a bale", not _keeps_e())
		await p.press()
		await _demo_page(p, "the look at the board", "")


func _demo_shot(p: Node, name_: String, away: float, of: Node3D = null) -> void:
	var n: Node3D = table if of == null else of
	await p.pic(name_, n.global_transform * Vector3(0, 0.45 if of == null else 0.1, 0), n.global_transform * (Vector3(0.45, 0.85, 0.75) * away))


## The pieces against a fresh replay of the moves.
func _stands_right() -> bool:
	var want: Dictionary = replay(shown())["at"]
	if want.size() != _men.size():
		return false
	for sq: String in want:
		if not _men.has(sq):
			return false
		var man: Node3D = _men[sq]
		var code: String = str(want[sq])
		if str(man.get_meta("side")) != code.left(1) or bool(man.get_meta("duck")) != (code == "wduck"):
			return false
		if man.position.distance_to(Props.square(sq)) > 0.12:
			return false
	return true


func _demo_mate(p: Node) -> void:
	await p.fly(BOARD_SITE)
	await _demo_table(p, "late")
	p.say("the last move is offered", str(p.prompt()).contains(tr("make the last move")) and _keeps_e())
	await p.press()
	await p.seconds(5.4)
	await _demo_shot(p, "mate_king", 2.1)
	await p.seconds(3.6)
	await _demo_shot(p, "mate_tern", 4.2)
	await p.until(func() -> bool: return not moving, 20.0)
	p.say("checkmate stands on the board", mated() and _stands_right())
	await _demo_shot(p, "mate_done", 2.1)
	await p.stand_at(table.global_position, 2.7)
	await p.pic("mate_play")
	await p.press()
	await _demo_page(p, "the note in the duck", "note")
	await p.press()
	await _demo_page(p, "the look at the won board", "")


## The things worth a picture, without the way between them: the picture slot is shared.
func _demo_pictures(p: Node) -> void:
	await p.awake_all()
	await p.seconds(14.0)  # the planet's title card
	fun.purpose.dismiss_title()
	await _demo_bottle(p, 1, true)
	if DevHooks.has("tw-chess-bottle"):
		return
	await p.fly(4)
	await _demo_bottle(p, 2, true)
	await p.fly(BOARD_SITE)
	await _demo_table(p, "early")
	p.story_told()
	mine()["found"] = [0, 4, 1, 3, 5, 6, 7, 8, 9, 10, 11]
	mine()["shown"] = 10
	_nowhere = 0.0
	left(BOARD_SITE)
	await _demo_bottle(p, 12, false)
	await _demo_mate(p)
