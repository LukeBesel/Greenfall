class_name PartDetector
extends Node3D
## Patch's part detector. Beeps faster and blinks a red lamp as he closes in on a buried robot
## part; near it, the lens readout shows the signal's rarity color. Interact to dig it up.

signal readout_changed(text: String, color: Color, strength: float)

var patch: Node3D
var field: HexField
var target: int = -1
var strength: float = 0.0  # 0..1 signal strength
var identified: bool = false  # close enough to show rarity and distance
var digging: float = 0.0

var _dig_tween: Tween
var _cfg: Dictionary
var _beep_timer: float = 0.0
var _sound_t: float = 0.0  # [v2feel] time to the next audible beep
const SOUND_NEAR_M: float = 3.0  # [v4calm] the beep is heard only this close to the part
const SOUND_GAP_S: float = 2.0  # [v4calm] shortest gap between audible beeps (was 0.45)
const SOUND_DB: float = -24.0  # [v4calm] quiet
var _flash: float = 0.0
## [X020] Digging is not part of the game (Lucas, 15 Dec). Kept as a switch only for old tests.
static var DIGGING: bool = false


func _ready() -> void:
	# Keep old field data readable. Only developer probes poll buried points.
	# [X020] No digging (Lucas, 15 Dec): the detector never listens, even with --detector-on.
	set_process(false)
	_cfg = Economy.parts.get("detector", {})


func range_m() -> float:
	# Base 16 m lives in data/patch.json; the Detector Coil upgrade and Research mods scale it.
	var r: float = Economy.stat("detector_range")
	return r if r > 0.0 else float(_cfg.get("range", 16.0))


func _process(delta: float) -> void:
	if patch == null or field == null:
		return
	# [hero] The red lamp is the model's head-mounted beacon (PatchModel.set_beacon): it rides the
	# head through every animation instead of floating at a fixed spot on Patch.
	_flash = maxf(0.0, _flash - delta * 9.0)
	var model: Variant = patch.get("model")
	if model is PatchModel:
		(model as PatchModel).set_beacon(_flash)
	if digging > 0.0:
		return
	identified = false
	if not active():  # [onboard] quiet during the restart checklist: one new thing at a time
		target = -1
		strength = 0.0
		readout_changed.emit("", Color.WHITE, 0.0)
		return
	var r: float = range_m()
	target = field.nearest_part(patch.global_position, r)
	if target < 0:
		strength = 0.0
		readout_changed.emit("", Color.WHITE, 0.0)
		return
	var d: float = field.part_distance(target, patch.global_position)  # [orbB] along the ground (flat: x/z)
	var sig: float = float(Economy.rarity(field.part_rarity[target]).get("signal", 1.0))
	strength = clampf(1.0 - d / (r * sig), 0.0, 1.0)
	var interval: float = lerpf(float(_cfg.get("max_interval", 1.4)), float(_cfg.get("min_interval", 0.08)), pow(strength, 1.6))
	_beep_timer -= delta
	if _beep_timer <= 0.0:
		_beep_timer = interval
		_flash = 1.0
		# [v2feel] Owner item 32: the lamp's beep played nonstop (the globe always has a part in
		# range). Far off the lamp only blinks; it beeps once Lumi is homing in, and never faster
		# than SOUND_GAP_S.
		# [v4calm] Owner item 50: still too much. Silent unless Lumi is right on it (SOUND_NEAR_M),
		# one soft beep per SOUND_GAP_S at most.
		if beep_allowed(d, _sound_t):
			_sound_t = SOUND_GAP_S
			Audio.play("detector", lerpf(1.0, 1.2, strength), SOUND_DB, 0.0)
	_sound_t = maxf(0.0, _sound_t - delta)
	var rar: Dictionary = Economy.rarity(field.part_rarity[target])
	var text: String = ""
	var col := Color(0.55, 0.9, 1.0)
	identified = d < 4.0
	if identified:
		# [onboard] "BURIED PART" says what the signal is (it read "SIGNAL 62%", unexplained).
		text = tr("BURIED PART  %s  ·  %.1f m") % [tr(str(rar.get("name", "?"))).to_upper(), d]
		col = UITheme.rarity_color(field.part_rarity[target])
	elif strength > 0.0:
		text = tr("BURIED PART  ·  SIGNAL %d%%") % int(strength * 100.0)
	readout_changed.emit(text, col, strength)


## [v4calm] An audible beep: only within SOUND_NEAR_M, and once the gap timer has run out.
static func beep_allowed(dist_m: float, gap_left: float) -> bool:
	return dist_m <= SOUND_NEAR_M and gap_left <= 0.0


## [onboard] The detector listens once the restart checklist is done (dev: --detector-on).
static func active() -> bool:
	return int(GameState.flags.get("tutorial_step", 0)) >= Tutorial.STEPS.size() or DevHooks.has("detector-on")


## A reading worth calling out in the default HUD. Carrying or reaching
## for a bale takes priority over digging on the same interaction button.
static func strong_signal(p: Patch) -> bool:
	if not DIGGING:
		return false  # [X020] no signal, so no "Follow the signal" hint, lesson or HUD find line
	if p == null or not p.carried.is_empty() or p.prompt == "pick_up" or not active():
		return false
	var det := p.detector
	return det != null and det.field != null and det.strength >= 0.5 and det.digging <= 0.0 \
		and det.target >= 0 and det.target < det.field.part_found.size() and det.field.part_found[det.target] == 0


func can_dig() -> bool:
	if not DIGGING:
		return false  # [X020]
	if target < 0 or digging > 0.0:
		return false
	return field.part_distance(target, patch.global_position) <= float(_cfg.get("dig_range", 1.4))  # [orbB]


## The same clock drives the readout, the three taps and the actual find.
func dig_progress() -> float:
	if digging <= 0.0 or not _dig_tween or not _dig_tween.is_valid():
		return 0.0
	return clampf(_dig_tween.get_total_elapsed_time() / digging, 0.0, 1.0)


## Starts digging; calls back on_found(part_index) when done.
func dig(on_found: Callable) -> void:
	if not can_dig():
		return
	var idx: int = target
	digging = float(_cfg.get("dig_time", 1.3))
	var p: Vector3 = field.part_pos[idx]
	Audio.play("dig", 1.0, -6.0)
	var tw := create_tween()
	_dig_tween = tw
	for k: int in 3:
		tw.tween_callback(func() -> void:
			Vfx.burst("soil", p + Vector3(0, 0.05, 0), Color(0.42, 0.34, 0.27))
			Audio.play("dig", randf_range(0.9, 1.1), -9.0)
			if patch.model and patch.model.has_method("shudder"):
				patch.model.shudder(0.15))
		tw.tween_interval(digging / 3.0)
	tw.tween_callback(func() -> void:
		digging = 0.0
		field.part_found[idx] = 1
		target = -1
		strength = 0.0
		identified = false
		readout_changed.emit("", Color.WHITE, 0.0)
		on_found.call(idx))
