extends RefCounted
## Things that stay in town. The clocks are from Anvil's railway, the
## sign and spigot from the Ochre sign crews. The fruit tree and the kite
## use the same models as Verdance's gardens. New joinery uses KitMesh and
## the game's stock surfaces. Local +Z is the front of each piece.

const Clocks := preload("res://planet/planets/anvil/foundry_job_props_row.gd")
const Signs := preload("res://planet/planets/ochre/ochre_signs_props.gd")
const Gardens := preload("res://planet/sites/town_gardens.gd")
const TIMBER := "wood:#885434"
const WALNUT := "wood:#4d3024"
const CREAM := "paint:#efe1bd"
const BRASS := "paint:#bc8d4d"
const GREEN := "paint:#2c7866"
const IRON := "dark_steel"


static func build(kind: String, saved: Dictionary) -> Node3D:
	var root := Node3D.new()
	var done: bool = saved.get("done", false) == true
	var b := KitMesh.Builder.new(702, {}, "restored" if done else "repaired")
	match kind:
		"piano":
			_piano(b, done)
		"clock":
			Clocks.clock(b, 1, done)
		"board":
			Signs.sign_board(b, 2, done)
			if done:
				for i: int in 3:
					var at := Signs.BOARD_AT + Vector3(0, 0.35 * (1 - i), 0.035)
					Signs.letters(root, str(["06:15", "12:40", "21:05"][i]), at, Vector2(1.7, 0.25), Signs.INK)
		"tree":
			Gardens._fruit_tree(b, Transform3D.IDENTITY, 1.0)
			_kite(root, saved)
		"tap":
			Signs.tap(b)
			var valve := KitMesh.Builder.new(703)
			Signs.wheel(valve)
			var wheel := KitMesh.instance(valve)
			wheel.position = Signs.WHEEL_AT
			root.add_child(wheel)
			if done or "vf_tap_water" in saved.get("steps", []):
				var pool := Signs.pool()
				pool.position = Signs.BASIN_AT + Vector3.UP * Signs.WATER_FULL
				root.add_child(pool)
			if done:
				# A sprig from the window box in the tin cup beside the tap.
				var bloom := Vector3(0.42, 1.02, -0.31)
				b.rod(GREEN, Vector3(0.255, 0.72, -0.33), bloom, 0.012, 5)
				b.box("paint:#799649", Vector3(0.16, 0.025, 0.076),
						KitMesh.xf(Vector3(0.41, 0.92, -0.32), Vector3(0, 0, 31)), 0.009)
				var face := KitMesh.xf(bloom, Vector3(56, 0, 0))
				b.cyl(CREAM, 0.08, 0.045, face, 0.006, 12)
				b.cyl(BRASS, 0.033, 0.02, face.translated_local(Vector3.UP * 0.035), 0.005, 8)
		"nest":
			_bird_box(b, done or "vf_nest_roof" in saved.get("steps", []))
			if done:
				_fasten(b)
	var body := KitMesh.instance(b)
	_leaves(body)
	root.add_child(body)
	return root


## The fruit tree's crowns are cards with leaves cut out of them. The kit does not know that surface:
## without the plants' own material they stand there as bare white sheets.
static func _leaves(body: MeshInstance3D) -> void:
	var mesh := body.mesh as ArrayMesh
	for i: int in mesh.get_surface_count():
		if mesh.surface_get_name(i) == "hedge_leaf":
			body.set_surface_override_material(i, FloraKit.material())


static func _piano(b: KitMesh.Builder, done: bool) -> void:
	# A narrow dance hall upright. The keys sit under a rolled fallboard.
	b.box(WALNUT, Vector3(1.65, 1.18, 0.4), KitMesh.xf(Vector3(0, 0.59, -0.16)), 0.025)
	b.box(TIMBER, Vector3(1.54, 0.5, 0.04), KitMesh.xf(Vector3(0, 0.32, 0.06)), 0.018)
	b.box(WALNUT, Vector3(1.73, 0.065, 0.49), KitMesh.xf(Vector3(0, 1.2, -0.16)), 0.02)
	b.box(WALNUT, Vector3(1.69, 0.11, 0.44), KitMesh.xf(Vector3(0, 0.68, 0.22)), 0.02)
	b.box(BRASS, Vector3(1.61, 0.012, 0.012), KitMesh.xf(Vector3(0, 0.7, 0.442)), 0.003)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.79
		b.box(WALNUT, Vector3(0.1, 0.8, 0.42), KitMesh.xf(Vector3(x, 0.38, 0.22)), 0.018)
		for y: float in [0.06, 0.59, 0.8]:
			b.box(TIMBER, Vector3(0.12, 0.046, 0.47), KitMesh.xf(Vector3(x, y, 0.23)), 0.01)
		b.box(TIMBER, Vector3(0.64, 0.28, 0.046), KitMesh.xf(Vector3(side * 0.37, 1.0, 0.06)), 0.022)
	for i: int in 42:
		var x := (i - 20.5) * 0.034
		var y := 0.737 if i == 20 and not done else 0.758
		b.box(CREAM, Vector3(0.032, 0.04, 0.34), KitMesh.xf(Vector3(x, y, 0.237)), 0.002)
		if i == 20:
			b.cyl(GREEN, 0.012, 0.004, KitMesh.xf(Vector3(x, y + 0.021, 0.368)), 0.0, 10)
		if i % 7 in [0, 1, 3, 4, 5]:
			b.box(IRON, Vector3(0.023, 0.035, 0.19), KitMesh.xf(Vector3(x + 0.017, 0.789, 0.172)), 0.003)
	for k: int in 3:
		b.box(BRASS, Vector3(0.045, 0.04, 0.2), KitMesh.xf(Vector3((k - 1) * 0.08, 0.08, 0.15), Vector3(8, 0, 0)), 0.013)
	b.box(BRASS, Vector3(0.32, 0.07, 0.02), KitMesh.xf(Vector3(0, 1.02, 0.095)), 0.01)


static func _bird_box(b: KitMesh.Builder, roof: bool) -> void:
	b.box("concrete", Vector3(0.51, 0.3, 0.51), KitMesh.xf(Vector3.ZERO), 0.045)
	b.box(WALNUT, Vector3(0.14, 1.66, 0.14), KitMesh.xf(Vector3(0, 0.85, 0)), 0.012)
	for s: float in [-1.0, 1.0]:
		b.rod(TIMBER, Vector3(0, 1.18, 0), Vector3(s * 0.3, 1.58, 0), 0.035, 6)
	b.box(TIMBER, Vector3(0.86, 0.09, 0.81), KitMesh.xf(Vector3(0, 1.6, 0)), 0.01)
	for i: int in 5:
		for side: float in [-1.0, 1.0]:
			b.box(CREAM, Vector3(0.136, 0.64, 0.043), KitMesh.xf(Vector3((i - 2) * 0.14, 1.95, side * 0.31)), 0.006)
	for side: float in [-1.0, 1.0]:
		b.box(TIMBER, Vector3(0.046, 0.64, 0.58), KitMesh.xf(Vector3(side * 0.322, 1.95, 0)), 0.006)
	for z: float in [-0.33, 0.33]:
		b.box(GREEN, Vector3(0.72, 0.09, 0.022), KitMesh.xf(Vector3(0, 1.68, z)), 0.006)
	b.cyl(BRASS, 0.127, 0.028, KitMesh.xf(Vector3(0, 2, 0.336), Vector3(90, 0, 0)), 0.008, 20)
	b.cyl(IRON, 0.101, 0.03, KitMesh.xf(Vector3(0, 2, 0.343), Vector3(90, 0, 0)), 0.004, 20)
	b.rod(WALNUT, Vector3(0, 1.8, 0.33), Vector3(0, 1.8, 0.51), 0.023)
	if roof:
		for s: float in [-1.0, 1.0]:
			b.box(GREEN, Vector3(0.56, 0.075, 0.95), KitMesh.xf(Vector3(s * 0.23, 2.32, 0), Vector3(0, 0, -s * 25)), 0.012)
			for z: float in [-0.32, 0.32]:
				b.cyl(BRASS, 0.021, 0.04, KitMesh.xf(Vector3(s * 0.3, 2.33, z)), 0.006, 8)
		b.rod("steel", Vector3(0, 2.45, -0.48), Vector3(0, 2.45, 0.48), 0.045, 8)


static func _fasten(b: KitMesh.Builder) -> void:
	# The catch folds over the right eave and down the face of the box.
	b.box(BRASS, Vector3(0.085, 0.035, 0.17), KitMesh.xf(Vector3(0.23, 2.29, 0.405)), 0.006)
	b.box(BRASS, Vector3(0.085, 0.16, 0.035), KitMesh.xf(Vector3(0.23, 2.21, 0.34)), 0.006)
	b.cyl(IRON, 0.022, 0.032, KitMesh.xf(Vector3(0.23, 2.17, 0.35), Vector3(90, 0, 0)), 0.004, 8)
	# A single pale feather caught under the ridge cap.
	var quill := Vector3(0, 2.45, 0.45)
	var along := Vector3(0.6, 0.8, 0)
	var across := Vector3(-0.8, 0.6, 0)
	b.rod(BRASS, quill, quill + along * 0.42, 0.014, 6)
	for i: int in 7:
		var start := quill + along * (0.08 + i * 0.041) + Vector3.BACK * ((i - 3) * 0.002)
		var width := 0.09 - 0.007 * (i - 3) * (i - 3)
		for side: float in [-1.0, 1.0]:
			var rib := along * 0.093 + across * side * width
			b.box(CREAM, Vector3(0.018, rib.length(), 0.037), KitMesh.look_y(start + rib * 0.5, rib), 0.004)


static func _kite(root: Node3D, saved: Dictionary) -> void:
	if saved.get("done", false):
		var flying := DecorProps.wren_kite()
		flying.position = Vector3(0.83, 0, 0.44)
		root.add_child(flying)
	elif "vf_kite_down" not in saved.get("steps", []):
		var pole := DecorProps.wren_kite()
		var cloth := pole.get_node("Anim") as Node3D
		pole.remove_child(cloth)
		pole.free()
		cloth.position = Vector3(0.48, 2.11, 0.84)
		cloth.rotation_degrees = Vector3(-74, 9, 31)
		root.add_child(cloth)
