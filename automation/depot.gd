class_name Depot
extends Node3D
## The Depot Intake: a rusty pad with a big hungry chute. Patch rolls onto the pad and his carried
## cubes hop off his back into the chute one by one. Loose cubes pushed onto the pad get sucked in.

const PAD_RADIUS: float = 1.7
const FEED_INTERVAL: float = 0.16
const INTAKE_HEIGHT := 3.0

var patch: Node3D  # Patch (set by the scene)
## [outposts] Outpost scales reuse this class: `bare` skips the main depot's visuals (the outpost
## builds its own and sets `mouth_local`), `world` names the slice when the parent isn't it, and
## `value_bonus` is the gain over a basic field scale in this same town.
var bare: bool = false
var world: Node
var pad_radius: float = PAD_RADIUS
var value_bonus: float = 0.0
var feed_interval: float = FEED_INTERVAL
var mouth_local := Vector3.ZERO
var cashed: int = 0  ## bales cashed here this session (dev reports)
var _chute: Node3D
var _chute_mouth: Vector3
var _feed_timer: float = 0.0
var _combo: int = 0
var _combo_timer: float = 0.0
var _scale_post: Node3D  # [yard]
var _mouth_y: float = 0.0  # [v3clear] the bin body's mouth height (follows seat_bin)
var _needle: MeshInstance3D
var _needle_t: float = 0.0
var _heft: float = 1.0  # how far the last bale swings the hand
var _needle_held: bool = false  # MachineMoods has the hand
var _head: Array = []  # [node, its place]: the post, the dial's label and the hand
var _plate: Node3D
var _t: float = 0.0
## False until the player has built the bin and its scale (Camp.build_bin at home, FarYard.build at a
## far base): only the marked spot shows, and nothing is weighed or emptied here.
var standing: bool = true
var _spot: BuildSpot


func _ready() -> void:
	add_to_group("depot")
	if bare:
		_chute_mouth = mouth_local
	else:
		_build()


func _build() -> void:
	# A steel scrap skip on a platform weigh scale. Bales dropped on the scale plate are tipped
	# into the skip and weighed; the dial swings and the payout is logged.
	_plate = DepotPadModel.plate(self, PAD_RADIUS)  # tread plate, drain, hazard border, bumpers, the green deposit border
	_chute = Node3D.new()
	_chute.position = Vector3(0, 0, -2.7)
	add_child(_chute)
	_build_body(TrashBin.level())  # [camp] the bin's body follows its level (automation/trash_bin.gd)
	TrashBin.events.changed.connect(_on_bin_changed)
	# Scale head: a teal post with a round cream dial cabinet facing the plate (DepotPadModel).
	var post_at := Vector3(PAD_RADIUS * 1.05, 0.0, -PAD_RADIUS * 0.6)
	_scale_post = DepotPadModel.scale_post(self)
	_scale_post.position = post_at
	_scale_post.add_to_group(&"yard_sight_post")  # [h4] beside the bench it filled the screen's edge
	YardArt.set_powered(_scale_post, YardBuilds.built("generator"))  # [world3] [yard]
	var pcs := CollisionShape3D.new()  # [world2] the dial post is solid (local frame, shared shape)
	pcs.shape = PropColliders.cyl_shape(0.12, 1.4)
	pcs.position = post_at + Vector3(0, 0.7, 0)
	var pbody := StaticBody3D.new()
	pbody.collision_layer = PhysLayers.PROP
	pbody.add_child(pcs)
	add_child(pbody)
	var face := Label3D.new()
	face.text = "kg"
	face.font_size = 24
	face.pixel_size = 0.004
	face.modulate = Color(0.15, 0.15, 0.15)
	face.shaded = true
	face.position = post_at + Vector3(0, YardArt.SCALE_DIAL_Y - 0.08, 0.125)
	add_child(face)
	_needle = DepotPadModel.needle(self)  # painted, not lit; its origin is the pivot
	_needle.position = post_at + Vector3(0, YardArt.SCALE_DIAL_Y, 0.13)
	var hung: Array = [_needle, face]
	for far: Node in _scale_post.find_children("*Far", "MeshInstance3D", true, false) + _needle.find_children("*Far", "MeshInstance3D", true, false):
		hung.append(far)
	_scale_post.set_meta("sight_parts", hung)
	_head = [[_scale_post, post_at], [face, face.position], [_needle, _needle.position]]
	# [world3] A dead bulb (nothing works when you land) until the generator is built (Hub tab).
	YardBuilds.events.built.connect(func(id: String) -> void:
		if id == "generator" and is_inside_tree():
			YardArt.flicker_on(self, _scale_post, 1.0))  # [yard] the scale lamp's glow and light

func pad_contains(world_pos: Vector3) -> bool:
	if not standing:
		return false
	var d: Vector3 = _local(world_pos)  # [orbit] the pad's own up (a depot on a round planet is tilted)
	return _at_pad_height(d) and _over_plate(d)


func _at_pad_height(d: Vector3) -> bool:
	# The scale's projection also passes through the far side of a globe.
	return JunkCube.planet_radius <= 0.0 or absf(d.y) < INTAKE_HEIGHT


func _over_plate(d: Vector3) -> bool:
	return d.x * d.x + d.z * d.z <= pad_radius * pad_radius


## [grow] No point pad_contains takes is farther off than this (squared metres).
func _reach_sq() -> float:
	return pad_radius * pad_radius + INTAKE_HEIGHT * INTAKE_HEIGHT if JunkCube.planet_radius > 0.0 else INF


## A world point in the depot's frame (unscaled): y is height above the pad.
func _local(world_pos: Vector3) -> Vector3:
	return global_basis.orthonormalized().inverse() * (world_pos - global_position)


## A Big Skip pays its advertised increase even after upgrading the hub.
## The trade route and the frontier each apply once, at the sale.
func sell_factor() -> float:
	var w: Node = world if world else get_parent()
	var m: float = 1.0 if bare else TrashBin.value_mult()
	if w and w.get("hub") != null:
		m += float(w.hub.sell_mult())
	m *= 1.0 + value_bonus
	m *= Hub.trade_mult()  # [v6pace] restored far hubs
	if w and w.get("field") != null:  # [biomes] frontier junk sells for more (data/frontiers.json value_mult)
		m *= float(Frontiers.def_for_biome(str(w.field.biome)).get("value_mult", 1.0))
	return m


## [v2guide] The bin body on the ground (where the beacon stands for "empty your chest").
func bin_world() -> Vector3:
	if not standing:
		return global_position  # where Lumi stands to build it
	return to_global(_chute.position) if _chute else global_position


func mouth_world() -> Vector3:
	return to_global(_chute_mouth)


# --- Built by the player ------------------------------------------------------------------------

const SPOT_SIZE := Vector2(6.2, 3.8)  # m, across (scale and bin side by side) and deep
const SPOT_REACH: float = 2.4  # E, from the middle of the scale's place


## Shows the bin and its scale, or only the marked spot where the player builds them.
func set_standing(on: bool, animate: bool = false) -> void:
	standing = on
	set_physics_process(on)
	for c: Node in get_children():
		if c is Node3D and c != _spot:
			(c as Node3D).visible = on
	_set_solid(on)
	if not on and _spot == null and not bare:
		_spot = BuildSpot.mark(self, "trash_bin", SPOT_SIZE, func() -> bool: return standing, Callable(), "trash_bin")
		_seat_spot()
	if not on or not animate or not is_inside_tree():
		return
	Vfx.burst("dust", mouth_world(), Color(0.7, 0.65, 0.6, 0.6), 1.4)
	Vfx.burst("sparkle", mouth_world() + global_basis.y * 0.4, Color(1.0, 0.8, 0.4), 0.6)
	Audio.play("hydraulic", 1.0, -6.0)
	Audio.play_turn("chime", 1.0, -4.0)
	var rise := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for n: Node3D in [_chute, _scale_post]:
		if n:
			n.scale = Vector3(1, 0.05, 1)
			rise.tween_property(n, "scale", Vector3.ONE, 0.6)
	power_up()


func _set_solid(on: bool) -> void:
	for c: Node in find_children("*", "CollisionShape3D", true, false):
		(c as CollisionShape3D).disabled = not on


## The marked spot covers the scale's place and the bin's, and faces the way the scale does.
func _seat_spot() -> void:
	if not is_instance_valid(_spot) or _chute == null:
		return
	var to_bin := Vector3(_chute.position.x, 0, _chute.position.z)
	var along: Vector3 = to_bin.normalized() if to_bin.length() > 0.1 else Vector3.RIGHT
	if (absf(along.x) >= absf(along.z) and along.x < 0.0) or (absf(along.x) < absf(along.z) and along.z > 0.0):
		along = -along
	_spot.transform = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)), to_bin * 0.5)


func _physics_process(delta: float) -> void:
	# Continue restores deliveries before the loading screen has faded.
	# StoryPause still gives the scale ticks. Taking a bale pays immediately.
	if Engine.time_scale <= 0.0 or Loader.active or (world and world.get("launching") == true):
		return
	_t += delta
	_needle_t = maxf(0.0, _needle_t - delta * 0.8)
	if _needle and not _needle_held:
		_needle.rotation.z = -_needle_t * 2.4 * _heft + sin(_t * 23.0) * 0.02 * _needle_t
	_combo_timer -= delta
	if _combo_timer <= 0.0:
		_combo = 0
	_feed_timer -= delta
	# HubHop moves the disabled pilot with the shuttle. Even at low altitude,
	# passing over a scale or bin must leave the cargo aboard.
	if patch and patch.can_process() and _feed_timer <= 0.0:
		var d := _local(patch.global_position)
		_chest_wait -= delta
		if _at_pad_height(d):
			_feed_player(d, _chest_wait <= 0.0)
			if _chest_wait <= 0.0:
				_chest_wait = CHEST_EVERY_S
	# Ground deliveries still run while the pilot is away.
	# [grow] Most bales lie nowhere near this scale: one distance rules those out before pad_contains
	# turns the point into the pad's frame.
	var at: Vector3 = global_position
	var reach2: float = _reach_sq()
	for v: Variant in _bales_at_hand(delta):
		if not is_instance_valid(v) or not (v as Node).is_inside_tree():
			continue
		var c: JunkCube = v
		if c.global_position.distance_squared_to(at) > reach2 or c.carried or c.claimed:
			continue
		if pad_contains(c.global_position) and (JunkCube.planet_radius > 0.0 or c.global_position.y < INTAKE_HEIGHT):
			_swallow(c)


## [perf] Every scale of every base looked at every bale in the world in each physics tick, two to
## five times a frame, and an hour of play leaves a hundred and more lying about. Only those within
## AT_HAND_M matter until the next look: a bale would need 40 m/s to come from farther away. A bale
## that is made, sold or taken off the map changes the count, and then all are looked at at once.
const LOOK_EVERY_S: float = 0.2
const AT_HAND_M: float = 8.0
var _at_hand: Array = []
var _at_hand_n: int = -1
var _look_t: float = 0.0


func _bales_at_hand(delta: float) -> Array:
	var tree := get_tree()
	if _reach_sq() == INF:  # a flat district: its own height rule, and few bales
		return tree.get_nodes_in_group("junk_cube")
	_look_t -= delta
	var n: int = tree.get_node_count_in_group("junk_cube")
	if _look_t > 0.0 and n == _at_hand_n:
		return _at_hand
	_look_t = LOOK_EVERY_S
	_at_hand_n = n
	_at_hand = []
	var at: Vector3 = global_position
	var far2: float = pow(sqrt(_reach_sq()) + AT_HAND_M, 2.0)
	for c: Node in tree.get_nodes_in_group("junk_cube"):
		if (c as JunkCube).global_position.distance_squared_to(at) <= far2:
			_at_hand.append(c)
	return _at_hand


## Emptying the chest looks for the bin and asks about its rules: not in every one of 120 ticks a second.
const CHEST_EVERY_S: float = 0.05
var _chest_wait: float = 0.0


func _feed_player(d: Vector3, chest: bool = true) -> void:
	if _over_plate(d) and patch.has_method("pop_carried_cube"):
		var cube: JunkCube = patch.pop_carried_cube()
		if cube:
			_feed_timer = feed_interval if bare else TrashBin.feed_interval()  # [camp]
			if patch is Patch and Settings.last_input_pad:
				(patch as Patch).rumble(0.09, 0.14, 0.07)
			if cube.has_meta("crew_delivery"):
				cube.remove_meta("crew_delivery")
			_swallow(cube)
	if chest and not bare and _feed_timer <= 0.0:  # [pace] no Baler yet: empty the chest loose
		var bin: Node3D = Pace.trash_bin(get_tree(), global_position)
		if bin:
			Pace.try_dump(patch, bin.global_position, Pace.BIN_RADIUS, bin)
		else:
			var full: float = (patch as Patch).compartment.fill / maxf((patch as Patch).capacity(), 0.001) if patch is Patch else 0.0
			var paid: float = Pace.try_dump(patch, global_position, pad_radius, null, mouth_world())
			# [v9a] Goal audit: the beam for "empty your chest" stands on the bin's body, 3.3 m off the
			# scale's centre; standing at the bin did nothing (the reach was only the scale plate).
			if _chute:
				paid += Pace.try_dump(patch, bin_world(), Pace.BIN_RADIUS, null, mouth_world())
				if not Pace.dump_allowed():
					Pace.bin_refused_hint(patch, bin_world())
			if paid > 0.0 and _fire:
				get_tree().create_timer(LOOSE_FALL_S, false).timeout.connect(_fire.burn)
				MachineMoods.tell("load", self, {"full": full})


func _swallow(cube: JunkCube) -> void:
	if cube.claimed or cube.is_queued_for_deletion():
		return
	# The instant a bale leaves the save's list of loose or carried cargo,
	# the wallet owns its value. Quitting or flying away during the animation
	# cannot lose it. No tween is entrusted with granting currency or XP.
	cube.claimed = true
	cube.set_carried(true)
	_cash(cube)
	if Settings.reduced_motion:
		_finish_intake(cube)
		return
	var start: Vector3 = cube.global_position
	var end: Vector3 = mouth_world()
	# [fx] The bale goes in with its weight: a low lift over the lip (slow off the pad), then it
	# drops into the chute and is gone below. (It flew a 2.2 m arc, spinning, and shrank to nothing.)
	# The incinerator's wide rim stands in the way of that arc: there it goes up first, then across.
	var top: Vector3 = (start + end) * 0.5 + global_basis.y.normalized() * 0.7
	var from: Vector3 = to_local(start)
	Audio.play_machine("whoosh", self, 0.9, -14.0)
	var q0: Quaternion = cube.global_basis.get_rotation_quaternion()
	var q1: Quaternion = global_basis.get_rotation_quaternion()
	var tw := create_tween()
	cube.tree_exiting.connect(tw.kill)  # it can go first (a base put away under it)
	tw.tween_method(func(t: float) -> void:
		if not bare:
			cube.global_position = to_global(lift_path(from, _chute_mouth, t))
			cube.global_basis = Basis(q0.slerp(q1, smoothstep(0.0, LIFT_T, t)))
			return
		var e: float = t * t * (3.0 - 2.0 * t)
		var a: Vector3 = start.lerp(top, e)
		var b: Vector3 = top.lerp(end, e)
		cube.global_position = a.lerp(b, e)
		cube.global_basis = Basis(q0.slerp(q1, e))
		, 0.0, 1.0, 0.42)
	tw.tween_property(cube, "global_position", end - global_basis.y.normalized() * 0.5, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(_finish_intake.bind(cube))


const LOOSE_FALL_S: float = 0.34  # an emptied chest's scraps reach the fire (FeelFx.loose_sold)
const LIFT_T: float = 0.37  # the share of the throw spent going up
const LIP_CLEAR_M: float = 0.205


## A bale's way into the incinerator (depot space): up beside it until it is over the rim, then
## across to just above the mouth. It crosses no face of any level (tests/test_yard_models.gd).
static func lift_path(from: Vector3, mouth: Vector3, t: float) -> Vector3:
	var over: Vector3 = mouth + Vector3(0, LIP_CLEAR_M, 0)
	var off: Vector3 = from - mouth
	var up: Vector3 = Vector3(from.x, over.y, over.z) if absf(off.x) > absf(off.z) else Vector3(over.x, over.y, from.z)
	return from.lerp(up, smoothstep(0.0, LIFT_T, t)).lerp(over, smoothstep(LIFT_T, 1.0, t))


func _cash(cube: JunkCube) -> void:
	_combo += 1
	_combo_timer = 1.2
	cashed += 1
	var v: BigNum = cube.value
	v = v.mul_f(sell_factor())
	var delivered := cube.has_meta("crew_delivery")
	if delivered:
		cube.set_meta("crew_sold", true)
		v = BigNum.from_float(Currencies.crew_pay(v.to_float()))
		# Lumi may already be at another yard when the belt arrives.
		var fleet := world.get("fleet") as SphereFleet if world else null
		if fleet and fleet.crew and fleet.crew.surface:
			var crew := fleet.crew
			crew.record_sale(crew.nearest_hub(crew.surface.up_at(global_position)), v.to_float())
		GameState.add_crew_sale(v)
	else:
		GameState.add_currency("cubes", v)
	GameState.inc_stat("cubes_cashed")
	if bare:
		GameState.inc_stat("outpost_bales")  # [outposts]
	EventBus.cube_cashed.emit(v, mouth_world())
	Audio.play_machine("coin", self, Audio.scale_pitch(mini(_combo - 1, 8)), -4.0, 0.0)
	var du: Vector3 = global_basis.y.normalized()  # [v6feel] the pad's up (world +Y only on the flat world)
	FeelFx.bale_sold(mouth_world(), du, v, bool(cube.info.get("perfect", false)), delivered)


func _finish_intake(cube: JunkCube) -> void:
	Audio.play_machine("clunk", self, 0.8, -4.0)
	_needle_t = 1.0
	_heft = clampf(0.55 + 0.5 * float(cube.info.get("fill", 0.9)), 0.65, 1.1)
	if _plate and not Settings.reduced_motion:  # the plate gives under the weight
		var sink := _plate.create_tween()
		sink.tween_property(_plate, "position:y", -0.045 * _heft, 0.07)
		sink.tween_property(_plate, "position:y", 0.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	MachineMoods.tell("bale", self, {"perfect": bool(cube.info.get("perfect", false)), "crew": bool(cube.get_meta("crew_sold", false))})
	if _fire:
		_fire.burn()
	if _ram and not Settings.reduced_motion:  # [camp] the compactor presses each bale
		var tw := create_tween()
		tw.tween_property(_ram, "position:y", 1.35, 0.08)
		tw.tween_property(_ram, "position:y", 1.95, 0.3).set_trans(Tween.TRANS_SINE)
	cube.queue_free()


# --- Looks that story/machine_moods.gd moves (never a collider) ------------------------------------

## Everything drawn of the bin (null at a field scale).
func bin_art() -> Node3D:
	return _fire.get_parent() as Node3D if _fire else null


func has_head() -> bool:
	return not _head.is_empty()


## The scale's head turned about the post's foot: x nods to the plate, y looks aside.
func lean_head(euler: Vector3) -> void:
	var b := Basis.from_euler(euler)
	for h: Array in _head:
		var n: Node3D = h[0]
		var at: Vector3 = h[1]
		var foot: Vector3 = _head[0][1]
		n.transform = Transform3D(b * Basis(Vector3.BACK, n.rotation.z) if n == _needle else b, foot + b * (at - foot))


## The hand at `angle`, whatever is on the scale, until free_needle().
func hold_needle(angle: float) -> void:
	_needle_held = true
	if _needle:
		_needle.rotation.z = angle


func free_needle() -> void:
	_needle_held = false
	_needle_t = 0.0


# --- [camp] The bin's body by level (data/trash_bin.json) ---------------------------------------

var _ram: Node3D  # level 4+: the compactor ram plate (bobs as a bale goes in)
var _body_level: int = 0
var _fire: BinFire


## Lumi charges the bin's energy cells and the fire comes up: the last beat of placing it, and of
## each upgrade. `delay`: seconds until the body has risen.
func power_up(delay: float = 0.6) -> void:
	if _fire:
		_fire.power_up(patch, delay)


func _on_bin_changed(l: int) -> void:
	if bare or not is_inside_tree() or l == _body_level:
		return
	_build_body(l)
	if not standing:  # still a marked spot: the new body waits, unseen and not solid, until it is built
		_set_solid(false)
		return
	Vfx.burst("dust", mouth_world(), Color(0.7, 0.65, 0.6, 0.6), 1.4)
	Vfx.burst("sparkle", mouth_world() + Vector3(0, 0.4, 0), Color(1.0, 0.85, 0.5), 0.8)
	Audio.play_machine("clunk", self, 0.7, -2.0)
	_chute.scale = Vector3(1, 0.05, 1)
	create_tween().tween_property(_chute, "scale", Vector3.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	power_up()


func _build_body(l: int) -> void:
	_body_level = l
	_ram = null
	for c: Node in _chute.get_children():
		c.queue_free()
	var size: Vector3 = _build_bin_art(l)  # [yard]
	var sb := StaticBody3D.new()
	sb.name = "BinBody"
	# Crew routes can be sampled on the first frame of the rise animation.
	sb.set_disable_scale(true)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	cs.shape = bs
	cs.position = Vector3(0, size.y * 0.5, 0)
	sb.add_child(cs)
	_chute.add_child(sb)


## [yard] The body comes from YardArt.bin_body: L1 the small core, L2 the wide twin, L3 a lit rim,
## L4 a press and its ram, L5 the cream shell. Returns the collider size.
func _build_bin_art(l: int) -> Vector3:
	var b: Dictionary = YardArt.bin_body(l)
	var root: Node3D = b["root"]
	_chute.add_child(root)
	_ram = b["ram"]
	var fill := MeshInstance3D.new()
	fill.mesh = FieldView._mound_mesh()
	fill.material_override = AssetLib.pbr_material("rubble", 1.0, Color(0.6, 0.55, 0.5), true)
	fill.position = (b["fill"] as Array)[0]
	fill.scale = (b["fill"] as Array)[1]
	root.add_child(fill)
	_fire = BinFire.make(l, float(b["mouth_y"]), (root.get_node("Hearth") as MeshInstance3D).material_override as StandardMaterial3D)
	root.add_child(_fire)
	# [yard] labels are kit decals on the body now (images, never 3D text)
	_mouth_y = float(b["mouth_y"])
	_chute_mouth = _chute.position + Vector3(0, _mouth_y, 0)
	return b["size"]


## [v3clear] Stands the bin body on a site's "bin" anchor (owner item 41 / v2guide bug: the chute
## sat 4.3 m from the anchor that the marked, lit bay and the dump reach are built round, so the bin
## stood outside its bay). The body keeps facing the depot's +z (the yard).
func seat_bin(prefab: Node) -> void:
	if bare or _chute == null or prefab == null or not prefab.has_method("anchor"):
		return
	if prefab.call("anchor", "bin") == null:
		return
	var at: Vector3 = transform.affine_inverse() * (prefab.call("anchor_local", "bin") as Transform3D).origin
	at.y = 0.0
	_chute.position = at
	_chute_mouth = at + Vector3(0, _mouth_y, 0)
	_seat_spot()
