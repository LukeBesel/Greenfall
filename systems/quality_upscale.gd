class_name QualityUpscale
extends RefCounted
## High and Ultra on a Mac: 3D is drawn smaller and MetalFX sharpens it up to full size; SMAA
## (Settings.apply_render_quality) smooths the edges. Never the temporal kind, nor TAA: both need
## motion vectors, and with those Godot builds a second, much larger set of every shader. That was
## 230 s of a first launch instead of 67 s (docs/PERFORMANCE.md). Other presets, other renderers and
## graphics cards without it keep what Settings.apply_display chose.

const SCALE: Array[float] = [1.0, 1.0, 0.77, 0.85]  # by preset; 1 = off
const MIN_SCALE: float = 0.4


static func wanted(quality: int, supported: bool) -> bool:
	return supported and SCALE[clampi(quality, 0, 3)] < 1.0


## The 3D scale for a preset on top of the player's own render scale.
static func scale_for(quality: int, render_scale: float) -> float:
	return clampf(SCALE[clampi(quality, 0, 3)] * render_scale, MIN_SCALE, 1.0)


static func supported() -> bool:
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	return rd != null and RenderingServer.get_current_rendering_method() == "forward_plus" and rd.has_feature(RenderingDevice.SUPPORTS_METALFX_SPATIAL)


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
		if vp.scaling_3d_mode == Viewport.SCALING_3D_MODE_METALFX_SPATIAL:
			Settings.apply_display()
		return
	put(vp)


static func put(vp: Viewport) -> void:
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_SPATIAL
	vp.scaling_3d_scale = scale_for(Settings.quality, Settings.render_scale)
