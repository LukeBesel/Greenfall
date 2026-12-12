class_name BusDepotBay
extends Node3D
## Bus Depot's repaired bay (issue 98, V02). One of the garage's four bays is the one the depot is
## brought back through: its roller door, the bench in front of it and the bus parked behind it.
##
## Asleep (broken): the roller door hangs jammed and askew two thirds of the way down, one end of
## its bottom bar dropped out of level; the bay is dark; the bus behind it shows only below the door,
## its blind and windows dead; the bench lamp is off. On a live wake: the door motor kicks, the
## curtain jerks, slips back and catches level in its guides (one clunk), then rolls up steadily onto
## its coil (the drum turns with the slats it takes in); the bay's strip light catches with two short
## flickers, the bench lamp comes on, and last the bus's own lights: destination blind and the warm
## glow of its windows. Settled: door up in its hood, bay lit, the bus readable from the yard.
##
## Every pose is a pure function of one time t (pose_at): 0 = broken, DURATION = settled. A load, a
## base streamed back in or a repeated state update shows pose_at(DURATION) at once; only a live
## broken -> powered change plays the move (bus_depot.gd set_state). Nothing runs once settled.
##
## Frame: origin on the ground in the middle of the bay's front line (the piers' outer face), +z out
## to the apron (towards the yard), x across the opening.

signal settled

const DURATION: float = 11.0
const T_KICK: float = 0.8      # the motor kicks: the jammed curtain jerks up
const T_SLIP: float = 1.25     # ...and slips back
const T_CATCH: float = 1.9     # the low end comes up into its guide
const T_LEVEL: float = 2.4     # level (the clunk)
const T_UP0: float = 2.8       # rolling up
const T_UP1: float = 7.4       # in the hood
const T_LAMP: float = 7.9      # bay strip light (two flickers, then steady)
const T_BENCH: float = 9.0     # bench lamp
const T_BUS: float = 9.8       # the bus's blind and cabin lights
const FAR_M: float = 160.0

const OPEN_H: float = 3.9      # clear height of the opening (under the bay lamp)
const DOOR_Z: float = -0.45    # the curtain's plane (inside the piers)
const SLAT_P: float = 0.3      # slat pitch
const COIL_Y: float = 4.25     # coil axis height
const COIL_Z: float = -0.78
const COIL_R: float = 0.3
const JAM_Y: float = 1.7       # broken: the bottom bar's middle
const JAM_TILT: float = 0.19   # broken: rad (the left end ~0.4 m lower than the right)

var open_w: float = 4.3        # clear width between the piers (set before setup)
var played: int = 0
var t: float = DURATION
var playing: bool = false

var _state: String = "broken"
var _level: int = 1
var _calm: bool = false
var _clunked: bool = false
var _kicked: bool = false
var _curtain: Node3D
var _slats: Array[MeshInstance3D] = []
var _bar: MeshInstance3D
var _coil: Node3D
var _static: Array[MeshInstance3D] = []    # hardware, bench, hood: state paint, powered trims
var _lamp: MeshInstance3D                   # bay strip light + bay number lamp
var _bench_lamp: MeshInstance3D
var _bus: MeshInstance3D
var _light: OmniLight3D
var _lit: Array = [null, null, null]        # last applied lamp / bench / bus flags


## Builds the moving parts and the bay's own pieces. `bus_mi`: the parked bus, built by
## bus_depot.gd's own bus() (its solid with it); this node only switches its lights.
func setup(palette: Dictionary, seed_: int, bus_mi: MeshInstance3D) -> void:
	var hw: float = open_w * 0.5
	# --- Door hardware: guide channels, the hood over the coil, the motor and its hand chain, the
	# push-button box on the pier face.
	var hb := KitMesh.Builder.new(seed_, palette)
	for s: float in [-1.0, 1.0]:
		hb.box("dark_steel", Vector3(0.14, OPEN_H + 0.35, 0.16), KitMesh.xf(Vector3(s * (hw - 0.02), (OPEN_H + 0.35) * 0.5, DOOR_Z)), 0.01)
		hb.box("steel", Vector3(0.04, OPEN_H + 0.3, 0.05), KitMesh.xf(Vector3(s * (hw - 0.09), (OPEN_H + 0.3) * 0.5, DOOR_Z - 0.06)), 0.005)
		hb.box("dark_steel", Vector3(0.12, 0.7, 0.7), KitMesh.xf(Vector3(s * (hw + 0.05), COIL_Y, COIL_Z)), 0.02)  # end brackets
	hb.box("paint:iron", Vector3(open_w + 0.3, 0.08, 0.8), KitMesh.xf(Vector3(0, COIL_Y + COIL_R + 0.12, COIL_Z)), 0.01)  # hood top
	hb.box("paint:iron", Vector3(open_w + 0.3, 0.5, 0.06), KitMesh.xf(Vector3(0, COIL_Y + 0.1, COIL_Z - COIL_R - 0.12)), 0.01)  # hood back
	hb.box("paint:iron", Vector3(open_w + 0.3, 0.44, 0.06), KitMesh.xf(Vector3(0, OPEN_H + 0.22, DOOR_Z + 0.09)), 0.01)  # head plate: the curtain goes up behind it
	# Motor on the right bracket, the gear cover, a hand chain hanging down the pier's inner face.
	hb.box("paint:awn_teal", Vector3(0.42, 0.46, 0.46), KitMesh.xf(Vector3(hw + 0.33, COIL_Y, COIL_Z)), 0.05, 2)
	hb.cyl("dark_steel", 0.16, 0.2, KitMesh.xf(Vector3(hw + 0.33, COIL_Y - 0.33, COIL_Z)), 0.02, 10)
	for dz: float in [-0.06, 0.06]:
		hb.rod("steel", Vector3(hw + 0.22, COIL_Y - 0.25, COIL_Z + dz), Vector3(hw + 0.2, 1.05, COIL_Z + dz * 1.6), 0.012, 4)
	hb.box("dark_steel", Vector3(0.05, 0.1, 0.16), KitMesh.xf(Vector3(hw + 0.2, 1.0, COIL_Z)), 0.01)
	# Conduit down to a push-button box on the pier's front face (right pier), a lamp in its lid.
	var bx: float = hw + 0.32
	hb.rod("dark_steel", Vector3(bx, COIL_Y - 0.2, COIL_Z + 0.25), Vector3(bx, 1.75, 0.06), 0.022, 5)
	hb.box("paint:iron", Vector3(0.26, 0.38, 0.12), KitMesh.xf(Vector3(bx, 1.55, 0.06)), 0.02)
	hb.box("paint:awn_red", Vector3(0.08, 0.08, 0.03), KitMesh.xf(Vector3(bx, 1.48, 0.13)), 0.005)
	hb.box("paint:awn_green", Vector3(0.08, 0.08, 0.03), KitMesh.xf(Vector3(bx, 1.62, 0.13)), 0.005)
	hb.box("trim:green", Vector3(0.1, 0.03, 0.02), KitMesh.xf(Vector3(bx, 1.71, 0.13)), 0.003)
	_static.append(_mesh(hb, "DoorHardware", self))
	# --- The coil (turns as it takes the slats in): a barrel, two end discs with spokes.
	_coil = Node3D.new()
	_coil.name = "Coil"
	_coil.position = Vector3(0, COIL_Y, COIL_Z)
	add_child(_coil)
	var cb := KitMesh.Builder.new(seed_ + 1, palette)
	cb.rod("steel", Vector3(-hw + 0.05, 0, 0), Vector3(hw - 0.05, 0, 0), COIL_R - 0.04, 12)
	for s: float in [-1.0, 1.0]:
		cb.rod("dark_steel", Vector3(s * (hw - 0.08), 0, 0), Vector3(s * (hw - 0.02), 0, 0), COIL_R + 0.02, 12)
		for k: int in 3:
			var a: float = TAU * k / 3.0
			cb.box("paint:awn_red", Vector3(0.05, COIL_R * 1.6, 0.06), Transform3D(Basis(Vector3.RIGHT, a), Vector3(s * (hw - 0.01), 0, 0)).translated_local(Vector3(0, COIL_R * 0.5, 0)), 0.004)
	_static.append(_mesh(cb, "CoilMesh", _coil))
	# --- The curtain: slats (one mesh, shared) and the bottom bar with its seal and handle.
	_curtain = Node3D.new()
	_curtain.name = "Curtain"
	add_child(_curtain)
	var sb := KitMesh.Builder.new(seed_ + 2, palette)
	sb.box("steel", Vector3(open_w - 0.1, SLAT_P - 0.03, 0.05), KitMesh.xf(Vector3(0, SLAT_P * 0.5, 0)), 0.01)
	sb.box("paint:awn_cream", Vector3(open_w - 0.12, 0.05, 0.06), KitMesh.xf(Vector3(0, SLAT_P - 0.02, 0.005)), 0.005)
	var slat_mesh: ArrayMesh = sb.commit()
	var n: int = int(ceil((OPEN_H + 0.2) / SLAT_P))
	for k: int in n:
		var mi := MeshInstance3D.new()
		mi.name = "Slat%d" % k
		mi.mesh = slat_mesh
		_curtain.add_child(mi)
		_slats.append(mi)
		_static.append(mi)
	var bb := KitMesh.Builder.new(seed_ + 3, palette)
	bb.box("paint:awn_red", Vector3(open_w - 0.1, 0.16, 0.08), KitMesh.xf(Vector3(0, 0.1, 0)), 0.02)
	bb.box("rubber", Vector3(open_w - 0.14, 0.04, 0.07), KitMesh.xf(Vector3(0, 0.02, 0)), 0.01)
	bb.box("hazard", Vector3(open_w - 0.1, 0.06, 0.01), KitMesh.xf(Vector3(0, 0.12, 0.045)), 0.003)
	for s: float in [-0.6, 0.6]:
		bb.rod("dark_steel", Vector3(s, 0.06, 0.06), Vector3(s, 0.14, 0.06), 0.015, 4)
	_bar = _mesh(bb, "BottomBar", _curtain)
	_static.append(_bar)
	# --- Lamps: the bay number lamp over the door and a strip light under the roof inside.
	var lb := KitMesh.Builder.new(seed_ + 4, palette)
	lb.box("dark_steel", Vector3(0.5, 0.2, 0.35), KitMesh.xf(Vector3(0, 4.0, -0.1 + 0.0)), 0.02)
	lb.box("trim:warm", Vector3(0.4, 0.04, 0.25), KitMesh.xf(Vector3(0, 3.89, -0.1)), 0.01)
	for z: float in [-2.5, -6.5]:
		lb.box("dark_steel", Vector3(0.24, 0.08, 2.4), KitMesh.xf(Vector3(0, 5.0, z)), 0.01)
		lb.box("trim:warm", Vector3(0.16, 0.03, 2.2), KitMesh.xf(Vector3(0, 4.95, z)), 0.005)
		lb.rod("dark_steel", Vector3(0, 5.04, z), Vector3(0, 5.25, z), 0.01, 4)
	_lamp = _mesh(lb, "BayLamps", self)
	_light = OmniLight3D.new()
	_light.name = "BayLight"
	_light.position = Vector3(0, 4.3, -3.2)
	_light.light_color = Color(1.0, 0.78, 0.52)
	_light.light_energy = 0.9
	_light.omni_range = 8.5
	_light.shadow_enabled = false
	_light.visible = false
	add_child(_light)
	# --- The bench in front of the bay, left of the bus's nose, its back to the door.
	_bench(palette, seed_ + 5, hw)
	# --- The bus behind the door.
	_bus = bus_mi
	set_process(false)


func _bench(palette: Dictionary, seed_: int, hw: float) -> void:
	var b := KitMesh.Builder.new(seed_, palette)
	var bc := Vector3(-hw + 1.25, 0, 0.95)  # centre of the bench's footprint
	var L: float = 2.1
	var D: float = 0.75
	var top_y: float = 0.92
	b.box("paint:wood", Vector3(L, 0.08, D), KitMesh.xf(bc + Vector3(0, top_y - 0.04, 0)), 0.015, 2)
	b.box("paint:bark", Vector3(L + 0.02, 0.03, D + 0.02), KitMesh.xf(bc + Vector3(0, top_y - 0.1, 0)), 0.005)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.box("paint:iron", Vector3(0.07, top_y - 0.12, 0.07), KitMesh.xf(bc + Vector3(sx * (L * 0.5 - 0.08), (top_y - 0.12) * 0.5, sz * (D * 0.5 - 0.08))), 0.01)
		b.box("paint:iron", Vector3(0.05, 0.05, D - 0.1), KitMesh.xf(bc + Vector3(sx * (L * 0.5 - 0.08), 0.2, 0)), 0.005)
	b.box("paint:wood", Vector3(L - 0.2, 0.04, D - 0.15), KitMesh.xf(bc + Vector3(0, 0.22, 0)), 0.005)  # lower shelf
	# The tool board at the back: a panel on two posts with tools hung on it.
	var bz: float = bc.z - D * 0.5 + 0.04
	for sx: float in [-1.0, 1.0]:
		b.box("paint:iron", Vector3(0.06, 0.8, 0.06), KitMesh.xf(Vector3(bc.x + sx * (L * 0.5 - 0.08), top_y + 0.4, bz)), 0.005)
	b.box("paint:awn_teal", Vector3(L - 0.1, 0.62, 0.03), KitMesh.xf(Vector3(bc.x, top_y + 0.44, bz)), 0.008)
	for k: int in 6:  # spanners, a hammer, a saw: dark shapes on the board
		var x: float = bc.x - L * 0.5 + 0.3 + k * 0.3
		var hl: float = [0.32, 0.26, 0.38, 0.22, 0.3, 0.42][k]
		b.box("dark_steel", Vector3(0.04 if k != 2 else 0.16, hl, 0.02), KitMesh.xf(Vector3(x, top_y + 0.68 - hl * 0.5, bz + 0.025), Vector3(0, 0, [6, -4, 0, 8, -6, 2][k])), 0.003)
	# A vice on the right corner, a parts tray, an oil can on the bench; a tyre leaning on the leg.
	b.box("dark_steel", Vector3(0.22, 0.16, 0.28), KitMesh.xf(bc + Vector3(L * 0.5 - 0.2, top_y + 0.08, D * 0.5 - 0.16)), 0.02)
	b.rod("steel", bc + Vector3(L * 0.5 - 0.2, top_y + 0.1, D * 0.5 - 0.02), bc + Vector3(L * 0.5 - 0.2, top_y + 0.1, D * 0.5 + 0.18), 0.012, 4)
	b.box("paint:awn_red", Vector3(0.5, 0.07, 0.3), KitMesh.xf(bc + Vector3(-0.3, top_y + 0.035, 0.08)), 0.01)
	b.cyl("paint:awn_ochre", 0.08, 0.2, KitMesh.xf(bc + Vector3(0.25, top_y, -0.05)), 0.01, 8)
	var tt: Transform3D = KitMesh.xf(bc + Vector3(-L * 0.5 - 0.12, 0.5, 0.05), Vector3(0, 0, -78))
	b.cyl("rubber", 0.5, 0.3, tt * KitMesh.xf(Vector3(0, -0.15, 0)), 0.06, 14)
	b.cyl("steel", 0.26, 0.32, tt * KitMesh.xf(Vector3(0, -0.16, 0)), 0.03, 10)
	# A trolley jack and a jerry can on the ground by the door.
	b.box("paint:awn_red", Vector3(0.3, 0.14, 0.7), KitMesh.xf(bc + Vector3(L * 0.5 + 0.45, 0.1, -0.05), Vector3(0, 12, 0)), 0.02)
	b.rod("dark_steel", bc + Vector3(L * 0.5 + 0.48, 0.18, 0.25), bc + Vector3(L * 0.5 + 0.55, 0.85, 0.7), 0.02, 5)
	b.box("paint:awn_green", Vector3(0.18, 0.4, 0.3), KitMesh.xf(bc + Vector3(-L * 0.5 + 0.25, 0.2, D * 0.5 + 0.25), Vector3(0, -20, 0)), 0.03)
	# The inspection lamp on an arm over the bench (lit in the sequence: _bench_lamp).
	var lp := Vector3(bc.x - L * 0.5 + 0.25, top_y, bz + 0.05)
	b.rod("paint:iron", lp, lp + Vector3(0, 0.95, 0), 0.02, 5)
	b.rod("paint:iron", lp + Vector3(0, 0.95, 0), lp + Vector3(0.45, 0.85, 0.3), 0.016, 5)
	_static.append(_mesh(b, "Bench", self))
	var lb := KitMesh.Builder.new(seed_ + 1, palette)
	var hd: Vector3 = lp + Vector3(0.5, 0.78, 0.34)
	lb.cyl("paint:awn_ochre", 0.11, 0.16, Transform3D(Basis(Vector3.RIGHT, 0.5), hd), 0.01, 10)
	lb.cyl("trim:warm", 0.085, 0.02, Transform3D(Basis(Vector3.RIGHT, 0.5), hd + Vector3(0, -0.01, 0.0)), 0.004, 10)
	_bench_lamp = _mesh(lb, "BenchLamp", self)


func _mesh(b: KitMesh.Builder, nm: String, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = b.commit()
	parent.add_child(mi)
	return mi


## The bench's and the bus's footprints in this node's frame (centre, size): bus_depot.gd makes
## them solid.
func bench_box() -> Array:
	return [Vector3(-open_w * 0.5 + 1.25, 0, 0.95), Vector3(2.4, 1.1, 0.9)]


# --- State and playing ---------------------------------------------------------------------------

## The base's paint: state as the base's (broken / repaired / restored).
func set_look(state: String, level: int) -> void:
	_state = state
	_level = level
	var powered: bool = state != "broken"
	for mi: MeshInstance3D in _static:
		if is_instance_valid(mi):
			KitMat.apply(mi, state, powered)
	_lit = [null, null, null]
	_apply_lamps(t)


func show_broken() -> void:
	_stop_at(0.0)


func show_settled() -> void:
	_stop_at(DURATION)


## Starts the move from the broken pose; never replays once settled (repeated updates do nothing).
func play() -> void:
	if playing or t >= DURATION and played > 0:
		return
	if _too_far():
		print("[base-restart] bus_depot: woken out of sight, settled at once")
		show_settled()
		return
	played += 1
	_calm = _reduced_motion()
	t = 0.0
	_clunked = false
	_kicked = false
	playing = true
	pose_at(t)
	set_process(true)
	print("[base-restart] bus_depot: bay door starts (%s)" % ("reduced motion" if _calm else "with jerks"))


func _stop_at(at_t: float) -> void:
	var was: bool = playing
	playing = false
	t = at_t
	set_process(false)
	pose_at(t)
	if was and at_t >= DURATION:
		settled.emit()


func _process(delta: float) -> void:
	if not playing:
		set_process(false)
		return
	if _too_far():
		show_settled()
		return
	var t0: float = t
	t = minf(t + delta, DURATION)
	_sounds(t0, t)
	pose_at(t)
	if t >= DURATION:
		playing = false
		set_process(false)
		print("[base-restart] bus_depot: bay open and lit")
		settled.emit()


func _sounds(t0: float, t1: float) -> void:
	if not is_inside_tree() or not has_node("/root/Audio"):
		return
	if t0 < T_KICK and t1 >= T_KICK and not _kicked:
		_kicked = true
		Audio.play_machine("clink", _bar, 0.7, -12.0)  # the motor takes the strain
	if t0 < T_LEVEL and t1 >= T_LEVEL and not _clunked:
		_clunked = true
		Audio.play_machine("clunk", _bar, 0.9, -8.0)  # the bar drops into its guide


func _too_far() -> bool:
	if not is_inside_tree():
		return true
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return false
	return cam.global_position.distance_to(global_position) > FAR_M


static func _reduced_motion() -> bool:
	var s: Variant = Engine.get_main_loop().root.get_node_or_null("/root/Settings") if Engine.get_main_loop() is SceneTree else null
	return s != null and bool(s.get("reduced_motion"))


# --- The pose ------------------------------------------------------------------------------------

static func _ease(x: float) -> float:
	return smoothstep(0.0, 1.0, clampf(x, 0.0, 1.0))


## The bottom bar's middle height and its tilt (rad, + = left end low) at time `at`.
func bar_at(at: float) -> Vector2:
	var tilt: float = JAM_TILT
	var y: float = JAM_Y
	if _calm:
		tilt *= 1.0 - _ease((at - T_KICK) / (T_LEVEL - T_KICK))
	else:
		# a jerk up, a slip back, then the low end comes up into the guide
		var kick: float = _ease((at - T_KICK) / 0.15) * (1.0 - _ease((at - T_SLIP) / 0.3))
		y += 0.09 * kick
		tilt *= 1.0 - 0.35 * kick
		if at > T_CATCH:
			tilt *= 1.0 - _ease((at - T_CATCH) / (T_LEVEL - T_CATCH))
	var up: float = _ease((at - T_UP0) / (T_UP1 - T_UP0))
	y = lerpf(y, OPEN_H + 0.12, up)
	if at >= T_LEVEL:
		tilt = 0.0
	return Vector2(y, tilt)


## Lamp states at `at`: [bay strip light, bench lamp, bus lights] (all off while the base sleeps).
func lamps_at(at: float) -> Array:
	if _state == "broken":
		return [false, false, false]
	var bay: bool = at >= T_LAMP
	if bay and not _calm:  # two short flickers as the tubes catch
		for w: Array in [[T_LAMP + 0.1, T_LAMP + 0.22], [T_LAMP + 0.4, T_LAMP + 0.46]]:
			if at >= float(w[0]) and at < float(w[1]):
				bay = false
	return [bay, at >= T_BENCH, at >= T_BUS]


func pose_at(at: float) -> void:
	if _curtain == null:
		return
	var bt: Vector2 = bar_at(at)
	var y: float = bt.x
	var tilt: float = bt.y
	# The whole curtain turns about the bar's middle (the jam); slats above the coil's intake are
	# wound on the coil (hidden).
	_curtain.transform = Transform3D(Basis(Vector3.BACK, -tilt), Vector3(0, y, DOOR_Z))
	_bar.position = Vector3.ZERO
	var intake: float = COIL_Y - COIL_R * 0.4
	for k: int in _slats.size():
		var ly: float = 0.18 + k * SLAT_P   # local: above the bar
		_slats[k].position = Vector3(0, ly, 0)
		_slats[k].visible = y + ly + SLAT_P * 0.5 < intake
	var wound: float = y - JAM_Y
	_coil.basis = Basis(Vector3.RIGHT, -wound / COIL_R)
	_apply_lamps(at)


func _apply_lamps(at: float) -> void:
	var l: Array = lamps_at(at)
	var st: String = _state
	if l[0] != _lit[0] and is_instance_valid(_lamp):
		KitMat.apply(_lamp, st, bool(l[0]))
		if is_instance_valid(_light):
			_light.visible = bool(l[0])
	if l[1] != _lit[1] and is_instance_valid(_bench_lamp):
		KitMat.apply(_bench_lamp, st, bool(l[1]))
	if l[2] != _lit[2] and is_instance_valid(_bus):
		KitMat.apply(_bus, st, bool(l[2]))
	_lit = l


# --- For tests and tools ---------------------------------------------------------------------------

## Where to look: the middle of the bay mouth (world).
func focus_point() -> Vector3:
	return global_transform * Vector3(0, 2.2, -1.0)


## The bar's two ends (local): each must stay between the guides and under the hood.
func bar_ends() -> Array:
	var x: Transform3D = _curtain.transform
	return [x * Vector3(-open_w * 0.5 + 0.05, 0, 0), x * Vector3(open_w * 0.5 - 0.05, 0, 0)]


## The lowest point of the visible curtain (local y): the bus shows below it.
func curtain_bottom() -> float:
	var e: Array = bar_ends()
	return minf((e[0] as Vector3).y, (e[1] as Vector3).y)


## Visible slats run unbroken from the bar up: no gap, the top one reaches behind the head plate
## (the opening is covered above the bar), and none shows above the hood.
func curtain_continuous() -> bool:
	var y: float = _curtain.position.y
	var n_vis: int = 0
	for k: int in _slats.size():
		if _slats[k].visible:
			if n_vis != k:
				return false
			n_vis += 1
	var top_y: float = y + 0.18 + n_vis * SLAT_P
	if y < OPEN_H and top_y < OPEN_H:
		return false
	return top_y <= COIL_Y + COIL_R


func lamp_flags() -> Array:
	return _lit.duplicate()
