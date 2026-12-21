extends GutTest
## [scoop] Lumi's scoop and carry poses (player/patch_model.gd _update_arms): every take is one grab
## (reach, the claw shuts as the piece reaches it, a pull in to the hopper, the body takes the
## weight), held with nothing in reach the arm searches slowly, let go the arms swing back past rest
## and settle; carrying, the load sways with his acceleration and steps down when he stops. These
## keep the joints in sane ranges, the claws out of his body, the motion free of pops, and the rest
## pose exactly what it was whenever he is not scooping.

const DT := 1.0 / 60.0
## The anim clip's script (tools/hero/anim.gd SCOOP_TAKES): frame at 30 fps -> [weight, flight s].
const TAKES := {10: [0.81, 0.4], 20: [0.81, 0.4], 30: [0.81, 0.4], 40: [0.81, 0.4], 92: [1.0, 0.52], 112: [0.15, 0.4], 122: [0.15, 0.4]}
const RELEASE_F := 140


func _model() -> PatchModel:
	var m := PatchModel.new()
	m.preview_variant = "aurora"
	add_child_autofree(m)
	return m


## Inside his torso or head (float space)? A rounded box for the torso and an ellipsoid for the
## head, a little inside the real surfaces (body: x 0.27, z -0.218..0.2 at the chest; head 0.35 wide).
static func _inside_body(p: Vector3) -> bool:
	if p.y > 0.16 and p.y < 0.58:
		return pow(absf(p.x) / 0.265, 4.0) + pow(absf(p.z + 0.01) / 0.205, 4.0) < 1.0
	if p.y >= 0.58 and p.y < 1.2:
		return pow(p.x / 0.34, 2.0) + pow((p.y - 0.89) / 0.32, 2.0) + pow((p.z - 0.015) / 0.31, 2.0) < 1.0
	return false


## Finger roots and tips of both claws, and both wrists, in float space.
static func _claw_points(m: PatchModel) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for f: Node3D in m._claws:
		out.append(m._float.to_local(f.global_position))
		out.append(m._float.to_local(f.to_global(Vector3(0, 0, -0.065))))
	for arm: Node3D in [m._arm_r, m._arm_l]:
		out.append(m._float.to_local((arm.get_meta("wrist") as Node3D).global_position))
	return out


static func _joints(m: PatchModel) -> PackedFloat32Array:
	var r: Vector3 = m._arm_r.rotation
	var l: Vector3 = m._arm_l.rotation
	return PackedFloat32Array([r.x, r.y, r.z, (m._arm_r.get_meta("elbow") as Node3D).rotation.x, l.x, l.y, l.z, (m._arm_l.get_meta("elbow") as Node3D).rotation.x])


## Plays the anim clip's scoop at `fps` render frames a second; calls `check` after every frame.
func _play_clip(m: PatchModel, fps: float, frames_30: int, check: Callable) -> void:
	var per: int = maxi(1, int(round(fps / 30.0)))
	for f: int in frames_30:
		for k: int in per:
			if f >= 10 and f < RELEASE_F:
				m.set_scooping(true)
			if k == 0 and TAKES.has(f):
				m.scoop_take(TAKES[f][0], TAKES[f][1])
			m._process(1.0 / (30.0 * per))
			check.call(f)


func test_scoop_stays_in_joint_limits_clear_of_the_body_without_pops() -> void:
	for fps: float in [30.0, 60.0, 144.0]:
		var m := _model()
		m._process(1.0 / fps)  # built with the arms at zero: the first frame puts them at rest
		var worst := {"inside": 0, "jump": 0.0, "lean": 0.0}
		var prev: Array = [_joints(m)]
		var lim_lo := PackedFloat32Array([-1.4, -0.7, -0.3, -1.1, -1.0, -0.9, -0.7, -1.1])
		var lim_hi := PackedFloat32Array([0.8, 1.0, 0.9, 1.0, 0.6, 0.9, 0.3, 0.8])
		var bad: Array[String] = []
		_play_clip(m, fps, 200, func(f: int) -> void:
			var j: PackedFloat32Array = _joints(m)
			for i: int in j.size():
				if j[i] < lim_lo[i] or j[i] > lim_hi[i]:
					bad.append("frame %d joint %d = %.2f" % [f, i, j[i]])
				# No pops: at most 12 rad/s on any arm joint (the per-take sweep peaks near 6).
				worst["jump"] = maxf(float(worst["jump"]), absf(j[i] - (prev[0] as PackedFloat32Array)[i]) * fps)
			prev[0] = j
			for p: Vector3 in _claw_points(m):
				if _inside_body(p):
					worst["inside"] = int(worst["inside"]) + 1
			assert_between(m._claw_r.x, -0.081, 1.1)
			assert_between(m._claw_l.x, -0.051, 1.1)
			worst["lean"] = maxf(float(worst["lean"]), maxf(absf(m._root.rotation.x), absf(m._root.rotation.z))))
		assert_eq(bad.size(), 0, "%d fps: joints in range %s" % [fps, str(bad.slice(0, 4))])
		assert_eq(int(worst["inside"]), 0, "%d fps: no claw point inside his torso or head" % fps)
		assert_lt(float(worst["jump"]), 12.0, "%d fps: no joint moves faster than 12 rad/s (%.1f)" % [fps, float(worst["jump"])])
		assert_lt(float(worst["lean"]), 0.2, "%d fps: the scoop leans the body under 0.2 rad" % fps)
		assert_gt(float(worst["lean"]), 0.06, "%d fps: ... and enough to read from the play camera" % fps)


func test_the_claw_shuts_as_the_piece_reaches_it_and_pulls_it_in() -> void:
	var m := _model()
	m.set_scooping(true)
	m._process(DT)
	for i: int in 20:  # past the draw-back, reaching
		m.set_scooping(true)
		m._process(DT)
	m.scoop_take(0.8, 0.4)
	var t: float = 0.0
	var open_reach: float = 0.0
	var shut: float = 1.0
	var x_reach: float = 0.0
	var x_pull: float = 9.0
	while t < 0.4:
		m.set_scooping(true)
		m._process(DT)
		t += DT
		var claw: Vector3 = m._float.to_local(m.claw_point())
		if t > 0.1 and t < 0.2:
			open_reach = maxf(open_reach, m._claw_r.x)
			x_reach = maxf(x_reach, claw.x)
		if t > 0.4 * PatchModel.SCOOP_GRAB_U + 0.05 and t < 0.36:
			shut = minf(shut, m._claw_r.x)
			x_pull = minf(x_pull, claw.x)
	assert_gt(open_reach, 0.8, "the claw is wide open while the beam lifts the piece")
	assert_lt(shut, 0.1, "it snaps shut once the piece is at the palm")
	assert_lt(x_pull, x_reach - 0.06, "and sweeps in toward the chest hopper (claw x %.2f -> %.2f)" % [x_reach, x_pull])


func test_heavier_pieces_dip_deeper() -> void:
	var dip := {}
	for w: float in [0.1, 1.0]:
		var m := _model()
		for i: int in 40:
			m.set_scooping(true)
			m._process(DT)
		m.scoop_take(w, 0.52 if w > 0.9 else 0.4)
		var low: float = 0.0
		var lean: float = 0.0
		for i: int in 60:
			m.set_scooping(true)
			m._process(DT)
			low = minf(low, m._bob)
			lean = maxf(lean, m._body.x)
		dip[w] = [low, lean]
	assert_lt(float(dip[1.0][0]), float(dip[0.1][0]) * 1.8, "a heavy piece dips the body deeper (%.3f vs %.3f m)" % [dip[1.0][0], dip[0.1][0]])
	assert_lt(float(dip[1.0][0]), -0.015, "deep enough to see")
	assert_gt(float(dip[1.0][1]), float(dip[0.1][1]) + 0.02, "and pitches him further into it")


func test_takes_in_one_pulse_are_one_grab() -> void:
	var m := _model()
	m.set_scooping(true)
	m._process(DT)
	m.scoop_take(0.3, 0.4)
	m.scoop_take(0.9, 0.4)
	m.scoop_take(0.2, 0.4)
	assert_eq(m._gulps.size(), 1, "one landing in the hopper")
	assert_almost_eq(m._take_w, 0.9, 0.001, "weighed as the heaviest")
	assert_almost_eq(m._take_t, 0.0, 0.001)


## Nothing in reach: the arm sweeps slowly (no free-running wobble), the claw holds still.
func test_held_with_nothing_in_reach_is_a_slow_search() -> void:
	var m := _model()
	var yaw: Array[float] = []
	var claw: Array[float] = []
	for i: int in 300:  # 5 s
		m.set_scooping(true)
		m._process(DT)
		if i > 60:
			yaw.append(m._arm_r.rotation.y)
			claw.append(m._claw_r.x)
	var turns: int = 0
	for i: int in range(2, yaw.size()):
		if signf(yaw[i] - yaw[i - 1]) != signf(yaw[i - 1] - yaw[i - 2]) and absf(yaw[i] - yaw[i - 1]) > 1e-5:
			turns += 1
	assert_between(turns, 1, 4, "a slow sweep, a few turns in 4 s (%d)" % turns)
	assert_gt(yaw.max() - yaw.min(), 0.4, "wide enough to read")
	assert_lt(claw.max() - claw.min(), 0.05, "the claw is not snapping at nothing")


func test_release_swings_back_past_rest_and_settles() -> void:
	var m := _model()
	_play_clip(m, 60.0, RELEASE_F, func(_f: int) -> void: pass)
	var overshoot: float = 0.0
	var start: Vector4 = m._pose_r
	for i: int in 150:  # 2.5 s after letting go
		m._process(DT)
		# The offset from rest crosses zero on its way back: a little follow-through, not a wobble.
		for k: int in 4:
			if signf(m._pose_r[k]) != signf(start[k]) and absf(start[k]) > 0.1:
				overshoot = maxf(overshoot, absf(m._pose_r[k]) / absf(start[k]))
	assert_between(overshoot, 0.03, 0.45, "the arm swings a little past rest (%.2f of the way back)" % overshoot)
	assert_lt(m._pose_r.length(), 0.01, "and settles at rest")
	assert_lt(m._pose_l.length(), 0.01)
	assert_lt(m._body.length(), 0.003, "the body is upright again")
	assert_almost_eq(m._root.rotation.length(), 0.0, 0.003)
	assert_almost_eq(m._claw_r.x, 0.2, 0.02, "claws back to their rest opening")
	assert_almost_eq(m._claw_l.x, 0.2, 0.02)


## Never scooping, the arms are exactly the rest pose (ARM_REST, the idle sway, the run's trail).
func test_rest_pose_untouched_when_not_scooping() -> void:
	var m := _model()
	for i: int in 200:
		m.set_motion(2.0 if i < 100 else 0.0, 0.45 if i < 100 else 0.0, Vector2.ZERO, DT)
		m._process(DT)
		var t: float = m._t
		assert_almost_eq(m._arm_r.rotation.x, PatchModel.ARM_REST.x + 0.08 * sin(t * 1.3) + m._arm_lag, 1e-4)
		assert_almost_eq(m._arm_l.rotation.x, PatchModel.ARM_REST.x + 0.08 * sin(t * 1.3 + 1.0) + m._arm_lag * 0.9, 1e-4)
		assert_almost_eq(m._arm_r.rotation.z, PatchModel.ARM_REST.z + 0.04 * sin(t * 0.9), 1e-4)
		assert_almost_eq((m._arm_r.get_meta("elbow") as Node3D).rotation.x, PatchModel.ARM_REST.y, 1e-4)
	assert_eq(m._root.rotation, Vector3.ZERO)


## Long frames (a hitch) never throw the springs.
func test_long_frames_stay_sane() -> void:
	var m := _model()
	for i: int in 30:
		m.set_scooping(true)
		if i % 3 == 0:
			m.scoop_take(1.0, 0.4)
		m._process(0.1 if i % 2 == 0 else 0.25)
		for v: float in _joints(m):
			assert_true(is_finite(v) and absf(v) < 2.0)
		for p: Vector3 in _claw_points(m):
			assert_false(_inside_body(p), "frame %d: claws clear of the body on a long frame" % i)


## Carrying: the load swings the arms back as he sets off and forward as he brakes, and a stop with
## bales up comes down through him harder than one without.
func test_carry_sways_with_acceleration_and_steps_on_stop() -> void:
	var low := {}
	for carry: bool in [false, true]:
		var m := _model()
		m.rotation.y = -PI * 0.5
		var v: float = 0.0
		var lag_on_start: float = 0.0
		var swing_on_stop: float = 0.0
		var lowest: float = 0.0
		for i: int in 240:
			m.carrying = carry
			var want: float = 4.6 if i >= 40 and i < 130 else 0.0
			var braking: bool = want < v
			v = move_toward(v, want, (16.0 if want > v else 22.0) * DT)
			m.position.x += v * DT
			m.set_motion(v, v / 4.6, Vector2.ZERO, DT)
			m._process(DT)
			if i >= 40 and i < 60:
				lag_on_start = minf(lag_on_start, m._cw.x)
			if braking or (i >= 130 and i < 170):
				swing_on_stop = maxf(swing_on_stop, m._cw.x)
			if i >= 125:
				lowest = minf(lowest, m._bob)
			if carry and i > 45:
				var r: Vector3 = m._arm_r.rotation
				assert_between(r.x, -3.1, -2.3, "frame %d: carrying arms stay up (%.2f)" % [i, r.x])
				for p: Vector3 in _claw_points(m):
					assert_false(_inside_body(p), "frame %d: carrying claws clear of the body" % i)
		low[carry] = lowest
		if carry:
			assert_lt(lag_on_start, -0.03, "setting off, the load swings the arms back (%.3f)" % lag_on_start)
			assert_gt(swing_on_stop, 0.03, "braking, it swings them forward (%.3f)" % swing_on_stop)
			assert_lt(maxf(absf(m._cw.x), absf(m._cw.y)), 0.02, "and settles")
		else:
			assert_almost_eq(m._cw.length(), 0.0, 0.0001, "no sway without a load")
	assert_lt(float(low[true]), float(low[false]) - 0.008, "a stop with bales is a heavier step (%.3f vs %.3f m)" % [low[true], low[false]])


# [lumi-motion] crouch(k): held while asked, eased back up once the caller stops (the rockets' boarding).
func test_crouch_held_then_released() -> void:
	var m := _model()
	await get_tree().process_frame
	for i: int in 30:
		m.crouch(1.0)
		m._process(1.0 / 60.0)
	var held: float = m._root.scale.y
	assert_lt(held, 0.97, "a held crouch squashes the body")
	for i: int in 90:
		m._process(1.0 / 60.0)
	assert_almost_eq(m._root.scale.y, 1.0, 0.03, "let go, he is back up")
