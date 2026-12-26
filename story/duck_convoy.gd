class_name DuckConvoy
extends Node3D
## The duck convoy (data/ducks.json): a container of rubber ducks spilled at the old port, and they
## walked inland (data/eggs.json "duck"). Once Verdance's main bases are awake they turn up near Lumi
## while he works: one small sight at a time, on clean open ground, announced by a quack. E squeezes
## them and they hop off. The last one brings the whole convoy past him; afterwards eleven of them
## live in a tin bath at the Landing Yard. Optional all through: no card, no marker, nothing waits.
## There is never more than one sight in the world. One nobody visits is forgotten and turns up again
## near Lumi's next work.
## GameState.flags.ducks {found: ids, since: s of free play, hub, heard, told, at: the waiting sight's
## [x, y, z, yaw], home: the bath's [x, y, z, yaw]}. The convoy is paid and saved as it starts, so a
## quit during it loses nothing and it never comes twice.
## Dev: --ducks[=N], the Nth sight next (docs/TOOLS.md).

const FLAG := "ducks"
const POLL_S: float = 0.25
const TRIES: int = 3  # spots looked at per poll
const GIVE_UP: int = 220
const RING_M: float = 3.3  # the convoy's circle round the last duck
const LINE_M: float = 12.0  # how far off it forms up, and hops off to
const STEP_M: float = 0.4
const HOP_M: float = 0.42
const PULSE_S: float = 0.4
const BIG: float = 1.25  # the sights are drawn this much over life size, to read from the play camera
const PAIR_M: float = 0.62  # between two pairs of the convoy
## The yard's things keep this much room, also the ones not built yet.
const YARD: Array[String] = ["bench", "depot", "bin", "pod", "signal_tower", "telescope", "radio", "locker", "nursery", "rocket_pad", "stations", "bot_bay", "composter", "baler"]

static var _cfg: Dictionary = {}

var so: SliceOrbit
var items: Interactables
## The sight in the world ({} = none) and the bath: {id, node, mm, ducks, wears, pulse}.
var sight: Dictionary = {}
var home: Dictionary = {}
## Ducks under way: {mm, wears, path: PackedVector3Array, t, ...} ({} = none).
var leaving: Dictionary = {}
var parade: Dictionary = {}
var rng := RandomNumberGenerator.new()
var _poll: float = 0.0
var _tries: int = 0
var _misses: Dictionary = {}  # why spots were passed over (the log says it when none suits)
var _quack: float = 2.0
var _calls: int = 0
var _asked_id: String = ""  # the next sight's models are being made ready
var _ready_id: String = ""
var _open: bool = false
var _open_in: float = 0.0
var _dev_use: float = INF  # dev: presses E on what stands there from this second on


static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = Economy.read_json("res://data/ducks.json")
	return _cfg


static func sights() -> Array:
	return cfg().get("sights", [])


static func st() -> Dictionary:
	var s: Variant = GameState.flags.get(FLAG)
	if not s is Dictionary:
		s = {"found": [], "since": 0.0, "hub": -1}
		GameState.flags[FLAG] = s
	return s


## The next sight to turn up ({} once the convoy has been).
static func next_sight() -> Dictionary:
	for d: Dictionary in sights():
		if not d["id"] in (st()["found"] as Array):
			return d
	return {}


static func done() -> bool:
	return next_sight().is_empty()


## Whether the ducks may turn up at all: every main base awake, or this much of Verdance clean.
static func opens(planet: String, all_awake: bool, clean: float) -> bool:
	return planet == "verdance" and (all_awake or clean >= float(cfg().get("from_clean", 0.08)))


## Seconds of free play before the next sight: soon at a base that has had none, later at the same one.
static func gap_s(hub: int) -> float:
	if (st()["found"] as Array).is_empty():
		return float(cfg()["first_s"])
	return float(cfg()["same_base_s" if hub == int(st()["hub"]) else "other_base_s"])


static func attach(p_so: SliceOrbit) -> void:
	if p_so.has_node("DuckConvoy") or not p_so.w or not p_so.globe:
		return
	var n := DuckConvoy.new()
	n.name = "DuckConvoy"
	n.so = p_so
	n.items = p_so.w.get("interactables")
	p_so.add_child(n)


func _ready() -> void:
	DevHooks.seed_rng(rng, "ducks")
	if DevHooks.has("ducks"):
		var n: int = int(DevHooks.get_f("ducks", 1.0)) - 1
		GameState.flags[FLAG] = {"found": sights().slice(0, n).map(func(d: Dictionary) -> String: return d["id"]), "since": 1.0e6, "hub": -1}
		_dev_use = DevHooks.get_f("ducks-use", INF)


# --- When -----------------------------------------------------------------------------------------

## Lumi is walking about with nothing else going on.
func _free() -> bool:
	var w: Node = so.w
	var lumi := _lumi()
	if lumi == null or Loader.active or w.get("building") == true or lumi.cine_hold or not lumi.is_visible_in_tree():
		return false
	if not so.cam or so.cam.view != "follow" or so.any_screen_open() or Subtitles.scene_up():
		return false
	var ev := w.get("events") as WorldEvents
	if ev and (ev._paused() or not ev.active.is_empty() or ev._quiet_step()):
		return false
	var tut := w.get("tutorial") as Tutorial
	return DevHooks.has("ducks") or tut == null or tut.done()


func _process(delta: float) -> void:
	if DevHooks.has("ducks-clip") and (sight.has("dev_at") or home.has("dev_at")):  # dev: every frame of it as a picture
		DevHooks.save_viewport("%s/f_%05d.png" % [DevHooks.get_s("ducks-clip", ""), Engine.get_process_frames()])
	if not sight.is_empty():
		_tick_pulse(sight, delta)
	if not home.is_empty() and home["near"]:
		_float_home(delta)
	if not leaving.is_empty():
		_tick_leaving(delta)
	if not parade.is_empty():
		_tick_parade(delta)
	_poll -= delta
	if _poll > 0.0:
		return
	var dt: float = POLL_S - _poll
	_poll = POLL_S
	if so == null or so.w == null or _lumi() == null or so.globe == null or so.globe.site_manager == null:
		return
	if DevHooks.has("ducks"):
		_dev()
	_tend_home()
	if done():
		return
	if not sight.is_empty():
		_tend_sight(dt)
		return
	_open_in -= dt
	if _open_in <= 0.0:
		_open_in = 3.0
		_open = DevHooks.has("ducks") or opens(so.globe.site_manager.planet_id, HubPlan.next_site("verdance") < 0, so.sites.planet_fraction() if so.sites else 0.0)
	if not _open or not _free() or not parade.is_empty() or not leaving.is_empty():
		return
	var id := str(next_sight()["id"])
	if _ready_id != id:
		if _asked_id != id:
			_asked_id = id
			await DuckProps.ahead(str(next_sight()["kind"]))
			_ready_id = id
		return
	var s := st()
	if s.has("at"):  # a sight was waiting when the game was saved
		var a: Array = s["at"]
		var p := so.globe.terrain.ground(Vector3(a[0], a[1], a[2]).normalized())
		if p.distance_to(_lumi().global_position) < float(cfg()["forget_m"]):
			_put_down(p, float(a[3]))
			return
		s.erase("at")
	s["since"] = float(s["since"]) + dt
	if float(s["since"]) < gap_s(so.globe.site_manager.nearest):
		return
	for k: int in TRIES:
		if _look_for_spot():
			return


# --- Where ----------------------------------------------------------------------------------------

func _look_for_spot() -> bool:
	_tries += 1
	if _tries > GIVE_UP:  # nothing suits here: again when he has moved on
		_tries = 0
		st()["since"] = float(st()["since"]) - 20.0
		print("[ducks] no spot here: %s" % str(_misses))
		_misses.clear()
		return false
	var lumi := _lumi()
	var near: Array = cfg()["near_m"]
	var a := rng.randf() * TAU
	var r := rng.randf_range(float(near[0]), float(near[1]))
	if DevHooks.has("ducks"):
		a = rng.randf_range(-0.4, 0.4) if _tries < 60 else a
		r = rng.randf_range(5.0, 9.0 if _tries < 60 else 26.0)
	var ahead: Vector3 = lumi.forward() if DevHooks.has("ducks") else SphereGrid.frame(lumi.global_position.normalized()).x
	var up := lumi.global_position.normalized()
	var p := so.globe.terrain.ground((lumi.global_position + ahead.rotated(up, a) * r).normalized())
	var last: bool = (st()["found"] as Array).size() == sights().size() - 1
	var why := why_not(p, RING_M if last else 0.0)
	if why != "":
		_misses[why] = int(_misses.get(why, 0)) + 1
		return false
	if not DevHooks.has("ducks") and _tries < GIVE_UP / 2:
		# Not put down before his eyes, but with nothing between him and it.
		var cam := get_viewport().get_camera_3d()
		if (cam and cam.is_position_in_frustum(p + up * 0.6)) or _blocked(lumi.global_position + up * 1.2, p + up * 0.9):
			return false
	var to := (lumi.global_position - p).slide(p.normalized())
	var f := SphereGrid.frame(p.normalized())
	_tries = 0
	_put_down(p, atan2(to.dot(f.x), to.dot(f.z)))
	return true


## Why this ground doesn't suit ("" when it does): it must be clean, open and dry, with nothing lying,
## standing or driving there and no E of anything else near.
func why_not(p: Vector3, ring: float = 0.0, yard: bool = false) -> String:
	var f := so.w.get("field") as SphereField
	if f == null:
		return "field"
	var d := p.normalized()
	var c: int = f.grid.cell_at(d)
	var hub_ground: bool = f.cells.has_flag(c, SphereCells.F_HUB)
	if f.is_water(c) or not (hub_ground or f.is_clean(c)):
		return "dirty"
	if f.terrain.on_service_road(p, 2.5):
		return "road"
	if hub_ground and not yard and _tries < GIVE_UP / 2 and not DevHooks.has("ducks"):
		return "yard"
	if hub_ground and so.globe.site_manager.nearest == 0 and YARD.any(func(nm: String) -> bool: return so.yard_point(nm).distance_to(p) < 6.0):
		return "taken"
	if _tries < GIVE_UP / 2 and _on_street(p):
		return "street"
	for e: Dictionary in items._items if items else []:
		var n: Variant = e["node"]
		if is_instance_valid(n) and (n as Node3D).is_inside_tree() and (n as Node3D).global_position.distance_to(p) < minf(float(e["r"]), 3.5) + 2.6:
			return "taken"
	if not f.pieces_within(p, 2.4).is_empty():
		return "trash"
	var reach := TargetReach.for_field(f, get_world_3d().direct_space_state)
	var b := SphereGrid.frame(d)
	for k: int in 8:
		var o: Vector3 = b.x.rotated(d, TAU * k / 8.0)
		if not reach.is_free((p + o * 1.6).normalized()) or (ring > 0.0 and reach.why_ground((p + o * ring).normalized()) != ""):
			return "narrow"
	return "" if reach.is_free(d) and (yard or reach.escapes((p + b.z * 1.6).normalized())) else "shut in"


## The middle of a town's street: robots drive there, so it is the second choice.
func _on_street(p: Vector3) -> bool:
	var sm := so.globe.site_manager
	var site: SitePrefab = sm.prefab(sm.nearest) if sm.nearest >= 0 else null
	if site == null or site.content == null:
		return false
	for town: Node in site.content.get_children():
		if town is VerdanceSite:
			var q := (sm.sites[sm.nearest]["transform"] as Transform3D).affine_inverse() * p
			return Vector2(q.x, q.z).length() < (town as VerdanceSite).town_r and (town as VerdanceSite).layout.surface_at(q.x, q.z) == CityLayout.Surface.ROAD
	return false


func _blocked(from: Vector3, to: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(from, to, PhysLayers.SOLID)
	return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()


# --- A sight --------------------------------------------------------------------------------------

func _put_down(p: Vector3, yaw: float) -> void:
	var d := next_sight()
	var up := p.normalized()
	sight = _stand(str(d["kind"]), Transform3D((SphereGrid.frame(up) * Basis(Vector3.UP, yaw)).scaled_local(Vector3.ONE * BIG), p))
	sight["id"] = d["id"]
	st()["at"] = [up.x, up.y, up.z, yaw]
	_quack = 2.0
	_calls = 0
	var last: bool = d["kind"] == "boot"
	var e: Dictionary = items.register(sight["node"], 3.0, tr("E   wake the duck") if last else tr("E   squeeze a duck"), squeeze,
		func() -> bool: return not sight.is_empty() and not sight.get("woken", false))
	e["low"] = true  # never takes E from a thing of the job
	print("[ducks] %s at %s, %.0f m from Lumi" % [d["id"], str(p), p.distance_to(_lumi().global_position)])


## Props, ducks (one MultiMesh) and hats, standing at `xf`.
func _stand(kind: String, xf: Transform3D) -> Dictionary:
	var b := DuckProps.build(kind)
	var root := Node3D.new()
	add_child(root)
	root.global_transform = xf
	root.add_child(b["node"])
	if kind != "gnomes":
		OrbitUp.fit_box(b["node"])
	var ducks: Array[Transform3D] = b["ducks"]
	var mm := _multimesh(root, ducks.size(), false)
	for k: int in b["wears"]:
		root.add_child(b["wears"][k])
	var out := {"node": root, "mm": mm, "ducks": ducks, "wears": b["wears"], "pulse": {}}
	for i: int in ducks.size():
		_pose(out, i, ducks[i])
	return out


func _multimesh(parent: Node3D, n: int, far: bool) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = DuckProps.duck_mesh(far)
	mm.instance_count = n
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.name = "Ducks"
	parent.add_child(mmi)
	return mm


func _pose(e: Dictionary, i: int, t: Transform3D) -> void:
	(e["mm"] as MultiMesh).set_instance_transform(i, t)
	var hat: Node3D = (e["wears"] as Dictionary).get(i)
	if hat:
		hat.transform = DuckProps.hat_at(t)


## Squeezed: flat and wide, then back up. `k` runs 0..1.
static func squash(t: Transform3D, k: float) -> Transform3D:
	var s := sin(k * PI) * (1.0 - k * 0.5)
	return t * Transform3D(Basis.from_scale(Vector3(1.0 + s * 0.25, 1.0 - s * 0.38, 1.0 + s * 0.25)), Vector3.ZERO)


func _tick_pulse(e: Dictionary, delta: float) -> void:
	var pulse: Dictionary = e["pulse"]
	for i: int in pulse.keys():
		var k: float = float(pulse[i]) + delta / PULSE_S
		pulse[i] = k
		if k < 0.0:
			continue
		if k >= 1.0:
			pulse.erase(i)
		_pose(e, i, squash(e["ducks"][i], minf(k, 1.0)))


## Duck `i` quacks: a small one higher than a big one.
func _call(e: Dictionary, i: int, db: float) -> void:
	var t: Transform3D = (e["node"] as Node3D).global_transform * (e["ducks"][i] as Transform3D)
	quack(t.origin, t.basis.y.length(), db)
	if not Settings.reduced_motion:
		e["pulse"][i] = 0.0


func quack(at: Vector3, size: float, db: float) -> void:
	Audio.play_at("rubber_duck", at, clampf(1.5 / maxf(size, 0.5), 0.7, 1.7), db, 0.05)


func _tend_sight(dt: float) -> void:
	var node: Node3D = sight["node"]
	var d := node.global_position.distance_to(_lumi().global_position)
	if sight.get("woken", false):
		return
	if d > float(cfg()["forget_m"]):
		_forget()
		return
	_quack -= dt
	if _quack > 0.0 or d > 45.0 or not _free():
		return
	_calls += 1
	_quack = float(cfg()["quack_s"]) * (1.0 if _calls < 4 else 3.0)
	var asleep: bool = sight["id"] == "boot"
	_call(sight, rng.randi() % (sight["ducks"] as Array).size(), -9.0 if asleep else -5.0)
	if asleep:
		Vfx.float_text(node.global_position + node.global_basis.y * 1.3, "z z z", Color(1.0, 0.95, 0.75), 0.9, 0.7)
	if not st().get("heard", false) and _chat("heard"):
		st()["heard"] = true


## Nobody came by: it turns up again near his next work.
func _forget() -> void:
	items.unregister(sight["node"])
	(sight["node"] as Node3D).queue_free()
	sight = {}
	st().erase("at")
	st()["since"] = gap_s(so.globe.site_manager.nearest) - 10.0


## E: they quack one after another, and off they go.
func squeeze() -> void:
	if sight.is_empty() or sight.get("woken", false):
		return
	sight["woken"] = true
	var e := sight
	var node: Node3D = e["node"]
	var n: int = (e["ducks"] as Array).size()
	found(str(e["id"]))
	var got: int = (st()["found"] as Array).size()
	Vfx.float_text(node.global_position + node.global_basis.y * 1.9, "%d / %d" % [got, sights().size()], Color(1.0, 0.9, 0.5), 1.1, 0.9)
	for i: int in n:
		var wait: float = i * 0.24
		e["pulse"][i] = -wait / PULSE_S
		get_tree().create_timer(maxf(wait, 0.01), false).timeout.connect(func() -> void:
			if is_instance_valid(node):
				quack(node.global_position, (e["ducks"][i] as Transform3D).basis.y.length(), -3.0))
	EventBus.toast.emit(tr(str(_def(str(e["id"]))["toast"])), "story")
	if done():
		_start_parade(e)
	else:
		_start_leaving(e, n * 0.24 + 0.35)


static func _def(id: String) -> Dictionary:
	for d: Dictionary in sights():
		if d["id"] == id:
			return d
	return {}


## Remembers a sight, and pays with the last one.
func found(id: String) -> void:
	var s := st()
	if id in (s["found"] as Array):
		return
	(s["found"] as Array).append(id)
	s["since"] = 0.0
	s["hub"] = so.globe.site_manager.nearest if so and so.globe and so.globe.site_manager else -1
	s.erase("at")
	if done():
		GameState.award_scaled_cubes(float(cfg()["reward_cubes"]))


# --- Off they hop ---------------------------------------------------------------------------------

## A point `off` metres (x right, z ahead) from `c` in frame `b`, on the ground or on what lies there.
func _foot(c: Vector3, b: Basis, off: Vector2) -> Vector3:
	var g := so.globe.terrain.ground((c + b.x * off.x + b.z * off.y).normalized())
	var up := g.normalized()
	var q := PhysicsRayQueryParameters3D.create(g + up * 2.6, g - up * 0.2, PhysLayers.SOLID | PhysLayers.MOUND)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return g
	return g + up * clampf(((hit["position"] as Vector3) - g).dot(up), 0.0, 2.6)


## How bad a straight line is to hop along: buildings, water and things too tall to hop over.
func _bad(c: Vector3, b: Basis, from: Vector2, way: Vector2, reach: TargetReach) -> float:
	var bad: float = 0.0
	var k: float = 1.0
	while k <= LINE_M:
		var p := _foot(c, b, from + way * k)
		if so.globe.terrain.ground(p.normalized()).distance_to(p) > 1.0:
			bad += 1.0
		elif reach.why_ground(p.normalized()) != "":
			bad += 1.0
		k += 1.0
	return bad


func _line(c: Vector3, b: Basis, from: Vector2, way: Vector2, out: PackedVector3Array, back: bool = false) -> void:
	var n: int = int(LINE_M / STEP_M)
	for k: int in n:
		out.append(_foot(c, b, from + way * STEP_M * float(n - k if back else k + 1)))


func _start_leaving(e: Dictionary, after: float) -> void:
	items.unregister(e["node"])
	var root: Node3D = e["node"]
	var c := root.global_position
	var b := root.global_basis.orthonormalized()
	var reach := TargetReach.for_field(so.w.get("field"))
	var away := (c - _lumi().global_position).slide(c.normalized()).normalized()
	var best := Vector2.UP
	var worst := INF
	for k: int in 16:
		var way := Vector2.from_angle(TAU * k / 16.0)
		var bad := _bad(c, b, Vector2.ZERO, way, reach) - (b.x * way.x + b.z * way.y).dot(away) * 1.5
		if bad < worst:
			worst = bad
			best = way
	var path := PackedVector3Array([_foot(c, b, best * 1.5)])
	_line(c, b, best * 1.5, best, path)
	var ducks: Array[Transform3D] = []
	for t: Transform3D in e["ducks"]:
		ducks.append(root.global_transform * t)
	# The one nearest the way out leads.
	var order: Array = range(ducks.size())
	order.sort_custom(func(x: int, y: int) -> bool: return ducks[x].origin.distance_to(path[0]) < ducks[y].origin.distance_to(path[0]))
	leaving = {"e": e, "inv": root.global_transform.affine_inverse(), "path": path, "from": ducks, "order": order, "t": -after}


func _tick_leaving(delta: float) -> void:
	var l := leaving
	l["t"] = float(l["t"]) + delta
	var t: float = l["t"]
	if t < 0.0:
		return
	var path: PackedVector3Array = l["path"]
	var full: float = (path.size() - 1) * STEP_M
	var busy: bool = false
	for k: int in (l["order"] as Array).size():
		var i: int = l["order"][k]
		var from: Transform3D = l["from"][i]
		var lead: float = from.origin.distance_to(path[0])
		var s: float = (t - k * 0.3) * 2.4 - lead
		if s < -lead:
			busy = true
			continue
		busy = busy or s < full
		_pose(l["e"], i, l["inv"] * _hopping(path, s, from.basis.y.length(), i, 0.0, from.origin, lead))
	if not busy:
		sight = {}
		leaving = {}
		_retire(l["e"]["node"])


## What stood round the ducks stays until Lumi has gone.
func _retire(node: Node3D) -> void:
	while is_instance_valid(node) and _lumi() and node.global_position.distance_to(_lumi().global_position) < 60.0:
		await get_tree().create_timer(2.0, false).timeout
	if is_instance_valid(node):
		node.queue_free()


## A duck hopping along `path` at `s` metres. Before 0 it is on its way from `from`, `lead` metres off.
## It grows out of the grass at the far end and is gone at the other.
static func _hopping(path: PackedVector3Array, s: float, size: float, i: int, side: float, from := Vector3.ZERO, lead: float = 0.0, grow: bool = false) -> Transform3D:
	var full: float = (path.size() - 1) * STEP_M
	var p: Vector3
	var way: Vector3
	if s < 0.0 and lead > 0.0:
		way = path[0] - from
		p = from.lerp(path[0], 1.0 + s / lead)
	else:
		var x: float = clampf(s / STEP_M, 0.0, path.size() - 1.001)
		var k: int = int(x)
		p = path[k].lerp(path[k + 1], x - k)
		way = path[mini(k + 2, path.size() - 1)] - path[maxi(k - 1, 0)]
	var up := p.normalized()
	way = way.slide(up).normalized()
	if way.length_squared() < 0.5:
		way = SphereGrid.frame(up).z
	var hop := absf(sin(PI * (s / HOP_M + i * 0.37)))
	var k_size: float = size * clampf((full - s) / 1.2, 0.0, 1.0) * (clampf(s / 1.2, 0.0, 1.0) if grow else 1.0)
	var b := Basis(up.cross(way), up, way)
	p += b.x * side + up * hop * (0.05 if Settings.reduced_motion else 0.17)
	var lean := 0.0 if Settings.reduced_motion else sin(PI * (s / HOP_M + i * 0.37)) * 0.12
	return Transform3D((b * Basis(Vector3.BACK, lean)).scaled_local(Vector3.ONE * maxf(k_size, 0.001)), p)


# --- The convoy -----------------------------------------------------------------------------------

## Two by two from out of the country, once round the last duck and Lumi, and off again. The little
## one wakes, watches them go by, and leaves last, late.
func _start_parade(e: Dictionary) -> void:
	items.unregister(e["node"])
	var root: Node3D = e["node"]
	var c := root.global_position
	var b := SphereGrid.frame(c.normalized())
	var reach := TargetReach.for_field(so.w.get("field"))
	var goes: Array[float] = []
	var comes: Array[float] = []
	for k: int in 16:
		var p := Vector2.from_angle(TAU * k / 16.0) * RING_M
		var tangent := p.orthogonal().normalized() * -1.0
		goes.append(_bad(c, b, p, tangent, reach))
		comes.append(_bad(c, b, p, -tangent, reach))
	var best := Vector2i(0, 16)
	var worst := INF
	for i: int in 16:
		for turn: int in range(14, 30):
			var bad: float = comes[i] * 3.0 + goes[(i + turn) % 16] * 3.0 + absf(turn - 20) * 0.4
			if bad < worst:
				worst = bad
				best = Vector2i(i, turn)
	var path := PackedVector3Array()
	var a0 := TAU * best.x / 16.0
	var on := Vector2.from_angle(a0) * RING_M
	_line(c, b, on, on.orthogonal().normalized(), path, true)
	var arc := TAU * best.y / 16.0
	var n: int = int(arc * RING_M / STEP_M)
	for k: int in n:
		path.append(_foot(c, b, Vector2.from_angle(a0 + arc * k / n) * RING_M))
	var leave_at: float = path.size() * STEP_M
	on = Vector2.from_angle(a0 + arc) * RING_M
	path.append(_foot(c, b, on))
	_line(c, b, on, on.orthogonal().normalized() * -1.0, path)
	var holder := Node3D.new()
	add_child(holder)
	var count: int = int(cfg()["convoy"])
	var hats: Dictionary = {0: DuckProps.hard_hat(), 5: DuckProps.gnome_hat()}
	for k: int in hats:
		holder.add_child(hats[k])
	parade = {"mm": _multimesh(holder, count, true), "wears": hats, "holder": holder, "path": path, "t": -1.6, "leave_at": leave_at,
		"late": root.global_transform * (e["ducks"][0] as Transform3D), "e": e, "quack": 0.0, "ground": _foot(c, b, _in_view(c, b))}
	for i: int in count:
		_pose(parade, i, Transform3D(Basis.from_scale(Vector3.ONE * 0.001), path[0]))
	((holder.get_child(-1)) as MultiMeshInstance3D).extra_cull_margin = 4.0
	print("[ducks] the convoy: %d ducks, %.0f m, worst %.0f" % [count, path.size() * STEP_M, worst])


## Where the little one waits: beside the boot, on the side Lumi doesn't hide from the player.
func _in_view(c: Vector3, b: Basis) -> Vector2:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _lumi() == null:
		return Vector2(1.2, 0)
	var right := cam.global_basis.x.slide(b.y).normalized()
	var at := right * (-1.0 if (_lumi().global_position - c).dot(right) > 0.0 else 1.0) + right.cross(b.y) * 0.6
	return Vector2(at.dot(b.x), at.dot(b.z)) * 1.1


func _tick_parade(delta: float) -> void:
	var pr := parade
	pr["t"] = float(pr["t"]) + delta
	var t: float = pr["t"]
	var path: PackedVector3Array = pr["path"]
	var v: float = float(cfg()["convoy_mps"])
	var count: int = (pr["mm"] as MultiMesh).instance_count
	var full: float = (path.size() - 1) * STEP_M
	var lumi := _lumi()
	var at := lumi.global_position if lumi else Vector3.ZERO
	var tail: float = v * t - (count / 2) * PAIR_M
	for i: int in count:
		var s: float = v * t - (i / 2) * PAIR_M - (i % 2) * 0.12
		if s < 0.0 or s > full + 0.5:
			continue
		var x := _hopping(path, s, DuckProps.SIZE * BIG * (0.92 + 0.05 * (i * 7 % 4)), i, 0.28 if i % 2 == 0 else -0.28, Vector3.ZERO, 0.0, true)
		# They part round Lumi.
		var off := (x.origin - at).slide(x.origin.normalized())
		if off.length() < 0.95:
			x.origin += (off.normalized() if off.length() > 0.05 else x.basis.x.normalized()) * (0.95 - off.length())
		_pose(pr, i, x)
	if t > 0.5 and tail < full:
		pr["quack"] = float(pr["quack"]) - delta
		if float(pr["quack"]) <= 0.0:
			pr["quack"] = rng.randf_range(0.35, 0.8)
			quack(path[clampi(int((v * t - rng.randf() * 12.0) / STEP_M), 0, path.size() - 1)], rng.randf_range(1.1, 1.9), -9.0)
	_tick_late(pr, tail, delta)
	if t > 5.0 and not pr.has("counted") and _chat("count"):
		pr["counted"] = true
	if pr.get("gone", false) or t > 90.0:
		parade = {}
		sight = {}
		(pr["holder"] as Node3D).queue_free()
		_retire(pr["e"]["node"])
		var wren := so.w.get("wren") as Wren
		if wren:
			wren.say("duck_convoy", 1.0, true)


## The little one: out of the boot as the convoy arrives, then after its tail.
func _tick_late(pr: Dictionary, tail: float, delta: float) -> void:
	var e: Dictionary = pr["e"]
	var inv: Transform3D = (e["node"] as Node3D).global_transform.affine_inverse()
	var from: Transform3D = pr["late"]
	var size: float = from.basis.y.length()
	var ground: Vector3 = pr["ground"]
	var up := ground.normalized()
	var leave_at: float = pr["leave_at"]
	var path: PackedVector3Array = pr["path"]
	if not pr.has("run"):
		var k: float = clampf(float(pr["t"]) / 0.7, 0.0, 1.0)
		if k <= 0.0:
			return
		var look: Vector3 = (path[clampi(int(leave_at / STEP_M), 0, path.size() - 1)] - ground)
		if tail > leave_at + 1.0 and _lumi():  # everyone has gone: one look at Lumi
			look = _lumi().global_position - ground
			pr["look"] = float(pr.get("look", 0.0)) + delta
			if not pr.has("cried"):
				pr["cried"] = true
				quack(ground, 0.9, -2.0)
			if float(pr["look"]) > 1.1:
				pr["run"] = 0.0
		look = look.slide(up).normalized()
		var stand := Basis(up.cross(look), up, look)
		var p := from.origin.lerp(ground, k) + up * sin(k * PI) * 0.5
		var bob: float = 0.0 if Settings.reduced_motion or k < 1.0 else absf(sin(float(pr["t"]) * 5.0)) * 0.06
		_pose(e, 0, inv * Transform3D((from.basis.orthonormalized().slerp(stand, k) if k < 1.0 else stand).scaled_local(Vector3.ONE * size), p + up * bob))
		return
	pr["run"] = float(pr["run"]) + delta * float(cfg()["convoy_mps"]) * 1.35
	var rest := path.slice(int(leave_at / STEP_M))
	var lead := ground.distance_to(rest[0])
	var s: float = float(pr["run"]) - lead
	_pose(e, 0, inv * _hopping(rest, s, size, 0, 0.0, ground, lead))
	pr["gone"] = s > (rest.size() - 1) * STEP_M


# --- The Landing Yard -----------------------------------------------------------------------------

## The bath stands at the yard once the convoy has been. The first time it is put down unseen.
func _tend_home() -> void:
	if not home.is_empty():
		var d := (home["node"] as Node3D).global_position.distance_to(_lumi().global_position)
		home["near"] = d < 30.0
		if d < 9.0 and not st().get("told", false) and _free() and _chat("home"):
			st()["told"] = true
		return
	if not done() or not parade.is_empty() or so.globe.site_manager.planet_id != "verdance":
		return
	var pad := so.globe.site_manager.pad_xf(0).origin
	if pad.distance_to(_lumi().global_position) > 130.0:
		return
	var s := st()
	if not s.has("home"):
		if not _free():
			return
		for k: int in TRIES:
			_tries += 1
			var up := pad.normalized()
			var r: float = 13.0 + float(_tries % 80) * 0.35
			var p := so.globe.terrain.ground((pad + SphereGrid.frame(up).x.rotated(up, _tries * 2.39996) * r).normalized())
			var cam := get_viewport().get_camera_3d()
			if cam and cam.is_position_in_frustum(p + up * 0.5) and cam.global_position.distance_to(p) < 60.0:
				continue
			var why := why_not(p, 0.0, true)
			if why != "":
				_misses[why] = int(_misses.get(why, 0)) + 1
				if _tries % 200 == 0:
					print("[ducks] no place for the bath yet: %s" % str(_misses))
					_misses.clear()
				continue
			var to := (pad - p).slide(p.normalized())
			var f := SphereGrid.frame(p.normalized())
			var d := p.normalized()
			s["home"] = [d.x, d.y, d.z, atan2(to.dot(f.x), to.dot(f.z))]
			break
		if not s.has("home"):
			return
	var a: Array = s["home"]
	var at := so.globe.terrain.ground(Vector3(a[0], a[1], a[2]).normalized())
	home = _stand("tub", Transform3D((SphereGrid.frame(at.normalized()) * Basis(Vector3.UP, float(a[3]))).scaled_local(Vector3.ONE * BIG), at))
	home["near"] = false
	home["t"] = 0.0
	var e: Dictionary = items.register(home["node"], 2.9, tr("E   greet the ducks"), greet, func() -> bool: return not home.is_empty() and (home["pulse"] as Dictionary).is_empty())
	e["low"] = true
	if DevHooks.has("ducks") and _dev_use == INF:
		_dev_use = 0.0
	print("[ducks] at home, %.0f m from the pad" % at.distance_to(pad))


func greet() -> void:
	for i: int in (home["ducks"] as Array).size():
		var wait: float = i * 0.13
		home["pulse"][i] = -wait / PULSE_S
		var t: Transform3D = (home["node"] as Node3D).global_transform * (home["ducks"][i] as Transform3D)
		get_tree().create_timer(maxf(wait, 0.01), false).timeout.connect(quack.bind(t.origin, t.basis.y.length(), -6.0))


## The ones in the water bob and turn, slowly. Nothing moves while Lumi is away.
func _float_home(delta: float) -> void:
	_tick_pulse(home, delta)
	if Settings.reduced_motion:
		return
	home["t"] = float(home["t"]) + delta
	var t: float = home["t"]
	for i: int in DuckProps.AFLOAT:
		if (home["pulse"] as Dictionary).has(i):
			continue
		var d: Transform3D = home["ducks"][i]
		_pose(home, i, Transform3D(Basis(Vector3.UP, sin(t * 0.31 + i * 1.7) * 0.5) * Basis(Vector3.RIGHT, sin(t * 1.3 + i) * 0.05) * d.basis,
			d.origin + Vector3(sin(t * 0.23 + i) * 0.03, sin(t * 1.6 + i * 2.1) * 0.012, 0)))


# --- Small things ---------------------------------------------------------------------------------

func _lumi() -> Patch:
	return so.w.get("patch") as Patch if so and so.w else null


## Juno and Lumi's few words, as small talk (story/banter.gd): only when nobody else is speaking.
func _chat(id: String) -> bool:
	var b := so.w.get_node_or_null("Banter") as Banter
	var bar := Subtitles.current
	if b == null or not b.playing.is_empty() or not b.tag("juno") or not b.play_free() or not is_instance_valid(bar) or bar.needs_bar():
		return false
	b.play({"id": "ducks_" + id, "beats": cfg()["chats"][id]})
	return true


## --ducks: the ground round Lumi is clean and the Nth sight comes at once, before his eyes
## (7: the bath).
## --ducks-use=S walks him up and presses E on each from S seconds after the start.
func _dev() -> void:
	var lumi := _lumi()
	st()["since"] = 1.0e6
	if Loader.active:
		return
	if not has_meta("dev_clean"):
		set_meta("dev_clean", true)
		var tut := so.w.get("tutorial") as Tutorial
		if tut and not tut.done():
			tut.skip()
		var f := so.w.get("field") as SphereField
		for c: int in f.hexes_near(lumi.global_position, 3):
			f.force_clean(c)
	var e := home if done() and not home.is_empty() and parade.is_empty() else sight
	if e.is_empty() or e.get("woken", false) or e.has("dev") or DevHooks._elapsed < _dev_use:
		return
	var node: Node3D = e["node"]
	if not e.has("dev_at"):
		e["dev_at"] = DevHooks._elapsed
		var up := node.global_basis.y
		lumi.global_position = so.globe.terrain.ground((node.global_position + node.global_basis.orthonormalized() * Vector3(1.7, 0, 2.1)).normalized()) + up * 0.2
		lumi.global_basis = Basis.looking_at(-node.global_basis.z, up)
		so.cam.reset_frame(lumi.forward())
		so.cam.snap()
	elif DevHooks._elapsed > float(e["dev_at"]) + DevHooks.get_f("ducks-wait", 1.5):
		e["dev"] = true
		print("[ducks] E: %s" % so.interact_prompt(lumi))
		so.try_interact(lumi)
