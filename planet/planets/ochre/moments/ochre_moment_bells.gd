extends OchreMoment
## "The glass bells": a glass-maker's furnace on free ground north-east of the smelter stack. Lumi
## scoops coloured sand, tips it into the furnace, blows a bell in exactly that colour and hangs it on
## the hook he likes. Six bells are six parts.
## The rules at the furnace: what Lumi holds goes in; with empty hands E blows. A hung bell rings.
## With a bell in hand a taken hook swaps, so the finished row can be changed for good.
##
## Saved in state(): tray and pot = up to two sands, held = the bell in hand ({} none),
## hooks = six bells, blown = how many so far. A bell is {"m": [sands], "s": shape}.

enum Sand { RED, GREEN, BLUE, SALT }

const HOOKS: int = 6
const TINTS: Array[Color] = [Color(0.86, 0.17, 0.08), Color(0.12, 0.66, 0.38), Color(0.08, 0.24, 0.86), Color(0.7, 0.86, 0.8)]
const HEAPS: Array[Color] = [Color(0.56, 0.2, 0.12), Color(0.3, 0.47, 0.36), Color(0.17, 0.25, 0.5), Color(0.93, 0.91, 0.87)]
const CLEAR := Color(0.95, 0.96, 0.92)     # salt on salt: glass with no colour
const AMBER := Color(0.96, 0.6, 0.08)      # iron and copper
const VIOLET := Color(0.5, 0.15, 0.72)     # iron and cobalt
const TEAL := Color(0.04, 0.6, 0.74)       # copper and cobalt
## What the marker leads to, bell by bell.
const RECIPES: Array = [[Sand.RED], [Sand.BLUE, Sand.SALT], [Sand.RED, Sand.GREEN], [Sand.GREEN], [Sand.RED, Sand.BLUE], [Sand.GREEN, Sand.BLUE]]

## Outside of each bell from its crown (y 0) down to its lip: (radius, y) in metres. Big ones sound low.
const SHAPES: Array = [
	[Vector2(0.07, 0.0), Vector2(0.24, -0.06), Vector2(0.33, -0.28), Vector2(0.37, -0.55), Vector2(0.45, -0.8), Vector2(0.6, -0.96)],
	[Vector2(0.07, 0.0), Vector2(0.3, -0.08), Vector2(0.45, -0.3), Vector2(0.46, -0.48), Vector2(0.36, -0.68), Vector2(0.27, -0.76)],
	[Vector2(0.07, 0.0), Vector2(0.18, -0.05), Vector2(0.22, -0.3), Vector2(0.21, -0.65), Vector2(0.24, -0.92), Vector2(0.33, -1.04)],
	[Vector2(0.07, 0.0), Vector2(0.28, -0.05), Vector2(0.47, -0.16), Vector2(0.58, -0.31), Vector2(0.64, -0.42), Vector2(0.67, -0.47)],
	[Vector2(0.06, 0.0), Vector2(0.11, -0.14), Vector2(0.24, -0.32), Vector2(0.35, -0.5), Vector2(0.33, -0.66), Vector2(0.24, -0.76)],
	[Vector2(0.06, 0.0), Vector2(0.17, -0.04), Vector2(0.25, -0.16), Vector2(0.27, -0.3), Vector2(0.31, -0.42), Vector2(0.39, -0.5)]]
const NOTES: Array[int] = [0, 4, 7, 2, 9, 12]   # semitones over the lowest, one pentatonic scale
const VOICE: String = "ochre_glass_bell"

# Where things stand, in the base's frame.
const YARD := Vector2(35.0, -42.0)
const OVEN := Vector2(26.0, -36.0)
const FRAME := Vector2(37.5, -52.5)
const BINS: Array[Vector2] = [Vector2(18.5, -48.0), Vector2(38.0, -30.5), Vector2(50.0, -36.0), Vector2(51.5, -49.0)]

const HOOK_X: Array[float] = [-4.8, -3.15, -1.5, 1.5, 3.15, 4.8]
const CHAIN: Array[float] = [0.45, 0.7, 0.4, 0.6, 0.38, 0.62]
const BEAM_Y: float = 3.75
const NOZZLE := Vector3(2.05, 2.75, 1.75)  # in the furnace's frame: the air pipe a bell grows on
const FRONT := Vector3(0.0, 0.0, 3.0)       # before the furnace's window
const BLOW_S: float = 4.2
const TIMBER: String = "paint:#4a3b2e"

var _busy: bool = false       # a bell is growing or flying
var _oven: Node3D
var _fire: ShaderMaterial
var _lamp: OmniLight3D
var _row_lamp: OmniLight3D
var _frame: Node3D
var _hook_n: Array[Node3D] = []
var _bell_n: Array = []         # Node3D or null, one a hook
var _spots: Array[MeshInstance3D] = []
var _bins: Array[Node3D] = []
var _hand: Node3D             # what Lumi carries, over his head
var _swing: Array = []         # Tween or null, one a hook
var _wind_s: float = 8.0
var _near_hook: int = -1
var _dusk: float = -1.0


func base() -> int:
	return 6


func parts() -> int:
	return HOOKS


func plan() -> void:
	keep_free("yard", on_ground(YARD.x, YARD.y), Vector2(20.0, 16.0))


# --- Colour ----------------------------------------------------------------------------------------

## The glass that comes of one or two sands. The order does not matter; twice the same is a deeper glass.
static func mix(sands: Array) -> Color:
	if sands.is_empty():
		return CLEAR
	var a: int = int(sands[0])
	if sands.size() == 1:
		return TINTS[a]
	var b: int = int(sands[1])
	if a == b:
		return CLEAR if a == Sand.SALT else Color(TINTS[a].r * TINTS[a].r, TINTS[a].g * TINTS[a].g, TINTS[a].b * TINTS[a].b)
	if a == Sand.SALT or b == Sand.SALT:
		return TINTS[b if a == Sand.SALT else a].lerp(Color.WHITE, 0.5)
	if a + b == Sand.RED + Sand.GREEN:
		return AMBER
	return VIOLET if a + b == Sand.RED + Sand.BLUE else TEAL


## The last two sands that went in are the ones that count.
static func pour(pot: Array, sands: Array) -> Array:
	var all_in: Array = pot + sands
	return all_in.slice(maxi(all_in.size() - 2, 0))


# --- What the save has ------------------------------------------------------------------------------

func _st() -> Dictionary:
	var s: Dictionary = state()
	for k: String in ["tray", "pot"]:
		if not s.has(k):
			s[k] = []
	if not s.has("held"):
		s["held"] = {}
	if not s.has("hooks"):
		s["hooks"] = [{}, {}, {}, {}, {}, {}]
	return s


func _hung() -> int:
	return (_st()["hooks"] as Array).filter(func(b: Dictionary) -> bool: return not b.is_empty()).size()


func _holds() -> bool:
	return not (_st()["held"] as Dictionary).is_empty()


# --- Where the marker goes -------------------------------------------------------------------------

func target() -> Variant:
	if not built or is_done() or _oven == null:
		return null
	var s: Dictionary = _st()
	if _holds():
		for i: int in HOOKS:
			if (s["hooks"][i] as Dictionary).is_empty():
				return _under(i)
		return _under(0)
	var tray: Array = s["tray"]
	if tray.is_empty() and (_busy or not (s["pot"] as Array).is_empty()):
		return _oven.global_transform * FRONT
	var bin: int = _next_sand(tray)
	return _oven.global_transform * FRONT if bin < 0 else _bins[bin].global_transform * Vector3(0, 0, 2.2)


## The sand still missing for the bell the marker has in mind, -1: go to the furnace. A tray filled
## to the player's own taste is never sent back.
func _next_sand(tray: Array) -> int:
	var left: Array = (RECIPES[_hung() % RECIPES.size()] as Array).duplicate()
	for c: Variant in tray:
		if not left.has(int(c)):
			return -1
		left.erase(int(c))
	return -1 if left.is_empty() else int(left[0])


func wants_press() -> bool:
	return not _busy


func _under(i: int) -> Vector3:
	return _frame.global_transform * Vector3(HOOK_X[i], 0.0, 0.4)


func finish_all() -> void:
	var s: Dictionary = _st()
	s["tray"] = []
	s["pot"] = []
	s["held"] = {}
	for i: int in HOOKS:
		s["hooks"][i] = {"m": (RECIPES[i] as Array).duplicate(), "s": i}
	s["blown"] = HOOKS
	set_count(HOOKS)


# --- Building ----------------------------------------------------------------------------------------

func build() -> void:
	_busy = false
	_near_hook = -1
	_dusk = -1.0
	_hook_n.clear()
	_bell_n = [null, null, null, null, null, null]
	_swing = [null, null, null, null, null, null]
	_spots.clear()
	_bins.clear()
	_hand = null
	_make_voice()
	var way: Transform3D = on_ground(YARD.x, YARD.y)
	_oven = put(Node3D.new(), _facing(OVEN, on_ground(YARD.x, YARD.y - 3.0).origin))
	_build_oven()
	_frame = put(Node3D.new(), _facing(FRAME, _oven.global_position))
	_build_frame()
	for i: int in BINS.size():
		_bins.append(put(Node3D.new(), _facing(BINS[i], way.origin)))
		_build_bin(i)
	for i: int in HOOKS:
		_show_bell(i)
	_show_hand()
	_show_fire(0.0)
	tend(all.land.focus.global_position if is_instance_valid(all.land.focus) else Vector3.ZERO)
	if int(_st().get("said", 0)) < 1 and count() == 0:
		_st()["said"] = 1
		say(tr("B shift had a glass oven here. Four sands, and any colour you like."))


func clear() -> void:
	super.clear()
	_oven = null
	_frame = null
	_hand = null
	_busy = false
	set_physics_process(false)


func _facing(at: Vector2, to: Vector3) -> Transform3D:
	var here: Transform3D = on_ground(at.x, at.y)
	return ground_xf(here.origin, to - here.origin)


func _build_oven() -> void:
	var m: MeshInstance3D = kit(1, _oven_parts)
	_wear(m, {"brick": OchreSites.mat("stack_brick")})
	_oven.add_child(m)
	solid(_oven.global_transform * Transform3D(Basis(), Vector3(0.1, 0, -0.05)), Vector3(4.9, 2.2, 2.9))
	_fire = ShaderMaterial.new()
	_fire.shader = load(OchreMoments.DIR + "ochre_moment_bells_fire.gdshader")
	var pane := QuadMesh.new()
	pane.size = Vector2(0.72, 0.62)
	var w := MeshInstance3D.new()
	w.mesh = pane
	w.material_override = _fire
	w.position = Vector3(0, 1.32, 1.67)
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_oven.add_child(w)
	_lamp = _omni(_oven, Vector3(0, 1.4, 2.3), 6.0)
	use_at(_oven.global_transform * Transform3D(Basis(), FRONT), _oven_words, _use_oven, 3.4)


static func _oven_parts(b: KitMesh.Builder) -> void:
	b.cyl("concrete", 1.95, 0.5, KitMesh.xf(Vector3(0, -0.22, 0)), 0.05, 10)
	# The brick body: a drum that closes into a dome round the flue.
	var wall := PackedVector3Array([Vector3(1.42, 0.24, 1), Vector3(1.4, 1.55, 0)])
	for k: int in range(1, 7):
		var a: float = PI * 0.5 * k / 6.5
		wall.append(Vector3(1.4 * cos(a), 1.55 + 1.05 * sin(a), 0))
	b.add("brick", KitMesh.lathe(wall, 22))
	for y: float in [0.5, 1.5]:
		b.add("dark_steel", KitMesh.bevel_cylinder(1.45, 0.12, 0.02, 22), KitMesh.xf(Vector3(0, y, 0)))
	b.cyl("rusty", 0.27, 1.9, KitMesh.xf(Vector3(0, 2.45, 0)), 0.03, 14)
	b.cyl("dark_steel", 0.33, 0.1, KitMesh.xf(Vector3(0, 3.3, 0)), 0.02, 14)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.48, 0, 1), Vector3(0.46, 0.05, 1), Vector3(0, 0.26, 0)]), 14), KitMesh.xf(Vector3(0, 4.55, 0)))
	for k: int in 3:
		var a: float = TAU * k / 3.0
		b.rod("dark_steel", Vector3(cos(a) * 0.24, 4.3, sin(a) * 0.24), Vector3(cos(a) * 0.36, 4.57, sin(a) * 0.36), 0.02, 5)
	# The mouth: a brick porch with an iron frame round the window, and the shelf before it.
	for x: float in [-0.52, 0.52]:
		b.box("brick", Vector3(0.3, 1.5, 0.6), KitMesh.xf(Vector3(x, 0.98, 1.35)), 0.03)
		b.box("dark_steel", Vector3(0.08, 0.74, 0.08), KitMesh.xf(Vector3(x * 0.76, 1.32, 1.68)), 0.015)
	b.box("brick", Vector3(1.34, 0.3, 0.6), KitMesh.xf(Vector3(0, 1.8, 1.35)), 0.04)
	b.box("brick", Vector3(0.8, 0.78, 0.5), KitMesh.xf(Vector3(0, 0.62, 1.33)), 0.02)
	b.box("dark_steel", Vector3(0.78, 0.7, 0.05), KitMesh.xf(Vector3(0, 1.32, 1.62)), 0.01)
	for y: float in [0.98, 1.66]:
		b.box("dark_steel", Vector3(0.88, 0.08, 0.08), KitMesh.xf(Vector3(0, y, 1.68)), 0.015)
	b.box("steel", Vector3(1.25, 0.06, 0.5), KitMesh.xf(Vector3(0, 0.86, 1.88)), 0.015)
	for x: float in [-0.5, 0.5]:
		b.rod("dark_steel", Vector3(x, 0.84, 2.05), Vector3(x, 0.45, 1.6), 0.03, 6)
	# The air pump and the pipe a bell is blown on.
	b.box("dark_steel", Vector3(0.8, 0.1, 1.1), KitMesh.xf(Vector3(2.05, 0.08, 0.2)), 0.02)
	b.add("paint:accent", KitMesh.bevel_cylinder(0.33, 0.9, 0.05, 16), KitMesh.xf(Vector3(2.05, 0.48, -0.25), Vector3(90, 0, 0)))
	b.add("steel", KitMesh.bevel_cylinder(0.2, 0.12, 0.02, 14), KitMesh.xf(Vector3(2.05, 0.48, 0.64), Vector3(90, 0, 0)))
	b.tube("steel", PackedVector3Array([Vector3(2.05, 0.7, 0.2), Vector3(2.05, 3.1, 0.2), Vector3(2.05, 3.25, 0.4), Vector3(2.05, 3.25, 1.55), Vector3(2.05, 3.1, NOZZLE.z), Vector3(2.05, NOZZLE.y, NOZZLE.z)]), 0.05, 8)
	b.cyl("dark_steel", 0.085, 0.16, KitMesh.xf(Vector3(NOZZLE.x, NOZZLE.y - 0.03, NOZZLE.z)), 0.015, 10)
	b.rod("dark_steel", Vector3(2.05, 2.3, 0.2), Vector3(2.05, 3.2, 1.0), 0.025, 6)
	b.rod("dark_steel", Vector3(1.3, 1.5, 0.2), Vector3(2.05, 1.5, 0.2), 0.03, 6)
	# Blowing irons in their rack, and a few spare bricks.
	for z: float in [-0.7, 0.9]:
		b.rod("dark_steel", Vector3(-1.95, 0, z), Vector3(-1.95, 1.35, z), 0.04, 6)
	b.rod("dark_steel", Vector3(-1.95, 1.2, -0.7), Vector3(-1.95, 1.2, 0.9), 0.035, 6)
	for k: int in 4:
		b.rod("steel", Vector3(-2.2, 0.02, -0.45 + k * 0.36), Vector3(-1.84, 1.75, -0.4 + k * 0.33), 0.025, 6)
	for k: int in 7:
		@warning_ignore("integer_division")
		b.box("brick", Vector3(0.24, 0.12, 0.42), KitMesh.xf(Vector3(-1.72 + 0.27 * (k % 3), 0.33 + 0.125 * (k / 3), -1.05 + 0.03 * (k % 2)), Vector3(0, 4.0 * (k % 3), 0)), 0.012)


func _build_frame() -> void:
	_frame.add_child(kit(2, _frame_parts))
	for x: float in [-6.2, 0.0, 6.2]:
		solid(_frame.global_transform * Transform3D(Basis(), Vector3(x, 0, 0)), Vector3(0.5, BEAM_Y + 0.3, 1.5))
	var hook: MeshInstance3D = kit(3, _hook_parts)
	for i: int in HOOKS:
		var n := Node3D.new()
		n.position = Vector3(HOOK_X[i], BEAM_Y - 0.16, 0)
		_frame.add_child(n)
		var links: MeshInstance3D = hook if i == 0 else hook.duplicate()
		links.scale.y = CHAIN[i] / 0.5
		n.add_child(links)
		_hook_n.append(n)
		use_at(_frame.global_transform * Transform3D(Basis(), Vector3(HOOK_X[i], 0, 0.4)), _hook_words.bind(i), _use_hook.bind(i), 3.0)
		var spot := MeshInstance3D.new()
		var q := PlaneMesh.new()
		q.size = Vector2.ONE
		spot.mesh = q
		var sm := ShaderMaterial.new()
		sm.shader = load(OchreMoments.DIR + "ochre_moment_bells_spot.gdshader")
		spot.material_override = sm
		spot.visible = false
		_frame.add_child(spot)
		_spots.append(spot)
	_row_lamp = _omni(_frame, Vector3(0, 2.2, 1.3), 9.0)


## Three trestles of old sleepers with steel shoes, and one long beam that has weathered grey.
static func _frame_parts(b: KitMesh.Builder) -> void:
	for x: float in [-6.2, 0.0, 6.2]:
		for z: float in [-0.75, 0.75]:
			b.box(TIMBER, Vector3(0.24, 3.95, 0.22), KitMesh.xf(Vector3(x, 1.86, z * 0.56), Vector3(-signf(z) * 10.5, 0, 0)), 0.03)
			b.box("rusty", Vector3(0.36, 0.34, 0.36), KitMesh.xf(Vector3(x, 0.1, z * 1.02)), 0.03)
		b.box(TIMBER, Vector3(0.14, 0.2, 1.2), KitMesh.xf(Vector3(x + 0.18, 1.35, 0)), 0.025)
		b.box("dark_steel", Vector3(0.3, 0.42, 0.44), KitMesh.xf(Vector3(x, BEAM_Y - 0.02, 0)), 0.02)
		for s: float in [-1.0, 1.0]:
			if absf(x + s) < 6.3:
				b.rod("dark_steel", Vector3(x, 2.75, 0), Vector3(x + s * 0.95, BEAM_Y - 0.14, 0), 0.045, 6)
	b.box("paint:#5e5348", Vector3(6.7, 0.32, 0.3), KitMesh.xf(Vector3(-3.35, BEAM_Y, 0), Vector3(0, 0, 0.3)), 0.035)
	b.box("paint:#564a3f", Vector3(6.7, 0.32, 0.3), KitMesh.xf(Vector3(3.35, BEAM_Y, 0), Vector3(0, 0, -0.4)), 0.035)
	for x: float in HOOK_X:
		b.box("rusty", Vector3(0.1, 0.36, 0.34), KitMesh.xf(Vector3(x, BEAM_Y, 0)), 0.012)


## A chain half a metre long with a hook on its end, from the beam down.
static func _hook_parts(b: KitMesh.Builder) -> void:
	for k: int in 6:
		b.box("dark_steel", Vector3(0.055 if k % 2 == 0 else 0.02, 0.085, 0.02 if k % 2 == 0 else 0.055), KitMesh.xf(Vector3(0, -0.04 - k * 0.067, 0)), 0.008)
	b.tube("steel", PackedVector3Array([Vector3(0, -0.38, 0), Vector3(0.05, -0.43, 0), Vector3(0.045, -0.49, 0), Vector3(0, -0.52, 0), Vector3(-0.045, -0.48, 0)]), 0.013, 6)


func _build_bin(i: int) -> void:
	var n: Node3D = _bins[i]
	n.add_child(kit(10 + i, _bin_parts))
	var heap := MeshInstance3D.new()
	heap.mesh = _heap_mesh(i)
	heap.material_override = _sand_mat()
	n.add_child(heap)
	solid(n.global_transform * Transform3D(Basis(), Vector3(0, 0, -0.1)), Vector3(3.3, 0.9, 2.7))
	# A round of finished glass on the post shows what this sand makes.
	var disc := MeshInstance3D.new()
	disc.mesh = _cached("disc", func() -> Mesh: return OchreProps._prim_mesh(KitMesh.lathe(PackedVector3Array([Vector3(0, -0.035, 0), Vector3(0.3, -0.03, 0), Vector3(0.36, 0, 0), Vector3(0.3, 0.03, 0), Vector3(0, 0.035, 0)]), 26), Vector3.ZERO))
	disc.material_override = glass(mix([i]))
	disc.transform = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(-1.62, 1.98, 1.22))
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(disc)
	use_at(n.global_transform * Transform3D(Basis(), Vector3(0, 0, 2.2)), _bin_words.bind(i), _scoop.bind(i), 3.2)


static func _bin_parts(b: KitMesh.Builder) -> void:
	for k: int in 3:
		var y: float = 0.12 + k * 0.29
		b.box(TIMBER, Vector3(3.3, 0.27, 0.2), KitMesh.xf(Vector3(0.03 * (k - 1), y, -1.25)), 0.03)
		for x: float in [-1.55, 1.55]:
			b.box(TIMBER, Vector3(0.2, 0.27, 2.5 - 0.22 * k), KitMesh.xf(Vector3(x, y, 0.0 - 0.1 * k)), 0.03)
	for p: Vector2 in [Vector2(-1.7, -1.3), Vector2(1.7, -1.3), Vector2(1.7, 0.7)]:
		b.box("rusty", Vector3(0.12, 1.25, 0.12), KitMesh.xf(Vector3(p.x, 0.45, p.y)), 0.015)
	# The post with the sample ring.
	b.rod("rusty", Vector3(-1.62, -0.2, 1.22), Vector3(-1.62, 1.6, 1.22), 0.045, 8)
	b.tube("dark_steel", _hoop(Vector3(-1.62, 1.98, 1.22), 0.375), 0.028, 6)
	# The shovel in the heap.
	b.rod(TIMBER, Vector3(0.75, 0.55, 0.25), Vector3(1.05, 1.65, 0.55), 0.026, 6)
	b.box("steel", Vector3(0.26, 0.4, 0.03), KitMesh.xf(Vector3(0.68, 0.42, 0.2), Vector3(15, 10, -15)), 0.01)


static func _hoop(at: Vector3, r: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k: int in 21:
		out.append(at + Vector3(sin(TAU * k / 20.0), cos(TAU * k / 20.0), 0) * r)
	return out


## Loose sand banked into its bay, run out a little at the open side.
static func _heap_mesh(i: int) -> ArrayMesh:
	return _cached("heap%d" % i, func() -> Mesh:
		var noise := FastNoiseLite.new()
		noise.seed = 61 + i
		noise.frequency = 0.55
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var w: int = 22
		var d: int = 22
		for z: int in d + 1:
			for x: int in w + 1:
				var p := Vector2(lerpf(-1.5, 1.5, float(x) / w), lerpf(-1.2, 2.25, float(z) / d))
				var out: float = maxf(p.y, 0.0) / (1.75 + noise.get_noise_1d(p.x * 2.0 + 40.0) * 0.5)
				out += pow(absf(p.x) / 1.5, 2.0) * 0.3 * smoothstep(0.6, 1.5, p.y)
				var h: float = 1.02 * (1.0 - pow(absf(p.x) / 1.9, 1.7) * 0.75) * (1.0 - pow(out, 1.15)) * (1.0 - 0.3 * smoothstep(0.2, 1.2, -p.y))
				h += noise.get_noise_2d(p.x * 2.0, p.y * 2.0) * 0.09 * clampf(h * 3.0, 0.0, 1.0)
				h = maxf(h, -0.3)
				st.set_color(HEAPS[i].darkened(0.12 + 0.22 * noise.get_noise_2d(p.x * 6.0 + 9.0, p.y * 6.0)))
				st.add_vertex(Vector3(p.x, h, p.y))
		for z: int in d:
			for x: int in w:
				var a: int = z * (w + 1) + x
				for k: int in [a, a + 1, a + w + 1, a + 1, a + w + 2, a + w + 1]:
					st.add_index(k)
		st.generate_normals()
		return st.commit())


static func _sand_mat() -> StandardMaterial3D:
	return KitMesh.cached("ochre_bells_sand", func() -> Resource:
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.albedo_texture = AssetLib.tex("sand_01", "diff")
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * 0.7
		m.albedo_color = Color(1.35, 1.4, 1.5)
		m.roughness = 0.95
		m.metallic_specular = 0.2
		return m) as StandardMaterial3D


static func _cached(key: String, make: Callable) -> Mesh:
	return KitMesh.cached("ochre_bells_" + key, make) as Mesh


static func _wear(mi: MeshInstance3D, own: Dictionary) -> void:
	for s: int in mi.mesh.get_surface_count():
		var key: String = (mi.mesh as ArrayMesh).surface_get_name(s)
		if own.has(key):
			mi.set_surface_override_material(s, own[key])


func _omni(parent: Node3D, at: Vector3, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.shadow_enabled = false
	l.light_energy = 0.0
	l.visible = false
	parent.add_child(l)
	return l


# --- Glass --------------------------------------------------------------------------------------------

## Thick glass of this colour: one pass draws its far wall, the next its near one.
static func glass(tint: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(OchreMoments.DIR + "ochre_moment_bells_glass.gdshader")
	var skin := ShaderMaterial.new()
	skin.shader = load(OchreMoments.DIR + "ochre_moment_bells_shine.gdshader")
	skin.render_priority = 1
	m.next_pass = skin
	for x: ShaderMaterial in [m, skin]:
		x.set_shader_parameter("tint", tint)
	return m


static func _set_glass(bell: Node3D, key: String, v: float) -> void:
	var m: ShaderMaterial = (bell.get_node("Glass") as MeshInstance3D).material_override
	m.set_shader_parameter(key, v)
	(m.next_pass as ShaderMaterial).set_shader_parameter(key, v)


## A bell with its crown at the origin, an iron cap and a clapper on a cord.
func _bell(b: Dictionary) -> Node3D:
	var s: int = int(b["s"]) % SHAPES.size()
	var n := Node3D.new()
	var g := MeshInstance3D.new()
	g.name = "Glass"
	g.mesh = _cached("bell%d" % s, func() -> Mesh: return OchreProps._prim_mesh(KitMesh.lathe(_wall(SHAPES[s]), 30), Vector3.ZERO))
	g.material_override = glass(mix(b["m"]))
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(g)
	var low: float = (SHAPES[s][5] as Vector2).y
	var iron: MeshInstance3D = kit(30 + s, func(k: KitMesh.Builder) -> void:
		k.cyl("dark_steel", 0.085, 0.07, KitMesh.xf(Vector3(0, -0.015, 0)), 0.015, 12)
		k.rod("dark_steel", Vector3(0, 0.04, 0), Vector3(0, 0.12, 0), 0.018, 6)
		k.rod("dark_steel", Vector3.ZERO, Vector3(0, low * 0.82, 0), 0.008, 5)
		k.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0, -0.06, 0), Vector3(0.045, -0.04, 0), Vector3(0.06, 0, 0), Vector3(0.045, 0.04, 0), Vector3(0, 0.06, 0)]), 12), KitMesh.xf(Vector3(0, low * 0.85, 0))))
	iron.name = "Iron"
	n.add_child(iron)
	return n


## The closed section of a bell: up its outside, down its inside, round its thick lip.
static func _wall(shape: Array) -> PackedVector3Array:
	const THICK := 0.04
	var line := PackedVector2Array()
	for i: int in shape.size() - 1:
		for k: int in 4:
			line.append((shape[i] as Vector2).cubic_interpolate(shape[i + 1], shape[maxi(i - 1, 0)], shape[mini(i + 2, shape.size() - 1)], k / 4.0))
	line.append(shape[shape.size() - 1])
	var out := PackedVector3Array()
	for i: int in range(line.size() - 1, -1, -1):
		out.append(Vector3(line[i].x, line[i].y, 0))
	out.append(Vector3(0, line[0].y + 0.01, 0))
	out.append(Vector3(0, line[0].y - THICK, 0))
	for i: int in range(1, line.size()):
		out.append(Vector3(maxf(line[i].x - THICK, 0.02), line[i].y - THICK * (1.0 - float(i) / line.size()), 0))
	var lip: Vector2 = line[line.size() - 1]
	out.append(Vector3(lip.x - THICK * 0.5, lip.y - 0.022, 0))
	out.append(Vector3(lip.x, lip.y, 0))
	return out


# --- What is shown ------------------------------------------------------------------------------------

func _show_bell(i: int) -> void:
	if _bell_n[i] != null:
		(_bell_n[i] as Node3D).queue_free()
		_bell_n[i] = null
	var b: Dictionary = _st()["hooks"][i]
	_spots[i].visible = false
	if b.is_empty():
		return
	var n: Node3D = _bell(b)
	n.position.y = -CHAIN[i] - 0.1
	_hook_n[i].add_child(n)
	_bell_n[i] = n
	(_spots[i].material_override as ShaderMaterial).set_shader_parameter("tint", mix(b["m"]))
	_dusk = -1.0  # light and glow are set anew


## Over Lumi's head: the tray with its sands, or the bell.
func _show_hand() -> void:
	if _hand != null:
		_hand.queue_free()
		_hand = null
	var s: Dictionary = _st()
	if _busy or (not _holds() and (s["tray"] as Array).is_empty()):
		set_physics_process(false)
		return
	_hand = Node3D.new()
	add_child(_hand)
	if _holds():
		var bell: Node3D = _bell(s["held"])
		bell.position.y = -(SHAPES[int(s["held"]["s"]) % SHAPES.size()][5] as Vector2).y + 0.02
		_hand.add_child(bell)
	else:
		_hand.add_child(kit(40, _tray_parts))
		var tray: Array = s["tray"]
		for k: int in tray.size():
			var pile := MeshInstance3D.new()
			pile.mesh = _pinch(int(tray[k]))
			pile.material_override = _sand_mat()
			pile.position = Vector3(0.0 if tray.size() == 1 else -0.19 + 0.38 * k, 0.045, 0)
			_hand.add_child(pile)
	set_physics_process(true)
	_physics_process(0.0)
	_hand.reset_physics_interpolation()


static func _tray_parts(b: KitMesh.Builder) -> void:
	b.box("steel", Vector3(0.86, 0.03, 0.56), KitMesh.xf(Vector3(0, 0.02, 0)), 0.01)
	for z: float in [-0.28, 0.28]:
		b.box("steel", Vector3(0.9, 0.11, 0.025), KitMesh.xf(Vector3(0, 0.06, z), Vector3(signf(z) * 14, 0, 0)), 0.008)
	for x: float in [-0.44, 0.44]:
		b.box("steel", Vector3(0.025, 0.11, 0.58), KitMesh.xf(Vector3(x, 0.06, 0), Vector3(0, 0, -signf(x) * 14)), 0.008)
		b.tube("dark_steel", PackedVector3Array([Vector3(x * 1.03, 0.07, -0.13), Vector3(x * 1.3, 0.09, -0.12), Vector3(x * 1.3, 0.09, 0.12), Vector3(x * 1.03, 0.07, 0.13)]), 0.016, 6)


## A scoop of sand for the tray.
static func _pinch(sand: int) -> Mesh:
	return _cached("pinch%d" % sand, func() -> Mesh:
		var prim: Array = KitMesh.lathe(PackedVector3Array([Vector3(0.25, 0, 0), Vector3(0.2, 0.06, 0), Vector3(0.1, 0.15, 0), Vector3(0.04, 0.19, 0), Vector3(0, 0.195, 0)]), 18)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in (prim[KitMesh.ARR_V] as PackedVector3Array).size():
			st.set_color(HEAPS[sand])
			st.set_normal((prim[KitMesh.ARR_N] as PackedVector3Array)[k])
			st.add_vertex((prim[KitMesh.ARR_V] as PackedVector3Array)[k])
		for k: int in (prim[KitMesh.ARR_I] as PackedInt32Array):
			st.add_index(k)
		return st.commit())


func _physics_process(_delta: float) -> void:
	if _hand == null or all == null or not is_instance_valid(all.land.focus):
		return
	_hand.global_transform = _head()
	_hand.visible = all.land.focus.is_visible_in_tree()  # aboard the rocket he is hidden, what he carries too


## Where Lumi carries things (above his bales, if he has any).
func _head() -> Transform3D:
	var lumi: Node3D = all.land.focus
	var p: Patch = lumi as Patch
	if p == null:
		return lumi.global_transform.translated_local(Vector3(0, 1.4, 0))
	var seat: Transform3D = CarryPoint.frame(p.model, p)
	var at: Vector3 = seat * CarryPoint.of(p.model, p)
	for c: JunkCube in p.carried:
		at.y += c.size
	return p.global_transform * Transform3D(seat.basis.orthonormalized(), at)


## The window: a low red fire when the pot is empty, else the colour that is in it.
func _show_fire(seconds: float) -> void:
	var pot: Array = _st()["pot"]
	var to: Color = Color(1.0, 0.33, 0.1) if pot.is_empty() else mix(pot)
	var power: float = 0.75 if pot.is_empty() else 1.35
	_lamp.visible = true
	if seconds <= 0.0:
		_set_fire(to, power)
		return
	var from: Color = _fire.get_shader_parameter("tint")
	var had: float = _fire.get_shader_parameter("power")
	_oven.create_tween().tween_method(func(k: float) -> void: _set_fire(from.lerp(to, k), lerpf(had, power, k)), 0.0, 1.0, seconds).set_trans(Tween.TRANS_SINE)


func _set_fire(c: Color, power: float) -> void:
	_fire.set_shader_parameter("tint", c)
	_fire.set_shader_parameter("power", power)
	_lamp.light_color = c.lerp(Color(1.0, 0.8, 0.6), 0.25)
	_lamp.light_energy = power * 1.1


# --- What E does ---------------------------------------------------------------------------------------

func _bin_words(i: int) -> String:
	if _busy or _holds():
		return ""
	match i:
		Sand.RED: return tr("%s   scoop red iron sand") % "E"
		Sand.GREEN: return tr("%s   scoop green copper sand") % "E"
		Sand.BLUE: return tr("%s   scoop blue cobalt sand") % "E"
	return tr("%s   scoop white salt") % "E"


func _scoop(i: int) -> void:
	if _busy or _holds():
		return
	var s: Dictionary = _st()
	s["tray"] = pour(s["tray"], [i])
	Audio.play("dig", 1.15, -8.0)
	Vfx.burst("dust", _bins[i].global_transform * Vector3(0, 0.7, 1.2), HEAPS[i].lightened(0.15), 0.8)
	_show_hand()


func _oven_words() -> String:
	if _busy:
		return ""
	var s: Dictionary = _st()
	if _holds():
		return tr("%s   melt this bell") % "E"
	if not (s["tray"] as Array).is_empty():
		return tr("%s   tip the sand in") % "E"
	return tr("%s   blow a bell") % "E" if not (s["pot"] as Array).is_empty() else ""


func _use_oven() -> void:
	if _busy:
		return
	var s: Dictionary = _st()
	var mouth: Vector3 = _oven.global_transform * Vector3(0, 1.35, 1.95)
	if _holds():
		s["pot"] = (s["held"]["m"] as Array).duplicate()
		s["held"] = {}
	elif not (s["tray"] as Array).is_empty():
		s["pot"] = pour(s["pot"], s["tray"])
		s["tray"] = []
	elif not (s["pot"] as Array).is_empty():
		_blow()
		return
	else:
		return
	Audio.play("whoosh", 0.7, -8.0)
	Vfx.burst("dust", mouth, mix(s["pot"]), 0.8)
	_show_hand()
	_show_fire(1.2)


## The bell is Lumi's from the moment he presses: a game closed while it grows has it in his hands.
func _blow() -> void:
	var s: Dictionary = _st()
	var made: Dictionary = {"m": (s["pot"] as Array).duplicate(), "s": int(s.get("blown", 0)) % SHAPES.size()}
	s["blown"] = int(s.get("blown", 0)) + 1
	s["held"] = made
	s["pot"] = []
	_busy = true
	Audio.play("steam", 0.7, -14.0)
	_show_fire(BLOW_S)
	var n: Node3D = _bell(made)
	(n.get_node("Iron") as Node3D).visible = false
	_oven.add_child(n)
	n.position = NOZZLE + Vector3(0, -0.04, 0)
	_grow(0.0, n)
	var tw: Tween = n.create_tween()
	tw.tween_method(_grow.bind(n), 0.0, 1.0, BLOW_S)
	tw.tween_callback(func() -> void:
		(n.get_node("Iron") as Node3D).visible = true
		_ring_voice(int(made["s"]), n.global_position, -16.0))
	tw.tween_interval(0.35)
	var from: Transform3D = _oven.global_transform * Transform3D(Basis(), n.position)
	var tall: float = -(SHAPES[int(made["s"])][5] as Vector2).y
	tw.tween_method(func(k: float) -> void:
		var to: Transform3D = _head().translated_local(Vector3(0, tall, 0))
		n.global_transform = Transform3D(from.basis.orthonormalized().slerp(to.basis.orthonormalized(), k), from.origin.lerp(to.origin, k)), 0.0, 1.0, 0.7).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		_busy = false
		n.queue_free()
		_show_hand())


## 0: a small hot drop on the pipe, 1: the whole bell, cool. It breathes a little as it swells.
func _grow(k: float, n: Node3D) -> void:
	var size: float = lerpf(0.14, 1.0, smoothstep(0.0, 0.72, k))
	var soft: float = sin(k * TAU * 3.0) * 0.06 * (1.0 - smoothstep(0.4, 0.8, k))
	n.scale = Vector3(size * (1.0 + soft), size * (1.0 - soft), size * (1.0 + soft))
	_set_glass(n, "heat", 1.0 - smoothstep(0.35, 1.0, k))


func _hook_words(i: int) -> String:
	if _busy:
		return ""
	var empty: bool = (_st()["hooks"][i] as Dictionary).is_empty()
	if _holds():
		return tr("%s   hang the bell here") % "E" if empty else tr("%s   swap the bells") % "E"
	return "" if empty else tr("%s   ring the bell") % "E"


func _use_hook(i: int) -> void:
	if _busy:
		return
	var s: Dictionary = _st()
	var there: Dictionary = s["hooks"][i]
	if not _holds():
		if not there.is_empty():
			_ring(i, 1.0)
		return
	s["hooks"][i] = s["held"]
	s["held"] = there
	_show_bell(i)
	_show_hand()
	Audio.play("clink", 0.9, -10.0)
	_ring(i, 0.8)
	var n: int = _hung()
	if there.is_empty() and n > count():
		var at: Vector3 = _hook_n[i].global_transform * Vector3(0, -CHAIN[i] - 0.4, 0)
		did_part(n, at, tr("Six glass bells hang in the wind."))
		if n == 1:
			say(tr("What a clear note. Touch it again if you like. I will listen."))
		elif n == HOOKS:
			_wind_s = 5.0
			say(tr("Six bells, all your own colours. You can always blow another and swap it in."))


# --- Sound and wind --------------------------------------------------------------------------------------

## One struck glass, about 440 Hz; the bells play it at their own pitch.
static func _make_voice() -> void:
	if Audio.has_sound(VOICE):
		return
	var b: PackedFloat32Array = Audio._buf(2.6)
	Audio._strike(b, 0.002, [Vector3(440.0, 1.0, 2.0), Vector3(441.6, 0.35, 2.2), Vector3(1021.0, 0.32, 3.6), Vector3(1870.0, 0.13, 6.0), Vector3(2917.0, 0.05, 11.0)], 0.0025)
	Audio.override(VOICE, [Audio._wav(Audio._fit(b, -9.0, 0.3))])


static func note_pitch(shape: int) -> float:
	return pow(2.0, NOTES[shape % NOTES.size()] / 12.0)


func _ring_voice(shape: int, at: Vector3, db: float) -> void:
	Audio.play_at(VOICE, at, note_pitch(shape), db, 0.0, "", 16.0, 90.0)


## Bell i swings and sounds. `force` 1: touched by Lumi; the wind is softer.
func _ring(i: int, force: float) -> void:
	var b: Dictionary = _st()["hooks"][i]
	if b.is_empty() or i >= _hook_n.size():
		return
	_ring_voice(int(b["s"]), _hook_n[i].global_position, lerpf(-22.0, -5.0, force))
	_sway(i, 0.3 * force)


func _sway(i: int, far: float) -> void:
	if _swing[i] != null and (_swing[i] as Tween).is_valid():
		(_swing[i] as Tween).kill()
	var n: Node3D = _hook_n[i]
	var tw: Tween = n.create_tween()
	_swing[i] = tw
	tw.tween_method(func(t: float) -> void:
		var a: float = far * sin(t * 3.6) * exp(-t * 0.62) * (1.0 - smoothstep(4.0, 5.5, t))
		n.rotation = Vector3(a, 0, a * 0.25), 0.0, 5.5, 5.5)


## The wind comes along the row, one bell after the other.
func _wind() -> void:
	var tw: Tween = _frame.create_tween()
	var back: bool = randf() < 0.5
	for k: int in HOOKS:
		var i: int = HOOKS - 1 - k if back else k
		tw.tween_callback(func() -> void: _ring(i, randf_range(0.12, 0.3)))
		tw.tween_interval(randf_range(0.22, 0.6))


func tend(lumi: Vector3) -> void:
	if _frame == null:
		return
	# The free hook he would use stirs, so he sees which one it is.
	var near: int = -1
	if _holds() and not _busy:
		var best: float = 3.0
		for i: int in HOOKS:
			var d: float = _under(i).distance_to(lumi)
			if d < best:
				best = d
				near = i
	if near != _near_hook:
		_near_hook = near
		if near >= 0:
			_sway(near, 0.14)
	if is_done():
		_wind_s -= OchreMoments.TICK_S
		if _wind_s <= 0.0:
			_wind_s = randf_range(16.0, 30.0)
			if lumi.distance_to(_frame.global_position) < 90.0:
				_wind()
	_light()


## By day each bell throws its colour on the ground where the sun puts it; at dusk it glows a little.
func _light() -> void:
	var sky: SkyDirector = all.world.get("sky_director") as SkyDirector
	var dusk: float = TownLife.dusk(sky.time_of_day) if sky != null else 0.0
	var sun: DirectionalLight3D = sky.sun if sky != null else null
	var to_sun: Vector3 = _frame.global_basis.inverse() * sun.global_basis.z if sun != null else Vector3.UP
	var sum := Color(0, 0, 0)
	for i: int in HOOKS:
		var b: Dictionary = _st()["hooks"][i]
		if b.is_empty():
			continue
		sum += mix(b["m"])
		var shape: Array = SHAPES[int(b["s"]) % SHAPES.size()]
		var h: float = BEAM_Y - 0.26 - CHAIN[i] + (shape[5] as Vector2).y * 0.5
		_spots[i].visible = dusk < 0.5 and to_sun.y > 0.35
		if _spots[i].visible:
			_spots[i].position = Vector3(HOOK_X[i], 0.05, 0) + Vector3(-to_sun.x, 0, -to_sun.z) * (h / to_sun.y)
			_spots[i].scale = Vector3(1.0, 1.0, minf(1.0 / to_sun.y, 2.0)) * 1.25
			_spots[i].rotation.y = atan2(to_sun.x, to_sun.z)
	if absf(dusk - _dusk) < 0.01:
		return
	_dusk = dusk
	for n: Variant in _bell_n:
		if n != null:
			_set_glass(n, "glow", dusk * 0.55)
	var many: int = _hung()
	_row_lamp.visible = many > 0 and dusk > 0.05
	_row_lamp.light_color = (sum / maxf(many, 1.0)).lerp(OchreLampLine.WARM, 0.5)
	_row_lamp.light_energy = 0.28 * many * dusk
