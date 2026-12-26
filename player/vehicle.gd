class_name HoverSled
extends Node3D
## [orbD] Lumi's hover-sled for the long ground between hubs on a walkable globe: a buyable
## Upgrades entry ("hover_sled", 3 tiers, globe only) and a parked sled near the start pad.
## Riding it is Lumi's own SphereMotor retuned: a higher top speed (speed_mult), heavier inertia
## (lower accel / decel, slower turns), a softer boost on top (Shift / LS, the Settings "boost"
## action). Interact (E / A) by the parked sled to get on; interact again to get off where you are.
## Tiers keep the big later planets quick (owner, Nov 8): tier 1 cruises ~14 m/s and boosts to
## ~30 m/s (a 1.7 km Verdance hop in about a minute), tier 3 ~20 / ~48 m/s for Anvil's 2.5 km.
## Dev: --orbit-sled[=TIER] (owned and mounted at the start), --orbit-sled-lap (drive a lap).

signal mounted_changed(on: bool)

const UPGRADE_ID: String = "hover_sled"
const STAT: String = "sled_tier"
const TIERS: Array[Dictionary] = [
	{"speed_mult": 3.0, "boost_mult": 2.2, "accel": 6.0, "decel": 4.5, "turn": 3.5},
	{"speed_mult": 3.6, "boost_mult": 2.3, "accel": 7.0, "decel": 5.0, "turn": 3.8},
	{"speed_mult": 4.3, "boost_mult": 2.4, "accel": 8.0, "decel": 5.5, "turn": 4.0},
]
## Lumi floats this much higher on the sled (the deck sits under him).
const RIDE_LIFT: float = 0.55
const REACH: float = 3.0
const PEARL := Color(0.92, 0.91, 0.88)
const ACCENT := Color(1.0, 0.5, 0.16)
const GLOW := Color(0.3, 0.88, 1.0)

var lumi: Patch
var tier: int = 1
var mounted: bool = false
var _got_off: bool = false  # until Lumi has walked out of REACH, or has had a screen open
var _saved: Dictionary = {}
var _model: Node3D
var _mesh: MeshInstance3D
var _exhaust: Array[MeshInstance3D] = []
var _lamp: SpotLight3D
var _glow_mat: StandardMaterial3D
var _t: float = 0.0
var _lit: bool = false
var _bank: float = 0.0
var _pitch: float = 0.0
var _prev_fwd := Vector3.ZERO
var _prev_spd: float = 0.0
var _own_t: float = 0.0
var _calling: bool = false  # flying in after a call: no E, no unbury
var _ride_bales: Array[JunkCube] = []  # [O081] bales Lumi pressed on this ride: E picks them up first


## Adds the hover-sled to the Upgrades list for this session (globe scenes only, so the flat
## game's list is unchanged). Idempotent.
static func register_upgrade() -> void:
	if Economy.upgrade_defs.has(UPGRADE_ID):
		return
	var def: Dictionary = {
		"id": UPGRADE_ID, "name": "Hover Sled",  # l10n
		"tab": "patch", "icon": "tread",
		"desc": "A hover-sled for the long roads between bases. Each level is faster and steadier.",  # l10n
		"stat": STAT, "mode": "add", "amount": 1.0, "unit": "", "first_cost": 10000, "base_cost": 2500, "growth": 6.0, "max_level": 3,
	}
	Economy.upgrade_defs[UPGRADE_ID] = def
	Economy.upgrade_order.append(UPGRADE_ID)
	Economy._index_upgrades()


## Owned tier (0 = not bought).
static func owned_tier() -> int:
	return int(round(Economy.stat(STAT))) if Economy.upgrade_defs.has(UPGRADE_ID) else 0


static func tune(t: int) -> Dictionary:
	return TIERS[clampi(t, 1, TIERS.size()) - 1]


func _ready() -> void:
	_model = _build_model()
	add_child(_model)
	visible = owned_tier() > 0  # [v1yard]
	EventBus.cube_made.connect(_on_cube_made)


## _ride() keeps the motor up frame by frame. When the game stops under it (the pages after a film play on, so
## nothing else holds it) or the world is left, the motor stops too. _ride() starts it again.
func _notification(what: int) -> void:
	if mounted and (what == NOTIFICATION_PAUSED or what == NOTIFICATION_EXIT_TREE):
		Audio.loop("sled_loop", 0.0)


func _process(delta: float) -> void:
	_t += delta
	if _got_off and lumi and is_inside_tree() and (global_position.distance_to(lumi.global_position) > REACH and (lumi.sphere_motor == null or lumi.sphere_motor.grounded) or _screen_open()):
		_got_off = false
	_own_t -= delta
	if _own_t <= 0.0:  # [v1yard] no vehicle at the start: the parked sled shows once it is bought
		_own_t = 0.5
		visible = mounted or owned_tier() > 0
		if visible and not mounted and not _calling:
			_unbury()
	if not visible:
		return
	_set_lit(mounted or _calling)
	if _calling and not mounted:  # called (player/sled_call.gd): it flies in by itself, engines lit
		_model.position = Vector3(0, sin(_t * 3.2) * 0.02, 0)
		_model.rotation = Vector3(-0.1, 0, 0)
		_glow_mat.albedo_color.a = 0.6
		for c: MeshInstance3D in _exhaust:
			c.scale = Vector3(1.2, 1.6 + sin(_t * 31.0) * 0.06, 1.2)
	elif mounted and lumi and lumi.sphere_motor:
		_ride(delta)
	else:
		_model.position = Vector3(0, sin(_t * 1.6) * 0.02, 0)
		_model.rotation = Vector3.ZERO
		_glow_mat.albedo_color.a = 0.0


## Ride animation: the sled floats under Lumi with a hover bob, banks into turns, noses up as it
## speeds up and dips as it brakes; the exhaust glow stretches with speed and flares on boost.
func _ride(delta: float) -> void:
	var m: SphereMotor = lumi.sphere_motor
	var spd: float = m.hv.length()
	var fwd: Vector3 = m.fwd
	var turn: float = 0.0
	if _prev_fwd != Vector3.ZERO and delta > 0.0:
		turn = _prev_fwd.signed_angle_to(fwd, lumi.up()) / delta  # rad/s, + = left
	_prev_fwd = fwd
	var acc: float = (spd - _prev_spd) / maxf(delta, 0.001)
	_prev_spd = spd
	var k: float = 1.0 - exp(-6.0 * delta)
	_bank = lerpf(_bank, clampf(turn * spd * 0.012, -0.32, 0.32), k)
	_pitch = lerpf(_pitch, clampf(-acc * 0.012, -0.12, 0.08), k)
	_model.position = Vector3(0, -RIDE_LIFT - 0.12 + sin(_t * 3.2) * 0.02 * (1.0 - minf(spd / 25.0, 0.7)), 0)
	_model.rotation = Vector3(_pitch, 0, _bank)
	var boost: float = m.boost_t
	Audio.loop("sled_loop", 0.45 + 0.55 * minf(spd / 25.0, 1.0), 0.9 + 0.25 * minf(spd / 25.0, 1.0))
	var heat: float = clampf(0.25 + spd / 30.0 + boost * 0.6, 0.0, 1.3)
	_glow_mat.albedo_color.a = clampf(heat * 0.55, 0.0, 0.8)
	for c: MeshInstance3D in _exhaust:
		c.scale = Vector3(1.0 + boost * 0.4, 0.6 + heat * 1.4 + sin(_t * 31.0) * 0.06, 1.0 + boost * 0.4)


## The sled is on its way after a call: it can't be ridden until it has landed.
func set_calling(on: bool) -> void:
	_calling = on


## Trims, headlamp and tail lights are lit only while it runs (kit rule: nothing glows when off).
func _set_lit(on: bool) -> void:
	if on == _lit or _mesh == null:
		return
	_lit = on
	KitMat.apply(_mesh, "restored", on)
	_lamp.light_energy = 1.6 if on else 0.0


func _unhandled_input(event: InputEvent) -> void:
	if lumi == null or not Settings.just_pressed(event, "interact"):
		return
	if lumi.input is PlayerInput and not (lumi.input as PlayerInput).enabled:
		return  # a screen has the keys (the map leaves the game running): E there threw Lumi off the sled
	if use():
		get_viewport().set_input_as_handled()


## What E does to the sled: gets him off, or on when it is his to ride. False: E is not the sled's.
func use() -> bool:
	if mounted:
		dismount()
	elif takes_e():
		mount()
	else:
		return false
	if lumi.input is PlayerInput:  # Lumi reads E (and A, the hop) from the device: the same press picked up a bale
		(lumi.input as PlayerInput).swallow()
	return true


## [O224] A town that streams in (or grows) where the sled was parked can bury it in a building, out
## of E's reach. While Lumi is near, a parked sled inside a solid moves to the nearest open ground, and
## one with nothing under it comes down.
func _unbury() -> void:
	if lumi == null or lumi.world == null or not is_inside_tree() or global_position.distance_to(lumi.global_position) > 60.0:
		return
	var t: TargetReach = TargetReach.for_world(lumi.world, true, lumi)
	if t == null:
		return
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 0.6, 1.8)
	q.shape = box
	q.collision_mask = PhysLayers.SOLID
	var u: Vector3 = global_position.normalized()
	# A site's own ground (Rime's drifts) is not in the group "ground": there the box clears a slope.
	q.transform = Transform3D(global_basis, global_position + u * (0.9 if TargetReach.rolling() else 0.5))
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(q, 4):
		var co: Object = hit.get("collider")
		if co is Node and (co as Node).is_in_group("ground"):
			continue
		# Only its nose or tail touches something (a fence, a wall): it stays where he left it. The look for
		# a spot is half as long as the sled, so it hopped on towards him, again and again.
		var up_m: float = (global_position - t.terrain.ground(u)).dot(u) + (0.2 if TargetReach.rolling() else 0.0)
		if t.why_ground(u) != "building" and not t._solid(u, null, up_m):
			break
		var to: Vector3 = _dug_out(t, u)
		global_transform = Transform3D(SphereMath.basis_from_up_fwd(to.normalized(), -global_basis.z), to)
		return
	# Left in mid-air in an older save, or the trash under it is gone: down to what is under it.
	if lumi.sphere != null:
		var low: Vector3 = _under(global_position + u * 0.3)
		if (global_position - low).dot(u) > 0.3 and global_position.distance_to(lumi.global_position) < 40.0 and _base_stands():
			global_position = low


## Whether what the sled is parked on has been built: the base, or the pieces between the bases (Tidewell's
## causeways and piers), which have colliders near Lumi only. After Continue its deck may still be missing.
func _base_stands() -> bool:
	var os_: OrbitSites = OrbitSites.of(lumi.world)
	if os_ == null or os_.sm == null or os_.so == null or os_.so.globe == null:
		return true
	var i: int = os_.so.globe.site_at(global_position)
	if i >= 0:
		return os_.sm.prefab(i) != null and os_.sm.prefab(i).is_built
	var between: Node3D = os_.outskirts if is_instance_valid(os_.outskirts) else os_.hinterland
	return not is_instance_valid(between) or not between.has_method("is_settled") or bool(between.call("is_settled"))


## The nearest open ground, looked for from Lumi's side while he is in reach: the first free spot round
## the sled lay as often as not behind it, up to 5 m from him, once he had got off on a low heap.
func _dug_out(t: TargetReach, u: Vector3) -> Vector3:
	var him: Vector3 = lumi.global_position
	if him.distance_to(global_position) > REACH:
		return t.set_down(global_position)
	var to: Vector3 = t.set_down(him + (global_position - him).slide(u).limit_length(1.2))
	return to if (to - him).slide(u).length() < REACH - 0.4 else t.set_down(him)


## Prompt for the HUD when Lumi is near the parked sled ("" otherwise).
func prompt() -> String:
	return tr("Ride the hover-sled") if takes_e() else ""


## E belongs to the parked sled: the prompt and the key both ask here, so they can't disagree. Parked
## by the rocket, E rode the sled while the screen offered the rocket's list, and nobody could fly.
func takes_e() -> bool:
	if lumi != null and lumi.process_mode == Node.PROCESS_MODE_DISABLED:
		return false  # he is in the rocket: the E that skips the flight took a sled parked by the pad along
	if lumi == null or mounted or _calling or lumi.has_meta("aboard") or owned_tier() <= 0 or global_position.distance_to(lumi.global_position) > REACH:
		return false  # [v1yard] not there until it is bought
	return not _bale_first() and not _rocket_first() and not _bench_first()  # [O081] Patch's "pick up" prompt has E


## The rocket's entry when it is what E would use here (OrbitSites marks it "over_sled"), else {}. A job's own
## spot counts like the rocket (Interactables.mark_build, `free`): ridden up to the crane on Tidewell, E put
## him back on the sled instead of working the lever. Not while the spot has no use for E (Ochre's bell oven
## with no sand in it, Sam's photo box once all are found): there E would do nothing at all.
func _rocket() -> Dictionary:
	var ia := lumi.world.get("interactables") as Interactables if lumi.world else null
	var e := ia.nearest(lumi.global_position) if ia else {}
	return e if e.get("over_sled", false) or (e.get("free", false) and Interactables.wants_e(e)) else {}


## The rocket in reach. The nearer of the two has E, except right after getting off: whoever rides up
## to the rocket wants to fly. A few steps away the sled is back.
func _rocket_first() -> bool:
	var e := _rocket()
	if e.is_empty():
		return false
	return _got_off or (e["node"] as Node3D).global_position.distance_to(lumi.global_position) < global_position.distance_to(lumi.global_position)


## The workbench right after a ride: whoever rides up to it wants to open it. The screen offered it
## while he rode, the first E got him off and every E after that put him back on the sled. Once a screen
## has been open E is the sled's again, so he can ride on. (Any screen: beside the radio, which has E
## before the bench does, he could neither open the bench nor ride. But not by the rocket: its own list
## is a screen too, and E went to the sled after a look at it.)
func _bench_first() -> bool:
	return _got_off and _at_bench()


func _at_bench() -> bool:
	return lumi.world != null and lumi.world.has_method("near_bench") and bool(lumi.world.call("near_bench"))


## The mouse player's bar is no such screen: its Use is his E, and he opens it for every press.
func _screen_open() -> bool:
	if lumi.world == null or not lumi.world.has_method("any_screen_open") or not _rocket().is_empty():
		return false
	var bar := MouseBar.of(lumi.world)
	return (bar == null or not bar.is_open) and bool(lumi.world.call("any_screen_open"))


## [O081] A bale Lumi pressed while riding keeps E once he is off: getting off to collect it
## leaves him 1.6 m from the sled, inside REACH, and E rode the sled again instead. [X012] Only
## those bales: any other bale lying by the parked sled leaves E to the sled, as before
## (tools/walk_input.gd "E by the sled: Lumi gets on").
func _bale_first() -> bool:
	for i: int in range(_ride_bales.size() - 1, -1, -1):
		if not is_instance_valid(_ride_bales[i]) or _ride_bales[i].carried:
			_ride_bales.remove_at(i)  # sold, merged or already picked up
	if _ride_bales.is_empty():
		return false
	var c: JunkCube = lumi.pickup_target()
	return c != null and _ride_bales.has(c)


func _on_cube_made(_info: Dictionary) -> void:
	if not mounted or lumi == null:
		return
	var c: Variant = lumi.get("_ejected_bale")  # Patch._spawn_cube sets it just before cube_made
	if c is JunkCube and is_instance_valid(c):
		_ride_bales.append(c)


func mount() -> void:
	if mounted or lumi == null or lumi.sphere_motor == null:
		return
	tier = maxi(owned_tier(), 1)
	_ride_bales.clear()  # [X012] bales of the last ride left on the ground are plain bales now
	var m: SphereMotor = lumi.sphere_motor
	_saved = {"speed_mult": m.speed_mult, "boost_mult": m.boost_mult, "accel": m.accel, "decel": m.decel,
		"turn": m.turn_rate, "ride": m.ride_height}
	var k: Dictionary = tune(tier)
	m.speed_mult = float(k["speed_mult"])
	m.boost_mult = float(k["boost_mult"])
	m.accel = float(k["accel"])
	m.decel = float(k["decel"])
	m.turn_rate = float(k["turn"])
	m.ride_height = float(_saved["ride"]) + RIDE_LIFT
	get_parent().remove_child(self)
	lumi.add_child(self)
	transform = Transform3D.IDENTITY
	mounted = true
	_stop_toggles()
	_prev_fwd = Vector3.ZERO
	Audio.play("whoosh", 1.4, -8.0)
	mounted_changed.emit(true)


func dismount() -> void:
	if not mounted or lumi == null:
		return
	var step: Vector3 = _clear_step()  # [O088] while he still rides: the ground under the sled
	var m: SphereMotor = lumi.sphere_motor
	m.speed_mult = float(_saved.get("speed_mult", 1.0))
	m.boost_mult = float(_saved.get("boost_mult", 4.0))
	m.accel = float(_saved.get("accel", 16.0))
	m.decel = float(_saved.get("decel", 22.0))
	m.turn_rate = float(_saved.get("turn", 9.0))
	m.ride_height = float(_saved.get("ride", 0.0))
	# The ride's speed stays with the sled: kept, it threw him 20 m on from a boost at level 1 and over
	# 50 m at level 3, past the spot chosen above and far out of reach of the sled. Walking pace was still
	# too much from a boost's height: 3.4 m from it on one of six rides in the start town.
	m.hv = Vector3.ZERO
	var at: Vector3 = _under(lumi.global_position)
	var root: Node = lumi.get_parent()
	lumi.remove_child(self)
	root.add_child(self)
	global_transform = Transform3D(lumi.global_basis, at)
	_model.position = Vector3.ZERO
	_model.rotation = Vector3.ZERO
	lumi.global_position += step
	mounted = false
	_stop_toggles()
	_got_off = true
	Audio.loop("sled_loop", 0.0)
	Audio.play("whoosh", 1.1, -12.0)
	mounted_changed.emit(false)


## A walk or a boost switched on (not held) ends as he gets on or off: the speed is another one.
func _stop_toggles() -> void:
	if lumi.input is SphereInput:
		(lumi.input as SphereInput).clear_toggles()


## Where the sled is left: on the ground, deck or roof under it, however high it was. On the boost's
## lift, over a crest or off a ledge it stayed parked in the air, now and then out of E's reach. Trash
## does not count: it goes as he cleans and would leave the sled in the air (_unbury moves it aside).
func _under(p: Vector3, with_trash: bool = false) -> Vector3:
	var u: Vector3 = lumi.up()
	if not lumi.is_inside_tree() or lumi.sphere == null:
		return p - u * RIDE_LIFT
	var gnd: Vector3 = p - u * lumi.sphere.altitude(p)
	var skip: Array[RID] = [lumi.get_rid()]
	var junk: Node = lumi._junk_node() if lumi.world else null  # its wrecks (a stove, a tank) are on PROP only
	for i: int in 8:
		var hit := lumi.get_world_3d().direct_space_state.intersect_ray(
			PhysicsRayQueryParameters3D.create(p, gnd, lumi.sphere_motor.ray_mask, skip))
		if hit.is_empty():
			break
		var on := hit["collider"] as CollisionObject3D
		if with_trash or on == null or on.collision_layer & PhysLayers.MOUND == 0 and not (junk and junk.is_ancestor_of(on)):
			return hit["position"]
		skip.append(hit["rid"])
	return gnd


## [O088] Where he steps off: 1.6 m to his right as before, else left, back, forward (then the
## same at 2.4 m), the first spot his body fits with nothing solid in between (a wall, a fence, a
## bridge railing), ground within STEP_DROP of what the sled rides on (not off a deck, a roof or a
## crate) and no lake he could not walk on (unless the sled is over water already). None: he
## gets off in place, over the parked sled (it has no collider), so he can always get back on.
const STEP_OFFSETS: Array[Vector2] = [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]
const STEP_RANGES: Array[float] = [1.6, 2.4]
const STEP_DROP: float = 0.6


func _clear_step() -> Vector3:
	var b: Basis = lumi.global_basis
	if not lumi.is_inside_tree() or lumi.sphere == null:
		return b.x * 1.6
	var space := lumi.get_world_3d().direct_space_state
	var u: Vector3 = lumi.up()
	var deck: Vector3 = _under(lumi.global_position, true)
	# In the air every spot was too deep below him, and he came down on top of the sled.
	var aloft: bool = (lumi.global_position - deck).dot(u) > lumi.sphere_motor.ride_height + STEP_DROP
	var wet: bool = lumi._water_at(lumi.global_position)
	var hover: bool = lumi.stat("hover_water") >= 1.0 or (lumi.world != null and lumi.world.has_meta("hover_water"))
	for d: Vector3 in _steps(b, u):
		if _step_fits(space, u, deck, d, wet or hover) and not (aloft and lumi.test_move(lumi.global_transform, d)):
			return d
	return Vector3.ZERO


## The spots to try, in order. Beside the rocket or the workbench: the nearest to it first, and none
## out of its reach. A step away from it (always to the right first) gave E back to the sled, so he got
## on and off and never opened what he rode up to.
func _steps(b: Basis, u: Vector3) -> Array:
	var all: Array = []
	for r: float in STEP_RANGES:
		for o: Vector2 in STEP_OFFSETS:
			all.append((b.x * o.x + b.z * o.y) * r)
	var e := _rocket()
	if e.is_empty() and not _at_bench():
		return all
	var goal: Vector3 = lumi.world.call("bench_pos") if e.is_empty() else (e["node"] as Node3D).global_position
	var far: float = SliceOrbit.BENCH_RANGE if e.is_empty() else float(e["r"])
	var to: Vector3 = (goal - lumi.global_position).slide(u)
	all = all.filter(func(d: Vector3) -> bool: return d.distance_to(to) < far - 0.2)
	all.sort_custom(func(p: Vector3, q: Vector3) -> bool: return p.distance_squared_to(to) < q.distance_squared_to(to))
	return all


func _step_fits(space: PhysicsDirectSpaceState3D, u: Vector3, deck: Vector3, d: Vector3, wet_ok: bool) -> bool:
	var to: Vector3 = deck + d
	if not wet_ok and lumi._water_at(to):
		return false
	var ex: Array[RID] = [lumi.get_rid()]
	var gnd: Vector3 = to - u * lumi.sphere.altitude(to)
	var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(to + u * 1.2, to - u * 3.0, PhysLayers.SOLID, ex))
	if not hit.is_empty() and ((hit["position"] as Vector3) - gnd).dot(u) > 0.0:
		gnd = hit["position"]
	if (deck - gnd).dot(u) > STEP_DROP:
		return false
	# Nothing solid on the way at body height: a slim box swept from the sled to the spot (rays
	# slipped between a railing's two bars).
	var sweep := PhysicsShapeQueryParameters3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(0.3, 0.9, 0.3)
	sweep.shape = slab
	sweep.collision_mask = PhysLayers.SOLID
	sweep.exclude = ex
	sweep.transform = Transform3D(lumi.global_basis, deck + u * 0.75)
	sweep.motion = gnd - deck
	if space.cast_motion(sweep)[0] < 1.0:
		return false
	var cs: CollisionShape3D = lumi._shape
	if cs == null or cs.shape == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = cs.shape
	q.collision_mask = PhysLayers.SOLID
	q.exclude = ex
	q.transform = Transform3D(lumi.global_basis, gnd + u * (cs.position.y + 0.02))
	for h2: Dictionary in space.intersect_shape(q, 8):
		if not (h2["collider"] is Node and (h2["collider"] as Node).is_in_group("ground")):
			return false
	return true


# --- Model ------------------------------------------------------------------------------------

## The sled from the shared art kit (art/kit, docs/ART_KIT.md): a bevelled two-tone hull (cream
## with an orange nose and teal skirts), panel seams and bolts, hazard-striped bumper, a padded
## saddle, a handlebar with rubber grips and a small dash, side number decals and nose chevrons,
## a rear rack with a crate, two hover pods with thin cool trim rings, a warm headlamp and red
## tail lights (lit only while it runs), and twin exhaust nozzles with a soft additive glow.
## The kit's cream, orange and teal a shade deeper: these decks lie flat under the sun right in front
## of the camera, and at the kit's own values they burnt out to white and peach.
const PAINT: Dictionary = {"main": "#aea189", "accent": "#b34a12", "crate": "#a8551c", "trim": "#0b626b"}


## Bright at the nozzle, gone at the far end: the glow used to stop in a hard, wide edge.
static func _plume_fade() -> GradientTexture2D:
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.5])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.35), Color.WHITE])
	var tex := GradientTexture2D.new()
	tex.gradient = g
	tex.width = 4
	tex.height = 64
	tex.fill_to = Vector2(0, 1)  # down the cone's side: the top half of the cylinder's map
	return tex


func _build_model() -> Node3D:
	var root := Node3D.new()
	root.name = "SledModel"
	var b := KitMesh.Builder.new(4242, PAINT, "restored")
	# Hull: deck, raised spine, nose wedge, skirts.
	b.box("paint:main", Vector3(1.15, 0.3, 2.2), KitMesh.xf(Vector3(0, 0.38, 0.05)))
	b.box("paint:main", Vector3(0.66, 0.2, 1.15), KitMesh.xf(Vector3(0, 0.6, 0.3)))
	b.box("paint:accent", Vector3(1.05, 0.28, 0.62), KitMesh.xf(Vector3(0, 0.43, -1.1), Vector3(-14, 0, 0)))
	for sx: float in [-1.0, 1.0]:
		b.box("paint:trim", Vector3(0.1, 0.2, 1.8), KitMesh.xf(Vector3(sx * 0.6, 0.3, 0.1)))
		# Panel seams and bolts along each side.
		for z: float in [-0.5, 0.15, 0.8]:
			b.box("dark_steel", Vector3(0.02, 0.22, 0.025), KitMesh.xf(Vector3(sx * 0.585, 0.4, z)), 0.005)
		for z: float in [-0.8, -0.2, 0.45, 0.95]:
			b.add("steel", KitMesh.bolt(0.022, 0.02), KitMesh.xf(Vector3(sx * 0.58, 0.47, z), Vector3(0, 0, sx * -90.0)))
		# Side number and a power label, as decals.
		b.decal("num_01" if sx < 0.0 else "num_02", Vector2(0.26, 0.26), KitMesh.xf(Vector3(sx * 0.585, 0.42, -0.3), Vector3(0, sx * 90.0, 0)))
	b.decal("chevrons", Vector2(0.5, 0.16), KitMesh.xf(Vector3(0, 0.58, -1.1), Vector3(-104, 0, 0)))
	# Bumper with hazard stripes, rear rack with a crate.
	b.box("hazard", Vector3(1.0, 0.13, 0.14), KitMesh.xf(Vector3(0, 0.26, -1.43)))
	b.box("dark_steel", Vector3(0.9, 0.05, 0.5), KitMesh.xf(Vector3(0, 0.56, 1.05)))
	for sx: float in [-0.42, 0.42]:
		b.rod("dark_steel", Vector3(sx, 0.56, 1.3), Vector3(sx, 0.78, 1.3), 0.022)
	b.rod("dark_steel", Vector3(-0.42, 0.78, 1.3), Vector3(0.42, 0.78, 1.3), 0.022)
	KitProps.crate(b, KitMesh.xf(Vector3(0.1, 0.585, 1.02), Vector3(0, 8, 0)), Vector3(0.42, 0.3, 0.36), "paint:crate")
	# Saddle, handlebar, grips, dash.
	b.box("rubber", Vector3(0.48, 0.11, 0.66), KitMesh.xf(Vector3(0, 0.75, 0.35)))
	# The bar stands where Lumi's hands are when he rides (measured, tools/robot_film.gd): it stood
	# 20 cm too far forward and he held on to nothing.
	b.rod("dark_steel", Vector3(0, 0.6, -0.56), Vector3(0, 1.04, -0.42), 0.035)
	b.rod("dark_steel", Vector3(-0.5, 1.07, -0.41), Vector3(0.5, 1.07, -0.41), 0.03)
	for sx: float in [-0.43, 0.43]:
		b.cyl("rubber", 0.045, 0.14, KitMesh.xf(Vector3(sx - 0.07 * signf(sx), 1.07, -0.41), Vector3(0, 0, 90)))
	b.box("dark_steel", Vector3(0.26, 0.1, 0.14), KitMesh.xf(Vector3(0, 1.01, -0.42), Vector3(-30, 0, 0)))
	b.box("trim:cool", Vector3(0.18, 0.012, 0.06), KitMesh.xf(Vector3(0, 1.06, -0.44), Vector3(-30, 0, 0)), 0.003)
	# Lights: warm headlamp lens, red tail lights.
	b.box("dark_steel", Vector3(0.38, 0.14, 0.08), KitMesh.xf(Vector3(0, 0.5, -1.42)))
	b.box("trim:warm", Vector3(0.3, 0.08, 0.02), KitMesh.xf(Vector3(0, 0.5, -1.465)), 0.006)
	for sx: float in [-0.45, 0.45]:
		b.box("trim:red", Vector3(0.14, 0.05, 0.02), KitMesh.xf(Vector3(sx, 0.47, 1.16)), 0.004)
	# Hover pods with thin cool rings underneath; twin exhaust nozzles at the back.
	for z: float in [-0.75, 0.75]:
		b.box("dark_steel", Vector3(1.0, 0.17, 0.5), KitMesh.xf(Vector3(0, 0.14, z)))
		for sx: float in [-0.3, 0.3]:
			b.cyl("trim:cool", 0.16, 0.02, KitMesh.xf(Vector3(sx, 0.045, z)), 0.004, 20)
	for sx: float in [-0.24, 0.24]:
		b.cyl("steel", 0.075, 0.2, KitMesh.xf(Vector3(sx, 0.35, 1.2), Vector3(90, 0, 0)), 0.012, 12)
		b.cyl("dark_steel", 0.055, 0.02, KitMesh.xf(Vector3(sx, 0.35, 1.305), Vector3(90, 0, 0)), 0.004, 12)
	_mesh = KitMesh.instance(b, "restored", false)
	_mesh.name = "Body"
	# Out of Lumi's own hover lamp (its mask leaves this layer out): sitting on the deck it burnt the
	# white and orange hood out to a glare.
	_mesh.layers = FaunaRig.LAYER
	root.add_child(_mesh)
	# Exhaust glow: soft additive cones behind the nozzles, scaled by speed and boost.
	_glow_mat = StandardMaterial3D.new()
	_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glow_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_glow_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glow_mat.albedo_color = Color(GLOW.r, GLOW.g, GLOW.b, 0.0)
	_glow_mat.albedo_texture = _plume_fade()
	for sx: float in [-0.24, 0.24]:
		var cone := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.05
		cm.bottom_radius = 0.0
		cm.height = 0.5
		cm.radial_segments = 10
		cm.cap_top = false
		cm.cap_bottom = false
		cm.rings = 1
		cone.mesh = cm
		cone.material_override = _glow_mat
		cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cone.position = Vector3(sx, 0.35, 1.55)
		cone.rotation_degrees = Vector3(90, 0, 0)
		root.add_child(cone)
		_exhaust.append(cone)
	# Headlamp: a real light while it runs (thin, warm).
	_lamp = SpotLight3D.new()
	_lamp.light_color = Color(1.0, 0.86, 0.66)
	_lamp.light_energy = 0.0
	_lamp.spot_range = 14.0
	_lamp.spot_angle = 32.0
	_lamp.position = Vector3(0, 0.5, -1.5)
	root.add_child(_lamp)
	return root
