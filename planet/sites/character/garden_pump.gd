class_name GardenPump
extends Node3D
## Garden Row's restart (issue 97): when the base wakes in play, the Windpump's pump starts. The
## landmark's own rotor spins up (HubLandmarkNode's wake, untouched); at its foot the pump's
## flywheel hesitates, jerks a part-turn, catches and then turns with the rotor; water gushes from
## the pump's pipe into the dry basin and spreads across it; the basin overflows through a spout
## into a stone runnel, the water runs along the furrow of one small planting bed beside it, the
## soil darkens and the first green shoots come up. That bed is the first sign of recovery; the
## ground's own cleanup and regrowth (hexes, green_look) stay as they are.
##
## Everything but the flywheel's steady turn is a pure function of one time t (pose_at): t = 0 is
## the broken pose (dry basin, dry bed, dead stalks), t = DURATION the settled one. A load or a base
## streamed back in shows the settled pose at once; only a live broken -> powered change plays it
## (garden_row.gd set_state). Once settled, the flywheel follows the rotor only while the camera is
## near (checked every CHECK_S), so a distant base costs nothing.
##
## The landmark is built after the base's character layer (VerdanceSite: character, then the
## dressing), so this node waits for it, then stands in the landmark's frame (origin at the pump's
## foot, +Z the wake console's side). The numbers below follow HubLandmarks._windpump.

signal settled

const DURATION: float = 12.0
const T_CATCH0: float = 0.8    # the flywheel first moves (the rotor is spinning up)
const T_CATCH: float = 2.6     # engaged: it turns with the rotor from here
const T_GUSH: float = 2.9      # first water from the pump's pipe
const T_STEADY: float = 4.2    # the flow is steady
const T_FULL: float = 6.0      # the basin has spread full
const T_SPILL: float = 6.0     # over the spout
const T_RUN0: float = 6.4      # the runnel and the furrow fill
const T_RUN1: float = 8.6
const T_WET0: float = 8.0      # the soil darkens
const T_WET1: float = 10.0
const T_SHOOT0: float = 9.0    # shoots come up, one after another
const T_SHOOT1: float = 11.4
const GEAR: float = 2.2        # flywheel turns per rotor turn
const NEAR_M: float = 70.0     # the flywheel turns only while the camera is this near
const CHECK_S: float = 1.5
const FAR_M: float = 160.0     # woken farther than this from the camera: settled at once

## Windpump layout (HubLandmarks._windpump): the basin, the pump's pipe outlet over it.
const BASIN := Vector3(4.5, 0, 1.2)
const BASIN_R: float = 1.52
const BASIN_Y: float = 1.17
const OUTLET_D: float = 3.35
## This piece's own layout: the spout on the basin's console side, the runnel, the bed.
## The bed sits between the wake console and the basin, in the play camera's view from the console.
const SPOUT_A := Vector3(3.89, 0.95, 2.8)
const SPOUT_B := Vector3(3.78, 0.93, 3.17)
const RUNNEL_Z1: float = 3.95
const BED := Vector3(2.45, 0, 3.95)
const BED_SIZE := Vector2(2.1, 1.0)
## The water's run along the furrow: from the runnel's end, through the bed's edging, to its far end.
const FURROW_L: float = SPOUT_B.x - (BED.x - BED_SIZE.x * 0.5 + 0.06)
const FLY := Vector3(0.8, 0.95, 0.52)

var t: float = DURATION
var playing: bool = false
var played: int = 0
var attached: bool = false
var landmark: Node3D
var _c: BaseCharacter
var _want: String = "broken"   # the pose to show once attached: broken / settled
var _calm: bool = false
var _phi: float = 0.0          # flywheel angle
var _phi_engage: float = 0.0
var _rotor_engage: float = 0.0
var _caught: bool = false
var _clunked: bool = false
var _tries: int = 0
var _check: Timer
var _parts: Dictionary = {}    # name -> Node3D
var _shoots: Array[Node3D] = []
var _state_meshes: Array[MeshInstance3D] = []  # take the base's look (flywheel, bracket)
var _dead: MeshInstance3D


func _ready() -> void:
	set_process(false)
	_check = Timer.new()
	_check.name = "Check"
	_check.wait_time = 0.25
	_check.timeout.connect(_on_check)
	add_child(_check)
	_check.start()


## The base's character layer (its state, its site). Waits for the landmark from here.
func setup(c: BaseCharacter) -> void:
	_c = c
	BaseRestartShots.maybe_start(self, c)  # dev: --base-restart-shots (tools/base_restart_shots.gd)


## Called on every state change of the base. live: a broken -> powered change in play.
func set_state(state: String, level: int, live: bool) -> void:
	var powered: bool = level >= 2 and state != "broken"
	for mi: MeshInstance3D in _state_meshes:
		if is_instance_valid(mi):
			KitMat.apply(mi, state, powered, HubLandmarks.language())
	if not powered:
		_want = "broken"
		if attached:
			_stop_at(0.0)
		return
	if not attached:
		_want = "settled"  # woken before the landmark stood: nothing to play yet
		return
	if live:
		play()
	elif not playing:
		_stop_at(DURATION)


func play() -> void:
	if playing or (t >= DURATION and played > 0):
		return
	if _too_far():
		print("[base-restart] garden_row: woken out of sight, settled at once")
		_stop_at(DURATION)
		return
	played += 1
	_calm = _reduced_motion()
	t = 0.0
	_phi = 0.0
	_caught = false
	_clunked = false
	playing = true
	pose_at(t)
	set_process(true)
	print("[base-restart] garden_row: pump starts (%s)" % ("reduced motion" if _calm else "full motion"))


func show_broken() -> void:
	_stop_at(0.0)


func show_settled() -> void:
	_stop_at(DURATION)


func _stop_at(at_t: float) -> void:
	var was: bool = playing
	playing = false
	t = at_t
	pose_at(t)
	_sync_flywheel()
	_update_idle()
	if was and at_t >= DURATION:
		settled.emit()


# --- Waiting for the landmark, then the idle turn --------------------------------------------------

func _on_check() -> void:
	if not attached:
		_tries += 1
		if _try_attach():
			_check.wait_time = CHECK_S
		elif _tries > 480:  # two minutes: this base has no windpump (another landmark kind)
			_check.stop()
		return
	_update_idle()


func _try_attach() -> bool:
	if _c == null or not is_inside_tree() or _c.site == null:
		return false
	var lm: Node3D = null
	for n: Node in _c.site.find_children("*", "HubLandmarkNode", true, false):
		if str(n.get("kind")) == "windpump" and (n as Node3D).is_inside_tree():
			lm = n
			break
	if lm == null:
		return false
	landmark = lm
	global_transform = lm.global_transform
	_build()
	attached = true
	_stop_at(DURATION if _want == "settled" else 0.0)
	print("[base-restart] garden_row: pump attached to the Windpump (%s)" % _want)
	return true


## After the move: the flywheel turns with the rotor while the camera is near.
func _update_idle() -> void:
	if playing or not attached:
		return
	set_process(t >= DURATION and _powered_landmark() and not _too_far(NEAR_M))


func _powered_landmark() -> bool:
	return is_instance_valid(landmark) and bool(landmark.get("powered"))


func _rotor_angle() -> float:
	if is_instance_valid(landmark):
		var a: Variant = landmark.get("_angle")
		if a is float:
			return a
	return 0.0


func _process(delta: float) -> void:
	if playing:
		if _too_far():
			_stop_at(DURATION)
			return
		var t0: float = t
		t = minf(t + delta, DURATION)
		_sounds(t0, t)
		pose_at(t)
		if t >= DURATION:
			playing = false
			print("[base-restart] garden_row: water reached the bed, settled")
			settled.emit()
			_update_idle()
		return
	_sync_flywheel()


## The flywheel at the rotor's angle (geared), from where it engaged.
func _sync_flywheel() -> void:
	var fw: Node3D = _parts.get("fly")
	if fw == null:
		return
	if t >= DURATION and _powered_landmark():
		fw.basis = Basis(Vector3.BACK, _rotor_angle() * GEAR)
	elif t <= 0.0:
		fw.basis = Basis(Vector3.BACK, 0.35)  # stuck where it stopped


func _sounds(t0: float, t1: float) -> void:
	if not is_inside_tree() or not has_node("/root/Audio"):
		return
	if t0 < T_CATCH and t1 >= T_CATCH and not _clunked:
		_clunked = true
		Audio.play_machine("clunk", _parts.get("fly"), 1.35, -12.0)  # the pawl drops in


func _too_far(m: float = FAR_M) -> bool:
	if not is_inside_tree():
		return true
	var cam: Camera3D = get_viewport().get_camera_3d() if get_viewport() else null
	if cam == null:
		return false
	return cam.global_position.distance_to(global_position) > m


static func _reduced_motion() -> bool:
	var s: Variant = Engine.get_main_loop().root.get_node_or_null("/root/Settings") if Engine.get_main_loop() is SceneTree else null
	return s != null and bool(s.get("reduced_motion"))


# --- Parts -----------------------------------------------------------------------------------------

func _builder(seed_: int, state: String = "repaired") -> KitMesh.Builder:
	return KitMesh.Builder.new(seed_, HubLandmarks.language(), state)


func _mesh(b: KitMesh.Builder, name_: String, parent: Node3D, state: String = "repaired", follows_state: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = b.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	KitMat.apply(mi, state, true, b.palette)
	parent.add_child(mi)
	if follows_state:
		_state_meshes.append(mi)
	return mi


func _part(name_: String, at: Vector3 = Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = name_
	n.position = at
	add_child(n)
	_parts[name_] = n
	return n


func _build() -> void:
	var st: String = _c.state if _c else "broken"
	# The flywheel beside the pump on the basin side, on an arm off the pump body and a foot.
	var br := _builder(71)
	br.box("paint:frame", Vector3(0.14, 0.14, 0.3), Transform3D(Basis(), FLY + Vector3(0, 0, -0.19)), 0.02)
	br.rod("paint:frame", Vector3(0.3, FLY.y, 0.12), FLY + Vector3(0, 0, -0.32), 0.05, 6)
	br.rod("paint:frame", FLY + Vector3(0, -0.05, -0.32), Vector3(FLY.x, 0.05, FLY.z - 0.32), 0.05, 6)
	br.box("concrete", Vector3(0.36, 0.1, 0.36), Transform3D(Basis(), Vector3(FLY.x, 0.05, FLY.z - 0.32)), 0.02)
	_mesh(br, "FlywheelBracket", self, st, true)
	var fly: Node3D = _part("fly", FLY)
	var fb := _builder(72)
	fb.cyl("dark_steel", 0.32, 0.07, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 0.02, 20)
	fb.cyl("paint:frame", 0.07, 0.16, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.04)), 0.01, 10)
	fb.box("paint:accent", Vector3(0.06, 0.24, 0.02), Transform3D(Basis(), Vector3(0, 0.14, 0.075)), 0.0)  # a painted spoke: the turn reads
	fb.cyl("paint:accent", 0.045, 0.12, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.24, 0.03)), 0.01, 8)  # crank pin
	_mesh(fb, "Flywheel", fly, st, true)
	# The basin: a dry floor over the landmark's water until the pump fills it, and our water spreading.
	var dry := _builder(73, "broken")
	dry.cyl("dirt", BASIN_R, 0.02, Transform3D(Basis(), Vector3(0, 0, 0)), 0.005, 24)
	_mesh(dry, "BasinDry", _part("basin_dry", BASIN + Vector3(0, BASIN_Y, 0)), "broken")
	var wet := _builder(74)
	wet.cyl("paint:water", BASIN_R, 0.02, Transform3D(Basis(), Vector3.ZERO), 0.005, 24)
	_mesh(wet, "BasinWater", _part("basin_water", BASIN + Vector3(0, BASIN_Y + 0.01, 0)))
	# The pump's water: a stream from the pipe's mouth to the basin.
	var pd: Vector3 = BASIN.normalized()
	var mouth: Vector3 = pd * OUTLET_D + Vector3(0, 1.28, 0)
	var sb := _builder(75)
	sb.box("paint:water", Vector3(0.12, 1.0, 0.12), Transform3D(Basis(), Vector3(0, -0.5, 0)), 0.03)
	_mesh(sb, "PipeStream", _part("pipe_stream", mouth))
	# The spout through the basin's wall, the runnel under it, the bed with its furrow.
	var fx := _builder(76)
	fx.rod("dark_steel", SPOUT_A, SPOUT_B, 0.07, 8)
	var r0 := Vector3(SPOUT_B.x, 0, SPOUT_B.z - 0.15)
	var rl: float = RUNNEL_Z1 - r0.z
	for sx: float in [-0.17, 0.17]:
		fx.box("concrete", Vector3(0.08, 0.1, rl), Transform3D(Basis(), r0 + Vector3(sx, 0.05, rl * 0.5)), 0.02)
	fx.box("concrete", Vector3(0.42, 0.03, rl), Transform3D(Basis(), r0 + Vector3(0, 0.015, rl * 0.5)), 0.0)
	var hx: float = BED_SIZE.x * 0.5
	var hz: float = BED_SIZE.y * 0.5
	for e: Array in [[Vector3(0, 0, -hz), BED_SIZE.x + 0.12, true], [Vector3(0, 0, hz), BED_SIZE.x + 0.12, true], [Vector3(-hx, 0, 0), BED_SIZE.y, false], [Vector3(hx, 0, 0), BED_SIZE.y, false]]:
		var sz := Vector3(float(e[1]), 0.16, 0.1) if bool(e[2]) else Vector3(0.1, 0.16, float(e[1]))
		fx.box("paint:#5e4630", sz, Transform3D(Basis(), BED + (e[0] as Vector3) + Vector3(0, 0.08, 0)), 0.02)
	fx.box("paint:#4d3c2c", Vector3(BED_SIZE.x - 0.1, 0.1, BED_SIZE.y - 0.1), Transform3D(Basis(), BED + Vector3(0, 0.05, 0)), 0.01)
	fx.box("dark_steel", Vector3(BED_SIZE.x - 0.12, 0.02, 0.24), Transform3D(Basis(), BED + Vector3(0, 0.1, 0)), 0.0)  # the furrow
	_mesh(fx, "Bed", self, "repaired")
	# Dead stalks in the dry bed (broken), the shoots that come up (repaired).
	var db := _builder(77, "broken")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9091
	for k: int in 9:
		var p := BED + Vector3(rng.randf_range(-hx + 0.2, hx - 0.2), 0.1, rng.randf_range(0.18, hz - 0.12) * (1.0 if k % 2 else -1.0))
		db.rod("paint:#6e5a3c", p, p + Vector3(rng.randf_range(-0.12, 0.12), rng.randf_range(0.25, 0.45), rng.randf_range(-0.1, 0.1)), 0.012, 4)
	_dead = _mesh(db, "DeadStalks", self, "broken")
	for k: int in 14:
		var sp := Vector3(BED.x + hx - 0.15 - k * (BED_SIZE.x - 0.3) / 13.0, 0.1, BED.z + (0.24 if k % 2 else -0.24))
		var sh: Node3D = _part("shoot%d" % k, sp)
		var gb := _builder(80 + k)
		gb.rod("leaves", Vector3.ZERO, Vector3(0, 0.2, 0), 0.018, 4)
		for lf: int in 2:
			gb.add("leaves", KitMesh.pebble(lf + k % 3), Transform3D(Basis(Vector3.UP, lf * PI + k).scaled(Vector3(0.17, 0.04, 0.09)), Vector3((lf * 2 - 1) * 0.08, 0.2, 0)), -1.0, 0.6)
		_mesh(gb, "Shoot", sh)
		_shoots.append(sh)
	# The water that runs: off the spout, down the runnel, along the furrow; the soil darkening.
	var sp_b := _builder(78)
	sp_b.box("paint:water", Vector3(0.1, 1.0, 0.1), Transform3D(Basis(), Vector3(0, -0.5, 0)), 0.03)
	_mesh(sp_b, "SpoutStream", _part("spout_stream", SPOUT_B + Vector3(0, -0.05, 0)))
	var rw := _builder(79)
	rw.box("paint:water", Vector3(0.26, 0.02, 1.0), Transform3D(Basis(), Vector3(0, 0, 0.5)), 0.0)
	_mesh(rw, "RunnelWater", _part("runnel_water", r0 + Vector3(0, 0.045, 0)))
	var fw := _builder(90)
	fw.box("paint:water", Vector3(1.0, 0.02, 0.2), Transform3D(Basis(), Vector3(-0.5, 0, 0)), 0.0)
	_mesh(fw, "FurrowWater", _part("furrow_water", Vector3(SPOUT_B.x, 0.115, BED.z)))
	var ws := _builder(91)
	ws.box("paint:#261c13", Vector3(1.0, 0.012, BED_SIZE.y - 0.14), Transform3D(Basis(), Vector3(-0.5, 0, 0)), 0.0)
	_mesh(ws, "WetSoil", _part("wet_soil", Vector3(BED.x + hx - 0.06, 0.104, BED.z)))


# --- The pose --------------------------------------------------------------------------------------

static func _k(at: float, a: float, b: float) -> float:
	return smoothstep(a, b, at)


## Puts every part where it is at time `at` (0 broken .. DURATION settled). The flywheel's turn
## after it engages follows the rotor (_process); before that it is a function of `at` alone.
func pose_at(at: float) -> void:
	if _parts.is_empty():
		return
	# Flywheel: stuck, a jerk, back a little, a second jerk that catches; then the rotor drives it.
	var fly: Node3D = _parts["fly"]
	if at < T_CATCH:
		var phi: float = 0.35
		if _calm:
			phi += 1.6 * _k(at, T_CATCH0, T_CATCH)
		else:
			phi += 0.9 * _k(at, T_CATCH0, T_CATCH0 + 0.35) - 0.3 * _k(at, T_CATCH0 + 0.45, T_CATCH0 + 0.9) + 1.0 * _k(at, T_CATCH0 + 1.2, T_CATCH)
		fly.basis = Basis(Vector3.BACK, phi)
		_phi_engage = phi
		_rotor_engage = _rotor_angle()
	elif at < DURATION:
		# Engaged: geared to the rotor (spinning up with the landmark's wake).
		fly.basis = Basis(Vector3.BACK, _phi_engage + (_rotor_angle() - _rotor_engage) * GEAR if _powered_landmark() else _phi_engage + (at - T_CATCH) * 2.0)
	# The pipe's stream: spurts on the strokes, then steady.
	var stream: Node3D = _parts["pipe_stream"]
	var on: float = _k(at, T_GUSH, T_GUSH + 0.15)
	if at < T_STEADY and not _calm:
		on *= 0.35 + 0.65 * maxf(0.0, sin((at - T_GUSH) * 9.0))
	stream.visible = on > 0.02
	stream.scale = Vector3(lerpf(0.5, 1.0, on), maxf(on, 0.02) * (1.28 - BASIN_Y), lerpf(0.5, 1.0, on))
	# The basin spreads full, then the landmark's own water is what shows.
	var fill: float = _k(at, T_GUSH + 0.1, T_FULL)
	var bd: Node3D = _parts["basin_dry"]
	var bw: Node3D = _parts["basin_water"]
	bd.visible = at < DURATION
	bw.visible = fill > 0.01 and at < DURATION
	bw.scale = Vector3(maxf(fill, 0.01), 1.0, maxf(fill, 0.01))
	# Over the spout, down the runnel, along the furrow.
	var spill: float = _k(at, T_SPILL, T_SPILL + 0.4)
	var ss: Node3D = _parts["spout_stream"]
	ss.visible = spill > 0.02
	ss.scale = Vector3(1.0, maxf(spill, 0.02) * (SPOUT_B.y - 0.09), 1.0)
	var run: float = _k(at, T_RUN0, T_RUN1)
	var r0z: float = SPOUT_B.z - 0.15
	var rl: float = RUNNEL_Z1 - r0z
	var furrow_l: float = FURROW_L
	var front: float = run * (rl + furrow_l)  # metres of water from the spout
	var rw: Node3D = _parts["runnel_water"]
	rw.visible = front > 0.02
	rw.scale = Vector3(1.0, 1.0, clampf(front, 0.02, rl))
	var fwn: Node3D = _parts["furrow_water"]
	fwn.visible = front > rl + 0.02
	fwn.scale = Vector3(clampf(front - rl, 0.02, furrow_l), 1.0, 1.0)
	var ws: Node3D = _parts["wet_soil"]
	var wet: float = _k(at, T_WET0, T_WET1)
	ws.visible = wet > 0.01
	ws.scale = Vector3(maxf(wet * (BED_SIZE.x - 0.12), 0.01), 1.0, 1.0)
	# Dead stalks go as the water comes; shoots come up one by one along the furrow.
	if is_instance_valid(_dead):
		_dead.visible = at < T_WET0 + 0.5
	for k: int in _shoots.size():
		var a: float = lerpf(T_SHOOT0, T_SHOOT1 - 0.8, float(k) / maxf(1.0, _shoots.size() - 1.0))
		var g: float = _k(at, a, a + 0.8)
		_shoots[k].visible = g > 0.01
		_shoots[k].scale = Vector3.ONE * maxf(g, 0.01)


## For tools: where to look (world).
func focus_point() -> Vector3:
	return global_transform * Vector3(2.4, 1.0, 2.6)


## For tests: what the water has reached (0 none .. 1 the whole furrow).
func water_reach() -> float:
	if _parts.is_empty():
		return 0.0
	var fwn: Node3D = _parts["furrow_water"]
	return fwn.scale.x / FURROW_L if fwn.visible else 0.0


func shoots_up() -> int:
	var n: int = 0
	for s: Node3D in _shoots:
		if s.visible and s.scale.x > 0.99:
			n += 1
	return n
