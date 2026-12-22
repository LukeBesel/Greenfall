class_name QualityUpscale
extends RefCounted
## High and Ultra on a Mac: 3D is drawn smaller and MetalFX rebuilds the full-size picture from the
## last frames, in place of Godot's TAA. At 1080p High on an M5 that took a quarter off the frame
## with the same picture (docs/PERFORMANCE.md, `--perf-split`). Other presets, other renderers and
## graphics cards without it keep what Settings.apply_display chose.

const SCALE: Array[float] = [1.0, 1.0, 0.67, 0.77]  # by preset; 1 = off
const MIN_SCALE: float = 0.4  # MetalFX takes a third at the least


static func wanted(quality: int, supported: bool) -> bool:
	return supported and SCALE[clampi(quality, 0, 3)] < 1.0


## The 3D scale for a preset on top of the player's own render scale.
static func scale_for(quality: int, render_scale: float) -> float:
	return clampf(SCALE[clampi(quality, 0, 3)] * render_scale, MIN_SCALE, 1.0)


static func supported() -> bool:
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	return rd != null and RenderingServer.get_current_rendering_method() == "forward_plus" and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_TEMPORAL)


## Now, and after every settings change (Settings puts its own scale back first).
static func follow() -> void:
	if DisplayServer.get_name() == "headless":
		return
	apply()
	if not Settings.changed.is_connected(_later):
		Settings.changed.connect(_later)


static func _later() -> void:
	apply.call_deferred()


static func apply() -> void:
	var vp: Viewport = Settings.get_tree().root
	if not wanted(Settings.quality, supported()):
		if vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_METALFX_TEMPORAL:
			Settings.apply_display()
		return
	put(vp)


static func put(vp: Viewport) -> void:
	vp.use_taa = false  # MetalFX smooths edges itself
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL
	vp.scaling_3d_scale = scale_for(Settings.quality, Settings.render_scale)
