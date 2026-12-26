class_name LateWorks
extends Node3D
## [late works] Big things to buy late on planets 2 to 5, in stages (docs/LATE_WORKS.md,
## data/late_works.json): a landmark, a grand base upgrade and a ride for Lumi. Optional: no
## share of the 100%, no income, no timer. Only Rime's card asks for one (planet/planets/rime/tales/wish.gd).
## They open once every base of the planet's story is awake. Each then has a drawing board on the
## home pad (E buys the first stage); later stages are bought at the work itself or, like the first,
## from the workbench (Upgrades, Base: rows()). A purchase is paid and saved first; then a short film
## shows the new stage rise, as soon as no screen is open. A quit during it keeps the purchase.
## State: GameState.flags["late_works"] = {work id: stages bought}, in the planet's own world save.
## Dev: --walk-late-works[=reload|trip], --late-works-shots=DIR, --late-works-beauty=DIR, --late-works-clip=DIR, --late-works-probe (tools/walk_late_works.gd),
## --late-works=night_sun:4,palm_house:2 (these stand from the start), --late-works-open.

const PATH := "res://data/late_works.json"
const FLAG := "late_works"
const SEEN := "late_works_seen"    ## Lumi stood before every drawing on the pad, or built from it
const SEEN_IDS := "late_works_seen_ids"  ## which of them so far
const SEEN_M := 4.0
const SEEN_LOOKS := 4                ## looks in a row (CHECK_S apart): running past the boards is not seeing them
const OPEN := "late_works_open"    ## stays open once it was
const TOLD := "late_works_told"
const RIDE := "res://systems/late/late_ride.gd"
const CHECK_S := 0.5
const CALM_S := 6.0
const NEAR_M := 1500.0             ## a work stands in the world this close to Lumi
const FAR_M := 1800.0
const REACH := 3.2
const APRON_M := 4.0               ## ground before the console kept free of trash
const RISE_S := 3.2

static var _cfg: Dictionary = {}

var world: Node
var works: Dictionary = {}         ## id -> {def, frame: Transform3D, root: Node3D, body, stage, ride}
var filming := false
var _boards: Dictionary = {}       ## id -> LateBoard
var _films: Array[Dictionary] = [] ## purchases not shown yet: {id, stage}
var _t := 0.0
var _calm := 0.0
var _night := -1.0
var _seen_looks: Dictionary = {}  ## id -> looks in a row with Lumi beside its board


# --- Data and rules ---------------------------------------------------------------------------

static func planet_cfg(planet: String = "") -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json(PATH)
	return (_cfg.get("planets", {}) as Dictionary).get(planet if planet != "" else PlanetCfg.current_or("verdance"), {})


static func defs(planet: String = "") -> Array:
	return planet_cfg(planet).get("works", [])


static func def(id: String, planet: String = "") -> Dictionary:
	for d: Dictionary in defs(planet):
		if str(d["id"]) == id:
			return d
	return {}


static func state() -> Dictionary:
	var v: Variant = GameState.flags.get(FLAG)
	if not v is Dictionary:
		v = {}
		GameState.flags[FLAG] = v
	return v


## Stages bought of a work, never more than the data has.
static func stage(id: String) -> int:
	return clampi(int(state().get(id, 0)), 0, stages(id).size())


static func stages(id: String) -> Array:
	return def(id).get("stages", [])


static func next_stage(id: String) -> Dictionary:
	var all: Array = stages(id)
	return all[stage(id)] if stage(id) < all.size() else {}


static func cost(id: String) -> Dictionary:
	return next_stage(id).get("cost", {})


## Every base of the planet's story is awake (or has been).
static func is_open(planet: String = "") -> bool:
	var pid: String = planet if planet != "" else PlanetCfg.current_or("verdance")
	if defs(pid).is_empty():
		return false
	if GameState.flags.get(OPEN, false) or not state().is_empty() or DevHooks.has("late-works-open"):
		return true
	var want: Variant = (planet_cfg(pid).get("opens", {}) as Dictionary).get("bases", "main")
	var need: int = HubPlan.main_total(pid) if want is String else int(want)
	if HubPlan.restored_main(pid) < need:
		return false
	GameState.flags[OPEN] = true
	return true


## The work can be had now, money aside.
static func offered(id: String) -> bool:
	if not is_open() or next_stage(id).is_empty():
		return false
	var needs: Dictionary = def(id).get("needs", {})
	return needs.is_empty() or stage(str(needs["work"])) >= int(needs["stage"])


static func of(w: Node) -> LateWorks:
	return w.get_node_or_null("LateWorks") as LateWorks if w else null


# --- In the world -----------------------------------------------------------------------------

static func attach(w: Node) -> LateWorks:
	if w == null or defs().is_empty() or not w.get("orbit") is SliceOrbit:
		return null
	if of(w) != null:
		return of(w)
	var n := LateWorks.new()
	n.name = "LateWorks"
	n.world = w
	w.add_child(n)
	n._setup()
	return n


func _setup() -> void:
	for bit: String in DevHooks.get_s("late-works", "").split(",", false):
		state()[bit.get_slice(":", 0)] = maxi(int(bit.get_slice(":", 1)), stage(bit.get_slice(":", 0)))
	for d: Dictionary in defs():
		var id: String = str(d["id"])
		works[id] = {"def": d, "frame": frame_at(d["pos"]), "root": null, "body": null, "stage": 0, "ride": null}
		if stage(id) > 0:
			_clear_ground(id, false)
			_saw(id)
	if ["walk-late-works", "late-works-shots", "late-works-probe", "late-works-beauty", "late-works-clip"].any(DevHooks.has):
		var dev: Node = (load("res://tools/walk_late_works.gd") as GDScript).new()
		dev.set("late", self)
		add_child(dev)
	_look()


func _orbit() -> SliceOrbit:
	return world.get("orbit") as SliceOrbit


## The ground at pos metres (x, z) from the middle of the home pad, turned so that +Z looks at the pad.
func frame_at(pos: Array) -> Transform3D:
	var globe: Node3D = _orbit().globe
	var home: Transform3D = globe.sites[0]["transform"]
	var dir: Vector3 = (home * Vector3(float(pos[0]), 0.0, float(pos[1]))).normalized()
	var z: Vector3 = (home.origin.normalized() - dir).slide(dir)
	z = z.normalized() if z.length() > 0.0001 else SphereGrid.frame(dir).z
	return Transform3D(Basis(dir.cross(z), dir, z), globe.terrain.ground(dir))


## Where a work's next stage is bought: before the model, or its board on the pad.
func desk(id: String) -> Transform3D:
	var d: Dictionary = works[id]["def"]
	if stage(id) == 0:
		return frame_at(d["board"])
	var root: Node3D = works[id]["root"]
	var at := Vector3(0, 0, float(d["size"][1]) * 0.5 + 2.0)
	if is_instance_valid(root):
		at = root.get_meta("console", at)
	var xf: Transform3D = works[id]["frame"]
	var p: Vector3 = xf * at
	p = _orbit().globe.terrain.ground(p.normalized())
	return Transform3D(xf.basis, p)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = CHECK_S
	_look()
	_dim()
	if filming:
		return
	if not _films.is_empty():
		if _screen_free():
			_film(_films.pop_front())
		return
	_tell()


func _screen_free() -> bool:
	return world.get("building") != true and not Loader.busy() and not get_tree().paused and not _orbit().any_screen_open() \
		and not SaveManager.in_flight() and not StoryScene.busy(world)


## Builds what is near and not there, frees what is far, and keeps the boards.
func _look() -> void:
	var lumi := world.get("patch") as Node3D
	if lumi == null or not lumi.is_inside_tree():
		return
	for id: String in works:
		var w: Dictionary = works[id]
		var away: float = lumi.global_position.distance_to((w["frame"] as Transform3D).origin)
		var shown: int = stage(id)
		for f: Dictionary in _films:  # its film brings it
			if f["id"] == id:
				shown = mini(shown, int(f["stage"]) - 1)
		if filming:
			continue
		if away > FAR_M:
			_free(id)
		elif shown > 0 and away < NEAR_M and int(w["stage"]) != shown:
			_stand(id, shown)
		_board(id)
		var by: bool = _boards.has(id) and lumi.global_position.distance_to((_boards[id] as Node3D).global_position) < SEEN_M
		_seen_looks[id] = int(_seen_looks.get(id, 0)) + 1 if by else 0
		if int(_seen_looks[id]) >= SEEN_LOOKS:
			_saw(id)


## Lumi knows this work's drawing. SEEN is set once none on the pad is left to look at.
func _saw(id: String) -> void:
	if GameState.flags.get(SEEN, false):
		return
	if not GameState.flags.get(SEEN_IDS) is Array:
		GameState.flags[SEEN_IDS] = []
	var ids: Array = GameState.flags[SEEN_IDS]
	if not id in ids:
		ids.append(id)
	GameState.flags[SEEN] = _unseen() == ""


## The first drawing on the pad he has not stood before ("" when there is none).
static func _unseen() -> String:
	var ids: Variant = GameState.flags.get(SEEN_IDS)
	for d: Dictionary in defs():
		var id: String = str(d["id"])
		if stage(id) == 0 and offered(id) and not (ids is Array and id in ids):
			return id
	return ""


## The drawing a card step leads to: one he has not looked at yet, else the first work that can be had
## (null: none left, or not open yet).
func first_board() -> Variant:
	if _unseen() != "":
		return desk(_unseen()).origin
	for d: Dictionary in defs():
		if offered(str(d["id"])):
			return desk(str(d["id"])).origin
	return null


func _free(id: String) -> void:
	var w: Dictionary = works[id]
	if is_instance_valid(w["root"]):
		(w["root"] as Node3D).queue_free()  # its collider and ride go with it
	w["root"] = null
	w["body"] = null
	w["ride"] = null
	w["stage"] = 0


## The work with `n` stages in the world, solid unless a film is about to raise it.
func _stand(id: String, n: int, solid: bool = true) -> Node3D:
	_free(id)
	var w: Dictionary = works[id]
	var script := load(str(w["def"]["model"])) as GDScript if ResourceLoader.exists(str(w["def"]["model"])) else null
	if script == null or not script.can_instantiate():
		push_warning("[late-works] no model for %s" % id)
		w["stage"] = n  # asked once
		return null
	var at: Transform3D = w["frame"]
	var land: SphereTerrain = _orbit().globe.terrain
	var ground := func(p: Vector3) -> float: return (at.affine_inverse() * land.ground((at * p).normalized())).y
	var root: Node3D = script.call("build", n, {"low": Settings.quality == 0, "seed": hash(id), "ground": ground})
	root.name = "Late_%s" % id
	add_child(root)
	root.global_transform = w["frame"]
	w["root"] = root
	w["stage"] = n
	_night = -1.0  # the new model hears what hour it is
	if solid:
		_harden(id)
	return root


func _harden(id: String) -> void:
	var w: Dictionary = works[id]
	var root: Node3D = w["root"]
	if not is_instance_valid(root) or w["body"] != null:
		return
	w["body"] = SitePrefab.collision_for(root, root)
	if root.has_method("ride_path") and ResourceLoader.exists(RIDE):
		var ride: GDScript = load(RIDE)
		if ride.get_script_method_list().any(func(m: Dictionary) -> bool: return m["name"] == "attach"):
			w["ride"] = ride.call("attach", world, root)


func _dim() -> void:
	var sky := world.get("sky_director") as SkyDirector
	if sky == null:
		return
	var k: float = snappedf(clampf(1.0 - sky.daylight, 0.0, 1.0), 0.02)
	if is_equal_approx(k, _night):
		return
	_night = k
	for id: String in works:
		var root: Variant = works[id]["root"]
		if is_instance_valid(root) and (root as Node3D).has_method("set_night"):
			(root as Node3D).call("set_night", k)


# --- The boards -------------------------------------------------------------------------------

func _board(id: String) -> void:
	var on: bool = offered(id)
	var b: LateBoard = _boards.get(id)
	if not on:
		if b != null:
			var ia := world.get("interactables") as Interactables
			if ia:
				ia.unregister(b)
			b.queue_free()
			_boards.erase(id)
		return
	if b == null:
		b = LateBoard.new()
		b.name = "Board_%s" % id
		add_child(b)
		_boards[id] = b
		var use := world.get("interactables") as Interactables
		if use:
			use.mark_build(use.register(b, REACH, _prompt.bind(id), buy.bind(id), func() -> bool: return offered(id) and _films.is_empty(), cost.bind(id)))
	var at: Transform3D = desk(id)
	if not b.global_transform.is_equal_approx(at):
		b.global_transform = at
	b.show_stage(def(id), stage(id))


func board(id: String) -> LateBoard:
	return _boards.get(id)


func _prompt(id: String) -> String:
	return tr("E   build %s: %s") % [tr(str(def(id)["name"])), tr(str(next_stage(id).get("name", "")))] + "  (%s)" % Currencies.cost_text(cost(id))


# --- Buying -----------------------------------------------------------------------------------

## The workbench's rows (ui/bench_lists.gd): the next stage of every work on offer, at the home base.
static func rows(w: Node) -> Array:
	var out: Array = []
	var late: LateWorks = of(w)
	if late == null or not is_open() or not Museum.site_here(w):
		return out
	for d: Dictionary in defs():
		var id: String = str(d["id"])
		if not offered(id):
			continue
		var n: Dictionary = next_stage(id)
		var table: Array = [[TranslationServer.translate("Stage"), "%d / %d" % [stage(id) + 1, stages(id).size()]],
			[TranslationServer.translate("Cost"), Currencies.cost_text(cost(id), 1.0, true)]]
		out.append({"id": "late_" + id, "cat": "base", "icon": "star", "price": cost(id), "table": table, "requires": "",
			"name": "%s  ·  %s" % [TranslationServer.translate(str(d["name"])), TranslationServer.translate(str(n["name"]))],
			"desc": "%s %s" % [TranslationServer.translate(str(d["desc"])), TranslationServer.translate(str(n["desc"]))],
			"state": "ready" if GameState.can_afford_all(cost(id)) else "short",
			"action": TranslationServer.translate("Build"), "act": late.buy.bind(id)})
	return out


## Pays for the next stage. The stage counts from here on; its film follows when no screen is open.
func buy(id: String) -> bool:
	if not works.has(id) or not offered(id) or filming:
		return false
	if not GameState.can_afford_all(cost(id)) or not GameState.spend_all(cost(id)):
		EventBus.toast.emit(tr("Not enough %s.") % Currencies.local_unit(), "info")
		return false
	var n: int = stage(id) + 1
	state()[id] = n
	_saw(id)
	_films.append({"id": id, "stage": n})
	_clear_ground(id, n == 1)
	Audio.play("buy", 0.85, -4.0)
	SaveManager.save_game()
	_t = 0.0
	return true


## The work's ground as [centre in the work's metres, half size]: its own, and what its data adds.
static func plots(d: Dictionary) -> Array:
	var size: Array = d["size"]
	var out: Array = [[Vector3(0, 0, APRON_M * 0.5), Vector2(float(size[0]), float(size[1]) + APRON_M) * 0.5]]
	for c: Array in d.get("clear", []):
		out.append([Vector3(float(c[0]), 0, float(c[1])), Vector2(float(c[2]), float(c[3])) * 0.5])
	return out


## Trash keeps off the ground of a work from its first stage on, as with the Museum: what lies there
## goes, and a hex whose last trash it was counts as cleaned, so none is left that nobody can clean.
func _clear_ground(id: String, sweep: bool) -> void:
	var o: SliceOrbit = _orbit()
	var keep: YardKeepOut = o.globe.outskirts_keep_out()
	if keep == null:
		return
	var xf: Transform3D = works[id]["frame"]
	var f: SphereField = o.globe.field
	if sweep and f != null and f._mz_cell >= 0:
		f.materialize(f._mz_cell)  # a cell half laid is in no sweep: finish it first
	for p: Array in plots(works[id]["def"]):
		var half: Vector2 = p[1]
		var at: Vector3 = xf * (p[0] as Vector3)
		if not works[id].has("clear"):
			keep.add_clear_box(Transform3D(xf.basis, at), half + Vector2.ONE, true)
		if f == null:
			continue
		f.bare = keep.bare_ground
		var step: float = 6.0
		for ix: int in range(ceili(half.x * 2.0 / step)):
			for iz: int in range(ceili(half.y * 2.0 / step)):
				var q: Vector3 = xf * ((p[0] as Vector3) + Vector3(minf((ix + 0.5) * step, half.x * 2.0) - half.x, 0, minf((iz + 0.5) * step, half.y * 2.0) - half.y))
				for c: int in f.clear_piles_near(q, step * 0.75):
					o.globe.junk_view.piles_changed(c)
		if sweep and o.sites:
			o.sites.sweep_ground(at, half.length() + 6.0)
	works[id]["clear"] = true


# --- The film --------------------------------------------------------------------------------

func _film(f: Dictionary) -> void:
	var id: String = f["id"]
	var n: int = int(f["stage"])
	filming = true
	var root: Node3D = _stand(id, n, false)
	if root == null:
		_after(id, n)
		return
	var fresh: Node3D = root.get_node_or_null("New") as Node3D
	if fresh:
		fresh.scale = Vector3(1, 0.02, 1)
	var d: Dictionary = stages(id)[n - 1]
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	film.cam.far = 4000.0
	film.cam.fov = 55.0
	film.fade_to(1.0, 0.4)
	await film.hold(0.5)
	var sky := world.get("sky_director") as SkyDirector
	var was: Array = []
	if sky != null and d.has("hour"):
		was = [sky.frozen, sky.spin]
		sky.spin = sky.phase_for(float(d["hour"]), root.global_position)
		sky.frozen = true
	var cams: Array = root.call("film_cams") if root.has_method("film_cams") else []
	if cams.is_empty():
		cams = _plain_cams(root, id)
	_aim(film.cam, root, cams[0], 0.0)
	await film.hold(0.4)
	film.fade_to(0.0, 0.7)
	var t: float = 0.0
	var said := false
	for c: Array in cams:
		var s: float = 0.0
		while s < float(c[2]) and not film.skipped:
			_aim(film.cam, root, c, s / float(c[2]))
			if fresh:
				fresh.scale.y = lerpf(0.02, 1.0, smoothstep(0.6, 0.6 + RISE_S, t))
			if not said and t > 1.2:
				said = true
				Audio.play("chime", 0.75, -8.0)
				film.wren(tr(str(d.get("caption", ""))))
			_dim()
			await film.frame
			s += get_process_delta_time()
			t += get_process_delta_time()
	if fresh:
		fresh.scale = Vector3.ONE
	if not film.skipped:
		film.fade_to(1.0, 0.4)
		await film.hold(0.45)
	if was.size() == 2:
		sky.frozen = was[0]
		sky.spin = was[1]
	_harden(id)
	_step_clear(root)
	film.fade_to(0.0, 0.4)
	await film.end()
	film.queue_free()
	_after(id, n)


func _after(id: String, n: int) -> void:
	filming = false
	_night = -1.0
	_look()
	EventBus.toast.emit(tr("%s: %s is built.") % [tr(str(def(id)["name"])), tr(str(stages(id)[n - 1]["name"]))], "reward")


## A slow quarter turn round the work, from the pad's side.
func _plain_cams(root: Node3D, id: String) -> Array:
	var size: Array = def(id)["size"]
	var top: Vector3 = root.get_meta("top", Vector3(0, float(size[1]) * 0.6, 0))
	var r: float = maxf(maxf(float(size[0]), float(size[1])), top.y) * 1.5
	return [[Vector3(r * 0.35, r * 0.3, r), Vector3(0, top.y * 0.45, 0), 7.0]]


## A shot in the work's own metres, drifting a little sideways and in while it lasts.
func _aim(cam: Camera3D, root: Node3D, c: Array, k: float) -> void:
	var from: Vector3 = c[0]
	var at: Vector3 = c[1]
	var arm := from - at
	if not Settings.reduced_motion:
		arm = arm.rotated(Vector3.UP, lerpf(-0.1, 0.1, k)) * lerpf(1.03, 0.97, k)
	var p: Vector3 = root.global_transform * (at + arm)
	var ground: Vector3 = _orbit().globe.terrain.ground(p.normalized())
	if p.length() < ground.length() + 1.5:
		p = p.normalized() * (ground.length() + 1.5)
	cam.look_at_from_position(p, root.global_transform * at, root.global_basis.y)


## Lumi stands inside what just became solid: out to its desk.
func _step_clear(root: Node3D) -> void:
	var lumi := world.get("patch") as Patch
	if not SiteReach._alive(lumi) or lumi.global_position.distance_to(root.global_position) > 60.0:
		return
	var planet: String = PlanetCfg.current
	for k: int in 2:
		await get_tree().physics_frame
		if not SiteReach._alive(self) or not SiteReach._alive(root) or not SiteReach._alive(world) \
				or not SiteReach._alive(lumi) or world.get("patch") != lumi \
				or world.get("launching") == true or PlanetCfg.current != planet:
			return
	if not blocked(lumi.global_position):
		return
	# (Not by its name: the stage before it still has that in the frame the new one comes.)
	for id: String in works:
		if works[id]["root"] == root:
			var to: Transform3D = desk(id)
			lumi.place_on_sphere(to * Vector3(0, 0.3, 2.0), -to.basis.z)
			return


## Something solid of a work, not the ground, is where Lumi would stand at p.
func blocked(p: Vector3) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var ball := SphereShape3D.new()
	ball.radius = 0.35
	q.shape = ball
	q.collision_mask = PhysLayers.SOLID
	q.transform = Transform3D(Basis(), p + p.normalized() * 0.9)
	return get_world_3d().direct_space_state.intersect_shape(q, 16).any(func(h: Dictionary) -> bool: return is_ancestor_of(h["collider"] as Node))


# --- WREN's word --------------------------------------------------------------------------------

## Once, in a quiet moment on the home pad.
func _tell() -> void:
	if GameState.flags.get(TOLD, false) or not is_open() or EndingWatch.for_tools() and not DevHooks.has("walk-late-works"):
		return
	var director: HomewardDirector = HomewardDirector.of(world)
	var quiet: bool = Museum.site_here(world) and director != null and director._calm() and _screen_free()
	_calm = _calm + CHECK_S if quiet else 0.0
	if _calm < CALM_S:
		return
	var tide: Node = world.get_node_or_null("TideFun") if PlanetCfg.current == "tidewell" else null
	if tide != null and not bool(tide.call("works_may_call")):
		return  # still owed, including after a flight back to the home pad
	GameState.flags[TOLD] = true
	var said: Array[String] = []
	for l: String in planet_cfg().get("lines", []):
		said.append(tr(l))
	if tide != null and not said.is_empty():
		tide.call("space_invitations", said[0], true)
	StoryArc.speak(world, said)
