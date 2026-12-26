class_name CrewFinds
extends Treasures
## What the robots turn up while they clean: things to fetch from the first bases to 100%, on every
## planet that has data/planets/<id>/finds.json. When the planet's clean share passes a find's "at", the
## next hex a robot finishes at the base Lumi is at uncovers it. The crew plants a small orange flag
## beside it, one of them waits there for a while, and Lumi fetches it whenever he likes. It never goes
## away, and a save that is already past several shares gets them one after the other.
## They are treasures (treasures.gd): kept in flags.treasures, spots in flags.treasure_spots, shown on the
## Keepsakes shelf. Hosted per base by the hub frame.
##
## finds.json: {"finds": [{"id", "kind", "name", "note", "hint", "reveal": "crew", "at": 0.22}, ...],
##              "set": {"title", "body"}}  in rising order of "at"; the letter opens with the last one.
## Models: planet/planets/<id>/find_props.gd (treasure_props.gd _crew_props).

const FIRST_S: float = 40.0    # quiet after a landing or a load
const GAP_S: float = 150.0     # between two finds
const MOST_WAITING: int = 2    # unfetched finds on a planet; the next one waits its turn
const NEAR_M: float = 18.0     # never right under Lumi's nose
const FAR_M: float = 130.0     # from Lumi, so he can see the flag
const PAD_M: float = 24.0
const REACH_M: float = 200.0   # from the pad: the hub frame wakes at 220 m, so a find is there before Lumi is
const STUCK_S: float = 60.0    # no robot finished a fitting hex for so long: clean ground will do
const WAIT_NEAR_M: float = 60.0
const WAIT_S: float = 75.0     # how long one robot stands by
const REST_S: float = 60.0     # then the crew only works for a while
const FLAG := Color(0.93, 0.42, 0.12)

static var _flag_mesh: ArrayMesh

var _crew_node: SphereCrew
var _gap: float = FIRST_S
var _due_s: float = 0.0
var _fresh: Array[int] = []    # hexes robots finished here lately, newest last
var _guard: Dictionary = {}    # the robot that stands by: {u, e, t}
var _rest: float = 0.0


func setup() -> void:
	planet = _planet_id()
	if world == null or not (world.get("field") is SphereField):
		return
	var spots: Dictionary = _spots()
	for d: Dictionary in crew(planet):
		var id: String = str(d["id"])
		if is_found(id):
			continue
		var p: Dictionary = _saved_spot(spots, id)
		if not p.is_empty():
			_show(p, d)
	if DevHooks.has("treasure-at") and not placed.is_empty():
		_dev_go.call_deferred(DevHooks.get_s("treasure-at", ""))
	_connect_crew()
	if not letter(planet).is_empty():
		_open_letter.call_deferred()  # all found, but the game was closed before the letter came


func _exit_tree() -> void:
	_disconnect_crew()


## The find that is due: the first one past its share that lies nowhere yet. {} when there is none, or
## when enough of them already wait to be fetched.
static func next_due(pid: String, share: float) -> Dictionary:
	var spots: Dictionary = _spots()
	var waiting: int = 0
	var due: Dictionary = {}
	for d: Dictionary in crew(pid):
		if is_found(str(d["id"])):
			continue
		if spots.has(str(d["id"])):
			waiting += 1
		elif due.is_empty() and share >= float(d.get("at", 1.0)):
			due = d
	return due if waiting < MOST_WAITING else {}


static func letter(pid: String) -> Dictionary:
	var tally: Vector2i = crew_tally(pid)
	var s: Dictionary = PlanetFiles.read(pid, "finds.json").get("set", {})
	if s.is_empty() or tally.x < tally.y:
		return {}
	return {"kind": "letter", "header": "A   L E T T E R", "title": TranslationServer.translate(str(s.get("title", ""))),
		"body": TranslationServer.translate(str(s.get("body", "")))}


static func _spots() -> Dictionary:
	var v: Variant = GameState.flags.get("treasure_spots")
	return v if v is Dictionary else {}


func _process(delta: float) -> void:
	super(delta)
	_gap -= delta
	_rest -= delta
	_tend_guard(delta)
	if _poll < 0.5:
		return  # just after the treasures' own look round, twice a second
	_connect_crew()
	_look(0.5)


func _look(dt: float) -> void:
	if _gap > 0.0 or _busy():
		return
	var d: Dictionary = next_due(planet, _share())
	if d.is_empty():
		_due_s = 0.0
		return
	_due_s += dt
	var cells: PackedInt32Array = _near_cells(_fresh)
	if cells.is_empty() and _due_s > STUCK_S:
		cells = _near_cells(frame_cells)
	if not cells.is_empty():
		uncover(d, cells)


## Puts find d down on one of these clean hexes. False when none of them has a place for it.
func uncover(d: Dictionary, cells: PackedInt32Array) -> bool:
	var f: SphereField = world.get("field")
	var id: String = str(d["id"])
	var avoid: Array[Vector3] = [Vector3.ZERO]
	for spot: Variant in _spots().values():
		if spot is Dictionary and int((spot as Dictionary).get("hub", -1)) == hub_index:
			var a: Array = (spot as Dictionary).get("pos", [])
			if a.size() == 3:
				avoid.append(Vector3(a[0], a[1], a[2]))
	var got: Array[Dictionary] = EasterEggs.plan_spots_cells(self, f, cells, [id], {id: {"min_spawn_dist": PAD_M}}, avoid, f.seed_value + hash(id) + int(cells[-1]))
	if got.is_empty():
		_fresh.clear()
		_due_s = minf(_due_s, STUCK_S * 0.5)  # try other ground in a while
		return false
	var p: Dictionary = got[0]
	var pos: Vector3 = p["pos"]
	var spots: Dictionary = _spots()
	spots[id] = {"hub": hub_index, "hex": int(p["hex"]), "pos": [pos.x, pos.y, pos.z], "yaw": _yaw_to_lumi(pos)}
	GameState.flags["treasure_spots"] = spots
	_named = false  # the shelf names this base (_name_spots)
	_show(_saved_spot(spots, id), d)
	_gap = GAP_S
	_due_s = 0.0
	_rest = 0.0
	_fresh.clear()
	_sfx("find_near", 1.0, -8.0, "chime", 1.2, -14.0)
	var what: String = str(d.get("hint", "The crew turned something up."))  # l10n
	EventBus.toast.emit("%s %s" % [tr(what), tr("Look for the orange flag, %s of you.") % _way_to(pos)], "story")
	if DevHooks.has("treasure-at"):  # dev: with --crew-finds, puts Lumi beside what turns up (--treasure-use presses E)
		_dev_go.call_deferred(id)
	print("[finds] %s turned up at base %d, hex %d" % [id, hub_index, int(p["hex"])])
	return true


func _show(p: Dictionary, d: Dictionary) -> void:
	_spawn(p, d)
	var node: Node3D = placed[-1]["node"]
	var flag := MeshInstance3D.new()
	flag.name = "Flag"
	flag.mesh = _flag()
	flag.position = Vector3(0.75, 0.0, -0.35)
	flag.scale = Vector3.ONE / WORLD_SCALE
	node.add_child(flag)


## A find is on ground that is clean when it's laid; junk never comes back over it.
func _shown(_e: Dictionary) -> bool:
	return true


func _kept(e: Dictionary) -> void:
	_release()
	var id: String = e["id"]
	var d: Dictionary = e["def"]
	_drop(e)
	if not keep(id):
		return
	_gap = maxf(_gap, GAP_S * 0.4)
	var tally: Vector2i = crew_tally(planet)
	print("[finds] kept %s (%d / %d on %s)" % [id, tally.x, tally.y, planet])
	if not Audio.has_sound("find"):
		Audio.play("chime", 0.9, -10.0)
	EventBus.toast.emit("%s. %s" % [tr(str(d.get("name", id))), tr(str(d.get("note", "")))], "story")
	if tally.x >= tally.y:
		_open_letter.call_deferred()


func _open_letter() -> void:
	var key: String = "crew_finds_set_%s" % planet
	if bool(GameState.flags.get(key, false)):
		return
	var dv: DocumentView = await _letter_reader(4.0)
	if dv == null:
		return
	var doc: Dictionary = letter(planet)
	if doc.is_empty() or bool(GameState.flags.get(key, false)):
		return
	GameState.flags[key] = true
	var so: Node = world.get("orbit")
	if so != null and so.has_method("set_input"):
		so.call("set_input", false)
	_sfx("find_rare", 1.0, -6.0, "", 1.0, 0.0)
	dv.show_doc(doc)


# --- The crew -----------------------------------------------------------------------------------------

func _connect_crew() -> void:
	var c: SphereCrew = SphereCrew.active
	if c == _crew_node:
		return
	_disconnect_crew()
	if is_instance_valid(c):
		_crew_node = c
		c.cell_cleaned.connect(_on_cell)


func _disconnect_crew() -> void:
	_release()  # _mine still needs the old crew to let its waiting robot go
	if is_instance_valid(_crew_node) and _crew_node.cell_cleaned.is_connected(_on_cell):
		_crew_node.cell_cleaned.disconnect(_on_cell)
	_crew_node = null


func _on_cell(cell: int) -> void:
	if _gap <= 0.0 and cell in frame_cells:
		_fresh.append(cell)
		if _fresh.size() > 12:
			_fresh.pop_front()


## One robot at a time stands by the find while Lumi is near, then goes back to work.
func _tend_guard(delta: float) -> void:
	if not _guard.is_empty():
		_guard["t"] = float(_guard["t"]) - delta
		var u: Dictionary = _guard["u"]
		var e: Dictionary = _guard["e"]
		if not _mine(u) or float(_guard["t"]) <= 0.0 or not (e in placed) or str(u["mode"]) != "idle" or int(u["job"]) >= 0:
			_release()
			return
		u["rescan"] = 2.0
		var b: SphereBot = u["bot"]
		if not b.has_goal():
			b.heading = SphereMath.tangent_dir((e["node"] as Node3D).global_position.normalized() - b.dir, b.dir, b.heading)
		return
	if _rest > 0.0 or _poll < 0.5 or placed.is_empty() or not is_instance_valid(_crew_node):
		return
	var patch: Node3D = world.get("patch")
	for e: Dictionary in placed:
		var at: Vector3 = (e["node"] as Node3D).global_position
		if patch == null or patch.global_position.distance_to(at) > WAIT_NEAR_M:
			continue
		var best: Dictionary = {}
		var best_m: float = WAIT_NEAR_M
		for u: Dictionary in _crew_node.near_units():
			var m: float = (u["bot"] as SphereBot).global_position.distance_to(at)
			if m < best_m and str(u["mode"]) in ["idle", "go"] and str(u["role"]) == "clean" and int(u["bale"]) < 0 and not is_same(u, _crew_node.rescue) \
					and int(u.get("ordered", -1)) < 0:
				best = u
				best_m = m
		if not best.is_empty():
			_stand_by(best, e)
			return


func _stand_by(u: Dictionary, e: Dictionary) -> void:
	var b: SphereBot = u["bot"]
	var node: Node3D = e["node"]
	var up: Vector3 = OrbitUp.up(node.global_position)
	var side: Vector3 = b.global_position - node.global_position
	side = (side - up * side.dot(up)).normalized()
	_crew_node._drop_job(u)  # another robot takes that hex, or this one later
	_crew_node._stop(u)
	u["mode"] = "idle"
	u["rescan"] = 2.0
	b.go_to_point(node.global_position + side * 2.2)
	_guard = {"u": u, "e": e, "t": WAIT_S}


## Still a robot of this crew, with a body.
func _mine(u: Dictionary) -> bool:
	if not is_instance_valid(_crew_node) or u["bot"] == null:
		return false
	var slot: int = int(u["slot"])
	return slot < _crew_node.units.size() and is_same(_crew_node.units[slot], u)


func _release() -> void:
	if _guard.is_empty():
		return
	var u: Dictionary = _guard["u"]
	_guard = {}
	_rest = REST_S
	if _mine(u) and str(u["mode"]) == "idle":
		_crew_node._stop(u)
		u["rescan"] = 0.0


# --- Where --------------------------------------------------------------------------------------------

func _share() -> float:
	if DevHooks.has("crew-finds"):  # dev: --crew-finds=0.5 as if the planet were that clean
		return DevHooks.get_f("crew-finds", 1.0)
	var so: Node = world.get("orbit")
	var globe: OrbitPlanet = so.get("globe") as OrbitPlanet if so != null else null
	return globe.site_manager.planet_fraction() if globe != null and globe.site_manager != null else 0.0


func _busy() -> bool:
	if Loader.active or StoryScene.busy(world):
		return true
	return world.has_method("any_modal_open") and bool(world.call("any_modal_open"))


func _near_cells(from: Variant) -> PackedInt32Array:
	var out := PackedInt32Array()
	var patch: Node3D = world.get("patch")
	var f: SphereField = world.get("field")
	for c: int in from:
		if f.is_water(c) or not f.is_clean(c):
			continue
		var m: float = f.hex_center(c).distance_to(patch.global_position)
		if m > NEAR_M and m < FAR_M and to_local(f.hex_center(c)).length() < REACH_M:
			out.append(c)
	return out


func _yaw_to_lumi(pos: Vector3) -> float:
	var to: Vector3 = to_local((world.get("patch") as Node3D).global_position) - pos
	return atan2(to.x, to.z)


func _way_to(pos: Vector3) -> String:
	var way: Vector3 = pos - to_local((world.get("patch") as Node3D).global_position)
	return tr("%d m %s") % [int(round(way.length() / 10.0)) * 10, WorldEvents.compass_label(way)]


static func _flag() -> ArrayMesh:
	if _flag_mesh != null:
		return _flag_mesh
	var pole := CylinderMesh.new()
	pole.top_radius = 0.022
	pole.bottom_radius = 0.028
	pole.height = 2.1
	pole.radial_segments = 8
	pole.rings = 1
	var cloth := PrismMesh.new()
	cloth.size = Vector3(0.36, 0.55, 0.02)
	_flag_mesh = ArrayMesh.new()
	var parts: Array = [[pole, Transform3D(Basis.IDENTITY, Vector3(0, 1.05, 0)), Color(0.5, 0.5, 0.5)],
		[cloth, Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.29, 1.9, 0)), FLAG]]
	for part: Array in parts:
		var st := SurfaceTool.new()
		st.append_from(part[0], 0, part[1])
		st.commit(_flag_mesh)
		_flag_mesh.surface_set_material(_flag_mesh.get_surface_count() - 1, TreasureProps.mat(part[2], 0.75))
	return _flag_mesh
