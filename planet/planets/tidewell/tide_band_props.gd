extends RefCounted
## What belongs to the harbour band (tide_band.gd): five instruments made of harbour scrap, the posts
## they hang on, the notice, the little flags over the trash, the bunting of the finished band and
## Mr. Haddow's deck chair. y = 0 is the ground, +Z the front (where people listen).
##
## Instruments: 0 bait drum, 1 half a tuba, 2 plank piano, 3 bottle rack, 4 steel pan.

const Grove := preload("res://planet/planets/tidewell/grove_props.gd")
const Shore := preload("res://planet/planets/tidewell/wind_shore.gd")
const Things := preload("res://story/things/tidewell.gd")

const TIMBER := "wood:#8f6a47"
const TIMBER_DARK := "wood:#664a33"
const ROPE := "paint:#a08a60"
const CREAM := "paint:#f1e8d2"
const IRON := "dark_steel"
## Each instrument's own colour: on its flag in the trash and on its post.
const COLORS: Array[String] = ["paint:#c8402f", "paint:#e0b040", "paint:#3f86a8", "paint:#5f9a48", "paint:#e6e0d0"]
const COUNT: int = 5
const TUBA_SIZE: float = 1.7
## How tall each instrument is, for the pile on Lumi's head.
const TALL: Array[float] = [0.62, 0.8, 0.22, 0.82, 0.24]
const POST_H: float = 2.35
const ARM := Vector3(0, 2.05, 0.5)  # where the ropes are tied, from the foot of the post
const FLAG_H: float = 3.4  # sticks out of the highest heap
const SEEN_M: float = 140.0  # an instrument is less than a metre wide: a speck from farther off
## On its post: [height of its foot, tilt toward the listeners, half its width at the ropes, where they are tied].
const HUNG: Array = [[0.72, 24.0, 0.3, 0.5], [0.78, 0.0, 0.16, 0.55], [0.95, 58.0, 0.44, 0.12], [0.8, 0.0, 0.48, 0.8], [1.05, 52.0, 0.4, 0.2]]
const GULL_SIZE: float = 1.7
const CHAIR_BAR := Vector3(0, 1.15, -0.53)  # the deck chair's upper bar: a gull's seat


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float = 260.0) -> Node3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	root.add_child(mesh)
	return root


## A three-cornered pennant in the XY plane, its tip toward +X.
static func _pennant(b: KitMesh.Builder, key: String, t: Transform3D, size: float, long: float = 1.4) -> void:
	b.cyl(key, size, 0.02, t * Transform3D(Basis().scaled(Vector3(long, 1, 1)), Vector3(size * 0.5 * long, 0, 0)) * KitMesh.xf(Vector3(0, 0, -0.01), Vector3(90, 0, 0)), 0.004, 3)


# --- The instruments -------------------------------------------------------------------------------

static func instrument(k: int) -> Node3D:
	var root := Node3D.new()
	root.name = "Instrument%d" % k
	if k == 1:
		Things.build("half_tuba", root)
		for part: Node in root.get_children():
			(part as Node3D).transform = Transform3D(Basis().scaled(Vector3.ONE * TUBA_SIZE), Vector3.ZERO) * (part as Node3D).transform
		for part: Node in root.find_children("*", "GeometryInstance3D", true, false):
			# Made for a shelf, of some forty loose parts: screws, valves and tag are drawn from near by only.
			var g := part as GeometryInstance3D
			var small: bool = g.get_aabb().get_longest_axis_size() < 0.12
			g.visibility_range_end = 35.0 if small else SEEN_M
			if small:
				g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return root
	var b := KitMesh.Builder.new(5700 + k, {}, "restored")
	match k:
		0: _drum(b)
		2: _piano(b)
		3: _bottles(b)
		_: _pan(b)
	return _done(root, b, SEEN_M)


static func _drum(b: KitMesh.Builder) -> void:
	b.add(TIMBER, KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.27, 0, 1), Vector3(0.325, 0.2, 0), Vector3(0.325, 0.4, 0), Vector3(0.28, 0.6, 1), Vector3(0, 0.6, 0)]), 18))
	for y: float in [0.1, 0.44]:
		b.cyl(IRON, 0.328, 0.045, KitMesh.xf(Vector3(0, y, 0)), 0.008, 18)
	b.cyl(CREAM, 0.296, 0.035, KitMesh.xf(Vector3(0, 0.592, 0)), 0.012, 18)
	for q: int in 9:  # the skin's lacing
		var a: float = TAU * q / 9.0
		var next: float = a + TAU / 18.0
		var foot := Vector3(cos(next) * 0.335, 0.47, sin(next) * 0.335)
		b.rod(ROPE, Vector3(cos(a) * 0.3, 0.6, sin(a) * 0.3), foot, 0.009, 5)
		b.rod(ROPE, foot, Vector3(cos(a + TAU / 9.0) * 0.3, 0.6, sin(a + TAU / 9.0) * 0.3), 0.009, 5)


static func _piano(b: KitMesh.Builder) -> void:
	for z: float in [-0.17, 0.17]:
		b.box(TIMBER_DARK, Vector3(1.0, 0.09, 0.06), KitMesh.xf(Vector3(0, 0.055, z)), 0.01)
	for q: int in 6:
		var long: float = 0.72 - 0.055 * q
		var at := Vector3(-0.4 + 0.16 * q, 0.125, 0.0)
		var key: String = "wood:#b08a5c" if q % 2 == 0 else "wood:#9c7448"
		if q == 4:  # somebody took a bite of this one
			b.box(key, Vector3(0.135, 0.04, long - 0.1), KitMesh.xf(at + Vector3(0, 0, -0.05)), 0.008)
			b.box(key, Vector3(0.05, 0.04, 0.1), KitMesh.xf(at + Vector3(-0.042, 0, long * 0.5 - 0.05)), 0.006)
		else:
			b.box(key, Vector3(0.135, 0.04, long), KitMesh.xf(at), 0.008)
		for z: float in [-0.17, 0.17]:
			b.add(IRON, KitMesh.bolt(0.014, 0.014), KitMesh.xf(at + Vector3(0, 0.02, z)))
	for s: float in [-1.0, 1.0]:  # two beaters, tied on
		b.rod(TIMBER_DARK, Vector3(s * 0.53, 0.09, -0.2), Vector3(s * 0.53, 0.09, 0.16), 0.012, 6)
		b.add("paint:#c8402f", KitMesh.pebble(2), Transform3D(Basis().scaled(Vector3.ONE * 0.04), Vector3(s * 0.53, 0.09, 0.19)))


static func _bottles(b: KitMesh.Builder) -> void:
	for s: float in [-1.0, 1.0]:
		b.rod(TIMBER, Vector3(s * 0.5, 0, 0), Vector3(s * 0.5, 0.82, 0), 0.03, 7)
		b.box(TIMBER_DARK, Vector3(0.07, 0.05, 0.36), KitMesh.xf(Vector3(s * 0.5, 0.025, 0)), 0.01)
	b.rod(TIMBER_DARK, Vector3(-0.56, 0.78, 0), Vector3(0.56, 0.78, 0), 0.026, 7)
	var glass: Array[String] = ["paint:#7fb08c", "paint:#86b4c6", "paint:#b98a52"]
	var water: Array[String] = ["paint:#4f7f63", "paint:#4d8299", "paint:#8a5f30"]
	for q: int in 6:
		var x: float = -0.4 + 0.16 * q
		b.rod(ROPE, Vector3(x, 0.78, 0), Vector3(x, 0.62, 0), 0.008, 5)
		var at: Transform3D = KitMesh.xf(Vector3(x, 0.2, 0))
		b.add(glass[q % 3], KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.05, 0, 1), Vector3(0.056, 0.02, 0), Vector3(0.056, 0.24, 0), Vector3(0.024, 0.33, 0), Vector3(0.022, 0.42, 0), Vector3(0.028, 0.425, 1), Vector3(0.028, 0.445, 1), Vector3(0, 0.445, 0)]), 12), at)
		b.cyl(water[q % 3], 0.0585, 0.05 + 0.032 * q, at * KitMesh.xf(Vector3(0, 0.012, 0)), 0.004, 12)  # a little fuller than the last


static func _pan(b: KitMesh.Builder) -> void:
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0, 0, 0), Vector3(0.24, 0.0, 0), Vector3(0.4, 0.12, 0), Vector3(0.42, 0.22, 0), Vector3(0.435, 0.235, 1), Vector3(0.405, 0.235, 1), Vector3(0.3, 0.13, 0), Vector3(0, 0.08, 0)]), 24))
	for q: int in 7:  # the hammered notes
		var a: float = TAU * q / 6.0
		var at: Vector3 = Vector3(cos(a) * 0.23, 0.125, sin(a) * 0.23) if q < 6 else Vector3(0, 0.095, 0)
		b.add("paint:#c9cdc8", KitMesh.pebble(0), Transform3D(Basis().scaled(Vector3(0.075, 0.018, 0.075)), at))


# --- What stands there ------------------------------------------------------------------------------

## A post with its arm, its pennant, and the pipe that comes up out of the sea.
static func post(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5720 + k, {}, "restored")
	b.rod(TIMBER_DARK, Vector3(0, -1.5, 0), Vector3(0, POST_H, 0), 0.065, 8)
	b.rod(TIMBER, Vector3(0, ARM.y + 0.04, -0.12), ARM + Vector3(0, 0.04, 0.1), 0.045, 7)
	b.rod(TIMBER, Vector3(0, ARM.y - 0.4, 0.03), ARM + Vector3(0, 0.02, -0.12), 0.03, 6)
	b.tube(IRON, PackedVector3Array([ARM + Vector3(0, 0.02, 0), ARM + Vector3(0, -0.07, 0), ARM + Vector3(0, -0.11, 0.05), ARM + Vector3(0, -0.07, 0.09)]), 0.012, 5, 0.03)
	_pennant(b, COLORS[k], KitMesh.xf(Vector3(0, POST_H - 0.12, 0), Vector3(0, 18, 0)), 0.16, 1.8)
	b.tube(IRON, PackedVector3Array([Vector3(0.12, -0.9, -2.6), Vector3(0.12, 0.08, -1.1), Vector3(0.12, 0.08, -0.12), Vector3(0.12, 0.95, -0.1)]), 0.035, 7, 0.2)
	b.cyl(IRON, 0.05, 0.05, KitMesh.xf(Vector3(0.12, 0.95, -0.1)), 0.01, 10)
	b.tube("paint:#c8402f", PackedVector3Array([Vector3(0.12, 0.62, 0.07), Vector3(0.2, 0.62, 0.05), Vector3(0.2, 0.62, -0.02)]), 0.012, 5, 0.03)  # its tap
	return _done(root, b)


## Where an instrument hangs, from the foot of its post.
static func hang(k: int) -> Transform3D:
	return KitMesh.xf(Vector3(0, float(HUNG[k][0]), ARM.z), Vector3(float(HUNG[k][1]), 0, 0))


## The two ropes from the arm to the instrument, and the hose that plays it.
static func ropes(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5730 + k, {}, "restored")
	for s: float in [-1.0, 1.0]:
		b.rod(ROPE, ARM + Vector3(0, -0.08, 0.03), hang(k) * Vector3(s * float(HUNG[k][2]), float(HUNG[k][3]), 0), 0.012, 5)
	b.tube("paint:#2f3a40", PackedVector3Array([Vector3(0.12, 1.0, -0.1), Vector3(0.14, 1.25, 0.05), hang(k) * Vector3(0.05, float(HUNG[k][3]) * 0.5, -0.05)]), 0.018, 6, 0.15)
	return _done(root, b, 90.0)


## The notice in front of the band.
static func stand() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5740, {}, "restored")
	for s: float in [-1.0, 1.0]:
		b.rod(TIMBER_DARK, Vector3(s * 0.34, -1.2, 0), Vector3(s * 0.34, 1.05, 0), 0.04, 7)
	var t: Transform3D = KitMesh.xf(Vector3(0, 0.98, 0.05), Vector3(-28, 0, 0))
	b.box(TIMBER, Vector3(0.92, 0.6, 0.045), t, 0.012)
	b.box(CREAM, Vector3(0.62, 0.46, 0.012), t * KitMesh.xf(Vector3(-0.08, 0, 0.028), Vector3(0, 0, 2)), 0.003)
	for q: int in 6:
		b.box("paint:#4a5560", Vector3(0.46 - 0.07 * (q % 3), 0.014, 0.004), t * KitMesh.xf(Vector3(-0.12, 0.15 - 0.055 * q, 0.037), Vector3(0, 0, 2)), 0.001)
	for q: int in COUNT:  # the five colours, down the side
		b.cyl(COLORS[q], 0.03, 0.014, t * KitMesh.xf(Vector3(0.36, 0.2 - 0.1 * q, 0.024), Vector3(90, 0, 0)), 0.003, 10)
	return _done(root, b)


## The little flag that marks an instrument under the trash.
static func flag(k: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5750 + k, {}, "restored")
	b.rod(TIMBER, Vector3(0, -0.8, 0), Vector3(0.05, FLAG_H, 0), 0.032, 7)
	_pennant(b, COLORS[k], KitMesh.xf(Vector3(0.05, FLAG_H - 0.22, 0), Vector3(0, 0, -6)), 0.24, 1.8)
	return _done(root, b, 420.0)


## A string of pennants and warm bulbs from post to post (`tops` in the stage's own metres).
static func bunting(tops: PackedVector3Array) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(5760, {}, "restored")
	var n: int = 0
	for k: int in tops.size() - 1:
		var line := PackedVector3Array()
		for q: int in 9:
			line.append(_sag(tops[k], tops[k + 1], q / 8.0))
		b.tube(ROPE, line, 0.01, 5, 0.0)
		for q: int in [1, 2, 3, 4, 5, 6, 7]:
			var at: Vector3 = line[q]
			var turn: float = rad_to_deg(atan2(-(tops[k + 1] - tops[k]).z, (tops[k + 1] - tops[k]).x))
			if q % 2 == 1:
				_pennant(b, COLORS[n % COUNT], KitMesh.xf(at, Vector3(0, turn, 0)) * KitMesh.xf(Vector3.ZERO, Vector3(0, 0, -90)), 0.1, 1.2)
				n += 1
			else:
				b.cyl(IRON, 0.018, 0.04, KitMesh.xf(at + Vector3(0, -0.04, 0)), 0.004, 6)
				b.add("trim:warm", KitMesh.pebble(2), Transform3D(Basis().scaled(Vector3(0.04, 0.052, 0.04)), at + Vector3(0, -0.085, 0)))
	_done(root, b)
	if Settings.quality <= Settings.Quality.LOW:
		return root  # the bulbs shine by themselves
	var glow := OmniLight3D.new()
	glow.name = "Glow"
	glow.light_color = Color(1.0, 0.72, 0.42)
	glow.light_energy = 1.1
	glow.omni_range = 6.0
	glow.position = Vector3(0, 2.1, 0.2)
	glow.distance_fade_enabled = true
	glow.distance_fade_begin = 50.0
	root.add_child(glow)
	return root


static func _sag(a: Vector3, b: Vector3, f: float) -> Vector3:
	return a.lerp(b, f) + Vector3(0, -0.22 * 4.0 * f * (1.0 - f), 0)


## Mr. Haddow's deck chair with the letter pinned to its back.
static func chair() -> Node3D:
	var root: Node3D = Grove.find("chair", true)
	var b := KitMesh.Builder.new(5770, {}, "restored")
	b.box(CREAM, Vector3(0.2, 0.26, 0.008), KitMesh.xf(Vector3(0.12, 0.86, -0.43), Vector3(-24, 0, 4)), 0.002)
	return _done(root, b, 120.0)


# --- The gull ---------------------------------------------------------------------------------------

static func gull(flying: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true  # without them the Compatibility renderer draws the bird black
	mm.mesh = FaunaModels.mesh("gull_fly" if flying else "gull")
	mm.instance_count = 1
	mm.set_instance_color(0, Color.WHITE)
	mm.set_instance_transform(0, Transform3D.IDENTITY)
	mm.set_instance_custom_data(0, Color(0, 0, Shore.GULL_POSE, 0))
	var bird := MultiMeshInstance3D.new()
	bird.multimesh = mm
	bird.material_override = Shore._feathers()
	FaunaModels.dress(bird.material_override, mm.mesh)
	bird.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	bird.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bird.visibility_range_end = 140.0
	return bird
