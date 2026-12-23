extends Node3D
## Swept litter left by the flood at the landing yard. The pad is outside
## SphereField's production area. Supply loose pieces to the normal scoop
## pulse, with no effect on the surrounding hexes' cleanup percentages.
## Each row is a persistent sweep id, append new rows instead of sorting them.
## Item, deck x/z, yaw in degrees, longest dimension in metres, optional roll.
const SCRAPS: Array = [
	# A discarded terminal just inside the near drain.
	["crt_monitor", 4.26, -2.65, 198, 0.82],
	["keyboard", 3.80, -3.32, 169, 0.81],
	["happy_tube", 5.12, -2.42, 219, 1.02],
	["wire_reel", 4.86, -3.19, 205, 0.55],
	["paper_pile", 3.57, -2.44, 26, 0.86],
	["ewaste_pile", 3.92, -1.84, -24, 0.75],
	["fern_jug", 3.23, -3.30, 213, 0.58],
	["can_crushed", 3.49, -2.89, 73, 0.21, 90],
	["box_crushed", 4.86, -1.75, 12, 0.81],
	# Repair supplies, spilled down the other side of the lane.
	["crate_parts", -5.41, -3.68, 75, 0.92],
	["box_open", -6.34, -3.37, 6, 1.04],
	["tarp_heap", -5.96, -4.31, 25, 1.15],
	["can_press", -5.09, -4.31, 147, 0.78],
	["work_helmet", -4.56, -3.78, -33, 0.48],
	["paper_pile", -4.04, -3.59, 22, 0.83],
	["solar_shard", -4.12, -4.23, 32, 0.7],
	["bottle_pet", -3.39, -4.16, 42, 0.43, 90],
	["can_crushed", -3.11, -4.64, 75, 0.25, 90],
	["bottle_pet", -2.95, -3.92, -86, 0.34, 90],
	["box_crushed", -5.23, -3.04, 36, 0.8],
	# Snags in the slab joints. Leave the direct line to the workbench clear.
	["bot_bin", 3.57, 0.4, 207, 0.81],
	["box_open", 4.29, 0.78, 192, 1.13],
	["tarp_heap", 3.91, 1.47, 51, 1.0],
	["paper_pile", 3.01, 0.05, -14, 0.68],
	["bottle_pet", 2.59, -0.31, 63, 0.37, 90],
	["arc_cell", 3.11, 0.65, 202, 0.46],
	["bottle_pet", 1.85, 1.8, 99, 0.34, 90],
	["box_crushed", 2.19, 3.09, 44, 0.95],
	["happy_tube", 2.99, 3.44, 191, 0.97],
	["crt_monitor", 1.58, 3.99, 207, 0.88],
	["can_crushed", 1.70, 3.32, 21, 0.24],
	["paper_pile", 1.12, 3.67, -7, 0.86],
	["ewaste_pile", 0.94, 5.73, 76, 0.82],
	["bottle_pet", 0.57, 5.34, 81, 0.41, 90],
	["box_open", -4.61, 0.24, -33, 0.96],
	["crate_parts", -5.35, 0.46, -74, 0.8],
	["ewaste_pile", -4.14, -0.38, -29, 0.88],
	["paper_pile", -3.46, -0.18, 125, 0.97],
	["can_crushed", -3.27, -0.74, 50, 0.22, 90],
	["fern_jug", -2.12, 2.53, 134, 0.62],
	["wire_reel", -4.36, 0.95, 155, 0.62],
	["keyboard", -4.84, 1.63, 19, 0.66],
	["paper_pile", -5.4, 2.04, 69, 0.79],
	# At the edge of the starting sweep if the world opens without the film.
	["arc_cell", -1.61, 2.15, 153, 0.57],
	["paper_pile", -2.02, 1.93, -34, 0.61],
	["box_crushed", -2.22, -5.15, 20, 0.74],
	["pc_case", -2.97, -5.55, 119, 0.89, 90],
	# The film leaves Lumi beside the pod looking toward the workbench.
	# These tapes and their radio lie just ahead, clear of his exit ramp.
	["mix_tapes", -3.99, 6.17, 82, 0.51],
	["bottle_pet", -1.58, -5.41, -28, 0.41, 90],
	["cable_spool", -3.95, -4.91, 29, 0.55],
	["can_crushed", 2.51, -2.33, 19, 0.22, 90],
	["solar_shard", 3.46, -1.41, 34, 0.61],
	["mix_tapes", 3.3, -1.04, 206, 0.54],
	["can_crushed", 3.22, -0.61, 13, 0.25],
	["box_crushed", 2.22, 2.22, 81, 0.55],
	["bottle_pet", 0.67, 4.77, 16, 0.31, 90],
	["can_crushed", -3.54, -1.51, 51, 0.24, 90],
	["tarp_heap", -6.23, -0.8, -35, 0.96],
	["cable_spool", -5.73, -0.34, 83, 0.45],
	["wave_radio", -4.56, 5.96, 92, 1.06],
	["paper_pile", -3.18, -2.38, 51, 0.61],
]
const SWEPT := "verdance_quay_swept"
const DECK := 0.075

const TINT := {
	"tarp_heap": Color("456078"), "crate_parts": Color("658575"), "box_open": Color("b08460"),
	"box_crushed": Color("8b6551"), "pc_case": Color("9e8972"), "paper_pile": Color("c6b598"),
	"coolant_tank": Color("ad5e3e"), "bottle_pet": Color("a8c3cd"), "can_crushed": Color("d44a32")
}
const FLAKES := 9
const SHADE_RES := 256
const PX_PER_M := SHADE_RES / 21.0

# Existing salvage definitions supply the material and yield. Even the larger
# shells are empty, so each fits in one normal bite.
const SALVAGE_MODELS := {
	"crt_monitor": "Television_01", "keyboard": "circuit_board", "pc_case": "classic_laptop",
	"cable_spool": "rusted_wheel_rim_01", "paper_pile": "garden_gloves_01",
	"ewaste_pile": "circuit_board", "bottle_pet": "multi_cleaner_bottle",
	"can_crushed": "can_rusted", "box_crushed": "cardboard_box_01",
	"crate_parts": "plastic_crate_01", "box_open": "cardboard_box_01",
	"tarp_heap": "trashbag", "coolant_tank": "oil_tin", "work_helmet": "plastic_bottle_gallon",
	"solar_shard": "wine_bottles_01", "power_cell": "russian_food_cans_01",
	# Reskinned salvage keeps the old slot's model, yield and save ID.
	"wave_radio": "circuit_board", "mix_tapes": "circuit_board", "wire_reel": "rusted_wheel_rim_01",
	"arc_cell": "russian_food_cans_01", "can_press": "oil_tin", "fern_jug": "multi_cleaner_bottle",
	"happy_tube": "classic_laptop", "bot_bin": "plastic_crate_01"
}

var _flakes: MultiMesh
var _pulls: Array[Dictionary] = []
var _pieces: Dictionary = {}
var _salvage := {}
var _shade: ImageTexture
var _ink := PackedByteArray()
var _overlap := PackedInt32Array()
var _fixtures: Dictionary
var _upright: bool
var _skip: bool
var _has_bin: bool  # the bin and scale stand (they are built by the player)


func _ready() -> void:
	set_process(false)
	name = "QuaySalvage"
	for type_id: String in Economy.junk_ids:
		for model: Dictionary in Economy.junk_types[type_id]["models"]:
			_salvage[model["id"]] = [type_id, minf(model["vol"], SphereField.FLAT_BITE_VOL)]
	var groups := {}
	var cleared: Dictionary = GameState.flags.get(SWEPT, {})
	for i: int in SCRAPS.size():
		if cleared.has(str(i)) or SCRAPS[i][0] == "wave_radio":
			continue  # the radio is not litter: it plays (systems/extras/radio.gd stands it here)
		var row: Array = SCRAPS[i]
		if not groups.has(row[0]):
			groups[row[0]] = []
		groups[row[0]].append(i)
	for item: String in groups:
		_batch(item, groups[item])
	if not _pieces.is_empty():
		add_to_group("local_salvage")
	_fixtures = _fixture_frames()
	if not _pieces.is_empty() or not _fixtures.is_empty():
		_ink.resize(SHADE_RES * SHADE_RES)
		_overlap.resize(_ink.size())
		if not _fixtures.is_empty():
			var camp: Variant = GameState.world.get("camp")
			var bin: Variant = GameState.world.get("trash_bin")
			_upright = camp is Dictionary and bool(camp.get("bench", false))
			_skip = bin is Dictionary and int(bin.get("level", 1)) > 1
			_workbench(_upright, 1)
			if Camp.bin_ok():
				_bin_stands()
			else:
				TrashBin.events.built.connect(_bin_built)
			YardArt.events.bench_pose.connect(_bench_pose)
			TrashBin.events.changed.connect(_bin_changed)
			# The radio's own contact: it lies here as long as this deck shows (up to the base upgrade).
			_base(Transform3D(Basis(Vector3.UP, deg_to_rad(Radio.FLOOR_YAW)), Radio.FLOOR), 0, 0, Vector2(0.13, 0.42), 0.2, 200, 1)
		for id: int in _pieces:
			_contact(id, 1)
		_shade = ImageTexture.create_from_image(_shade_map())
		visibility_changed.connect(_show_contact)
		_show_contact()
	_scatter()
	_weeds()


## Use the actual anchors of the starting yard. Keep the permanent contact
## in the same mask as the pickups, even after the last scrap is collected.
func _fixture_frames() -> Dictionary:
	var site := get_parent()
	if not site or not site.has_method("anchors"):
		return {}
	var anchors: Dictionary = site.call("anchors")
	var frames := {}
	for key: String in ["bench", "bin", "depot"]:
		if not anchors.has(key):
			return {}
		var slot: Array = anchors[key]
		frames[key] = Transform3D(Basis(Vector3.UP, slot[1]), slot[0])
	return frames


## An elevated cabinet casts a wide, faint shadow. Its feet darken only
## the spots where rubber actually meets the stone. All sizes in metres.
func _base(xf: Transform3D, x: float, z: float, inset: Vector2, edge: float, weight: float, amount: int) -> void:
	var p := xf * Vector3(x, 0, z)
	var u := Vector2(xf.basis.x.x, -xf.basis.x.z).normalized()
	_stamp(Vector2(p.x, p.z), u, inset * PX_PER_M, Vector2.ONE * (edge * PX_PER_M), weight, amount)


func _workbench(repaired: bool, amount: int) -> void:
	var xf: Transform3D = _fixtures["bench"]
	if not repaired:
		xf *= Camp.BROKEN_DELTA
	_base(xf, 0, 0, Vector2(0.76, 0.18), 0.68, 105, amount)
	for x: float in [-0.65, 0.68]:
		_base(xf, x, 0, Vector2(0.31, 0.25), 0.39, 133, amount)
	for x: float in [-1.04, -0.26, 0.32, 1.04]:
		for z: float in [-0.32, 0.32]:
			_base(xf, x, z, Vector2(0.026, 0.026), 0.14, 85, amount)


func _bin(large: bool, amount: int) -> void:
	var xf: Transform3D = _fixtures["bin"]
	if large:
		_base(xf, 0, 0, Vector2(0.91, 0.59), 0.52, 185, amount)
		for z: float in [-0.5, 0.5]:
			_base(xf, 0, z, Vector2(1.0, 0.06), 0.22, 133, amount)
	else:
		xf.basis *= Basis(Vector3.UP, 0.18)
		_base(xf, 0, 0, Vector2(0.24, 0.25), 0.54, 190, amount)
		# The dented bin includes one small bag and can at its feet.
		_base(xf, -0.6, 0.44, Vector2(0.071, 0.071), 0.18, 175, amount)
		_base(xf, 0.5, 0.62, Vector2(0.014, 0.014), 0.085, 144, amount)
		for x: float in [-0.31, 0.31]:
			for z: float in [-0.33, 0.33]:
				_base(xf, x, z, Vector2(0.016, 0.049), 0.18, 118, amount)


func _bench_pose(bench: Node3D, upright: bool) -> void:
	if _upright == upright or not is_instance_valid(bench) or not bench.get_parent():
		return
	if not bench.get_parent().is_ancestor_of(self):
		return
	_workbench(_upright, -1)
	_upright = upright
	_workbench(_upright, 1)
	_shade.update(_shade_map())


func _bin_stands() -> void:
	_has_bin = true
	_bin(_skip, 1)
	var r := Depot.PAD_RADIUS
	_base(_fixtures["depot"], 0, 0, Vector2.ONE * (r * 0.95 - 0.095), 0.25, 126, 1)
	_base(_fixtures["depot"], r * 1.05, -r * 0.6, Vector2(0.09, 0.09), 0.22, 205, 1)


func _bin_built() -> void:
	if not _has_bin:
		_bin_stands()
		_shade.update(_shade_map())


func _bin_changed(level: int) -> void:
	if not _has_bin:
		_skip = level > 1
		return
	if _skip == (level > 1):
		return
	_bin(_skip, -1)
	_skip = level > 1
	_bin(_skip, 1)
	_shade.update(_shade_map())


## Pad coordinates are local metres, just like the pickups. Bake soft contact
## shade to a single R8 mask. Use the rotated, scaled mesh's footprint, including
## bottles resting on their sides. Only update that footprint on removal.
func _contact(id: int, sign_v: int) -> void:
	var row: Array = SCRAPS[id]
	var piece: Array = _pieces[id]
	var xf: Transform3D = piece[2]
	var yaw := deg_to_rad(float(row[3]))
	var pose := Transform3D(Basis(Vector3.UP, -yaw) * xf.basis, Vector3.ZERO)
	var size := (pose * (piece[0] as MultiMesh).mesh.get_aabb()).size
	# The open box's floor is narrower than its projecting flaps.
	var foot := Vector2(size.x, size.z) * (0.5 * PX_PER_M)
	if row[0] == "box_open":
		foot *= Vector2(0.68, 0.85)
	# Crates meet the slab along their rails. Rounded heaps and spools
	# leave the corners exposed. Keep a soft edge beyond either base.
	var round_base: bool = row[0] in ["tarp_heap", "cable_spool", "wire_reel", "fern_jug", "arc_cell", "work_helmet"]
	var inner := foot * (0.09 if round_base else 0.77)
	var start := 0.23 if round_base else 0.0
	var loft := smoothstep(0.02, 0.42, size.y)
	var edge := foot - inner + Vector2.ONE * (lerpf(0.127, 0.247, loft) * PX_PER_M)
	var strength := lerpf(146.0, 239.0, smoothstep(0.015, 0.27, size.y))
	_stamp(Vector2(row[1], row[2]), Vector2.from_angle(yaw), inner, edge, strength, sign_v, start)


func _stamp(at: Vector2, u: Vector2, inner: Vector2, edge: Vector2, strength: float, sign_v: int, start: float = 0.0) -> void:
	var center := at * PX_PER_M + Vector2.ONE * (SHADE_RES * 0.5 - 0.5)
	var outer := inner + edge
	var extent := u.abs() * outer.x + u.orthogonal().abs() * outer.y
	var x0 := maxi(0, ceili(center.x - extent.x))
	var x1 := mini(SHADE_RES, floori(center.x + extent.x) + 1)
	for z: int in range(maxi(0, ceili(center.y - extent.y)), mini(SHADE_RES, floori(center.y + extent.y) + 1)):
		var local_z := u.orthogonal() * (center.y - z)
		for x: int in range(x0, x1):
			var delta := ((u * (x - center.x) + local_z).abs() - inner).max(Vector2.ZERO) / edge
			if delta.length_squared() >= 1.0:
				continue
			var falloff := 1.0 - smoothstep(start, 1.0, delta.length())
			var i := z * SHADE_RES + x
			_overlap[i] += sign_v * roundi(strength * falloff)
			_ink[i] = mini(255, _overlap[i])


func _shade_map() -> Image:
	return Image.create_from_data(SHADE_RES, SHADE_RES, false, Image.FORMAT_R8, _ink)


func _show_contact() -> void:
	if is_visible_in_tree():
		OutpostPad.deck_material().set_shader_parameter("salvage_contact", _shade)
	else:
		_hide_contact()
		if not _pulls.is_empty():
			_process(LitterView.SCOOP_S)


func _hide_contact() -> void:
	if _shade and OutpostPad.deck_material().get_shader_parameter("salvage_contact") == _shade:
		OutpostPad.deck_material().set_shader_parameter("salvage_contact", null)


func _exit_tree() -> void:
	_hide_contact()


func _batch(item: String, ids: Array) -> void:
	var mesh := JunkLooks.kit_item(item, 0)
	if mesh == null:
		return
	if TINT.has(item):
		# Isolate the quay's patina from the shared kit, keeping it in flight.
		mesh = mesh.duplicate() as Mesh
		var mat := mesh.surface_get_material(0).duplicate() as ShaderMaterial
		mat.set_shader_parameter("albedo", TINT[item])
		mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = ids.size()
	var bounds := mesh.get_aabb()
	for slot: int in ids.size():
		var id: int = ids[slot]
		var row: Array = SCRAPS[id]
		var b := Basis(Vector3.UP, deg_to_rad(row[3]))
		if row.size() > 5:
			b *= Basis(Vector3.BACK, deg_to_rad(row[5]))
		b = b.scaled(Vector3.ONE * (float(row[4]) / bounds.get_longest_axis_size()))
		# The piece shader settles the bottom 12 mm into the ground.
		var xf := Transform3D(b, Vector3.ZERO)
		var rotated := xf * bounds
		xf.origin = Vector3(row[1], DECK + 0.012, row[2]) - Vector3(rotated.get_center().x, rotated.position.y, rotated.get_center().z)
		mm.set_instance_transform(slot, xf)
		_pieces[id] = [mm, slot, xf]
	var draw := MultiMeshInstance3D.new()
	draw.name = item
	draw.multimesh = mm
	draw.visibility_range_end = 50
	draw.set_meta("no_collide", true)
	add_child(draw)


## The nine scraps belonging to one pickup come loose with it. Only the
## existing slots move, and only until the pickup is halfway to the hopper.
func _pull_paper(id: int, at: Vector3) -> void:
	var first := id * FLAKES
	if Settings.reduced_motion:
		_clear_paper(first)
		return
	var start: Array[Transform3D] = []
	for k: int in FLAKES:
		start.append(_flakes.get_instance_transform(first + k))
	_pulls.append({"first": first, "start": start, "at": at, "age": 0.0})
	set_process(true)


func _clear_paper(first: int) -> void:
	for k: int in FLAKES:
		_flakes.set_instance_transform(first + k, Transform3D(Basis.IDENTITY, Vector3.DOWN))


func _process(delta: float) -> void:
	for i: int in range(_pulls.size() - 1, -1, -1):
		var pull := _pulls[i]
		var first: int = pull["first"]
		var age := float(pull["age"]) + delta
		if age >= LitterView.SCOOP_S or Settings.reduced_motion:
			_clear_paper(first)
			_pulls.remove_at(i)
			continue
		pull["age"] = age
		var at: Vector3 = pull["at"]
		var start: Array[Transform3D] = pull["start"]
		for k: int in FLAKES:
			var xf := start[k]
			var to := xf.origin.lerp(at, LitterView.SCOOP_PULL)
			_flakes.set_instance_transform(first + k, LitterView.swept_sheet(xf, to, age / LitterView.SCOOP_S))
	if _pulls.is_empty():
		set_process(false)


## The street material shades the edges touching the ground. Give the
## original two triangles a diagonal fold, so only the low corners get dirty.
static func _wrapper() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-0.5, 0.05, -0.5)
	var b := Vector3(0.5, 0, -0.5)
	var c := Vector3(0.5, 0.05, 0.5)
	var d := Vector3(-0.5, 0, 0.5)
	for p: Vector3 in [a, b, c, a, c, d]:
		st.set_color(Color.WHITE)
		st.set_uv(Vector2(p.x + 0.5, p.z + 0.5))
		st.set_normal(Vector3.UP)
		st.add_vertex(p)
	st.generate_tangents()
	return st.commit()


## Thin windrows of grit and wrappers catch against each larger piece.
## Stable per-piece randomness keeps the scatter put across partial clears.
func _scatter() -> void:
	var sheet := _wrapper()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/litter_carpet.gdshader")
	mat.set_shader_parameter("atlas", preload("res://art/models/junk/litter_atlas.png"))
	mat.set_shader_parameter("normal_atlas", preload("res://art/models/junk/litter_normal.png"))
	sheet.surface_set_material(0, mat)
	_flakes = MultiMesh.new()
	_flakes.transform_format = MultiMesh.TRANSFORM_3D
	_flakes.use_colors = true
	_flakes.mesh = sheet
	_flakes.instance_count = FLAKES * SCRAPS.size()
	var rng := RandomNumberGenerator.new()
	for i: int in SCRAPS.size():
		rng.seed = i * 1777 + 219
		var row: Array = SCRAPS[i]
		for k: int in FLAKES:
			var slot := i * FLAKES + k
			if not _pieces.has(i):
				_flakes.set_instance_transform(slot, Transform3D(Basis.IDENTITY, Vector3.DOWN))
				continue
			var scale_m := rng.randf_range(0.67, 1.15)
			var yaw := rng.randf_range(-PI, PI)
			var pos := Vector3(row[1] + rng.randfn(0, 0.48), DECK + rng.randf_range(0.004, 0.009), row[2] + rng.randfn(0, 0.69))
			var tint := rng.randf_range(0.63, 0.96)
			var kind := rng.randi_range(0, SphereLitter.KINDS.size() - 1)
			var spec: Array = SphereLitter.KINDS[kind]
			var size := Vector2(spec[0], spec[1]) * scale_m
			var lift := (size.x + size.y) * 0.5 * SphereLitter.FOLDS[kind]
			var b := Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3(size.x, lift, size.y))
			_flakes.set_instance_transform(slot, Transform3D(b, pos))
			_flakes.set_instance_color(slot, Color(tint, tint, tint, (kind + 0.5) / 16.0))
	var draw := MultiMeshInstance3D.new()
	draw.multimesh = _flakes
	draw.visibility_range_end = 38
	draw.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	draw.set_meta("no_collide", true)
	add_child(draw)


## Thin sedge in the 5 cm joints. Each blade starts inside the groove,
## widens above the slab, then arches out into one tapered point.
static func _seam_grass() -> ArrayMesh:
	return KitMesh.cached("quay:sedge", func() -> Resource:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4471
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for blade: int in 17:
			var angle := blade * 2.4
			var dir := Vector3(cos(angle), 0, sin(angle))
			var across := Vector3.UP.cross(dir)
			var lean := rng.randf_range(0.04, 0.19)
			var h := rng.randf_range(0.26, 0.39)
			var width := rng.randf_range(0.009, 0.016)
			var root := dir * rng.randf_range(0.0, 0.006)
			var tip := Color("526c40").lerp(Color("738051"), rng.randf())
			for j: int in 4:
				var t := j / 3.0
				var bend := maxf(0.0, (t - 0.30) / 0.70)
				var center := root + Vector3.UP * (h * t - lean * bend * bend * 0.7) + dir * lean * bend * bend
				var edge: Vector3 = across * width * [0.31, 0.64, 1.0, 0.0][j]
				var normal := (-dir + Vector3.UP * (0.32 + bend)).normalized()
				st.set_normal(normal)
				st.set_color(Color("16291d").lerp(tip, t))
				st.add_vertex(center - edge)
				if j < 3:
					st.add_vertex(center + edge)
			for i: int in [0, 1, 2, 2, 1, 3, 2, 3, 4, 4, 3, 5, 4, 5, 6]:
				st.add_index(blade * 7 + i)
		return st.commit()) as ArrayMesh


func _weeds() -> void:
	var grass := _seam_grass()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var batch := MeshBatch.new()
	batch.visibility_end = 38
	for p: Vector2 in [Vector2(3.3, -2.5), Vector2(3.3, 0.29), Vector2(2.56, 3.3),
			Vector2(-4.83, -3.3), Vector2(-5.73, -3.3), Vector2(-3.3, 0.13), Vector2(-6.6, 3.98)]:
		for j: int in 3:
			var basis := Basis(Vector3.UP, p.x + float(j) * 0.6).scaled(Vector3.ONE * (1.3 - 0.33 * j))
			var offset := Vector2(0.12 * j, 0) if is_equal_approx(absf(p.y), 3.3) else Vector2(0, 0.12 * j)
			# The bedding visible down the open joint is 5.5 cm below the deck.
			batch.instance(grass, Transform3D(basis, Vector3(p.x + offset.x, 0.018, p.y + offset.y)), mat, false)
	batch.flush(self)


## Tutorial query only. Stay on the dry deck and skip pieces already swept.
func nearest_on_deck(at: Vector3) -> Variant:
	if not is_visible_in_tree() or _pieces.is_empty():
		return null
	var here := to_local(at)
	if maxf(absf(here.x), absf(here.z)) > 10.5 or absf(here.y) > 2.5:
		return null
	var best: Variant = null
	var distance := INF
	for piece: Array in _pieces.values():
		var xf: Transform3D = piece[2]
		var d := here.distance_squared_to(xf.origin)
		if d < distance:
			distance = d
			best = to_global(xf.origin)
	return best


## Aim and pickup share the same cone. Looking at a piece never reserves it.
func scoop_target(mouth: Vector3, direction: Vector3, reach: float, width: float) -> int:
	if _pieces.is_empty() or global_position.distance_squared_to(mouth) > 400.0 or not is_visible_in_tree():
		return -1
	var origin := to_local(mouth)
	if absf(origin.y) > 2.5:
		return -1
	var forward := (global_basis.inverse() * direction).slide(Vector3.UP).normalized()
	var right := forward.cross(Vector3.UP)
	var best := -1
	var score := INF
	for id: int in _pieces:
		var xf: Transform3D = _pieces[id][2]
		var d := xf.origin - origin
		var z := d.dot(forward)
		var x := absf(d.dot(right))
		if z < -0.3 or z > reach or x > width * 0.5 + maxf(z, 0.0) * 0.25:
			continue
		var distance := z * z + x * x * 1.5
		if distance < score:
			best = id
			score = distance
	return best


## True for no piece (-1) too: that answer stands until the next search.
func has_piece(id: int) -> bool:
	return id < 0 or _pieces.has(id)


func piece_transform(id: int) -> Transform3D:
	return global_transform * _pieces[id][2]


func piece_mesh(id: int) -> Mesh:
	return (_pieces[id][0] as MultiMesh).mesh


func take_near(mouth: Vector3, direction: Vector3, reach: float, width: float) -> Dictionary:
	var best := scoop_target(mouth, direction, reach, width)
	if best < 0:
		return {}
	var item: String = SCRAPS[best][0]
	var salvage: Array = _salvage[SALVAGE_MODELS[item]]
	var piece: Array = _pieces[best]
	var mm: MultiMesh = piece[0]
	mm.set_instance_transform(piece[1], Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.001), Vector3.DOWN))
	# The pickup rocks and travels its first hand's width on the ground.
	_pull_paper(best, (piece[2] as Transform3D).origin.move_toward(to_local(mouth), 0.12))
	_contact(best, -1)
	_shade.update(_shade_map())
	# Reserve the piece now so another beam cannot take it. A save made
	# before arrival restores it on the deck, since pending cargo isn't saved.
	_pieces.erase(best)
	if _pieces.is_empty():
		remove_from_group("local_salvage")
	return {"type": salvage[0], "volume": salvage[1], "mesh": mm.mesh, "xf": global_transform * piece[2],
		"on_arrival": _mark_swept.bind(best)}


func _mark_swept(id: int) -> void:
	if not GameState.flags.has(SWEPT):
		GameState.flags[SWEPT] = {}
	GameState.flags[SWEPT][str(id)] = true
