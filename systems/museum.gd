class_name Museum
extends Node3D
## [eggs2] Lumi's collection and the Museum (data/museum.json). Every collectible in the game is an
## exhibit: picked-up gnomes, Biscuit's shell, the time capsule, the last broadcast, the memory
## shards, trinkets, curiosities, planet relics and personal keepsakes. The Codex lists the
## collection anywhere. One hall at Landing Yard holds a plinth for each entry. Filling every
## plinth is the 100% goal: flags.museum_complete, the "museum_complete" achievement and a small
## moment (the gnomes salute). Other planets plug in by adding exhibits (kind relic / flag / egg).

const PATH: String = "res://data/museum.json"
const PLINTH_GAP: float = 1.75
const COLUMNS := 8
const ROW_GAP := 3.0

static var _cfg: Dictionary = {}
static var _shard_total: int = -1

var world: Node
var plinths: Dictionary = {}  # exhibit id -> Node3D (the plinth)
var gnome_bed: EggDisplay
var _site: Node3D  # the plot sign before it is built
var _refresh_in := 0.0
var _count: Label3D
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
	return _cfg


## The exhibits the collection lists and the Museum shows. [one planet] Without the ones found
## on a planet this release has not opened (their "planet"): an old save that holds one keeps it.
static func exhibits() -> Array:
	var all: Array = cfg().get("exhibits", [])
	if not OnePlanet.on():
		return all
	return all.filter(func(x: Dictionary) -> bool: return not OnePlanet.planet_closed(str(x.get("planet", ""))))


static func exhibit(id: String) -> Dictionary:
	for x: Dictionary in cfg().get("exhibits", []):
		if str(x["id"]) == id:
			return x
	return {}


static func cost() -> Dictionary:
	return cfg().get("cost", {})


## [have, total] for one exhibit.
static func progress(x: Dictionary) -> Vector2i:
	var ref: String = str(x.get("ref", ""))
	match str(x.get("kind", "")):
		"treasure":
			return Vector2i(1 if Treasures.is_found(str(x["id"])) else 0, 1)
		"egg":
			return Vector2i(1 if Codex.kept_curiosity(ref) else 0, 1)
		"egg_parts":
			var total: int = 1
			for e: Dictionary in Codex.egg_defs():
				if str(e["id"]) == ref:
					total = int(e.get("parts", 1))
			return Vector2i(mini(Codex.kept_parts(ref).size(), total), total)
		"eggs":
			return Vector2i(Codex.curiosities_found(), Codex.curiosities_total())
		"shards":
			if _shard_total < 0:
				_shard_total = (Economy.read_json("res://data/shards.json").get("shards", []) as Array).size()
			return Vector2i(mini((GameState.flags.get("shards_found", []) as Array).size(), _shard_total), _shard_total)
		"trinkets":
			return Vector2i(Collection.count(), Collection.total())
		"relic":
			return Vector2i(1 if ref in Homeward.relics() else 0, 1)
		"flag":
			return Vector2i(1 if GameState.flags.get(ref, false) else 0, 1)
	return Vector2i(0, 1)


static func is_full(x: Dictionary) -> bool:
	var p: Vector2i = progress(x)
	return p.x >= p.y


## Exhibits that are full / all exhibits.
static func filled() -> int:
	return exhibits().filter(func(x: Dictionary) -> bool: return is_full(x)).size()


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


## The hall is optional. Offer it when the six towns can keep working without
## Lumi. Saves from the original campaign retain their unlock on return.
static func unlocked() -> bool:
	if built() or Homeward.answered() or DevHooks.has("museum") or DevHooks.has("museum-built"):
		return true
	return Homeward.current_planet() == 0 and Homeward.leave_ready(0) \
		and HubPlan.restored_main("verdance") >= HubPlan.main_total("verdance")


static func site_here(w: Node) -> bool:
	if DevHooks.has("museum-here"):
		return true
	return Homeward.at_home_site(w)


static func blocker() -> String:
	if not unlocked():
		return TranslationServer.translate("Wake all six bases and reach Verdance's departure goal.")
	if not GameState.can_afford_all(cost()):
		return TranslationServer.translate("Not enough %s or parts.") % Currencies.local_unit()
	return ""


## Marks the Museum complete once every plinth is full (true the first time).
static func check_complete() -> bool:
	if bool(GameState.flags.get("museum_complete", false)) or not built() or not complete():
		return false
	GameState.flags["museum_complete"] = true
	return true


## Dev (--museum-sample): a partly filled collection, for screenshots.
static func dev_sample() -> void:
	for id: String in ["tv", "duck", "time_capsule", "stars"]:
		GameState.flags["egg_" + id] = true
	for i: int in 3:
		EggCollect.add("gnomes", i)
	var sh: Array = []
	for d: Dictionary in Economy.read_json("res://data/shards.json").get("shards", []).slice(0, 3):
		sh.append(str(d["id"]))
	GameState.flags["shards_found"] = sh
	var rl: Variant = Homeward.state().get("relics", [])
	if rl is Array and not ("ochre_glass" in rl):
		(rl as Array).append("ochre_glass")


# --- In the world -----------------------------------------------------------------------

static func attach(w: Node) -> Museum:
	if w == null or not unlocked():
		return null
	if w.has_node("Museum"):
		return w.get_node("Museum") as Museum
	if not site_here(w) and not (built() and Homeward.current_planet() == 0):
		return null
	var m := Museum.new()
	m.name = "Museum"
	m.world = w
	w.add_child(m)
	m._setup()
	return m


func _pos() -> Vector3:
	var p: Array = cfg().get("pos", [-15.0, 4.0])
	var v := Vector3(float(p[0]), 0.0, float(p[1]))
	if world and world.get("field") != null and not world.field is SphereField and world.field.layout:
		v.y = clampf(world.field.layout.height_at(v.x, v.z), 0.0, 0.3)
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
	rotate_object_local(Vector3.UP, deg_to_rad(float(cfg().get("yaw_deg", 0.0))))
	if DevHooks.has("museum-sample"):
		dev_sample()
	if DevHooks.has("museum-built"):
		GameState.flags["museum_built"] = true
	if built():
		_build_hall(false)
	# [camp2] No plot sign on its own: the Museum is built from the Hub tab (systems/camp/hub_builds.gd).
	if DevHooks.has("spawn-museum"):
		_dev_spawn.call_deferred()


func _build_site() -> void:
	_site = Node3D.new()
	_site.name = "MuseumSite"
	add_child(_site)
	var wood: StandardMaterial3D = DecorProps.wood(Color(0.6, 0.45, 0.3))
	_site.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.08, 1.2, 0.08)), wood, Vector3(0, 0.6, 0)))
	_site.add_child(EggProps.mesh(ProcMesh.box(Vector3(1.3, 0.55, 0.05)), Mats.worn_paint(Color(0.92, 0.9, 0.82), 0.9, 0.1, 3.0, 0.3), Vector3(0, 1.2, 0.05)))
	_site.add_child(EggProps.label(tr("FUTURE MUSEUM"), 34, Color(0.2, 0.18, 0.15), Vector3(0, 1.28, 0.08)))
	_site.add_child(EggProps.label(tr("for whoever comes next"), 22, Color(0.35, 0.3, 0.25), Vector3(0, 1.12, 0.08)))
	# String lines marking out the footprint.
	var line := StandardMaterial3D.new()
	line.albedo_color = Color(0.95, 0.85, 0.3)
	for k: int in 4:
		var horiz: bool = k < 2
		var len_: float = 14.0 if horiz else 8.0
		var off := Vector3(0, 0.03, (4.0 if k == 0 else -4.0)) if horiz else Vector3((7.0 if k == 2 else -7.0), 0.03, 0)
		_site.add_child(EggProps.mesh(ProcMesh.box(Vector3(len_, 0.02, 0.03) if horiz else Vector3(0.03, 0.02, len_)), line, off + Vector3(0, 0, -4.5)))
	if world and world.get("interactables") != null:
		world.interactables.register(_site, 2.4, func() -> String:
			var b: String = blocker()
			return tr("E   build the Museum   %s") % Homeward.cost_text(cost()) if b == "" else tr("Museum   %s   (%s)") % [Homeward.cost_text(cost()), b],
			_try_build)


func _try_build() -> void:
	var b: String = blocker()
	if b != "":
		EventBus.toast.emit(b, "info")
		Audio.play("buzz", 1.2, -10.0)
		return
	build_from_hub()


## [camp2] Pays and builds the hall (the Hub tab's build list calls this). False if blocked.
func build_from_hub() -> bool:
	if built() or not site_here(world) or blocker() != "" or not GameState.spend_all(cost()):
		return false
	GameState.flags["museum_built"] = true
	GameState.inc_stat("museum_built")
	if _site:
		if world and world.get("interactables") != null:
			world.interactables.unregister(_site)
		_site.queue_free()
		_site = null
	_build_hall(true)
	Audio.play("buy", 0.85, -2.0)
	EventBus.toast.emit(tr("The Museum is built. Everything Lumi found has a place now, for whoever comes next."), "story")
	return true


## The gap between the middle plinths leaves a path from the doors to every row.
static func plinth_pos(index: int, depth: float) -> Vector3:
	var col := index % COLUMNS
	var x := (col - (COLUMNS - 1) * 0.5) * PLINTH_GAP
	return Vector3(x + signf(x) * 0.6, 0.25, -depth + 1.6 + (index / COLUMNS) * ROW_GAP)


func _build_hall(animate: bool) -> void:
	var hall := Node3D.new()
	hall.name = "Hall"
	add_child(hall)
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.9, 0.88, 0.84)
	stone.roughness = 0.75
	var trim := StandardMaterial3D.new()
	trim.albedo_color = Color(0.32, 0.5, 0.36)
	trim.roughness = 0.6
	var xs := exhibits()
	var w: float = 17.5
	var d: float = maxf(9.0, ceilf(xs.size() / float(COLUMNS)) * ROW_GAP + 1.0)
	_keep_floor_clear(w, d)
	_interior = AABB(Vector3(-w * 0.5 - 0.8, -2, -d - 0.8), Vector3(w + 1.6, 8, d + 3.3))
	hall.add_child(EggProps.mesh(ProcMesh.box(Vector3(w + 0.6, 0.25, d + 0.6)), stone, Vector3(0, 0.12, -d * 0.5)))
	hall.add_child(EggProps.mesh(ProcMesh.box(Vector3(w, 3.2, 0.3)), stone, Vector3(0, 1.85, -d + 0.15)))
	for s: float in [-1.0, 1.0]:
		hall.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.3, 3.2, d * 0.6)), stone, Vector3(s * (w * 0.5 - 0.15), 1.85, -d + d * 0.3)))
		hall.add_child(EggProps.mesh(ProcMesh.cyl(0.14, 0.16, 3.2, 12), stone, Vector3(s * (w * 0.5 - 0.3), 1.85, -0.3)))
	_roof = Node3D.new()
	_roof.name = "Roof"
	hall.add_child(_roof)
	_roof.add_child(EggProps.mesh(ProcMesh.box(Vector3(w + 0.8, 0.22, d + 0.8)), stone, Vector3(0, 3.55, -d * 0.5)))
	_roof.add_child(EggProps.mesh(ProcMesh.box(Vector3(w + 0.82, 0.08, d + 0.82)), trim, Vector3(0, 3.42, -d * 0.5)))
	_roof.add_child(YardArt.museum_roof(w, d).mi(0.12, "Skylights"))
	var sign_y: float = 3.1
	hall.add_child(EggProps.label(tr("THE MUSEUM OF COMING BACK"), 54, Color(0.25, 0.4, 0.3), Vector3(-3.0, sign_y, -0.12)))
	hall.add_child(EggProps.label(tr("everything Lumi found, kept for whoever comes next"), 26, Color(0.35, 0.38, 0.35), Vector3(-3.0, sign_y - 0.22, -0.12)))
	_count = EggProps.label(tr("%d / %d complete") % [filled(), xs.size()], 32, Color(0.25, 0.4, 0.3), Vector3(3.0, sign_y, -0.12))
	hall.add_child(_count)
	var lamp: OmniLight3D = EggProps.glow(Color(1.0, 0.9, 0.75), 1.4, 12.0, Vector3(0, 3.0, -d * 0.5))
	hall.add_child(lamp)
	EggProps.collider(hall, Vector3(w, 3.2, 0.3), Vector3(0, 1.6, -d + 0.15))
	for s: float in [-1.0, 1.0]:
		EggProps.collider(hall, Vector3(0.3, 3.2, d * 0.6), Vector3(s * (w * 0.5 - 0.15), 1.6, -d + d * 0.3))
	for i: int in xs.size():
		var p: Node3D = _plinth(xs[i])
		p.position = plinth_pos(i, d)
		hall.add_child(p)
		plinths[str(xs[i]["id"])] = p
	YardArt.kitify(hall)  # [yard] bevelled kit parts and shaders for the hall and plinths
	var dress: MeshInstance3D = YardArt.museum_dress(w, d).mi(0.12, "Dress")  # [yard]
	hall.add_child(dress)
	YardArt.set_powered(dress, true)
	if animate:
		hall.scale = Vector3(1, 0.02, 1)
		var tw := hall.create_tween()
		tw.tween_property(hall, "scale", Vector3.ONE, 1.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		Vfx.burst("confetti", to_global(Vector3(0, 3.0, 0)), Color.WHITE)
	if check_complete():
		_complete_moment.call_deferred()
	_register_salute()


## Reserve the floor only once the hall exists. The yard's normal cleanup
## moves remaining trash clear of the new walls, including on old saves.
func _keep_floor_clear(w: float, d: float) -> void:
	var orbit := world.get("orbit") as SliceOrbit if world else null
	if not orbit or not orbit.globe:
		return
	var clear := orbit.globe.yard_keep_out()
	if not clear:
		return
	clear.add_clear_box(global_transform.translated_local(Vector3(0, 0, -d * 0.5)), Vector2(w, d) * 0.5 + Vector2.ONE)
	var f := orbit.globe.field
	if f and f.after_lay.is_valid():
		for c: int in f.small_only:
			if f.materialized[c] == 1 and not f.is_clean(c):
				f.after_lay.call(c)


func _register_salute() -> void:
	if world and world.get("interactables") != null and gnome_bed:
		world.interactables.register(gnome_bed, 1.8, tr("E   salute the Gnome Patrol"), func() -> void:
			gnome_bed.salute(world.patch.global_position if world.patch else gnome_bed.global_position + Vector3(0, 0, 2)),
			func() -> bool: return Codex.kept_parts("gnomes").size() >= gnome_bed.total)


func _process(delta: float) -> void:
	if _roof and world:
		var player := world.get("patch") as Node3D
		if player:
			_roof.visible = not _interior.has_point(to_local(player.global_position))
	_refresh_in -= delta
	if _refresh_in > 0.0 or plinths.is_empty():
		return
	_refresh_in = 1.0
	_refresh_exhibits()


## Finds made after construction replace their own plinth, without rebuilding
## the whole hall or charging again. The close-up and progress use the same data.
func _refresh_exhibits() -> void:
	var changed := false
	for x: Dictionary in exhibits():
		var id := str(x["id"])
		var old := plinths.get(id) as Node3D
		if old == null or old.get_meta("progress") == progress(x):
			continue
		var is_gnomes := id == "gnomes"
		if is_gnomes and world and world.get("interactables") != null:
			world.interactables.unregister(gnome_bed)
		var replacement := _plinth(x)
		replacement.position = old.position
		var hall := old.get_parent()
		old.free()
		hall.add_child(replacement)
		YardArt.kitify(replacement)
		plinths[id] = replacement
		if is_gnomes:
			_register_salute()
		changed = true
	if changed:
		_count.text = tr("%d / %d complete") % [filled(), exhibits().size()]
		if check_complete():
			_complete_moment.call_deferred()


static func _ghost_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.55, 0.85, 1.0, 0.22)
	m.cull_mode = BaseMaterial3D.CULL_BACK
	return m


static func _ghostify(n: Node, mat: Material) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).material_override = mat
		(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if n is Light3D:
		(n as Light3D).visible = false
	if n is Label3D:
		(n as Label3D).visible = false
	if n is CollisionObject3D:
		n.queue_free()
		return
	for c: Node in n.get_children():
		_ghostify(c, mat)


static func _strip_colliders(n: Node) -> void:
	for c: Node in n.get_children():
		if c is CollisionObject3D:
			c.queue_free()
		else:
			_strip_colliders(c)


func _plinth(x: Dictionary) -> Node3D:
	var p := Node3D.new()
	p.name = "Plinth_" + str(x["id"])
	var prog: Vector2i = progress(x)
	p.set_meta("progress", prog)
	var full: bool = prog.x >= prog.y
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.95, 0.94, 0.9) if prog.x > 0 else Color(0.7, 0.72, 0.74)
	stone.roughness = 0.5
	var pw: float = 1.6 if str(x.get("kind", "")) == "egg_parts" else 1.1
	p.add_child(EggProps.mesh(ProcMesh.box(Vector3(pw, 0.85, 1.0)), stone, Vector3(0, 0.425, 0)))
	var cap := StandardMaterial3D.new()
	cap.albedo_color = Color(0.32, 0.5, 0.36) if full else Color(0.4, 0.42, 0.44)
	p.add_child(EggProps.mesh(ProcMesh.box(Vector3(pw + 0.06, 0.05, 1.06)), cap, Vector3(0, 0.87, 0)))
	EggProps.collider(p, Vector3(pw, 0.85, 1.0), Vector3(0, 0.425, 0))
	var name_: String = tr(str(x["name"])) if prog.x > 0 else "?  ?  ?"
	var count: String = "%d / %d" % [prog.x, prog.y] if prog.y > 1 else ""
	p.add_child(EggProps.label(name_, 22, Color(0.2, 0.2, 0.2), Vector3(0, 0.62, 0.51)))
	if count != "":
		p.add_child(EggProps.label(count, 20, Color(0.3, 0.35, 0.3), Vector3(0, 0.48, 0.51)))
	var top := Node3D.new()
	top.name = "Top"
	top.position = Vector3(0, 0.9, 0)
	p.add_child(top)
	var kind: String = str(x.get("kind", ""))
	if kind == "egg_parts" and str(x.get("prop", "")) != "":
		var prop: String = str(x["prop"])
		gnome_bed = EggDisplay.make(str(x.get("ref", "")), prog.y, "", func(i: int) -> Node3D: return EggProps.build(prop, i), 0.24, 0.6)
		gnome_bed.refresh(Codex.kept_parts(str(x["ref"])))
		_strip_colliders(gnome_bed)
		top.add_child(gnome_bed)
		# Ghosts stand in the slots still empty.
		for i: int in gnome_bed.figures.size():
			if not gnome_bed.figures[i].visible:
				var g: Node3D = EggProps.build(prop, i)
				_ghostify(g, _ghost_mat())
				g.position = gnome_bed.figures[i].position
				g.scale = gnome_bed.figures[i].scale
				gnome_bed.add_child(g)
		return p
	if prog.x == 0:
		return p
	var piece: Node3D = _piece(x, prog)
	if piece:
		top.add_child(piece)
	return p


## The thing on top of a plinth: the egg's prop (shrunk to fit), a gem, a row of shards or boxes.
func _piece(x: Dictionary, prog: Vector2i) -> Node3D:
	var have: bool = prog.x > 0
	var n := Node3D.new()
	var prop: String = str(x.get("prop", ""))
	if prop != "":
		var m: Node3D = TreasureProps.build(prop) if x.get("kind") == "treasure" else EggProps.build(prop, 0)
		_strip_colliders(m)
		n.add_child(m)
		var aabb: AABB = _aabb(m)
		var big: float = maxf(aabb.size.x, maxf(aabb.size.y * 0.8, aabb.size.z))
		m.scale = Vector3.ONE * clampf(0.9 / maxf(big, 0.01), 0.15, 1.2)
		m.position.x = -aabb.get_center().x * m.scale.x
		m.position.z = -aabb.get_center().z * m.scale.z
		if not have:
			_ghostify(m, _ghost_mat())
		return n
	var col: Color = Color.html(str(x.get("color", "#a0e0ff")))
	match str(x.get("shape", "")):
		"gem":
			var mat := StandardMaterial3D.new()
			mat.albedo_color = col
			mat.metallic = 0.3
			mat.roughness = 0.15
			mat.emission_enabled = true
			mat.emission = col
			mat.emission_energy_multiplier = 0.6
			var gem: MeshInstance3D = EggProps.mesh(ProcMesh.sphere(0.16, 8, 4), mat if have else _ghost_mat(), Vector3(0, 0.35, 0), Vector3(0, 30, 0), Vector3(1, 1.5, 1))
			n.add_child(gem)
			n.add_child(EggProps.mesh(ProcMesh.cyl(0.05, 0.1, 0.18, 8), Mats.metal("brass"), Vector3(0, 0.09, 0)))
		_:
			# A tray of tokens, one per find (shards: glowing slivers; trinkets/curiosities: little boxes).
			var total := prog.y
			var shard: bool = str(x.get("shape", "")) == "shard"
			var lit := StandardMaterial3D.new()
			lit.albedo_color = Color(0.7, 0.95, 1.0) if shard else Color(0.95, 0.8, 0.45)
			lit.emission_enabled = shard
			lit.emission = Color(0.5, 0.9, 1.0)
			lit.emission_energy_multiplier = 0.8
			n.add_child(EggProps.mesh(ProcMesh.box(Vector3(0.95, 0.04, 0.85)), Mats.metal("dark_steel"), Vector3(0, 0.02, 0)))
			# The tray fits the entire set. Every pickup adds a visible token.
			var cols := maxi(1, ceili(sqrt(float(total))))
			var rows := ceili(float(total) / cols)
			var pitch := minf(0.16, 0.8 / cols)
			var token := ProcMesh.box(Vector3(0.04, 0.16, 0.02)) if shard else ProcMesh.box(Vector3(pitch * 0.65, 0.07, pitch * 0.65))
			for i: int in mini(prog.x, total):
				var px := (i % cols - (cols - 1) * 0.5) * pitch
				var pz := (i / cols - (rows - 1) * 0.5) * pitch
				n.add_child(EggProps.mesh(token, lit, Vector3(px, 0.1 if shard else 0.075, pz), Vector3(0, 20.0 * (i % 3), 8.0 if shard else 0.0)))
	return n


static func _aabb(n: Node3D) -> AABB:
	var out := AABB()
	var first: bool = true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var c: Node = stack.pop_back()
		if c is VisualInstance3D and not (c is Light3D) and not (c is Label3D):
			var a: AABB = (c as VisualInstance3D).get_aabb()
			var xf: Transform3D = _rel_xf(n, c as Node3D)
			a = xf * a
			out = a if first else out.merge(a)
			first = false
		for k: Node in c.get_children():
			stack.append(k)
	return out


static func _rel_xf(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node3D = n
	while c != null and c != root:
		xf = c.transform * xf
		c = c.get_parent() as Node3D
	return xf


func _complete_moment() -> void:
	Achievements.check_all()
	EventBus.toast.emit(tr("Every plinth is full. The Museum is complete: everything Lumi found, kept for whoever comes next."), "story")
	Vfx.burst("confetti", to_global(Vector3(0, 3.0, -4.0)), Color.WHITE)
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
	print("[museum] Lumi at the Museum (%s), %d / %d exhibits full" % [str(global_position), filled(), exhibits().size()])
