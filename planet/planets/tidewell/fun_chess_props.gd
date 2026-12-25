extends RefCounted
## What belongs to the game by bottle (fun_chess.gd): the green bottle, and the rig crew's chess set
## on its crate, made of what lay about: caps on corks, nuts, taps, floats, spark plugs and valves.
## y = 0 is the ground (a piece: its square), +Z is White's side.

const EggProps := preload("res://story/egg_props.gd")
const OuterProps := preload("res://planet/planets/tidewell/outer_props.gd")
const TideProps := preload("res://planet/planets/tidewell/tide_props.gd")
const SQUARE_M: float = 0.2
const CRATE_H: float = 0.56
const TOP_Y: float = CRATE_H + 0.075      # where the pieces stand
const SIDE_X: float = 0.99                # the crate's rim beside the board, for what is taken
const LANTERN := Vector3(1.0, CRATE_H, -0.78)
const SEAT_WHITE := Vector3(-0.15, 0.0, 1.62)
const SEAT_BLACK := Vector3(0.2, 0.0, -1.62)
const SEAT_H: float = 0.46
const DUCK_H: float = 0.25
const NEAR_M: float = 60.0
const TIMBER := "wood:#8f6a47"
const TIMBER_DARK := "wood:#5f4530"
const CORK := "paint:#b98d5a"
const ROPE := "paint:#a08a60"
const RAG := "paint:#c23a2b"
const PAPER := "paint:#efe6cf"
const GREEN := Color(0.05, 0.36, 0.2)
const BOTTLE_SIZE: float = 1.35
## [body, second colour, metal] of a side.
const SIDES: Dictionary = {
	"w": ["paint:#ece4cf", "paint:#3f78a0", "steel"],
	"b": ["paint:#2e3036", "paint:#9c3324", "dark_steel"],
}

static var _glass: StandardMaterial3D


static func _done(root: Node3D, b: KitMesh.Builder, far_m: float) -> MeshInstance3D:
	var mesh: MeshInstance3D = KitMesh.instance(b, b.state, true)
	mesh.visibility_range_end = far_m
	root.add_child(mesh)
	return mesh


static func _p(points: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for v: Array in points:
		out.append(Vector3(v[0], v[1], 0.0))
	return out


# --- The bottle -----------------------------------------------------------------------------------

## Lies on its side in the wash with its neck up the beach (-Z). "Sheen" is the light along its
## glass; its material is its own, so that it can swell and fade. inland: in a puddle the tide left.
static func bottle(opened: bool, inland: bool = false) -> Node3D:
	var root := Node3D.new()
	var lies := KitMesh.xf(Vector3(0, 0.17, 0.42), Vector3(-80, 0, 0))
	var b := KitMesh.Builder.new(6101, {}, "restored")
	if inland:
		b.add("paint:#4a5f5c", KitMesh.pebble(2), Transform3D(Basis(Vector3.UP, 0.4).scaled(Vector3(1.5, 0.05, 1.15)), Vector3(0.05, 0.0, 0.05)))
	# What the wash brought with it: pebbles, a shell, two strands of weed.
	for k: int in 7:
		var a: float = 0.5 + k * 0.93
		b.add(["paint:#8f8a7e", "paint:#a39b8a", "paint:#6f7470"][k % 3], KitMesh.pebble(k % 4), Transform3D(Basis(Vector3.UP, a * 2.0).scaled(Vector3(0.13, 0.08, 0.1) * (1.0 + 0.35 * sin(k * 2.2))), Vector3(cos(a) * 0.38, 0.02, 0.1 + sin(a) * 0.5)))
	for k: int in 2:
		var weed := PackedVector3Array()
		for j: int in 7:
			weed.append(Vector3(-0.55 + j * 0.17, 0.035 + 0.02 * sin(j * 1.9 + k), 0.3 + k * 0.22 + 0.08 * sin(j * 1.3 + k * 2.0)))
		b.tube("paint:#5d6a2c", weed, 0.018, 5, 0.0)
	if opened:
		b.cyl(CORK, 0.05, 0.12, KitMesh.xf(Vector3(0.34, 0.05, -0.5), Vector3(86, 40, 0)), 0.012, 10)
	else:
		b.cyl(CORK, 0.054, 0.13, lies * KitMesh.xf(Vector3(0, 0.98, 0)), 0.014, 10)
		b.cyl(PAPER, 0.075, 0.5, lies * KitMesh.xf(Vector3(0.02, 0.08, 0.03), Vector3(3, 0, -4)), 0.01, 12)
		b.cyl("paint:#b3392c", 0.079, 0.035, lies * KitMesh.xf(Vector3(0.0, 0.31, 0.045), Vector3(3, 0, -4)), 0.006, 12)
	b.cyl(ROPE, 0.072, 0.03, lies * KitMesh.xf(Vector3(0, 0.87, 0)), 0.012, 10)
	# A red rag round the neck, so that it isn't taken for one of the empties lying about.
	b.cyl(RAG, 0.082, 0.07, lies * KitMesh.xf(Vector3(0, 0.78, 0)), 0.025, 12)
	for s: float in [-1.0, 1.0]:
		b.box(RAG, Vector3(0.085, 0.24, 0.014), lies * KitMesh.xf(Vector3(s * 0.08, 0.69, 0.085), Vector3(24, 0, s * 34.0)), 0.005)
	_done(root, b, 160.0)
	var glass := KitMesh.Builder.new(6102, {}, "restored")
	glass.add("glass", KitMesh.lathe(_p([[0.0, 0.03], [0.1, 0.0], [0.15, 0.015], [0.165, 0.06], [0.168, 0.52], [0.155, 0.61], [0.11, 0.7], [0.07, 0.77], [0.058, 0.84], [0.057, 0.98], [0.072, 0.985], [0.072, 1.03], [0.05, 1.035]]), 20), lies)
	var body := MeshInstance3D.new()
	body.name = "Glass"
	body.mesh = glass.commit()
	body.material_override = _bottle_glass()
	body.visibility_range_end = 160.0
	root.add_child(body)
	var strip := KitMesh.Builder.new(6103, {}, "restored")
	strip.tube("glass", PackedVector3Array([Vector3(0.045, 0.325, 0.32), Vector3(0.05, 0.36, 0.1), Vector3(0.05, 0.385, -0.06)]), 0.013, 6, 0.0)
	var sheen := MeshInstance3D.new()
	sheen.name = "Sheen"
	sheen.mesh = strip.commit()
	var light := StandardMaterial3D.new()
	light.albedo_color = Color(0.86, 1.0, 0.92)
	light.roughness = 0.1
	light.emission_enabled = true
	light.emission = Color(0.8, 1.0, 0.88)
	light.emission_energy_multiplier = 0.2
	sheen.material_override = light
	sheen.visibility_range_end = 160.0
	root.add_child(sheen)
	root.scale = Vector3.ONE * BOTTLE_SIZE
	return root


static func _bottle_glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.albedo_color = Color(GREEN, 0.6)
		_glass.roughness = 0.07
		_glass.metallic_specular = 0.8
		_glass.rim_enabled = true
		_glass.rim = 0.3
		_glass.rim_tint = 0.6
	return _glass


# --- The pieces ----------------------------------------------------------------------------------

## kind: "p", "r", "n", "b", "q", "k" or "duck"; side: "w" or "b". They look toward the other side.
static func piece(kind: String, side: String) -> Node3D:
	var root := Node3D.new()
	if kind == "duck":
		var box: AABB = AssetLib.model_aabb("rubber_duck_toy")
		var size: float = DUCK_H / box.size.y
		var duck: MeshInstance3D = EggProps.model("rubber_duck_toy", Vector3(0, -box.position.y * size, 0), 180.0, size)
		duck.visibility_range_end = NEAR_M
		root.add_child(duck)
		return root
	var b := KitMesh.Builder.new(6120 + kind.unicode_at(0), {}, "restored" if side == "w" else "repaired")
	var body: String = SIDES[side][0]
	var second: String = SIDES[side][1]
	var metal: String = SIDES[side][2]
	match kind:
		"p":  # a bottle cap on half a cork
			b.cyl(CORK, 0.042, 0.075, Transform3D.IDENTITY, 0.008, 10)
			b.add(body, KitMesh.lathe(_p([[0.0, 0.07], [0.066, 0.07], [0.07, 0.078], [0.058, 0.104], [0.046, 0.111], [0.0, 0.112]]), 18), Transform3D.IDENTITY)
			for k: int in 14:
				var a: float = TAU * k / 14.0
				var d := Vector3(cos(a), 0, sin(a))
				b.rod(body, d * 0.071 + Vector3(0, 0.07, 0), d * 0.058 + Vector3(0, 0.102, 0), 0.0075, 4)
			b.cyl(second, 0.032, 0.004, KitMesh.xf(Vector3(0, 0.111, 0)), 0.001, 12)
		"r":  # nuts, one on the other
			b.cyl(metal, 0.076, 0.055, Transform3D.IDENTITY, 0.007, 6)
			b.cyl(second, 0.054, 0.05, KitMesh.xf(Vector3(0, 0.054, 0), Vector3(0, 20, 0)), 0.006, 6)
			b.cyl(second, 0.054, 0.05, KitMesh.xf(Vector3(0, 0.103, 0), Vector3(0, 42, 0)), 0.006, 6)
			b.cyl(body, 0.07, 0.045, KitMesh.xf(Vector3(0, 0.152, 0), Vector3(0, 8, 0)), 0.006, 6)
			for k: int in 4:
				var a: float = TAU * (k + 0.5) / 4.0
				b.box(body, Vector3(0.036, 0.032, 0.026), KitMesh.xf(Vector3(cos(a) * 0.05, 0.21, sin(a) * 0.05), Vector3(0, 90.0 - rad_to_deg(a), 0)), 0.004)
		"n":  # a water tap: the spout is its nose
			b.cyl(metal, 0.07, 0.032, Transform3D.IDENTITY, 0.007, 8)
			b.cyl(body, 0.044, 0.05, KitMesh.xf(Vector3(0, 0.03, 0)), 0.01, 12)
			b.tube(body, PackedVector3Array([Vector3(0, 0.06, 0.012), Vector3(0, 0.13, 0.022), Vector3(0, 0.185, 0.006), Vector3(0, 0.205, -0.035), Vector3(0, 0.185, -0.075), Vector3(0, 0.145, -0.09)]), 0.029, 10, 0.0)
			b.cyl(metal, 0.036, 0.022, KitMesh.xf(Vector3(0, 0.131, -0.092), Vector3(14, 0, 0)), 0.005, 10)
			b.rod(metal, Vector3(0, 0.2, 0.004), Vector3(0, 0.25, 0.012), 0.011, 6)
			b.box(second, Vector3(0.12, 0.024, 0.026), KitMesh.xf(Vector3(0, 0.255, 0.013)), 0.01)
		"b":  # a fishing float
			b.cyl(metal, 0.064, 0.024, Transform3D.IDENTITY, 0.006, 14)
			b.add(second, KitMesh.lathe(_p([[0.02, 0.02], [0.03, 0.03], [0.048, 0.062], [0.057, 0.1], [0.056, 0.125]]), 14), Transform3D.IDENTITY)
			b.add(body, KitMesh.lathe(_p([[0.056, 0.125], [0.05, 0.16], [0.032, 0.2], [0.013, 0.225], [0.0, 0.226]]), 14), Transform3D.IDENTITY)
			b.cyl(metal, 0.0585, 0.012, KitMesh.xf(Vector3(0, 0.119, 0)), 0.004, 14)
			b.rod(TIMBER, Vector3(0, 0.22, 0), Vector3(0, 0.285, 0), 0.0085, 6)
			b.cyl(second, 0.015, 0.02, KitMesh.xf(Vector3(0, 0.28, 0)), 0.006, 8)
		"q":  # a spark plug, stuck in a cap
			b.add(second, KitMesh.lathe(_p([[0.0, 0.0], [0.07, 0.0], [0.072, 0.012], [0.056, 0.03], [0.0, 0.032]]), 16), Transform3D.IDENTITY)
			for k: int in 5:
				b.cyl("steel", 0.032 if k % 2 == 0 else 0.028, 0.013, KitMesh.xf(Vector3(0, 0.03 + k * 0.012, 0)), 0.002, 12)
			b.cyl("steel", 0.05, 0.02, KitMesh.xf(Vector3(0, 0.09, 0)), 0.005, 14)
			b.cyl("steel", 0.058, 0.04, KitMesh.xf(Vector3(0, 0.108, 0)), 0.006, 6)
			b.add("paint:#f4f0e6" if side == "w" else "paint:#6a3a2a", KitMesh.lathe(_p([[0.044, 0.146], [0.044, 0.165], [0.034, 0.178], [0.038, 0.19], [0.03, 0.202], [0.035, 0.214], [0.027, 0.226], [0.032, 0.238], [0.023, 0.25], [0.021, 0.292], [0.0, 0.294]]), 14), Transform3D.IDENTITY)
			b.cyl("steel", 0.013, 0.022, KitMesh.xf(Vector3(0, 0.292, 0)), 0.003, 8)
			b.cyl("steel", 0.019, 0.02, KitMesh.xf(Vector3(0, 0.312, 0)), 0.006, 10)
		"k":  # a valve with its cross-shaped handle
			b.cyl(metal, 0.078, 0.03, Transform3D.IDENTITY, 0.007, 6)
			b.add(body, KitMesh.lathe(_p([[0.06, 0.03], [0.048, 0.05], [0.036, 0.09], [0.034, 0.17], [0.046, 0.2], [0.058, 0.215], [0.058, 0.235], [0.03, 0.25], [0.0, 0.252]]), 14), Transform3D.IDENTITY)
			b.cyl(second, 0.0405, 0.022, KitMesh.xf(Vector3(0, 0.12, 0)), 0.005, 14)
			b.rod(metal, Vector3(0, 0.24, 0), Vector3(0, 0.36, 0), 0.011, 6)
			b.rod(second, Vector3(-0.05, 0.325, 0), Vector3(0.05, 0.325, 0), 0.0125, 6)
			for end: Vector3 in [Vector3(-0.052, 0.325, 0), Vector3(0.052, 0.325, 0), Vector3(0, 0.375, 0)]:
				b.add(second, KitMesh.pebble(1), Transform3D(Basis().scaled(Vector3.ONE * 0.021), end))
	_done(root, b, NEAR_M)
	return root


## The middle of a square, "e4", on the board.
static func square(name_: String) -> Vector3:
	return Vector3((name_.unicode_at(0) - 97 - 3.5) * SQUARE_M, TOP_Y, (3.5 - (name_.unicode_at(1) - 49)) * SQUARE_M)


## Where the k-th taken piece of a side stands.
static func beside(side: String, k: int) -> Vector3:
	return Vector3(SIDE_X if side == "b" else -SIDE_X, CRATE_H + 0.005, (0.62 - k * 0.19) if side == "b" else (-0.62 + k * 0.19))


# --- The crate and what stands round it --------------------------------------------------------------

static func table() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(6110, {}, "repaired")
	var half := Vector2(1.15, 0.98)
	for y: int in 3:  # slats with gaps, the dark inside behind them
		var h: float = 0.1 + y * 0.185
		for s: float in [-1.0, 1.0]:
			b.box(TIMBER, Vector3(half.x * 2.0, 0.15, 0.035), KitMesh.xf(Vector3(0.004 * y, h, s * half.y), Vector3(0, 0, 0.5 * sin(y * 2.0 + s))), 0.008)
			b.box(TIMBER, Vector3(0.035, 0.15, half.y * 2.0), KitMesh.xf(Vector3(s * half.x, h, 0), Vector3(0.5 * sin(y * 3.0 + s), 0, 0)), 0.008)
	b.box("paint:#2a211a", Vector3(half.x * 2.0 - 0.07, CRATE_H - 0.08, half.y * 2.0 - 0.07), KitMesh.xf(Vector3(0, CRATE_H * 0.5 - 0.03, 0)), 0.01)
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			b.box(TIMBER_DARK, Vector3(0.1, CRATE_H - 0.03, 0.1), KitMesh.xf(Vector3(x * half.x, (CRATE_H - 0.03) * 0.5, z * half.y)), 0.012)
	for k: int in 7:  # the lid's planks
		b.box(TIMBER, Vector3(half.x * 2.0 + 0.12, 0.035, 0.283), KitMesh.xf(Vector3(0.012 * sin(k * 2.7), CRATE_H - 0.018, (k - 3) * 0.292)), 0.007)
	for s: float in [-1.0, 1.0]:  # rope handles
		b.tube(ROPE, PackedVector3Array([Vector3(s * (half.x + 0.02), 0.4, -0.2), Vector3(s * (half.x + 0.07), 0.31, -0.12), Vector3(s * (half.x + 0.08), 0.28, 0.0), Vector3(s * (half.x + 0.07), 0.31, 0.12), Vector3(s * (half.x + 0.02), 0.4, 0.2)]), 0.018, 6, 0.0)
	# The board: tin and enamel cut to size, no two the same, in a frame of old rail.
	var edge: float = SQUARE_M * 4.0
	b.box("dark_steel", Vector3(edge * 2.0 + 0.06, 0.05, edge * 2.0 + 0.06), KitMesh.xf(Vector3(0, CRATE_H + 0.026, 0)), 0.008)
	for s: float in [-1.0, 1.0]:
		b.box(TIMBER_DARK, Vector3(edge * 2.0 + 0.18, 0.08, 0.06), KitMesh.xf(Vector3(0, CRATE_H + 0.04, s * (edge + 0.05))), 0.014)
		b.box(TIMBER_DARK, Vector3(0.06, 0.08, edge * 2.0 + 0.04), KitMesh.xf(Vector3(s * (edge + 0.05), CRATE_H + 0.04, 0)), 0.014)
		for z: float in [-1.0, 1.0]:
			b.cyl("steel", 0.013, 0.012, KitMesh.xf(Vector3(s * (edge + 0.05), CRATE_H + 0.078, z * (edge + 0.05))), 0.003, 6)
	var pale: Array[String] = ["paint:#e8dcbd", "paint:#dfd3b4", "paint:#ece3cc", "paint:#d9d0b8"]
	var dark: Array[String] = ["paint:#3f6f6a", "paint:#37625f", "paint:#467a72", "paint:#3a5f68"]
	for f: int in 8:
		for r: int in 8:
			var j: int = (f * 5 + r * 3 + f * r) % 4
			b.box(dark[j] if (f + r) % 2 == 0 else pale[j], Vector3(SQUARE_M - 0.008, 0.024, SQUARE_M - 0.008), KitMesh.xf(Vector3((f - 3.5) * SQUARE_M, TOP_Y - 0.0125, (3.5 - r) * SQUARE_M), Vector3(0, 0.8 * sin(f * 3.1 + r), 0)), 0.004)
	_seats(b)
	_done(root, b, 150.0)
	return root


## White sits on an upturned bucket with a folded jersey, Black on a fish box.
static func _seats(b: KitMesh.Builder) -> void:
	var w: Transform3D = KitMesh.xf(SEAT_WHITE, Vector3(0, 25, 0))
	b.add("paint:#5d8a94", KitMesh.lathe(_p([[0.0, 0.0], [0.27, 0.0], [0.28, 0.02], [0.27, 0.04], [0.262, 0.045], [0.235, 0.2], [0.238, 0.21], [0.208, 0.4], [0.195, 0.415], [0.0, 0.415]]), 18), w)
	b.box("paint:#a8483a", Vector3(0.36, 0.04, 0.3), w * KitMesh.xf(Vector3(0, 0.435, 0), Vector3(0, 14, 0)), 0.018)
	b.box("paint:#b4574a", Vector3(0.33, 0.035, 0.26), w * KitMesh.xf(Vector3(0.01, 0.468, 0.005), Vector3(0, 18, 1)), 0.016)
	b.tube("steel", PackedVector3Array([Vector3(-0.27, 0.06, 0), Vector3(-0.24, 0.05, 0.2), Vector3(-0.05, 0.03, 0.31), Vector3(0.15, 0.04, 0.27), Vector3(0.27, 0.06, 0)].map(func(v: Vector3) -> Vector3: return w * v)), 0.009, 5, 0.0)
	var k: Transform3D = KitMesh.xf(SEAT_BLACK, Vector3(0, -9, 0))
	for y: int in 2:
		for s: float in [-1.0, 1.0]:
			b.box("wood:#7d8a86", Vector3(0.72, 0.16, 0.03), k * KitMesh.xf(Vector3(0, 0.11 + y * 0.2, s * 0.22)), 0.007)
			b.box("wood:#7d8a86", Vector3(0.03, 0.16, 0.44), k * KitMesh.xf(Vector3(s * 0.35, 0.11 + y * 0.2, 0)), 0.007)
	b.box("paint:#2a211a", Vector3(0.66, 0.36, 0.4), k * KitMesh.xf(Vector3(0, 0.2, 0)), 0.01)
	for z: int in 3:
		b.box("wood:#8d9994", Vector3(0.78, 0.028, 0.15), k * KitMesh.xf(Vector3(0, SEAT_H - 0.03, (z - 1) * 0.162)), 0.007)


## A slate against the crate, with a stroke for each bottle.
static func slate(strokes: int) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(6111, {}, "restored")
	var lean: Transform3D = KitMesh.xf(Vector3(0.62, 0.0, 1.2), Vector3(-17, 6, 0))
	b.box("paint:#2f3a3b", Vector3(0.6, 0.4, 0.025), lean * KitMesh.xf(Vector3(0, 0.24, 0)), 0.006)
	for s: float in [-1.0, 1.0]:
		b.box(TIMBER, Vector3(0.05, 0.48, 0.045), lean * KitMesh.xf(Vector3(s * 0.31, 0.24, 0)), 0.01)
		b.box(TIMBER, Vector3(0.66, 0.05, 0.045), lean * KitMesh.xf(Vector3(0, 0.24 + s * 0.215, 0)), 0.01)
	for k: int in strokes:
		var at := Vector3(-0.2 + (k % 5) * 0.045 + (k / 5 % 2) * 0.24, 0.31 - (k / 10) * 0.13, 0.015)
		if k % 5 == 4:
			at.x -= 0.112
			b.box("paint:#e9e9e2", Vector3(0.012, 0.21, 0.005), lean * KitMesh.xf(at, Vector3(0, 0, 62)), 0.001)
		else:
			b.box("paint:#e9e9e2", Vector3(0.012, 0.1, 0.005), lean * KitMesh.xf(at, Vector3(0, 0, 4.0 * sin(k * 2.1))), 0.001)
	_done(root, b, NEAR_M)
	return root


## A storm lantern. Lit, it has an OmniLight3D called "Light".
static func lantern(lit: bool) -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(6112, {}, "repaired")
	b.add("paint:#b0402e", KitMesh.lathe(_p([[0.0, 0.0], [0.085, 0.0], [0.09, 0.012], [0.09, 0.05], [0.06, 0.066], [0.045, 0.07], [0.045, 0.085], [0.0, 0.085]]), 16), Transform3D.IDENTITY)
	b.add("paint:#b0402e", KitMesh.lathe(_p([[0.05, 0.235], [0.062, 0.24], [0.058, 0.26], [0.036, 0.275], [0.036, 0.3], [0.05, 0.305], [0.03, 0.325], [0.0, 0.33]]), 16), Transform3D.IDENTITY)
	for s: float in [-1.0, 1.0]:
		b.rod("dark_steel", Vector3(s * 0.08, 0.05, 0), Vector3(s * 0.085, 0.25, 0), 0.008, 5)
		b.rod("dark_steel", Vector3(s * 0.085, 0.25, 0), Vector3(s * 0.045, 0.285, 0), 0.008, 5)
	b.tube("dark_steel", PackedVector3Array([Vector3(-0.085, 0.24, 0), Vector3(-0.075, 0.36, 0.01), Vector3(0, 0.41, 0.015), Vector3(0.075, 0.36, 0.01), Vector3(0.085, 0.24, 0)]), 0.006, 5, 0.0)
	b.add("trim:warm" if lit else CORK, KitMesh.lathe(_p([[0.0, 0.085], [0.014, 0.09], [0.02, 0.112], [0.01, 0.145], [0.0, 0.165]] if lit else [[0.0, 0.085], [0.01, 0.086], [0.01, 0.105], [0.0, 0.106]]), 8), Transform3D.IDENTITY)
	b.add("glasshouse", KitMesh.lathe(_p([[0.045, 0.08], [0.066, 0.12], [0.068, 0.16], [0.05, 0.235]]), 16), Transform3D.IDENTITY)
	_done(root, b, NEAR_M)
	if lit:
		var light := OmniLight3D.new()
		light.name = "Light"
		light.position = Vector3(0, 0.2, 0)
		light.light_color = Color(1.0, 0.76, 0.45)
		light.light_energy = 1.1
		light.omni_range = 5.0
		light.shadow_enabled = false
		light.distance_fade_enabled = true
		light.distance_fade_begin = 45.0
		light.distance_fade_length = 15.0
		root.add_child(light)
	return root


## The rolled note in the duck's beak: seen once it has squeaked.
static func roll() -> Node3D:
	var root := Node3D.new()
	var b := KitMesh.Builder.new(6113, {}, "restored")
	b.cyl(PAPER, 0.022, 0.15, KitMesh.xf(Vector3(-0.075, 0, 0), Vector3(0, 0, -90)), 0.004, 10)
	b.cyl("paint:#b3392c", 0.024, 0.02, KitMesh.xf(Vector3(-0.01, 0, 0), Vector3(0, 0, -90)), 0.003, 10)
	_done(root, b, NEAR_M)
	return root


static func tern() -> Node3D:
	return OuterProps.tern()


## The whole set standing as it does after some squares have been filled: {square: "wp"}.
static func full(at: Dictionary, lit: bool) -> Node3D:
	var root: Node3D = table()
	for sq: String in at:
		var p: Node3D = piece(str(at[sq]).substr(1), str(at[sq]).left(1))
		p.position = square(sq)
		if str(at[sq]).left(1) == "b":
			p.rotation.y = PI
		root.add_child(p)
	var lamp: Node3D = lantern(lit)
	lamp.position = LANTERN
	root.add_child(lamp)
	root.add_child(slate(7))
	return root


static func start() -> Dictionary:
	var at: Dictionary = {}
	for f: int in 8:
		var file: String = String.chr(97 + f)
		at[file + "1"] = "w" + "rnbqkbnr"[f]
		at[file + "2"] = "wp"
		at[file + "7"] = "bp"
		at[file + "8"] = "b" + "rnbqkbnr"[f]
	at["b1"] = "wduck"
	return at


## tools/tw_fun_props.gd.
static func board() -> Array:
	var out: Array = [[full(start(), true), "set"], [bottle(false), "bottle"], [bottle(true, true), "opened"]]
	for side: String in ["w", "b"]:
		for kind: String in ["p", "r", "n", "b", "q", "k"]:
			var big := Node3D.new()
			var one: Node3D = piece(kind, side)
			one.scale = Vector3.ONE * 5.0
			big.add_child(one)
			out.append([big, side + kind])
	var ducky := Node3D.new()
	var d: Node3D = piece("duck", "w")
	d.scale = Vector3.ONE * 5.0
	ducky.add_child(d)
	out.append([ducky, "duck"])
	var l := Node3D.new()
	var lamp: Node3D = lantern(true)
	lamp.scale = Vector3.ONE * 4.0
	l.add_child(lamp)
	out.append([l, "lantern"])
	return out
