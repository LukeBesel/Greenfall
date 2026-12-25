extends "res://planet/planets/tidewell/fun_part.gd"
## The islands' favours: after the story an island now and then asks for something small over the
## harbour radio, and every island that has one keeps a note on a board near its pad. At most one is
## open; reading another board's note opens that one instead (what was begun is kept). Each is asked
## once and may be left for ever. A finished one leaves something behind on its island for good.
##
## The plays: fun_favours_<id>.gd (extends fun_favours_play.gd). Numbers: fun_favours.json; words:
## fun_favours_words.gd; looks: fun_favours_props.gd, fun_favours_props_b.gd.
## Saved in mine(): {"open": id, "clock": s to the next one asked, "idle": s since the open one was
## touched, "asked": [id..], "thank": id, "favs": {id: {"done", "at": [x, y, z], ..the play's own}},
## "boards": {site: [x, y, z]}}.
## Dev: --tw-favour=ID,ID plays only those in the demo; --tw-fun-half leaves each half way, passes the
## state through JSON as a save does, and comes back.

const Words := preload("res://planet/planets/tidewell/fun_favours_words.gd")
const Props := preload("res://planet/planets/tidewell/fun_favours_props.gd")
const Play := preload("res://planet/planets/tidewell/fun_favours_play.gd")
const PATH: String = "res://planet/planets/tidewell/fun_favours.json"
## In the order they are asked.
const ORDER: Array[String] = ["bottles", "crab", "seamark", "sign", "pipe", "lantern", "terns", "phone"]
const CLEAR_M: float = 5.0  # from other surprises, jobs and outposts

var cfg: Dictionary = {}
var _play: Play
var _board: Node3D
var _pennant: Node3D
var _here: String = ""       # the favour of the island Lumi is on, once it is dressed
var _busy: bool = false
var _stay: float = 0.0


func _init() -> void:
	cfg = JSON.parse_string(FileAccess.get_file_as_string(PATH))


# --- State ----------------------------------------------------------------------------------------

func state_of(fav: String) -> Dictionary:
	var m: Dictionary = mine()
	if not m.get("favs") is Dictionary:
		m["favs"] = {}
	if not m["favs"].get(fav) is Dictionary:
		m["favs"][fav] = {}
	return m["favs"][fav]


func open_one() -> String:
	return str(mine().get("open", ""))


func is_done(fav: String) -> bool:
	return bool(state_of(fav).get("done", false))


func site_of(fav: String) -> int:
	return int(cfg["plays"][fav]["site"])


func at_site(site: int) -> String:
	for fav: String in ORDER:
		if site_of(fav) == site and ResourceLoader.exists(_script_of(fav)):
			return fav
	return ""


func _script_of(fav: String) -> String:
	return Fun.DIR + "fun_favours_%s.gd" % fav


## The player has done something about the open favour.
func touch() -> void:
	mine()["idle"] = 0.0


# --- Coming and going --------------------------------------------------------------------------------

func came(_site: int) -> void:
	_stay = 0.0


func left(_site: int) -> void:
	_clear()


func _clear() -> void:
	for n: Variant in [_board, _pennant, _play]:  # one of them may be gone already
		if is_instance_valid(n):
			(n as Node).queue_free()
	_board = null
	_pennant = null
	_play = null
	_here = ""


func poll(dt: float) -> void:
	if _busy or not Fun.story_told():
		return
	var site: int = fun.site()
	_stay += dt
	if _here == "" and site > 0 and at_site(site) != "" and fun.awake(site) and fun.purpose.sm.prefab(site) != null:
		_dress(site)
		return
	if is_instance_valid(_play):
		_play.poll(dt)
	_radio(dt)


## Puts up the board, and the favour itself when it is open or done.
func _dress(site: int) -> void:
	_busy = true
	var fav: String = at_site(site)
	var p: Vector3 = await _place_of_board(site)
	if fun.site() == site and p != Vector3.ZERO:
		_board = Node3D.new()
		_board.name = "Board"
		add_child(_board)
		_board.global_transform = Play.facing(p, fun.pad(site))
		fun.make_room(p, 2.5)
		_dress_board(fav)
		var use: Interactables = fun.world.get("interactables") as Interactables
		use.mark_build(use.register(_board, 2.4, func() -> String: return "E   " + (tr("read the note") if not is_done(fav) else tr("look at the drawing")), _read.bind(fav), func() -> bool: return not fun.aboard()), true)
		await get_tree().process_frame
		if fun.site() == site and (open_one() == fav or is_done(fav)):
			await _put_up(fav)
	if fun.site() == site:
		_here = fav
	else:
		_clear()  # flown on meanwhile
	_busy = false


func _dress_board(fav: String) -> void:
	for old: Node in _board.get_children():
		old.queue_free()
	_board.add_child(Props.note_board("thanks" if is_done(fav) else "note"))


func _put_up(fav: String) -> void:
	var site: int = site_of(fav)
	var c: Dictionary = cfg["plays"][fav]
	var p: Vector3 = await _place(state_of(fav), "at", site, float(c["near"]), float(c["far"]), float(c["room"]))
	if fun.site() != site or p == Vector3.ZERO:
		if p == Vector3.ZERO:
			push_warning("[tw-favours] no room for '%s'" % fav)
		return
	fun.make_room(p, float(c["room"]) + 1.0)
	_play = (load(_script_of(fav)) as GDScript).new()
	_play.name = fav.to_pascal_case()
	_play.host = self
	_play.fun = fun
	_play.id = fav
	_play.site = site
	_play.cfg = c
	_play.at = p
	_play.lumi = fun.lumi
	add_child(_play)
	await _play.lay_out()
	if fun.site() == site and not is_done(fav):
		_raise_pennant(p, float(c["room"]))


## The pennant stands behind the place, seen from the pad.
func _raise_pennant(p: Vector3, room: float) -> void:
	var xf: Transform3D = Play.facing(p, fun.pad(fun.site()))
	var q: Vector3 = fun.field.terrain.ground((xf * Vector3(room * 0.55, 0, -room * 0.75)).normalized())
	_pennant = Props.pennant()
	add_child(_pennant)
	_pennant.global_transform = Play.facing(q, fun.pad(fun.site()))


# --- Asking and thanking ------------------------------------------------------------------------------

func _radio(dt: float) -> void:
	var m: Dictionary = mine()
	if str(m.get("thank", "")) != "":
		if fun.may_speak():
			_say(Words.of(str(m["thank"]))["thanks"])
			m["thank"] = ""
		return
	if open_one() != "":
		m["idle"] = float(m.get("idle", 0.0)) + dt
		if float(m["idle"]) > float(cfg["quiet_s"]) and fun.site() != site_of(open_one()):
			m["open"] = ""  # nobody minds: its board still has the note
			m["clock"] = float(cfg["gap_s"])
		return
	m["clock"] = float(m.get("clock", cfg["first_s"])) - dt
	if float(m["clock"]) > 0.0 or _stay < float(cfg["settle_s"]) or fun.site() < 0 or not fun.may_speak():
		return
	var fav: String = _next()
	if fav == "":
		return
	(m["asked"] as Array).append(fav)
	_say(Words.of(fav)["ask"])
	_open(fav)


## The next to be asked: this island's own before the others. Each once.
func _next() -> String:
	var m: Dictionary = mine()
	if not m.get("asked") is Array:
		m["asked"] = []
	var free: Array[String] = []
	for fav: String in ORDER:
		if not is_done(fav) and not (m["asked"] as Array).has(fav) and fun.awake(site_of(fav)) and ResourceLoader.exists(_script_of(fav)):
			free.append(fav)
	for fav: String in free:
		if site_of(fav) == fun.site():
			return fav
	return free[0] if not free.is_empty() else ""


func _say(lines: Array) -> void:
	var out: Array[String] = []
	out.assign(lines)
	fun.radio(out)


func _open(fav: String) -> void:
	if open_one() == fav or is_done(fav):
		return
	var m: Dictionary = mine()
	m["open"] = fav
	m["idle"] = 0.0
	if fun.site() == site_of(fav) and _play == null and not _busy:
		_busy = true
		await _put_up(fav)
		if fun.site() != site_of(fav):
			_clear()
		_busy = false


func _read(fav: String) -> void:
	var w: Dictionary = Words.of(fav)
	if is_done(fav):
		fun.page(tr("A   D R A W I N G"), str(w["title"]), tr("A small robot with very long arms, in ink and boat paint. Under it, in careful letters: thank you."), "letter")
		return
	fun.page(tr("A   F A V O U R"), str(w["title"]), str(w["body"]), "letter")
	if not mine().get("asked") is Array:
		mine()["asked"] = []
	if not (mine()["asked"] as Array).has(fav):
		(mine()["asked"] as Array).append(fav)  # read here: the radio need not ask
	_open(fav)


## The open favour is done. gift_at: where the thank-you is shown.
func finish(fav: String, gift_at: Vector3) -> void:
	if is_done(fav):
		return
	var m: Dictionary = mine()
	state_of(fav)["done"] = true
	m["open"] = ""
	m["clock"] = float(cfg["gap_s"])
	m["thank"] = fav
	fun.gift(gift_at, float(cfg["plays"][fav]["gift_s"]), int(cfg["plays"][fav]["parts"]))
	fun.spoke(5.0)
	if is_instance_valid(_board):
		_dress_board(fav)
	if is_instance_valid(_pennant):
		var down: Tween = _pennant.create_tween()
		down.tween_property(_pennant, "global_position", _pennant.global_position - _pennant.global_basis.y * 5.4, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		down.tween_callback(_pennant.queue_free)


# --- Places --------------------------------------------------------------------------------------------

func _place_of_board(site: int) -> Vector3:
	var m: Dictionary = mine()
	if not m.get("boards") is Dictionary:
		m["boards"] = {}
	var b: Dictionary = cfg["board"]
	return await _place(m["boards"], str(site), site, float(b["near"]), float(b["far"]), float(b["room"]))


## The saved place under `key`, or a new one: level open ground with `room` metres free round it, as
## near the pad as there is some. ZERO when the island has none.
func _place(store: Dictionary, key: String, site: int, near: float, far: float, room: float) -> Vector3:
	if store.get(key) is Array:
		return Vector3(store[key][0], store[key][1], store[key][2])
	var p: Vector3 = await spot(site, fun.pad(site), near, far, room, [])
	if p != Vector3.ZERO:
		store[key] = [p.x, p.y, p.z]
	return p


## Level open ground on an island between near and far metres from a point, nearest first, clear of
## everything else that stands or will stand there and of `avoid` (points).
func spot(site: int, from: Vector3, near: float, far: float, room: float, avoid: Array) -> Vector3:
	var field: SphereField = fun.field
	var cells: SphereCells = fun.purpose.sm.cells
	var reach: TargetReach = TargetReach.for_world(fun.world, true)
	var taken: Array[Vector3] = _taken(site)
	taken.append_array(avoid)
	var open: Array[Array] = []
	for c: int in fun.purpose.sm.regions[site]:
		if cells.state[c] == 5 or field.is_water(c) or cells.has_flag(c, SphereCells.F_HUB) or field.hex_hub[c] != 0:
			continue
		var d: float = field.hex_center(c).distance_to(from)
		if d >= near and d <= far:
			open.append([d, c])
	open.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var tries: int = 0
	for go: Array in [[0.35, true], [0.8, true], [0.35, false], [0.8, false]]:  # rather no heap there
		var rough: float = go[0]
		for e: Array in open:
			var p: Vector3 = field.terrain.ground(field.hex_center(int(e[1])).normalized())
			if taken.any(func(o: Vector3) -> bool: return o.distance_to(p) < room + CLEAR_M) or (go[1] and heap(p, room + 0.8)) or not _level(p, room, rough, reach):
				continue
			tries += 1
			if tries % 2 == 0:
				await get_tree().process_frame  # each reach test floods the ground round it
				if fun.site() != site:
					return Vector3.ZERO
			if reach.reach(p) == "":
				return p
	return Vector3.ZERO


## What nobody may build on: this part's and the others' places, the island's jobs and outposts.
func _taken(site: int) -> Array[Vector3]:
	var out: Array[Vector3] = [fun.pad(site)]
	var add := func(v: Variant) -> void:
		if v is Array and (v as Array).size() >= 3:
			out.append(Vector3(v[0], v[1], v[2]))
	for list: Variant in (Fun.state("spots") as Dictionary).values():
		for v: Variant in list:
			add.call(v)
	for v: Variant in (mine().get("boards", {}) as Dictionary).values():
		add.call(v)
	for fav: Variant in (mine().get("favs", {}) as Dictionary).values():
		add.call((fav as Dictionary).get("at"))
	for step: Dictionary in HubPlan.chain(Fun.PLANET, site):
		if step["do"] == "job":
			for v: Variant in HubPlan.job_peek(site, str(step["id"])).get("spots", []):
				add.call(v)
	var posts: Outposts = fun.world.get("outposts") as Outposts
	if posts != null and posts.hub_index == site:
		for s: Dictionary in posts.spots:
			out.append(fun.field.hex_center(int(s["hex"])))
	return out


## Whether a heap of junk reaches to within r metres. fun.make_room() takes only the mound away:
## what lay on it stays there, so a thing is better put where no heap is.
func heap(p: Vector3, r: float) -> bool:
	var field: SphereField = fun.field
	for c: int in field.grid.cells_within(p.normalized(), r + field.hex_size + 3.0):
		var piles: Array = field.hex_piles[c]
		if piles.is_empty():
			continue
		var full: bool = false
		for pid: int in field.pieces_in(c):
			if field.piece_alive[pid] == 1:
				full = true
				break
		if not full:
			continue
		for pile: Vector4 in piles:
			if field.pile_transform(c, pile).origin.distance_to(p) < r + pile.z:
				return true
	return false


func _level(p: Vector3, room: float, rough: float, reach: TargetReach) -> bool:
	var frame: Basis = SphereGrid.frame(p.normalized())
	for ring: float in [0.5, 1.0]:
		for k: int in 8:
			var a: float = TAU * k / 8.0
			var dir: Vector3 = (p + (frame.x * cos(a) + frame.z * sin(a)) * room * ring).normalized()
			var c: int = fun.field.grid.cell_at_exact(dir)
			if fun.field.is_water(c) or fun.field.hex_hub[c] != 0 or absf(fun.field.terrain.ground(dir).length() - p.length()) > rough * ring or not reach.is_free(dir):
				return false
	return reach.is_free(p.normalized())


# --- For tools/tw_fun_preview.gd -------------------------------------------------------------------------

func demo(p: Node) -> void:
	var only: String = DevHooks.get_s("tw-favour", "")
	if DevHooks.has("tw-fun-resume"):
		await _demo_resume(p)
		return
	await p.call("awake_all")
	p.call("story_told")
	mine()["clock"] = 0.0 if only == "" else 9999.0
	p.call("say", "nothing is open before anybody asks", open_one() == "")
	if only == "":  # the message line first has to get through waking eleven islands at once
		var asked: bool = await p.call("until", func() -> bool: return open_one() != "", 300.0)
		p.call("say", "the radio asks for one by itself: %s" % open_one(), asked and open_one() == ORDER[0])
	for fav: String in ORDER:
		if (only != "" and not fav in only.split(",")) or at_site(site_of(fav)) != fav:
			continue
		if not await p.call("fly", site_of(fav)):
			continue
		var there: bool = await p.call("until", func() -> bool: return _here == fav, 60.0)
		p.call("say", "%s: a board stands there" % fav, there and is_instance_valid(_board))
		if not there:
			continue
		await p.call("stand_at", _board.global_position, 1.9)
		p.call("say", "%s: '%s'" % [fav, p.call("prompt")], str(p.call("prompt")) != "")
		await p.call("pic", fav + "_board")
		await p.call("press")
		p.call("say", "%s: reading its note opens it" % fav, open_one() == fav)
		await p.call("pic", fav + "_note")
		await _close_page(p)
		await p.call("until", func() -> bool: return is_instance_valid(_play) and _play.id == fav and not _busy, 40.0)
		p.call("say", "%s: it stands there, %.0f m from the pad" % [fav, _play.at.distance_to(fun.pad(fun.site())) if is_instance_valid(_play) else -1.0], is_instance_valid(_play))
		if not is_instance_valid(_play):
			continue
		if DevHooks.has("tw-fun-half"):
			await _play.half(p)
			left(site_of(fav))
			GameState.flags[Fun.STATE] = JSON.parse_string(JSON.stringify(GameState.flags[Fun.STATE]))
			await p.call("until", func() -> bool: return _here == fav and is_instance_valid(_play) and not _busy, 40.0)
			await p.call("seconds", 0.5)
			p.call("say", "%s: left half way, it goes on where it was" % fav, is_instance_valid(_play) and _play.half_ok() and open_one() == fav)
			continue
		await _play.demo(p)
		p.call("say", "%s: done, nothing open" % fav, is_done(fav) and open_one() == "")
	mine()["thank"] = ""
	if DevHooks.has("tw-fun-save"):
		p.call("save_and_quit")


func _close_page(p: Node) -> void:
	var viewer: DocumentView = fun.world.get("doc_view") as DocumentView
	if viewer != null and viewer.is_open:
		viewer.close_doc()
	StoryScene.set_input(fun.world, true)
	await p.call("seconds", 0.8)


func _demo_resume(p: Node) -> void:
	for fav: String in ORDER:
		if not is_done(fav):
			continue
		p.call("say", "%s is still done after a load" % fav, true)
		if await p.call("fly", site_of(fav)):
			await p.call("until", func() -> bool: return _here == fav, 60.0)
			p.call("say", "%s: what it left still stands" % fav, is_instance_valid(_play) and _play.get_child_count() > 0)
			if is_instance_valid(_play):
				await p.call("stand_at", _play.at, 6.5)
				await p.call("pic", fav + "_after_load")
	p.call("say", "something was done before the load", ORDER.any(is_done))
