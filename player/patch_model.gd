class_name PatchModel
extends Node3D
## The player's robot, Lumi (LM-1): the ark's seed-keeper bot, fallen back to Verdance.
## Matches the owner's Aurora portrait and turnaround (rebuilt Nov 2026, art/models/aurora/build_aurora.py):
## a wide rounded-rectangle head (about 56% of his height) with a thick off-white shell, one curved
## glossy black visor across nearly the whole front with two oversized cyan C-ring eyes (a ring with a
## gap to the upper right and one dot in the gap), round side
## modules with a thin cyan ring lens and a mechanical hub, a short swept-back fin with an amber edge,
## a compact torso tucked under the head with a raised recycling plate and orange latches, short
## chunky arms with curved claws (the right one projects the pickup lasers), and a compact rounded
## underside with one recessed hover ring. Worn, dusty paint. Colorways are unlockable designs ("aurora" is
## the default look). Faces -Z. Base (hover ring) near y=0.

# Unlockable designs (owner's concept sheet; gameplay side in systems/designs.gd + data/designs.json).
# paint / trim / accent: hero_paint colours; glow: eyes, ear rings, hover ring, chest light and
# pickup lasers; lamp: the small accent lights (cheeks, chest tabs); coverage/grime: wear; moss and
# stripes: hero_paint extras; acc: add-ons from designs.glb (+ "antenna" from aurora.glb) and
# procedural extras (holo, butterfly, case); icon: chest screen icon; happy: resting smile (0..1).
# l10n:begin
const VARIANTS: Dictionary = {
	"aurora": {"name": "Aurora", "paint": Color(0.78, 0.71, 0.655), "trim": Color(0.412, 0.435, 0.471), "glow": Color(0.25, 0.886, 0.94), "accent": Color(0.945, 0.42, 0.012), "lamp": Color(0.973, 0.686, 0.035), "paddle": Color(0.9, 0.6, 0.13), "icon": "recycle", "grime": 0.75, "acc": ["antenna"]},
	"bolt": {"name": "Bolt", "paint": Color(0.95, 0.7, 0.1), "trim": Color(0.32, 0.29, 0.24), "glow": Color(1.0, 0.68, 0.18), "accent": Color(0.95, 0.72, 0.12), "lamp": Color(1.0, 0.6, 0.12), "icon": "recycle", "coverage": 0.8, "grime": 0.85, "stripes": 1.0, "acc": ["antenna", "acc_pad_r", "acc_pad_l", "gear"]},
	"sprout": {"name": "Sprout", "paint": Color(0.47, 0.53, 0.23), "trim": Color(0.33, 0.35, 0.22), "glow": Color(0.52, 1.0, 0.36), "accent": Color(0.86, 0.62, 0.22), "lamp": Color(0.6, 1.0, 0.35), "icon": "leaf", "grime": 0.7, "moss": 0.6, "acc": ["acc_sprout"]},
	"pixel": {"name": "Pixel", "paint": Color(0.8, 0.15, 0.14), "trim": Color(0.6, 0.12, 0.12), "glow": Color(1.0, 0.33, 0.5), "accent": Color(0.93, 0.91, 0.88), "lamp": Color(1.0, 0.4, 0.55), "icon": "recycle", "happy": 1.0, "acc": ["acc_pixel", "butterfly"]},
	"nova": {"name": "Nova", "paint": Color(0.25, 0.245, 0.28), "trim": Color(0.16, 0.15, 0.19), "glow": Color(0.7, 0.4, 1.0), "accent": Color(0.4, 0.38, 0.45), "lamp": Color(0.72, 0.42, 1.0), "icon": "recycle", "metal": 0.35, "acc": ["acc_catears", "holo"]},
	"patch": {"name": "Patch", "paint": Color(0.92, 0.9, 0.86), "trim": Color(0.35, 0.36, 0.38), "glow": Color(1.0, 0.7, 0.26), "accent": Color(1.0, 0.48, 0.12), "lamp": Color(1.0, 0.55, 0.15), "icon": "cross", "acc": ["antenna", "acc_toolbox", "case"]},
}
# l10n:end

var variant: String = "aurora"

# Interface used by Patch, the camera and baling.
var chest_point := Vector3(0, 0.43, -0.22)
var back_hatch_point := Vector3(0, 0.42, 0.2)
var vent_points: Array[Vector3] = [Vector3(-0.11, 0.935, 0.33), Vector3(0.11, 0.935, 0.33)]  # head's back vent band
var stack_point := Vector3(0, 1.3, 0.3)
var lens_point := Vector3(0, 0.9, -0.36)
## [hero] Attachment anchors for head pieces, chest icons, held items and back gear (character
## builder). Positions in the model's float space (head_top in the head's space); see get_anchor().
const ANCHORS := {"head_top": Vector3(0, 0.66, 0.0), "chest_plate": Vector3(0, 0.435, -0.216), "hand_r": Vector3(0, 0, -0.13), "hand_l": Vector3(0, 0, -0.13), "back": Vector3(0, 0.435, 0.19)}
## Eye shapes for bot_face.gdshader's eye_shape (VARIANTS may set "eyes"; set_eye_shape() at runtime).
const EYE_SHAPES := ["crescent", "round", "happy", "bar", "heart"]
var _anchors: Dictionary = {}
## [hero] Beacon: a small red lamp on the rear of the fin mount (head space), parented to
## the head so it follows hover bob, lean, head turn/tilt and every pose (owner: "the blinking red
## dot sometimes comes off the player's head" when it lived on Patch at a fixed height).
const BEACON_LOCAL := Vector3(0, 0.673, 0.155)  # on the fin mount, behind the stalk (build_aurora.py prints it)
var _beacon: MeshInstance3D
var _beacon_mat: StandardMaterial3D
var _beacon_light: OmniLight3D
var _beacon_amt: float = 0.0
var sleeping: bool = false
var _iris_now: float = 0.5

var _root: Node3D
var _float: Node3D
var _head: Node3D
var _face_mat: ShaderMaterial
var _ring_mat: StandardMaterial3D
var _plume: MeshInstance3D
var _plume_mat: ShaderMaterial
var _arm_l: Node3D
var _arm_r: Node3D
var _claws: Array[Node3D] = []
var _beam: MeshInstance3D
var _beam_mat: ShaderMaterial
var _beam_big: bool = false
## World position the tractor beam locks onto (null = no beam).
var _beam_target: Variant = null
var _beam_amt: float = 0.0
var _spark_t: float = 0.0
var _fill_bar: MeshInstance3D
## With shapes beside colours: two ticks where the Perfect band starts, and a tall bar when overfull.
var _band_ticks: Array[MeshInstance3D] = []
var _over_tick: MeshInstance3D
var _icon: Label3D
var _icon_color := Color.WHITE
## Pickup feedback: hopper pop (fill bar + chest icon) and a quick eye flash.
var _hopper_pulse: float = 0.0
var _pickup_glow: float = 0.0
var _eye_flash: float = 0.0
# The seed tray song. A little lift of the shell, never the pilot or camera.
const SEED_SONG := [1.0, 1.25, 1.5]
var _song_time := -1.0
var _song_note := -1
var _song_answer := true
var _hatch: Node3D
var _hatch_screen: ShaderMaterial
var _vent: ShaderMaterial
var _hatch_open := 0.0
var _fill_band := Vector2(0.9, 1.0)

var _t: float = 0.0
var _scoop_t: float = 0.0
var _scoop_amt: float = 0.0
var _shudder: float = 0.0
var _press: float = 0.0
var _happy: float = 0.5
var _happy_target: float = 0.5
## [v10ui] set_happy() at or above this shows the ^ ^ arcs; below it the round eyes.
const HAPPY_ARCS_FROM: float = 0.75
var _face_happy: float = 0.0
var _look := Vector2.ZERO
var _look_target := Vector2.ZERO
var _head_yaw: float = 0.0
var _head_yaw_target: float = 0.0
var _focus_pitch: float = 0.0
var _drive: float = 0.0
var _blink_timer: float = 2.5
var _blink: float = 0.0
## Blink phase time (s): < 0 idle (or the gap before a double blink), 0..BLINK_LEN blinking.
var _blink_t: float = -1.0
var _blink_double: bool = false
var _sleep_amt: float = 0.0
var _sleep_seen: bool = false
## [hero v2] Idle arm pose: x = shoulder pitch (up/forward), z = outward (right arm; mirrored on
## the left), y = elbow bend.
## [hero v2] Character-builder slots: each swappable characteristic is its own part (or part pair)
## in aurora.glb. A variant / builder save overrides any slot by naming another part with the same
## pivot conventions; eyes ("eyes" -> EYE_SHAPES), colours (the colour keys below) and toppers
## ("acc", head_top / beacon anchors) are already independent of the shapes.
## [art2] On the ears part (the side modules) the dark housings and rings take the Locker's "side"
## colour (_mats["side"]); their lens, ring light and steel fins stay as modelled.
const SIDE_REMAP := {"dark": "side", "trim": "side"}
## Add-ons in designs.glb were modelled for an earlier, lower and wider head and a wider torso (not
## rebuilt, see docs/archive/HANDOVER_AURORA.md): offsets and scales that seat them on the current shapes.
## [art2] Re-fitted to the concept-proportioned head (narrower, ears higher) and the slimmer torso.
const ACC_FIT := {
	"acc_catears": {"pos": Vector3(0, 0.155, 0), "scale": Vector3(0.85, 1, 1)},
	"acc_sprout": {"pos": Vector3(0, 0.17, 0)},
	"acc_pixel": {"pos": Vector3(0, 0.145, 0), "scale": Vector3(0.85, 1, 1)},
	"acc_pixel_hearts": {"pos": Vector3(0, 0.105, -0.025), "scale": Vector3(0.84, 1, 1)},
	"acc_toolbox": {"pos": Vector3(-0.015, 0, 0)},
}
const SLOT_DEFAULTS := {"head": "head", "visor": "visor", "ears": "ears", "finger": "finger", "finger_tip": "finger_tip"}
## Per-part colours a variant may override (defaults are Aurora's, sampled from the concept).
const COLOR_DEFAULTS := {"dark": Color(0.114, 0.125, 0.141), "fin": Color(0.12, 0.3, 0.35), "claw": Color(0.6, 0.58, 0.555), "cable": Color(0.06, 0.062, 0.068)}
const ARM_REST := Vector3(-0.15, -0.6, 0.38)  # [a1] hanging at his sides, a little out (the sheet's front view)
## [hero v2] The concept's arms and claws are chunkier than the modelled ones: scale the whole arm
## from the shoulder socket, and the claws again on top (fingers spread a little wider).
const ARM_SCALE := 0.9
const CLAW_SCALE := 1.2
const BLINK_CLOSE := 0.07
const BLINK_HOLD := 0.04
const BLINK_OPEN := 0.11
const BLINK_LEN := BLINK_CLOSE + BLINK_HOLD + BLINK_OPEN
var _flash: float = 0.0
var _lean := Vector2.ZERO
var _dip: float = 0.0
## [v11jump] Squash and stretch of the whole body on a spring: + = taller and slimmer (rising),
## - = flatter and wider (the crouch before a hop, the landing). air = he is in a hop.
var _sq: float = 0.0
var _sq_v: float = 0.0
var _sq_to: float = 0.0
var _crouch_t: float = 0.0
var air: bool = false
## [v6feel] Carrying bales: both arms up under the load (set by Patch).
var carrying: bool = false
var _carry: float = 0.0
var _catch_load: float = 0.0
var _unload_age := 1.0
var _unload_weight := 0.0
var _unload := 0.0
var _thrust: float = 0.0
var _motor: SphereMotor
## Holding up the survey hologram (right claw raised, palm up).
var holding: bool = false
var _hold: float = 0.0
var _pet_t: float = 0.0  # [fauna2] petting an animal: claw reach + head tilt
var _pet_dur: float = 0.0
## Bloom Core glow: multiplies the eyes, thruster ring and cyan trim (low battery < 1, charged > 1).
var core_glow: float = 1.0
const EYE_MIN_ENERGY: float = 2.8  # [v2feel]
## [art2] Light strips, ear rings and the hover unit glow in saturated colour: an emission much
## above 1 clips to white on screen (the concept's cyan is (64,226,240) to (155,235,246)).
const GLOW_E: float = 1.0
const GLOW_SOFT_E: float = 0.95
const RING_E: float = 1.1


## Set before adding to the tree to build a given design (previews) instead of the worn one.
var preview_variant: String = ""


static func glow_of(id: String) -> Color:
	return (VARIANTS.get(id, VARIANTS["aurora"]) as Dictionary)["glow"]


func _ready() -> void:
	variant = preview_variant if preview_variant != "" else str(GameState.flags.get("patch_skin", "aurora"))
	if not VARIANTS.has(variant):
		variant = "aurora"
	_build()
	EventBus.ui_modal_changed.connect(_refresh_press_mode)
	Settings.changed.connect(_on_look_settings)
	if DevHooks.has("beam-demo"):
		beam_at(Vector3(0.45, 0.25, -0.9))


## Switch colorway (cosmetic unlocks).
func set_variant(v: String) -> void:
	if not VARIANTS.has(v):
		return
	variant = v
	for c: Node in get_children():
		c.free()
	_claws.clear()
	_dance_props = null
	_idle_t = 0.0
	_prop_amt = 0.0
	_build()


const MODEL_PATH := "res://art/models/aurora/aurora.glb"
## Design add-ons (same build script): shoulder pads, sprout, cat ears, toolbox, case, gear, ...
const DESIGNS_PATH := "res://art/models/aurora/designs.glb"
const HERO_PAINT := preload("res://art/shaders/hero_paint.gdshader")
## [hero v2] Baked per-pixel AO / edge / cavity atlas for aurora.glb (tools/hero/bake_masks.py).
const MASK_PATH := "res://art/models/aurora/aurora_masks.png"
var _acc_mats: Dictionary = {}
## Visual layer bit the hero's meshes also sit on, so his own key light only lights him.
const HERO_LAYER := 2
## Meshes and pivots baked from art/models/aurora (built by build_aurora.py in Blender).
static var _parts: Dictionary = {}
var _mats: Dictionary = {}
var _paint_mats: Array[ShaderMaterial] = []


static func _load_parts() -> void:
	if not _parts.is_empty():
		return
	for path: String in [MODEL_PATH, DESIGNS_PATH]:
		var scene: PackedScene = load(path)
		if scene == null:
			continue
		var inst: Node = scene.instantiate()
		for n: Node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n
			_parts[str(mi.name)] = {"mesh": mi.mesh, "pos": mi.position}
		inst.free()
	# Pixel's add-on is one mesh (crown fins + heart lenses over the ear hubs). The v2 head moved the
	# crown and the ear hubs by different amounts, so the hearts become their own part (ACC_FIT).
	if _parts.has("acc_pixel") and not _parts.has("acc_pixel_hearts"):
		var whole: Mesh = _parts["acc_pixel"]["mesh"]
		_parts["acc_pixel_hearts"] = {"mesh": _surfaces_of(whole, ["glow"], true), "pos": _parts["acc_pixel"]["pos"]}
		_parts["acc_pixel"] = {"mesh": _surfaces_of(whole, ["glow"], false), "pos": _parts["acc_pixel"]["pos"]}


## A copy of `mesh` with only the surfaces whose material name is (keep) / is not in `names`.
static func _surfaces_of(mesh: Mesh, names: Array, keep: bool) -> ArrayMesh:
	var out := ArrayMesh.new()
	for i: int in mesh.get_surface_count():
		var src: Material = mesh.surface_get_material(i)
		if names.has(src.resource_name if src else "") != keep:
			continue
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, mesh.surface_get_arrays(i))
		out.surface_set_material(out.get_surface_count() - 1, src)
	return out


static func _pivot(part: String) -> Vector3:
	_load_parts()
	return _parts[part]["pos"]


## [hero v2] The part filling a character-builder slot (variant override, else Aurora's).
static func _slot(v: Dictionary, slot: String) -> String:
	var p: String = str(v.get(slot, SLOT_DEFAULTS[slot]))
	return p if _parts.is_empty() or _parts.has(p) else str(SLOT_DEFAULTS[slot])


## [a1] Shell colours on the planet stay under saturation 0.45 (docs/ART_DIRECTION.md 2; review 2,
## A1.4: Pixel's red and Sprout's green were the most saturated things in a frame). The Locker's
## swatch is the paint's name; what is on him is that paint after years outside. Lights are not muted.
const SHELL_SAT_MAX: float = 0.45
static func shell_color(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(c.s, SHELL_SAT_MAX), c.v, c.a) if c.s > SHELL_SAT_MAX else c


static func _col(v: Dictionary, key: String) -> Color:
	return v.get(key, COLOR_DEFAULTS[key])


func _paint(c: Color, seed_: float, coverage: float = 0.88, metal: float = 0.0, rough: float = 0.42, coat: float = 0.0) -> ShaderMaterial:
	var m: ShaderMaterial = Mats.worn_paint(c, coverage, 0.25, seed_, 0.5)
	m.set_shader_parameter("clearcoat", coat)
	m.shader = HERO_PAINT
	m.set_shader_parameter("paint_roughness", rough)
	m.set_shader_parameter("paint_metallic", metal)
	m.set_shader_parameter("dust", 0.45)
	m.set_shader_parameter("metallic_bare", 0.25)  # [hero v2] chips read matte brown, not mirror-dark
	m.set_shader_parameter("rim_strength", 0.11)  # [hero v2] the concept's warm/cyan edge glints
	m.set_shader_parameter("grime", 0.6)
	m.set_shader_parameter("fade", 0.15 if c.s < 0.5 else 0.0)
	_paint_mats.append(m)
	return m


## [art2] A light surface that keeps its COLOUR on screen: no diffuse (scene light on a pale lamp
## washes it out; metallic also keeps that true when the Locker recolours the albedo) and a
## saturated emission near 1 (far above 1 clips to white).
static func _lamp(c: Color, energy: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var sat: Color = Color.from_hsv(c.h, minf(c.s * 1.15 + 0.08, 1.0), c.v)
	m.albedo_color = Color(sat.r * 0.2, sat.g * 0.2, sat.b * 0.2)
	m.metallic = 1.0
	m.roughness = 0.55
	m.emission_enabled = true
	m.emission = sat
	m.emission_energy_multiplier = energy
	return m


## [a1] Parts that cast no shadow (draw budget: 64 shadow casters): everything under 8 cm, lights,
## and flat or inner pieces whose shadow falls inside the body's own (the hatch, the visor glass).
const NO_SHADOW: Array[String] = ["finger", "finger_tip", "icon_recycle", "acc_icon_leaf", "acc_icon_cross", "hatch", "thruster", "visor"]
## Instance a baked part (mesh vertices are relative to its pivot) with per-surface materials.
## `remap` swaps material keys for this instance (the ears' housings use the Locker's "side").
func _part(parent: Node3D, part: String, pos: Vector3 = Vector3.ZERO, remap: Dictionary = {}) -> MeshInstance3D:
	_load_parts()
	var mi := MeshInstance3D.new()
	mi.mesh = _parts[part]["mesh"]
	mi.position = pos
	mi.layers = 1 | HERO_LAYER
	if part in NO_SHADOW:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i: int in mi.mesh.get_surface_count():
		var src: Material = mi.mesh.surface_get_material(i)
		var key: String = src.resource_name if src else ""
		key = str(remap.get(key, key))
		if _mats.has(key):
			var mat: Material = _mats[key]
			# Add-ons (designs.glb, "acc_*") have their own UVs: no hero mask atlas on them.
			if part.begins_with("acc_") and mat is ShaderMaterial and float((mat as ShaderMaterial).get_shader_parameter("use_mask")) > 0.5:
				if not _acc_mats.has(key):
					var c: ShaderMaterial = (mat as ShaderMaterial).duplicate()
					c.set_shader_parameter("use_mask", 0.0)
					_acc_mats[key] = c
				mat = _acc_mats[key]
			mi.set_surface_override_material(i, mat)
	parent.add_child(mi)
	return mi


func _mi(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	m.rotation_degrees = rot
	m.scale = scl
	m.layers = 1 | HERO_LAYER
	parent.add_child(m)
	return m


## Point the paint rim light away from the scene's sun (once the scene is up).
func _find_sun() -> void:
	if not is_inside_tree():
		return
	for n: Node in get_tree().root.find_children("*", "DirectionalLight3D", true, false):
		var sun: DirectionalLight3D = n
		if sun.visible:
			var to_sun: Vector3 = sun.global_transform.basis.z.normalized()
			for m: ShaderMaterial in _paint_mats:
				m.set_shader_parameter("sun_dir", to_sun)
			return


func _build() -> void:
	var v: Dictionary = LumiStyle.variant_for(self, VARIANTS[variant])  # [style] Character Builder look (systems/lumi_style.gd)
	var glow: Color = v["glow"]
	var accent_c: Color = v["accent"]
	_paint_mats.clear()
	_ring_mat = _lamp(glow, RING_E)
	var screen := Mats.glass(Color(0.02, 0.03, 0.04, 1.0), 0.08)
	_hatch_screen = ShaderMaterial.new()
	_hatch_screen.shader = preload("res://player/lumi_hatch.gdshader")
	var cover: float = float(v.get("coverage", 0.9))
	var lamp_c: Color = v.get("lamp", accent_c)
	_vent = ShaderMaterial.new()
	_vent.shader = preload("res://player/lumi_vent.gdshader")
	_vent.set_shader_parameter("lamp", lamp_c)
	_mats = {
		# [a1] Satin, not glazed: a thin worn lacquer (0.3) over paint with a soft highlight (the
		# concept's shell has broad dull highlights; the old 0.75 coat read as porcelain).
		"paint": _paint(shell_color(v["paint"] as Color), 3.0, cover, float(v.get("metal", 0.0)), 0.42 - float(v.get("metal", 0.0)) * 0.15, 0.3),
		"trim": _paint(shell_color(v["trim"] as Color).darkened(0.45), 7.0, cover, 0.35, 0.4),
		"accent": _paint(accent_c, 11.0, cover - 0.04),
		# [hero v2] Dark joint metal (sampled #1D2024): metallic with sharp highlights.
		"dark": _paint(_col(v, "dark"), 5.0, 0.8, 0.85, 0.26),
		# [art2] The side modules (ear ring housings) have their own slot: the Locker's "side" colour
		# (LumiStyle._recolor); the trim colour until it is set. Same dark metal finish as "dark".
		"side": _paint((v["trim"] as Color).darkened(0.45), 9.0, 0.8, 0.85, 0.26),
		"steel": Mats.metal("steel"),
		"glow": _lamp(glow, GLOW_E),
		"lamp_accent": _lamp(lamp_c, 1.0),  # saturated amber, not blown out
		# [hero] Rebuild: side-module ring lenses and the hatch frame (thinner, dimmer than the eyes),
		# the raised chest plate, the fin and the claws.
		"glow_soft": _lamp(glow, GLOW_SOFT_E),
		"plate": _paint(shell_color(v["paint"] as Color).lightened(0.05), 17.0, cover, 0.2, 0.38, 0.25),
		"fin": _paint(_col(v, "fin"), 19.0, 0.97, 0.9, 0.28),  # concept: dark teal-grey stalk
		"claw": _paint(_col(v, "claw"), 23.0, 0.85, 0.3, 0.34),  # [hero v2] light worn-grey finger armour (concept)
		"paddle": _paint(v.get("paddle", accent_c), 29.0, 0.97, 0.1, 0.41, 0.32),
		"paddle_edge": _lamp((v.get("paddle", accent_c) as Color).lightened(0.1), 0.9),
		"latch": _lamp(accent_c, 1.0),  # saturated orange (sampled #F16B03)
		"cable": _paint(_col(v, "cable"), 31.0, 1.0, 0.0, 0.55),
		# Design add-on materials (designs.glb).
		"rust": _paint(Color(0.42, 0.36, 0.3), 13.0, 0.45, 0.5, 0.5),
		"leaf": _leaf_mat(),
		"moss": _moss_mat(),
		"wing": _wing_mat(glow),
		"screen": screen,
		"hatch_screen": _hatch_screen,
		"vent": _vent,
		"thruster": _ring_mat,
		"thruster_core": _lamp(glow.lightened(0.1), 1.35),  # the lit lower disc is the brightest thing on him (concept)
	}
	# Keep the crown pale against the street. The atlas puts the heaviest wear on seams and the
	# lower rim. Leave the shader's dragged scuffs and warm primer there, with fewer isolated flecks
	# that would sparkle as the helmet turns at play distance. The Locker still owns the actual paint.
	var shell: ShaderMaterial = _mats["paint"]
	shell.set_shader_parameter("stain", 0.27)
	shell.set_shader_parameter("dust", 0.28)
	shell.set_shader_parameter("specks", 0.54)
	shell.set_shader_parameter("edge_wear", 0.78)
	shell.set_shader_parameter("tex_scale", 1.96)
	shell.set_shader_parameter("rim_strength", 0.18)
	shell.set_shader_parameter("clearcoat", 0.38)
	# Thin polished lips on the ear drums, wrist joints and lower cowling catch the sky as he banks.
	for key: String in ["side", "dark", "trim"]:
		var housing: ShaderMaterial = _mats[key]
		housing.set_shader_parameter("rim_strength", 0.21)
		housing.set_shader_parameter("clearcoat", 0.18)
		housing.set_shader_parameter("metallic_bare", 0.54)
		housing.set_shader_parameter("specks", 0.5)
	# [a1] The orange band and vents are painted steel that gets knocked: chipped along every edge
	# (review 2, A1.1: "a flat untextured strip").
	(_mats["accent"] as ShaderMaterial).set_shader_parameter("edge_wear", 1.0)
	(_mats["accent"] as ShaderMaterial).set_shader_parameter("paint_coverage", cover - 0.1)
	# [hero] The chest plate stays readable: lighter edge wear than the shell.
	(_mats["plate"] as ShaderMaterial).set_shader_parameter("edge_wear", 0.25)
	# [hero v2] The concept's paddle is clean, saturated amber: a few chips, no grime wash.
	(_mats["paddle"] as ShaderMaterial).set_shader_parameter("specks", 0.35)
	(_mats["paddle"] as ShaderMaterial).set_shader_parameter("dust", 0.0)
	_face_mat = ShaderMaterial.new()
	_face_mat.shader = preload("res://player/lumi_visor.gdshader")
	_face_mat.set_shader_parameter("eye_color", glow)
	for m: ShaderMaterial in _paint_mats:
		m.set_shader_parameter("grime", float(v.get("grime", 0.6)))
		m.set_shader_parameter("moss", float(v.get("moss", 0.0)))
	(_mats["paddle"] as ShaderMaterial).set_shader_parameter("grime", 0.2)
	(_mats["claw"] as ShaderMaterial).set_shader_parameter("specks", 0.5)
	# [art2] Rust-orange wear belongs to the cream shell; the dark metal keeps mostly dark chips.
	for k: String in ["dark", "side", "trim", "cable", "fin", "claw"]:
		(_mats[k] as ShaderMaterial).set_shader_parameter("rust_stain", 0.2)
		(_mats[k] as ShaderMaterial).set_shader_parameter("rust_chips", 0.25)
	_acc_mats.clear()
	if ResourceLoader.exists(MASK_PATH):
		var mask: Texture2D = load(MASK_PATH)
		for m: ShaderMaterial in _paint_mats:
			m.set_shader_parameter("mask_tex", mask)
			m.set_shader_parameter("use_mask", 1.0)
	if float(v.get("stripes", 0.0)) > 0.0:
		(_mats["accent"] as ShaderMaterial).set_shader_parameter("stripes", float(v["stripes"]))
	# [art2] Measured on the turnaround (tools/hero/overlay.py): ring diameter 0.55 of the visor's height,
	# a thin stroke, the two centres 0.36 of the head's width apart.
	_face_mat.set_shader_parameter("half_width", 0.3)
	_face_mat.set_shader_parameter("half_height", 0.19)
	_face_mat.set_shader_parameter("eye_radius", 0.55)
	_face_mat.set_shader_parameter("ring_inner", 0.7)
	_face_mat.set_shader_parameter("eye_spacing", 0.71)
	_face_mat.set_shader_parameter("eye_shape", maxi(EYE_SHAPES.find(str(v.get("eyes", "crescent"))), 0))
	_mats["face"] = _face_mat
	_root = Node3D.new()
	add_child(_root)
	_float = Node3D.new()
	_root.add_child(_float)

	# --- Body: rounded torso (white upper shell, dark lower section, orange side panels, chest
	# screen with orange lights, cyan collar strip) on a dark hover bowl with a thruster ring.
	_part(_float, "body")
	_part(_float, "thruster")
	_make_plume(glow)
	var hover_light := OmniLight3D.new()
	hover_light.light_color = glow
	# [a1] The one light he carries for the ground (art direction 5 "Night": the start town is dark
	# until the player mends it, so his hover light is the moving light of the first minutes): a
	# soft pool of 2-3 m under and a little ahead of him. One unshadowed omni; by day it is lost
	# in the sun. (It was 0.7 over 0.9 m: a hard dot at his feet.)
	hover_light.light_energy = 0.9
	hover_light.omni_range = 3.4
	hover_light.omni_attenuation = 1.3
	hover_light.position = HOVER_LIGHT_AT
	hover_light.shadow_enabled = false
	hover_light.light_cull_mask = 0xFFFFF & ~(1 << 18)  # [fauna2] not on animals (FaunaRig.LAYER): no cyan cats
	_float.add_child(hover_light)
	_idl_hover = hover_light
	_idl_hover_e = hover_light.light_energy
	# [a1] He carries ONE light, the hover lamp above (perf track's light budget: on Low and on the
	# Compatibility fallback a mesh is lit by at most 8 omnis, and the yard has its own). The two
	# helper lights that lit only his own meshes are gone: the paint's rim and the scene's light
	# carry him (they were already down to 0.3 and 0.15).
	var icon: String = str(v.get("icon", "recycle"))
	_icon = null
	_icon_mesh = null
	if icon == "leaf" or icon == "cross":
		# designs.glb icons (modelled for the old chest screen): placed on the new plate.
		_icon_mesh = _part(_float, "acc_icon_" + icon, ANCHORS["chest_plate"] + Vector3(0, 0, -0.004))
	elif icon == "recycle" and _parts.has("icon_recycle"):
		_icon_mesh = _part(_float, "icon_recycle", _pivot("icon_recycle"))
	var icon_l := Label3D.new()
	icon_l.visible = _icon_mesh == null
	icon_l.text = "♻"
	icon_l.font_size = 64
	icon_l.pixel_size = 0.0013
	icon_l.modulate = glow.lightened(0.3)
	icon_l.outline_size = 0
	icon_l.shaded = false
	icon_l.position = ANCHORS["chest_plate"] + Vector3(0, 0, -0.004)
	_float.add_child(icon_l)
	_icon = icon_l
	_icon_color = icon_l.modulate
	_fill_bar = _mi(_float, ProcMesh.box(Vector3(0.14, 0.006, 0.004)), Mats.lamp(glow, 2.5), Vector3(0, 0.365, -0.2165))
	_fill_bar.scale.x = 0.01
	_fill_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Back hatch where bales come out (hinged at its top edge).
	_hatch = Node3D.new()
	_hatch.position = _pivot("hatch")
	_float.add_child(_hatch)
	_part(_hatch, "hatch", Vector3.ZERO, {"screen": "hatch_screen"})
	open_hatch(_hatch_open)

	# --- Arms with three-finger claws.
	_arm_l = _build_arm(-1.0)
	_arm_r = _build_arm(1.0)

	# --- Head: big rounded shell, glossy convex visor, ear discs with glow rings, crown vent,
	# curved antenna with an orange fin.
	_head = Node3D.new()
	_head.position = _pivot("head")
	# Keep the turnaround's wide helmet, even foreshortened from above.
	# Ears, visor, fin and add-ons follow this pivot together.
	_head.scale = Vector3(1.078, 0.985, 1.0)
	_float.add_child(_head)
	_part(_head, _slot(v, "head"), Vector3.ZERO, {"lamp_accent": "vent"})
	_part(_head, _slot(v, "ears"), _pivot(_slot(v, "ears")) - _pivot("head"), SIDE_REMAP)
	_part(_head, _slot(v, "visor"), _pivot(_slot(v, "visor")) - _pivot("head"))
	_make_anchors()
	_make_stencil()
	_make_ground()
	call_deferred("_find_sun")
	_build_accessories(v)
	# Tractor beam from the right claw: a cone of scrolling energy rings (tractor_beam shader)
	# that stretches to whatever is being picked up. The twin lasers and arcs are PickupFx.
	_beam = MeshInstance3D.new()
	var cone := CylinderMesh.new()
	cone.top_radius = 0.03
	cone.bottom_radius = 0.12
	cone.height = 1.0
	cone.radial_segments = 24
	cone.rings = 6
	cone.cap_top = false
	cone.cap_bottom = false
	_beam.mesh = cone
	_beam_mat = ShaderMaterial.new()
	_beam_mat.shader = preload("res://art/shaders/tractor_beam.gdshader")
	_beam_mat.set_shader_parameter("beam_color", glow)
	_beam.material_override = _beam_mat
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beam.top_level = true
	_beam.visible = false
	add_child(_beam)
	LumiStyle.after_build(self)  # [style] eyes, side modules, hover ring, extra add-ons, laser colour
	_sync_fill()


# --- Design add-ons -----------------------------------------------------------------------------

var _icon_mesh: MeshInstance3D
var _sprout: Node3D
## Props that come and go: Nova's holo screen (right claw), Patch's carry case (left claw).
var _holo: MeshInstance3D
var _holo_mat: ShaderMaterial
var _case: Node3D
var _gear: Node3D
var _bfly: Node3D
var _bfly_wings: Array[Node3D] = []
var _idle_t: float = 0.0
var _prop_amt: float = 0.0
var _happy_bias: float = 0.0
## [film-weight] The antenna add-on (film_antenna), its rest transform, and its root in head space.
var _antenna: MeshInstance3D
var _antenna_rest := Transform3D()
const ANTENNA_ROOT := Vector3(0, 0.655, 0.1)


func _build_accessories(v: Dictionary) -> void:
	_sprout = null
	_fin_pivot = null
	_antenna = null
	_holo = null
	_case = null
	_gear = null
	_bfly = null
	_bfly_wings.clear()
	_happy_bias = clampf((float(v.get("happy", 0.5)) - 0.5) * 2.0, 0.0, 1.0)
	var head_p: Vector3 = _pivot("head")
	for a: String in v.get("acc", []):
		match a:
			"antenna", "acc_catears", "acc_pixel":
				var hp_parent: Node3D = _head
				var hp_off := Vector3.ZERO
				if a == "antenna":  # [a1] the fin swings on its hinge (_weight)
					_fin_pivot = Node3D.new()
					_fin_pivot.position = FIN_LOCAL
					_head.add_child(_fin_pivot)
					hp_parent = _fin_pivot
					hp_off = -FIN_LOCAL
				var hp: MeshInstance3D = _part(hp_parent, a, _pivot(a) - head_p + acc_fit(a) + hp_off)
				hp.scale = (ACC_FIT.get(a, {}) as Dictionary).get("scale", Vector3.ONE)
				if a == "antenna":
					# The amber paddle needs a broad edge when viewed end-on.
					hp.scale.x *= 1.28
					_antenna = hp
					_antenna_rest = hp.transform
				if a == "acc_pixel":
					var hearts: MeshInstance3D = _part(_head, "acc_pixel_hearts", _pivot(a) - head_p + acc_fit("acc_pixel_hearts"))
					hearts.scale = ACC_FIT["acc_pixel_hearts"]["scale"]
			"acc_sprout":
				_sprout = Node3D.new()
				_sprout.position = _pivot(a) - head_p + acc_fit(a)
				_head.add_child(_sprout)
				_part(_sprout, a)
			"acc_pad_r", "acc_pad_l":
				_part(_arm_r if a.ends_with("_r") else _arm_l, a)
				# Heavier stance: the padded shoulders sit a touch wider.
				(_arm_r if a.ends_with("_r") else _arm_l).position.x += 0.012 * (1.0 if a.ends_with("_r") else -1.0)
			"acc_toolbox":
				_part(_float, a, _pivot(a) + acc_fit(a))
			"gear":
				# A spare gear gripped in the left claw by its rim, standing on edge.
				var wrist: Node3D = _arm_l.get_meta("wrist")
				_gear = Node3D.new()
				_gear.position = Vector3(0.0, -0.055, -0.115)
				_gear.rotation = Vector3(0.25, PI * 0.5, 0.0)
				wrist.add_child(_gear)
				_part(_gear, "acc_gear")
			"case":
				_case = Node3D.new()
				_case.top_level = true
				_case.visible = false
				add_child(_case)
				_part(_case, "acc_case")
			"holo":
				_holo = MeshInstance3D.new()
				var q := QuadMesh.new()
				q.size = Vector2(0.56, 0.4)  # [a1] was 0.42 x 0.3: a postage stamp beside him in the Locker's view
				_holo.mesh = q
				_holo_mat = ShaderMaterial.new()
				_holo_mat.shader = preload("res://art/shaders/holo_panel.gdshader")
				_holo_mat.set_shader_parameter("col", v["glow"])
				_holo.material_override = _holo_mat
				_holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_holo.top_level = true
				_holo.visible = false
				_holo.layers = 1 | HERO_LAYER
				add_child(_holo)
			"butterfly":
				_bfly = Node3D.new()
				_bfly.top_level = true
				_bfly.scale = Vector3.ONE * 2.2
				add_child(_bfly)
				_part(_bfly, "acc_bfly_body")
				for side: float in [-1.0, 1.0]:
					var hinge := Node3D.new()
					hinge.scale = Vector3(side, 1.0, 1.0)
					hinge.set_meta("side", side)
					_bfly.add_child(hinge)
					var w: MeshInstance3D = _part(hinge, "acc_wing")
					w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					w.scale.z = -1.0  # the big forewing toward the head (-Z)
					_bfly_wings.append(hinge)


## Where a designs.glb add-on moves to sit on the v2 head / torso (ACC_FIT; zero for the rest).
static func acc_fit(part: String) -> Vector3:
	return (ACC_FIT.get(part, {}) as Dictionary).get("pos", Vector3.ZERO)


func _leaf_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.6, 0.18)
	m.roughness = 0.38
	m.metallic_specular = 0.6
	m.backlight_enabled = true
	m.backlight = Color(0.35, 0.55, 0.1)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.rim_enabled = true
	m.rim = 0.25
	return m


func _moss_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.25, 0.36, 0.11)
	m.roughness = 0.95
	m.vertex_color_use_as_albedo = false
	m.rim_enabled = true
	m.rim = 0.5
	m.rim_tint = 0.6
	return m


func _wing_mat(glow: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(1.0, 0.62, 0.25, 0.92).lerp(glow, 0.2)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.emission_enabled = true
	m.emission = Color(1.0, 0.6, 0.35).lerp(glow, 0.4)
	m.emission_energy_multiplier = 0.6
	m.roughness = 0.5
	return m


## Idle-only props and the companion: Nova's holo screen, Patch's case, Pixel's butterfly.
func _update_accessories(delta: float) -> void:
	var busy: bool = _scoop_amt > 0.05 or _beam_target != null or holding or sleeping or _dance_w > 0.0
	_idle_t = 0.0 if busy else _idle_t + delta
	if _sprout:
		_sprout.rotation = Vector3(sin(_t * 1.3) * 0.05 - _lean.x * 0.6, 0.0, sin(_t * 1.7 + 0.5) * 0.07 - _lean.y * 0.6)
	# Props show after a few idle seconds and stay a while (then a short break: "occasionally").
	var want: bool = _idle_t > 2.5 and fmod(_idle_t - 2.5, 26.0) < 18.0
	# [a1] The holo screen is a Locker choice ("held: holo"): it must SHOW. It is up whenever the
	# claw is free (it used to wait 2.5 s and then go away for 8 s of every 26, so in the Locker and
	# in most of play the choice changed nothing); it folds away while he scoops, holds the map or sleeps.
	if _holo:
		want = _idle_t > 0.25
	_prop_amt = move_toward(_prop_amt, 1.0 if want else 0.0, delta * (2.5 if want else 6.0))
	if _holo:
		_holo.visible = _prop_amt > 0.01
		if _holo.visible:
			var e: float = _prop_amt * _prop_amt * (3.0 - 2.0 * _prop_amt)
			var b: Basis = _float.global_transform.basis
			var fwd: Vector3 = -b.z
			var side: Vector3 = b.x
			var mu: Vector3 = global_basis.y.normalized()  # [v6feel] his own up (world +Y only on a flat world)
			# [a1] Standing over the raised claw, facing back at his eyes and a little outward: the play
			# camera behind him and the Locker's camera in front both see its face, never its edge.
			var p: Vector3 = claw_point() + fwd * 0.06 + side * 0.26 + mu * (0.3 + sin(_t * 1.4) * 0.008)  # out past his shoulder: seen from behind too
			var face_dir: Vector3 = (fwd + side * 0.22).normalized()
			_holo.global_transform = Transform3D(Basis.looking_at(-face_dir, mu).scaled(Vector3(e, e, 1.0)), p)
			_holo_mat.set_shader_parameter("amt", e)
			_holo_mat.set_shader_parameter("t_now", _t)
	if _case:
		_case.visible = _prop_amt > 0.5 and _beam_target == null
		if _case.visible:
			var wrist: Node3D = _arm_l.get_meta("wrist")
			_case.global_transform = Transform3D(_float.global_transform.basis.rotated(Vector3.UP, 0.0), wrist.to_global(Vector3(0, -0.01, -0.07)))
	if _case or _holo:
		# Carry pose: left arm (case) or right arm (holo) a little out and forward.
		var e2: float = _prop_amt * _prop_amt * (3.0 - 2.0 * _prop_amt)
		if _case:
			_arm_l.rotation.x = lerpf(_arm_l.rotation.x, 0.12, e2)
			_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -0.18, e2)
		if _holo:
			_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.75 + sin(_t * 1.1) * 0.03, e2)
			_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.2, e2)
	if _bfly:
		var c: Vector3 = _head.global_position
		var a: float = _t * 0.55
		var r: float = 0.58 + sin(_t * 0.37) * 0.08
		# Orbits above and beside the head, never in front of the visor.
		var off := Vector3(cos(a) * r, 0.42 + sin(_t * 1.9) * 0.06 + sin(_t * 0.6) * 0.05, sin(a) * r * 0.75 + 0.12)
		var basis_m: Basis = global_transform.basis
		var pos: Vector3 = c + basis_m * off
		var vel := Vector3(-sin(a), 0.0, cos(a) * 0.75)
		var heading: Vector3 = (basis_m * vel).normalized()
		_bfly.global_transform = Transform3D(Basis.looking_at(heading, global_basis.y.normalized()).rotated(heading, sin(_t * 2.0) * 0.2).scaled(Vector3.ONE * 2.2), pos)  # [v6feel] his own up
		var flap: float = sin(_t * 17.0) * 0.85 + 0.35
		for h: Node3D in _bfly_wings:
			h.rotation.z = flap * float(h.get_meta("side", 1.0))


func _build_arm(side: float) -> Node3D:
	var sfx: String = "_r" if side > 0.0 else "_l"
	var sp: Vector3 = _pivot("arm_shoulder" + sfx)
	var ep: Vector3 = _pivot("arm_elbow" + sfx)
	var wp: Vector3 = _pivot("arm_wrist" + sfx)
	var shoulder := Node3D.new()
	shoulder.position = sp
	shoulder.scale = Vector3.ONE * ARM_SCALE
	_float.add_child(shoulder)
	_part(shoulder, "arm_shoulder" + sfx)
	var elbow := Node3D.new()
	elbow.position = ep - sp
	shoulder.add_child(elbow)
	_part(elbow, "arm_elbow" + sfx)
	var wrist := Node3D.new()
	wrist.position = wp - ep
	elbow.add_child(wrist)
	_part(wrist, "arm_wrist" + sfx)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + PI * 0.5
		var f := Node3D.new()
		f.position = Vector3(cos(a) * 0.036, sin(a) * 0.036, -0.058)
		f.scale = Vector3.ONE * CLAW_SCALE
		wrist.add_child(f)
		# The finger meshes point down -Z with their outer face on +Y; turn them to face outward.
		var orient := Node3D.new()
		orient.rotation.z = a - PI * 0.5
		f.add_child(orient)
		_part(orient, _slot(VARIANTS.get(variant, VARIANTS["aurora"]), "finger"))
		var tip := Node3D.new()
		tip.position = Vector3(0, 0.0, -0.05)
		tip.rotation.x = -0.35  # [hero v2] with the tip's own angled blocks the claw reads as an open C (concept)
		orient.add_child(tip)
		_part(tip, _slot(VARIANTS.get(variant, VARIANTS["aurora"]), "finger_tip"))
		f.set_meta("dir", Vector2(cos(a), sin(a)))
		f.set_meta("side", side)  # [scoop] each claw opens on its own
		_claws.append(f)
	shoulder.set_meta("elbow", elbow)
	shoulder.set_meta("wrist", wrist)
	return shoulder


# [art2] Motion with weight. The body rides springs instead of easing straight to its pose: it dips
# and settles on a landing or a stop, leans with a little overshoot, banks into turns; the head
# leads a turn and lags a lurch; the arms trail and swing through when he stops; standing still he
# glances about now and then. All of it is in the model: Patch calls the same hooks as before.
var _lean_v := Vector2.ZERO
var _bob: float = 0.0      # [art2] body height on its spring (_sq is the hop's squash) (m, down is negative)
var _bob_v: float = 0.0
var _nod: float = 0.0     # head pitch following the body late
var _nod_v: float = 0.0
var _arm_lag: float = 0.0
var _arm_v: float = 0.0
var _turn: float = 0.0    # smoothed turn rate (rad/s, left is positive)
var _fwd_prev := Vector3.ZERO
var _speed_ratio: float = 0.0
var _glance: float = 0.0
var _glance_t: float = 3.0
## [a1] More weight. The fin is a sprung blade (it whips back when he sets off or lands and settles
## in a few wobbles: his one loose part, so it carries the follow-through); the body tilts into a
## run far enough to read from the play camera; in a hop the arms are pressed down on the way up
## and float up and out on the way down (_vy: his speed along his own up, measured here).
const FIN_LOCAL := BEACON_LOCAL - Vector3(0, 0.026, 0.055)   # the fin's hinge (head space)
var _fin_pivot: Node3D
var _fin := Vector2.ZERO      # x = tipped back (+) / forward, y = roll
var _fin_v := Vector2.ZERO
var _pos_prev := Vector3.ZERO
var _vy: float = 0.0
var _air_arm: float = 0.0     # -1 pressed down (rising) .. +1 floating up (falling)
var _air_arm_v: float = 0.0


func _weight(delta: float) -> void:
	if is_inside_tree():
		var f: Vector3 = -global_basis.z
		var up: Vector3 = global_basis.y.normalized()
		var gp: Vector3 = global_position
		# Physics can advance zero or several ticks per frame. Use its radial
		# speed on a globe, with a displacement fallback for films and flat ground.
		var rise := 0.0
		if _motor:
			rise = _motor.vv
		elif _pos_prev != Vector3.ZERO and delta > 0.0001 and gp.distance_squared_to(_pos_prev) < 4.0:
			rise = (gp - _pos_prev).dot(up) / delta
		_vy = lerpf(_vy, clampf(rise, -12.0, 12.0), 1.0 - exp(-delta * 20.0))
		_pos_prev = gp
		var rate: float = 0.0
		if _fwd_prev != Vector3.ZERO and delta > 0.0001:
			rate = clampf(_fwd_prev.signed_angle_to(f, up) / delta, -6.0, 6.0)
		_fwd_prev = f
		_turn = lerpf(_turn, rate, clampf(delta * 7.0, 0.0, 1.0))
	var arm_to: float = clampf(-_vy * 0.16, -0.7, 1.0) if air and not Settings.reduced_motion else 0.0
	# Run the heavy body, then the lighter joints, on the same small time step.
	# A 30 Hz landing used to damp nearly the entire impulse on the first frame.
	var elapsed := minf(delta, 0.075)
	var steps := maxi(1, ceili(elapsed * 120.0 - 0.0001))
	var dt := elapsed / steps
	for i: int in steps:
		_bob_v += (-190.0 * _bob - 11.0 * _bob_v) * dt
		_bob = clampf(_bob + _bob_v * dt, -0.07, 0.05)
		_nod_v += ((-_lean.x * 0.8 - _bob * 2.5 - _nod) * 70.0 - _nod_v * 8.0) * dt
		_nod = clampf(_nod + _nod_v * dt, -0.3, 0.3)
		_arm_v += ((minf(_speed_ratio, 1.6) * 0.5 - _arm_lag) * 55.0 - _arm_v * 5.5) * dt
		_arm_lag = clampf(_arm_lag + _arm_v * dt, -0.5, 0.8)
		_air_arm_v += ((arm_to - _air_arm) * 160.0 - _air_arm_v * 14.0) * dt
		_air_arm = clampf(_air_arm + _air_arm_v * dt, -1.0, 1.2)
		var fin_to := Vector2(clampf(minf(_speed_ratio, 1.6) * 0.14 + _vy * 0.05 - _bob_v * 0.35 - _lean_v.x * 0.08, -0.3, 0.38), clampf(-_turn * 0.05 - _lean_v.y * 0.08, -0.3, 0.3))
		if Settings.reduced_motion:
			fin_to *= 0.3
		_fin_v += ((fin_to - _fin) * 420.0 - _fin_v * 10.5) * dt
		_fin += _fin_v * dt
		_fin = _fin.clamp(Vector2(-0.4, -0.4), Vector2(0.5, 0.4))
	if _fin_pivot and is_instance_valid(_fin_pivot):
		_fin_pivot.rotation = Vector3(_fin.x, 0.0, _fin.y)
	# Idle: a look to one side every few seconds (never while he looks at something).
	_glance_t -= delta
	if _glance_t <= 0.0:
		var idle: bool = _speed_ratio < 0.05 and absf(_head_yaw_target) < 0.01 and not sleeping
		_glance = 0.0 if _glance != 0.0 or not idle else (0.34 if randf() < 0.5 else -0.34)
		_glance_t = randf_range(0.9, 1.6) if _glance != 0.0 else randf_range(3.5, 7.0)
	if _speed_ratio > 0.05 or sleeping:
		_glance = 0.0


static func sing_at(world: Node) -> void:
	if not world:
		return
	var pilot := world.get("patch") as Node
	if pilot and pilot.get("model") is PatchModel:
		(pilot.get("model") as PatchModel).sing_to_seeds()


func sing_to_seeds(answer: bool = true) -> void:
	_song_time = 0.0
	_song_note = -1
	_song_answer = answer


func _seed_song(delta: float, calm: bool) -> float:
	_song_time += delta
	var note := floori(_song_time / 0.64)
	if note >= (3 if _song_answer else 2) or sleeping:
		_song_time = -1.0
		return 0.0
	if note != _song_note:
		_song_note = note
		Audio.play("beep", SEED_SONG[note], -16.0, 0.0)
		if not calm:
			eye_flash(0.32)
	var beat := _song_time - note * 0.64
	return 0.0 if calm else (0.045 + 0.018 * note) * sin(PI * beat / 0.64) ** 2


func _process(delta: float) -> void:
	_t += delta
	_weight(delta)
	# Hover bob (smaller under way) on the body spring, and ring pulse.
	var calm := Settings.reduced_motion or sleeping
	var lift_wave := 0.0 if calm else sin(_t * 2.4) * lerpf(0.022, 0.01, clampf(_speed_ratio, 0.0, 1.0))
	_float.position = Vector3(0, 0.04 + lift_wave + _bob - _dip - _crouch_amt * 0.05, 0)  # the acts below add to all three
	var singing := _seed_song(delta, calm) if _song_time >= 0.0 else 0.0
	_float.position.y += singing
	_dip = maxf(0.0, _dip - delta * 0.4)
	_catch_load = 0.0 if calm else _catch_load * exp(-delta * 7.5)
	_unload_age = 1.0 if calm else minf(1.0, _unload_age + delta)
	_unload = _unload_weight * smoothstep(0.0, 0.09, _unload_age) * (1.0 - smoothstep(0.09, 0.42, _unload_age))
	_thrust = 0.0 if calm else maxf(_catch_load, _thrust * exp(-delta * 7.0))
	# The rim stays saturated. The recessed emitter and its reflection take the extra power.
	var drive: float = 0.0 if Settings.reduced_motion or sleeping else _drive
	var ripple: float = 0.0 if Settings.reduced_motion else sin(_t * 2.4 + PI * 0.5) * 0.08
	_ring_mat.emission_energy_multiplier = (RING_E + ripple + drive * 0.18 + _thrust * 0.36) * core_glow + _flash * 2.0
	_flash = maxf(0.0, _flash - delta * 2.0)
	# Arms: rest, the scoop's reach / grab / pull, carrying, the map, petting, a hop ([scoop] _update_arms).
	var pet_e: float = _update_arms(delta)
	_update_ground(delta)
	(_mats["thruster_core"] as StandardMaterial3D).emission_energy_multiplier = (1.35 + 0.48 * drive + 0.4 * _pickup_glow + 0.8 * _thrust) * core_glow
	(_mats["glow"] as StandardMaterial3D).emission_energy_multiplier = (GLOW_E + 0.55 * _pickup_glow) * core_glow
	(_mats["glow_soft"] as StandardMaterial3D).emission_energy_multiplier = (GLOW_SOFT_E + 0.32 * _pickup_glow) * core_glow
	var power := core_glow * (1.0 - _sleep_amt)
	var flash_load := maxf(_pickup_glow, _unload * 0.7)
	_hatch_screen.set_shader_parameter("pulse", flash_load)
	_hatch_screen.set_shader_parameter("power", power)
	_vent.set_shader_parameter("action", Vector4(flash_load, 0.0 if calm else _press, 0.0 if calm else _hatch_open, power))
	_update_beam(delta)
	_update_hopper(delta)
	_update_accessories(delta)
	# [v11jump] The hop: a short crouch, a stretch while he is in the air, a squash and one soft
	# rebound on landing (a damped spring; about 0.3 s to rest).
	_crouch_t = maxf(0.0, _crouch_t - delta)
	var flight := clampf(_vy / 7.0, -1.0, 1.0) if air and not calm else 0.0
	_sq_to = -0.5 if _crouch_t > 0.0 else (0.28 + 0.36 * absf(flight) if air and not calm else 0.0)
	# [lumi-motion] A held crouch (crouch(k), e.g. boarding): eased in, let go when the caller stops asking.
	_crouch_age += delta
	_crouch_amt = move_toward(_crouch_amt, _crouch_want if _crouch_age < 0.15 else 0.0, delta * 4.0)
	if _crouch_amt > 0.0 and not air:
		_sq_to = minf(_sq_to, -0.75 * _crouch_amt)
	var elapsed := minf(delta, 0.075)
	var steps := maxi(1, ceili(elapsed * 120.0 - 0.0001))
	var sdt := elapsed / steps
	for i: int in steps:
		_sq_v += ((_sq_to - _sq) * 520.0 - _sq_v * 26.0) * sdt
		_sq = clampf(_sq + _sq_v * sdt, -1.2, 1.2)
	var sq_y: float = 1.0 + _sq * 0.16
	var sq_xz: float = 1.0 / sqrt(maxf(sq_y, 0.5))
	# Press: the body compresses slightly while baling.
	var sq_s: float = clampf(_bob * 1.5, -0.09, 0.07)  # [art2] squash on the way down, stretch on the rebound
	# [main] The hop's squash and stretch (sq_xz, sq_y) and the art session's body spring together.
	_root.scale = Vector3((1.0 + _press * 0.04 - sq_s * 0.5) * sq_xz, (1.0 - _press * 0.06 + sq_s) * sq_y, (1.0 + _press * 0.04 - sq_s * 0.5) * sq_xz)
	if _shudder > 0.0 and not calm:
		_shudder = maxf(0.0, _shudder - delta)
		_root.position = Vector3(sin(_t * 55.0), 0, sin(_t * 41.0)) * (0.008 * smoothstep(0.0, 0.08, _shudder))
	else:
		_shudder = 0.0
		_root.position = Vector3.ZERO
	# Lumi faces -Z. Positive pitch lifts his nose on takeoff, negative pitch
	# leads his gaze back down to the landing spot.
	var bank := clampf(_turn * 0.05 * minf(0.4 + _speed_ratio, 1.4), -0.22, 0.22)
	_float.rotation = Vector3(_lean.x - _crouch_amt * 0.1 + flight * 0.16, 0, _lean.y + bank * (0.25 if calm else 1.0))
	# Follow the actual piece with the eyes, then tip the helmet down after it. The tiny lift as the
	# chest catches it is visible even from behind. Work in Lumi's frame on every side of the globe.
	var focus: bool = _beam_target != null and not (Settings.reduced_motion or sleeping or holding)
	var yaw: float = _head_yaw_target + _glance
	var pitch: float = 0.0
	var eyes: Vector2 = _look_target
	if focus:
		var aim: Vector3 = to_local(_beam_target as Vector3) - lens_point
		var flat: float = maxf(Vector2(aim.x, aim.z).length(), 0.2)
		yaw = clampf(atan2(-aim.x, maxf(0.25, -aim.z)) * 0.55, -0.48, 0.48)
		pitch = clampf(atan2(aim.y, flat) * 0.48, -0.24, 0.14)
		eyes = Vector2(-yaw * 1.2, pitch * 2.5)
	elif not calm and carrying and not holding:
		# Follow the bale's arc before it seats, then glance up through the rebound.
		var follow := sin(_carry * PI)
		pitch = 0.19 * follow - 0.08 * _catch_load
		eyes.y = 0.55 * follow + 0.25 * _catch_load
	if not calm and not focus and not holding:
		# Brace for the ram, glance back as the hatch swings out, then
		# follow a departing bale with a little nod towards the floor.
		pitch += -0.17 * _press + 0.18 * _hatch_open - 0.16 * _unload
		yaw += 0.44 * _hatch_open
		eyes += Vector2(-0.54 * _hatch_open, -0.45 * _press - 0.5 * _unload)
	_head_yaw = lerp_angle(_head_yaw, yaw, 1.0 - exp(-delta * (8.0 if focus else 4.0)))
	_focus_pitch = lerpf(_focus_pitch, pitch, 1.0 - exp(-delta * 10.0))
	_head.rotation.y = _head_yaw + clampf(_turn * 0.085, -0.32, 0.32)  # [art2] the head leads the turn
	_head.rotation.x = _nod + _focus_pitch + 0.09 * _pickup_glow
	_head.rotation.z = sin(_t * 0.7) * 0.03 + (0.08 if _happy > 0.8 else 0.0) + pet_e * 0.2  # [fauna2] head tilt while petting
	# Follow the tune with a listening tilt on each side, then look up.
	# Leave the working arms and the pilot's movement completely free.
	if singing > 0.0 and _speed_ratio < 0.2 and not holding and _press <= 0.0:
		if _song_note == 2:
			_head.rotation.x += 2.4 * singing
		else:
			var tilt := singing * (2.3 if _song_note == 0 else -2.3)
			_head.rotation.z += tilt
			_float.rotation.z += 0.45 * tilt
	_look = _look.lerp(eyes, 1.0 - exp(-delta * (16.0 if focus else 6.0)))
	_happy = lerpf(_happy, _happy_target, minf(1.0, delta * 4.0))  # [v7play]
	_iris_now = _happy
	# [hero] Crisp blinks (owner: "closing slowly"): ~70 ms close, a short hold, ~110 ms open, and
	# now and then a double blink. Sleep closes/opens eased over about a second / half a second.
	_blink_timer -= delta
	if _blink_timer <= 0.0 and _blink_t < 0.0:
		_blink_t = 0.0
		_blink_double = randf() < 0.22
		_blink_timer = randf_range(2.2, 5.5)
	if _blink_t >= 0.0:
		_blink_t += delta
		if _blink_t > BLINK_LEN:
			if _blink_double:
				_blink_double = false
				_blink_t = -0.12  # a short gap, then the second blink
			else:
				_blink_t = -1.0
	elif _blink_t > -0.5:
		_blink_t = minf(_blink_t + delta, 0.0)  # counting the double-blink gap up to 0
	_blink = blink_curve(_blink_t)
	_sleep_amt = move_toward(_sleep_amt, 1.0 if sleeping else 0.0, delta * (0.9 if sleeping else 2.2))
	if not _sleep_seen:
		_sleep_seen = true
		_sleep_amt = 1.0 if sleeping else 0.0  # a model that starts asleep starts with its eyes shut
	var sleep_e: float = _sleep_amt * _sleep_amt * (3.0 - 2.0 * _sleep_amt)
	_face_mat.set_shader_parameter("look", _look)
	# [v10ui] The eyes rest on ONE shape: the C ring (0) or the ^ ^ arcs (1), never a blend. A mood of
	# 0.9 (the title) used to rest at 0.75 here, which drew the arc over the disc: "eyes messed up".
	# The shader shuts the C before the arc opens, so the ~0.17 s move between them is clean too.
	_face_happy = move_toward(_face_happy, 1.0 if _happy_target >= HAPPY_ARCS_FROM else 0.0, delta * 6.0)
	_face_mat.set_shader_parameter("happy", maxf(_face_happy, _happy_bias))  # pickup flashes brighten an eye without flattening it
	# [v2feel] Asleep: cleanly shut (0.9 left a squashed sliver); [hero] eased shut / open (sleep_e).
	var effort := 0.0 if calm else 0.42 * _press
	_face_mat.set_shader_parameter("blink", maxf(effort, maxf(_blink, sleep_e)))
	var smile := maxf(maxf(_face_happy, _happy_bias), maxf(_unload, _pickup_glow))
	_face_mat.set_shader_parameter("smile", smile * (1.0 - sleep_e))
	_eye_flash = maxf(0.0, _eye_flash - delta * 6.0)
	# [v2feel] Awake eyes stay fully lit on a low core (the intro's wake read as half-closed at 0.9);
	# the core and ring still show the battery.
	_face_mat.set_shader_parameter("energy", lerpf(maxf(4.0 * core_glow, EYE_MIN_ENERGY) + _flash * 2.0 + _eye_flash * 3.0, 1.2 * minf(core_glow, 1.0), sleep_e))
	_apply_idle(delta)  # [idle] idle life on top of the pose above (player/lumi_idle.gd)
	_apply_squeeze(delta, calm)
	_apply_dance(delta, calm)
	_clear_street()


func set_motion(speed: float, speed_ratio: float, local_accel: Vector2, delta: float) -> void:
	if get_parent() is Patch:
		_motor = (get_parent() as Patch).sphere_motor
	# [v6feel] The run lean stops growing past twice walking speed: a boost leaned him 30 degrees.
	# [a1] A run tilts him 8 degrees (was under 5: from the play camera he slid along upright).
	var target := Vector2(clampf(-local_accel.y * 0.02, -0.24, 0.24) - minf(speed_ratio, 2.0) * 0.14, clampf(local_accel.x * 0.014, -0.18, 0.18))
	if Settings.reduced_motion:
		target *= 0.35
	# [art2] On a spring: a little overshoot when he sets off, a rock back when he stops.
	var dt: float = minf(delta, 0.05)
	_lean_v += ((target - _lean) * 110.0 - _lean_v * 12.0) * dt
	_lean += _lean_v * dt
	_lean = Vector2(clampf(_lean.x, -0.42, 0.34), clampf(_lean.y, -0.28, 0.28))
	_speed_ratio = speed_ratio
	# Physics can run several ticks between rendered frames. Ease toward a bounded request here
	# and apply it once in _process so the emitter responds identically at low and high frame rates.
	_drive = lerpf(_drive, clampf(speed / 7.0, 0.0, 1.0), 1.0 - exp(-delta * 7.0))


## Lock the claw's tractor beam onto a world position (null releases it). `big` widens it.
func beam_at(world_pos: Variant, big: bool = false) -> void:
	_beam_target = world_pos
	_beam_big = big
	if world_pos != null:
		_scoop_t = maxf(_scoop_t, 0.2)


func claw_point() -> Vector3:
	var wrist: Node3D = _arm_r.get_meta("wrist")
	return wrist.to_global(Vector3(0, 0, -0.13))


## Left claw tip (the second laser emitter).
func claw_point_l() -> Vector3:
	var wrist: Node3D = _arm_l.get_meta("wrist")
	return wrist.to_global(Vector3(0, 0, -0.13))


## World position of the chest hopper screen (where pickups stream in).
func chest_world() -> Vector3:
	return _float.to_global(Vector3(0, 0.435, -0.219))


## [hero] Anchor nodes for add-ons: "head_top" (on the head, turns with it), "chest_plate",
## "back" (float space) and "hand_r" / "hand_l" (claw tips, on the wrists).
func _make_anchors() -> void:
	_anchors.clear()
	_make_beacon()
	for n: String in ANCHORS:
		var a := Node3D.new()
		a.name = n
		a.position = ANCHORS[n]
		var parent: Node3D = _float
		if n == "head_top":
			parent = _head
		elif n == "hand_r":
			parent = _arm_r.get_meta("wrist")
		elif n == "hand_l":
			parent = _arm_l.get_meta("wrist")
		parent.add_child(a)
		_anchors[n] = a


## [a1] His unit number, stencilled in graphite on the raised plate at the back of the helmet (the
## film is "The Fall of LM-1"; docs/ART_DIRECTION.md: one stencil per Settler machine). Position
## and tilt of the plate: printed by build_aurora.py ("back plate centre").
const STENCIL_AT := Vector3(0.0, 0.512, 0.3075)
const STENCIL_TILT := -0.334
func _make_stencil() -> void:
	var l: Label3D = Mats.stencil("LM-1", 84, Color(0.17, 0.176, 0.19, 0.9))
	l.name = "stencil"
	l.position = STENCIL_AT
	l.rotation.x = STENCIL_TILT
	l.layers = 1 | HERO_LAYER
	_head.add_child(l)


## [a1] Where he meets the ground (art review: "a hard cyan dot at day, nothing at night, no soft
## shadow in shade"): a soft dark patch under him and a wide soft pool of his hover light on top of
## it. Both are flat discs just above the ground that follow the hop (they stay on the ground, fade
## and spread as he rises). The hover lamp itself (_build) is wide and soft, not a spot.
var _ground: Node3D
var _shade_mat: StandardMaterial3D
var _pool_mat: StandardMaterial3D
static var _disc_tex: GradientTexture2D
static var _pool_tex: GradientTexture2D
const GROUND_Y := 0.035
func _make_ground() -> void:
	if _disc_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.62), Color(1, 1, 1, 0.16), Color(1, 1, 1, 0)])
		_disc_tex = GradientTexture2D.new()
		_disc_tex.gradient = g
		_disc_tex.fill = GradientTexture2D.FILL_RADIAL
		_disc_tex.fill_from = Vector2(0.5, 0.5)
		_disc_tex.fill_to = Vector2(1.0, 0.5)
		_disc_tex.width = 64
		_disc_tex.height = 64
		# A tight cyan-white reflection directly beneath the emitter, with a much softer skirt.
		# Keep the broader contact shadow on its own gradient. Both still use the two existing planes.
		var pool_gradient := Gradient.new()
		pool_gradient.offsets = PackedFloat32Array([0.0, 0.09, 0.22, 0.5, 1.0])
		pool_gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.84),
			Color(1, 1, 1, 0.36), Color(1, 1, 1, 0.12), Color(1, 1, 1, 0)])
		_pool_tex = _disc_tex.duplicate() as GradientTexture2D
		_pool_tex.gradient = pool_gradient
	_ground = Node3D.new()
	_ground.name = "ground"
	_ground.position = Vector3(0, GROUND_Y, 0)
	add_child(_ground)
	var q := PlaneMesh.new()
	q.size = Vector2(1.0, 1.0)
	_shade_mat = StandardMaterial3D.new()
	_shade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shade_mat.albedo_texture = _disc_tex
	_shade_mat.albedo_color = Color(0.03, 0.035, 0.05, 0.5)
	_shade_mat.render_priority = -2
	_pool_mat = StandardMaterial3D.new()
	_pool_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_pool_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_pool_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_pool_mat.albedo_texture = _pool_tex
	_pool_mat.render_priority = -1
	for spec: Array in [["shade", _shade_mat, 1.25], ["pool", _pool_mat, 1.9]]:
		var mi := MeshInstance3D.new()
		mi.name = spec[0]
		mi.mesh = q
		mi.material_override = spec[1]
		mi.scale = Vector3.ONE * float(spec[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_ground.add_child(mi)
		if spec[0] == "pool":
			mi.position.y = 0.004


## The discs lie on whatever is really under him: one ray down from his body each frame finds the
## floor (a pad deck, a kerb, a bale: the drawn ground is often not at the model's origin), so they
## stay down through a hop, and fade and spread with his height over it.
var _floor_d: float = 0.0     # how far below the model's origin the floor is (m)
var _floor_n := Vector3.UP    # its normal, in the model's space
func _update_ground(delta: float) -> void:
	if _ground == null or not is_inside_tree():
		return
	var up: Vector3 = global_basis.y.normalized()
	var from: Vector3 = global_position + up * 0.3
	var q := PhysicsRayQueryParameters3D.create(from, global_position - up * 4.0)
	q.collide_with_areas = false
	var body: Node = get_parent()
	if body is CollisionObject3D:
		q.exclude = [(body as CollisionObject3D).get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	var normal := up
	_floor_d = 0.0
	if not hit.is_empty() and (hit["normal"] as Vector3).dot(up) > 0.4:
		_floor_d = (global_position - (hit["position"] as Vector3)).dot(up)
		normal = hit["normal"]
	elif _motor:
		# Some cells use only the analytic surface. Its altitude was sampled at
		# the start of the physics step, so include that step's radial travel.
		_floor_d = maxf(0.0, _motor.altitude + _motor.vv * get_physics_process_delta_time())
		if _motor.ground_normal.dot(up) > 0.4:
			normal = _motor.ground_normal
	# Follow the contact point exactly, even in fast descents. Smoothing the
	# relative height lifts the shadow off the road on takeoff and buries it on landing.
	_floor_n = (global_basis.inverse() * normal).normalized()
	_ground.position = Vector3(0, GROUND_Y / maxf(0.5, _floor_n.y) - _floor_d, 0)
	if _floor_n.distance_squared_to(Vector3.UP) > 0.00000001:
		_ground.basis = Basis(Quaternion(Vector3.UP, _floor_n))
	else:
		_ground.basis = Basis.IDENTITY
	var h: float = maxf(0.0, _floor_d)   # at rest about his ride height; more in a hop
	var k: float = 1.0 / (1.0 + maxf(0.0, h - 0.3) * 1.6)
	var glow: Color = _ring_mat.emission
	var e: float = clampf(_ring_mat.emission_energy_multiplier / RING_E, 0.4, 2.2) * (0.0 if sleeping else 1.0)
	# The chest lamp faces away from the play camera. Echo a landing pickup in
	# the existing pool of light. Ease successive scoops into one sustained glow.
	var pulse: float = 0.0 if Settings.calm_light() or sleeping else _hopper_pulse
	var rate: float = 24.0 if pulse > _pickup_glow else 6.0
	_pickup_glow = lerpf(_pickup_glow, pulse, 1.0 - exp(-rate * delta))
	var intensity: float = minf(0.96, (0.6 + 0.38 * _pickup_glow + 0.21 * _thrust) * e) * k
	_pool_mat.albedo_color = Color(glow.r * intensity, glow.g * intensity, glow.b * intensity, 1.0)
	_shade_mat.albedo_color.a = 0.5 * k
	(_ground.get_child(0) as Node3D).scale = Vector3.ONE * 1.25 * (1.0 + maxf(0.0, h - 0.3) * 0.5)
	(_ground.get_child(1) as Node3D).scale = Vector3.ONE * (1.9 + _thrust * 0.5) * (1.0 + maxf(0.0, h - 0.3) * 0.8)


## One open, shadowless surface runs down from the recessed emitter.
## The light itself and the pool on the road are still the existing pair.
func _make_plume(glow: Color) -> void:
	var plume := CylinderMesh.new()
	plume.top_radius = 0.135
	plume.bottom_radius = 0.056
	plume.height = 1.0
	plume.radial_segments = 20
	plume.rings = 0
	plume.cap_top = false
	plume.cap_bottom = false
	_plume_mat = ShaderMaterial.new()
	_plume_mat.shader = preload("res://player/lumi_plume.gdshader")
	_plume_mat.set_shader_parameter("jet", glow)
	_plume = _mi(_float, plume, _plume_mat, Vector3(0.0, 0.09, 0.0))
	_plume.name = "Thrust"
	_plume.scale.y = 0.1
	_plume.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## The lower shell and thruster are round in plan. Project their support radii
## onto the actual street normal after every pose (including crouch and idle).
## Only lift the art, leaving the player's collision shape and jump untouched.
func _clear_street() -> void:
	var xf := _root.transform * _float.transform
	var n := xf.basis.transposed() * _floor_n
	var radial := Vector2(n.x, n.z).length()
	# Dimensions from aurora.glb in the floating body's local space.
	var underside := minf(0.113 * n.y - 0.171 * radial, 0.143 * n.y - 0.27 * radial)
	var gap := xf.origin.dot(_floor_n) + _floor_d * _floor_n.y + underside
	if gap < 0.062:
		var up := maxf(0.4, _root.transform.basis.y.dot(_floor_n))
		var lift := minf(0.28, (0.062 - gap) / up)
		_float.position.y += lift
		gap += lift * up
	# Shorten the light against a slope. The cone starts 27 mm above the
	# emitter's lowest point, so this leaves a little clearance at its tip.
	_plume.visible = gap > 0.01 and not sleeping and not has_meta("lumi_silhouette")
	if _plume.visible:
		var power := clampf(_ring_mat.emission_energy_multiplier / RING_E, 0.0, 1.65)
		var length := minf((gap + 0.015) / maxf(0.5, n.y), 0.134 + 0.088 * power + 0.059 * _thrust)
		_plume.scale.y = length
		_plume.position.y = 0.14 - 0.5 * length
		_plume_mat.set_shader_parameter("jet", Color(_ring_mat.emission, power))


func _make_beacon() -> void:
	var b := Node3D.new()
	b.name = "beacon"
	b.position = BEACON_LOCAL
	_head.add_child(b)
	_anchors["beacon"] = b
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(0.55, 0.015, 0.008)
	_beacon_mat.roughness = 0.24
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.08, 0.05)
	_beacon = MeshInstance3D.new()
	_beacon.mesh = ProcMesh.sphere(0.017, 12, 6)
	_beacon.material_override = _beacon_mat
	_beacon.layers = 1 | HERO_LAYER
	_beacon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.add_child(_beacon)
	_beacon_light = OmniLight3D.new()
	_beacon_light.light_color = Color(1.0, 0.1, 0.05)
	_beacon_light.omni_range = 2.5
	_beacon_light.shadow_enabled = false
	b.add_child(_beacon_light)
	set_beacon(_beacon_amt)


## Beacon brightness (0 idle glow .. 1 flash). The game keeps it at the idle glow.
func set_beacon(amount: float) -> void:
	_beacon_amt = amount
	if _beacon_mat:
		_beacon_mat.emission_energy_multiplier = 0.85 + amount * 5.3  # the red lens stays visible at idle
		_beacon_light.light_energy = amount * 1.6
		_beacon_light.visible = amount > 0.02  # [a1] a light only while it flashes


func beacon_world() -> Vector3:
	return _head.to_global(BEACON_LOCAL)


func get_anchor(anchor: String) -> Node3D:
	return _anchors.get(anchor) as Node3D


## Eye shape by name (EYE_SHAPES) for the face shader.
func set_eye_shape(shape: String) -> void:
	var i: int = EYE_SHAPES.find(shape)
	if i >= 0 and _face_mat:
		_face_mat.set_shader_parameter("eye_shape", i)


## Quick brightening of the visor eyes (target lock).
func eye_flash(amount: float = 0.4) -> void:
	_eye_flash = maxf(_eye_flash, amount)


## Soft pop on the chest panel: the fill bar and icon flare as a pickup lands in the hopper.
func hopper_pulse(amount: float = 0.6) -> void:
	_hopper_pulse = clampf(maxf(_hopper_pulse, amount), 0.0, 1.0)


func _update_hopper(delta: float) -> void:
	if _fill_bar == null:
		return
	_hopper_pulse = maxf(0.0, _hopper_pulse - delta * 5.0)
	var p: float = _hopper_pulse
	_fill_bar.scale.y = 1.0 + p * 2.5
	_fill_bar.scale.z = 1.0 + p * 1.5
	(_fill_bar.material_override as StandardMaterial3D).emission_energy_multiplier = 2.5 + p * 7.0
	if _icon:
		_icon.modulate = _icon_color.lerp(Color(1.6, 1.8, 1.9), p * 0.8)
		_icon.scale = Vector3.ONE * (1.0 + p * 0.18)
	if _icon_mesh:
		_icon_mesh.scale = Vector3.ONE * (1.0 + p * 0.18)


func _update_beam(delta: float) -> void:
	_beam_amt = move_toward(_beam_amt, 1.0 if _beam_target != null else 0.0, delta * 8.0)
	var on: bool = _beam_amt > 0.02 and _beam_target != null
	_beam.visible = false  # no cone: the pickup is a few thin lasers (player/pickup_fx.gd)
	if not on:
		return
	var a: Vector3 = claw_point()
	var b: Vector3 = _beam_target
	var d: Vector3 = b - a
	var len_: float = maxf(d.length(), 0.05)
	var y: Vector3 = d / len_
	var x: Vector3 = y.cross(Vector3.UP if absf(y.y) < 0.95 else Vector3.RIGHT).normalized()
	var z: Vector3 = x.cross(y)
	# Cylinder top (narrow) at the claw, wide end at the target.
	var w: float = 1.35 if _beam_big else 1.0
	var basis_ := Basis(x * w, -y * len_, z * w)
	_beam.global_transform = Transform3D(basis_, a + d * 0.5)
	_beam_mat.set_shader_parameter("beam_length", len_)
	_beam_mat.set_shader_parameter("intensity", _beam_amt * (1.25 if _beam_big else 1.0))
	_spark_t -= delta
	if _spark_t <= 0.0:
		_spark_t = 0.16
		Vfx.burst("sparkle", b, VARIANTS[variant]["glow"], 0.1)
	# [scoop] The right arm aims at the target in _update_arms (_aim_pose), on its springs.


## World position just above the raised right claw (where the hologram sits).
func hand_point() -> Vector3:
	return claw_point() + global_basis.y.normalized() * 0.05  # [v6feel]


func set_scooping(active: bool) -> void:
	if active:
		_scoop_t = maxf(_scoop_t, 0.15)


# --- [scoop] The scoop, carrying and the arms --------------------------------------------------------
# Scooping is his core action, done thousands of times, so it is acted, not waved. As the scoop
# starts he draws the claw back and settles a little, then reaches. Each piece Patch takes
# (scoop_take) is one grab, timed to the pickup's flight (PickupFx): the open claw points at the
# piece and lifts with it while the beam draws it up, snaps shut as it reaches the palm, and hauls
# it in to the chest hopper while the body dips under the weight; the chest takes it with a squash
# through the body and the arm goes back out for the next. Heavier pieces (a bite of a heap, a whole
# big piece) dip deeper and pull slower; quick scooping pulls shorter. Held with nothing in reach,
# the arm sweeps slowly over the ground ahead; with a full chest it rests tucked in. Let go and the
# arms swing back to rest, a little past it, and settle.
# The scoop pose is an offset from the rest pose, on springs (_pose_r / _pose_l), so a new take, a
# release, the carry or a hop never pops, and the rest pose (idle, the run's trailing arms) is the
# same as before whenever he is not scooping. Carrying bales: the arms sway with his acceleration
# and the load comes down with a heavier step when he stops (_carry_motion).
const SCOOP_ANTIC_S := 0.1          # the draw-back before the first reach (s)
const SCOOP_GRAB_U := 0.55          # share of the pickup's flight when the piece reaches the palm (PickupFx's pull)
const SCOOP_GULP_U := 0.97          # ... and when it drops into the hopper (PickupFx pops the hopper there)
const SCOOP_SEARCH_AFTER := 0.45    # s without a take or a beam before the arm starts to search
const SCOOP_SEARCH_PERIOD := 3.2    # s for one slow sweep across and back
## Right-arm poses: x = shoulder pitch (+ raises the forearm), y = shoulder yaw (+ inward, across
## him), z = roll (+ elbow out), w = elbow (+ forearm up). The left arm mirrors y and z.
## From the play camera (behind him) an arm in front of his chest is hidden by the body: the grab
## reads as the arm out to the side, open, then a sweep in across to the hopper (_reach_out, POSE_PULL).
const POSE_COCK := Vector4(0.12, -0.3, 0.42, 0.0)       # drawn back and out a little (anticipation)
const POSE_LIFT := Vector4(-0.05, -0.35, 0.3, 0.35)     # out to the side, forearm level: lifting with the beam
const POSE_PULL := Vector4(0.35, 0.7, 0.3, -0.2)        # the claw swept in just in front of the chest hopper, clear of the body
const POSE_TUCK := Vector4(0.15, 0.45, 0.12, -0.35)     # a full chest: resting in, claw shut
const POSE_BRACE_L := Vector4(-0.42, 0.12, 0.26, -0.2)  # the left arm ready beside him
const POSE_TAKE_L := Vector4(0.05, 0.42, 0.14, -0.15)   # the left claw comes in to meet the piece
const ELBOW_R := Vector3(0.36, 0.41, -0.04)  # the right elbow in float space: aims start here
const REACH_SPOT := Vector3(0.22, -0.02, -2.0)  # where the scoop reaches with no beam (float space, on the ground)
var _pose_r := Vector4.ZERO   # sprung offset from the rest pose
var _pose_rv := Vector4.ZERO
var _pose_l := Vector4.ZERO
var _pose_lv := Vector4.ZERO
var _claw_r := Vector2(0.2, 0.0)   # claw opening (0 shut .. 1 wide) and its speed
var _claw_l := Vector2(0.2, 0.0)
var _body := Vector2.ZERO     # whole-body lean from the hover ring (_root): x forward, y to his right (rad)
var _body_v := Vector2.ZERO
var _sc_on: bool = false
var _antic: float = 0.0
var _release_t: float = 9.0   # s since the scoop was let go
var _take_t: float = 9.0      # s since the current grab began
var _take_dur: float = 0.4
var _take_w: float = 0.0
var _take_aim := REACH_SPOT   # the piece on the ground (float space), latched as the grab begins
var _take_gap: float = 0.6    # smoothed s between grabs
var _grabbed: bool = true
var _gulps: Array[Vector2] = []   # pieces on their way to the hopper: x = s left, y = weight
var _idle_scoop: float = 0.0      # s with the scoop held and nothing taken or beamed
var _search_ph: float = PI * 0.5
var _fill_ratio: float = 0.0
var _cw := Vector2.ZERO       # the load's sway on the carrying arms: x pitch, y roll
var _cw_v := Vector2.ZERO
var _cv_pos := Vector3.INF
var _cv_dt: float = 0.0
var _cv_vel := Vector3.ZERO   # his velocity in his own frame (m/s), from his position
var _cv_acc := Vector3.ZERO
var _cv_moving: bool = false


var _throw_up: bool = false   # he holds a piece ready to throw
var _throw_k: float = 0.0
var _throw_t: float = 9.0


## He draws his arm back with a piece in his claw, or puts it down again.
func throw_ready(on: bool) -> void:
	_throw_up = on
	if on:
		_body_v.x -= 0.5


## And lets it go.
func throw_now() -> void:
	_throw_up = false
	_throw_t = 0.0
	_body_v.x += 1.5
	_bob_v -= 0.5


## [scoop] Patch took a piece (Patch._take_piece): one grab. `weight` 0 (a light scrap) .. 1 (a heavy
## bite of a heap or a whole big piece). `dur` is the pickup's flight time (PickupFx.launch), so the
## claw shuts as the piece reaches it and the body takes it as it drops into the hopper. Pieces taken
## in the same pulse (Multi-Lock, a cluster) are one grab.
func scoop_take(weight: float = 0.5, dur: float = 0.4) -> void:
	var w: float = clampf(weight, 0.0, 1.0)
	dur = clampf(dur, 0.15, 2.0)
	_scoop_t = maxf(_scoop_t, 0.2)
	_idle_scoop = 0.0
	if not _gulps.is_empty() and absf(_gulps[-1].x - dur * SCOOP_GULP_U) < 0.04:
		_gulps[-1] = Vector2(_gulps[-1].x, maxf(_gulps[-1].y, w))
	elif _gulps.size() < 8:
		_gulps.append(Vector2(dur * SCOOP_GULP_U, w))
	if _take_t < 0.06:
		_take_w = maxf(_take_w, w)
		return
	if _take_t < 1.5:
		_take_gap = lerpf(_take_gap, _take_t, 0.5)
	_take_t = 0.0
	_take_dur = dur
	_take_w = w
	_grabbed = false
	_take_aim = _reach_target()


## Where the right claw reaches: the beam's target (float space), else the ground ahead.
func _reach_target() -> Vector3:
	if _beam_target != null and is_inside_tree():
		return _float.global_transform.affine_inverse() * (_beam_target as Vector3)
	return REACH_SPOT


## Out to his side and a little forward, pitched down toward the piece (`aim`): the open claw
## before a grab, seen beside his body from behind.
static func _reach_out(aim: Vector4) -> Vector4:
	return Vector4(clampf(aim.x, -0.7, 0.15) * 0.8 - 0.05, -0.45 + 0.3 * clampf(aim.y, -0.45, 0.6), 0.35, 0.1)


## The right-arm pose that points the forearm and open palm at `p` (float space).
static func _aim_pose(p: Vector3) -> Vector4:
	var d: Vector3 = p - ELBOW_R
	var flat: float = maxf(Vector2(d.x, d.z).length(), 0.05)
	return Vector4(clampf(atan2(d.y, flat), -1.2, 0.45), clampf(atan2(-d.x, -d.z), -0.45, 0.6), -0.06, 0.06)


## A damped spring step (semi-implicit, sub-stepped so a long frame cannot blow up): returns [x, v].
static func _spring4(x: Vector4, v: Vector4, to: Vector4, w: float, z: float, dt: float) -> Array:
	var n: int = maxi(1, ceili(dt * w / 0.4))
	var h: float = dt / n
	for i: int in n:
		v += ((to - x) * (w * w) - v * (2.0 * z * w)) * h
		x += v * h
	return [x, v]


static func _spring1(xv: Vector2, to: float, w: float, z: float, dt: float) -> Vector2:
	var r: Array = _spring4(Vector4(xv.x, 0, 0, 0), Vector4(xv.y, 0, 0, 0), Vector4(to, 0, 0, 0), w, z, dt)
	return Vector2((r[0] as Vector4).x, (r[1] as Vector4).x)


## The claw shuts on the piece: the weight comes onto him (he dips and pitches into it, the arm sags
## before it hauls the piece in).
func _grab(w: float) -> void:
	_claw_r.y -= 3.0
	_bob_v -= 0.2 + 0.5 * w
	_body_v.x += 0.25 + 0.45 * w
	_pose_rv.x -= 0.8 + 1.8 * w


## The piece drops into the hopper: a squash through the body as the chest takes it (PickupFx pops
## the hopper light at the same moment), and he straightens.
func _gulp(w: float) -> void:
	_bob_v -= 0.16 + 0.3 * w
	_body_v.x -= 0.15 + 0.2 * w


## The arms' rest pose (pitch, yaw inward, roll outward, elbow; the left arm mirrored by the caller):
## everything else (the scoop, carrying, the map, petting, a hop) is laid over it.
## [hero v2] Out and a little up and forward, elbows bent; [art2] they trail under way and swing
## through when he stops (_arm_lag).
func _rest_pose(left: bool) -> Vector4:
	if left:
		return Vector4(ARM_REST.x + 0.08 * sin(_t * 1.3 + 1.0) + _arm_lag * 0.9, 0.0, ARM_REST.z + 0.04 * sin(_t * 0.9 + 0.7), ARM_REST.y)
	return Vector4(ARM_REST.x + 0.08 * sin(_t * 1.3) + _arm_lag, 0.0, ARM_REST.z + 0.04 * sin(_t * 0.9), ARM_REST.y)


## Arms, claws and the scoop's body lean for this frame; returns the petting envelope (head tilt).
func _update_arms(delta: float) -> float:
	var dt: float = minf(delta, 0.1)
	var on: bool = _scoop_t > 0.0
	_scoop_t = maxf(0.0, _scoop_t - delta)
	_scoop_amt = move_toward(_scoop_amt, 1.0 if on else 0.0, delta * 5.0)
	if on and not _sc_on:
		_antic = SCOOP_ANTIC_S if _release_t > 0.3 else 0.0  # picked straight back up: no second draw-back
		_bob_v -= 0.2
		_idle_scoop = 0.0
	elif _sc_on and not on:
		_release_t = 0.0
	_sc_on = on
	_release_t += delta
	_antic = maxf(0.0, _antic - delta)
	_take_t += delta
	var u: float = _take_t / _take_dur
	if on and _beam_target == null and u >= 1.0:
		_idle_scoop += delta
	else:
		_idle_scoop = 0.0
	for i: int in range(_gulps.size() - 1, -1, -1):
		var g: Vector2 = _gulps[i]
		g.x -= delta
		if g.x <= 0.0:
			_gulps.remove_at(i)
			_gulp(g.y)
		else:
			_gulps[i] = g
	var rest_r: Vector4 = _rest_pose(false)
	var rest_l: Vector4 = _rest_pose(true)
	var to_r: Vector4 = rest_r
	var to_l: Vector4 = rest_l
	var cr: float = 0.2
	var cl: float = 0.2
	var w_r: float = 14.0
	var z_r: float = 0.8
	var w_c: float = 22.0
	var z_c: float = 0.7
	var body_to := Vector2.ZERO
	var w_b: float = 8.0
	var z_b: float = 0.6
	if on:
		var lag: Vector4 = Vector4(_arm_lag * 0.3, 0.0, 0.0, 0.0)
		var brace: Vector4 = POSE_BRACE_L + lag
		to_l = brace
		cl = 0.45
		if _antic > 0.0:
			to_r = POSE_COCK
			to_l = brace + Vector4(0.12, -0.06, 0.06, 0.12)
			cr = 0.7
			w_r = 22.0
			body_to = Vector2(-0.035, -0.01)
		elif u < SCOOP_GRAB_U:
			# Reach: the open palm points at the piece, then lifts with it as the beam draws it up.
			if u < 0.15 and _beam_target != null:
				_take_aim = _reach_target()
			var lift: float = smoothstep(0.18, SCOOP_GRAB_U, u)
			to_r = _reach_out(_aim_pose(_take_aim)).lerp(POSE_LIFT, lift * 0.6) + lag
			to_l = brace + Vector4(0.1, -0.08, 0.1, 0.0)  # the other arm swings back a little, for balance
			cr = 0.95
			w_r = 17.0
			z_r = 0.62
			body_to = Vector2(0.07 + 0.04 * _take_w, 0.035)
		elif u < 1.0:
			# Grab: the claw snaps shut on it and hauls it in to the hopper; the left claw comes to meet it.
			if not _grabbed:
				_grabbed = true
				_grab(_take_w)
			# A lone grab sweeps all the way in; a run of quick takes settles into a shorter working pump.
			var amp: float = clampf((_take_gap - 0.1) / 0.5, 0.45, 1.0)
			to_r = _reach_out(_aim_pose(_take_aim)).lerp(POSE_PULL, amp)
			to_l = brace.lerp(POSE_TAKE_L, amp * 0.8)
			cr = -0.03 if u < SCOOP_GULP_U else 0.3
			cl = 0.15
			w_r = lerpf(15.0, 10.0, _take_w * _take_w)
			if u < SCOOP_GRAB_U + 0.15:
				w_c = 55.0
				z_c = 0.45
			body_to = Vector2(0.03, 0.0)
		elif _beam_target != null or _idle_scoop < SCOOP_SEARCH_AFTER:
			# Back out, open, for the next one; with no takes, following a beam (a weld, a cinematic).
			var aim_b: Vector4 = _aim_pose(_reach_target())
			to_r = (_reach_out(aim_b) if _take_t < 1.5 else aim_b) + lag
			cr = 0.65
			w_r = 12.0
			body_to = Vector2(0.05, 0.02)
		elif _fill_ratio >= 1.0:
			to_r = POSE_TUCK
			to_l = brace.lerp(POSE_TAKE_L, 0.4)
			cr = 0.05
			cl = 0.1
			w_r = 6.0
			body_to = Vector2(0.01, 0.0)
		else:
			# Nothing in reach: a slow sweep over the ground ahead, the body following it a little.
			_search_ph += dt * TAU / SCOOP_SEARCH_PERIOD
			var sw: float = sin(_search_ph)  # 1: out at his side .. -1: in front of him
			to_r = Vector4(-0.3 + 0.05 * cos(_search_ph * 2.0), -0.2 - 0.35 * sw, 0.26 + 0.06 * sw, 0.1) + lag
			to_l = brace + Vector4(0.05 * sw, 0.0, 0.06 * sw, 0.0)
			cr = 0.55
			w_r = 6.0
			z_r = 0.95
			body_to = Vector2(0.05, 0.03 * sw)
	else:
		_search_ph = PI * 0.5  # a search starts out at his side, where the last reach was
		if _release_t < 0.9:
			w_r = 9.0  # back to rest, a little past it, and settle
			z_r = 0.45
			z_b = 0.45
	if (_press > 0.0 or _hatch_open > 0.0) and not (on or holding or carrying or Settings.reduced_motion or sleeping):
		# Elbows out, claws closed for the squeeze. Spring open at the
		# shoulders as the bale clears the rear door.
		var brace := smoothstep(0.0, 1.0, _press) * (1.0 - _hatch_open)
		var load_pose := Vector4(-0.55, 0.12, 0.71, -0.05)
		var open_pose := Vector4(0.09, -0.12, 0.96, -0.39)
		to_r = rest_r.lerp(load_pose, brace).lerp(open_pose, _hatch_open)
		to_l = rest_l.lerp(load_pose, brace).lerp(open_pose, _hatch_open)
		cr = lerpf(0.2 - 0.18 * brace, 0.86, _hatch_open)
		cl = cr
		w_r = 17.0
		body_to.x = 0.10 * brace - 0.055 * _hatch_open
	var r: Array = _spring4(_pose_r, _pose_rv, to_r - rest_r, w_r, z_r, dt)
	_pose_r = r[0]
	_pose_rv = r[1]
	var w_l: float = 12.0 if on else w_r
	r = _spring4(_pose_l, _pose_lv, to_l - rest_l, w_l, maxf(z_r, 0.6) if on else z_r, dt)
	_pose_l = r[0]
	_pose_lv = r[1]
	_claw_r = _spring1(_claw_r, cr, w_c, z_c, dt)
	_claw_r.x = clampf(_claw_r.x, -0.08, 1.1)
	_claw_l = _spring1(_claw_l, cl, 20.0, 0.75, dt)
	_claw_l.x = clampf(_claw_l.x, -0.05, 1.1)
	r = _spring4(Vector4(_body.x, _body.y, 0, 0), Vector4(_body_v.x, _body_v.y, 0, 0), Vector4(body_to.x, body_to.y, 0, 0), w_b, z_b, dt)
	_body = Vector2((r[0] as Vector4).x, (r[0] as Vector4).y).clamp(Vector2(-0.12, -0.08), Vector2(0.2, 0.08))
	_body_v = Vector2((r[1] as Vector4).x, (r[1] as Vector4).y)
	_root.rotation = Vector3(-_body.x, 0.0, -_body.y)
	var pr: Vector4 = rest_r + _pose_r
	var pl: Vector4 = rest_l + _pose_l
	_arm_r.rotation = Vector3(pr.x, pr.y, pr.z)
	_arm_l.rotation = Vector3(pl.x, -pl.y, -pl.z)
	var elbow_r: Node3D = _arm_r.get_meta("elbow")
	var elbow_l: Node3D = _arm_l.get_meta("elbow")
	elbow_r.rotation.x = pr.w
	elbow_l.rotation.x = pl.w
	_carry_motion(dt)
	_carry = move_toward(_carry, 1.0 if carrying else 0.0, delta * 5.0)
	if _carry > 0.0:
		# [v6feel] Arms up and a little out, steadying the stack; the scooping arm still does its job.
		# [scoop] The load sways on them with his acceleration (_cw).
		var ce: float = _carry * _carry * (3.0 - 2.0 * _carry)
		var up_r: float = ce * (1.0 - _scoop_amt)
		var up_l: float = ce * (1.0 - _scoop_amt * 0.7)
		# The tray centre is eight centimetres in front of the head.
		# Swing the palms into its plane, letting the elbows give on impact.
		var spread := 0.58 + 0.095 * _catch_load
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -2.77 + sin(_t * 2.4) * 0.03 + _cw.x, up_r)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -2.77 + sin(_t * 2.4 + 0.6) * 0.03 + _cw.x, up_l)
		_arm_r.rotation.y = lerpf(_arm_r.rotation.y, 0.42, up_r)
		_arm_l.rotation.y = lerpf(_arm_l.rotation.y, -0.42, up_l)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, spread + _cw.y, up_r)
		_arm_l.rotation.z = lerpf(_arm_l.rotation.z, -spread + _cw.y, up_l)
		var brace_elbow := -1.94 + 0.3 * _catch_load
		elbow_r.rotation.x = lerpf(elbow_r.rotation.x, brace_elbow, up_r)
		elbow_l.rotation.x = lerpf(elbow_l.rotation.x, brace_elbow, up_l)
	if _unload > 0.0 and not holding:
		# Keep the gesture to the sides. A station can be right in front.
		var spread := _unload * (1.0 - _scoop_amt) * 0.32
		_arm_r.rotation.z += spread
		_arm_l.rotation.z -= spread
	_hold = move_toward(_hold, 1.0 if holding else 0.0, delta * 3.0)
	if _hold > 0.0:
		var e: float = _hold * _hold * (3.0 - 2.0 * _hold)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -1.25 + sin(_t * 1.6) * 0.03, e)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, 0.35, e)
		elbow_r.rotation.x = lerpf(elbow_r.rotation.x, 0.9, e)
	var pet_e: float = _pet_env(delta)
	if pet_e > 0.0:
		# [fauna2] Petting: the right claw reaches down and forward and strokes; the left arm lifts a
		# little in sympathy, the elbow softens.
		var stroke: float = sin(_t * 5.5)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, -0.78 + stroke * 0.12, pet_e)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, -0.12 + stroke * 0.05, pet_e)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, -0.25, pet_e * 0.6)
		elbow_r.rotation.x = lerpf(elbow_r.rotation.x, 0.35 + stroke * 0.08, pet_e)
	_throw_k = move_toward(_throw_k, 1.0 if _throw_up else 0.0, delta * (7.0 if _throw_up else 3.2))
	_throw_t += delta
	if _throw_k > 0.0:
		# A throw (planet/games/throw_arm.gd): the arm drawn back over the shoulder, then swung over and down.
		var te: float = _throw_k * _throw_k * (3.0 - 2.0 * _throw_k)
		var swing: float = 0.0 if _throw_up else smoothstep(0.0, 0.13, _throw_t)
		_arm_r.rotation.x = lerpf(_arm_r.rotation.x, lerpf(-3.45, -0.75, swing), te)
		_arm_r.rotation.z = lerpf(_arm_r.rotation.z, lerpf(0.42, 0.05, swing), te)
		elbow_r.rotation.x = lerpf(elbow_r.rotation.x, lerpf(-0.75, 0.1, swing), te)
		_arm_l.rotation.x = lerpf(_arm_l.rotation.x, lerpf(-1.15, 0.35, swing), te)
	if absf(_air_arm) > 0.01 and _carry < 0.5:
		# [a1] In a hop: arms pressed down and back while he rises, floating up and out as he falls.
		var aa: float = _air_arm * (1.0 - _scoop_amt)
		_arm_r.rotation.x += -aa * 0.55 if aa > 0.0 else -aa * 0.35
		_arm_l.rotation.x += -aa * 0.55 if aa > 0.0 else -aa * 0.35
		_arm_r.rotation.z += maxf(aa, 0.0) * 0.75
		_arm_l.rotation.z -= maxf(aa, 0.0) * 0.75
		elbow_r.rotation.x = lerpf(elbow_r.rotation.x, -0.25, clampf(aa, 0.0, 1.0))
		elbow_l.rotation.x = lerpf(elbow_l.rotation.x, -0.25, clampf(aa, 0.0, 1.0))
	for f: Node3D in _claws:
		var dir: Vector2 = f.get_meta("dir")
		var open: float = _claw_r.x if float(f.get_meta("side", 1.0)) > 0.0 else _claw_l.x
		open = lerpf(open, 0.42 - 0.29 * _catch_load, _carry * (1.0 - _scoop_amt))
		open = lerpf(open, 0.95, _unload * (1.0 - _scoop_amt))
		open = lerpf(open, 0.9, _hold)
		open = lerpf(open, 0.55 + 0.15 * sin(_t * 5.5), pet_e)
		if float(f.get_meta("side", 1.0)) > 0.0:
			open = lerpf(open, 0.3 if _throw_up else 1.0, _throw_k)
		f.rotation = Vector3(-dir.y, dir.x, 0) * open * 0.6
	return pet_e


## [scoop] Carrying: his acceleration in his own frame, from his position (Patch moves him in physics
## ticks; a render frame without a move adds up until the next one), swings the load on the arms
## (_cw: lags back as he sets off, swings forward as he brakes, out in a turn), and when he comes to a
## stop with bales up the load settles through him: a deeper dip and a rock forward.
func _carry_motion(dt: float) -> void:
	if is_inside_tree():
		var gp: Vector3 = global_position
		_cv_dt += dt
		if _cv_pos == Vector3.INF:
			_cv_pos = gp
			_cv_dt = 0.0
		elif gp.distance_squared_to(_cv_pos) > 1e-10:
			var moved: Vector3 = global_transform.basis.inverse() * (gp - _cv_pos)
			moved.y = 0.0  # hops and steps are not the load swinging
			if moved.length() > 2.0 or _cv_dt > 0.25:
				_cv_acc = Vector3.ZERO  # a jump in place (a teleport, a long hitch): no swing from it
				_cv_vel = Vector3.ZERO
			else:
				var v: Vector3 = moved / maxf(_cv_dt, 0.004)
				_cv_acc = _cv_acc.lerp(((v - _cv_vel) / maxf(_cv_dt, 0.004)).limit_length(40.0), 0.5)
				_cv_vel = v
			_cv_pos = gp
			_cv_dt = 0.0
		elif _cv_dt > 0.12 and _cv_vel != Vector3.ZERO:
			_cv_acc = Vector3.ZERO
			_cv_vel = Vector3.ZERO
		_cv_acc = _cv_acc.lerp(Vector3.ZERO, clampf(dt * 3.0, 0.0, 1.0))
	var speed: float = Vector2(_cv_vel.x, _cv_vel.z).length()
	if speed > 1.2:
		_cv_moving = true
	elif _cv_moving and speed < 0.4:
		_cv_moving = false
		if _carry > 0.5:
			_bob_v -= 0.7
			_body_v.x += 0.4
			_cw_v.x += 0.9
	# + pitch swings the raised arms forward and down (braking), - back and up (setting off).
	var to := Vector2(clampf(_cv_acc.z * 0.011, -0.16, 0.16), clampf(-_cv_acc.x * 0.01, -0.12, 0.12)) * (1.0 if _carry > 0.0 else 0.0)
	var r: Array = _spring4(Vector4(_cw.x, _cw.y, 0, 0), Vector4(_cw_v.x, _cw_v.y, 0, 0), Vector4(to.x, to.y, 0, 0), 6.5, 0.4, dt)
	_cw = Vector2((r[0] as Vector4).x, (r[0] as Vector4).y).clamp(Vector2(-0.3, -0.22), Vector2(0.3, 0.22))
	_cw_v = Vector2((r[1] as Vector4).x, (r[1] as Vector4).y)


func set_fill(ratio: float, band: Array) -> void:
	if _fill_bar == null:
		return
	# Multiple pieces can land from one pulse. Avoid resending the same
	# uniforms for each of them, but keep the little bump on impact.
	var limits := Vector2(float(band[0]), float(band[1]))
	if ratio != _fill_ratio or limits != _fill_band:
		_fill_ratio = ratio
		_fill_band = limits
		_sync_fill()
	hopper_pulse(0.3)


## Switching Auto Bale at the bench can change the cue without a new pickup.
func _refresh_press_mode(open: bool) -> void:
	if not open and _fill_ratio >= _fill_band.x:
		_sync_fill()


func _on_look_settings() -> void:
	if _fill_bar != null:
		_sync_fill()


## The marks on the chest's fill bar (the bar grows from its middle, so the band has a start on
## either side). Made the first time they are wanted: a new look builds a new chest.
func _sync_fill_marks(on: bool, over: bool) -> void:
	if on and (not is_instance_valid(_over_tick) or _over_tick.get_parent() != _fill_bar.get_parent()):
		var chest := _fill_bar.get_parent() as Node3D
		var cream := Mats.lamp(Color(0.98, 0.93, 0.8), 1.4)
		_band_ticks.clear()
		for i: int in 2:
			_band_ticks.append(_mi(chest, ProcMesh.box(Vector3(0.003, 0.018, 0.005)), cream, _fill_bar.position))
		_over_tick = _mi(chest, ProcMesh.box(Vector3(0.01, 0.026, 0.006)), cream, _fill_bar.position)
		for tick: MeshInstance3D in _band_ticks + ([_over_tick] as Array[MeshInstance3D]):
			tick.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not is_instance_valid(_over_tick):
		return
	for i: int in _band_ticks.size():
		_band_ticks[i].visible = on
		_band_ticks[i].position.x = _fill_bar.position.x + 0.07 * _fill_band.x * (1.0 if i == 0 else -1.0)
	_over_tick.visible = on and over


## Both sides of the hopper show the same reading. Rebuilding a Locker look keeps the contents.
func _sync_fill() -> void:
	_fill_bar.scale.x = clampf(_fill_ratio, 0.01, 1.1)
	var m: StandardMaterial3D = _fill_bar.material_override
	var ink := LumiStyle.glow_of_model(self)
	var over: bool = false
	if _fill_ratio > _fill_band.y + 0.0001:
		var cap := Economy.stat("capacity")
		if _fill_ratio * cap > Economy.overfill_limit(cap, _fill_band.y):
			ink = FxPalette.shown(Color(1.0, 0.3, 0.25))
			over = true
	elif _fill_ratio >= _fill_band.x and not Pace.automatic_press():
		ink = FxPalette.shown(Color(1.0, 0.8, 0.3))
	m.emission = ink
	var shapes: bool = Settings.show_shapes()
	_sync_fill_marks(shapes, over)
	for gauge: ShaderMaterial in [_hatch_screen, _vent]:
		gauge.set_shader_parameter("band_mark", _fill_band.x if shapes else 0.0)
		gauge.set_shader_parameter("over_mark", 1.0 if shapes and over else 0.0)
	_hatch_screen.set_shader_parameter("gauge_color", m.emission)
	_hatch_screen.set_shader_parameter("fill", clampf(_fill_ratio, 0.0, 1.0))
	_vent.set_shader_parameter("gauge_color", m.emission)
	_vent.set_shader_parameter("fill", clampf(_fill_ratio, 0.0, 1.0))


## [film-weight] The opening film's antenna whip (story/intro.gd, the landing on Verdance): the
## antenna tipped about its root, in radians (0, 0 = at rest). Only the film calls it.
func film_antenna(pitch: float, roll: float = 0.0) -> void:
	if _antenna == null:
		return
	var b := Basis.from_euler(Vector3(pitch, 0.0, roll))
	_antenna.transform = _antenna_rest * Transform3D(b, ANTENNA_ROOT - b * ANTENNA_ROOT)


func shudder(duration: float = 0.3) -> void:
	_shudder = duration


func squash(amount: float) -> void:
	if Settings.reduced_motion:
		return
	_bob_v -= clampf(absf(amount), 0.0, 0.6) * 1.1  # [art2] a push down into the body spring (was a linear dip)


## The tray has actually caught the bale. Both arms give under the weight and the
## hover motor kicks once to compensate. Several catches in a tick share the stroke.
func bale_seated(size: float) -> void:
	if Settings.reduced_motion or sleeping:
		return
	var heft := smoothstep(0.18, 0.9, size)
	_catch_load = maxf(_catch_load, lerpf(0.55, 1.0, heft))
	_bob_v = maxf(-1.25, _bob_v - 0.86 * _catch_load)
	_nod_v = maxf(-2.1, _nod_v - 1.4 * _catch_load)
	_cw_v.x = minf(1.7, _cw_v.x + _catch_load)
	_fin_v.x = maxf(-6.0, _fin_v.x - 3.2 * _catch_load)


## A real handoff lightens the hopper or tray. A fast conveyor can take
## several cubes during a stroke. Only the first starts a recoil.
func load_released(size: float) -> void:
	if Settings.reduced_motion or sleeping or _unload_age < 0.42:
		return
	_unload_age = 0.0
	_unload_weight = lerpf(0.6, 1.0, smoothstep(0.18, 0.9, size))
	_bob_v = minf(0.92, _bob_v + 0.68 * _unload_weight)
	_fin_v.x = minf(5.0, _fin_v.x + 2.8 * _unload_weight)


## [lumi-motion] A held crouch, k 0..1, that the caller drives every frame (the rockets' boarding): the
## body squashes down on its spring, the hover sinks and he noses down a little. Stops asking -> he
## eases back up within about a quarter second. Safe with the parent Patch disabled.
var _crouch_want: float = 0.0
var _crouch_amt: float = 0.0
var _crouch_age: float = 1.0
func crouch(k: float) -> void:
	_crouch_want = clampf(k, 0.0, 1.0)
	_crouch_age = 0.0


## [v11jump] Take-off: a two-frame crouch, the thruster ring flares, then he stretches while `air`.
func hop(amount: float = 1.0) -> void:
	air = true
	if Settings.reduced_motion:
		return
	_thrust = clampf(amount, 0.0, 1.0)
	_crouch_t = 0.07
	_sq_v -= 10.0 * amount
	_fin_v.x -= 5.0 * amount   # the fin dips with the crouch, then whips back as he goes up
	_flash = maxf(_flash, 0.5 * amount)


## [v11jump] Landing (k 0..1 by how hard): squash, then the spring settles him.
func land(k: float = 1.0) -> void:
	air = false
	_crouch_t = 0.0
	if Settings.reduced_motion:
		return
	_thrust = maxf(_thrust, 0.7 * clampf(k, 0.0, 1.0))
	_sq_v -= lerpf(26.0, 46.0, clampf(k, 0.0, 1.0))
	_dip = clampf(_dip + 0.03 * k, 0.0, 0.05)
	# [a1] The landing goes through him: the head dips after the body, the arms drop and swing, the fin whips.
	_nod_v -= lerpf(1.5, 3.5, clampf(k, 0.0, 1.0))
	_arm_v += lerpf(2.0, 4.5, clampf(k, 0.0, 1.0))
	_fin_v.x -= lerpf(6.0, 12.0, clampf(k, 0.0, 1.0))


func look_toward(world_pos: Variant) -> void:
	if world_pos == null:
		_head_yaw_target = 0.0
		_look_target = Vector2.ZERO
		return
	var local: Vector3 = global_transform.affine_inverse() * (world_pos as Vector3)
	var yaw: float = atan2(-local.x, -local.z)
	_head_yaw_target = clampf(yaw * 0.5, -0.45, 0.45)
	# Eyes stay facing forward; only the head turns (a hint of eye shift for life).
	_look_target = Vector2(clampf(-yaw * 0.3, -0.2, 0.2), 0.0)


## [fauna2] Pet an animal for `duration` seconds: claw reach and stroke, head tilt.
func pet_reach(duration: float = 2.4) -> void:
	_pet_dur = maxf(duration, 0.5)
	_pet_t = _pet_dur


func is_petting() -> bool:
	return _pet_t > 0.0


## 0..1 envelope of the petting pose (eases in over 0.3 s, out over the last 0.45 s).
func _pet_env(delta: float) -> float:
	if _pet_t <= 0.0:
		return 0.0
	_pet_t = maxf(0.0, _pet_t - delta)
	var into: float = clampf((_pet_dur - _pet_t) / 0.3, 0.0, 1.0)
	var out: float = clampf(_pet_t / 0.45, 0.0, 1.0)
	var e: float = minf(into, out)
	return e * e * (3.0 - 2.0 * e)


## Eyelid closure (0 open .. 1 shut) at blink phase time t: fast ease-in close, hold, ease-out open.
static func blink_curve(t: float) -> float:
	if t < 0.0 or t > BLINK_LEN:
		return 0.0
	if t < BLINK_CLOSE:
		var a: float = t / BLINK_CLOSE
		return a * a
	if t < BLINK_CLOSE + BLINK_HOLD:
		return 1.0
	var b: float = 1.0 - (t - BLINK_CLOSE - BLINK_HOLD) / BLINK_OPEN
	return b * b * (3.0 - 2.0 * b)


func set_happy(amount: float) -> void:
	_happy_target = clampf(amount, 0.0, 1.0)


func flash() -> void:
	_flash = 1.0


func set_rust(_amount: float) -> void:
	pass  # Wear comes from the worn-paint shader; colorways are swapped with set_variant().


func press(t: float) -> void:
	_press = clampf(t, 0.0, 1.0)


func open_hatch(t: float) -> void:
	_hatch_open = clampf(t, 0.0, 1.0)
	if _hatch:
		_hatch.rotation.x = -_hatch_open * 1.3


## Pressing a bale (player/lumi_squeeze.gd), last of all, on top of the pose and the face.
var bale_act := LumiSqueeze.new()
const HOVER_LIGHT_AT := Vector3(0, 0.12, -0.3)
func _apply_squeeze(delta: float, calm: bool) -> void:
	var busy := maxf(maxf(clampf(_speed_ratio * 1.5, 0.0, 1.0), _scoop_amt), maxf(maxf(_carry, _hold), 1.0 if air else 0.0))
	bale_act.tick(delta, busy)
	var awake := 1.0 - _sleep_amt
	_face_mat.set_shader_parameter("strain", bale_act.strain * awake)
	_face_mat.set_shader_parameter("relief", bale_act.relief * awake)
	_face_mat.set_shader_parameter("sigh", bale_act.sigh * awake)
	if calm or not bale_act.active():
		_idl_hover.position = HOVER_LIGHT_AT
		return
	var p := bale_act.now
	# Hunkered down, the lamp under him would sink into the road and leave it dark: hold it up.
	_idl_hover.position = HOVER_LIGHT_AT + Vector3(0, maxf(0.0, -_bob - float(p["y"])), 0)
	_float.position.y += p["y"]
	_float.position.z += p["z"]  # it starts at 0 every frame
	_float.rotation += Vector3(p["pitch"], p["yaw"], p["roll"])
	_head.rotation += Vector3(p["head_pitch"], p["head_yaw"], p["head_roll"])
	_arm_r.rotation.z += p["arms"]
	_arm_l.rotation.z -= p["arms"]
	var sq: float = p["squash"]
	_root.scale *= Vector3(1.0 - sq * 0.5, 1.0 + sq, 1.0 - sq * 0.5)


## Dancing (player/lumi_dance.gd), over everything else: LumiMoves' channels, the yaw he dances at and
## how much of it shows. Nobody asks for a while (a film took over): it fades out by itself.
var _dance := PackedFloat32Array()
var _dance_face: float = 0.0
var _dance_w: float = 0.0
var _dance_age: float = 9.0
var _dance_props: LumiProps
func dance_pose(pose: PackedFloat32Array, face: float, weight: float) -> void:
	_dance = pose
	_dance_face = face
	_dance_w = weight
	_dance_age = 0.0


## What he holds for this step (LumiMoves.STEPS; "" = nothing).
func dance_prop(kind: String) -> void:
	if _dance_props == null:
		if kind == "":
			return
		_dance_props = LumiProps.new()
		_float.add_child(_dance_props)
	_dance_props.ask(kind)


## A claw's palm in the world, its fingers along -Z.
func grip(right: bool) -> Transform3D:
	var wrist: Node3D = (_arm_r if right else _arm_l).get_meta("wrist")
	return wrist.global_transform.orthonormalized() * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.05))


func _apply_dance(delta: float, calm: bool) -> void:
	_dance_age += delta
	if _dance_age > 0.1:
		_dance_w = move_toward(_dance_w, 0.0, delta * 5.0)
		dance_prop("")
	var w := 0.0 if calm else _dance_w
	if w > 0.0:
		var d := _dance
		var yaw := wrapf(_dance_face + d[LumiMoves.YAW], -PI, PI) * w
		_float.position += Basis(Vector3.UP, yaw) * Vector3(d[LumiMoves.X], 0, d[LumiMoves.Z]) * w + Vector3(0, d[LumiMoves.Y] * w, 0)
		_float.rotation += Vector3(d[LumiMoves.PITCH] * w, yaw, d[LumiMoves.ROLL] * w)
		_head.rotation = _head.rotation.lerp(Vector3(d[LumiMoves.H_PITCH], d[LumiMoves.H_YAW], d[LumiMoves.H_ROLL]), w)
		var sq := d[LumiMoves.SQUASH] * w
		_root.scale *= Vector3(1.0 - sq * 0.5, 1.0 + sq, 1.0 - sq * 0.5)
		_idl_hover.position = HOVER_LIGHT_AT + Vector3(0, maxf(0.0, -d[LumiMoves.Y] * w), 0)
		_dance_arm(_arm_r, LumiMoves.R0, 1.0, w)
		_dance_arm(_arm_l, LumiMoves.L0, -1.0, w)
		for f: Node3D in _claws:
			var dir: Vector2 = f.get_meta("dir")
			var open := d[LumiMoves.CLAW_R if float(f.get_meta("side", 1.0)) > 0.0 else LumiMoves.CLAW_L]
			f.rotation = f.rotation.lerp(Vector3(-dir.y, dir.x, 0) * open * 0.6, w)
		var smile := smoothstep(0.3, 0.7, w)
		_dance_face_key("relief", d[LumiMoves.SHUT] * smile)
		_dance_face_key("strain", d[LumiMoves.EFFORT] * smile)
		_dance_face_key("happy", d[LumiMoves.HAPPY] * smile)
		_dance_face_key("smile", smile)
		_face_mat.set_shader_parameter("look", _look * (1.0 - w))
	if _dance_props and (w > 0.0 or not _dance_props.empty()):
		_dance_props.tick(delta, self)


func _dance_face_key(key: String, v: float) -> void:
	_face_mat.set_shader_parameter(key, maxf(float(_face_mat.get_shader_parameter(key)), v))


func _dance_arm(arm: Node3D, at: int, side: float, w: float) -> void:
	arm.rotation = arm.rotation.lerp(Vector3(_dance[at], _dance[at + 1] * side, _dance[at + 2] * side), w)
	var elbow: Node3D = arm.get_meta("elbow")
	elbow.rotation.x = lerpf(elbow.rotation.x, _dance[at + 3], w)


# --- [idle] Idle life ---------------------------------------------------------------------------
# Pose offsets for standing still, asked for by player/lumi_idle.gd (Patch ticks it; so does the hero
# studio). _apply_idle runs last in _process and adds to the pose everything above set this frame.
# The layer only shows while he stands free: moving, a hop, the scoop, a load, the map, petting or
# a frame without a request (a film, photo mode) fade it out within about 0.2 s, never a pop.
## Every fidget the model knows; idle_kinds() leaves out the ones this build cannot do.
const IDLE_KINDS: Array[String] = ["shake", "hopper", "claws", "fin", "shift"]
enum Idl { GATE, RELAX, SINK, PITCH, YAW, BODY, LOOK_W, EYE_X, EYE_Y, AMT, DROWSY, LID, NOD, N }
var _idl_to := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
var _idl_now := PackedFloat32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
var _idl_age: float = 9.0     # seconds since LumiIdle last asked for a pose
var _idl_gate: float = 0.0    # 0..1, the whole layer
var _idl_kind: String = ""
var _idl_phase: float = 0.0   # seconds into the fidget (runs on between requests)
var _idl_kicked: bool = false
var _idl_wake_t: float = -1.0
var _idl_wake_k: float = 0.0
var _idl_pool: float = 1.0
var _idl_pool_c := Color.BLACK
var _idl_hover: OmniLight3D
var _idl_hover_e: float = 0.0


## How much of the idle layer shows, 0..1 (LumiIdle eases it out while he is busy). The model has
## its own gate on top (no request, moving, a hop, a load...): the smaller of the two counts.
func idle_weight(w: float) -> void:
	_idl_age = 0.0
	_idl_to[Idl.GATE] = clampf(w, 0.0, 1.0)


## Settled stance: relax 0..1 (arms nearer his sides, elbows straighter), sink: body height (m).
func idle_settle(relax: float, sink: float) -> void:
	_idl_age = 0.0
	_idl_to[Idl.RELAX] = relax
	_idl_to[Idl.SINK] = sink


## Idle gaze: head = (pitch, yaw relative to the body, unused), body_yaw: how far the body has
## turned after it, weight: how much of the head it takes from look_toward, eyes: the face's look.
func idle_look(head: Vector3, body_yaw: float, weight: float, eyes: Vector2) -> void:
	_idl_age = 0.0
	_idl_to[Idl.PITCH] = head.x
	_idl_to[Idl.YAW] = head.y
	_idl_to[Idl.BODY] = body_yaw
	_idl_to[Idl.LOOK_W] = weight
	_idl_to[Idl.EYE_X] = eyes.x
	_idl_to[Idl.EYE_Y] = eyes.y


## One fidget (IDLE_KINDS) at `amount` 0..1 (its ease in / out), `phase` seconds into it. "" = none.
func idle_pose(kind: String, amount: float, phase: float = 0.0) -> void:
	_idl_age = 0.0
	if kind == "":
		_idl_to[Idl.AMT] = 0.0  # the last one fades out as it was
		return
	if kind != _idl_kind:
		_idl_kind = kind
		_idl_kicked = false
	_idl_phase = phase
	_idl_to[Idl.AMT] = amount


## Drowsy 0..1 (head droop, ring and glow dimmed, arms hang), lid: eyes this far shut (slow blinks
## included), nod: extra head pitch of a nod (rad, down is negative).
func idle_drowse(amount: float, lid: float, nod: float) -> void:
	_idl_age = 0.0
	_idl_to[Idl.DROWSY] = amount
	_idl_to[Idl.LID] = lid
	_idl_to[Idl.NOD] = nod


## Woken from a doze (k 0..1 by how deep): the body spring pops, the head comes up, the fin flicks
## and the arms twitch out; it all settles in about half a second.
func idle_wake(k: float) -> void:
	var s: float = clampf(k, 0.0, 1.0)
	_idl_wake_k = maxf(_idl_wake_k if _idl_wake_t >= 0.0 else 0.0, s)
	_idl_wake_t = 0.0
	_bob_v += 0.5 * s
	_nod_v += 2.4 * s
	_fin_v.x += 5.0 * s


## The fidgets this build can play: the flick needs the fin, a held prop keeps that claw busy.
func idle_kinds() -> Array[String]:
	var out: Array[String] = []
	for k: String in IDLE_KINDS:
		if (k == "fin" and _fin_pivot == null) or (k == "claws" and _holo != null) or (k == "hopper" and _case != null):
			continue
		out.append(k)
	return out


## 0..1 for how much of the idle layer shows (tests, the studio).
func idle_amount() -> float:
	return minf(_idl_gate, _idl_now[Idl.GATE])


func _apply_idle(delta: float) -> void:
	_idl_age += delta
	_idl_phase += delta
	var free: bool = _idl_age < 0.25 and not air and _speed_ratio < 0.06 and _scoop_amt < 0.05 and _carry < 0.05 \
		and _hold < 0.05 and _pet_t <= 0.0 and _beam_target == null
	_idl_gate = move_toward(_idl_gate, 1.0 if free else 0.0, delta * (4.0 if free else 6.0))
	var k: float = 1.0 - exp(-delta * 25.0)  # smooths the 60 Hz requests at any frame rate
	for i: int in Idl.N:
		_idl_now[i] = lerpf(_idl_now[i], _idl_to[i], k)
	var w: float = 0.0
	if _idl_wake_t >= 0.0:
		_idl_wake_t += delta
		w = _idl_wake_k * smoothstep(0.0, 0.08, _idl_wake_t) * (1.0 - smoothstep(0.12, 0.7, _idl_wake_t))
		if _idl_wake_t > 0.7:
			_idl_wake_t = -1.0
	_idle_pool(delta)
	var n: PackedFloat32Array = _idl_now
	var g: float = minf(_idl_gate, n[Idl.GATE]) * (1.0 - _dance_w)
	if g <= 0.0 and w <= 0.0:
		return
	g = g * g * (3.0 - 2.0 * g)
	var elbow_r: Node3D = _arm_r.get_meta("elbow")
	var elbow_l: Node3D = _arm_l.get_meta("elbow")
	# Settled, and more so drowsy: the arms hang lower and nearer his sides, the body a little lower.
	# (The forearms are modelled pointing forward: + pitch on shoulder or elbow lifts the claw.)
	var relax: float = (n[Idl.RELAX] + n[Idl.DROWSY] * 0.8) * g
	_arm_r.rotation.x -= 0.05 * relax
	_arm_l.rotation.x -= 0.05 * relax
	_arm_r.rotation.z -= 0.05 * relax
	_arm_l.rotation.z += 0.05 * relax
	elbow_r.rotation.x -= 0.12 * relax
	elbow_l.rotation.x -= 0.12 * relax
	_float.position.y += (n[Idl.SINK] - 0.014 * n[Idl.DROWSY]) * g
	var pitch: float = (n[Idl.SINK] * 2.5 - 0.14 * n[Idl.DROWSY] + n[Idl.NOD]) * g
	# The idle gaze takes the head over from look_toward; the body turns part of the way under it.
	var lw: float = n[Idl.LOOK_W] * g
	if lw > 0.0:
		_head.rotation.y = lerp_angle(_head.rotation.y, n[Idl.YAW], lw)
		pitch += n[Idl.PITCH] * lw
		_float.rotation.y += n[Idl.BODY] * lw
		_glance = 0.0  # it replaces the random glances (_weight) while it shows
		_glance_t = maxf(_glance_t, 0.6)
	_head.rotation.x += pitch
	var eyes: Vector2 = _look.lerp(Vector2(n[Idl.EYE_X], n[Idl.EYE_Y]), lw)
	var a: float = n[Idl.AMT] * g
	if a > 0.0005 and _idl_kind != "":
		eyes = _idle_fidget(_idl_kind, _idl_phase, a, eyes)
	if w > 0.0:
		_arm_r.rotation.z += 0.16 * w
		_arm_l.rotation.z -= 0.16 * w
		_arm_r.rotation.x += 0.12 * w
		_arm_l.rotation.x += 0.12 * w
		_idle_claws(true, 0.35 * w)
		_idle_claws(false, 0.35 * w)
	_face_mat.set_shader_parameter("look", eyes)
	var d: float = n[Idl.DROWSY] * g
	if d > 0.0:
		_ring_mat.emission_energy_multiplier *= lerpf(1.0, 0.5, d)
		for key: String in ["glow", "glow_soft"]:
			if _mats.has(key):
				(_mats[key] as StandardMaterial3D).emission_energy_multiplier *= lerpf(1.0, 0.8, d)
		_face_mat.set_shader_parameter("energy", float(_face_mat.get_shader_parameter("energy")) * lerpf(1.0, 0.82, d))
		if _fin_pivot:
			_fin_pivot.rotation.x -= 0.12 * d
		if d > 0.25:
			_blink_timer = maxf(_blink_timer, 0.3)  # the slow blinks (LID) stand in for the crisp ones
	var lid: float = n[Idl.LID] * g
	if lid > 0.0:
		_face_mat.set_shader_parameter("blink", maxf(float(_face_mat.get_shader_parameter("blink")), lid))


## The ground pool and the hover lamp follow the ring down as he gets drowsy, and fade (not snap)
## when he dozes off or wakes (_update_ground turns the pool off at once while sleeping).
func _idle_pool(delta: float) -> void:
	if _pool_mat == null:
		return
	# Live hover-colour edits in the Locker recolour the ring without rebuilding the model.
	if _idl_hover.light_color != _ring_mat.emission:
		_idl_hover.light_color = _ring_mat.emission
	var lamp: float = lerpf(1.0, 0.45, _idl_now[Idl.DROWSY] * idle_amount())
	_idl_hover.light_energy = _idl_hover_e * lamp * lerpf(0.4, 1.0, _idl_pool) * (1.0 + 0.22 * _thrust)
	var c: Color = _pool_mat.albedo_color
	if sleeping:
		if idle_amount() <= 0.0 and _idl_pool >= 1.0:
			return  # asleep in a film: as before
		_idl_pool = move_toward(_idl_pool, 0.0, delta * 0.7)
		c = _idl_pool_c
	else:
		_idl_pool = move_toward(_idl_pool, 1.0, delta * 2.0)
		var dim: float = lerpf(1.0, 0.5, _idl_now[Idl.DROWSY] * idle_amount())
		c = Color(c.r * dim, c.g * dim, c.b * dim, 1.0)
		_idl_pool_c = c
	_pool_mat.albedo_color = Color(c.r * _idl_pool, c.g * _idl_pool, c.b * _idl_pool, 1.0)


## Opens (+) or closes (-) one claw's fingers on top of their pose this frame.
func _idle_claws(right: bool, add: float) -> void:
	var wrist: Node3D = _arm_r.get_meta("wrist")
	for f: Node3D in _claws:
		if (f.get_parent() == wrist) == right:
			var dir: Vector2 = f.get_meta("dir")
			f.rotation += Vector3(-dir.y, dir.x, 0) * add * 0.6


## A smooth 0..1..0 hump between t0 and t1 (flat ends, so it never kicks).
static func _idle_bump(t: float, t0: float, t1: float) -> float:
	var s: float = clampf((t - t0) / maxf(t1 - t0, 0.001), 0.0, 1.0)
	return 16.0 * s * s * (1.0 - s) * (1.0 - s)


## One fidget at amount a (eased by LumiIdle), t seconds in. Returns the face's look.
func _idle_fidget(kind: String, t: float, a: float, eyes: Vector2) -> Vector2:
	var elbow_r: Node3D = _arm_r.get_meta("elbow")
	match kind:
		"shake":
			# Dust-off: a short dip, then a quick twist-and-roll shimmy that dies away; the head and
			# the fin follow a beat late, the arms flick out and the claws spread.
			var u: float = maxf(t - 0.12, 0.0)
			var dec: float = exp(-u * 2.6) * smoothstep(0.0, 0.08, u)
			var ph: float = TAU * 5.5 * u
			_float.position.y += (-0.01 * _idle_bump(t, 0.0, 0.3) + 0.006 * _idle_bump(t, 0.15, 0.7)) * a
			_float.rotation.y += sin(ph) * 0.11 * dec * a
			_float.rotation.z += sin(ph + 0.5) * 0.04 * dec * a
			_head.rotation.y += sin(ph - 0.8) * 0.07 * dec * a
			_head.rotation.z += sin(ph - 1.0) * 0.1 * dec * a
			_arm_r.rotation.z += (0.14 + sin(ph - 1.2) * 0.06 * dec) * a
			_arm_l.rotation.z -= (0.14 + sin(ph - 1.2) * 0.06 * dec) * a
			_idle_claws(true, 0.35 * a)
			_idle_claws(false, 0.35 * a)
			if _fin_pivot:
				_fin_pivot.rotation.z += sin(ph - 1.5) * 0.25 * dec * a
		"hopper":
			# A look down at the chest hopper: the head dips and tilts, the body curls over it a
			# little, the left claw comes up to the plate and taps it once.
			_head.rotation.x -= 0.42 * a
			_head.rotation.z += 0.1 * smoothstep(0.7, 1.3, t) * a
			_head.rotation.y += 0.08 * a
			_float.rotation.x -= 0.05 * a
			eyes += Vector2(0.0, -0.18) * a
			var tap: float = _idle_bump(t, 1.2, 1.5)
			_arm_l.rotation.x += (0.6 - 0.12 * tap) * a
			_arm_l.rotation.z += 0.3 * a
			_idle_claws(false, -0.1 * a)
		"claws":
			# The right claw comes up in front of him and flexes, open and shut twice, watched closely.
			_arm_r.rotation.x += 0.65 * a
			_arm_r.rotation.z -= 0.2 * a
			elbow_r.rotation.x += 0.3 * a
			_head.rotation.y -= 0.26 * a
			_head.rotation.x -= 0.1 * a
			_head.rotation.z -= 0.06 * a
			eyes += Vector2(0.12, -0.06) * a
			var flex: float = 0.5 - 0.5 * cos(TAU * (t - 0.45) / 0.6) if t > 0.45 and t < 1.65 else 0.0
			_idle_claws(true, (0.8 * flex - 0.1) * a)
			_idle_claws(false, 0.25 * flex * a)
		"fin":
			# A flick of the fin with a small toss of the head, like shaking off a drop.
			if not _idl_kicked and t >= 0.12:
				_idl_kicked = true
				_fin_v += Vector2(-6.0, 2.5)
			_head.rotation.x += 0.07 * _idle_bump(t, 0.0, 0.45) * a
			_head.rotation.z -= 0.06 * _idle_bump(t, 0.05, 0.55) * a
			_float.position.y += 0.006 * _idle_bump(t, 0.0, 0.5) * a
		"shift":
			# Settling his weight on the hover: up a little and over to one side, then back down.
			var s: float = sin(TAU * t / 1.6)
			_float.position.y += 0.01 * _idle_bump(t, 0.0, 1.6) * a
			_float.rotation.z += 0.045 * s * a
			_head.rotation.z -= 0.03 * sin(TAU * t / 1.6 - 0.6) * a
			_arm_r.rotation.x += 0.05 * sin(TAU * t / 1.6 - 1.0) * a
			_arm_l.rotation.x -= 0.05 * sin(TAU * t / 1.6 - 1.0) * a
	return eyes
