class_name Waypoint
extends Node3D
## [onboard] "Where do I go?" (playtest 2: "Read a memory shard ... I don't know where to go").
## A soft purple light beam stands on the current objective's target, a thin ring at its foot,
## and a short trail of glowing chevrons runs along the ground from Lumi toward it, flowing
## forward. Hidden near the target, with the HUD, and while there is nothing to point at.
## Reduced motion: the chevrons don't flow.
## [opening-guide] Owner (a calm opening, no pops): the marks arrive one after another instead of
## popping on at full strength. Each time the beam comes up for a target (the hand-off at the end of
## the opening film, a new place, back after a menu) the shaft rises out of the ground and brightens
## over ARRIVE_BEAM_S, then the ring opens out and fades in and the trail follows (ARRIVE_RING_*);
## the ring's outward pulse only starts once it stands. Only how the marks draw changes: what the
## beam targets and when the target is set are untouched (tools/walk_opening.gd reads _raw/_target).
## [v1guide] Owner 2026-11-08 #17: the markers were barely noticeable on the globe. The beam is now
## a tall shaft of light up into the sky (BEAM_H, with a bright core) and the ground gets a wide
## glowing ring with a pulse running out from it, all oriented to the local up (OrbitUp), so it
## stands straight on the round planet; the trail follows the globe's ground.

const COLOR := Color(0.74, 0.48, 1.0)
## [art1] Owner 26 Nov ("fix frequency and stuff of those indicators"): the trail was seven solid
## 1.1 m arrowheads 2.2 m apart, flowing at 1.4 m/s under a 0.35 Hz flicker, with a ring pulse every
## 1.8 s: busy, and toy-like on the ground. Now four slim chevrons 3.2 m apart that drift at 0.8 m/s,
## a steadier beam, and a ring pulse every 3.3 s.
const TRAIL_N: int = 4
const TRAIL_FLOW_MPS: float = 0.8
const PULSE_RATE: float = 1.2   # rad/s of the beam's and trail's breathing
const PULSE_DEPTH: float = 0.07
const RING_PULSE_HZ: float = 0.3
const TRAIL_STEP_M: float = 3.2  # [v10guide] critic 13: fewer, bigger, evenly spaced arrows (was 9 x 1.7 m)
const TRAIL_START_M: float = 2.0
## [v10guide] Critic 13: no trail when the target is this close and on screen (the beam and ring say it).
const TRAIL_HIDE_NEAR_M: float = 6.0
## [v10guide] An arrow stands on whatever is under it up to this high (the pad, a kerb): the
## arrows drawn on the terrain under the start pad were cut by its top into a "zigzag" and a "flat
## triangle" (critic 13, owner's shots 22 and 25).
const TRAIL_CLIMB_M: float = 1.6
const TRAIL_PITCH_DEG: float = 35.0
const NEAR_M: float = 3.0
## [v1guide] The sky beam: tall enough to read from across the yard and over junk heaps.
const BEAM_H: float = 70.0
const BEAM_W: float = 1.6
const RING_R: float = 2.4
## [opening-guide] The beam's arrival: it rises and brightens over this long, eased.
const ARRIVE_BEAM_S: float = 1.4
## [opening-guide] The ground ring (and the trail) start this long after the beam, then fade and
## open out (from RING_FROM of its size) over ARRIVE_RING_S. Reduced motion: they only fade in.
const ARRIVE_RING_DELAY_S: float = 0.8
const ARRIVE_RING_S: float = 1.4
const RING_FROM: float = 0.82
## [opening-guide] A new target this far from where the beam stands: it fades out there (SWAP_OUT_S)
## and rises again at the new place instead of sliding across the yard.
const SWAP_M: float = 6.0
const SWAP_OUT_S: float = 0.3
## [onboard2] Off-screen target: a small arrow on the screen edge, inside this thin band (px) that
## the HUD keeps free (no text, nothing else lives there).
const EDGE_INSET: float = 14.0

const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(0.74, 0.48, 1.0, 1.0);
uniform float alpha = 1.0;
uniform float energy = 1.8;
uniform bool beam = false;
uniform bool disc = false;
uniform float pulse = 0.0;
uniform float rise = 2.0;  // [opening-guide] the beam shows up to this fraction of its height (feathered)
uniform float wave = 1.0;  // [opening-guide] the ring's outward pulse (off while the ring arrives)
void fragment() {
	float a;
	vec3 col = tint.rgb * energy;
	if (beam) {
		float across = 1.0 - abs(UV.x - 0.5) * 2.0;
		float up = 1.0 - UV.y;  // 0 at the top, 1 at the foot
		float soft = pow(across, 2.2) * (0.25 + 0.75 * pow(up, 1.6));
		float core = pow(across, 14.0) * (0.35 + 0.65 * up);
		a = soft * 0.6 + core * 0.9;
		a *= 1.0 - smoothstep(rise - 0.035, rise, 1.0 - UV.y);  // [opening-guide] 1 - UV.y: 0 at the foot
		col = mix(col, vec3(1.0, 0.92, 1.0) * energy, core * 0.6);
	} else if (disc) {
		float r = length(UV - vec2(0.5)) * 2.0;  // 0 centre, 1 edge
		float band = exp(-pow((r - 0.78) / 0.05, 2.0));
		float inner = smoothstep(0.78, 0.0, r) * 0.12;
		float w = exp(-pow((r - pulse) / 0.04, 2.0)) * (1.0 - pulse) * 0.9 * wave;
		a = band + inner + w * step(r, 1.0);
	} else {
		a = COLOR.a;
	}
	ALBEDO = col;
	ALPHA = clamp(a * alpha, 0.0, 1.0);
}
"""

var world: Node
var _target: Variant = null
var _alpha: float = 0.0
var _t: float = 0.0
var _beam: MeshInstance3D
var _ring: MeshInstance3D
var _trail: MultiMeshInstance3D
var _mat_beam: ShaderMaterial
var _mat: ShaderMaterial
var _mat_disc: ShaderMaterial  # [v1guide] the ground ring
var _pos := Vector3.ZERO
var _arrow_layer: CanvasLayer
var arrow: EdgeArrow

static var _shader: Shader
static var _shader_mix: Shader  # [qafix]
var _mat_trail: ShaderMaterial  # [qafix]
var _trail_alpha: float = 1.0  # [v10guide] fades out when the target is close and on screen
## [opening-guide] Seconds since the beam began to come up at its spot (negative: held back, see
## hold_arrival); 0 while hidden, so the next showing arrives fresh.
var _arrive: float = 0.0
var _out: float = 1.0  # [opening-guide] 1, or fading to 0 at the old spot before a swap


func _ready() -> void:
	top_level = true
	add_to_group("guide_3d")  # [v11film] a rewatch of the opening film hides the guide marks
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	# [qafix] QA #36: additive chevrons washed out to a thin white line on pale ground; the trail
	# blends normally so it stays purple everywhere (the beam and ring still glow additively).
	if _shader_mix == null:
		_shader_mix = Shader.new()
		_shader_mix.code = SHADER_CODE.replace("blend_add", "blend_mix")
	_mat_trail = ShaderMaterial.new()
	_mat_trail.shader = _shader_mix
	_mat_trail.set_shader_parameter("energy", 1.0)
	_mat_beam = ShaderMaterial.new()
	_mat_beam.shader = _shader
	_mat_beam.set_shader_parameter("beam", true)
	_beam = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(BEAM_W, BEAM_H)
	q.center_offset = Vector3(0, BEAM_H * 0.5, 0)
	_beam.mesh = q
	_beam.material_override = _mat_beam
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.extra_cull_margin = BEAM_H
	add_child(_beam)
	# [v1guide] A wide flat ring on the ground (a disc drawn as a glowing band + an outward pulse).
	_mat_disc = ShaderMaterial.new()
	_mat_disc.shader = _shader
	_mat_disc.set_shader_parameter("disc", true)
	_mat_disc.set_shader_parameter("energy", 2.2)
	_ring = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(RING_R * 2.0 / 0.78, RING_R * 2.0 / 0.78)
	_ring.mesh = pm
	_ring.material_override = _mat_disc
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ring)
	_trail = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _chevron()
	mm.instance_count = TRAIL_N
	_trail.multimesh = mm
	_trail.material_override = _mat_trail  # [qafix]
	_trail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_trail)
	visible = false
	_arrow_layer = CanvasLayer.new()
	_arrow_layer.layer = 1
	add_child(_arrow_layer)
	arrow = EdgeArrow.new()
	arrow.color = COLOR
	_arrow_layer.add_child(arrow)
	arrow.visible = false


## World position to point at, or null for none.
## [v4world] Owner playtest 3 #55 (the beam went into a building's wall): on the globe the beam
## never stands inside a collider, a building footprint, a lake or a walled-in spot; it moves to
## the nearest open ground (TargetReach.beacon_point). Re-checked every RECHECK_S (colliders and
## footprints stream in as Lumi nears) or when the target moves.
func set_target(p: Variant) -> void:
	if not (p is Vector3) or world == null or not (world.get("field") is SphereField):
		_target = p
		_raw = null
		return
	if _raw is Vector3 and _target is Vector3 and (p as Vector3).distance_to(_raw) < 0.3 and _recheck > 0.0:
		return
	_raw = p
	_recheck = RECHECK_S
	_target = TargetReach.beacon_point(world, p)


const RECHECK_S: float = 2.0
var _raw: Variant = null
var _recheck: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	_recheck -= delta  # [v4world]
	var p: Patch = world.get("patch") as Patch if world else null
	var hud_on: bool = world != null and (world.get("hud") == null or (world.hud as CanvasLayer).visible)
	var modal: bool = world != null and world.has_method("any_modal_open") and bool(world.call("any_modal_open"))
	var has: bool = _target is Vector3 and p != null and hud_on and not modal
	var orb: Variant = world.get("orbit") if world else null  # [v7look] seen from Command height the
	if orb is SliceOrbit and (orb as SliceOrbit).cam != null and (orb as SliceOrbit).cam.view == "command":
		has = false  # beam lies flat as a long white streak across the map
	if has:
		has = OrbitUp.ground_dist(p.global_position, _target as Vector3) > NEAR_M  # [v1guide] along the ground (globe too)
	_alpha = move_toward(_alpha, 1.0 if has else 0.0, delta * (2.0 if has else 3.0))
	visible = _alpha > 0.0
	if not visible or not (_target is Vector3) or p == null:
		arrow.visible = false
		_arrive = minf(_arrive + delta, 0.0)  # [opening-guide] hidden: the next showing arrives fresh
		_out = 1.0
		return
	var goal: Vector3 = _target
	if _arrive <= 0.0 or _pos == Vector3.ZERO or _pos.distance_to(goal) > 30.0:
		_pos = goal  # [opening-guide] not up yet (or far away): it rises where it points
		_out = 1.0
		if _arrive > 0.0:
			_arrive = 0.0
	elif _pos.distance_to(goal) > SWAP_M:  # [opening-guide] a new place: fade out here, rise there
		_out = move_toward(_out, 0.0, delta / SWAP_OUT_S)
		if _out <= 0.0:
			_pos = goal
			_arrive = 0.0
			_out = 1.0
	else:
		_pos = _pos.lerp(goal, clampf(delta * 6.0, 0.0, 1.0))
	_arrive += delta
	var bk: float = beam_in() * _out
	var rk: float = ring_in() * _out
	var pulse: float = 1.0 - PULSE_DEPTH + PULSE_DEPTH * sin(_t * PULSE_RATE)
	_mat.set_shader_parameter("alpha", _alpha * pulse)
	_mat_beam.set_shader_parameter("alpha", _alpha * pulse * bk)
	# the shaft grows up out of the ground: steadily through the first ten metres (the ones on
	# screen from the play camera), then on up into the sky
	var rx: float = clampf(_arrive / ARRIVE_BEAM_S, 0.0, 1.0)
	_mat_beam.set_shader_parameter("rise", 2.0 if rx >= 1.0 or Settings.reduced_motion else (13.0 * rx + (BEAM_H - 13.0) * pow(rx, 6.0)) / BEAM_H + 0.035)
	_mat_disc.set_shader_parameter("alpha", _alpha * rk)
	var ring_t: float = _arrive - ARRIVE_RING_DELAY_S - ARRIVE_RING_S  # the pulse starts once the ring stands
	_mat_disc.set_shader_parameter("wave", clampf(ring_t, 0.0, 1.0))
	_mat_disc.set_shader_parameter("pulse", 0.4 if Settings.reduced_motion else fmod(maxf(ring_t, 0.0) * RING_PULSE_HZ, 1.0))
	_mat_trail.set_shader_parameter("alpha", _alpha * pulse * rk)  # [qafix]
	var up: Vector3 = OrbitUp.up(_pos)  # [v1guide] local up: straight on the round planet
	_beam.global_position = _pos
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam:  # the beam is a camera-facing strip turning about the local up (cylindrical billboard)
		var to: Vector3 = cam.global_position - _pos
		to -= up * to.dot(up)
		if to.length() > 0.01:
			var z: Vector3 = to.normalized()
			_beam.global_basis = Basis(up.cross(z).normalized(), up, z)
	var open: float = 1.0 if Settings.reduced_motion else lerpf(RING_FROM, 1.0, ring_in())  # [opening-guide] opens out
	_ring.global_basis = _up_basis(up).scaled(Vector3.ONE * open)
	_ring.global_position = _pos + up * 0.12
	var near_seen: bool = cam != null and OrbitUp.ground_dist(p.global_position, _pos) < TRAIL_HIDE_NEAR_M \
		and not cam.is_position_behind(_pos) and get_viewport().get_visible_rect().has_point(cam.unproject_position(_pos + up * 1.0))
	_trail_alpha = move_toward(_trail_alpha, 0.0 if near_seen else 1.0, delta * 2.5)
	_update_trail(p, _pos)
	_update_arrow(cam)


## [opening-guide] How far the beam has come up at its spot, 0..1 (eased in and out).
func beam_in() -> float:
	return arrive_curve(_arrive / ARRIVE_BEAM_S)


## [opening-guide] How far the ground ring (and the trail) has come in, 0..1, after the beam.
func ring_in() -> float:
	return arrive_curve((_arrive - ARRIVE_RING_DELAY_S) / ARRIVE_RING_S)


## [opening-guide] The arrivals' soft curve: 0 before, 1 after, eased in and out between.
static func arrive_curve(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## [opening-guide] Holds the marks back for `s` seconds before they come up (the opening film's
## hand-off: first the HUD and the card, then the beam, then the ring). Draws only: the target and
## when it is set are unchanged.
func hold_arrival(s: float) -> void:
	_arrive = minf(_arrive, -s)


## [v1guide] A basis with +Y along `up` (any yaw).
static func _up_basis(up: Vector3) -> Basis:
	var ref: Vector3 = Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT
	var x: Vector3 = ref.cross(up).normalized()
	return Basis(x, up, x.cross(up).normalized()).orthonormalized()


## [onboard2] When the beam is off screen, a small arrow on the screen edge points toward it.
func _update_arrow(cam: Camera3D) -> void:
	if cam == null:
		arrow.visible = false
		return
	var rect: Rect2 = get_viewport().get_visible_rect().grow(-EDGE_INSET)
	var pt: Vector3 = _pos + OrbitUp.up(_pos) * 1.5
	var local: Vector3 = cam.global_transform.affine_inverse() * pt
	if not cam.is_position_behind(pt) and rect.has_point(cam.unproject_position(pt)):
		arrow.visible = false
		return
	var dir := Vector2(local.x, -local.y)
	if local.z > 0.0 and absf(dir.x) < 0.001:  # straight behind: point down (turn around)
		dir = Vector2(0, 1)
	arrow.visible = true
	arrow.place(edge_point(rect, dir), dir.angle(), _alpha * beam_in() * _out)  # [opening-guide]


## Where a ray from the rect's centre along dir leaves the rect.
static func edge_point(rect: Rect2, dir: Vector2) -> Vector2:
	var c: Vector2 = rect.get_center()
	var h: Vector2 = rect.size * 0.5
	if dir.length_squared() < 1e-8:
		return c
	var tx: float = h.x / absf(dir.x) if absf(dir.x) > 1e-6 else INF
	var ty: float = h.y / absf(dir.y) if absf(dir.y) > 1e-6 else INF
	return c + dir * minf(tx, ty)


func _update_trail(lumi: Patch, to: Vector3) -> void:
	var from: Vector3 = lumi.global_position
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state if is_inside_tree() else null
	var mm: MultiMesh = _trail.multimesh
	var up0: Vector3 = OrbitUp.up(from)
	var d: Vector3 = to - from
	d -= up0 * d.dot(up0)  # [v1guide] along the ground (the flat game: the x/z plane)
	var dist: float = d.length()
	var dir: Vector3 = d / maxf(dist, 0.001)
	var flow: float = 0.0 if Settings.reduced_motion else fmod(_t * TRAIL_FLOW_MPS, TRAIL_STEP_M)
	var f: HexField = world.get("field") as HexField
	var sf: SphereField = f as SphereField
	for i: int in TRAIL_N:
		var s: float = TRAIL_START_M + i * TRAIL_STEP_M + flow
		var a: float = 0.0
		if s < dist - 1.0:
			a = clampf((s - TRAIL_START_M) / 1.2, 0.0, 1.0) * clampf(1.0 - float(i) / TRAIL_N, 0.0, 1.0)
			a = minf(a, clampf((dist - 1.0 - s) / 1.5, 0.0, 1.0))
		var pt: Vector3 = from + dir * s
		var xf: Transform3D
		if sf:  # [v1guide] on the globe: on the ground under the point, facing along it
			var n: Vector3 = pt.normalized()
			var g: Vector3 = sf.terrain.ground(n) + n * (0.08 + sf.ground_height(sf.hex_at(pt), pt))
			if space != null and a > 0.0:  # [v10guide] on top of the pad / kerb, not cut by it
				# from above Lumi's own feet too: the yard pad can stand higher over the terrain than CLIMB_M
				var top: float = maxf(g.length() + TRAIL_CLIMB_M, from.length() + 1.0)
				var q := PhysicsRayQueryParameters3D.create(n * top, g - n * 0.05)
				q.exclude = [lumi.get_rid()]
				q.collide_with_areas = false
				var hit: Dictionary = space.intersect_ray(q)
				if not hit.is_empty() and not (hit["collider"] is RigidBody3D or hit["collider"] is CharacterBody3D):
					g = (hit["position"] as Vector3) + n * 0.06
			var fw: Vector3 = (dir - n * dir.dot(n)).normalized()
			if fw.length_squared() < 0.5:  # [journey] target straight above / below: any heading on the ground
				fw = n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.FORWARD).normalized()
			# [v10guide] critic 13: pitched up toward the camera behind Lumi, so the arrow reads from the
			# play camera's low angle instead of lying flat as a thin sliver
			xf = Transform3D(Basis.looking_at(fw, n) * Basis(Vector3.RIGHT, deg_to_rad(TRAIL_PITCH_DEG)), g + n * 0.12)
		else:
			var y: float = 0.06
			if f:
				var lay: CityLayout = f.layout
				y += lay.height_at(pt.x, pt.z) if lay else 0.0
				y += f.ground_height(f.hex_at(pt), pt)
			xf = Transform3D(Basis.looking_at(dir, Vector3.UP), Vector3(pt.x, y, pt.z))
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, Color(1, 1, 1, a * 0.85 * _trail_alpha))


## A flat solid chevron pointing along -Z (Basis.looking_at's forward), 1.1 m wide.
## [v10guide] Critic 13: the thin two-stroke V (two overlapping quads, 0.5 m) read as a zigzag from
## the play camera's low angle; one solid arrowhead (an outer tip and a notch, no overlaps) reads
## as an arrow from 10-15 m.
static func _chevron() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [art1] A slim chevron band (a projected mark, 0.8 m wide, 0.15 m thick), built without overlaps.
	var tip := Vector3(0, 0, -0.36)
	var tip_in := Vector3(0, 0, -0.14)
	var left := Vector3(-0.4, 0, 0.2)
	var left_in := Vector3(-0.28, 0, 0.24)
	var right := Vector3(0.4, 0, 0.2)
	var right_in := Vector3(0.28, 0, 0.24)
	var tris: Array[Vector3] = [tip, left, left_in, tip, left_in, tip_in, tip, tip_in, right_in, tip, right_in, right]
	for v: Vector3 in tris:
		st.set_color(Color.WHITE)
		st.add_vertex(v)
	return st.commit()
