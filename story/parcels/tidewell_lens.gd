extends ParcelWork
## A lens for the Pan Light. On Ochre Lumi holds pieces of glass up to the light: a clear one throws a bright
## patch on the ground, a cloudy one doesn't, and he may put it down again. At Saltpan Landing he sends the
## glass up into the lighthouse's empty ring, then walks round a crank on the water side (or holds E) and
## lets the light rest on three marks, each of which answers with a lamp of its own. After that the light
## goes round by itself at night.
##
## The lighthouse is Tidewell's own (HubLandmarkNode), and it turns its two empty rings all day once the
## base is up. The lens, a mirror and the beam hang on that turning part, so there is one light and one turn;
## only while Lumi has the crank does this script hold the angle.
## own: {"seen": [offers held up], "fit": the lens is in, "az": where the light looks, "lit": marks that
## answered}.

const Props := preload("res://story/parcels/tidewell_lens_props.gd")
const STRAW := Color(0.72, 0.55, 0.26)
const PATCH_M: float = 1.5
const TOP_M := Vector3(0, 1.62, 0.1)    # a piece held up, from Lumi's feet
const RING: float = PI - 0.5            # the lens ring's place on the turning part (the whole one when broken)
const RING_AT := Vector3(0, 1.3, 1.35)
const CRANK := Vector3(0, 0, -10.0)     # behind the lighthouse, over the water
const MARKS: Dictionary = {"buoy": [105.0, 28.0], "rock": [242.0, 25.0], "boat": [186.0, 42.0]}  # degrees round the light, metres
const WATER_Y: float = HexField.WATER_Y - 0.75
const DUSK: float = 0.79
const DUSK_S: float = 6.0
const GEAR: float = 0.6                 # the light turns this much of Lumi's way round the crank
const PULL: float = 0.32                # radians a second with E held
const NEAR_DEG: float = 5.0
const REST_S: float = 1.3
const WANDER_DEG: float = 13.0          # how far down the light looks between the marks
const FAR_DEG: float = 2.4              # and when it goes round by itself

var _down: Node3D
var _patch: MeshInstance3D
var _case: Node3D                       # the glass beside the rocket
var _carry: Node3D
var _foot: Node3D
var _deck: Node3D
var _bars: Node3D
var _arrow: Node3D
var _lens: Node3D
var _lens_mats: Array[StandardMaterial3D] = []
var _beam: MeshInstance3D
var _flare: MeshInstance3D
var _pool: MeshInstance3D
var _spot: SpotLight3D
var _marks: Array[Node3D] = []
var _glow: Array[float] = []
var _light: HubLandmarkNode
var _shine: float = 1.0                 # comes up once the lens is in
var _tilt: float = deg_to_rad(FAR_DEG)
var _az: float = 0.0
var _rest: float = 0.0
var _round: float = NAN                 # Lumi's bearing from the crank a frame ago
var _pulling: float = 0.0
var _dusk: Tween
var _t: float = 0.0


func _process(delta: float) -> void:
	super(delta)
	_t += delta
	_hold_up()
	_turn(delta)
	_glimmer(delta)


func close() -> void:
	for n: Node3D in [_down, _patch, _case, _carry, _foot, _deck, _lens, _pool]:
		free_thing(n)
	for n: Node3D in _marks:
		free_thing(n)
	_down = null
	_patch = null
	_case = null
	_carry = null
	_foot = null
	_deck = null
	_lens = null
	_pool = null
	_marks.clear()
	_glow.clear()
	_let_go()
	super()


# --- Ochre: which piece is clear ----------------------------------------------------------------------

static func seen(d: Dictionary) -> Array:
	return WorldParcels.own(d).get_or_add("seen", [])


static func has_seen(d: Dictionary, i: int) -> bool:
	return seen(d).any(func(v: Variant) -> bool: return int(v) == i)


## How much of the lens is cloudy: 0 none .. 1 all of it. A cloudy lens gives a wider, softer light.
static func cloudy(d: Dictionary) -> float:
	var n: int = 0
	for i: Variant in WorldParcels.taken(d):
		n += 1 if str(d["offers"][int(i)]) == "cloudy" else 0
	return float(n) / int(d["picks"])


func piece(i: int, where: String) -> Node3D:
	var kind: String = str(def["offers"][i])
	if where == "field":
		return Props.find(kind if has_seen(def, i) else "dusty", i)
	var out := Node3D.new()
	var p: Node3D = Props.piece(kind, 0.66 if where == "arms" else 0.6, true)
	if where == "box":
		p.position = Vector3(0, 0.52, 0)
		p.rotation_degrees = Vector3(-78, 20.0 + 40.0 * i, 0)
	else:
		p.position = Vector3(0, 0.55, 0.1)
		p.rotation_degrees = Vector3(-35, 0, 0)
	out.add_child(p)
	return out


func places_in(cell: int) -> PackedVector3Array:
	return soil_in(cell)


func open_box(_fill: Color = STRAW) -> Node3D:
	var out: Node3D = super(STRAW)
	var hay: MeshInstance3D = Props.straw(0.44)
	hay.position.y = 0.43
	out.add_child(hay)
	return out


## The packers carry straw.
func crate() -> Node3D:
	return open_box()


func set_out() -> void:
	if _down == null:
		_down = Node3D.new()
		_down.name = "PutDown"
		add_child(_down)
		own_thing(_down, 1.5, func() -> String: return "E   " + tr(str(def["down_prompt"])), put_down, _may_put_down)
	super()


func _may_put_down() -> bool:
	return _held >= 0 and _box != null and not busy and _box.global_position.distance_to(lumi()) > 3.8


func _lift(i: int) -> void:
	super(i)
	if _held != i:
		return
	if not has_seen(def, i):
		seen(def).append(i)
		parcels.keep()
	Audio.play("ding" if str(def["offers"][i]) == "clear" else "thud", 1.2, -8.0)


## Where Lumi stands, or back where it lay if there is no room for it here.
func put_down() -> void:
	if _held < 0:
		return
	var i: int = _held
	var at: Vector3 = field().terrain.ground(lumi().normalized())
	var others: bool = _offers.any(func(n: Node3D) -> bool: return n != null and n.global_position.distance_to(at) < 4.0)
	if not others and at.distance_to(lumi()) < 1.0 and is_open(at) and TargetReach.for_world(world, true).reach(at) == "":
		WorldParcels.state(str(def["id"]))["spots"][i] = [at.x, at.y, at.z]
	_drop_held()
	lay(i)
	Audio.play("pop", 0.7, -6.0)
	parcels.keep()


func old_card() -> Dictionary:
	if _held < 0:
		return super()
	if str(def["offers"][_held]) == "cloudy":
		return {"text": tr(str(def["cloudy"])), "desc": tr(str(def["cloudy_why"]))}
	return {"text": tr(str(def["stow"])), "desc": tr(str(def["clear_why"]))}


## The nearest piece, but not one he already knows to be cloudy.
func old_target() -> Variant:
	if _box == null or _held >= 0:
		return super()
	var best: Variant = null
	for i: int in _offers.size():
		if _offers[i] == null or str(def["offers"][i]) == "cloudy" and has_seen(def, i):
			continue
		if best == null or _offers[i].global_position.distance_to(lumi()) < (best as Vector3).distance_to(lumi()):
			best = _offers[i].global_position
	return best if best != null else super()


## The light through the piece in his arms falls on the ground, away from the sun (at night: the moon).
func _hold_up() -> void:
	if _down != null:
		_down.global_position = lumi()
	if _held < 0 or not is_instance_valid(_held_look):
		free_thing(_patch)
		_patch = null
		return
	if _patch == null:
		_patch = Props.quad(Props.PATCH, Vector2(PATCH_M, PATCH_M), true)
		(_patch.material_override as ShaderMaterial).set_shader_parameter("clear_k", 1.0 if str(def["offers"][_held]) == "clear" else 0.0)
		add_child(_patch)
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	var up: Vector3 = lumi().normalized()
	var from: Vector3 = up
	if sky != null and sky.sun != null and sky.moon != null:
		from = (sky.sun if sky.sun.visible else sky.moon).global_basis.z
		(_patch.material_override as ShaderMaterial).set_shader_parameter("energy", lerpf(0.6, 1.15, sky.daylight))
	var away: Vector3 = -from.slide(up) / maxf(from.dot(up), 0.3) * TOP_M.y
	if away.length() < 0.9:  # high noon: not under his feet
		away = (away if away.length() > 0.05 else (world.get("patch") as Node3D).global_basis.z.slide(up)).normalized() * 0.9
	var to: Vector3 = field().terrain.ground((lumi() + away.limit_length(2.2)).normalized())
	_patch.global_transform = upright(to + up * 0.07, lumi())
	_patch.global_position = to + up * 0.07


# --- Saltpan Landing: the glass goes up -----------------------------------------------------------------

func _own() -> Dictionary:
	return WorldParcels.own(def)


static func fitted(d: Dictionary) -> bool:
	return bool(WorldParcels.own(d).get("fit", false))


static func lit(d: Dictionary) -> int:
	return int(WorldParcels.own(d).get("lit", 0))


func pan_light() -> HubLandmarkNode:
	if is_instance_valid(_light) and _light.is_inside_tree():
		return _light
	_light = null
	var home: SitePrefab = OrbitSites.of(world).sm.prefab(site)
	if home != null and home.content != null:
		for c: Node in home.content.get_children():
			if c.get("_landmark_node") is HubLandmarkNode:
				_light = c.get("_landmark_node")
	return _light


func new_card() -> Dictionary:
	if not fitted(def):
		var k: String = "fetch" if _carry == null else "fit"
		return {"text": tr(str(def[k])), "desc": tr(str(def[k + "_why"]))}
	if not _at_crank():
		return {"text": tr(str(def["crank"])), "desc": tr(str(def["crank_why"]))}
	return {"text": tr(str(def["turn"][str(def["marks"][mini(lit(def), 2)])])), "desc": tr(str(def["turn_why"])) % lit(def)}


func new_target() -> Variant:
	if pan_light() == null:
		return null
	if not fitted(def):
		return _case.global_position if _carry == null and _case != null else (_foot.global_position if _foot != null else null)
	if not _at_crank() or lit(def) >= _marks.size():
		return _light.global_transform * CRANK
	return (_marks[lit(def)].get_node("Lamp") as Node3D).global_position


func set_up() -> void:
	if pan_light() == null:
		return
	_build_crank()
	if fitted(def) or _foot != null:
		return
	_foot = Node3D.new()
	_foot.name = "Foot"
	add_child(_foot)
	_foot.global_transform = _light.global_transform * Transform3D(Basis(), Vector3(-0.4, 0, 4.0))
	own_thing(_foot, 2.8, func() -> String: return "E   " + tr(str(def["fit_prompt"])), fit, func() -> bool: return _carry != null and not busy)
	_case = _glass_box()
	add_child(_case)
	_case.global_transform = _beside_rocket()
	own_thing(_case, 3.0, func() -> String: return "E   " + tr(str(def["fetch_prompt"])), take_box, func() -> bool: return _carry == null and _case.visible and not busy)


## The three pieces in one box of straw, with the mirror at the back.
func _glass_box() -> Node3D:
	var out: Node3D = open_box()
	var kinds: Array = _kinds()
	for k: int in kinds.size():
		var p: Node3D = Props.piece(kinds[k], 0.5, false)
		p.position = Vector3(-0.24 + 0.24 * k, 0.62, 0.1)
		p.rotation_degrees = Vector3(-18, 68, 0)
		out.add_child(p)
	var back: MeshInstance3D = Props.mirror()
	back.scale = Vector3.ONE * 0.46
	back.position = Vector3(0, 0.66, -0.34)
	back.rotation_degrees = Vector3(-10, 0, 0)
	out.add_child(back)
	return out


func _kinds() -> Array:
	var out: Array = WorldParcels.taken(def).map(func(i: Variant) -> String: return str(def["offers"][int(i)]))
	while out.size() < int(def["picks"]):
		out.append("clear")
	return out


## Open ground or deck by the landing pad, towards the lighthouse but clear of the ship.
func _beside_rocket() -> Transform3D:
	var mid: Vector3 = pad()
	var up: Vector3 = mid.normalized()
	var ahead: Vector3 = (_light.global_position - mid).slide(up).normalized()
	var reach: TargetReach = TargetReach.for_world(world, true)
	for m: float in [7.0, 8.5, 10.0]:
		for i: int in 8:  # the deck's corners first: the ship's nose is ahead
			var turn: float = (PI * 0.25 + PI / 6.0 * (i / 2)) * (1.0 if i % 2 == 0 else -1.0)
			var p: Vector3 = _floor(mid + ahead.rotated(up, turn) * m)
			if is_open(p) and reach.reach(p) == "":
				return Transform3D(upright(p, mid).basis, p)
	return Transform3D(upright(mid + ahead * 8.0, mid).basis, _floor(mid + ahead * 8.0))


## What Lumi would stand on there: the ground, or a deck over it.
func _floor(p: Vector3) -> Vector3:
	var up: Vector3 = p.normalized()
	var ground: Vector3 = field().terrain.ground(up)
	var ray := PhysicsRayQueryParameters3D.create(ground + up * 2.2, ground - up * 0.2, PhysLayers.WORLD)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return ground if hit.is_empty() else hit["position"]


func take_box() -> void:
	_case.visible = false
	_carry = _glass_box()
	_carry.scale = Vector3.ONE * 0.8
	_carry.position = Vector3(0, 1.2, 0)
	(world.get("patch") as Node3D).add_child(_carry)
	Audio.play("pop", 0.8, -4.0)


static func _fit_view(cam: Camera3D, x: Transform3D) -> void:
	var up: Vector3 = x.basis.y
	cam.fov = 52.0
	if Settings.reduced_motion:
		# Keep both the glass at Lumi's feet and the rings above in view.
		cam.look_at_from_position(x * Vector3(14, 9, 25), x * Vector3(0, 8.2, 1), up)
		return
	cam.create_tween().tween_method(func(k: float) -> void:
		cam.look_at_from_position(x * Vector3(6.0, 3.5, 12.0).lerp(Vector3(-5.5, 14.0, 10.5), k), x * Vector3(0, 4.0, 1.0).lerp(Vector3(0.6, 15.0, 0), k), up), 0.0, 1.0, 5.2).set_trans(Tween.TRANS_SINE)


## The glass and the mirror rise into the rings while the evening comes, and the light goes on.
func fit() -> void:
	if _carry == null or busy or pan_light() == null:
		return
	busy = true
	WorldParcels.offer = false
	_own()["fit"] = true
	parcels.keep()
	free_thing(_carry)
	_carry = null
	var film := Cine.new()
	film.world = world
	add_child(film)
	film.begin()
	var x: Transform3D = _light.global_transform
	_fit_view(film.cam, x)
	_az = 0.55
	_seize()
	_evening()
	_shine = 0.0
	stand()
	_lens.visible = false
	var parts: Array[Node3D] = []
	for k: int in 4:
		var p: Node3D = Props.mirror() if k == 3 else Props.piece(_kinds()[k], 1.0, false)
		add_child(p)
		p.global_transform = x * Transform3D(Basis().scaled(Vector3.ONE * 0.5), Vector3(-0.4, 1.4, 4.0))
		parts.append(p)
		p.visible = k == 0
		var from: Vector3 = p.position
		var to: Vector3 = _lens.global_position if k < 3 else _light._spin.global_transform * (Basis(Vector3.UP, RING + PI) * RING_AT)
		var tw: Tween = p.create_tween()
		tw.tween_interval(0.7 * k)
		tw.tween_callback(p.show)
		tw.tween_method(func(t: float) -> void:
			var s: float = lerpf(0.5, 1.0, t)
			p.global_transform = Transform3D(x.basis * Basis(Vector3.UP, _az + (1.0 - t) * 5.0) * Basis(Vector3.BACK, TAU / 3.0 * k * t) * Basis().scaled(Vector3.ONE * s), from.lerp(to, t) + x.basis.z * sin(t * PI) * 2.2), 0.0, 1.0, 2.6).set_trans(Tween.TRANS_SINE)
		tw.tween_callback(func() -> void: Audio.play("ding", 0.8 + 0.12 * k, -6.0))
	await film.hold(5.0)
	for p: Node3D in parts:
		p.queue_free()
	_lens.visible = true
	Audio.play("chime", 0.8, -5.0)
	var first: float = deg_to_rad(float(MARKS["buoy"][0]) - 40.0)
	create_tween().tween_property(self, "_shine", 1.0, 2.0).set_trans(Tween.TRANS_SINE)
	create_tween().tween_property(self, "_az", first, 4.5).set_trans(Tween.TRANS_SINE)
	await film.hold(4.6)
	await film.end()
	_own()["az"] = first
	free_thing(_foot)
	free_thing(_case)
	_foot = null
	_case = null
	busy = false
	parcels.keep()
	say(def["evening"])


## The day goes over into dusk, unless it is dark already.
func _evening() -> void:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	if sky == null or sky.daylight < 0.3 or _dusk != null and _dusk.is_running():
		return
	var from: float = sky.spin
	var way: float = fposmod(sky.phase_for(DUSK, _light.global_position) - from, TAU)
	_dusk = create_tween()
	_dusk.tween_method(func(k: float) -> void:
		sky.spin = fposmod(from + way * k, TAU)
		GameState.flags["orbit_spin"] = sky.spin, 0.0, 1.0, DUSK_S).set_trans(Tween.TRANS_SINE)


# --- What stays: the lens, the beam, the crank, the marks ---------------------------------------------------

func stand() -> void:
	if not fitted(def) or pan_light() == null or _light._spin == null:
		return
	_build_crank()
	if not is_instance_valid(_lens):
		_az = float(_own().get("az", 0.0))
		_build_lens()
	while _marks.size() < (def["marks"] as Array).size():
		_build_mark(str(def["marks"][_marks.size()]))


func _build_lens() -> void:
	_lens = Node3D.new()
	_lens.name = "PanLens"
	_light._spin.add_child(_lens)
	_lens.transform = Transform3D(Basis(Vector3.UP, RING), Basis(Vector3.UP, RING) * RING_AT)
	_lens_mats.clear()
	for k: int in 3:
		var g := MeshInstance3D.new()
		g.mesh = Props.third(false)
		var m: StandardMaterial3D = Props.glass(_kinds()[k])
		_lens_mats.append(m)
		g.material_override = m
		g.rotation.z = TAU / 3.0 * k
		_lens.add_child(g)
	var back: MeshInstance3D = Props.mirror()
	_lens.add_child(back)
	back.position = Vector3(0, 0, -2.0 * RING_AT.z)
	_beam = Props.beam()
	_lens.add_child(_beam)
	_flare = Props.quad(Props.GLOW, Vector2(7.0, 7.0))
	_flare.position.z = 0.35
	_lens.add_child(_flare)
	_spot = SpotLight3D.new()
	_spot.light_color = Props.WARM
	_spot.spot_range = 90.0
	_spot.spot_attenuation = 0.4
	_spot.shadow_enabled = false
	_spot.rotation.y = PI
	_beam.add_child(_spot)
	_pool = Props.quad(Props.POOL, Vector2.ONE, true)
	add_child(_pool)
	for g: MeshInstance3D in [_beam, _flare, _pool]:
		(g.material_override as ShaderMaterial).set_shader_parameter("color", Props.WARM)


func _build_crank() -> void:
	if _deck != null:
		return
	_deck = Node3D.new()
	_deck.name = "Crank"
	add_child(_deck)
	_deck.global_transform = _light.global_transform * Transform3D(Basis(), CRANK)
	_deck.add_child(Props.deck(-CRANK.z - 3.2))
	_bars = Props.bars()
	_deck.add_child(_bars)
	_arrow = Props.arrow()
	_deck.add_child(_arrow)
	var hx: float = Props.DECK.x * 0.5
	var hz: float = Props.DECK.z * 0.5
	TideProps.solid_box(_deck, Vector3.ZERO, Basis(), Vector3(0, -0.6, 0), Vector3(Props.DECK.x, 1.2, Props.DECK.z), Vector3.ZERO, PhysLayers.WORLD)
	TideProps.solid_cyl(_deck, Vector3.ZERO, Basis(), Vector3.ZERO, Vector3(0, 1.0, 0), Props.LEVER)
	TideProps.solid_box(_deck, Vector3.ZERO, Basis(), Vector3(0, 0.45, -hz + 0.1), Vector3(Props.DECK.x, 0.9, 0.12))
	for s: float in [-1.0, 1.0]:
		TideProps.solid_box(_deck, Vector3.ZERO, Basis(), Vector3(s * (hx - 0.1), 0.45, 0), Vector3(0.12, 0.9, Props.DECK.z - 0.2))
	own_thing(_deck, 2.9, func() -> String: return "E   " + tr(str(def["crank_prompt"])), pull, func() -> bool: return fitted(def) and not busy)


func _build_mark(kind: String) -> void:
	var way: Array = MARKS[kind]
	var a: float = deg_to_rad(float(way[0]))
	var n: Node3D = Props.mark(kind)
	add_child(n)
	var at: Vector3 = _light.global_transform * (Vector3(sin(a), 0, cos(a)) * float(way[1]) + Vector3(0, WATER_Y, 0))
	if kind == "boat":  # the water left it on the bank
		n.global_transform = upright(at, _light.global_position)
		n.rotate_object_local(Vector3.UP, 1.9)
		n.rotate_object_local(Vector3.BACK, 0.1)
		TideProps.solid_box(n, Vector3.ZERO, Basis(), Vector3(0, 0.8, 0), Vector3(2.2, 1.7, 5.8))
	else:
		n.global_transform = Transform3D(_light.global_basis, at)
		TideProps.solid_cyl(n, Vector3.ZERO, Basis(), Vector3(0, -0.5, 0), Vector3(0, 2.0, 0), 1.1 if kind == "buoy" else 1.9)
	n.set_meta("rest", n.global_transform)
	_marks.append(n)
	_glow.append(1.0 if _marks.size() <= lit(def) else 0.0)


# --- Turning ------------------------------------------------------------------------------------------------

func _at_crank() -> bool:
	return _deck != null and _deck.global_position.distance_to(lumi()) < 4.0


## This script holds the angle; the lighthouse stops turning by itself.
func _seize() -> void:
	if is_instance_valid(_light):
		_light.set_process(_light.waking())
		_light._angle = _az - RING
		_light._pose()


func _let_go() -> void:
	_round = NAN
	_pulling = 0.0
	if is_instance_valid(_light):
		_light.set_process(_light.waking() or _light._turning())


## E: the light turns for as long as it is held, to the next mark and no further.
func pull() -> void:
	_pulling = 0.35


## Radians from where the light looks to mark `i`.
func off_mark(i: int) -> float:
	return angle_difference(_az, deg_to_rad(float(MARKS[str(def["marks"][i])][0])))


func _turn(delta: float) -> void:
	if not is_instance_valid(_lens) or not is_instance_valid(_light):
		return
	var all: bool = lit(def) >= _marks.size()
	if busy and not all:
		_seize()
		return
	var pushed: float = _walked_round() if _at_crank() and not busy else 0.0
	if _pulling > 0.0:  # for as long as the key is down, and a moment for a short press
		_pulling = maxf(_pulling, 0.1) if Input.is_action_pressed("interact") else maxf(0.0, _pulling - delta)
	if not _at_crank() or busy:
		_pulling = 0.0
	if all:
		if pushed == 0.0 and _pulling <= 0.0:
			if not _light.is_processing():
				_let_go()
			_az = _light._angle + RING
			if not _light.powered:
				_az += delta * _light.data.spin_speed
				_seize()
		else:
			_push(pushed * GEAR if _pulling <= 0.0 else PULL * delta)
	else:
		if _at_crank():
			_evening()
		var off: float = off_mark(lit(def))
		if _pulling > 0.0:
			pushed = clampf(off, -PULL * delta, PULL * delta) / GEAR
		if pushed != 0.0:
			_push(pushed * GEAR)
		_settle(delta, off, pushed != 0.0 and _pulling <= 0.0)
		_seize()
	_arrow.rotation.y = _az


func _push(by: float) -> void:
	_az = wrapf(_az + by, -PI, PI)
	_bars.rotate_y(by / GEAR)
	_seize()


## How far Lumi went round the crank since the last frame.
func _walked_round() -> float:
	var p: Vector3 = _deck.global_transform.affine_inverse() * lumi()
	var now: float = atan2(p.x, p.z)
	var before: float = _round
	_round = now
	if is_nan(before) or Vector2(p.x, p.z).length() > 3.0:
		return 0.0
	var by: float = angle_difference(before, now)
	return by if absf(by) > 0.0004 and absf(by) < 0.5 else 0.0


## Near its mark the light slips onto it by itself, and after a moment there the mark answers.
func _settle(delta: float, off: float, walking: bool) -> void:
	if absf(off) > deg_to_rad(NEAR_DEG):
		_rest = 0.0
		return
	if not walking:
		_az = wrapf(_az + off * minf(1.0, delta * 2.0), -PI, PI)
	_rest += delta
	if _rest < REST_S:
		return
	_rest = 0.0
	var n: int = lit(def)
	_own()["lit"] = n + 1
	_own()["az"] = _az
	parcels.keep()
	Audio.play("chime", 0.75 + 0.12 * n, -6.0)
	if n + 1 >= _marks.size():
		var x: Transform3D = _light.global_transform
		finish(x * Vector3(15.0, 5.0, 25.0), x * Vector3(19.0, 8.0, 29.0), x * Vector3(-1.0, 9.6, -14.0))


# --- The light itself -----------------------------------------------------------------------------------------

func _glimmer(delta: float) -> void:
	for i: int in _marks.size():
		_glow[i] = move_toward(_glow[i], 1.0 if i < lit(def) else 0.0, delta / 1.6)
		var lamp: MeshInstance3D = _marks[i].get_node("Lamp")
		var k: float = smoothstep(0.0, 1.0, _glow[i]) * lerpf(1.0, 0.35, _day()) * (0.92 + 0.08 * sin(_t * 0.8 + i * 2.0))
		(lamp.material_override as StandardMaterial3D).emission_energy_multiplier = 5.0 * k
		((lamp.get_node("Glow") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("energy", 1.5 * k)
		if str(def["marks"][i]) == "buoy":
			var rest: Transform3D = _marks[i].get_meta("rest")
			_marks[i].global_transform = rest * Transform3D(Basis(Vector3.RIGHT, 0.05 * sin(_t * 0.9)) * Basis(Vector3.BACK, 0.06 * sin(_t * 0.7 + 1.0)), Vector3(0, 0.05 * sin(_t * 1.1), 0))
	if not is_instance_valid(_lens) or not is_instance_valid(_light):
		return
	var all: bool = lit(def) >= _marks.size()
	var night: float = 1.0 - _day()
	var watch: Node = world.get_node_or_null("WindRun/WindWatch")  # that night Lumi turns a beam of its own up there
	var on: float = 0.0 if watch != null and bool(watch.get("running")) else _shine * (night if all else maxf(night, 0.35))
	var soft: float = cloudy(def)
	_tilt = lerp_angle(_tilt, deg_to_rad(FAR_DEG) if all else _down_angle(), minf(1.0, delta * 1.6))
	var drop: float = _light.data.spin_at.y + RING_AT.y - WATER_Y
	var far: float = drop / tan(maxf(_tilt, 0.001))
	var reach: float = minf(drop / sin(maxf(_tilt, 0.001)), 170.0)
	var low: float = 1.0 - smoothstep(110.0, 170.0, far)   # 1 while the light falls on the water near by
	var wide: float = (0.8 + reach * 0.035) * (1.0 + 0.4 * soft)
	_beam.rotation.x = _tilt
	_beam.visible = on > 0.01
	var b: ShaderMaterial = _beam.material_override
	b.set_shader_parameter("energy", on * lerpf(0.52, 0.4, soft))
	b.set_shader_parameter("reach", reach)
	b.set_shader_parameter("r1", wide)
	b.set_shader_parameter("far_fade", 1.0 - low)
	(_flare.material_override as ShaderMaterial).set_shader_parameter("energy", on * 0.8)
	_flare.visible = on > 0.01
	for m: StandardMaterial3D in _lens_mats:
		m.emission_energy_multiplier = 1.6 * on
	_spot.visible = on * low > 0.02
	_spot.light_energy = 16.0 * on * low
	_spot.spot_angle = rad_to_deg(atan(wide / reach)) * 1.15
	_pool.visible = _spot.visible
	if _pool.visible:
		var flat: Vector3 = Basis(Vector3.UP, _az) * Vector3(0, 0, far + RING_AT.z)
		_pool.global_transform = _light.global_transform * Transform3D(Basis(Vector3.UP, _az) * Basis().scaled(Vector3(wide * 2.4, 1.0, wide * 2.4 / sin(_tilt))), flat + Vector3(0, WATER_Y + 0.12, 0))
		(_pool.material_override as ShaderMaterial).set_shader_parameter("energy", 0.75 * on * low)


func _day() -> float:
	var sky: SkyDirector = world.get("sky_director") as SkyDirector
	return smoothstep(0.15, 0.75, sky.daylight) if sky != null else 1.0


## Down to a mark when the light is near it, out over the water between them.
func _down_angle() -> float:
	var out: float = deg_to_rad(WANDER_DEG)
	var drop: float = _light.data.spin_at.y + RING_AT.y - WATER_Y
	for i: int in _marks.size():
		var near: float = exp(-pow(off_mark(i) / deg_to_rad(22.0), 2.0))
		out = lerpf(out, atan((drop - 1.2) / (float(MARKS[str(def["marks"][i])][1]) - RING_AT.z)), near)
	return out
