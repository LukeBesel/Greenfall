class_name Waypoint
extends Node3D
## [onboard] "Where do I go?" (playtest 2: "Read a memory shard ... I don't know where to go").
## A soft purple light beam stands on the current objective's target, a thin ring at its foot,
## and a short trail of glowing chevrons runs along the ground from Lumi toward it, flowing
## forward. Hidden near the target, with the HUD, and while there is nothing to point at.
## [guide] One beam at a time, a fade between places, and the trail only while it helps (below).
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

## [fx] docs/ART_DIRECTION.md section 4 and 8: the ONE guide is amber (your next step), thin and
## soft, and fades as Lumi comes near; rings are painted light. It was violet arrows under a white
## additive shaft 70 m tall with a white-hot core (near invisible on a bright sky by day, a hard
## cone across the town at night) and a glowing ring with a pulse running out of it. Now the beam,
## ring and arrows are one amber, drawn over the scene (blend_mix) so they read by day and night:
## a slim shaft with no core that thins out upward and fades within BEAM_FADE_FAR_M of Lumi, and a
## thin flat ring with a faint slow pulse.
const COLOR := FxPalette.GUIDE  # one constant for beam, ring and arrows (art/fx_palette.gd)
const BEAM_FADE_NEAR_M: float = 8.0
const BEAM_FADE_FAR_M: float = 30.0
const BEAM_NEAR_ALPHA: float = 0.15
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
const BEAM_H: float = 45.0  # [fx] findable from across the town over the roofs (tests/test_v1guide_guidance.gd wants 40 or more); was 70
const BEAM_W: float = 1.3   # [fx] the soft falloff takes most of it (1.6 with a hard core)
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
## [onboard2] Off-screen target: an arrow on the screen edge, its centre this far (design px) inside.
## [guide] 14 px held an 18 px arrow; the arrow is 40 px long now (ui/edge_arrow.gd) and must stay whole on screen.
const EDGE_INSET: float = 30.0

const SHADER_CODE: String = """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0, 0.7, 0.26, 1.0);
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
		// a soft shaft with a denser middle, strongest at the foot: it must read on a bright sky
		a = (pow(across, 2.0) * 0.5 + pow(across, 7.0) * 0.5) * (0.55 + 0.45 * pow(up, 0.9)) * 0.95;
		a *= 1.0 - smoothstep(rise - 0.035, rise, 1.0 - UV.y);  // [opening-guide] 1 - UV.y: 0 at the foot
	} else if (disc) {
		float r = length(UV - vec2(0.5)) * 2.0;  // 0 centre, 1 edge
		float band = exp(-pow((r - 0.78) / 0.028, 2.0)) * 0.8;
		float w = exp(-pow((r - pulse) / 0.03, 2.0)) * (1.0 - pulse) * 0.3 * wave;
		a = band + w * step(r, 0.78);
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

## [guide] One guide at a time (docs/ART_DIRECTION.md section 4: "a second beam is a fault"). Every
## Waypoint in the tree is listed here; the card's own (the child of Objectives) is the lead, any
## other (a far base's landmark beam) waits while the lead has a place to show.
static var _all: Array[Waypoint] = []
## [guide] The trail is for finding a new place, not a leash: it runs for TRAIL_SHOW_S after the beam
## comes up at a place it has not stood on in the last TRAIL_KNOWN_S (the bin for the tenth bale needs
## no arrows), and again when Lumi has stood still for TRAIL_STILL_S (he may be looking for the way).
## The rest of the time only the beam, its ring and the edge arrow show: a player who wanders off is
## not followed by arrows running from his feet. (Before: the trail ran all the time, wherever he went.)
const TRAIL_SHOW_S: float = 12.0
const TRAIL_STILL_S: float = 5.0
const TRAIL_KNOWN_S: float = 300.0
const TRAIL_STILL_MPS: float = 0.3
var _trail_t: float = 0.0
var _still_t: float = 0.0
var _lumi_last := Vector3.ZERO
var _known: Array = []  # [place, the clock (_t) when the beam last stood there]


## [guide] Called when the beam comes up at `place`: arrows only if it is new to the player.
func _trail_for(place: Vector3) -> void:
	var fresh: bool = true
	for i: int in range(_known.size() - 1, -1, -1):
		var k: Array = _known[i]
		if _t - float(k[1]) > TRAIL_KNOWN_S:
			_known.remove_at(i)
		elif (k[0] as Vector3).distance_to(place) < MOVE_SAME_M * 4.0:
			fresh = false
			k[1] = _t
	if fresh:
		_known.append([place, _t])
		_trail_t = TRAIL_SHOW_S


## [guide] Counts the trail's time down and Lumi's standing time up; true while the trail should draw.
func _trail_wanted(lumi_at: Vector3, delta: float) -> bool:
	var speed: float = lumi_at.distance_to(_lumi_last) / maxf(delta, 0.0001)
	_lumi_last = lumi_at
	_still_t = _still_t + delta if speed < TRAIL_STILL_MPS else 0.0
	if _still_t >= TRAIL_STILL_S:
		_trail_t = TRAIL_SHOW_S
	_trail_t = maxf(0.0, _trail_t - delta)
	return _trail_t > 0.0


## [guide] The place the beam draws at (see _settle). It leaves a place only when that place has not
## been asked for during MOVE_HOLD_S (the beam jumped bin, hex, bin inside two seconds), and it moves
## by fading out where it stands and in at the new place: it slid across the yard as a streak when
## the two were under 30 m apart and popped at full strength when they were not.
## 0.3 s hold + 0.2 s fade-out: with the card's 0.25 s refresh the beam has left an old place within
## 0.75 s (tools/beam_audit.gd judges 0.9 s after a change; 0.6 + 0.33 s was too slow for it).
const MOVE_HOLD_S: float = 0.3
const FADE_OUT_PER_S: float = 5.0
const MOVE_SAME_M: float = 1.5
var _shown: Variant = null
var _lost_t: float = 0.0  # how long the shown place has not been asked for
var _lead_cache: int = -1  # 1 the card's beam, 0 another


func _enter_tree() -> void:
	if not _all.has(self):
		_all.append(self)


func _exit_tree() -> void:
	_all.erase(self)


## [guide] The card's beam (Objectives owns it); any other Waypoint yields to it.
func is_lead() -> bool:
	if _lead_cache < 0:
		_lead_cache = 1 if get_parent() is Objectives else 0
	return _lead_cache == 1


## [guide] True while this beam has a place it wants to draw at (shown or about to be).
func wants() -> bool:
	return _target is Vector3


## [guide] True while another Waypoint goes first: the lead's whenever it has a place; among the
## others, the one that came into the tree first.
func yields() -> bool:
	for w: Waypoint in _all:
		if w == self or not is_instance_valid(w) or not w.is_inside_tree() or not w.wants():
			continue
		if w.is_lead() and not is_lead():
			return true
		if w.is_lead() == is_lead() and _all.find(w) < _all.find(self):
			return true
	return false


## [guide] How strongly the beam draws now, 0..1 (tools/clarity_log.gd counts the guides on screen).
func shown_alpha() -> float:
	return _alpha if visible else 0.0


## [guide] True while the trail's arrows draw (the clarity log prints "beam + trail").
func trail_shown() -> bool:
	return shown_alpha() > 0.0 and _trail_alpha > 0.2


## [guide] Where the beam draws now, or null.
func shown_pos() -> Variant:
	return _shown if shown_alpha() > 0.0 else null


## [guide] The beam's inner state in one line (the clarity log prints it with a fault).
func state_text() -> String:
	var p: Patch = world.get("patch") as Patch if world else null
	var d: float = OrbitUp.ground_dist(p.global_position, _target as Vector3) if p and _target is Vector3 else -1.0
	return "alpha %.2f, shown %s (not asked for %.1f s), asked %s, raw %s, Lumi %.0f m from the asked spot%s" % [_alpha, _pt(_shown), _lost_t, _pt(_target), _pt(_raw), d,
		", waiting for another beam" if yields() else ""]


static func _pt(v: Variant) -> String:
	return "(%.0f, %.0f, %.0f)" % [(v as Vector3).x, (v as Vector3).y, (v as Vector3).z] if v is Vector3 else "none"


## [guide] Every Waypoint drawing now (alpha over `over`).
static func showing(over: float = 0.2) -> Array[Waypoint]:
	var out: Array[Waypoint] = []
	for w: Waypoint in _all:
		if is_instance_valid(w) and w.is_inside_tree() and w.shown_alpha() > over:
			out.append(w)
	return out


## [guide] Steps the shown place toward the asked one. Returns true while the beam should draw at
## `_shown`. A first place is taken at once. After that the beam stays where it stands as long as
## that place is asked for at least once every MOVE_HOLD_S (the step's place flickers: a cleaning
## step's hex beam comes and goes with the camera, a bale flips it to the bin and back); when it
## has not been asked for that long the beam fades out, and then comes up wherever is asked now.
func _settle(delta: float) -> bool:
	var want: Variant = _target
	if _same_place(want, _shown):
		_lost_t = 0.0
		if want is Vector3:
			_shown = want  # small moves (the open-ground spot re-checked) follow at once
		return _shown is Vector3
	_lost_t += delta
	if _shown == null:
		_adopt(want)
		return true
	if _lost_t < MOVE_HOLD_S:
		return true
	if _alpha <= 0.0:
		_adopt(want)
		return _shown is Vector3
	return false


func _adopt(place: Variant) -> void:
	_shown = place
	_lost_t = 0.0
	_pos = Vector3.ZERO
	if place is Vector3:
		_trail_for(place)


static func _same_place(a: Variant, b: Variant) -> bool:
	if a is Vector3 and b is Vector3:
		return (a as Vector3).distance_to(b) < MOVE_SAME_M
	return a == null and b == null


func _ready() -> void:
	top_level = true
	add_to_group("guide_3d")  # [v11film] a rewatch of the opening film hides the guide marks
	if _shader == null:
		_shader = ShaderWarmup.shared_shader(SHADER_CODE)  # [stutter] one compile, warmed at load
	_mat = ShaderMaterial.new()
	_mat.shader = _shader
	# [qafix] QA #36: additive chevrons washed out to a thin white line on pale ground; the trail
	# blends normally so it stays purple everywhere (the beam and ring still glow additively).
	if _shader_mix == null:
		_shader_mix = ShaderWarmup.shared_shader(SHADER_CODE.replace("blend_add", "blend_mix"))
	_mat_trail = ShaderMaterial.new()
	_mat_trail.shader = _shader_mix
	_mat_trail.set_shader_parameter("energy", 1.0)
	_mat_beam = ShaderMaterial.new()
	_mat_beam.shader = _shader_mix  # [fx] drawn over the scene: an additive shaft vanished on a bright sky
	_mat_beam.set_shader_parameter("energy", 1.0)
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
	_mat_disc.shader = _shader_mix  # [fx] a painted ring, not a glow
	_mat_disc.set_shader_parameter("disc", true)
	_mat_disc.set_shader_parameter("energy", 1.0)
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
	for m: ShaderMaterial in [_mat, _mat_trail, _mat_beam, _mat_disc]:
		m.set_shader_parameter("tint", COLOR)  # [fx] one colour for the whole guide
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


## [clarity] The calm nudge (story/objectives.gd): the ring swells once, slowly, and settles.
const PULSE_S: float = 1.6
var _pulse_t: float = 0.0
var pulses: int = 0


func pulse() -> void:
	_pulse_t = PULSE_S
	_trail_t = TRAIL_SHOW_S  # [guide] the nudge is for a player who has not moved on: the resting trail shows the way again
	pulses += 1


const RECHECK_S: float = 2.0
var _raw: Variant = null
var _recheck: float = 0.0


func _process(delta: float) -> void:
	_t += delta
	_recheck -= delta  # [v4world]
	var p: Patch = world.get("patch") as Patch if world else null
	var hud_on: bool = world != null and (world.get("hud") == null or (world.hud as CanvasLayer).visible)
	var modal: bool = world != null and world.has_method("any_modal_open") and bool(world.call("any_modal_open"))
	# The guide is off (a flight, the rocket's list, a finale, the end card, the credits): the beam
	# asks this itself, because the credits pause the game and the Objectives that would clear its
	# target stand still, while this beam runs on (PROCESS_MODE_ALWAYS): it drew through the credits
	# after the ending film (beam audit, 'ending credits: beams 1').
	var ob: Variant = world.get("objectives") if world != null else null
	var off: bool = ob is Objectives and (ob as Objectives).guide_off()
	var has: bool = _settle(delta) and p != null and hud_on and not modal and not yields() and not off
	var orb: Variant = world.get("orbit") if world else null  # [v7look] seen from Command height the
	if orb is SliceOrbit and (orb as SliceOrbit).cam != null and (orb as SliceOrbit).cam.view == "command":
		has = false  # beam lies flat as a long white streak across the map
	if has:
		has = OrbitUp.ground_dist(p.global_position, _shown as Vector3) > NEAR_M  # [v1guide] along the ground (globe too)
	_alpha = move_toward(_alpha, 1.0 if has else 0.0, delta * (2.0 if has else FADE_OUT_PER_S))
	visible = _alpha > 0.0
	if not visible or not (_shown is Vector3) or p == null:
		arrow.visible = false
		_arrive = minf(_arrive + delta, 0.0)  # [opening-guide] hidden: the next showing arrives fresh
		_out = 1.0
		return
	var goal: Vector3 = _shown
	# [guide] within MOVE_SAME_M the beam follows its spot; a new place is reached by a fade (_settle), never a slide
	if _arrive <= 0.0 or _pos == Vector3.ZERO or _pos.distance_to(goal) > MOVE_SAME_M * 2.0:
		if _arrive > 0.0 and _pos != Vector3.ZERO and _pos.distance_to(goal) > SWAP_M:
			_arrive = 0.0  # [opening-guide] a new place: the beam rises there again
		_pos = goal
	else:
		_pos = _pos.lerp(goal, clampf(delta * 6.0, 0.0, 1.0))
	_out = 1.0  # [guide] _settle fades between places
	_arrive += delta
	var bk: float = beam_in() * _out
	var rk: float = ring_in() * _out
	var pulse: float = 1.0 - PULSE_DEPTH + PULSE_DEPTH * sin(_t * PULSE_RATE)
	_pulse_t = maxf(0.0, _pulse_t - delta)
	var swell: float = 0.0 if Settings.reduced_motion else sin(PI * (1.0 - _pulse_t / PULSE_S)) * float(_pulse_t > 0.0)
	_ring.scale = Vector3.ONE * (1.0 + 0.5 * swell)
	pulse = lerpf(pulse, 1.0, swell)
	_mat.set_shader_parameter("alpha", _alpha * pulse)
	var lumi_m: float = OrbitUp.ground_dist(p.global_position, _pos)
	_mat_beam.set_shader_parameter("alpha", _alpha * pulse * bk * lerpf(BEAM_NEAR_ALPHA, 1.0, smoothstep(BEAM_FADE_NEAR_M, BEAM_FADE_FAR_M, lumi_m)))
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
	var trail_on: bool = _trail_wanted(p.global_position, delta) and not near_seen
	_trail_alpha = move_toward(_trail_alpha, 1.0 if trail_on else 0.0, delta * (2.5 if not trail_on else 1.2))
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
	if not trail_has_way(dist):
		# [guide] Lumi stands on the place (or straight under / over it): there is no way to draw, and
		# a zero direction made Basis.looking_at fail ("target vector can't be zero", 35 times in a travel walk).
		for i: int in TRAIL_N:
			mm.set_instance_color(i, Color(1, 1, 1, 0.0))
		return
	var dir: Vector3 = d / dist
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
			var fw: Vector3 = dir - n * dir.dot(n)
			fw = fw.normalized() if fw.length_squared() > 1e-8 else SphereGrid.frame(n).z  # dir straight up / down here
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


## [guide] False when the trail's start and end are the same spot along the ground: no chevron can
## show under TRAIL_START_M + 1 m anyway.
static func trail_has_way(ground_dist_m: float) -> bool:
	return ground_dist_m >= TRAIL_START_M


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
