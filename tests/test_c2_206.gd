extends GutTest
## Claude 2 C206-C210 (docs/claude2/C206.md). The reach oracle (systems/claude2/c206/reach_oracle.gd)
## against the real motor: the same pens are judged by the oracle and then driven with the real
## Patch + SphereMotor (FeelInput keys). Hop heights themselves are tests/test_jump.gd's ground and
## are not repeated here; these cases are the ones the oracle adds (doorway widths, verdict classes,
## the scoop's line of sight).

const R: float = 1840.0
const Oracle := preload("res://systems/claude2/c206/reach_oracle.gd")
var SCALE: int = maxi(1, roundi(Engine.physics_ticks_per_second / 60.0))

var lumi: Patch
var inp: FeelProbe.FeelInput
var bodies: Array[Node] = []


func before_each() -> void:
	var surf := SphereSurface.new(R)
	lumi = Patch.new()
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	lumi.input = inp
	lumi.enable_sphere(surf, null)
	add_child_autofree(lumi)
	lumi.place_on_sphere(Vector3.UP * R, Vector3(0, 0, -1))
	bodies.clear()


func _box(size: Vector3, at: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = PhysLayers.PROP
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	add_child_autofree(b)
	b.global_position = Vector3(at.x, R + at.y, at.z)
	bodies.append(b)
	return b


func _ticks(n: int) -> void:
	for k: int in n * SCALE:
		await get_tree().physics_frame


## A square pen (inner 10 x 10 m, walls 1 m thick and `h` high) centred 10 m ahead of Lumi (-Z),
## with a doorway `gap` m wide (0 = none) in the wall facing him, centred on his line.
func _pen(h: float, gap: float) -> void:
	var cz: float = -10.0
	_box(Vector3(12, h, 1), Vector3(0, h * 0.5, cz - 5.5))       # far wall
	_box(Vector3(1, h, 10), Vector3(-5.5, h * 0.5, cz))          # sides
	_box(Vector3(1, h, 10), Vector3(5.5, h * 0.5, cz))
	if gap <= 0.0:
		_box(Vector3(12, h, 1), Vector3(0, h * 0.5, cz + 5.5))
	else:
		var w: float = (12.0 - gap) * 0.5
		_box(Vector3(w, h, 1), Vector3(-(gap + w) * 0.5, h * 0.5, cz + 5.5))
		_box(Vector3(w, h, 1), Vector3((gap + w) * 0.5, h * 0.5, cz + 5.5))


func _oracle() -> RefCounted:
	var o: RefCounted = Oracle.new()
	o.from_patch(lumi)
	o.use_surface(lumi.sphere, get_viewport().get_world_3d().direct_space_state)
	o.set_anchor(Vector3(0, R, -10.0))
	return o


## Drives the real motor at the pen for `secs`; true when he ends inside it.
func _drive_in(hop: bool, secs: float = 7.0) -> bool:
	inp.stick = Vector3(0, 0, -1)
	var n: int = int(secs * 60.0)
	for k: int in n:
		if hop and k % 30 == 0:
			inp.jump = true
			inp.jump_hold = true
		await _ticks(1)
		if lumi.global_position.z < -6.5 and absf(lumi.global_position.x) < 4.4:
			break
	inp.stick = Vector3.ZERO
	inp.jump_hold = false
	await _ticks(40)
	return lumi.global_position.z < -5.6 and lumi.global_position.z > -14.4 and absf(lumi.global_position.x) < 4.4


func _case(h: float, gap: float, want: String, hop_drive: bool, want_in: bool) -> void:
	_pen(h, gap)
	await _ticks(4)
	var o: RefCounted = _oracle()
	var r: Dictionary = o.reach_refined(Vector3(0, R, -10.0))
	assert_eq(str(r["v"]), want, "oracle: pen walls %.2f m, doorway %.2f m (%s)" % [h, gap, str(r)])
	var got: bool = await _drive_in(hop_drive)
	assert_eq(got, want_in, "real motor (%s): pen walls %.2f m, doorway %.2f m, ended at z %.2f alt %.2f" % ["hopping" if hop_drive else "walking",
		h, gap, lumi.global_position.z, lumi.sphere.altitude(lumi.global_position)])


func test_oracle_dimensions_are_the_motors_not_the_audits() -> void:
	var o: RefCounted = Oracle.new()
	var d: Dictionary = o.from_patch(lumi)
	gut.p("[c206] motor dims %s" % JSON.stringify(d))
	assert_almost_eq(float(d["body_r"]), Patch.BODY_R, 0.0001)
	assert_almost_eq(float(d["body_h"]), 0.95, 0.0001)
	assert_almost_eq(float(d["body_lift"]), 0.25, 0.0001)
	var cfg: Dictionary = Economy.read_json("res://data/patch.json")
	assert_almost_eq(float(d["max_step"]), float(cfg["move"]["max_step"]), 0.0001)
	assert_almost_eq(float(d["hop_h"]), float(cfg["jump"]["height_m"]), 0.001)
	assert_almost_eq(float(d["max_slope_deg"]), 42.0, 0.01)
	assert_almost_eq(float(d["scoop_reach"]), float(cfg["stats"]["scoop_reach"]), 0.0001)
	assert_almost_eq(float(d["scoop_ahead"]), Patch.SCOOP_AHEAD, 0.0001)
	# Characterisation of the shipped audits (the gap the oracle closes): both probe a body
	# narrower than the motor's, and TargetReach a gentler slope than the motor refuses.
	assert_lt(TargetReach.PROBE.x, 2.0 * float(d["body_r"]), "TargetReach probes 0.9 m, the body is 1.0 m wide")
	assert_lt(JumpReach.BODY_R, float(d["body_r"]), "JumpReach probes r 0.45 m, the body is r 0.5 m")
	assert_lt(TargetReach.MAX_RISE, tan(deg_to_rad(float(d["max_slope_deg"]))), "TargetReach calls 32 deg steep, the motor 42 deg")


func test_doorway_090_is_shut() -> void:
	await _case(2.0, 0.90, "none", false, false)


func test_doorway_096_is_shut_though_the_audits_probe_fits() -> void:
	# 0.96 m: wider than TargetReach's 0.9 m box and JumpReach's 0.9 m cylinder, narrower than Lumi.
	await _case(2.0, 0.96, "none", false, false)


func test_doorway_106_lets_him_in() -> void:
	await _case(2.0, 1.06, "walk", false, true)


func test_doorway_off_the_half_metre_grid_needs_the_fine_grid() -> void:
	# A 1.2 m doorway centred 0.2 m off his line: the 0.5 m grid has no node he fits at in it.
	var cz: float = -10.0
	_pen(2.0, 0.0)
	bodies[3].queue_free()  # the near wall: put one with an off-centre doorway instead
	await _ticks(2)
	_box(Vector3(5.6, 2.0, 1), Vector3(-0.4 - 2.8, 1.0, cz + 5.5))
	_box(Vector3(5.2, 2.0, 1), Vector3(0.8 + 2.6, 1.0, cz + 5.5))
	await _ticks(4)
	var o: RefCounted = _oracle()
	assert_eq(str(o.reach(Vector3(0, R, cz))["v"]), "none", "the 0.5 m grid alone misses it")
	var r: Dictionary = o.reach_refined(Vector3(0, R, cz))
	assert_eq(str(r["v"]), "walk", "found on a finer grid (%s)" % str(r))
	assert_lt(float(r["step"]), 0.5)
	lumi.place_on_sphere(Vector3(0.2, R, 0), Vector3(0, 0, -1))
	assert_true(await _drive_in(false), "the real motor walks through it (z %.2f)" % lumi.global_position.z)


func test_low_wall_040_is_walked_over() -> void:
	await _case(0.40, 0.0, "walk", false, true)


func test_wall_080_needs_a_hop() -> void:
	_pen(0.80, 0.0)
	await _ticks(4)
	var o: RefCounted = _oracle()
	assert_eq(str(o.reach_refined(Vector3(0, R, -10.0))["v"]), "hop")
	assert_false(await _drive_in(false, 4.0), "walking alone stays out")
	lumi.place_on_sphere(Vector3.UP * R, Vector3(0, 0, -1))
	await _ticks(10)
	assert_true(await _drive_in(true), "hopping gets him in (z %.2f)" % lumi.global_position.z)


func test_wall_090_keeps_him_out() -> void:
	# 0.90 m is over the hop's reach (0.60 m + the 0.25 m his body rides up). The first oracle let
	# him in here: rays grazing the wall's side faces made a phantom ledge part way up (see _top).
	_pen(0.90, 0.0)
	await _ticks(4)
	var o: RefCounted = _oracle()
	o.trace = true
	var p := Vector3(0, R, -10.0)
	for s: float in [0.5, 0.25, 0.125]:
		o.set_anchor(p, s)
		var r: Dictionary = o.reach(p)
		if str(r["v"]) != "none":
			var line: String = ""
			for q: Vector2i in o.last_path:
				line += "%s:%.2f " % [str(q), o.support(q)]
			gut.p("[c206] way in at step %.3f: %s" % [s, line])
		assert_eq(str(r["v"]), "none", "oracle at step %.3f (%s)" % [s, str(r)])
	assert_false(await _drive_in(true), "the real motor, hopping, stays out (z %.2f alt %.2f)" % [lumi.global_position.z, lumi.sphere.altitude(lumi.global_position)])


## C208: a hoppable kerb between Lumi and a piece: the model's line of sight is blocked, the
## shipped scoop zone (SphereField.find_scoop_target_sized: no ray) takes the piece regardless.
func test_low_wall_blocks_the_line_of_sight_but_not_the_shipped_zone() -> void:
	_box(Vector3(6, 0.6, 0.4), Vector3(0, 0.3, -1.2))
	await _ticks(4)
	var o: RefCounted = _oracle()
	o.set_anchor(Vector3.UP)
	var piece := Vector3(0, R + 0.05, -2.0)
	var hit: Dictionary = o.los(Vector2i.ZERO, piece)
	assert_false(hit.is_empty(), "a 0.6 m wall stands between the scoop (0.2 m up) and the piece")
	assert_true(bool(hit.get("jumpable", false)), "and it is one he can hop onto (%s)" % str(hit))
	# The shipped zone test: same origin, facing the piece.
	var origin: Vector3 = lumi.scoop_origin()
	var d: Vector3 = piece - origin
	var z: float = d.dot(lumi.forward())
	assert_true(z > -0.3 and z <= lumi.stat("scoop_reach") and absf(d.dot(Vector3.UP)) <= 2.5, "inside the shipped scoop zone (z %.2f)" % z)

	# With the line of sight asked for, the oracle finds the stand beyond the kerb (he walks round
	# its end): reachable and clear, so this piece is not one the tool could not see.
	var rl: Dictionary = o.reach_los(piece)
	assert_true(bool(rl.get("clear", false)), "a clear stand exists round the kerb (%s)" % str(rl))


## C208: a piece under a low deck (a slab 0.35 m up, its skirt down to the ground on all sides,
## 0.6 m high in all: he can hop onto it). Every stand is within reach, none has a clear line.
func test_piece_under_a_hoppable_deck_has_no_clear_line() -> void:
	_box(Vector3(3.0, 0.25, 3.0), Vector3(0, 0.475, -4.0))          # the deck: 0.35 to 0.60 m
	_box(Vector3(3.0, 0.35, 0.1), Vector3(0, 0.175, -2.55))         # skirts
	_box(Vector3(3.0, 0.35, 0.1), Vector3(0, 0.175, -5.45))
	_box(Vector3(0.1, 0.35, 3.0), Vector3(-1.45, 0.175, -4.0))
	_box(Vector3(0.1, 0.35, 3.0), Vector3(1.45, 0.175, -4.0))
	await _ticks(4)
	var o: RefCounted = _oracle()
	o.set_anchor(Vector3(0, R, -4.0))
	var piece := Vector3(0, R + 0.05, -4.0)
	var r: Dictionary = o.reach(piece)
	assert_ne(str(r["v"]), "none", "within the scoop's reach from open ground or the deck (%s)" % str(r))
	var rl: Dictionary = o.reach_los(piece)
	assert_false(rl.is_empty())
	assert_false(bool(rl.get("clear", true)), "no stand has a clear line to it (%s)" % str(rl))
	assert_true(bool((rl.get("block", {}) as Dictionary).get("jumpable", false)), "and what is in the way is hoppable (%s)" % str(rl))


## C209: Hinterland keeps every building box on one body at the planet's centre (hinterland.gd
## `_body`, shapes placed out on the surface). The shipped HexLeftovers.is_terrain takes any body
## within 100 m of the centre for ground, so that wall counts as ground there; the oracle's rule
## looks at where the shapes are.
func test_a_wall_on_a_body_at_the_planets_centre_is_still_a_wall() -> void:
	var b := StaticBody3D.new()
	b.name = "Colliders"
	b.collision_layer = PhysLayers.WORLD
	b.collision_mask = 0
	for k: int in 4:  # a shut 10 x 10 m pen, 2 m high, as boxes on the one body
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(12, 2, 1) if k < 2 else Vector3(1, 2, 10)
		cs.shape = s
		cs.position = [Vector3(0, R + 1, -4.5), Vector3(0, R + 1, -15.5), Vector3(-5.5, R + 1, -10), Vector3(5.5, R + 1, -10)][k]
		b.add_child(cs)
	add_child_autofree(b)
	await _ticks(4)
	assert_true(HexLeftovers.is_terrain(b), "shipped: a body at the centre is ground, whatever its shapes")
	var o: RefCounted = _oracle()
	assert_true(bool(o._solid_hit(b)), "oracle: its shapes are out on the surface, so it is a wall")
	assert_eq(str(o.reach_refined(Vector3(0, R, -10.0))["v"]), "none", "the pen is shut")
	assert_false(await _drive_in(true, 4.0), "and the real motor stays out (z %.2f)" % lumi.global_position.z)
