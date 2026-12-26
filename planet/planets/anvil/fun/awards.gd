extends FunPart
## Robot of the shift. A notice board by Cinder Gate's pad (once a few robots work there), and a
## smaller one at every later base with a Bot Bay, names one robot of the crew and says why. The
## reason is always counted, never made up (awards_pick.gd). A shift is 20 to 25 minutes of play on
## Anvil. The winner wears a folded paper hat till the next one, wherever he works, and E beside
## him pins his medal on. Having read the board, E there puts the robot nearest to it up for the
## next shift. The board keeps the last eight winners.
##
## It also lets the robots near Lumi notice things: he lands, a base wakes, two of them
## meet, one waves and the next passes it on (awards_moves.gd). One at a time, and rarely.
##
## Saved (AnvilFun.state("awards")): t and len (s of this shift), size (robots when it began), rows
## (awards_pick.gd, one a robot, by roster slot), now and past ([{name, slot, type, site, id, line,
## value, also, pick, pinned}]), next ({slot, name}: Lumi's choice), seen (first times).

const Props := preload("res://planet/planets/anvil/fun/awards_props.gd")
const Pick := preload("res://planet/planets/anvil/fun/awards_pick.gd")
const Moves := preload("res://planet/planets/anvil/fun/awards_moves.gd")
const OBSTACLE := "fun_awards"
const SAMPLED: int = 24  # robots looked at a tick, in turn
const LUMI_M: float = 5.0
const MATE_M: float = 2.0
const WALL_AHEAD_M: float = 0.9
const WALL_R_M: float = 0.9  # a smaller circle is a post, not a wall
const HAT_SHARE: float = 0.62  # of the head's width

var moves: Moves
var _cfg: Dictionary = AnvilFun.data("awards")
var _rng := RandomNumberGenerator.new()
var _board: Node3D
var _board_at := Transform3D.IDENTITY
var _reading: bool = false  # he read it and has not walked off: E now puts a robot up
var _building: bool = false
var _no_room: bool = false  # nowhere to put the board: not searched again before he comes back
var _next_sample: int = 0
var _seen_at: Dictionary = {}  # slot -> [direction, play time]
var _clock: float = 0.0
var _hat: Node3D
var _medal: Node3D
var _hat_bot: SphereBot  # the body that wears them
var _badge_up: float = 0.0  # how far the hat lifted his state light
var _badge_y: float = 0.0
var _calm: float = 12.0
var _landed: bool = false
var _was_here: bool = false
var _near_board_s: float = 0.0


func _ready() -> void:
	_rng.randomize()
	moves = Moves.new()
	add_child(moves)


func _state() -> Dictionary:
	return AnvilFun.state("awards")


func _word(id: String) -> String:
	var w: Dictionary = _cfg["words"][id]
	return tr(str(w.values()[0]))


# --- The shift ---------------------------------------------------------------------------------

func on_arrive(i: int) -> void:
	_landed = _was_here
	_reading = false
	_no_room = false
	_near_board_s = 0.0
	moves.crew = fun.crew()
	_put_up(i)


func on_leave(_i: int) -> void:
	_was_here = true
	moves.clear()
	_undress()
	if _board != null and fun.crew() != null:
		fun.crew().set_obstacles(OBSTACLE, [], false)
	_board = null


func tick(dt: float) -> void:
	var crew: SphereCrew = fun.crew()
	if crew == null or fun.site < 0:
		return
	_clock += dt
	if _open_for_awards(crew):
		_work_shift(crew, dt)
		if _board == null and not _building and not _no_room:
			_put_up(fun.site)
		_dress(crew)
		_remark(dt)
	_notice(crew, dt)


## The crew is big enough, and Cinder Gate far enough along, for anyone to hang up a board.
func _open_for_awards(crew: SphereCrew) -> bool:
	if _state().has("now"):
		return true
	if crew.units.size() < int(_cfg["crew_min"]):
		return false
	var home: Hub = world.get("hub") as Hub
	return crew.units.size() >= int(_cfg["home_crew"]) or (home != null and home.level >= int(_cfg["home_level"]))


func _work_shift(crew: SphereCrew, dt: float) -> void:
	var s: Dictionary = _state()
	if not s.has("now"):
		_begin(crew)
		_award(crew, true)
		return
	_sample(crew)
	s["t"] = float(s["t"]) + dt
	if float(s["t"]) >= float(s["len"]):
		_award(crew, false)
		_begin(crew)


## A new sheet: every robot's log as it stands now.
func _begin(crew: SphereCrew) -> void:
	var s: Dictionary = _state()
	var rows: Array = []
	for u: Dictionary in crew.units:
		rows.append(Pick.row_of(u))
	s["rows"] = rows
	s["size"] = rows.size()
	s["t"] = 0.0
	s["len"] = _rng.randf_range(float(_cfg["shift_s"][0]), float(_cfg["shift_s"][1]))


## A robot hired since the shift began starts from nothing, which is what his log held then.
func _row(slot: int) -> Array:
	var rows: Array = _state()["rows"]
	while rows.size() <= slot:
		rows.append(Pick.blank_row())
	return rows[slot]


## Watches a few robots a tick, all of them in turn: how far each went, and what stood before him.
func _sample(crew: SphereCrew) -> void:
	var n: int = crew.units.size()
	for k: int in mini(SAMPLED, n):
		_next_sample = (_next_sample + 1) % n
		var u: Dictionary = crew.units[_next_sample]
		var slot: int = int(u["slot"])
		var dir: Vector3 = crew.unit_dir(u)
		var was: Array = _seen_at.get(slot, [dir, _clock])
		_seen_at[slot] = [dir, _clock]
		var dt: float = _clock - float(was[1])
		if dt <= 0.0 or dt > 15.0:
			continue
		var row: Array = _row(slot)
		var moved: float = (was[0] as Vector3).angle_to(dir) * crew.surface.radius
		if moved < SphereRobotKinds.top_speed(str(u["type"])) * dt * 1.5 + 1.0:  # not one a rocket carried
			_add(row, "dist", moved)
		var far: int = _at("far")
		row[far] = maxf(float(row[far]), snappedf(crew.grid.centers[int(u["hub"])].angle_to(dir) * crew.surface.radius, 0.1))
		if u["bot"] == null:
			continue
		var bot: SphereBot = u["bot"]
		if bot.global_position.distance_to(fun.lumi().global_position) < LUMI_M:
			_add(row, "lumi", dt)
		if bot.working or bot.moving_speed > 0.15 or crew.swarm == null:
			continue
		if not crew.swarm.neighbor_bots(bot, MATE_M).is_empty():
			_add(row, "mates", dt)
		if _faces_wall(crew, bot):
			_add(row, "wall", dt)


static func _at(what: String) -> int:
	return Pick.LOGGED.size() + Pick.SEEN.find(what)


static func _add(row: Array, what: String, much: float) -> void:
	row[_at(what)] = snappedf(float(row[_at(what)]) + much, 0.1)


static func _faces_wall(crew: SphereCrew, bot: SphereBot) -> bool:
	var ahead: Vector3 = SphereMath.advance(bot.dir, bot.heading, WALL_AHEAD_M / crew.surface.radius)[0]
	for wall: Array in crew.swarm.obstacles_near(bot.dir, 1.6):
		if float(wall[1]) >= WALL_R_M and ahead.angle_to(wall[0]) * crew.surface.radius < float(wall[1]) + 0.3:
			return true
	return false


func _award(crew: SphereCrew, first: bool) -> void:
	var s: Dictionary = _state()
	var records: Array = _records(crew)
	var last: int = -1
	if s.has("now"):
		var old: Dictionary = _find(crew, s["now"])
		last = int(old["slot"]) if not old.is_empty() else -1
	var wanted: int = -1
	if s.get("next") is Dictionary:
		var put_up: Dictionary = _find(crew, s["next"])
		if not put_up.is_empty():
			wanted = int(put_up["slot"])
			if not records.any(func(e: Dictionary) -> bool: return e["slot"] == wanted):
				records.append(_record(crew, put_up))
	var lately: Array = []
	for e: Dictionary in (s.get("past", []) as Array) + ([s["now"]] if s.has("now") else []):
		lately.append(e["id"])
	var won: Dictionary = Pick.choose(_cfg, records, last, lately, wanted, first, _rng)
	if won.is_empty():
		return
	var u: Dictionary = crew.units[int(won["slot"])]
	won["name"] = str(u["name"])
	won["type"] = str(u["type"])
	won["site"] = crew.hubs.find(int(u["hub"]))
	won["pinned"] = false
	if s.has("now"):
		var past: Array = s.get("past", [])
		past.push_front(s["now"])
		s["past"] = past.slice(0, int(_cfg["keep_past"]))
	s["now"] = won
	s.erase("next")
	_undress()
	_write_board()
	if _board != null and _board_at.origin.distance_to(fun.lumi().global_position) < 60.0:
		Audio.play_at("an_fun_board" if Audio.has_sound("an_fun_board") else "ding", _board_at.origin, 0.8, -10.0)


## The crew of the base Lumi is at. With fewer than crew_min there, everybody is compared.
func _records(crew: SphereCrew) -> Array:
	var row: Array[Dictionary] = crew.hub_robots(crew.hubs[fun.site])
	if row.size() < int(_cfg["crew_min"]):
		row = crew.units
	var out: Array = []
	for u: Dictionary in row:
		if str(u["mode"]) != "passenger":
			out.append(_record(crew, u))
	return out


func _record(crew: SphereCrew, u: Dictionary) -> Dictionary:
	var slot: int = int(u["slot"])
	return Pick.record(u, _row(slot), slot >= int(_state()["size"]), float(u["hopper"]) / crew._capacity(u))


## The robot a saved entry names ({} when he is on no crew list any more). The slot is his place
## in the roster. A name can be shared, so it only decides when the slot holds somebody else.
static func _find(crew: SphereCrew, e: Dictionary) -> Dictionary:
	var slot: int = int(e.get("slot", -1))
	if slot >= 0 and slot < crew.units.size() and str(crew.units[slot]["name"]) == str(e["name"]):
		return crew.units[slot]
	for u: Dictionary in crew.units:
		if str(u["name"]) == str(e["name"]):
			return u
	return {}


# --- The board ---------------------------------------------------------------------------------

func _put_up(i: int) -> void:
	if _building or not _state().has("now") or not BotBay.built(str(i)) and i > 0:
		return
	_building = true
	var spot: Dictionary = await _board_spot(i)
	_building = false
	if spot.is_empty() or fun.site != i:
		_no_room = fun.site == i
		return
	var at: Vector3 = spot["pos"]
	_board_at = AnvilFun.stand(at, fun.pad(i))
	fun.make_room(at)
	_board = keep(Node3D.new(), _board_at)
	YardArt.solid(_board, Vector3(2.9, 2.6, 0.3) if i == 0 else Vector3(1.3, 2.2, 0.3), Vector3(0, 1.2, 0), "BoardSolid")
	var foot := Marker3D.new()
	foot.position = Vector3(0, 0, 1.2)
	_board.add_child(foot)
	on_use(foot, float(_cfg["read_m"]), _board_prompt, _use_board)
	fun.crew().set_obstacles(OBSTACLE, [[at.normalized(), 1.5 if i == 0 else 0.8]], false)
	_write_board()


## The nearest place round the pad with room for it, the same in every later visit. Finer than
## find_spot(), which only offers the middles of hexes: none lies close to a pad. It is kept
## among the other parts' spots, so that they stay off it. Away from everything E can be used on
## (the rocket, the machines, build spots, the landmark) and from the ground of the base's job.
func _board_spot(i: int) -> Dictionary:
	var kept: Dictionary = AnvilFun.state("spots")
	var id: String = "%d/awards_board" % i
	if not kept.get(id) is Array:
		var pad: Vector3 = fun.pad(i)
		var up: Vector3 = pad.normalized()
		var reach: TargetReach = TargetReach.for_world(world, true)
		var taken: Array[Vector3] = fun._taken(i)
		var from: Vector3 = SphereGrid.frame(up).z
		var m: float = float(_cfg["board"]["near"])
		while m <= float(_cfg["board"]["far"]) and not kept.get(id) is Array:
			for k: int in 24:
				var at: Vector3 = fun.crew().surface.ground((pad + from.rotated(up, TAU * k / 24.0) * m).normalized())
				if not _room_for_board(i, at, reach, taken):
					continue
				kept[id] = [at.x, at.y, at.z, fun.field().grid.cell_at(at.normalized())]
				break
			m += 2.0
			await get_tree().process_frame
			if fun.site != i:
				return {}
		if not kept.get(id) is Array:
			return await fun.find_spot(i, "awards_board", {"near": 13, "far": 60})
	var v: Array = kept[id]
	return {"pos": Vector3(v[0], v[1], v[2])}


func _room_for_board(i: int, at: Vector3, reach: TargetReach, taken: Array[Vector3]) -> bool:
	var clear_m: float = float(_cfg["board"]["clear"])
	for spot: Vector3 in taken:
		if spot.distance_to(at) < clear_m + 1.0:
			return false
	for e: Dictionary in (world.get("interactables") as Interactables)._items:
		if is_instance_valid(e["node"]) and (e["node"] as Node3D).is_inside_tree() \
				and (e["node"] as Node3D).global_position.distance_to(at) < clear_m + float(e["r"]) * 0.5:
			return false
	var stand: Transform3D = AnvilFun.stand(at, fun.pad(i))
	for foot: Vector3 in [Vector3.ZERO, Vector3(-1.6, 0, 0), Vector3(1.6, 0, 0), Vector3(0, 0, 1.6), Vector3(0, 0, 3.0)]:
		if not reach.is_free(stand * foot):
			return false
	var level: float = at.length()
	for side: float in [-1.4, 1.4]:  # no post in the air
		if absf(fun.crew().surface.ground((stand * Vector3(side, 0, 0)).normalized()).length() - level) > 0.2:
			return false
	return reach.reach(stand * Vector3(0, 0, 1.6)) == ""


func _write_board() -> void:
	if _board == null:
		return
	var old: Node = _board.get_node_or_null("Look")
	if old:
		_board.remove_child(old)
		old.queue_free()
	var s: Dictionary = _state()
	var now: Dictionary = s["now"]
	var names := PackedStringArray()
	for e: Dictionary in s.get("past", []):
		names.append(str(e["name"]))
	var look: Node3D = Props.board(fun.site == 0, {"title": _word("title"), "name": str(now["name"]), "line": why(now),
		"note": Pick.note(Pick.reason(_cfg, now["id"]), float(now["value"])), "past_title": _word("past"),
		"past": "\n".join(names) if not names.is_empty() else _word("nobody")})
	look.name = "Look"
	_board.add_child(look)


## Why he won, in the player's language: the reason and, if there is one, the second thing about him.
func why(e: Dictionary, with_also: bool = true) -> String:
	var lines: Array = Pick.reason(_cfg, str(e["id"]))["lines"]
	var out: String = tr(str(lines[int(e["line"]) % lines.size()]["line"]))
	for a: Dictionary in _cfg["also"] if with_also else []:
		if a["id"] == str(e.get("also", "")):
			out += " " + tr(str(a["line"]))
	return out


func _board_prompt() -> String:
	var u: Dictionary = _put_up_next() if _reading else {}
	return _word("read") if u.is_empty() else _word("hand") % str(u["name"])


## The robot Lumi would put up with E at the board ({}: none near, or he has chosen already).
func _put_up_next() -> Dictionary:
	if _state().has("next"):
		return {}
	var winner: Dictionary = _find(fun.crew(), _state()["now"])
	var best: Dictionary = {}
	var best_m: float = float(_cfg["hand_over_m"])
	for u: Dictionary in fun.crew().near_units():
		var m: float = (u["bot"] as SphereBot).global_position.distance_to(_board_at.origin)
		if m < best_m and not is_same(u, winner):
			best = u
			best_m = m
	return best


func _use_board() -> void:
	var u: Dictionary = _put_up_next() if _reading else {}
	if u.is_empty():
		_reading = true
		fun.read({"kind": "sign", "header": str(_cfg["words"]["header"]["title"]), "title": str(_cfg["words"]["title"]["title"]), "body": sheet()})
		return
	_state()["next"] = {"slot": int(u["slot"]), "name": str(u["name"])}
	Audio.play("pop", 0.9, -4.0)
	fun.say(_word("handed") % str(u["name"]))
	if not moves.busy():
		moves.play([{"u": u, "wait": 0.3, "long": 1.6, "look": fun.lumi(), "nods": [0.2]}])


## All that the board says, for reading.
func sheet() -> String:
	var s: Dictionary = _state()
	var now: Dictionary = s["now"]
	var kind: String = tr(str(Economy.robots.get(str(now["type"]), {}).get("name", "")))
	var rows := PackedStringArray([_word("who") % [now["name"], kind, tr(str(fun.base(int(now["site"])).get("name", "")))], why(now)])
	var note: String = Pick.note(Pick.reason(_cfg, now["id"]), float(now["value"]))
	if note != "":
		rows.append(note)
	if now["pick"] and str(now["id"]) != "pick":
		rows.append(_word("picked"))
	var u: Dictionary = _find(fun.crew(), now)
	if u.is_empty():
		rows.append(_word("gone"))
	else:
		var works: int = fun.crew().hubs.find(int(u["hub"]))
		if works != int(now["site"]):
			rows.append(_word("moved") % tr(str(fun.base(works).get("name", ""))))
		rows.append(_word("medal_done" if now["pinned"] else "medal"))
	if s.get("next") is Dictionary:
		rows.append(_word("next") % str(s["next"]["name"]))
	rows.append("")
	rows.append(_word("past"))
	for e: Dictionary in s.get("past", []):
		rows.append("%s: %s" % [e["name"], why(e, false)])
	if (s.get("past", []) as Array).is_empty():
		rows.append(_word("nobody"))
	return "\n".join(rows)


## A word when he first stands by the board, and when he first sees the hat.
func _remark(dt: float) -> void:
	var s: Dictionary = _state()
	var lumi: Vector3 = fun.lumi().global_position
	if _board != null and lumi.distance_to(_board_at.origin) > 5.5:
		_reading = false
	if _board != null and not s.has("seen_board"):
		_near_board_s = _near_board_s + dt if lumi.distance_to(_board_at.origin) < 9.0 else 0.0
		if _near_board_s > 1.0 and fun.chat(_cfg["first_board"]):
			s["seen_board"] = true
	elif is_instance_valid(_hat_bot) and not s.has("seen_hat") and not s["now"]["pinned"] \
			and lumi.distance_to(_hat_bot.global_position) < 7.0 and fun.chat(_cfg["first_hat"]):
		s["seen_hat"] = true


# --- The hat and the medal ---------------------------------------------------------------------

## Puts them on the winner's body, whenever he has one that lacks them: after he came back into
## view, after a load, and after an upgrade gave him a new shell.
func _dress(crew: SphereCrew) -> void:
	var now: Dictionary = _state()["now"]
	var u: Dictionary = _find(crew, now)
	var bot: SphereBot = u.get("bot") as SphereBot if not u.is_empty() else null
	if bot == null or not bot.visual is RobotVisual:
		_undress()
		return
	if is_instance_valid(_hat) and _hat_bot == bot and not _hat.is_queued_for_deletion():
		if _medal == null and now["pinned"]:
			_hang_medal()
		return
	_undress()
	var rv: RobotVisual = bot.visual as RobotVisual
	var head: Node3D = rv._head
	var top: AABB = crown(head if head != null else rv)
	_hat = Node3D.new()
	_hat.position = Vector3(top.get_center().x, top.end.y - 0.035, top.get_center().z)
	_hat.rotation_degrees = Vector3(-4, 0, 5)
	_hat.add_child(Props.hat(clampf(top.size.x, 0.35, 1.0) * HAT_SHARE))
	(head if head != null else rv as Node3D).add_child(_hat)
	# On the hat, not on the robot: what else may use him with E keeps its own entry.
	on_use(_hat, float(_cfg["medal_m"]), func() -> String: return _word("pin") % str(_state()["now"]["name"]), _pin,
		func() -> bool: return is_instance_valid(_hat) and _hat_bot == bot and not _state()["now"]["pinned"])
	_hat_bot = bot
	var badge: Node3D = bot.get_node_or_null("Badge") as Node3D
	if badge != null:
		_badge_up = (_hat.get_child(0) as Node3D).scale.x * 0.5
		_badge_y = badge.position.y + _badge_up
		badge.position.y = _badge_y
	if now["pinned"]:
		_hang_medal()


## The tin lid hangs from the front of the hat's rim, clear of the visor.
func _hang_medal() -> void:
	_medal = Props.worn_medal((_hat.get_child(0) as Node3D).scale.x)
	_hat.add_child(_medal)


func _undress() -> void:
	if is_instance_valid(_hat):
		(world.get("interactables") as Interactables).unregister(_hat)
		_hat.get_parent().remove_child(_hat)
		_hat.queue_free()
	if is_instance_valid(_hat_bot):
		var badge: Node3D = _hat_bot.get_node_or_null("Badge") as Node3D
		if badge != null and is_equal_approx(badge.position.y, _badge_y):  # an upgrade seats it anew
			badge.position.y -= _badge_up
	_hat = null
	_medal = null
	_hat_bot = null


## The head's shell in its own space, without its antenna and other thin parts.
static func crown(head: Node3D) -> AABB:
	var out := AABB()
	for n: Node in head.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n
		if mi.mesh == null or not mi.visible:
			continue
		var xf: Transform3D = mi.transform
		var up: Node3D = mi.get_parent() as Node3D
		while up != head:
			xf = up.transform * xf
			up = up.get_parent() as Node3D
		var box: AABB = xf * mi.mesh.get_aabb()
		if box.size.x < 0.25 or box.size.z < 0.2 or box.size.y > 1.6:
			continue
		out = box if out.size == Vector3.ZERO else out.merge(box)
	return out if out.size != Vector3.ZERO else AABB(Vector3(-0.25, 0, -0.25), Vector3(0.5, 0.2, 0.5))


func _pin() -> void:
	var now: Dictionary = _state()["now"]
	now["pinned"] = true
	_state()["seen_hat"] = true
	_hang_medal()
	var u: Dictionary = _find(fun.crew(), now)
	moves.play([{"u": u, "long": Moves.HOLD_S, "look": fun.lumi(), "nods": [0.15, 0.7, 1.25], "salute": true, "hold": true}])
	Audio.play_at("an_fun_medal" if Audio.has_sound("an_fun_medal") else "ding", _hat_bot.global_position, 1.3, -4.0)
	var said: Array = _cfg["pinned"]
	fun.say(tr(str(said[_rng.randi() % said.size()]["text"])) % str(now["name"]))


# --- What the robots notice --------------------------------------------------------------------

func on_woke(_i: int) -> void:
	_line_up(fun.crew())


func _notice(crew: SphereCrew, dt: float) -> void:
	_calm -= dt
	if _landed:
		_landed = false
		_look_up(crew)
	elif _calm <= 0.0 and not moves.busy():
		if not _pass_wave(crew):
			_meet(crew)


func _start(beats: Array[Dictionary]) -> void:
	if beats.is_empty():
		return
	moves.play(beats)
	_calm = _rng.randf_range(float(_cfg["gesture_gap_s"][0]), float(_cfg["gesture_gap_s"][1]))


## Robots with a body within m of a point that can spare a look, the nearest first.
func _free_near(crew: SphereCrew, at: Vector3, m: float, most: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for u: Dictionary in crew.near_units():
		var bot: SphereBot = u["bot"]
		if bot.working or str(u["mode"]) in ["hello", "passenger"] or is_same(u, crew.rescue):
			continue
		if bot.global_position.distance_to(at) < m:
			out.append(u)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["bot"] as SphereBot).global_position.distance_squared_to(at) < (b["bot"] as SphereBot).global_position.distance_squared_to(at))
	return out.slice(0, most)


## He has just landed: the robots about look up at him, one after the other.
func _look_up(crew: SphereCrew) -> void:
	var beats: Array[Dictionary] = []
	for u: Dictionary in _free_near(crew, fun.lumi().global_position, float(_cfg["look_m"]), 6):
		beats.append({"u": u, "wait": 0.4 + beats.size() * 0.25, "long": 2.0, "look": fun.lumi(), "nods": [0.5], "strength": 0.7})
	_start(beats)


## A base woke: those with nothing to do roll up side by side before the landmark, and all nod down
## the row. Whoever finds work meanwhile goes.
func _line_up(crew: SphereCrew) -> void:
	if crew == null or moves.busy():
		return
	var mark: Vector3 = (fun.landmark(fun.site) as Dictionary).get("pos", fun.pad(fun.site))
	var lumi: Vector3 = fun.lumi().global_position
	var stand: Transform3D = AnvilFun.stand(lumi, mark)
	var beats: Array[Dictionary] = []
	for u: Dictionary in _free_near(crew, lumi, float(_cfg["look_m"]), 5):
		var place: int = beats.size()
		var side: float = (1.5 + (place >> 1) * 1.4) * (-1.0 if place % 2 == 0 else 1.0)
		var to: Vector3 = stand * Vector3(side, 0, -0.8)
		var bot: SphereBot = u["bot"]
		if str(u["mode"]) == "idle" and bot.global_position.distance_to(to) < 9.0:
			bot.go_to_point(crew.surface.ground(to.normalized()))
			u["rescan"] = maxf(float(u["rescan"]), 2.0)
		beats.append({"u": u, "wait": 1.6 + place * 0.3, "long": 1.8, "look": mark + mark.normalized() * 4.0, "nods": [0.6], "salute": true})
	_start(beats)


## Lumi stands still by a robot: it lifts its scoop to him, and the next ones pass it on.
func _pass_wave(crew: SphereCrew) -> bool:
	var lumi: Patch = fun.lumi()
	if lumi._idle_time < 1.5:
		return false
	var row: Array[Dictionary] = _free_near(crew, lumi.global_position, 20.0, 12)
	if row.size() < 3 or (row[0]["bot"] as SphereBot).global_position.distance_to(lumi.global_position) > LUMI_M:
		return false
	var beats: Array[Dictionary] = [{"u": row.pop_front(), "long": 1.5, "look": lumi, "nods": [0.45], "salute": true}]
	while beats.size() < 5 and not row.is_empty():
		var from: SphereBot = beats[-1]["u"]["bot"]
		var next: int = -1
		var next_m: float = 9.0
		for k: int in row.size():
			var m: float = (row[k]["bot"] as SphereBot).global_position.distance_to(from.global_position)
			if m < next_m:
				next = k
				next_m = m
		if next < 0:
			break
		beats.append({"u": row[next], "wait": beats.size() * 0.55, "long": 1.5, "look": from, "nods": [0.45], "salute": true})
		row.remove_at(next)
	if beats.size() < 3:
		return false
	_start(beats)
	return true


## Two robots pass each other close by, going different ways: each looks, and nods.
func _meet(crew: SphereCrew) -> void:
	if crew.swarm == null:
		return
	for u: Dictionary in _free_near(crew, fun.lumi().global_position, 22.0, 6):
		var bot: SphereBot = u["bot"]
		if bot.moving_speed < 0.4:
			continue
		for other: SphereBot in crew.swarm.neighbor_bots(bot, 3.4):
			if other.working or (other.moving_speed > 0.4 and other.heading.dot(bot.heading) > 0.3):
				continue
			for v: Dictionary in crew.near_units():
				if v["bot"] == other and not str(v["mode"]) in ["hello", "passenger"] and not is_same(v, crew.rescue):
					_start([{"u": u, "long": 1.3, "look": other, "nods": [0.25], "strength": 0.8},
						{"u": v, "long": 1.5, "look": bot, "nods": [0.55], "strength": 0.8}])
					return


# --- Dev ---------------------------------------------------------------------------------------

static func looks() -> Dictionary:
	var cfg: Dictionary = AnvilFun.data("awards")
	var why_: String = str(cfg["reasons"][0]["lines"][0]["line"]) + " " + str(cfg["also"][1]["line"])
	var say: Dictionary = {"title": "ROBOT OF THE SHIFT", "name": "Bolt-45", "line": why_, "note": "Bales pressed: 14", "past_title": "BEFORE",
		"past": "Rivet-12\nTin-03\nGizmo-77\nCog-31\nPiston-08\nNib-64\nFuse-19\nTack-50"}
	var long: Dictionary = say.duplicate()  # the longest there is
	long["line"] = str(cfg["reasons"][25]["lines"][0]["line"]) + " " + str(cfg["also"][-1]["line"])
	long["note"] = "Minutes so far: 139"
	var out: Dictionary = {"board": Props.board(true, say), "small": Props.board(false, say), "board_long": Props.board(true, long), "small_long": Props.board(false, long)}
	for type_id: String in ["scoopie", "haulbug", "scrap_cutter", "multibot"]:
		var rv := RobotVisual.new()
		rv.build(type_id, "restored")
		var on: Node3D = rv._head if rv._head != null else rv
		var top: AABB = crown(on)
		var worn := Node3D.new()
		worn.position = Vector3(top.get_center().x, top.end.y - 0.035, top.get_center().z)
		worn.rotation_degrees = Vector3(-4, 0, 5)
		var hat: Node3D = Props.hat(clampf(top.size.x, 0.35, 1.0) * HAT_SHARE)
		worn.add_child(hat)
		worn.add_child(Props.worn_medal(hat.scale.x))
		on.add_child(worn)
		rv.rotation_degrees.y = 180
		var box := Node3D.new()
		box.add_child(rv)
		out[type_id] = box
	return out


## --awards-crew=N: how many robots the base has for it (default 3). --awards-pictures: only two
## pictures, the board with the winner before it and the medal (a slow computer draws few frames).
func play_through(i: int, snap: Callable) -> Array[String]:
	var bad: Array[String] = []
	var tree: SceneTree = get_tree()
	var crew: SphereCrew = fun.crew()
	var lumi: Patch = fun.lumi()
	var things: Interactables = world.get("interactables") as Interactables
	var s: Dictionary = _state()
	if s.has("now"):
		print("[fun] came back: %s, past %d, t %.0f of %.0f, next %s" % [s["now"], (s.get("past", []) as Array).size(), s["t"], s["len"], s.get("next")])
	var home: Hub = world.get("hub") as Hub
	if home != null:
		home.level = maxi(home.level, 2)
	var few: int = int(DevHooks.get_f("awards-crew", 3.0))
	if i == 0 and not s.has("past") and crew.units.size() > few:  # the arrival crew is ten
		var kept: Dictionary = crew.to_dict()
		kept["robots"] = (kept["robots"] as Array).slice(0, few)
		crew.from_dict(kept)
		s.clear()
		await _wait_for(func() -> bool: return s.has("now"), 15.0)
	if i > 0:
		BotBay.mark_built(str(i))
	var hub: int = crew.hubs[i]
	var kinds: Array[String] = ["scoopie", "haulbug", "scrap_cutter"]
	var up: Vector3 = fun.pad(i).normalized()
	while crew.hub_robots(hub).size() < few:
		var n: int = crew.hub_robots(hub).size()
		var out: Vector3 = SphereMath.any_perpendicular(up).rotated(up, n * 2.4)
		crew.spawn(kinds[n % 3], n % 4, hub, hub, "", "", SphereMath.advance(up, out, (9.0 + n * 0.5) / crew.surface.radius)[0])
	for k: int in 120:
		if _board != null:
			break
		await tree.create_timer(0.25).timeout
	if _board == null:
		return ["no board"]
	var from_pad: float = _board_at.origin.distance_to(fun.pad(i))
	print("[fun] board %.0f m from the pad, %d robots, first: %s" % [from_pad, crew.units.size(), sheet().replace("\n", " | ")])
	if DevHooks.has("awards-pictures"):
		return await _pictures(snap)
	var foot: Vector3 = _board_at * Vector3(0, 0, 1.4)
	_stand(lumi, foot, _board_at.origin)
	await tree.create_timer(1.0).timeout
	await _look_from(_board_at * Vector3(0.9, 1.9, 4.6), _board_at * Vector3(0, 1.3, 0), snap, "board")
	_stand(lumi, foot, _board_at.origin)
	things.try_use(lumi.global_position)
	var viewer: DocumentView = world.get("doc_view") as DocumentView
	if not viewer.is_open:
		bad.append("E at the board does not open it (%s)" % things.prompt(lumi.global_position))
	else:
		await snap.call("sheet")
		viewer.close_doc()
	await tree.process_frame
	# He puts up whoever stands nearest.
	var guest: Dictionary = {}
	for u: Dictionary in crew.hub_robots(hub):
		if str(u["name"]) != str(s["now"]["name"]) and u["bot"] != null:
			guest = u
	if guest.is_empty():
		return bad + ["no robot near enough to put up"]
	(guest["bot"] as SphereBot).dir = (_board_at * Vector3(2.2, 0, 2.0)).normalized()
	_stand(lumi, foot, _board_at.origin)
	await _wait_for(func() -> bool: return not _put_up_next().is_empty(), 3.0)
	print("[fun] prompt after reading: ", things.prompt(lumi.global_position))
	things.try_use(lumi.global_position)
	if not s.get("next") is Dictionary:
		bad.append("nobody put up")
	var before: String = str(s["now"]["name"])
	var chosen: String = str((s.get("next", {}) as Dictionary).get("name", ""))
	for u: Dictionary in crew.units:  # work done meanwhile
		for what: String in ["bales", "cells", "hauled", "idle_s", "unstuck"]:
			u["log"][what] = float(u["log"][what]) + _rng.randi() % 9 * (40.0 if what == "idle_s" else 1.0)
	s["t"] = s["len"]
	await _wait_for(func() -> bool: return str(s["now"]["name"]) != before, 20.0)
	print("[fun] next shift: ", sheet().replace("\n", " | "))
	if chosen == "" or str(s["now"]["name"]) != chosen:
		bad.append("the one put up (%s) did not win" % chosen)
	# The hat, the medal.
	await _wait_for(func() -> bool: return is_instance_valid(_hat_bot), 15.0)
	if not is_instance_valid(_hat_bot):
		return bad + ["no hat on the winner"]
	var winner: Dictionary = _find(crew, s["now"])
	for k: int in 12:  # he may be driving: walk after him, as a player would
		if s["now"]["pinned"] or not is_instance_valid(_hat_bot):
			break
		_stand(lumi, _hat_bot.global_position + _hat_bot.heading * 1.7, _hat_bot.global_position)
		await tree.process_frame
		things.try_use(lumi.global_position)
		await tree.create_timer(0.1).timeout
	if not s["now"]["pinned"]:
		bad.append("no medal pinned (%s)" % things.prompt(lumi.global_position))
	await tree.create_timer(0.6).timeout
	if is_instance_valid(_hat_bot):
		var at: Transform3D = AnvilFun.stand(_hat_bot.global_position, _hat_bot.global_position + _hat_bot.heading)
		await _look_from(at * Vector3(1.2, 1.5, 2.6), at * Vector3(0, 0.7, 0), snap, "medal")
	await tree.create_timer(2.2).timeout
	if winner["bot"] != null and (winner["bot"] as SphereBot).speed <= 0.01:
		bad.append("the winner stands still for good")
	crew._demote(winner)
	await tree.create_timer(0.1).timeout
	if winner["bot"] == null:
		crew._promote(winner)
	await _wait_for(func() -> bool: return is_instance_valid(_medal) and _hat_bot == winner["bot"], 15.0)
	if not is_instance_valid(_medal) or _hat_bot != winner["bot"]:
		bad.append("hat and medal lost on the way back into view")
	# Shifts on end: nobody twice in a row, eight kept.
	var ids: Dictionary = {}
	for k: int in 12:
		var was: String = str(s["now"]["name"])
		for u: Dictionary in crew.units:
			for what: String in ["bales", "cells", "hauled", "idle_s", "unstuck"]:
				u["log"][what] = float(u["log"][what]) + _rng.randi() % 9 * (40.0 if what == "idle_s" else 1.0)
		_award(crew, false)
		_begin(crew)
		ids[s["now"]["id"]] = true
		if str(s["now"]["name"]) == was:
			bad.append("%s twice in a row" % was)
	print("[fun] 12 shifts, %d reasons, past %d: %s" % [ids.size(), (s["past"] as Array).size(), sheet().replace("\n", " | ")])
	if (s["past"] as Array).size() != int(_cfg["keep_past"]):
		bad.append("past holds %d" % (s["past"] as Array).size())
	# Sent to another base, and gone from the list.
	winner = _find(crew, s["now"])
	crew.transfer(winner, crew.hubs[(i + 1) % crew.hubs.size()])
	await tree.create_timer(1.0).timeout
	print("[fun] moved: ", sheet().get_slice("\n", 2), " / ", sheet().get_slice("\n", 3))
	if not (_word("moved") % tr(str(fun.base((i + 1) % crew.hubs.size()).get("name", "")))) in sheet():
		bad.append("the sheet does not say where he works now")
	crew.transfer(winner, hub)
	var real: String = str(s["now"]["name"])
	s["now"]["name"] = "Nobody-00"
	await tree.create_timer(1.0).timeout
	if is_instance_valid(_hat_bot) or not _word("gone") in sheet():
		bad.append("a robot that is gone still wears the hat")
	s["now"]["name"] = real
	# What they notice.
	var near: Array[Dictionary] = _free_near(crew, lumi.global_position, 60.0, 4)
	for k: int in near.size():
		(near[k]["bot"] as SphereBot).dir = (AnvilFun.stand(lumi.global_position, fun.pad(i)) * Vector3(k * 1.8 - 2.7, 0, 3.0)).normalized()
	moves.clear()
	_look_up(crew)
	var looked: bool = moves.busy()
	await tree.create_timer(1.2).timeout
	await snap.call("look_up")
	await tree.create_timer(2.5).timeout
	_line_up(crew)
	looked = looked and moves.busy()
	await tree.create_timer(5.0).timeout
	print("[fun] gestures: %d free robots near, played %s, over %s" % [near.size(), looked, not moves.busy()])
	if not near.is_empty() and not looked:
		bad.append("nobody looked up")
	for u: Dictionary in crew.near_units():
		if (u["bot"] as SphereBot).speed <= 0.01:
			bad.append("%s has no speed left" % u["name"])
	return bad


func _pictures(snap: Callable) -> Array[String]:
	var crew: SphereCrew = fun.crew()
	var winner: Dictionary = _find(crew, _state()["now"])
	if winner.is_empty() or winner["bot"] == null:
		return ["the winner is not near"]
	crew.process_mode = Node.PROCESS_MODE_DISABLED  # he holds still for it
	var bot: SphereBot = winner["bot"]
	bot.dir = (_board_at * Vector3(2.0, 0, 2.2)).normalized()
	bot.heading = SphereMath.tangent_dir(_board_at.basis * Vector3(-0.1, 0, 1), bot.dir)
	bot._apply_transform(0.0)
	_dress(crew)
	if _hat_bot != bot:
		return ["no hat on the winner"]
	_stand(fun.lumi(), _board_at * Vector3(-0.4, 0, 2.0), _board_at.origin)
	await _look_from(_board_at * Vector3(1.8, 2.0, 6.6), _board_at * Vector3(0.5, 1.2, 0), snap, "board")
	_pin()
	var at: Transform3D = AnvilFun.stand(bot.global_position, bot.global_position + bot.heading)
	await _look_from(at * Vector3(-0.7, 1.4, 2.3), at * Vector3(0, 0.7, 0), snap, "medal")
	crew.process_mode = Node.PROCESS_MODE_INHERIT
	return []


func _stand(lumi: Patch, at: Vector3, facing: Vector3) -> void:
	var ground: Vector3 = fun.crew().surface.ground(at.normalized())
	lumi.global_transform = AnvilFun.stand(ground, ground * 2.0 - facing) if ground.distance_to(facing) > 0.2 else lumi.global_transform
	lumi.global_position = ground + ground.normalized() * 0.3


func _wait_for(done: Callable, most_s: float) -> void:
	var left: float = most_s
	while left > 0.0 and not done.call():
		await get_tree().create_timer(0.2).timeout
		left -= 0.2


func _look_from(at: Vector3, to: Vector3, snap: Callable, name_: String) -> void:
	var was: Camera3D = get_viewport().get_camera_3d()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45.0
	cam.look_at_from_position(at, to, at.normalized())
	cam.make_current()
	await snap.call(name_)
	if is_instance_valid(was):
		was.make_current()
	cam.queue_free()
