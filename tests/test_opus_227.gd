extends GutTest
## O227 · Can a Rime cold state that takes the boost away block a required return?
## The thermostat (systems/thermal_control.gd) gates only the boost (player/patch.gd:
## `boost = boost and ready`). O064 (opus/O064-6762a034) proved the timing side for the minimum kit:
## a held boost never freezes, and a reset lasts RESET_S (RESET_S / 3 in shelter). This file adds
## the boundary O064 left open: is there geometry that only a boost can cross, and from which
## reachable cold states is the boost refused the longest?
## Real Patch + SphereMotor on a 1,840 m SphereSurface (tests/test_jump.gd's fixture), real
## data/patch.json move and jump numbers.

const ControlUnit = preload("res://systems/thermal_control.gd")
const R: float = 1840.0
var SCALE: int = maxi(1, roundi(Engine.physics_ticks_per_second / 60.0))
var lumi: Patch
var inp: FeelProbe.FeelInput
var rows: PackedStringArray = []


func _place() -> void:
	if lumi:
		lumi.free()
	var surf := SphereSurface.new(R)
	lumi = Patch.new()
	inp = FeelProbe.FeelInput.new()
	inp.world_space = true
	lumi.input = inp
	lumi.enable_sphere(surf, null)
	add_child(lumi)
	lumi.place_on_sphere(Vector3.UP * R, Vector3.FORWARD)


func _alt() -> float:
	return lumi.sphere.altitude(lumi.global_position)


func _box(size: Vector3, at: Vector3, layer: int) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = layer
	b.collision_mask = 0
	var cs := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	cs.shape = s
	b.add_child(cs)
	add_child(b)
	b.global_position = Vector3(at.x, R + at.y, at.z)
	return b


func _ticks(n: int) -> void:
	for k: int in n * SCALE:
		await get_tree().physics_frame


## One attempt to get past an obstacle 3 m north. mode: walk, boost, hop, boost_hop.
## Returns [furthest north reached (m), highest altitude (m)].
func _attempt(mode: String) -> Array:
	inp.boost = mode.begins_with("boost")
	inp.stick = Vector3(0, 0, -1)
	var far := 0.0
	var top := 0.0
	for k: int in 8:
		await _ticks(14)
		if mode.ends_with("hop"):
			inp.jump = true
			inp.jump_hold = true
		for t: int in 26 * SCALE:
			await get_tree().physics_frame
			far = maxf(far, -lumi.global_position.z)
			top = maxf(top, _alt())
	inp.stick = Vector3.ZERO
	inp.boost = false
	await _ticks(30)
	return [far, top]


## Ledges (a crate 2.4 m deep with a top to stand on) and rails (0.3 m thick, nothing on top),
## on the world layer (terrain, decks) and the prop layer (machines, props), heights 0.30-0.90 m.
func test_nothing_only_a_boost_can_cross() -> void:
	var heights: Array[float] = [0.30, 0.40, 0.45, 0.50, 0.55, 0.60, 0.65, 0.70, 0.75, 0.80, 0.90]
	var boost_only: Array = []
	var cases := 0
	for layer: int in [PhysLayers.WORLD, PhysLayers.PROP]:
		for kind: String in ["ledge", "rail"]:
			for h: float in heights:
				var passed: Dictionary = {}
				for mode: String in ["walk", "boost", "hop", "boost_hop"]:
					_place()
					var depth: float = 2.4 if kind == "ledge" else 0.3
					var b := _box(Vector3(12, h, depth), Vector3(0, h * 0.5, -3.0 - depth * 0.5), layer)
					await _ticks(20)
					var r: Array = await _attempt(mode)
					# Past it: on the ledge's top, or beyond the rail's far side.
					var ok: bool = float(r[0]) > 3.0 + depth * 0.5 if kind == "ledge" else float(r[0]) > 3.0 + depth + 0.3
					passed[mode] = ok
					b.free()
					cases += 1
				rows.append("[o227] %s %s %.2f m: walk %s boost %s hop %s boost+hop %s" % ["world" if layer == PhysLayers.WORLD else "prop", kind, h, passed["walk"], passed["boost"], passed["hop"], passed["boost_hop"]])
				if (passed["boost"] and not (passed["walk"] or passed["hop"])) or (passed["boost_hop"] and not passed["hop"]):
					boost_only.append("%s %.2f layer %d" % [kind, h, layer])
	for r in rows:
		print(r)
	if lumi:
		lumi.free()
		lumi = null
	assert_eq(cases, 176)
	assert_eq(boost_only, [], "obstacles only a boost gets past")


## The hop is the only other way past a step above max_step. It is never refused by the cold:
## can_hop() reads no thermostat state, and the motor takes the boost's lift off the hop's push.
func test_the_hop_does_not_depend_on_the_thermostat() -> void:
	var src: String = (load("res://player/patch.gd") as Script).source_code
	var at: int = src.find("func can_hop() -> bool:")
	var body: String = src.substr(at, src.find("\nfunc ", at + 10) - at)
	assert_gt(at, 0)
	assert_eq(body.find("thermal"), -1, "can_hop reads no thermostat state")
	assert_eq(body.find("boost"), -1, "can_hop reads no boost state")


func _rime() -> RefCounted:
	var t: RefCounted = ControlUnit.new()
	t.configure("rime", {})
	return t


## Every reachable thermostat state (load 0-1 in 0.05 steps, a reset in progress 0-7 s), every
## place (exposed, clean ground, shelter) and the worst sky (night, whiteout, rain), against a
## player who wants the boost back: holds boost and pushes from t = 0, scooping or not. Returns the
## longest refusal and any second reset within 600 s.
func test_longest_refusal_from_any_reachable_cold_state() -> void:
	var dt := 1.0 / 60.0
	var worst := {"exposed": 0.0, "clean": 0.0, "shelter": 0.0}
	var second_resets := 0
	var states := 0
	for place: String in ["exposed", "clean", "shelter"]:
		for li: int in 21:
			for reset: float in [0.0, 0.5, 3.5, 6.99, 7.0]:
				for working: bool in [false, true]:
					for sky: Array in [[0.0, 1.0, 1.0], [0.0, 0.0, 1.0], [1.0, 0.0, 0.0]]:
						var t := _rime()
						t.load_fraction = li * 0.05
						t.reset_left = reset
						if reset > 0.0:
							t.load_fraction = ControlUnit.SAFE + (1.0 - ControlUnit.SAFE) * reset / ControlUnit.RESET_S
						var refused := 0.0
						var ready_seen := false
						for k: int in int(600.0 / dt):
							# The step patch.gd takes: tick() -> advance(), then boost = boost and ready.
							t.advance(dt, true, working, sky[0], sky[1], sky[2], place == "shelter", place == "clean", 0.0)
							var ready: bool = t.reset_left <= 0.0
							if not ready:
								if ready_seen:
									second_resets += 1
									break
								refused += dt
							else:
								ready_seen = true
						worst[place] = maxf(worst[place], refused)
						states += 1
	print("[o227] %d start states x held boost: longest refusal exposed %.2f s, clean %.2f s, shelter %.2f s; resets after the boost came back: %d" % [states, worst["exposed"], worst["clean"], worst["shelter"], second_resets])
	assert_eq(states, 3 * 21 * 5 * 2 * 3)
	assert_eq(second_resets, 0, "a held boost never freezes again")
	assert_lt(worst["exposed"], ControlUnit.RESET_S + 0.02)
	assert_lt(worst["clean"], ControlUnit.RESET_S + 0.02)
	assert_lt(worst["shelter"], ControlUnit.RESET_S / 3.0 + 0.02)


## A frozen boost saved mid-reset (a quit during the reset) comes back clamped to RESET_S on Rime,
## and is dropped on another planet: no stored state can refuse the boost for longer.
func test_saved_reset_is_bounded() -> void:
	var t: RefCounted = ControlUnit.new()
	t.configure("rime", {"planet": "rime", "load": 9.0, "reset": 1.0e9})
	assert_eq(t.reset_left, ControlUnit.RESET_S)
	t.configure("rime", {"planet": "anvil", "load": 1.0, "reset": 7.0})
	assert_eq(t.reset_left, 0.0)
	t.configure("rime", {"planet": "rime", "load": -5.0, "reset": -3.0})
	assert_eq(t.reset_left, 0.0)
	assert_eq(t.load_fraction, 0.0)
