extends "res://planet/planets/tidewell/fun_part.gd"
## The islands' favours: after the story an island now and then asks for something small over the
## harbour radio, and each of the eight keeps a note on a board near its pad. Whoever reads the note, or
## hears the radio, finds the thing itself by an orange pennant. It stays there until it is done, however
## often Lumi flies away; none has a clock, none can be lost, each may be left for ever. A finished one
## leaves something behind on its island for good.
##
## The radio asks for one at a time: the one it asked for last (or he touched last) is the open one, and
## the next is only asked when that one is done or has been let be for a good while.
##
## The plays: fun_favours_<id>.gd (extends fun_favours_play.gd). Numbers: fun_favours.json; words:
## fun_favours_words.gd; looks: fun_favours_props.gd, fun_favours_props_b.gd.
## Saved in mine(): {"open": id, "clock": s to the next one asked, "idle": s since the open one was
## touched, "asked": [id..], "thanks": [id..] still to be said, "boards": {site: [x, y, z]},
## "favs": {id: {"read", "begun", "done", "paid": {"salt", "parts"}, "at": [x, y, z], ..the play's own}}}.
##
## Lumi can be gone at any second, also while a thing is being put up. Whatever waits compares _visit
## first, and a play that is freed never comes back from its lay_out(): left() alone frees the way.
## Dev: --tw-favour=ID,ID plays only those in the demo.

const IN_THE_GAME: bool = true
const Words := preload("res://planet/planets/tidewell/fun_favours_words.gd")
const Props := preload("res://planet/planets/tidewell/fun_favours_props.gd")
const Play := preload("res://planet/planets/tidewell/fun_favours_play.gd")
const PATH: String = "res://planet/planets/tidewell/fun_favours.json"
## In the order they are asked.
const ORDER: Array[String] = ["bottles", "crab", "seamark", "sign", "pipe", "lantern", "terns", "phone"]
## The looks for a place, one after the other: [how rough the ground may be, off the heaps, off the
## trees, metres clear of other things, also beside the middle of a hex].
const PASSES: Array = [[0.35, true, true, 5.0, false], [0.8, true, true, 5.0, false], [0.35, false, true, 5.0, true],
	[0.8, false, true, 4.0, true], [0.8, false, false, 3.0, true], [1.4, false, false, 2.0, true]]
const LOOK_US: int = 2500           # of each frame, for looking
const LOOK_AGAIN_S: float = 20.0    # without a place: how long until the next look (Lumi has walked on by then)
const SETTLE_S: float = 3.0         # the island lays out its own things first; new places keep clear of them
const SETTLE_MAX_S: float = 12.0
const BOARD_M: float = 2.4

var cfg: Dictionary = {}
var _play: Play
var _board: Node3D
var _pennant: Node3D
var _visit: int = 0          # counts comings and goings
var _busy: bool = false      # a board or a favour is being put up
var _stay: float = 0.0
var _no_board: float = 0.0   # seconds until it looks for a place again
var _no_room: float = 0.0
var _bad: Array[Vector3] = []  # places that were too small after all
var _bare: Array[Array] = []   # [place, metres]: nothing grows there
var _ways: TargetReach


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


func _list(key: String) -> Array:
	if not mine().get(key) is Array:
		mine()[key] = []
	return mine()[key]


func open_one() -> String:
	return str(mine().get("open", ""))


func is_done(fav: String) -> bool:
	return bool(state_of(fav).get("done", false))


## Asked for or done: the thing itself stands on its island.
func is_there(fav: String) -> bool:
	return is_done(fav) or bool(state_of(fav).get("begun", false))


func site_of(fav: String) -> int:
	return int(cfg["plays"][fav]["site"])


## The favour of an island, "" when it has none.
func at_site(site: int) -> String:
	for fav: String in ORDER:
		if site_of(fav) == site:
			return fav
	return ""


## The player has done something about this one.
func touch(fav: String) -> void:
	if is_done(fav):
		return
	mine()["open"] = fav
	mine()["idle"] = 0.0


# --- Coming and going --------------------------------------------------------------------------------

func came(_site: int) -> void:
	_visit += 1
	_stay = 0.0
	_no_board = 0.0
	_no_room = 0.0


func left(_site: int) -> void:
	_visit += 1
	_busy = false
	for n: Variant in [_board, _pennant, _play]:  # one of them may be gone already
		if is_instance_valid(n):
			(n as Node).queue_free()
	_board = null
	_pennant = null
	_play = null
	_ways = null
	_bare.clear()
	_bad.clear()


func on_now() -> bool:
	return _play != null and _play.stands and _play.moment()


func poll(dt: float) -> void:
	if not Fun.story_told():
		return
	_stay += dt
	_no_board = maxf(_no_board - dt, 0.0)
	_no_room = maxf(_no_room - dt, 0.0)
	if _busy:
		return
	var site: int = fun.site()
	var fav: String = at_site(site)
	if fav != "" and fun.awake(site) and fun.purpose.sm.prefab(site) != null and (_has_places(fav) or _settled(site)):
		if _board == null and _no_board <= 0.0:
			_put_board(fav)
			return
		if _play == null and is_there(fav) and _no_room <= 0.0:
			_put_up(fav)
			return
	if _play != null:
		_play.poll(dt)
	_radio(dt)


## Not in a race, at a wheel or in a film with a fridge on his head. (Nothing is polled during a race.)
func _process(_delta: float) -> void:
	if _play != null and _play.carries() and elsewhere():
		_play.put_away()


## A race, a wheel or a film has him: what waits for him to come near or stand still does not count it.
func elsewhere() -> bool:
	return fun.aboard() or fun.lumi.cine_hold or Races.running(fun.world) or StoryScene.busy(fun.world)


func _has_places(fav: String) -> bool:
	return mine().get("boards") is Dictionary and mine()["boards"].has(str(site_of(fav))) and (not is_there(fav) or state_of(fav).has("at"))


func _settled(site: int) -> bool:
	var posts: Outposts = fun.world.get("outposts") as Outposts
	return _stay > SETTLE_S and (posts == null or posts.hub_index == site or _stay > SETTLE_MAX_S)


func _put_board(fav: String) -> void:
	_busy = true
	var visit: int = _visit
	var site: int = site_of(fav)
	var b: Dictionary = cfg["board"]
	if not mine().get("boards") is Dictionary:
		mine()["boards"] = {}
	var p: Vector3 = await _place(mine()["boards"], str(site), site, float(b["near"]), float(b["far"]), float(b["room"]))
	if visit != _visit:
		return  # flown on meanwhile; left() has cleared up
	_busy = false
	if p == Vector3.ZERO:
		_no_board = LOOK_AGAIN_S
		print("[tw-favours] no place for the board of '%s' yet" % fav)
		return
	fun.make_room(p, 2.5)
	keep_bare(p, 1.6)
	_board = Node3D.new()
	_board.name = "Board"
	add_child(_board)
	_board.global_transform = Play.facing(p, fun.pad(site))
	_dress_board(fav)
	fun.usable(_board, BOARD_M, func() -> String: return tr("look at the drawing") if is_done(fav) else tr("read the note"), _read.bind(fav),
		func() -> bool: return not elsewhere(), func() -> bool: return not bool(state_of(fav).get("read", false)))


func _dress_board(fav: String) -> void:
	for old: Node in _board.get_children():
		old.queue_free()
	_board.add_child(Props.note_board("thanks" if is_done(fav) else "note"))


func _put_up(fav: String) -> void:
	_busy = true
	var visit: int = _visit
	var site: int = site_of(fav)
	var c: Dictionary = cfg["plays"][fav]
	var room: float = float(c["room"])
	var play: Play = (load(Fun.DIR + "fun_favours_%s.gd" % fav) as GDScript).new()
	if _saved(state_of(fav).get("at")) == Vector3.ZERO:
		_forget_place(fav, play)  # none yet, or a globe built anew: other hexes
	var p: Vector3 = await _place(state_of(fav), "at", site, float(c["near"]), float(c["far"]), room)
	if visit != _visit:
		play.free()
		return
	if p == Vector3.ZERO:
		play.free()
		_busy = false
		_no_room = LOOK_AGAIN_S
		print("[tw-favours] no room for '%s' yet" % fav)
		return
	fun.make_room(p, room + 1.0)
	keep_bare(p, room)
	play.name = fav.to_pascal_case()
	play.host = self
	play.fun = fun
	play.id = fav
	play.site = site
	play.cfg = c
	play.at = p
	play.lumi = fun.lumi
	_play = play
	add_child(play)
	await play.lay_out()
	if visit != _visit:
		return
	_busy = false
	if not play.has_room():
		_bad.append(p)
		_forget_place(fav, play)
		play.queue_free()
		_play = null
		_no_room = 0.4 if fav == "terns" and _bad.size() < 6 else LOOK_AGAIN_S
		print("[tw-favours] '%s' does not fit there" % fav)
		return
	play.stands = true
	if not is_done(fav):
		_raise_pennant(p, room)


func _forget_place(fav: String, play: Play) -> void:
	state_of(fav).erase("at")
	for key: String in play.place_keys():
		state_of(fav).erase(key)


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
	var thanks: Array = _list("thanks")
	if not thanks.is_empty():
		if fun.may_speak():
			fun.radio([Words.of(str(thanks.pop_front()))["thanks"]])
		return
	if open_one() != "":
		m["idle"] = float(m.get("idle", 0.0)) + dt
		if float(m["idle"]) > float(cfg["quiet_s"]) and fun.site() != site_of(open_one()):
			m["open"] = ""  # nobody minds: it stands there as he left it
			m["clock"] = float(cfg["gap_s"])
		return
	m["clock"] = float(m.get("clock", cfg["first_s"])) - dt
	if float(m["clock"]) > 0.0 or _stay < float(cfg["settle_s"]) or fun.site() < 0 or not fun.may_speak():
		return
	var fav: String = _next()
	if fav == "":
		return
	fun.radio([str(Words.of(fav)["ask"]) % HubPlan.hub_name(Fun.PLANET, site_of(fav)), tr("Look for the orange pennant. There’s a note by the landing pad.")])
	_open(fav)


## The next to be asked: this island's own before the others. Each once, and none he knows of already.
func _next() -> String:
	var free: Array[String] = []
	for fav: String in ORDER:
		if not is_there(fav) and not fav in _list("asked") and fun.awake(site_of(fav)):
			free.append(fav)
	for fav: String in free:
		if site_of(fav) == fun.site():
			return fav
	return free[0] if not free.is_empty() else ""


## From now on it stands on its island. poll() puts it up when Lumi is there.
func _open(fav: String) -> void:
	if not Fun.story_told() or is_done(fav):
		return
	if not fav in _list("asked"):
		_list("asked").append(fav)
	state_of(fav)["begun"] = true
	touch(fav)


func _read(fav: String) -> void:
	var w: Dictionary = Words.of(fav)
	if is_done(fav):
		fun.page(tr("A DRAWING"), str(w["title"]), _drawing(fav), "drawing")
		return
	state_of(fav)["read"] = true
	_open(fav)
	fun.page(tr("A FAVOUR"), str(w["title"]), str(w["body"]))


## Keep old drawings as they were. Reopening a board must never price a past favour at today's rate.
func _drawing(fav: String) -> String:
	var drawing: String = tr("A small robot with very long arms, in ink and boat paint. Under it, in careful letters, a thank you.")
	var paid: Variant = state_of(fav).get("paid")
	if not paid is Dictionary:
		return drawing
	var salt: Variant = paid.get("salt")
	var parts: Variant = paid.get("parts")
	if not (salt is float or salt is int) or not (parts is float or parts is int):
		return drawing
	if not is_finite(float(salt)) or float(salt) <= 0.0 or not is_finite(float(parts)) or float(parts) < 0.0:
		return drawing
	var line: String = tr("Paid") + "  " + L10nFmt.amount("cubes", float(salt), true, Fun.PLANET, true)
	if float(parts) > 0.0:
		line += "  " + L10nFmt.reward("parts", int(parts))
	return drawing + "\n\n" + line


## A favour is done: paid here and nowhere else, once. gift_at: where the thank-you is shown.
func finish(fav: String, gift_at: Vector3) -> void:
	if not Fun.story_told() or not is_there(fav) or is_done(fav):
		return
	var m: Dictionary = mine()
	state_of(fav)["done"] = true
	if open_one() == fav:
		m["open"] = ""
	m["clock"] = float(cfg["gap_s"])
	_list("thanks").append(fav)
	var income_s: float = float(cfg["plays"][fav]["gift_s"])
	var parts_n: int = int(cfg["plays"][fav]["parts"])
	# gift() returns nothing. Take its exact quote on the same tick, before any wallet listener runs.
	state_of(fav)["paid"] = {"salt": WorldEvents.progress_cubes(income_s), "parts": parts_n}
	fun.gift(gift_at, income_s, parts_n)
	fun.spoke(5.0)
	if is_instance_valid(_board):
		_dress_board(fav)
	if is_instance_valid(_pennant):
		lower(_pennant)
	_pennant = null


## A pennant goes down into the ground and is gone.
static func lower(flag: Node3D) -> void:
	var down: Tween = flag.create_tween()
	down.tween_property(flag, "global_position", flag.global_position - flag.global_basis.y * 5.4, 2.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	down.tween_callback(flag.queue_free)


# --- Places --------------------------------------------------------------------------------------------

## A place read from the save, ZERO when there is none or the globe is not the one it was chosen on.
func _saved(v: Variant) -> Vector3:
	if not v is Array or (v as Array).size() < 3:
		return Vector3.ZERO
	var p := Vector3(float(v[0]), float(v[1]), float(v[2]))
	var c: int = fun.field.hex_at_exact(p)
	return p if c >= 0 and not fun.field.is_water(c) and fun.field.hex_center(c).distance_to(p) < fun.field.hex_size * 1.5 else Vector3.ZERO


## The saved place under `key`, or a new one: level open ground with `room` metres free round it, as
## near the pad as there is some. ZERO when the island has none now.
func _place(store: Dictionary, key: String, site: int, near: float, far: float, room: float) -> Vector3:
	var p: Vector3 = _saved(store.get(key))
	if p != Vector3.ZERO:
		return p
	var visit: int = _visit
	p = await spot(site, fun.pad(site), near, far, room, _bad)
	# Old pads can reserve the inner 60 m. At Tern Rocks the water,
	# roosts and chicks can take the entire remaining 15 m of the shore.
	# Try the outer slopes only after exhausting the ordinary search.
	var fav: String = at_site(site)
	if p == Vector3.ZERO and visit == _visit and fav != "":
		var outer: float = float(cfg["plays"][fav].get("outer_m", far))
		if outer > far:
			p = await spot(site, fun.pad(site), far, outer, room, _bad)
	if p != Vector3.ZERO and visit == _visit:
		store[key] = [p.x, p.y, p.z]
	return p


## Level open ground on an island between near and far metres from a point, nearest first, clear of
## everything else that stands or will stand there and of `avoid` (points). ZERO: none, or he has left.
func spot(site: int, from: Vector3, near: float, far: float, room: float, avoid: Array) -> Vector3:
	var visit: int = _visit
	var field: SphereField = fun.field
	var cells: SphereCells = fun.purpose.sm.cells
	var reach: TargetReach = TargetReach.for_world(fun.world, true)
	var taken: Array[Vector3] = taken_on(site)
	taken.append_array(avoid)
	var open: Array[Array] = []
	for c: int in fun.purpose.sm.regions[site]:
		if cells.state[c] == 5 or field.is_water(c) or cells.has_flag(c, SphereCells.F_HUB) or field.hex_hub[c] != 0:
			continue
		var d: float = field.hex_center(c).distance_to(from)
		if d >= near and d <= far:
			open.append([d, c])
	open.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var t0: int = Time.get_ticks_usec()
	for go: Array in PASSES:
		for e: Array in open:
			for p: Vector3 in _points(int(e[1]), bool(go[4])):
				if Time.get_ticks_usec() - t0 > LOOK_US:
					await StoryScene.frame(self)
					if visit != _visit:
						return Vector3.ZERO
					t0 = Time.get_ticks_usec()
				if taken.any(func(o: Vector3) -> bool: return o.distance_to(p) < room + float(go[3])) or (go[1] and heap(p, room + 0.8)) or (go[2] and _trees(p, room)):
					continue
				if _level(p, room, float(go[0]), reach) and reach.reach(p) == "":
					return p
	return Vector3.ZERO


## The middle of a hex, and round it when `more`.
func _points(c: int, more: bool) -> Array[Vector3]:
	var mid: Vector3 = fun.field.hex_center(c)
	var out: Array[Vector3] = [fun.field.terrain.ground(mid.normalized())]
	if more:
		var frame: Basis = SphereGrid.frame(mid.normalized())
		for k: int in 6:
			out.append(fun.field.terrain.ground((mid + (frame.x * cos(k * TAU / 6.0) + frame.z * sin(k * TAU / 6.0)) * fun.field.hex_size * 0.5).normalized()))
	return out


## What nobody may build on: the pad, this part's and the others' places, the island's jobs, outposts
## and finds, and every active interaction point.
func taken_on(site: int) -> Array[Vector3]:
	var out: Array[Vector3] = [fun.pad(site)]
	var add := func(v: Variant) -> void:
		if v is Array and (v as Array).size() >= 3:
			out.append(Vector3(float(v[0]), float(v[1]), float(v[2])))
	for list: Variant in (Fun.state("spots") as Dictionary).values():
		for v: Variant in list:
			add.call(v)
	add.call(Fun.state("chess").get("table"))
	for v: Variant in (mine().get("boards", {}) as Dictionary).values():
		add.call(v)
	for fav: Variant in (mine().get("favs", {}) as Dictionary).values():
		add.call((fav as Dictionary).get("at"))
	for step: Dictionary in HubPlan.chain(Fun.PLANET, site):
		if step["do"] == "job":
			for v: Variant in HubPlan.job_peek(site, str(step["id"])).get("spots", []):
				add.call(v)
	var band: Variant = GameState.flags.get("tw_band")  # tide_band.gd
	if band is Dictionary:
		add.call((band as Dictionary).get("stage"))
		for v: Variant in (band as Dictionary).get("spots", []):
			add.call(v)
	var finds: Variant = GameState.flags.get("treasure_spots")  # story/treasures.gd: under the trash until it is cleaned
	if finds is Dictionary:
		for v: Variant in (finds as Dictionary).values():
			if v is Dictionary and int((v as Dictionary).get("hub", -1)) == site and int((v as Dictionary).get("hex", -1)) >= 0:
				out.append(fun.field.hex_center(int(v["hex"])))
	var tv: Dictionary = VisionTvs.saved_spot(site)
	if int(tv.get("hex", -1)) >= 0:
		out.append(fun.field.hex_center(int(tv["hex"])))
	var posts: Outposts = fun.world.get("outposts") as Outposts
	if posts != null and posts.hub_index == site:
		for s: Dictionary in posts.spots:
			out.append(fun.field.hex_center(int(s["hex"])))
	for e: Dictionary in (fun.world.get("interactables") as Interactables)._items:
		var n: Variant = e["node"]
		if is_instance_valid(n) and (n as Node3D).is_inside_tree() and not is_ancestor_of(n) and (n as Node3D).global_position.distance_to(out[0]) < 160.0:
			out.append((n as Node3D).global_position)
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


## Something planted stands within r metres.
func _trees(p: Vector3, r: float) -> bool:
	var garden: Garden = fun.world.get("garden") as Garden
	if garden == null:
		return false
	for c: int in fun.field.grid.cells_within(p.normalized(), r + fun.field.hex_size):
		for s: int in garden.hex_slots.get(c, PackedInt32Array()):
			if garden.slot_species[s] >= 0 and garden.slot_pos[s].distance_to(p) < r + 0.5:
				return true
	return false


## Dry ground outside the base, its shacks and its buildings, and not steep.
func open_ground(p: Vector3) -> bool:
	if _ways == null:
		_ways = TargetReach.for_world(fun.world)
	var dir: Vector3 = p.normalized()
	var c: int = fun.field.hex_at_exact(p)
	var shut: Callable = fun.field.keep_out
	return c >= 0 and not fun.field.is_water(c) and fun.field.hex_hub[c] == 0 and _ways.why_ground(dir) == "" and not (shut.is_valid() and bool(shut.call(dir)))


func _level(p: Vector3, room: float, rough: float, reach: TargetReach) -> bool:
	var frame: Basis = SphereGrid.frame(p.normalized())
	for ring: float in [0.0, 0.5, 1.0]:
		for k: int in (8 if ring > 0.0 else 1):
			var a: float = TAU * k / 8.0
			var q: Vector3 = fun.field.terrain.ground((p + (frame.x * cos(a) + frame.z * sin(a)) * room * ring).normalized())
			if absf(q.length() - p.length()) > rough * maxf(ring, 0.1) or not open_ground(q) or not reach.is_free(q.normalized()):
				return false
	return true


## Nothing grows up through it: no wild plant (CellVerdure.keep_ground asks grows_at()), no tree of the robots.
func keep_bare(p: Vector3, m: float) -> void:
	_bare.append([p, m])
	var wild: CellVerdure = fun.world.get_node_or_null("CellVerdure") as CellVerdure
	if wild != null:
		wild.keep_ground(self, p, m)
	var garden: Garden = fun.world.get("garden") as Garden
	if garden == null:
		return
	if not garden.has_meta("tw_favours"):
		garden.set_meta("tw_favours", true)
		var before: Callable = garden.keep_off
		garden.keep_off = func(q: Vector3) -> bool: return _is_ours(q) or (before.is_valid() and bool(before.call(q)))
	for c: int in fun.field.grid.cells_within(p.normalized(), m + fun.field.hex_size):
		for s: int in garden.hex_slots.get(c, PackedInt32Array()):
			if garden.slot_pos[s].distance_to(p) < m:
				garden._paving.erase(s)  # asked before this stood here


func grows_at(p: Vector3) -> bool:
	return not _bare.any(func(b: Array) -> bool: return (b[0] as Vector3).distance_to(p) < float(b[1]))


## On the place of a board or a favour, whether Lumi is there now or not. The harbour band's stage too: it
## asks for its own ground only while nobody else has.
func _is_ours(q: Vector3) -> bool:
	for v: Variant in (mine().get("boards", {}) as Dictionary).values():
		if Vector3(v[0], v[1], v[2]).distance_to(q) < 1.6:
			return true
	for fav: String in (mine().get("favs", {}) as Dictionary):
		var v: Variant = state_of(fav).get("at")
		if v is Array and Vector3(v[0], v[1], v[2]).distance_to(q) < float(cfg["plays"][fav]["room"]):
			return true
	var band: Variant = GameState.flags.get("tw_band")
	var stage: Variant = (band as Dictionary).get("stage") if band is Dictionary else null
	return stage is Array and Vector3(stage[0], stage[1], stage[2]).distance_to(q) < 5.0


# --- For tools/tw_fun_preview.gd -------------------------------------------------------------------------

## Goes round the islands twice: first each favour is begun and left half way (with p.saving() it saves
## and quits there, and p.resuming() goes on after the load), then each is played to its end.
func demo(p: Node) -> void:
	var favs: Array[String] = _demo_favs()
	if favs.is_empty():
		p.say("unknown favour", false)
		return
	if not p.resuming():
		# Waking eleven islands together puts eleven mandatory speeches
		# ahead of the first request. Visit and wake one crew at a time.
		await p.awake_all([site_of(favs[0])])
		await p.seconds(1.0)
		p.say("nobody asks before the story is told", open_one() == "" and _list("asked").is_empty() and _board == null)
		p.story_told()
		for fav: String in favs:
			mine()["clock"] = 9999.0
			if fav != favs[0]:
				await p.awake_all([site_of(fav)])
			if await p.fly(site_of(fav)):
				await _demo_begin(p, fav, fav == favs[0])
		if p.saving():
			p.save_and_quit()
			return
	favs.reverse()  # he stands at the last one
	for fav: String in favs:
		mine()["clock"] = 9999.0
		if await p.fly(site_of(fav)):
			await _demo_end(p, fav)
	p.say("all of them are done", favs.all(is_done))
	# Up to three can still be waiting, and WREN leaves a good minute between them.
	p.say("WREN passes the last thanks on", await p.until(func() -> bool: return _list("thanks").is_empty(), 320.0))
	left(fun.site())
	came(fun.site())
	var last: String = favs[-1]
	p.say("%s: what it left still stands after he was away" % last, await _demo_stands(p) and _pennant == null)
	if _board == null:
		return
	await p.stand_at(_board.global_position, 1.9)
	p.say("%s: the drawing hangs there: '%s'" % [last, p.prompt()], str(p.prompt()).contains(tr("look at the drawing")))
	await p.press()
	await _demo_close(p)


func _demo_favs() -> Array[String]:
	var only: PackedStringArray = DevHooks.get_s("tw-favour", "").split(",", false)
	var out: Array[String] = []
	out.assign(ORDER.filter(func(fav: String) -> bool: return only.is_empty() or fav in only))
	return out


func _demo_stands(p: Node) -> bool:
	return await p.until(func() -> bool: return _board != null and _play != null and _play.stands, 90.0)


func _demo_begin(p: Node, fav: String, by_radio: bool) -> void:
	p.say("%s: a board stands there" % fav, await p.until(func() -> bool: return _board != null, 90.0))
	if _board == null:
		return
	p.say("%s: only the board" % fav, _play == null)
	if by_radio:
		mine()["clock"] = 0.0
		p.say("%s: the radio asks for it by itself" % fav, await p.until(func() -> bool: return open_one() == fav, 200.0))
	else:
		await p.stand_at(_board.global_position, 1.9)
		p.say("%s: '%s'" % [fav, p.prompt()], str(p.prompt()).contains(tr("read the note")))
		await p.pic(fav + "_board")
		await p.press()
		p.say("%s: reading its note opens it" % fav, open_one() == fav)
		await p.pic(fav + "_note")
		await _demo_close(p)
	# Gone again while it is still being put up: it must not wait for ever for what was freed.
	p.say("%s: it is being put up" % fav, await p.until(func() -> bool: return _play != null, 90.0))
	left(fun.site())
	came(fun.site())
	p.say("%s: it stands there, also when he left meanwhile" % fav, await _demo_stands(p))
	if _play == null or not _play.stands:
		return
	print("[tw-favours] %s: %.0f m from the pad" % [fav, _play.at.distance_to(fun.pad(fun.site()))])
	await _play.half(p)
	p.say("%s: begun" % fav, _play.half_ok() or _play.carries())
	await _demo_interrupt(p, fav)


## A race and a film come between.
func _demo_interrupt(p: Node, fav: String) -> void:
	var races: Races = fun.world.get_node_or_null("Races") as Races
	if races != null and races.run.is_empty():
		races.run = {"id": "tw_favours"}
		_process(0.0)
		p.say("%s: a race takes nothing with it" % fav, not _play.carries() and not fun.at_ease())
		races.run = {}
	fun.lumi.cine_hold = true
	await p.seconds(1.0)
	p.say("%s: nor does a film" % fav, not _play.carries())
	fun.lumi.cine_hold = false
	await p.seconds(0.6)
	p.say("%s: what he had begun is still there" % fav, _play.half_ok() and open_one() == fav and not is_done(fav))


func _demo_end(p: Node, fav: String) -> void:
	p.say("%s: it stands there again" % fav, await _demo_stands(p))
	if _play == null or not _play.stands:
		return
	# The play sets its birds and lids where they were in its first frame of standing.
	p.say("%s: left half way, it goes on where it was" % fav, await p.until(_play.half_ok, 2.0) and not is_done(fav))
	await _play.demo(p)
	p.say("%s: done, nothing open" % fav, is_done(fav) and open_one() == "")
	var had: float = GameState.get_currency("parts").to_float()
	finish(fav, _play.at)
	p.say("%s: paid once" % fav, GameState.get_currency("parts").to_float() == had and _list("thanks").count(fav) <= 1)
	p.say("%s: no moment is left on" % fav, await p.until(func() -> bool: return not on_now(), 20.0))


func _demo_close(p: Node) -> void:
	var viewer: DocumentView = fun.world.get("doc_view") as DocumentView
	if viewer != null and viewer.is_open:
		viewer.close_doc()
	StoryScene.set_input(fun.world, true)
	await p.seconds(0.8)
