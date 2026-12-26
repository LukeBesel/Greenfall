class_name Museum
extends Node3D
## [eggs2] Lumi's collection and the Museum (data/museum.json). Every collectible in the game is an
## exhibit: picked-up gnomes, Biscuit's shell, the time capsule, the last broadcast, the memory
## shards, trinkets, curiosities, planet relics and personal keepsakes. The Codex lists the
## collection anywhere. Every planet has a Museum of its own at its home base, for what was found on
## that planet: it can be built once Lumi has reached a planet after it. The last planet's Museum is
## the whole one, with a place for every find of every planet, so an empty place is a find still out
## there. Filling it is the 100% goal: flags.museum_complete, the "museum_complete" achievement and a
## small moment (the gnomes salute). A planet needs only data: its entry under "planets" in
## data/museum.json, or its own data/planets/<id>/museum.json (docs/ADJUSTING.md, "The Museum").

const PATH: String = "res://data/museum.json"
const NEAR_M := 60.0         # finds are set out once Lumi is this close
const FILL_MS := 3.0         # and take no more of a frame than this
const DOOR_M := 5.0          # and the ground before the door stays free of trash
const FOCUS_M := 2.1         # how close E reads a plaque from
const LABEL_M := 15.0
const FieldRelics := preload("res://systems/field_relics.gd")
## Kinds that hang on a wall or fill a case instead of standing on a plinth.
const CASES: Array[String] = ["eggs", "trinkets", "cds"]
const BAY := 7               # finds to one mesh in a case
## What people left at a planet's later bases ("things") fills both cases of that planet's own hall.
## The last hall's cases are taken, so there a planet's things stand together on one plinth.
const THINGS := "things"

static var _cfg: Dictionary = {}
static var _shard_total: int = -1
static var _small: Dictionary = {}  # curiosity or thing id -> its model, baked for a shelf

var world: Node
var planet := ""             # whose Museum this is
var _list: Array = []        # the exhibits it shows
var _w := 0.0
var plinths: Dictionary = {}  # exhibit id -> Node3D (the plinth)
var gnome_bed: EggDisplay
var _refresh_in := 0.0
var _focus_in := 0.0
var _focus: Node3D           # stands at the exhibit nearest to Lumi: E reads its plaque
var _focus_id := ""
var _watched: Array[String] = []  # the visions played on this visit to the hall
var _depth := 0.0
var _rest := 0.0
var _jobs: Array[Callable] = []
var longest_job := 0         # microseconds, for tools/museum_preview.gd
var _bays: Dictionary = {}   # exhibit id -> [{node, key, ids}]
var _count: Label3D
var _tally: Array[Label3D] = []
var _roof: Node3D
var _interior: AABB


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
		# A single source of names, hints and models for the find and its plinth.
		for planet: String in Treasures.planets():
			for d: Dictionary in Treasures.list(planet):
				_cfg["exhibits"].append({"id": str(d["id"]), "kind": "treasure",
					"planet": planet, "name": d["name"], "hint": d["hint"], "note": d["note"],
					"site": int(d["site"]), "prop": d["kind"], "shape": "box", "color": "#ffb342"})
		for k: int in Homeward.planets().size():
			var id: String = str(Homeward.planet_def(k)["id"])
			var own: Dictionary = PlanetFiles.read(id, "museum.json").duplicate(true)
			for x: Dictionary in own.get("exhibits", []):
				x["planet"] = id
				_cfg["exhibits"].append(x)
			own.erase("exhibits")
			if not _cfg["planets"].has(id):
				_cfg["planets"][id] = {}
			PlanetCfg.deep_merge(_cfg["planets"][id], own)
	return _cfg


## The planet Lumi is on. Dev (--museum-planet=ID): another planet's hall, for pictures.
static func here() -> String:
	var dev: String = DevHooks.get_s("museum-planet", "")
	return dev if dev != "" else PlanetCfg.current_or("verdance")


## A setting of a planet's Museum, or the one all of them share.
static func setting(key: String, fallback: Variant = null, planet_: String = here()) -> Variant:
	var own: Dictionary = (cfg()["planets"] as Dictionary).get(planet_, {})
	return own.get(key, cfg().get(key, fallback))


## The last planet's Museum holds the finds of all of them.
static func whole(planet_: String = here()) -> bool:
	return Homeward.planet_index(planet_) == Homeward.planets().size() - 1


## The exhibits the collection lists and the Museum shows. [one planet] Without the ones found
## on a planet this release has not opened (their "planet"): an old save that holds one keeps it.
static func exhibits() -> Array:
	var all: Array = cfg().get("exhibits", [])
	if not OnePlanet.on():
		return all
	return all.filter(func(x: Dictionary) -> bool: return not OnePlanet.planet_closed(str(x.get("planet", ""))))


## What one planet's Museum shows: its own finds, or everything on the last planet. The CDs and the
## old TVs' visions come from the planet they lie on. A curiosity that turns up on every planet counts as the first planet's,
## where Lumi can find it first; one that lies on a single planet has a plinth there.
static func shown(planet_: String = here()) -> Array:
	if whole(planet_):
		return exhibits()
	var out: Array = exhibits().filter(func(x: Dictionary) -> bool: return str(x.get("planet", "")) == planet_)
	for x: Dictionary in exhibits():
		if str(x.get("planet", "")) != "all" or str(x["kind"]) == "trinkets":
			continue
		var own: Dictionary = x.duplicate()
		own["scope"] = planet_
		if str(x["kind"]) == "cds" and not cd_ids(planet_).is_empty():
			out.append(own)
		elif str(x["kind"]) == "visions" and VisionTvs.total(planet_) > 0:
			out.append(own)
		elif str(x["kind"]) == "eggs":
			if Homeward.planet_index(planet_) == 0:
				out.append(own)
			else:
				for e: Dictionary in Codex.egg_defs():
					if str(e["id"]) in egg_ids(planet_):
						out.append({"id": "egg_" + str(e["id"]), "kind": "egg", "ref": e["id"], "name": e["name"],
							"hint": e.get("hint", ""), "planet": planet_, "prop": e.get("kind", e["id"]), "shape": "star"})
	return out


## The curiosities that belong to a planet ("" for all of them).
static func egg_ids(planet_: String = "") -> Array[String]:
	var out: Array[String] = []
	for e: Dictionary in Codex.egg_defs():
		if Codex.egg_hidden(e):
			continue
		var home: String = str(Homeward.planet_def(0)["id"])
		match str(e.get("where", "")):
			"frontier":
				home = str((EggPropsLate.frontier_sites().get(str(e.get("biome", "")), {}) as Dictionary).get("planet", ""))
			"new_world":
				home = ""
		if planet_ == "" or home == planet_:
			out.append(str(e["id"]))
	return out


## The CDs that lie on a planet ("" for all of them).
static func cd_ids(planet_: String = "") -> Array[String]:
	if planet_ == "":
		return Tunes.listed()
	return Tunes.listed().filter(func(id: String) -> bool: return Tunes.where_found(id) == planet_)


## The visions of a planet's old TVs ("" for all of them), the planets in the order Lumi reaches them
## and each one's oldest first. [one planet] Without the planets this release has not opened.
static func vision_ids(planet_: String = "") -> Array[String]:
	var out: Array[String] = []
	for pid: String in VisionTvs.planets():
		if pid == planet_ or (planet_ == "" and not OnePlanet.planet_closed(pid)):
			for v: Dictionary in VisionTvs.visions(pid):
				out.append(str(v["id"]))
	return out


## The exhibit called `id`, or the one a thing left behind stands in.
static func exhibit(id: String) -> Dictionary:
	for x: Dictionary in cfg().get("exhibits", []):
		if str(x["id"]) == id:
			return x
		if str(x["kind"]) == THINGS and id in thing_ids(str(x["planet"])):
			return x
	return {}


static func thing_ids(planet_: String) -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in Treasures.others(planet_):
		out.append(str(d["id"]))
	return out


## Shown in a case or on a wall of a planet's hall, not on a plinth.
static func in_case(x: Dictionary, planet_: String = here()) -> bool:
	return str(x["kind"]) in CASES or (str(x["kind"]) == THINGS and not whole(planet_))


static func cost() -> Dictionary:
	return setting("cost", {})


## [have, total] for one exhibit.
static func progress(x: Dictionary) -> Vector2i:
	var ref: String = str(x.get("ref", ""))
	match str(x.get("kind", "")):
		"treasure":
			return Vector2i(1 if Treasures.is_found(str(x["id"])) else 0, 1)
		THINGS:
			return Treasures.others_tally(str(x["planet"]))
		"egg":
			return Vector2i(1 if Codex.kept_curiosity(ref) else 0, 1)
		"egg_parts":
			var total: int = 1
			for e: Dictionary in Codex.egg_defs():
				if str(e["id"]) == ref:
					total = int(e.get("parts", 1))
			return Vector2i(mini(Codex.kept_parts(ref).size(), total), total)
		"eggs":
			if x.has("scope"):
				var ids: Array[String] = egg_ids(str(x["scope"]))
				return Vector2i(ids.filter(Codex.kept_curiosity).size(), maxi(ids.size(), 1))
			return Vector2i(Codex.curiosities_found(), Codex.curiosities_total())
		"shards":
			if _shard_total < 0:
				_shard_total = (Economy.read_json("res://data/shards.json").get("shards", []) as Array).size()
			return Vector2i(mini((GameState.flags.get("shards_found", []) as Array).size(), _shard_total), _shard_total)
		"trinkets":
			return Vector2i(Collection.count(), Collection.total())
		"relic":
			return Vector2i(1 if ref in Homeward.relics() else 0, 1)
		"cds":
			var cds: Array[String] = cd_ids(str(x.get("scope", "")))
			return Vector2i(cds.filter(func(id: String) -> bool: return Tunes.is_found(id)).size(), maxi(cds.size(), 1))
		"visions":
			var seen: Array[String] = vision_ids(str(x.get("scope", "")))
			var found: Array[String] = VisionTvs.found_ids()
			return Vector2i(seen.filter(func(id: String) -> bool: return id in found).size(), maxi(seen.size(), 1))
		"ferry":
			return Vector2i(ferry_found().size(), FieldRelics.catalog().size())
		"flag":
			return Vector2i(1 if GameState.flags.get(ref, false) else 0, 1)
	return Vector2i(0, 1)


## The night ferry's lost kit that Lumi has recovered (systems/field_relics.gd), in trail order.
static func ferry_found() -> Array[String]:
	var out: Array[String] = []
	for d: Dictionary in FieldRelics.catalog():
		if Codex.is_unlocked("relics:" + str(d["id"])):
			out.append(str(d["id"]))
	return out


static func is_full(x: Dictionary) -> bool:
	var p: Vector2i = progress(x)
	if p.x >= p.y:
		return true
	if str(x.get("kind", "")) != THINGS:
		return false
	# An awarded hall stays complete when a new return visit adds a slot.
	# Its plate still gives the real count. No new find is granted for free.
	var pid := str(x["planet"])
	if not (GameState.flags.get("museum_complete", false) or GameState.flags.get("museum_" + pid, false)):
		return false
	var kept := Treasures.found_ids()
	for d: Dictionary in Treasures.others(pid):
		if not d.get("after_story", false) and str(d["id"]) not in kept:
			return false
	return true


## How many exhibits are full, of the whole collection or of `list`.
static func filled(list: Array = exhibits()) -> int:
	return list.filter(func(x: Dictionary) -> bool: return is_full(x)).size()


static func complete() -> bool:
	return filled() >= exhibits().size()


static func hint(x: Dictionary) -> String:
	if x.has("hint"):
		return str(x["hint"])
	if str(x.get("kind", "")) in ["egg", "egg_parts"]:
		for e: Dictionary in Codex.egg_defs():
			if str(e["id"]) == str(x.get("ref", "")):
				return str(e.get("hint", ""))
	return ""


static func built() -> bool:
	return bool(GameState.flags.get("museum_built", false))


## The hall is optional, and for later: a planet's Museum opens once Lumi has been to a planet after
## it, the last planet's when Lumi gets there. One that stands already stays.
static func unlocked(planet_: String = here()) -> bool:
	if built() or DevHooks.has("museum") or DevHooks.has("museum-built"):
		return true
	if whole(planet_):
		return not OnePlanet.on()
	for k: int in range(Homeward.planet_index(planet_) + 1, Homeward.planets().size()):
		if Homeward.world_of(k) >= 0:
			return true
	return false


## Lumi is at the planet's home base, where its Museum stands.
static func site_here(w: Node) -> bool:
	if DevHooks.has("museum-here"):
		return true
	var sites: OrbitSites = OrbitSites.of(w) if w else null
	if sites:
		return sites.sm != null and sites.sm.nearest == 0
	return Homeward.at_home_site(w)


static func blocker() -> String:
	if not unlocked():
		return TranslationServer.translate("Reach the next planet first.")
	if not GameState.can_afford_all(cost()):
		return TranslationServer.translate("Not enough %s or Parts.") % Currencies.local_unit()
	return ""


## Marks the collection complete once every place in the last planet's Museum is full (true the first time).
static func check_complete() -> bool:
	if bool(GameState.flags.get("museum_complete", false)) or not built() or not whole() or not complete():
		return false
	GameState.flags["museum_complete"] = true
	return true


## True the first time every find of this planet has its place: a finish on the way to the whole.
static func check_planet(planet_: String = here()) -> bool:
	var flag: String = "museum_" + planet_
	if whole(planet_) or bool(GameState.flags.get(flag, false)) or not built():
		return false
	if not shown(planet_).all(is_full):
		return false
	GameState.flags[flag] = true
	return true


## [full, all] exhibits of one planet ("all": the ones found everywhere).
static func tally(planet_: String) -> Vector2i:
	var out := Vector2i.ZERO
	for x: Dictionary in exhibits():
		if str(x.get("planet", "all")) == planet_:
			out += Vector2i(1 if is_full(x) else 0, 1)
	return out


## The exhibits that stand on plinths, row by row from the door ("rows" in the data). One that no row
## names joins the last row with room: eight to a row in a planet that lists its rows, else four.
static func rows(planet_: String = here()) -> Array:
	var left: Dictionary = {}
	for x: Dictionary in shown(planet_):
		if not in_case(x, planet_):
			left[str(x["id"])] = true
	var out: Array = []
	var longest := 4
	for r: Array in setting("rows", [], planet_):
		var row: Array[String] = []
		for id: Variant in r:
			if left.erase(str(id)):
				row.append(str(id))
		if not row.is_empty():
			out.append(row)
		if r.size() > 4:
			longest = 8
	for id: String in left:
		if out.is_empty() or (out[-1] as Array).size() >= longest:
			out.append([] as Array[String])
		(out[-1] as Array).append(id)
	return out


## The hall's width and depth, from its rows.
static func size(planet_: String = here()) -> Vector2:
	var placed: Array = rows(planet_)
	var longest := 0
	for r: Array in placed:
		longest = maxi(longest, r.size())
	return Vector2(MuseumHall.width(longest), MuseumHall.depth(maxi(placed.size(), 2)))


## Dev (--museum-sample): a partly filled collection, for screenshots.
static func dev_sample() -> void:
	for id: String in ["tv", "duck", "time_capsule", "stars", "lost_cat"]:
		GameState.flags["egg_" + id] = true
	for i: int in 3:
		EggCollect.add("gnomes", i)
	var two_in_three := func(ids: Array) -> Array: return range(ids.size()).filter(func(i: int) -> bool: return i % 3 < 2).map(func(i: int) -> String: return str(ids[i]))
	var ids_of := func(defs: Array) -> Array: return defs.map(func(d: Dictionary) -> String: return str(d["id"]))
	GameState.flags["museum_eggs"] = two_in_three.call(ids_of.call(Codex.egg_defs()))
	GameState.flags["trinkets"] = two_in_three.call(ids_of.call(Collection.defs()))
	GameState.flags["shards_found"] = two_in_three.call(ids_of.call(Economy.read_json("res://data/shards.json").get("shards", [])))
	GameState.flags["visions_found"] = two_in_three.call(vision_ids())
	for id: String in two_in_three.call(Tunes.listed()):
		if not Tunes.is_found(id):
			(Tunes.st()["found"] as Array).append(id)
	for d: Dictionary in FieldRelics.catalog().slice(0, 3):
		Codex.unlock("relics:" + str(d["id"]))
	GameState.flags["treasures"] = []
	for planet_: String in Treasures.planets():
		GameState.flags["treasures"].append_array(ids_of.call(Treasures.list(planet_).slice(0, -1)) + two_in_three.call(thing_ids(planet_)))


# --- In the world -----------------------------------------------------------------------

static func attach(w: Node) -> Museum:
	if w == null or not unlocked():
		return null
	if w.has_node("Museum"):
		return w.get_node("Museum") as Museum
	if not site_here(w) and not built():
		return null
	var m := Museum.new()
	m.name = "Museum"
	m.world = w
	w.add_child(m)
	m._setup()
	return m


## The hall's ground in the yard's own metres: the town leaves its street furniture off it.
static func ground(planet_: String = here()) -> Rect2:
	var p: Array = setting("pos", [-15.0, 4.0], planet_)
	var hall: Vector2 = size(planet_)
	var front: float = MuseumHall.TERRACE_M + MuseumHall.RAMP_M if float(setting("raise", 0.0, planet_)) > 0.0 else 1.2
	var room := AABB(Vector3(-hall.x * 0.5, 0, -hall.y), Vector3(hall.x, 1, hall.y + front))
	var at: AABB = Transform3D(Basis(Vector3.UP, deg_to_rad(float(setting("yaw_deg", 0.0, planet_)))), Vector3(float(p[0]), 0, float(p[1]))) * room
	return Rect2(at.position.x, at.position.z, at.size.x, at.size.z)


## The scattered pieces of a base (site-local) that keep off `clear`, the ground its Museum is built on
## later. Batched props have no collider and never move, so they are left out while the base is laid.
static func off_ground(xfs: Array, clear: Rect2, reach: float = 0.8) -> Array:
	if not clear.has_area():
		return xfs
	return xfs.filter(func(xf: Transform3D) -> bool:
		return not clear.grow(reach * maxf(1.0, xf.basis.get_scale().x)).has_point(Vector2(xf.origin.x, xf.origin.z)))


func _pos() -> Vector3:
	var p: Array = setting("pos", [-15.0, 4.0])
	var v := Vector3(float(p[0]), 0.0, float(p[1]))
	if world and world.get("field") != null and not world.field is SphereField and world.field.layout:
		v.y = clampf(world.field.layout.height_at(v.x, v.z), 0.0, 0.3)
	v.y += float(setting("raise", 0.0))
	return v


func _setup() -> void:
	var orbit := world.get("orbit") as SliceOrbit
	if orbit:
		# Use the same tangent frame as the bench and telescope. The hall
		# stays at hub zero through walks and rocket trips between towns.
		var slot := orbit.yard_slot("museum", _pos())
		global_transform = (slot[0] as Node3D).global_transform * (slot[1] as Transform3D)
	else:
		global_position = _pos()
	rotate_object_local(Vector3.UP, deg_to_rad(float(setting("yaw_deg", 0.0))))
	if DevHooks.has("museum-sample"):
		dev_sample()
	if DevHooks.has("museum-built"):
		GameState.flags["museum_built"] = true
	if built():
		_build_hall(false)
	# [camp2] No plot sign on its own: the Museum is built from the Hub tab (systems/camp/hub_builds.gd).
	if DevHooks.has("spawn-museum"):
		_dev_spawn.call_deferred()


## [camp2] Pays and builds the hall (the Hub tab's build list calls this). False if blocked.
func build_from_hub() -> bool:
	if built() or not site_here(world) or blocker() != "" or not GameState.spend_all(cost()):
		return false
	GameState.flags["museum_built"] = true
	GameState.inc_stat("museum_built")
	var orbit := world.get("orbit") as SliceOrbit if world else null
	var garden: Decor = orbit.hub_frame.node("Decor") as Decor if orbit and orbit.hub_frame else null
	if garden and garden.hub_index == 0:  # its ground was free for Garden Mode until now
		garden.make_room(ground())
	_build_hall(true)
	Audio.play("buy", 0.85, -2.0)
	EventBus.toast.emit(tr("The Museum is built. Everything Lumi found has a place now."), "story")
	return true


func _build_hall(animate: bool) -> void:
	planet = here()
	_list = shown(planet)
	var placed: Array = rows(planet)
	var points: Array = []
	var glass: Array[Vector3] = []
	for i: int in placed.size():
		var pts: Array[Vector3] = MuseumHall.row_points(i, (placed[i] as Array).size())
		points.append(pts)
		for k: int in pts.size():
			if str(_x(placed[i][k])["kind"]) in ["treasure", "relic"]:
				glass.append(pts[k])
	var w: float = size(planet).x
	var d: float = size(planet).y
	_w = w
	_depth = d
	_keep_floor_clear(w, d)
	_interior = AABB(Vector3(-w * 0.5 - 0.8, -2, -d - 0.8), Vector3(w + 1.6, 8, d + 3.3))
	var hall: Node3D = MuseumHall.build(w, d, float(setting("raise", 0.0)), points, glass, _case_sides(), Settings.quality == 0)
	add_child(hall)
	_roof = hall.get_node("Roof")
	var all_: bool = whole(planet)
	var sign_: String = tr("THE MUSEUM OF COMING BACK") if all_ else tr("THE MUSEUM OF %s") % Homeward.planet_name(Homeward.planet_index(planet)).to_upper()
	_roof.add_child(_label(sign_, 84, MuseumHall.CREAM, Vector3(0, MuseumHall.WALL_H - 0.22, 0.07), 0.0, 90.0))
	_roof.add_child(_label(tr("everything Lumi found, kept for whoever comes next") if all_ else tr("what Lumi found here, kept for whoever comes next"), 34, Color(MuseumHall.CREAM, 0.8), Vector3(0, MuseumHall.WALL_H - 0.46, 0.07), 0.0, 40.0))
	_board(hall)
	for i: int in placed.size():
		for k: int in (placed[i] as Array).size():
			var x: Dictionary = _x(placed[i][k])
			var p := Node3D.new()
			p.name = "Plinth_" + str(x["id"])
			p.position = points[i][k]
			hall.add_child(p)
			plinths[str(x["id"])] = p
			_name_plate(p, x, Vector3(0, 0.66, MuseumHall.PLINTH.z * 0.5 + 0.016), 0.0)
			EggProps.collider(p, MuseumHall.PLINTH, Vector3(0, MuseumHall.PLINTH.y * 0.5, 0))
			var top := Node3D.new()
			top.name = "Top"
			top.position = Vector3(0, MuseumHall.PLINTH.y, 0)
			p.add_child(top)
			_set_out(x)
	for x: Dictionary in _list:
		if in_case(x, planet):
			_build_case(hall, x)
	if animate:
		hall.scale = Vector3(1, 0.02, 1)
		var tw := hall.create_tween()
		tw.tween_property(hall, "scale", Vector3.ONE, 1.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_celebrate()
	_register_focus()


## An exhibit as this hall shows it.
func _x(id: String) -> Dictionary:
	for x: Dictionary in _list:
		if str(x["id"]) == id:
			return x
	return {}


func _has_kind(kind: String) -> bool:
	return _list.any(func(x: Dictionary) -> bool: return str(x["kind"]) == kind)


## The side walls with a case: curiosities on the left, trinkets on the right. Without trinkets the
## curiosities take both, or the things people left behind, and a hall with none keeps its walls free.
func _case_sides() -> Array[float]:
	var out: Array[float] = []
	if _has_kind("eggs") or _has_kind("trinkets") or (_has_kind(THINGS) and not whole(planet)):
		out.assign([-1.0, 1.0])
	return out


static func _label(text: String, size: int, col: Color, pos: Vector3, yaw: float, far: float) -> Label3D:
	var l: Label3D = EggProps.label(text, size, col, pos, Vector3(0, yaw, 0))
	l.visibility_range_end = far
	return l


## The board inside the door: the whole count, then each world's, or the sets of a hall for one world.
func _board(hall: Node3D) -> void:
	var at := Vector3(MuseumHall.board_x(_w), 2.24, -0.49)
	_count = _label("", 40, MuseumHall.CREAM, at, 0.0, 30.0)
	hall.add_child(_count)
	for k: int in 2:
		var l: Label3D = _label("", 30, MuseumHall.CREAM, at + Vector3(-0.86 if k == 0 else 0.86, -0.22, 0), 0.0, 24.0)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if k == 0 else HORIZONTAL_ALIGNMENT_RIGHT
		l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		l.line_spacing = 6.0
		hall.add_child(l)
		_tally.append(l)
	_write_board()


func _write_board() -> void:
	_count.text = tr("%d / %d complete") % [filled(_list), _list.size()]
	var names := PackedStringArray()
	var counts := PackedStringArray()
	if not whole(planet):
		var found := 0
		var single := 0
		for x: Dictionary in _list:
			var p: Vector2i = progress(x)
			if p.y == 1:
				found += p.x
				single += 1
			elif in_case(x, planet) or p.x > 0:
				names.append(tr(str(x["name"])))
				counts.append("%d / %d" % [p.x, p.y])
		names.insert(0, tr("Keepsakes"))
		counts.insert(0, "%d / %d" % [found, single])
		_tally[0].text = "\n".join(names)
		_tally[1].text = "\n".join(counts)
		return
	for k: int in Homeward.planets().size():
		var t: Vector2i = tally(str(Homeward.planet_def(k)["id"]))
		if t.y == 0:
			continue
		var known: bool = k == 0 or Homeward.discovered(k) or t.x > 0
		names.append(Homeward.planet_name(k) if known else "?  ?  ?")
		counts.append("%d / %d" % [t.x, t.y] if known else "?")
	var every: Vector2i = tally("all")
	names.append(tr("EVERY PLANET").capitalize())
	counts.append("%d / %d" % [every.x, every.y])
	_tally[0].text = "\n".join(names)
	_tally[1].text = "\n".join(counts)


## A plate's name and count. An exhibit with nothing in it yet keeps its name to itself.
func _name_plate(p: Node3D, x: Dictionary, at: Vector3, yaw: float) -> void:
	var out := Basis(Vector3.UP, deg_to_rad(yaw))
	var more: String = "2" if p.has_node("Name") else ""  # a set in two cases has a plate on each
	for k: String in ["Name", "Tally"]:
		var l: Label3D = _label("", 22 if k == "Name" else 20, MuseumHall.INK, at + out * Vector3(0, 0.035 if k == "Name" else -0.045, 0), yaw, LABEL_M)
		l.name = k + more
		p.add_child(l)
	_write_plate(p, x)


func _write_plate(p: Node3D, x: Dictionary) -> void:
	var prog: Vector2i = progress(x)
	p.set_meta("progress", prog)
	var name_: Label3D = p.get_node("Name")
	var count: Label3D = p.get_node("Tally")
	name_.text = tr(str(x["name"])) if prog.x > 0 or in_case(x, planet) else "?  ?  ?"
	# A long name in any language is set smaller, never past the edge of its brass.
	var room: float = 1.6 if in_case(x, planet) else 0.68
	var wide: float = name_.font.get_string_size(name_.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x * name_.pixel_size if name_.font else name_.text.length() * 0.045
	name_.font_size = clampi(int(22.0 * room / maxf(wide, 0.01)), 12, 22)
	count.text = "%d / %d" % [prog.x, prog.y] if prog.y > 1 else ""
	if p.has_node("Name2"):
		(p.get_node("Name2") as Label3D).text = name_.text
		(p.get_node("Name2") as Label3D).font_size = name_.font_size
		(p.get_node("Tally2") as Label3D).text = count.text


## Reserve the floor only once the hall exists. The yard's normal cleanup
## moves remaining trash clear of the new walls, including on old saves.
func _keep_floor_clear(w: float, d: float) -> void:
	var orbit := world.get("orbit") as SliceOrbit if world else null
	if not orbit or not orbit.globe:
		return
	var clear := orbit.globe.outskirts_keep_out()
	if not clear:
		return
	clear.add_clear_box(global_transform.translated_local(Vector3(0, 0, (DOOR_M - d) * 0.5)), Vector2(w, d + DOOR_M) * 0.5 + Vector2(1.0, 0.5), true)
	var f := orbit.globe.field
	if not f:
		return
	f.bare = clear.bare_ground
	# A heap keeps its core where it was laid: those on the floor and before the door go.
	for at: Vector3 in [Vector3(-w * 0.25, 0, -d * 0.5), Vector3(w * 0.25, 0, -d * 0.5), Vector3(-w * 0.35, 0, 1.0), Vector3(0, 0, 1.0), Vector3(w * 0.35, 0, 1.0)]:
		for c: int in f.clear_piles_near(to_global(at), d * 0.5 + 1.0 if at.z < 0.0 else 3.5):
			orbit.globe.junk_view.piles_changed(c)
	# Loose pieces under the floor could never be picked up: they go, a few cells a frame.
	if orbit.sites:
		orbit.sites.sweep_ground(to_global(Vector3(0, 0, (DOOR_M - d) * 0.5)), Vector2(w, d + DOOR_M).length() * 0.5 + 1.0)
	if f.after_lay.is_valid():
		for c: int in f.small_only:
			if f.materialized[c] == 1 and not f.is_clean(c):
				f.after_lay.call(c)


## One E for the whole hall: it moves to the exhibit in front of Lumi. A complete Gnome Patrol salutes
## and the old TV plays a vision Lumi has found;
## everything else opens its page in the Codex, with the note Lumi kept or the hint to go and find it.
func _register_focus() -> void:
	_focus = Node3D.new()
	_focus.name = "Focus"
	add_child(_focus)
	if world and world.get("interactables") != null:
		world.interactables.register(_focus, FOCUS_M + 0.4, _focus_prompt, _use_focus, func() -> bool: return _focus_id != "" and not (_next_vision() != "" and StoryScene.busy(world)))


func _focus_prompt() -> String:
	if _gnomes_ready():
		return tr("E   salute the Gnome Patrol")
	return tr("E   Watch a vision") if _next_vision() != "" else tr("E   read the plaque")


func _gnomes_ready() -> bool:
	return _focus_id == "gnomes" and gnome_bed != null and Codex.kept_parts("gnomes").size() >= gnome_bed.total


## The vision the old TV plays next, with Lumi before it ("" when he has found none for this hall): the
## oldest he has not watched on this visit, and once he has seen them all, the oldest again.
func _next_vision() -> String:
	var x: Dictionary = _x(_focus_id) if _focus_id != "" else {}
	if str(x.get("kind", "")) != "visions":
		return ""
	var found: Array[String] = VisionTvs.found_ids()
	var have: Array[String] = vision_ids(str(x.get("scope", ""))).filter(func(id: String) -> bool: return id in found)
	for id: String in have:
		if not id in _watched:
			return id
	return have[0] if not have.is_empty() else ""


func _use_focus() -> void:
	if _gnomes_ready():
		gnome_bed.salute(world.patch.global_position if world.patch else gnome_bed.global_position + Vector3(0, 0, 2))
		return
	var vision: String = _next_vision()
	if vision != "":
		if VisionPlayer.open(world, vision):
			if vision in _watched:
				_watched.clear()  # round again
			_watched.append(vision)
		return
	var orbit := world.get("orbit") as SliceOrbit
	if orbit and orbit.has_method("open_codex"):
		CodexScreen.wanted_exhibit = _focus_id
		orbit.open_codex("collection")


## The exhibit within reach of a hall-local point, "" for none.
func nearest_exhibit(p: Vector3) -> String:
	var best := ""
	var best_d := FOCUS_M
	for id: String in plinths:
		var d: float = _reach(id, p)
		if d < best_d:
			best_d = d
			best = id
	return best


## How far a hall-local point is from an exhibit, along the floor.
func _reach(id: String, p: Vector3) -> float:
	var q: Vector3 = _stand(id, p)
	return Vector2(p.x - q.x, p.z - q.z).length()


## The spot of an exhibit nearest to a hall-local point: a plinth's middle, or along a case's front.
func _stand(id: String, p: Vector3) -> Vector3:
	var at: Vector3 = (plinths[id] as Node3D).position
	if not in_case(_x(id), planet):
		return at
	match str(_x(id)["kind"]):
		"eggs", "trinkets", THINGS:
			var side: float = signf(at.x)
			if not _has_kind("trinkets"):
				side = -1.0 if p.x < 0.0 else 1.0
			var c: Vector3 = MuseumHall.case_span(_w, _depth, side)
			return Vector3(c.x, at.y, clampf(p.z, c.z, c.y))
		"cds":
			return Vector3(clampf(p.x, -5.0, 5.0), at.y, at.z)
	return at


func _process(delta: float) -> void:
	var player := world.get("patch") as Node3D if world else null
	if plinths.is_empty():
		return
	var at := Vector3.ZERO
	if player:
		at = to_local(player.global_position)
		_roof.visible = not _interior.has_point(at)
		if _roof.visible and not _watched.is_empty():
			_watched.clear()  # the next visit starts from the oldest
		_focus_in -= delta
		if _focus_in <= 0.0:
			_focus_in = 0.15
			_focus_id = nearest_exhibit(at) if _interior.has_point(at) else ""
			if _focus_id != "":
				_focus.position = _stand(_focus_id, at)
	if not _jobs.is_empty() and (player == null or at.length() < NEAR_M):
		# A piece that took long is followed by a rest, so that two never fall together.
		_rest -= delta
		var from: int = Time.get_ticks_usec()
		while _rest <= 0.0 and not _jobs.is_empty():
			(_jobs.pop_front() as Callable).call()
			var took: float = (Time.get_ticks_usec() - from) / 1000.0
			if took > FILL_MS:
				_rest = minf(0.5, took * 0.01)
				break
	_refresh_in -= delta
	if _refresh_in > 0.0:
		return
	_refresh_in = 1.0
	_refresh_exhibits()


## Sets out every find now, without waiting for quiet frames (tests and pictures).
func fill_all() -> void:
	while not _jobs.is_empty():
		var t: int = Time.get_ticks_usec()
		(_jobs.pop_front() as Callable).call()
		longest_job = maxi(longest_job, Time.get_ticks_usec() - t)


## Finds made after construction take their own place, without rebuilding the hall or charging again.
## The close-up and progress use the same data.
func _refresh_exhibits() -> void:
	var changed := false
	for x: Dictionary in _list:
		var p := plinths.get(str(x["id"])) as Node3D
		if p == null or p.get_meta("progress") == progress(x):
			continue
		_write_plate(p, x)
		if in_case(x, planet):
			_fill_case(x)
		else:
			_dress(x)
		changed = true
	if changed:
		_write_board()
		_celebrate()


func _celebrate() -> void:
	if check_complete():
		_complete_moment.call_deferred()
	elif check_planet(planet):
		EventBus.toast.emit(tr("Every find from %s is in the Museum.") % Homeward.planet_name(Homeward.planet_index(planet)), "story")
		Audio.play("chime", 1.0, -6.0)


# --- Plinths ---------------------------------------------------------------------------------

## Queues a plinth's find for a quiet frame.
func _set_out(x: Dictionary) -> void:
	if str(x["kind"]) == "egg_parts":
		_dress(x)  # the empty places wait for the rest of the set
	elif progress(x).x > 0:
		if str(x["kind"]) == THINGS:  # one model to a job
			for id: String in thing_ids(str(x["planet"])):
				if Treasures.is_found(id) and not _small.has(id):
					_jobs.append(_small_thing.bind(id))
		_jobs.append(_dress.bind(x))


## Puts on a plinth what Lumi has found of it.
func _dress(x: Dictionary) -> void:
	var top: Node3D = (plinths[str(x["id"])] as Node3D).get_node("Top")
	for c: Node in top.get_children():
		c.free()
	var prog: Vector2i = progress(x)
	if str(x["kind"]) == "egg_parts":
		var prop: String = str(x["prop"])
		gnome_bed = EggDisplay.make(str(x["ref"]), prog.y, "", func(i: int) -> Node3D: return EggProps.build(prop, i), 0.17, 0.6)
		gnome_bed.refresh(Codex.kept_parts(str(x["ref"])))
		_strip_colliders(gnome_bed)
		top.add_child(gnome_bed)
		return
	if prog.x == 0:
		return
	if str(x["kind"]) == THINGS:
		var all_ := MeshInstance3D.new()
		all_.name = "Things"
		all_.mesh = _stepped(str(x["planet"]))
		all_.visibility_range_end = 50.0
		top.add_child(all_)
		return
	var made: Node3D = _piece(x, prog)
	var item := MeshInstance3D.new()
	item.name = str(made.name) if made.name != &"" else str(x["id"]).to_pascal_case()
	var baked: MuseumHall.Baked = MuseumHall.bake(made)
	item.mesh = baked.mesh()
	made.free()
	var room := Vector3(0.8, 0.95, 0.72)
	if str(x["kind"]) in ["treasure", "relic"]:
		room = Vector3(0.6, 0.5, 0.52)  # under its glass
	item.transform = baked.fitted(room, 1.7)
	item.visibility_range_end = 50.0
	top.add_child(item)


## A planet's things on a small stair, a place for each, the first base in front.
static func _stepped(planet_: String) -> ArrayMesh:
	var ids: Array[String] = thing_ids(planet_)
	var cols: int = maxi(2, ceili(sqrt(ids.size() * 1.25)))
	var lines: int = ceili(ids.size() / float(cols))
	var pitch := Vector2(0.96 / cols, 0.86 / lines)
	var stair := Node3D.new()
	for i: int in lines:
		var high: float = 0.04 + i * 0.1
		stair.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.98, high, pitch.y)), DecorProps.paint(MuseumHall.GRAPHITE, 0.6),
			Vector3(0, high * 0.5, 0.43 - (i + 0.5) * pitch.y)))
	var parts: Array = [[MuseumHall.bake(stair), Transform3D.IDENTITY]]
	stair.free()
	for i: int in ids.size():
		var line: int = int(i / float(cols))
		var wide: int = mini(cols, ids.size() - line * cols)
		if not Treasures.is_found(ids[i]):
			continue
		var at := Vector3((i % cols - (wide - 1) * 0.5) * pitch.x, 0.04 + line * 0.1, 0.43 - (line + 0.5) * pitch.y)
		var m: MuseumHall.Baked = _small_thing(ids[i])
		parts.append([m, Transform3D(Basis(), at) * m.fitted(Vector3(pitch.x - 0.02, 0.26, pitch.y - 0.02), 1.0)])
	return MuseumHall.joined(parts)


static func _strip_colliders(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CollisionObject3D:
			c.queue_free()
		else:
			_strip_colliders(c)


static var _still: StandardMaterial3D


## The old TV's glass in the hall: still, softly lit static. It has a texture, so bake() leaves it a
## surface of its own.
static func _still_glass() -> StandardMaterial3D:
	if _still == null:
		_still = VisionTvs.snow_glass((load(VisionTvs.MODEL) as Mesh).surface_get_material(VisionTvs.PICTURE))
		_still.emission_energy_multiplier = 0.6
	return _still


## A find as it was in the world, before it is baked and fitted to its plinth.
func _piece(x: Dictionary, prog: Vector2i) -> Node3D:
	var prop: String = str(x.get("prop", ""))
	if str(x["kind"]) == "treasure":
		return TreasureProps.build(prop)
	if prop != "":
		return EggProps.build(prop, 0)
	var n := Node3D.new()
	n.name = str(x["id"]).to_pascal_case()
	match str(x["kind"]):
		"visions":
			var set_ := EggProps.mesh(load(VisionTvs.MODEL), null)
			set_.set_surface_override_material(0, load(VisionTvs.CABINET))
			set_.set_surface_override_material(VisionTvs.PICTURE, _still_glass())
			n.add_child(set_)
		"ferry":
			var have: Array[String] = ferry_found()
			for d: Dictionary in FieldRelics.catalog():
				if not str(d["id"]) in have:
					continue
				var stand: Node3D = FieldRelics.model(str(d["id"]))
				var item: Node3D = stand.get_node("Lens")
				stand.remove_child(item)
				stand.free()
				var i: int = FieldRelics.catalog().find(d)
				item.position = Vector3(-0.36 + (i % 2) * 0.72, 0.18, -0.32 + int(i / 2.0) * 0.64)
				n.add_child(item)
		"relic":
			var own := TreasureProps.build(str(x["ref"]))
			if own.has_meta("made"):
				n.free()
				return own
			own.free()
			var col: Color = Color.html(str(x.get("color", "#a0e0ff")))
			var cut := TreasureProps.mat(col.lerp(Color(0.5, 0.5, 0.5), 0.15), 0.12, 0.6)
			match str(x.get("cut", "")):
				"lens":
					n.add_child(EggProps.mesh(ProcMesh.cyl(0.17, 0.17, 0.035, 28), cut, Vector3(0, 0.34, 0), Vector3(74, 0, 0)))
				"pearl":
					n.add_child(EggProps.mesh(ProcMesh.sphere(0.13, 24, 14), cut, Vector3(0, 0.31, 0)))
				"ice":
					for k: int in 5:
						n.add_child(EggProps.mesh(ProcMesh.cyl(0.0, 0.05 - k * 0.004, 0.36 - k * 0.045, 6), cut, Vector3(cos(k * 1.9) * 0.05 * signf(k), 0.36 - k * 0.02, sin(k * 1.9) * 0.05 * signf(k)), Vector3(k * 7.0, k * 50.0, -k * 6.0)))
				_:
					n.add_child(EggProps.mesh(ProcMesh.cyl(0.12, 0.17, 0.12, 4), cut, Vector3(0, 0.12, 0), Vector3(0, 45, 0)))
					n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.46, 0.06, 0.34)), DecorProps.wood(Color(0.34, 0.24, 0.17)), Vector3(0, 0.03, 0)))
					return n
			n.add_child(EggProps.mesh(ProcMesh.cyl(0.06, 0.13, 0.17, 16), Mats.metal("brass"), Vector3(0, 0.085, 0)))
			for k: int in 3:
				var a: float = TAU * k / 3.0
				n.add_child(EggProps.strut(Vector3(cos(a) * 0.05, 0.15, sin(a) * 0.05), Vector3(cos(a) * 0.12, 0.3, sin(a) * 0.12), 0.01, Mats.metal("brass")))
		_:
			# A tray with one sliver of memory glass for each find.
			n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.95, 0.05, 0.8)), DecorProps.paint(MuseumHall.GRAPHITE, 0.6), Vector3(0, 0.025, 0)))
			var cols := maxi(1, ceili(sqrt(float(prog.y) * 1.2)))
			var lines := ceili(float(prog.y) / cols)
			var glass := TreasureProps.mat(Color(0.66, 0.78, 0.8), 0.15, 0.6)
			for i: int in mini(prog.x, prog.y):
				var px := (i % cols - (cols - 1) * 0.5) * 0.84 / cols
				var pz := (int(i / float(cols)) - (lines - 1) * 0.5) * 0.68 / lines
				n.add_child(EggProps.mesh(ProcMesh.cyl(0.004, minf(0.045, 0.3 / cols), 0.16 + 0.05 * (i % 3), 4), glass, Vector3(px, 0.13, pz), Vector3(0, 37.0 * i, 6.0 - 4.0 * (i % 4))))
	return n


# --- Cases and walls ----------------------------------------------------------------------------

## A case has a place for every find, filled or not. Its finds come in bays of a few to one mesh, so
## a new one only redoes its own bay.
func _build_case(hall: Node3D, x: Dictionary) -> void:
	var id: String = str(x["id"])
	var kind: String = str(x["kind"])
	var p := Node3D.new()
	p.name = "Plinth_" + id
	hall.add_child(p)
	plinths[id] = p
	if kind == "cds":
		p.position = Vector3(0, MuseumHall.FLOOR, -_depth + MuseumHall.WALL_T)
		_name_plate(p, x, Vector3(0, 1.08, 0.02), 0.0)
	else:
		var side: float = 1.0 if kind == "trinkets" else -1.0
		var c: Vector3 = MuseumHall.case_span(_w, _depth, side)
		p.position = Vector3(c.x + side * MuseumHall.CASE_D * 0.5, 0, (c.y + c.z) * 0.5)
		_name_plate(p, x, Vector3(-side * (MuseumHall.CASE_D * 0.5 + 0.016), 0.4, 0), -side * 90.0)
		if side < 0.0 and not _has_kind("trinkets"):
			var q: Vector3 = MuseumHall.case_span(_w, _depth, 1.0)
			_name_plate(p, x, Vector3(q.x - 0.016 - p.position.x, 0.4, 0), -90.0)
	var slots: Array = case_slots(kind, _w, _depth, str(x.get("scope", x["planet"] if kind == THINGS else "")))
	var bays: Array = []
	for i: int in range(0, slots.size(), BAY):
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 26.0
		hall.add_child(mi)
		bays.append({"node": mi, "key": "", "slots": slots.slice(i, i + BAY)})
	_bays[id] = bays
	_fill_case(x)


## Every place in a case, hall-local: [{id, at (Transform3D), room (Vector3)}].
static func case_slots(kind: String, w: float, d: float, scope: String = "") -> Array:
	var out: Array = []
	match kind:
		"eggs":
			var ids: Array[String] = egg_ids(scope)
			if scope == "":
				_shelve(out, ids, w, d, -1.0)
			else:  # one world's hall has no trinkets: the curiosities take both cases
				var half: int = ceili(ids.size() * 0.5)
				_shelve(out, ids.slice(0, half), w, d, -1.0)
				_shelve(out, ids.slice(half), w, d, 1.0)
		THINGS:
			var ids: Array[String] = thing_ids(scope)
			var half: int = ceili(ids.size() * 0.5)
			_shelve(out, ids.slice(0, half), w, d, -1.0)
			_shelve(out, ids.slice(half), w, d, 1.0)
		"trinkets":
			var ids: Array = Collection.defs().map(func(t: Dictionary) -> String: return str(t["id"]))
			_shelve(out, ids.filter(func(id: String) -> bool: return not MuseumSmall.is_photo(id)), w, d, 1.0)
			# The photos hang on the back wall, either side of the records.
			var photos: Array = ids.filter(MuseumSmall.is_photo)
			# Four to a row while there is room; the more there are, the smaller they hang.
			var small: float = 1.0
			while int(2.33 / (0.58 * small)) * int((MuseumHall.WALL_H - 1.2) / (0.46 * small)) * 2 < photos.size():
				small -= 0.02
			var cols: int = int(2.33 / (0.58 * small))
			for i: int in photos.size():
				var side: float = -1.0 if i % 2 == 0 else 1.0
				var k: int = int(i / 2.0)
				var at := Vector3(side * (4.76 + (k % cols + 0.5) * 0.58 * small), 1.09 + (int(k / float(cols)) + 0.5) * 0.46 * small, -d + MuseumHall.WALL_T + 0.02)
				out.append({"id": photos[i], "at": Transform3D(Basis.from_scale(Vector3.ONE * small), at), "room": Vector3.ZERO})
		"cds":
			var ids: Array[String] = cd_ids(scope)
			var lines: int = clampi(ceili(ids.size() / 16.0), 1 if ids.size() <= 6 else 2, 4)
			var cols: int = maxi(1, ceili(ids.size() / float(lines)))
			var pitch: float = minf(minf(9.0 / cols, 1.45 / lines), 0.72)
			for i: int in ids.size():
				var row: int = int(i / float(cols))
				var wide: int = mini(cols, ids.size() - row * cols)  # a short last row hangs in the middle
				var at := Vector3((i % cols - (wide - 1) * 0.5) * pitch, 2.86 - (1.45 - lines * pitch) * 0.5 - (row + 0.5) * pitch, -d + MuseumHall.WALL_T + 0.03)
				out.append({"id": ids[i], "at": Transform3D(Basis.from_scale(Vector3(pitch, pitch, 0.35) / 0.35), at), "room": Vector3.ZERO})
	return out


static func _shelve(out: Array, ids: Array, w: float, d: float, side: float) -> void:
	var shelves: int = MuseumHall.CASE_SHELVES.size()
	var c: Vector3 = MuseumHall.case_span(w, d, side)
	var per: int = ceili(ids.size() / float(shelves))
	var pitch: float = (c.y - c.z - 0.3) / maxf(per, 1.0)
	var turn := Basis(Vector3.UP, -side * PI * 0.5)
	for i: int in ids.size():
		# From the top shelf down; on the left case the row starts by the door.
		var shelf: int = shelves - 1 - int(i / float(per))
		var at := Vector3(c.x + side * (MuseumHall.CASE_D * 0.5 - 0.02), MuseumHall.CASE_SHELVES[shelf], c.y - 0.15 - (i % per + 0.5) * pitch)
		out.append({"id": ids[i], "at": Transform3D(turn, at), "room": Vector3(minf(pitch - 0.12, 0.58), 0.44, 0.4)})


static func _in_case(kind: String, id: String) -> bool:
	match kind:
		"eggs": return Codex.kept_curiosity(id)
		"trinkets": return Collection.has(id)
		THINGS: return Treasures.is_found(id)
	return Tunes.is_found(id)


func _fill_case(x: Dictionary) -> void:
	var kind: String = str(x["kind"])
	for bay: Dictionary in _bays[str(x["id"])]:
		var key := ""
		for s: Dictionary in bay["slots"]:
			key += "1" if _in_case(kind, str(s["id"])) else "0"
		if key == bay["key"]:
			continue
		bay["key"] = key
		for s: Dictionary in bay["slots"]:  # the models are the heavy part: one to a job
			var id: String = str(s["id"])
			if kind == "eggs" and _in_case(kind, id) and not _small.has(id):
				_jobs.append(_small_egg.bind(id))
			elif kind == THINGS and _in_case(kind, id) and not _small.has(id):
				_jobs.append(_small_thing.bind(id))
			elif kind == "trinkets" and _in_case(kind, id):
				_jobs.append(MuseumSmall.photo.bind(id, true) if MuseumSmall.is_photo(id) else MuseumSmall.trinket.bind(id))
		_jobs.append(_fill_bay.bind(bay, kind))


func _fill_bay(bay: Dictionary, kind: String) -> void:
	var parts: Array = []
	for s: Dictionary in bay["slots"]:
		var id: String = str(s["id"])
		var have: bool = _in_case(kind, id)
		var at: Transform3D = s["at"]
		if kind == "cds":
			parts.append([MuseumSmall.record(id, have), at])
		elif kind == "trinkets" and MuseumSmall.is_photo(id):
			parts.append([MuseumSmall.photo(id, have), at])
		elif have:
			var m: MuseumHall.Baked = _small_egg(id) if kind == "eggs" else (_small_thing(id) if kind == THINGS else MuseumSmall.trinket(id))
			parts.append([m, at * m.fitted(s["room"], MuseumSmall.most(id) if kind == "trinkets" else 1.2 if kind == THINGS else 1.0)])
		else:
			parts.append([_empty_mark(), at])
	(bay["node"] as MeshInstance3D).mesh = MuseumHall.joined(parts)


## A curiosity as a small copy for its shelf.
static func _small_egg(id: String) -> MuseumHall.Baked:
	if not _small.has(id):
		for e: Dictionary in Codex.egg_defs():
			if str(e["id"]) == id:
				var n: Node3D = EggProps.build(str(e.get("kind", id)), 0)
				_small[id] = MuseumHall.bake(n, true)
				n.free()
	return _small[id]


static func _small_thing(id: String) -> MuseumHall.Baked:
	if not _small.has(id):
		var n: Node3D = TreasureProps.build(str(Treasures.def(id)["kind"]))
		_small[id] = MuseumHall.bake(n, true)
		n.free()
	return _small[id]


## What stands in an empty place: a blank card.
static func _empty_mark() -> MuseumHall.Baked:
	if not _small.has(""):
		var card := EggProps.mesh(ProcMesh.box(Vector3(0.14, 0.09, 0.006)), DecorProps.paint(Color(0.5, 0.48, 0.44), 0.9), Vector3(0, 0.044, 0), Vector3(-14, 0, 0))
		var n := Node3D.new()
		n.add_child(card)
		_small[""] = MuseumHall.bake(n)
		n.free()
	return _small[""]


func _complete_moment() -> void:
	Achievements.check_all()
	EventBus.toast.emit(tr("Every plinth is full. The Museum is complete."), "story")
	Vfx.burst("sparkle", to_global(Vector3(0, 2.4, -4.0)), Color(1.0, 0.85, 0.6))
	Audio.play("chime", 1.0, -4.0)
	if gnome_bed:
		get_tree().create_timer(1.0, false).timeout.connect(func() -> void:
			if is_instance_valid(gnome_bed):
				gnome_bed.salute(world.patch.global_position if world and world.patch else gnome_bed.global_position + Vector3(0, 0, 3)))
	if world and world.get("wren") != null and (world.wren as Wren).lines.has("museum_complete"):
		world.wren.say("museum_complete", 1.0, true)


func _dev_spawn() -> void:
	if world == null or world.patch == null:
		return
	var fwd: Vector3 = global_transform.basis.z
	var p: Vector3 = global_position + fwd * DevHooks.get_f("museum-dist", 3.5) + global_transform.basis.x * DevHooks.get_f("museum-side", 0.0)
	var orbit := world.get("orbit") as SliceOrbit
	if orbit:
		var face := (-fwd).rotated(global_basis.y, DevHooks.get_f("museum-yaw", 0.0))
		world.patch.place_on_sphere(p + global_basis.y * 0.3, face)
		if orbit.cam:
			orbit.cam.reset_frame(face)
	else:
		world.patch.global_position = Vector3(p.x, global_position.y + 0.3, p.z)
		world.patch.rotation.y = atan2(fwd.x, fwd.z)
		world.cam.yaw = world.patch.rotation.y + DevHooks.get_f("museum-yaw", 0.0)
		world.cam.snap()
	print("[museum] Lumi at the Museum (%s), %d / %d exhibits full" % [str(global_position), filled(_list), _list.size()])
