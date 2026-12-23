class_name LowSaves
extends RefCounted
## Low only: work the graphics chip is spared, each saving under a name of its own so that it can be
## measured alone. `--no-low-NAME` puts the full version back for a run; `--low-split`
## (tools/low_split.gd) switches them one at a time in the running game. The other presets save nothing.
## Shaders read the global value `low_saves` (project.godot, [shader_globals]): one bit a name.

const NAMES: Array[String] = ["aniso", "ground", "ring", "sky", "facades", "relief"]
const BITS: Dictionary = {"ground": 1, "sky": 2, "facades": 4, "relief": 8}  # the names a shader looks at

static var held: Dictionary = {}  # names put back while the game runs (tools/low_split.gd)
static var bits: int = 0          # what the shaders were told last


static func on(name: String) -> bool:
	return Settings.quality == Settings.Quality.LOW and not held.has(name) and not DevHooks.has("no-low-" + name)


## With every other preset setting (Settings.apply_render_quality), and after `held` changed.
static func apply(vp: Viewport) -> void:
	bits = 0
	for name: String in BITS:
		if on(name):
			bits |= int(BITS[name])
	RenderingServer.global_shader_parameter_set(&"low_saves", bits)
	if vp:
		# Ground, road and walls are looked at along the surface, where each read of a texture costs up
		# to this many.
		vp.anisotropic_filtering_level = Viewport.ANISOTROPY_2X if on("aniso") else Viewport.ANISOTROPY_4X
