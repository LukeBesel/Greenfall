class_name ParcelWork
extends Node3D
## One parcel between worlds (story/world_parcels.gd owns it, says when, and keeps what is done).
## The old world's half is here and serves every parcel: the pieces to choose from stand round the home
## base, robots carry boxes to the rocket, and Lumi brings the ones he likes to three open boxes. A parcel
## says what a piece looks like (piece, in_box) and may put its own way of finding them in its place.
## The new world's half is the parcel's own: set_up, new_card, new_target, and stand for what stays.
##
## set_out, set_up and stand are called twice a second while Lumi is there: each does its work once.
## Everything made here goes in close(), when Lumi leaves the base.

const NEAR_M: float = 38.0          # the pieces to choose from: this far from the pad and further
const FAR_M: float = 105.0
const APART_M: float = 16.0
const BOX_M: float = 8.5            # the boxes stand this far from the rocket
const CLEAR_M: float = 5.0          # and this far from anything else that uses E
const PACKERS: Array[String] = ["scoopie", "haulbug", "scoopie", "scoopie", "haulbug", "scoopie"]
const PACK_SPEED: float = 1.9

var parcels: WorldParcels
var world: Node
var def: Dictionary = {}
var site: int = -1
var open: bool = false              ## there is something to do here now
var busy: bool = false              ## a scene plays: the card is away and E does nothing

var _offers: Array[Node3D] = []     # the pieces to choose from (null: taken)
var _box: Node3D
var _held: int = -1                 # the offer in Lumi's arms
var _held_look: Node3D
var _packers: Array[Dictionary] = []


# --- What a parcel says for itself ------------------------------------------------------------------

## A piece as it stands to be chosen ("field"), in Lumi's arms ("arms") or in its box ("box").
func piece(_i: int, _where: String) -> Node3D:
	return Node3D.new()


## Where a piece can be found in a hex, best first. Empty: not in this one.
func places_in(_cell: int) -> PackedVector3Array:
	return PackedVector3Array()


## The new world's half: everything to do, set out once.
func set_up() -> void:
	pass


## What stays at the new base for good, as far as it is built.
func stand() -> void:
	pass


func new_card() -> Dictionary:
	return {}


func new_target() -> Variant:
	return null


## Lumi leaves the base. A parcel with things of its own frees them and calls super().
func close() -> void:
	for n: Node3D in _offers:
		free_thing(n)
	_offers.clear()
	free_thing(_box)
	_box = null
	_drop_held()
	for p: Dictionary in _packers:
		free_thing(p["node"])
	_packers.clear()
	open = false


# --- Helpers ----------------------------------------------------------------------------------------

func free_thing(n: Variant) -> void:
	if not is_instance_valid(n):
		return
	var use: Interactables = world.get("interactables") as Interactables if is_instance_valid(world) else null
	if use != null:
		use.unregister(n)
	(n as Node3D).queue_free()


func own_thing(n: Node3D, r: float, prompt: Callable, on_use: Callable, enabled: Callable) -> void:
	var use: Interactables = world.get("interactables") as Interactables
	var e: Dictionary = use.register(n, r, prompt, on_use, enabled)
	e["over_sled"] = true  # the hover-sled parked beside it: the nearer of the two has E
	use.mark_build(e, true)


func lumi() -> Vector3:
	return (world.get("patch") as Node3D).global_position


func field() -> SphereField:
	return world.get("field") as SphereField


func pad() -> Vector3:
	return OrbitSites.of(world).sm.pad_xf(site).origin


func upright(p: Vector3, toward: Vector3) -> Transform3D:
	var up: Vector3 = p.normalized()
	var ahead: Vector3 = (toward - p).slide(up)
	ahead = ahead.normalized() if ahead.length() > 0.1 else SphereGrid.frame(up).z
	return Transform3D(Basis(up.cross(ahead).normalized(), up, ahead), field().terrain.ground(up))


func say(lines: Array) -> void:
	var said: Array[String] = []
	for l: Variant in lines:
		said.append(tr(str(l)))
	StoryArc.speak(world, said)


## Something else that uses E is so near that it could take the key from the boxes.
func _is_crowded(p: Vector3) -> bool:
	return (world.get("interactables") as Interactables).crowds(p, CLEAR_M)


func is_open(p: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 1.8
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = ball
	ask.transform = Transform3D(Basis(), p + p.normalized() * 2.3)
	ask.collision_mask = PhysLayers.WORLD
	return get_world_3d().direct_space_state.intersect_shape(ask, 1).is_empty()


## The parcel is done: a slow look from `a` to `z` at `look` (global places) while WREN says def["last"].
## It waits until the screen is free.
func finish(a: Vector3, z: Vector3, look: Vector3) -> void:
	busy = true
	WorldParcels.offer = false
	WorldParcels.state(str(def["id"]))["at"] = "done"
	parcels.keep()
	GameState.add_currency("parts", BigNum.from_float(float(def.get("parts", 0))))
	await _finish_view(a, z, look)
	open = false
	busy = false


func _same_visit(host: int, flags: Dictionary, pid: String) -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(world) \
		and world.get_instance_id() == host and world.is_inside_tree() and not world.is_queued_for_deletion() \
		and is_same(GameState.flags, flags) and PlanetCfg.current == pid


## The payment above is final. A flight within this world still gets the off-camera finish below.
func _finish_view(a: Vector3, z: Vector3, look: Vector3) -> void:
	if not is_instance_valid(world):
		return
	var host: int = world.get_instance_id()
	var flags: Dictionary = GameState.flags
	var pid: String = PlanetCfg.current
	var past: float = 0.0
	var calm: float = 0.0
	while is_here() and (past < 1.6 or calm < 0.3):
		await StoryScene.frame(self)
		if not _same_visit(host, flags, pid):
			return
		past += get_process_delta_time()
		calm = calm + get_process_delta_time() if is_free() else 0.0
	if is_here():
		await _last_look(a, z, look)
	else:  # he took the rocket meanwhile: nothing is left here to look at
		in_the_dark()
		EventBus.toast.emit(tr(str(def["done"])), "reward")


## Lumi is still at the base all this belongs to, and not on his way to another one.
func is_here() -> bool:
	if not is_instance_valid(world) or world.get("launching") == true:
		return false
	var sites: OrbitSites = OrbitSites.of(world)
	return sites == null or is_instance_valid(sites) and is_instance_valid(sites.purpose) and sites.purpose.site == site


## Nothing else has the screen. A film that began under an open menu or map played on behind it, and
## when that closed, Lumi could walk about in the middle of the film.
func is_free() -> bool:
	if not is_here():
		return false
	var story: HomewardDirector = HomewardDirector.of(world)
	return story == null or story._quiet()


## The screen is black before the last look: what nobody should see change does so now.
func in_the_dark() -> void:
	pass


func _last_look(a: Vector3, z: Vector3, look: Vector3) -> void:
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	film.cam.far = 7000.0
	film.fade_to(1.0, 0.5)
	await film.hold(0.6)
	in_the_dark()
	var up: Vector3 = look.normalized()
	var cam: Camera3D = film.cam  # the film lets go of it while the move still runs
	cam.fov = 48.0
	Cine.camera_move(cam, func(k: float) -> void:
		cam.look_at_from_position(a.lerp(z, k), look, up), 17.0)
	film.fade_to(0.0, 1.0)
	await film.hold(1.4)
	var wren := world.get("wren") as Wren
	for l: Variant in def["last"]:
		if wren != null:
			wren._pass[tr(str(l))] = true  # heard here also before this planet has a signal tower
		film.wren(tr(str(l)))
		if await film.hold(4.6):
			break
	EventBus.toast.emit(tr(str(def["done"])), "reward")
	Audio.play("fanfare", 1.0, -8.0)
	await film.end()


# --- The old world: choose, stow, and robots packing ------------------------------------------------

func set_out() -> void:
	if _box != null:
		return
	var s: Dictionary = WorldParcels.state(str(def["id"]))
	if not s.get("spots") is Array or (s["spots"] as Array).size() < (def["offers"] as Array).size():
		s["spots"] = _find_spots()
		parcels.keep()
	var mid: Vector3 = pad()
	var reach: TargetReach = TargetReach.for_world(world, true)
	var side: Vector3 = _clear_side(mid)
	_box = Node3D.new()
	_box.name = "Boxes"
	add_child(_box)
	_box.global_transform = upright(reach.open_spot(mid + side * BOX_M, _is_crowded), mid)
	own_thing(_box, 3.4, func() -> String: return "E   " + tr(str(def["stow_prompt"])), _stow, func() -> bool: return _held >= 0)
	_dress_box()
	for i: int in (def["offers"] as Array).size():
		if (s.get("taken", []) as Array).has(i) or i >= (s["spots"] as Array).size():
			_offers.append(null)
			continue
		_offers.append(null)
		lay(i)
	_send_packers(mid, side)
	if (s.get("taken", []) as Array).is_empty() and not s.has("met"):
		s["met"] = true
		say(def["arrive"])


## Piece `i` stands at its spot, to be picked up.
func lay(i: int) -> void:
	var v: Array = WorldParcels.state(str(def["id"]))["spots"][i]
	var n := Node3D.new()
	n.add_child(piece(i, "field"))
	n.add_child(_ribbon())
	add_child(n)
	n.global_transform = upright(Vector3(v[0], v[1], v[2]), pad())
	own_thing(n, 2.8, func() -> String: return "E   " + tr(str(def["pick_prompt"])), _lift.bind(i), func() -> bool: return _held < 0 and not busy)
	_offers[i] = n


func old_card() -> Dictionary:
	if _held >= 0:
		return {"text": tr(str(def["stow"])), "desc": tr(str(def["stow_why"]))}
	return {"text": tr(str(def["pick"])) % WorldParcels.taken(def).size(), "desc": tr(str(def["pick_why"]))}


func old_target() -> Variant:
	if _box == null:
		return null
	if _held >= 0:
		return _box.global_position
	var best: Variant = null
	for n: Node3D in _offers:
		if n != null and (best == null or n.global_position.distance_to(lumi()) < (best as Vector3).distance_to(lumi())):
			best = n.global_position
	return best


func _find_spots() -> Array:
	var ground: SphereField = field()
	var sm: SiteManager = OrbitSites.of(world).sm
	var reach: TargetReach = TargetReach.for_world(world, true)
	var mid: Vector3 = pad()
	var cells: Array[int] = []
	for c: int in sm.regions[0]:
		var away: float = ground.hex_center(c).distance_to(mid)
		if away >= NEAR_M and away <= FAR_M and not ground.is_water(c) and sm.cells.state[c] != 5 and ground.hex_hub[c] == 0:
			cells.append(c)
	var clean: Array[int] = cells.filter(func(c: int) -> bool: return ground.is_clean(c))
	var near := func(a: int, b: int) -> bool: return ground.hex_center(a).distance_squared_to(mid) < ground.hex_center(b).distance_squared_to(mid)
	clean.sort_custom(near)
	cells.sort_custom(near)
	var out: Array = []
	var gap: float = APART_M
	while out.size() < (def["offers"] as Array).size() and gap > 4.0:
		for c: int in clean + cells:
			if out.size() == (def["offers"] as Array).size():
				break
			for p: Vector3 in places_in(c):
				if out.any(func(v: Array) -> bool: return Vector3(v[0], v[1], v[2]).distance_to(p) < gap):
					break
				if is_open(p) and reach.reach(p) == "":
					out.append([p.x, p.y, p.z])
					break
		gap *= 0.7
	return out


func soil_in(c: int) -> PackedVector3Array:
	var out := PackedVector3Array()
	var ground: SphereField = field()
	var garden: Garden = world.get("garden") as Garden
	var towns: Array = garden._towns() if garden != null else []
	var mid: Vector3 = ground.hex_center(c)
	var frame: Basis = SphereGrid.frame(mid.normalized())
	for i: int in 13:
		var off: Vector3 = Vector3.ZERO if i == 0 else frame.x.rotated(frame.y, TAU * i / 6.0) * ground.hex_size * (0.35 if i < 7 else 0.65)
		var p: Vector3 = ground.terrain.ground((mid + off).normalized())
		if towns.all(func(t: Array) -> bool: return is_soil(t[0], (t[1] as Transform3D) * p)):
			out.append(p)
	return out


static func is_soil(town: VerdanceSite, at_: Vector3) -> bool:
	if Vector2(at_.x, at_.z).length() > town.town_r + 2.0:
		return true
	if Garden.paved(town.layout, at_.x, at_.z):
		return false
	for lot: Dictionary in town._lots:
		var d: Vector2 = (Vector2(at_.x, at_.z) - (lot["c"] as Vector2)).abs()
		if maxf(d.x, d.y) < Garden.LOT_HALF + 0.3:
			return false
	return true


func _clear_side(mid: Vector3) -> Vector3:
	var frame: Basis = SphereGrid.frame(mid.normalized())
	var best: Vector3 = frame.x
	var best_m: float = -1.0
	for i: int in 16:
		var dir: Vector3 = frame.x.rotated(frame.y, TAU * i / 16.0)
		var m: float = _free_m(mid, dir, 26.0)
		if m > best_m + 0.5:
			best_m = m
			best = dir
	return best


func _free_m(mid: Vector3, dir: Vector3, far: float) -> float:
	var up: Vector3 = mid.normalized()
	var ray := PhysicsRayQueryParameters3D.create(mid + dir * 5.0 + up * 0.9, mid + dir * far + up * 0.9, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return far if hit.is_empty() else (hit["position"] as Vector3).distance_to(mid)


func _lift(i: int) -> void:
	if _held >= 0 or _offers[i] == null:
		return
	_held = i
	var gone: Node3D = _offers[i]
	_offers[i] = null
	Vfx.burst("dust", gone.global_position + gone.global_basis.y * 0.2, FxPalette.dust(0.4), 0.7)
	Audio.play("pop", 0.8, -4.0)
	free_thing(gone)
	_held_look = Node3D.new()
	_held_look.add_child(piece(i, "arms"))
	(world.get("patch") as Node3D).add_child(_held_look)
	_held_look.position = Vector3(0, 1.25, 0)


func _drop_held() -> void:
	_held = -1
	if is_instance_valid(_held_look):
		_held_look.queue_free()
	_held_look = null


func _stow() -> void:
	if _held < 0:
		return
	var s: Dictionary = WorldParcels.state(str(def["id"]))
	var taken: Array = s.get_or_add("taken", [])
	taken.append(_held)
	_drop_held()
	Audio.play("thud", 1.1, -6.0)
	Vfx.burst("sparkle", _box.global_position + _box.global_basis.y * 1.2, Color(0.7, 1.0, 0.6), 0.8)
	_dress_box()
	if taken.size() >= int(def["picks"]):
		s["at"] = "back"
		Audio.play("fanfare", 1.0, -9.0)
		say([def["packed_line"]])
		for n: Node3D in _offers:  # the others stay where they grow
			var use: Interactables = world.get("interactables") as Interactables
			if n != null:
				use.unregister(n)
	parcels.keep()


func _dress_box() -> void:
	for old: Node in _box.get_children():
		old.queue_free()
	var taken: Array = WorldParcels.state(str(def["id"])).get("taken", [])
	for k: int in int(def["picks"]):
		var box: Node3D = open_box()
		box.position = Vector3((k - 1) * 1.35, 0.0, 0.0)
		_box.add_child(box)
		if k < taken.size():
			box.add_child(piece(int(taken[k]), "box"))


func _send_packers(mid: Vector3, side: Vector3) -> void:
	var up: Vector3 = mid.normalized()
	var fleet: Variant = world.get("fleet")
	var crew: int = (fleet as SphereFleet).crew.units.size() if fleet is SphereFleet else 0
	var n: int = clampi(3 + crew / 12, 3, PACKERS.size())
	var far: float = maxf(_free_m(mid, side, 26.0) - 2.5, BOX_M + 5.0)
	for i: int in n:
		var bot := RobotVisual.new()
		add_child(bot)
		bot.build(PACKERS[i], "salvage")
		var lane: Vector3 = up.cross(side).normalized() * (3.4 + 1.7 * (i % 3)) * (1.0 if i % 2 == 0 else -1.0)
		var load_: Node3D = crate()
		load_.scale = Vector3.ONE * 0.62
		load_.position = Vector3(0, 1.05, 0.1)
		bot.add_child(load_)
		_packers.append({"node": bot, "crate": load_, "a": mid + side * far + lane, "b": mid + side * 5.5 + lane * 0.8, "k": float(i) / n, "dir": 1.0, "wait": 0.4 * i})
	_pack(0.0)


func _process(delta: float) -> void:
	_pack(delta)


func _pack(delta: float) -> void:
	for p: Dictionary in _packers:
		var bot: Node3D = p["node"]
		if float(p["wait"]) > 0.0:
			p["wait"] = float(p["wait"]) - delta
			if delta > 0.0:
				continue
		var a: Vector3 = p["a"]
		var b: Vector3 = p["b"]
		var k: float = clampf(float(p["k"]) + float(p["dir"]) * PACK_SPEED * delta / a.distance_to(b), 0.0, 1.0)
		var there: Vector3 = b if float(p["dir"]) > 0.0 else a
		var to: Transform3D = upright(a.lerp(b, k), there)
		if delta > 0.0 and to.origin.distance_to(lumi()) < 1.5:
			continue  # Lumi stands in the way: wait
		p["k"] = k
		if (delta <= 0.0 or k > 0.0 and k < 1.0):
			bot.global_transform = Transform3D(bot.global_basis.orthonormalized().slerp(to.basis, 1.0 if delta <= 0.0 else minf(1.0, delta * 5.0)), to.origin)
		if k >= 1.0 or k <= 0.0:
			p["dir"] = -1.0 if k >= 1.0 else 1.0
			p["wait"] = 1.3
			(p["crate"] as Node3D).visible = k <= 0.0
			if bot.global_position.distance_to(lumi()) < 30.0:
				Audio.play_at("thud", bot.global_position, 1.3, -12.0)


# --- What the things look like -----------------------------------------------------------------------

func crate() -> Node3D:
	var b := KitMesh.Builder.new(5117, OchreSites.KIT_PALETTE, "repaired")
	KitProps.crate(b, KitMesh.xf(Vector3.ZERO), Vector3(1.05, 0.7, 1.05))
	return KitMesh.instance(b, "repaired", false)


## A box without a lid, filled with soil or whatever `fill` is painted like.
func open_box(fill: Color = Color(0.2, 0.13, 0.08)) -> Node3D:
	var b := KitMesh.Builder.new(5117, OchreSites.KIT_PALETTE, "repaired")
	for k: int in 4:
		b.box("paint:crate", Vector3(1.05, 0.55, 0.08), KitMesh.xf(Vector3.ZERO, Vector3(0, 90 * k, 0)) * KitMesh.xf(Vector3(0, 0.275, 0.485)), 0.02)
		b.box("dark_steel", Vector3(0.09, 0.6, 0.09), KitMesh.xf(Vector3.ZERO, Vector3(0, 90 * k, 0)) * KitMesh.xf(Vector3(0.5, 0.3, 0.5)), 0.01)
	var out: Node3D = KitMesh.instance(b, "repaired", false)
	var soil := MeshInstance3D.new()
	var slab := BoxMesh.new()
	slab.size = Vector3(0.94, 0.4, 0.94)
	soil.mesh = slab
	soil.position.y = 0.22
	soil.material_override = paint(fill)
	out.add_child(soil)
	return out


## A little flag on a stake: the robots marked what is good enough to take.
func _ribbon() -> Node3D:
	var b := KitMesh.Builder.new(77, OchreSites.KIT_PALETTE, "repaired")
	b.cyl("dark_steel", 0.02, 1.15, KitMesh.xf(Vector3(0.75, 0, 0)), 0.004, 6)
	var out: Node3D = KitMesh.instance(b, "repaired", false)
	var flag := MeshInstance3D.new()
	var cloth := PrismMesh.new()
	cloth.size = Vector3(0.26, 0.42, 0.015)
	flag.mesh = cloth
	flag.position = Vector3(0.96, 1.0, 0)
	flag.rotation_degrees.z = -90.0
	flag.material_override = paint(Color(0.2, 0.75, 0.85))
	out.add_child(flag)
	return out


func paint(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.95
	return m
