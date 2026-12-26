class_name OddFinds
extends Node
## Now and then the trash Lumi scoops himself holds something odd (data/odd_finds.json): it pops out of his
## chest, he holds it up for a few seconds with one thought about it, and it goes to the Lost and found crate
## by the workbench at Landing Yard, for good. The pickup itself is untouched. They come about every eight
## minutes of real scooping, each once, and only while play is free (Banter.hands_free). The left boots are a
## running joke: when the right one turns up at last, the pair waits on a mat beside the crate.
## Not the Museum: these are on no list, pay nothing and are asked for by nobody.
## GameState.flags.odd_finds {w, next, first, order, got, pair}. A find is kept the moment it pops out.
## Dev: --odd-find[=ID] skips the lesson and holds that one up again and again; --odd-shelf[=N] fills the crate
## with the first N, or all (then walk up to it for the pair; --odd-shelf=pair: it stands there already).
##
## Another planet brings finds of its own with one file, data/planets/<id>/odd_finds.json (Ochre's is the
## model), and its save keeps them apart. A planet without the file has none. "finds" is all it must have:
## the times are Verdance's where it sets none. On top of Verdance's keys a find there may have
##   min_share  from which clean share of the planet on (0 to 1)       after   only once that one was found
##   where      "any", a base's number or a name from places(): there it comes first, elsewhere last
##   rarity     common, uncommon or rare: how early it tends to come
##   lumi, juno what one of them adds to `line`                        series  the last one adds its "done"
##   act        it does something, once: act()                         held_m, tray  in his hands: _build()
## "models" names a script with  static model(id) -> Node3D  (foot at y 0, front to +Z, any size) and, only if
## it likes,  act(id, model) -> Tween,  kept(id) -> Node3D (what it came to, for the crate),
## places(world, at) -> Array (names for `where`). Without "models" they are OddProps'.
## A crate board takes a quarter of them, whatever their number (24: six).

const HOME: String = "verdance"
const FILE: String = "odd_finds.json"
const TIMES: Array[String] = ["first_s", "gap_s", "old_save_s", "work_gap_s", "hold_s"]
const RARITY: Dictionary = {"common": 6, "uncommon": 3, "rare": 1}
const FLAG: String = "odd_finds"
const CRATE: String = "OddCrate"
const BOARDS: int = 4
## On the start yard's south edge, four metres from the workbench, facing the yard (site metres).
const SPOT := Vector3(-3.7, 0.07, 9.95)
const MAT_AT := Vector3(0.36, 0.0, 0.42)
const PAIR: Array[String] = ["boot_right", "boot_12"]
const PAIR_NEAR_M: float = 5.0

static var _cfgs: Dictionary = {}  # planet id -> its finds

var world: Node
var planet: String = HOME
var models: GDScript     # the planet's own (null: OddProps')
var crate: Node3D
var held: Held
var rng := RandomNumberGenerator.new()
var _last: float = -1.0
var _made: Node3D        # the next one, built a few seconds ahead
var _made_id: String = ""
var _none_until: float = 0.0  # nothing can come now: not asked again on every piece
var _solo: Dictionary = {}  # id -> node, those that joined the crate since the game was loaded
var _body: StaticBody3D
var _tick: Timer


# --- Data and memory -----------------------------------------------------------------------------

## A planet's finds, {} when it has none.
static func cfg(of: String = HOME) -> Dictionary:
	if not _cfgs.has(of):
		var home: Dictionary = Economy.read_json("res://data/" + FILE)
		var own: Dictionary = home if of == HOME else PlanetFiles.read(of, FILE)
		if not own.is_empty():
			for key: String in TIMES:
				if not own.has(key):
					own[key] = home[key]
		_cfgs[of] = own
	return _cfgs[of]


static func def(id: String, of: String = HOME) -> Dictionary:
	for d: Dictionary in cfg(of).get("finds", []):
		if d["id"] == id:
			return d
	return {}


## The finds of the planet Lumi is on.
func mine() -> Dictionary:
	return cfg(planet)


func find_def(id: String) -> Dictionary:
	return def(id, planet)


static func got() -> Array:
	var s: Variant = GameState.flags.get(FLAG)
	return (s as Dictionary).get("got", []) if s is Dictionary else []


func st() -> Dictionary:
	var s: Variant = GameState.flags.get(FLAG)
	if not s is Dictionary:
		var played: float = float(GameState.stats.get("time_played", 0.0))
		var old: bool = played > float(mine()["first_s"][1])
		s = {"w": 0.0, "next": _between("old_save_s") if old else 0.0, "first": 0.0 if old else _between("first_s"),
			"order": shuffled(), "got": [], "pair": false}
		GameState.flags[FLAG] = s
	return s


func _between(key: String) -> float:
	return rng.randf_range(float(mine()[key][0]), float(mine()[key][1]))


## Every find's id once: the ones with a fixed place on it, the others in a new order each game (the rare
## ones tend to come late).
func shuffled() -> Array:
	var loose: Array = []
	var fixed: Dictionary = {}
	for d: Dictionary in mine()["finds"]:
		if d.has("at"):
			fixed[int(d["at"])] = d["id"]
		else:
			loose.append(d["id"])
	var out: Array = []
	for i: int in (mine()["finds"] as Array).size():
		out.append(fixed[i] if fixed.has(i) else loose.pop_at(_draw(loose)))
	return out


func _draw(ids: Array) -> int:
	var weights: Array = ids.map(func(id: String) -> int: return int(RARITY.get(find_def(id).get("rarity", ""), 1)))
	var n: int = rng.randi() % int(weights.reduce(func(sum: int, w: int) -> int: return sum + w, 0))
	for i: int in ids.size():
		n -= int(weights[i])
		if n < 0:
			return i
	return 0


## The next one to turn up ("" when none can now). What belongs where Lumi is comes first; what belongs to
## another place comes only when nothing else is left, so that all of them can be found anywhere.
func next_id() -> String:
	var order: Array = st()["order"]
	for d: Dictionary in mine()["finds"]:  # one added to the game later
		if not d["id"] in order:
			order.append(d["id"])
	var can: Array = order.filter(func(id: Variant) -> bool: return may_come(str(id)))
	if can.is_empty():
		return ""
	if not got().is_empty() and can.any(func(id: Variant) -> bool: return where_of(str(id)) != "any"):
		var here: Array = _here()
		for id: Variant in can:
			if where_of(str(id)) in here:
				return str(id)
		for id: Variant in can:
			if where_of(str(id)) == "any":
				return str(id)
	return str(can[0])


## Not found yet, and nothing it waits for is missing.
func may_come(id: String) -> bool:
	var d := find_def(id)
	if d.is_empty() or id in got() or (str(d.get("needs", "")) == "juno" and not _juno()):
		return false
	if d.has("after") and not d["after"] in got():
		return false
	return float(d.get("min_share", 0.0)) <= 0.0 or _share() >= float(d["min_share"])


func where_of(id: String) -> String:
	var w: Variant = find_def(id).get("where", "any")
	return str(w) if w is String else str(int(w))


func _juno() -> bool:
	return Glim.is_found()


## How much of the planet is clean, 0 to 1.
func _share() -> float:
	var sites := OrbitSites.of(world)
	return sites.planet_fraction() if sites else 0.0


## The places Lumi is at, for `where`: the number of the base whose land it is, and the planet's own names.
func _here() -> Array:
	var lumi := world.get("patch") as Patch if world else null
	var sites := OrbitSites.of(world)
	if lumi == null or sites == null or sites.sm == null or sites.sm.grid == null:
		return []
	var out: Array = [str(sites.sm.region_at(sites.sm.grid.cell_at(lumi.global_position), sites.sm.nearest))]
	if _can("places"):
		out.append_array(models.call("places", world, lumi.global_position))
	return out


## Whether the planet's models script has this.
func _can(what: String) -> bool:
	return models != null and models.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == what)


## What is thought and said about it, one line after the other: its line, what one of them adds, and the
## word that closes its series.
func beats(id: String) -> Array:
	var d := find_def(id)
	var out: Array = [{"lumi": str(d["line"])}]
	if d.has("lumi"):
		out.append({"lumi": str(d["lumi"])})
	elif d.has("juno") and _juno():
		out.append({"juno": str(d["juno"])})
	for s: Dictionary in mine().get("series", []):
		var open := func(o: Dictionary) -> bool: return o.get("series") == s["id"] and o["id"] != id and not o["id"] in got()
		if s["id"] == d.get("series") and not (mine()["finds"] as Array).any(open):
			out.append({"lumi": str(s["done"])})
	return out


# --- Models ----------------------------------------------------------------------------------------

## How large a planet's own model is in Lumi's hands: its longest side (m).
const HELD_M: float = 0.62
const TRAY := Color(0.25, 0.14, 0.07)


## Which planet's finds these are, and its models.
func use(id: String) -> void:
	planet = id
	var path: String = mine().get("models", "")
	models = load(path) as GDScript if path != "" else null


## The thing on its own, as Lumi holds it up. A planet's own model comes as "Model" in a node of the size
## OddProps' things have. `held_m`: its longest side in his hands. `tray` [left, right, back, front] (m of
## the model): a board under it, for one that needs ground to walk or roll on; the middle is the board's.
func _build(id: String) -> Node3D:
	if models == null:
		return OddProps.build(id)
	var d := find_def(id)
	var n := Node3D.new()
	n.name = "Odd_" + id
	var m: Node3D = models.call("model", id)
	m.name = "Model"
	n.add_child(m)
	var box := bounds(m)
	var s: float = float(d.get("held_m", HELD_M)) / Held.SIZE / maxf(box.get_longest_axis_size(), 0.01)
	var mid := box.get_center()
	if d.has("tray"):
		var t: Array = d["tray"]
		var wide := Vector3(float(t[1]) - float(t[0]), 0.04, float(t[3]) - float(t[2]))
		mid = Vector3(float(t[0]) + float(t[1]), 0.0, float(t[2]) + float(t[3])) * 0.5
		n.add_child(EggProps.mesh(ProcMesh.rounded_box(wide * s, 0.02 * s, 2, TRAY), EggProps.vc(), Vector3(0, -0.02 * s, 0)))
	m.transform = Transform3D(Basis.from_scale(Vector3.ONE * s), -Vector3(mid.x, minf(box.position.y, 0.0), mid.z) * s)
	return n


## The box round a model, in its own frame.
static func bounds(n: Node3D) -> AABB:
	var out := AABB()
	for g: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = _within(g, n) * g.mesh.get_aabb()
		out = b if out.size == Vector3.ZERO else out.merge(b)
	return out


## Where `g` is in the frame of `n`, which it stands in at any depth.
static func _within(g: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	while g != n:
		xf = g.transform * xf
		g = g.get_parent() as Node3D
	return xf


## Places on one board: six, or more on a planet with more finds.
func _across() -> int:
	return maxi(OddProps.ROW, ceili((mine()["finds"] as Array).size() / float(BOARDS)))


## Where place `i` is: OddProps.place(), closer together when a board has more than six.
func _place(i: int) -> Vector3:
	var n: int = _across()
	if n == OddProps.ROW:
		return OddProps.place(i)
	@warning_ignore("integer_division")
	var at := OddProps.place(i / n * OddProps.ROW)
	at.x = (i % n - (n - 1) * 0.5) * OddProps.PLACE_W * OddProps.ROW / n
	return at


## Nobody set them down quite straight.
static func _askew(i: int) -> float:
	return deg_to_rad(float((i * 37) % 17) - 8.0)


## A planet's own thing for place `i` of the crate, as it is after what it did. It fits its place.
func _kept(id: String, i: int) -> Node3D:
	var m: Node3D = models.call("kept" if _can("kept") else "model", id)
	var box := bounds(m)
	var s: float = minf(0.205 * OddProps.ROW / _across() / maxf(box.size.x, 0.01), 0.325 / maxf(box.size.y, 0.01))
	s = minf(s, minf(0.27 / maxf(box.size.z, 0.01), 1.0))
	m.transform = Transform3D(Basis(Vector3.UP, _askew(i)).scaled(Vector3.ONE * s), _place(i)) \
		* Transform3D(Basis(), -Vector3(box.get_center().x, box.position.y, box.get_center().z))
	return m


## A planet's own things as they stand on a board, {place: id}, drawn as one mesh.
func _board(things: Dictionary) -> MeshInstance3D:
	var all: Array = things.keys().map(func(i: int) -> Node3D: return _kept(things[i], i))
	var out := one_mesh(all)
	for m: Node3D in all:
		m.free()
	return out


## Models as one mesh with a surface for each material (the kit's share one).
static func one_mesh(things: Array) -> MeshInstance3D:
	var by: Dictionary = {}  # [material, format, which arrays] -> the arrays
	for m: Node3D in things:
		for g: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
			var xf: Transform3D = m.transform * _within(g, m)
			var made := g.mesh as ArrayMesh
			for s: int in g.mesh.get_surface_count():
				var a: Array = MeshData.plain(g.mesh, s)
				var mat: Material = g.get_active_material(s)
				var bits: int = made.surface_get_format(s) & AutoLod.CUSTOM_BITS if made else 0
				var key: Array = [mat, bits, a.map(func(part: Variant) -> bool: return part != null)]
				if not by.has(key):
					var none: Array = []
					none.resize(Mesh.ARRAY_MAX)
					by[key] = none
				_append(by[key], a, xf)
	var mesh := ArrayMesh.new()
	var out := MeshInstance3D.new()
	out.name = "Things"
	out.mesh = mesh
	for key: Array in by:
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, by[key], [], {}, key[1])
		mesh.surface_set_material(mesh.get_surface_count() - 1, key[0])
	AutoLod.later(mesh, by.values())
	return out


static func _append(to: Array, a: Array, xf: Transform3D) -> void:
	var base: int = (to[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() if to[Mesh.ARRAY_VERTEX] != null else 0
	for k: int in a.size():
		var part: Variant = a[k]
		if part == null:
			continue
		if k == Mesh.ARRAY_VERTEX:
			part = xf * (part as PackedVector3Array)
		elif k == Mesh.ARRAY_NORMAL:
			part = Transform3D(xf.basis.orthonormalized(), Vector3.ZERO) * (part as PackedVector3Array)
		elif k == Mesh.ARRAY_INDEX and base > 0:
			var idx: PackedInt32Array = (part as PackedInt32Array).duplicate()
			for i: int in idx.size():
				idx[i] += base
			part = idx
		if to[k] == null:
			to[k] = part.duplicate()  # what plain() gives may be the mesh's own
		else:
			var have: Variant = to[k]
			have.append_array(part)
			to[k] = have


# --- In play ---------------------------------------------------------------------------------------

static func attach(so: SliceOrbit) -> void:
	if so.sites == null or so.sites.sm == null or cfg(so.sites.sm.planet_id).is_empty():
		return
	var f := OddFinds.new()
	f.name = "OddFinds"
	f.world = so.w
	f.use(so.sites.sm.planet_id)
	so.w.add_child(f)
	if DevHooks.has("odd-shelf"):
		var s := f.st()
		var how := DevHooks.get_s("odd-shelf", "")
		s["got"] = (s["order"] as Array).slice(0, int(how) if int(how) > 1 else (s["order"] as Array).size())
		s["pair"] = how == "pair"
	if not got().is_empty():
		await f._stand_crate(so, false)


func _ready() -> void:
	rng.randomize()
	EventBus.junk_scooped.connect(_on_scooped)
	_tick = Timer.new()
	_tick.timeout.connect(_look)
	add_child(_tick)
	if DevHooks.has("odd-find"):
		_tick.start(1.0)


func _exit_tree() -> void:
	if is_instance_valid(_made):
		_made.free()


func _on_scooped(_type: String, _at: Vector3) -> void:
	var s := st()
	var now: float = float(GameState.stats.get("time_played", 0.0))
	if _last >= 0.0:
		s["w"] = float(s["w"]) + clampf(now - _last, 0.0, float(mine()["work_gap_s"]))
	_last = now
	if held or now < maxf(float(s["first"]), _none_until) or float(s["w"]) < float(s["next"]) - 5.0:
		return
	var id := _made_id if may_come(_made_id) else next_id()  # one that is ready stays the next, wherever he goes
	if id == "":
		_none_until = now + 5.0
		return
	if _made_id != id:  # built on a piece before the one it comes with
		if is_instance_valid(_made):
			_made.free()
		_made = _build(id)
		_made_id = id
		return
	if float(s["w"]) >= float(s["next"]) and free_now():
		find(id)


## Play is free and nobody has the message bar.
func free_now() -> bool:
	var talk := world.get_node_or_null("Banter") as Banter if world else null
	var bar := Subtitles.current
	return talk != null and talk.hands_free() and talk.playing.is_empty() and is_instance_valid(bar) and bar.story_toast_ready()


## `id` turns up: Lumi's from this moment on.
func find(id: String) -> void:
	keep(id)
	print("[odd] find: %s at %.1f min" % [id, float(GameState.stats.get("time_played", 0.0)) / 60.0])
	_show(id)


func keep(id: String) -> void:
	var s := st()
	if not id in (s["got"] as Array):
		(s["got"] as Array).append(id)
	s["next"] = float(s["w"]) + _between("gap_s")
	if find_def(id).has("hushes"):
		Banter.mark_seen(str(find_def(id)["hushes"]))


func _show(id: String) -> void:
	var lumi := world.get("patch") as Patch if world else null
	if lumi == null:
		return
	held = Held.new()
	held.id = id
	held.finds = self
	if _made_id == id and is_instance_valid(_made):
		held.thing = _made
	else:
		if is_instance_valid(_made):
			_made.free()
		held.thing = _build(id)
	_made = null
	_made_id = ""
	held.beats = beats(id)
	lumi.add_child(held)


## Lumi let go of it: it stands in the crate now.
func _shown(id: String, thing: Node3D) -> void:
	held = null
	if not is_inside_tree():
		return
	if crate == null:
		await _stand_crate(world.get("orbit") as SliceOrbit, true)
	if crate == null or _solo.has(id):
		thing.queue_free()
		return
	_put(id, thing)
	if id == "boot_right":
		_watch()


# --- The crate ----------------------------------------------------------------------------------------

func place_of(id: String) -> int:
	return got().find(id)


func crate_xf(so: SliceOrbit) -> Transform3D:
	return (so.yard_slot("bench", Vector3.ZERO)[0] as Node3D).global_transform * Transform3D(Basis(Vector3.UP, PI), SPOT)


func _stand_crate(so: SliceOrbit, now: bool) -> void:
	if crate or so == null or so.globe == null or so.globe.site_manager == null or so.globe.site_manager.prefab(0) == null:
		return
	crate = OddProps.build("crate")
	crate.name = CRATE
	world.add_child(crate)
	crate.global_transform = crate_xf(so)
	_body = StaticBody3D.new()
	_body.collision_layer = 0
	_body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.shape = PropColliders.box_shape(Vector3(OddProps.PLACE_W * OddProps.ROW + 0.12, 1.9, OddProps.DEEP + 0.06))
	cs.position.y = 0.95
	_body.add_child(cs)
	crate.add_child(_body)
	_watch()
	if now:
		if not Settings.reduced_motion:
			crate.scale = Vector3(1, 0.05, 1)
			crate.create_tween().tween_property(crate, "scale", Vector3.ONE, 0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Audio.play_at("thunk", crate.global_position, 0.9, -8.0, 0.04, "", 8.0, 40.0)
	else:
		# What stands there already is one mesh a board, but for the two boots of the pair.
		var all := got()
		for tier: int in BOARDS:
			var row: Dictionary = {}
			for i: int in range(tier * _across(), mini((tier + 1) * _across(), all.size())):
				if not str(all[i]) in PAIR and not find_def(str(all[i])).is_empty():
					row[i] = str(all[i])
			if not row.is_empty():
				await BuildBudget.check("odd finds")
				if is_instance_valid(crate):
					crate.add_child(_board(row) if models else OddProps.shelf(row))
		if st()["pair"]:
			_stand_pair(false)
		else:
			for id: String in PAIR:
				if id in all:
					_put(id, OddProps.build(id))
	_far_off(crate)
	print("[odd] crate: %d in it%s" % [got().size(), ", the pair by it" if st()["pair"] else ""])


## Nothing of it is drawn from across the town.
func _far_off(n: Node) -> void:
	for g: Node in n.find_children("*", "MeshInstance3D", true, false):
		(g as MeshInstance3D).visibility_range_end = 60.0


func _put(id: String, thing: Node3D) -> void:
	var i: int = maxi(place_of(id), 0)
	if models:
		thing.queue_free()
		_solo[id] = _board({i: id})  # one mesh too: a house of cards is sixteen
		crate.add_child(_solo[id])
		_far_off(crate)
		return
	if thing.get_parent():
		thing.reparent(crate, false)
	else:
		crate.add_child(thing)
	thing.transform = Transform3D(Basis(Vector3.UP, _askew(i)).scaled(Vector3.ONE * OddProps.shelf_scale(OddProps.kit(id))), _place(i))
	var a := thing.get_node_or_null("Anim") as Node3D
	if a:
		a.transform = Transform3D(Basis.from_scale(OddProps.kit(id).anim_rest), OddProps.kit(id).anim_at)
		(a as MeshInstance3D).material_override = EggProps.vc()
	_solo[id] = thing
	_far_off(thing)


func _watch() -> void:
	if _tick.is_stopped():
		_tick.start(1.0)


## Once a second, only while something waits for Lumi: the crate turns solid when he does not stand in it, and
## the pair is put together when he comes by.
func _look() -> void:
	var lumi := world.get("patch") as Patch
	if lumi == null or Loader.active:
		return
	if DevHooks.has("odd-find"):
		_dev()
		return
	var off: float = lumi.global_position.distance_to(crate.global_position) if crate else INF
	var solid: bool = crate == null or _body.collision_layer != 0
	if not solid and off > 1.9:
		_body.collision_layer = PhysLayers.PROP
		(world.get("orbit") as SliceOrbit)._queue_home_obstacles()
		solid = true
	var waits: bool = _solo.has("boot_right") and _solo.has("boot_12") and not st()["pair"]
	if waits and held == null and off < PAIR_NEAR_M and off > 1.2 and free_now():
		st()["pair"] = true
		_stand_pair(true)
		waits = false
	if solid and not waits:
		_tick.stop()


## The right boot beside a left one, on a mat, for whoever needs them.
func _stand_pair(now: bool) -> void:
	var mat := OddProps.build("mat")
	crate.add_child(mat)
	mat.position = MAT_AT
	_far_off(mat)
	for k: int in 2:
		var id: String = PAIR[k]
		var b: Node3D = _solo.get(id)
		if b == null:
			b = OddProps.build(id)
			crate.add_child(b)
			_solo[id] = b
			_far_off(b)
		var to := MAT_AT + Vector3(-0.085 + 0.17 * k, 0.02, -0.03)
		if not now or Settings.reduced_motion:
			b.transform = Transform3D(Basis(), to)
			continue
		var from := b.position
		var tw := b.create_tween()
		tw.tween_interval(0.4 + 0.55 * k)
		tw.tween_method(func(t: float) -> void:
			b.position = from.lerp(to, t) + Vector3(0, sin(PI * t) * 0.3, 0.35 * sin(PI * t))
			, 0.0, 1.0, 0.55).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(b, "scale", Vector3.ONE, 0.55)
		tw.parallel().tween_property(b, "rotation", Vector3.ZERO, 0.55)
		tw.tween_callback(func() -> void: Audio.play_at("thud", b.global_position, 1.5 + 0.2 * k, -12.0, 0.02, "", 8.0, 40.0))
	if now:
		print("[odd] the pair")
		var talk := world.get_node_or_null("Banter") as Banter
		if talk:
			talk.say(str(cfg()["pair"]["line"]))
		var lumi := world.get("patch") as Patch
		if lumi and lumi.model:
			lumi.model.set_happy(1.0)
			get_tree().create_timer(4.0).timeout.connect(func() -> void:
				if is_instance_valid(lumi):
					lumi.model.set_happy(0.5))


func _dev() -> void:
	var lesson := world.get("tutorial") as Tutorial
	if lesson and not lesson.done():
		lesson.skip()
	if held == null and free_now():
		var id := DevHooks.get_s("odd-find", "")
		if find_def(id).is_empty():
			id = next_id()
		find(id if id != "" else str(mine()["finds"][0]["id"]))


# --- In his hands ------------------------------------------------------------------------------------

## The thing over Lumi's head: out of the chest, a turn, still while it is read, then off to the crate.
class Held:
	extends Node3D

	const RISE_S: float = 0.55
	const ACT_S: float = 1.1
	const GO_S: float = 0.8
	const SEEN_S: float = 4.9  # held at least so long, for one that does something
	const LONG_S: float = 10.0  # and no longer for a second line: that one can be read without it
	const SIZE: float = 1.7

	var id: String
	var beats: Array      # what is thought and said, as Banter plays it
	var thing: Node3D
	var finds: OddFinds
	var t: float = 0.0
	var hold: float = 3.0
	var _said: bool = false
	var _acted: bool = false
	var _going: bool = false
	var _from := Vector3.ZERO
	var _to := Vector3.ZERO
	var _done: bool = false

	func _ready() -> void:
		name = "OddFind"
		top_level = true
		add_child(thing)
		var read: float = -0.3
		for b: Dictionary in beats:
			read += Banter.read_s(tr(str(b.values()[0])))
		hold = maxf(float(finds.mine()["hold_s"]), read if beats.size() == 1 else minf(read, LONG_S))
		if finds.find_def(id).has("act"):
			hold = maxf(hold, SEEN_S)
		Audio.play("pop", 0.9, -12.0)
		_process(0.0)

	func _exit_tree() -> void:
		_let_go()

	func _let_go() -> void:
		if _done:
			return
		_done = true
		if is_instance_valid(finds) and finds.is_inside_tree() and is_instance_valid(thing) and not is_queued_for_deletion() and is_inside_tree():
			remove_child(thing)
			thing.transform = Transform3D.IDENTITY
			finds._shown(id, thing)
		elif is_instance_valid(finds):
			finds.held = null

	func _process(delta: float) -> void:
		var lumi := get_parent() as Patch
		if lumi == null or _done:
			return
		t += delta
		var up: Vector3 = lumi.up()
		var side: float = 0.0 if lumi.carried.is_empty() else 0.62  # beside the bales on his back
		var over: Vector3 = lumi.global_position + up * 1.42 + lumi.global_basis.x * side
		var cam := get_viewport().get_camera_3d()
		var to_cam: Vector3 = (cam.global_position - over) if cam else lumi.global_basis.z
		to_cam = (to_cam - up * to_cam.dot(up)).normalized()
		if to_cam.length() < 0.5:
			to_cam = lumi.global_basis.z
		var facing := Basis(up.cross(to_cam).normalized(), up, to_cam)
		var calm: bool = Settings.reduced_motion
		var rise: float = clampf(t / RISE_S, 0.0, 1.0)
		var ease_: float = 1.0 - pow(1.0 - rise, 3.0)
		var turn: float = 0.0 if calm else -TAU * pow(1.0 - clampf(t / 1.0, 0.0, 1.0), 2.0) + sin(maxf(t - 1.0, 0.0) * 1.5) * 0.4
		var at: Vector3 = lumi.model.chest_world().lerp(over, ease_) + up * (0.0 if calm else sin(t * 2.2) * 0.02 * rise)
		var s: float = SIZE * lerpf(0.15, 1.0, ease_)
		if not _said and t > RISE_S:
			_said = true
			var talk := finds.world.get_node_or_null("Banter") as Banter
			if talk:
				talk.say(str(beats[0]["lumi"]), beats.slice(1))
		if not _acted and t > ACT_S:
			_acted = true
			_act(lumi, calm)
		if t > RISE_S + hold and not _going:
			_going = true
			_from = at
			Audio.play("whoosh", 1.4, -20.0)
		if _going:
			var k: float = clampf((t - RISE_S - hold) / GO_S, 0.0, 1.0)
			var near: bool = finds.crate != null and finds.crate.global_position.distance_to(_from) < 14.0
			if near:
				_to = finds.crate.to_global(finds._place(maxi(finds.place_of(id), 0)))
			else:  # away over the roofs, towards the yard
				var so := finds.world.get("orbit") as SliceOrbit
				var home: Vector3 = finds.crate_xf(so).origin - _from if so else up
				_to = _from + (home - up * home.dot(up)).normalized() * 7.0 + up * 3.5
			at = _from.lerp(_to, k * k) + up * sin(PI * k) * 0.7
			s = lerpf(SIZE, 0.8 if near else 0.04, k * k)
			if k >= 1.0:
				_let_go()
				queue_free()
				return
		global_transform = Transform3D(facing * Basis(Vector3.UP, turn) * Basis.from_scale(Vector3.ONE * s), at)
		# A film, a screen or a flight has the player: it is in the crate already.
		if lumi.cine_hold or Loader.active or not lumi.is_visible_in_tree():
			_let_go()
			queue_free()

	## What some of them do, once.
	func _act(lumi: Patch, calm: bool) -> void:
		if finds.models:  # a planet's own: its ids may be Verdance's too
			_act_own(calm)
			return
		var a := thing.get_node_or_null("Anim") as MeshInstance3D
		var tw := thing.create_tween()
		tw.tween_interval(0.01)
		match id:
			"umbrella":
				Audio.play("whoosh", 1.5, -14.0)
				tw.tween_property(a, "scale", Vector3.ONE, 0.01 if calm else 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
				tw.tween_interval(hold - 1.6)
				tw.tween_property(a, "scale", OddProps.kit(id).anim_rest, 0.3)
			"clock":
				Audio.play("phone_ring", 1.7, -15.0, 0.0)
				if not calm:
					for i: int in 14:
						tw.tween_property(thing, "rotation:z", 0.09 if i % 2 else -0.09, 0.045)
					tw.tween_property(thing, "rotation:z", 0.0, 0.05)
			"chicken":
				for i: int in 2:
					tw.tween_callback(func() -> void: Audio.play("quack", 1.75 + 0.15 * i, -10.0))
					if not calm:
						tw.tween_property(a, "scale", Vector3(1.22, 0.72, 1.22), 0.09)
						tw.tween_property(a, "scale", Vector3.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
					tw.tween_interval(0.35)
			"card":
				OddBales.sing(tw, self, 1.6, -13.0)
			"bell":
				Audio.play("ding", 1.6, -9.0)
				if not calm:
					tw.tween_property(a, "position:y", 0.085, 0.05)
					tw.tween_property(a, "position:y", 0.1, 0.12)
			"toy":
				for i: int in 6:
					tw.tween_callback(func() -> void: Audio.play("tick", 1.2 if i % 2 else 1.05, -14.0))
					if not calm:
						tw.tween_property(a, "rotation:z", 0.14 if i % 2 else -0.14, 0.2)
					tw.tween_interval(0.08)
				tw.tween_property(a, "rotation:z", 0.0, 0.1)
			"bulb":
				Audio.play("click", 1.3, -14.0)
				a.material_override = Mats.lamp(Color(1.0, 0.82, 0.5), 1.6)
			"door":
				for i: int in 3:
					tw.tween_callback(func() -> void: Audio.play("thunk", 1.9, -13.0, 0.01))
					tw.tween_interval(0.16)
			"remote":
				Audio.play("click", 1.0, -10.0)
				_street_lamp(lumi, calm)
			"boot_right":
				Audio.play("chime", 1.0, -13.0)
				lumi.model.set_happy(1.0)
				tw.tween_interval(3.0)
				tw.tween_callback(func() -> void:
					if is_instance_valid(lumi):
						lumi.model.set_happy(0.5))

	## With less motion set it shows at once what it comes to.
	func _act_own(calm: bool) -> void:
		var m := thing.get_node("Model") as Node3D
		if not finds.find_def(id).has("act"):
			return
		if not calm and finds._can("act"):
			finds.models.call("act", id, m)
		elif calm and finds._can("kept"):
			var after: Node3D = finds.models.call("kept", id)
			after.transform = m.transform
			thing.add_child(after)
			m.queue_free()

	## The nearest lamp that is on goes off, on, off and on again.
	func _street_lamp(lumi: Patch, calm: bool) -> void:
		var best: Light3D = null
		var d: float = 60.0
		for n: Node in get_tree().get_nodes_in_group(YardArt.NIGHT_GROUP):
			var l := n as Light3D
			if l and l.is_visible_in_tree() and l.global_position.distance_to(lumi.global_position) < d:
				d = l.global_position.distance_to(lumi.global_position)
				best = l
		if best == null or calm:
			return
		var tw := best.create_tween()
		for on: bool in [false, true, false, true]:
			tw.tween_callback(func() -> void: best.visible = on)
			tw.tween_interval(0.55)
