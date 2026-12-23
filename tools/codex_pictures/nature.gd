extends RefCounted
## Trash, plants and landmarks, for tools/codex_pictures.gd. The heaps were dropped once
## with real physics and their resting places written down here, so nothing floats or cuts through.

## type -> [model, its part ("" = all), size, x, y, z, turn (quaternion x, y, z, w)]
const HEAPS: Dictionary = {
	"metal": [
		["metal_jerrycan", "", 1.0, -0.0553, 0.2236, -0.1834, 0.0036, 0.047, -0.003, 0.9989],
		["rusted_wheel_rim_01", "", 1.0, 0.2766, 0.0739, 0.0307, 0.6421, 0.3, -0.2911, 0.6426],
		["oil_tin", "", 1.35, -0.2154, 0.0766, 0.1752, 0.703, 0.7057, 0.0594, 0.0647],
		["rusted_wheel_rim_02", "", 0.95, -0.3205, 0.1622, -0.0348, 0.9965, -0.0024, 0.0829, -0.0066],
		["can_rusted", "", 1.35, 0.3122, 0.1954, 0.0648, 0.9452, 0.0082, -0.3246, 0.0334],
		["can_rusted", "", 1.35, 0.008, 0.096, 0.1797, 0.7356, 0.002, -0.6774, -0.0022],
		["spray_paint_bottles", "spray_paint_bottles", 1.2, 0.1756, 0.2119, -0.057, 0.6935, -0.5316, 0.3764, 0.3079],
		["spray_paint_bottles", "spray_paint_bottles_dirty", 1.2, 0.0271, 0.1414, 0.0561, 0.149, 0.9189, -0.0645, 0.3596],
		["lubricant_spray", "lubricant_spray_tin", 1.35, 0.2733, 0.1783, -0.1201, 0.2697, 0.4263, 0.8565, 0.1097],
		["russian_food_cans_01", "russian_food_cans_01_can_cond", 1.5, 0.2098, 0.1206, 0.0152, 0.1563, 0.5032, 0.7341, -0.4283],
		["russian_food_cans_01", "russian_food_cans_01_can_fish", 1.5, 0.0866, 0.034, 0.2762, 0.5648, 0.637, 0.4253, 0.3071],
		["can_rusted", "", 1.2, -0.1009, 0.0994, -0.0086, 0.8696, -0.0667, 0.489, 0.0179],
	],
	"plastic": [
		["trashbag", "", 0.85, -0.284, 0.2442, -0.2422, -0.0003, -0.1781, 0.0005, 0.984],
		["plastic_crate_01", "", 1.0, 0.3558, 0.1343, -0.1779, 0.0027, -0.3555, 0.0039, 0.9346],
		["WetFloorSign_01", "", 0.8, 0.0122, 0.3711, -0.2861, -0.2195, -0.0718, 0.1929, 0.9537],
		["plastic_jerrycan", "", 0.95, -0.2676, 0.1364, 0.1961, 0.9349, 0.2384, 0.2615, 0.0273],
		["multi_cleaner_5_litre", "", 0.95, -0.4809, 0.0868, -0.046, -0.3601, -0.0597, 0.5801, 0.7282],
		["plastic_bottle_gallon", "", 1.0, 0.3944, 0.0855, 0.2314, -0.381, 0.6656, 0.6, -0.2278],
		["all_purpose_cleaner", "", 0.95, 0.0215, 0.1379, 0.025, -0.0045, 0.1971, -0.0037, 0.9804],
		["bleach_bottle", "", 1.0, -0.3708, 0.0446, 0.0947, 0.6611, -0.6435, -0.2488, 0.2948],
		["drain_cleaner", "", 1.0, 0.0872, 0.0271, 0.1929, 0.0363, 0.7173, 0.6947, -0.0401],
		["multi_cleaner_bottle", "", 1.0, 0.5087, 0.041, 0.2941, 0.504, 0.5185, 0.4931, 0.4837],
		["plastic_bottle_gallon", "", 0.9, 0.092, 0.0569, 0.3664, 0.5605, -0.461, 0.4304, 0.5368],
	],
	"glass": [
		["jug_01", "", 1.1, -0.1739, 0.1115, -0.1253, -0.0535, 0.1886, -0.0056, 0.9806],
		["wine_bottles_01", "wine_bottles_01_burgundy", 1.0, 0.033, 0.0385, -0.3248, -0.449, 0.6388, -0.5518, 0.293],
		["wine_bottles_01", "wine_bottles_01_champagne", 1.0, 0.2911, 0.0375, -0.0097, -0.7227, -0.3434, 0.0737, 0.5952],
		["wine_bottles_01", "wine_bottles_01_bordeaux", 1.0, 0.0847, 0.0365, 0.1192, 0.2222, 0.7112, -0.6669, -0.0099],
		["wine_bottles_01", "wine_bottles_01_alsace", 1.0, -0.0387, 0.1584, -0.0847, -0.2422, -0.1644, 0.0945, 0.9515],
		["wine_bottles_01", "wine_bottles_01_burgundy", 1.0, 0.3917, 0.0393, 0.1815, -0.1473, 0.6474, 0.6925, -0.2823],
		["wine_bottles_01", "wine_bottles_01_champagne", 1.0, -0.0241, 0.0417, 0.3529, 0.7683, 0.061, 0.0603, 0.6343],
		["wine_bottles_01", "wine_bottles_01_alsace", 1.0, -0.2035, 0.0333, 0.2139, 0.641, 0.4625, -0.3884, 0.4737],
		["wine_bottles_01", "wine_bottles_01_bordeaux", 1.0, 0.103, 0.0368, -0.0661, -0.5275, 0.0752, -0.4627, 0.7085],
		["wine_bottles_01", "wine_bottles_01_burgundy", 1.0, -0.0455, 0.0616, 0.088, 0.4283, -0.5681, 0.696, 0.0968],
	],
	"rubber": [
		["old_tyre", "", 1.0, 0.0393, 0.2869, -0.2828, 0.0164, 0.0233, 0.0656, 0.9974],
		["old_tyre", "", 1.0, 0.1915, 0.1745, 0.1948, -0.7948, -0.1879, -0.2042, 0.5397],
		["old_tyre", "", 0.85, 0.575, 0.2545, 0.2417, -0.1686, 0.5988, -0.2444, 0.7439],
		["dirty_football", "", 1.0, -0.1626, 0.1091, 0.3313, -0.377, 0.2069, -0.0728, 0.8999],
		["rubber_boots", "rubber_boots_dirty_l", 1.0, -0.1199, 0.0462, -0.019, -0.1308, 0.1135, -0.6891, 0.7037],
		["rubber_boots", "rubber_boots_dirt_r", 1.0, 0.4277, 0.0446, -0.4904, 0.2768, -0.2918, -0.6499, 0.6448],
		["dirty_football", "", 0.8, 0.5558, 0.0862, -0.1585, 0.227, 0.3338, 0.9085, 0.1078],
		["rubber_boots", "rubber_boots_dirty_l", 0.9, -0.4082, 0.0419, 0.2488, 0.6449, 0.6588, 0.2853, 0.262],
		["rubber_duck_toy", "", 0.75, 0.0351, 0.2241, -0.1812, -0.5298, 0.2884, 0.3026, 0.738],
	],
	"electronics": [
		["vintage_microwave", "", 0.62, 0.261, 0.161, -0.2272, -0.0005, -0.0139, 0.0016, 0.9999],
		["Television_01", "", 1.0, 0.2749, 0.4387, 0.1929, -0.061, 0.2393, 0.9548, 0.1654],
		["boombox", "", 0.72, -0.5018, 0.0608, -0.1995, -0.1212, 0.6976, -0.6955, -0.1222],
		["classic_laptop", "", 0.62, 0.215, 0.4557, -0.4497, -0.7329, -0.0755, -0.052, 0.6741],
		["Television_01", "", 0.7, 0.2205, 0.1892, 0.5519, 0.8132, 0.2089, 0.3368, -0.4262],
		["circuit_board", "", 0.75, -0.184, 0.0262, 0.2795, 0.998, -0.0171, -0.0604, 0.0043],
		["circuit_board", "", 0.6, -0.4462, 0.0485, 0.2327, -0.1247, 0.9881, 0.0098, -0.09],
		["circuit_board", "", 0.75, 0.5201, 0.0269, 0.5073, -0.6964, -0.0334, 0.7163, -0.0301],
		["circuit_board", "", 0.5, -0.0412, 0.0606, 0.4228, 0.6168, -0.255, 0.7425, -0.0562],
	],
	"paper": [
		["cardboard_box_01", "", 1.0, -0.2393, 0.1673, -0.1443, 0.0076, 0.1469, 0.0025, 0.9891],
		["cardboard_box_01", "", 0.8, -0.275, 0.4646, -0.1712, 0.0227, -0.1703, -0.0031, 0.9851],
		["cement_bag", "", 0.8, 0.1701, 0.2534, -0.1657, 0.4354, 0.2303, -0.1133, 0.8629],
		["compost_bag_02", "", 0.8, 0.4337, 0.1709, 0.1259, 0.0129, -0.8594, 0.0382, 0.5097],
		["cardboard_box_01", "", 0.55, 0.0255, 0.1045, 0.287, 0.5839, -0.5812, -0.3984, 0.4031],
		["long_life_food", "long_life_food_milk", 1.1, -0.003, 0.0545, 0.1208, -0.0838, -0.0822, 0.6996, 0.7048],
		["russian_food_cans_01", "russian_food_cans_01_salt_box", 1.6, 0.0134, 0.0679, 0.0546, 0.0001, -0.7426, -0.0001, 0.6697],
		["garden_gloves_01", "", 1.0, 0.1547, 0.1185, 0.1048, 0.4643, -0.4254, 0.7117, 0.3113],
		["long_life_food", "long_life_food_milk", 1.1, 0.2799, 0.1296, 0.3498, 0.0114, 0.5462, -0.0077, 0.8375],
		["garden_gloves_01", "", 0.9, -0.4957, 0.018, 0.3745, 0.8488, 0.1001, -0.5178, 0.0375],
	],
}

## id -> [model, its variants to use (big ones first), how many, how far apart, size, tint, ground, ground tint]
const PLANTS: Dictionary = {
	"grass": ["grass_medium_01", [9, 1, 10, 4, 3, 8, 5], 20, 0.2, 1.25, Color.WHITE, "dirt", Color(0.75, 0.68, 0.6)],
	"grass2": ["grass_medium_02", [4, 3, 2, 3, 2, 1], 22, 0.2, 0.95, Color(0.96, 1.0, 0.86), "dirt", Color(0.75, 0.68, 0.6)],
	"celandine": ["celandine_01", [0, 2, 1, 3, 4], 13, 0.19, 1.2, Color.WHITE, "farm_soil", Color(0.62, 0.52, 0.42)],
	"gazania": ["flower_gazania", [7, 5, 6, 4, 2, 3, 0], 12, 0.2, 1.2, Color.WHITE, "farm_soil", Color(0.66, 0.54, 0.42)],
	"heliophila": ["flower_heliophila", [1, 2, 1, 2, 2], 8, 0.17, 1.0, Color.WHITE, "farm_soil", Color(0.66, 0.54, 0.42)],
	"dandelion": ["dandelion_01", [0, 0, 1, 0, 2], 11, 0.18, 1.25, Color.WHITE, "farm_soil", Color(0.62, 0.52, 0.42)],
	"fern": ["fern_02", [0, 1, 2, 3], 5, 0.2, 0.9, Color.WHITE, "dry_decay_leaves", Color(0.5, 0.5, 0.45)],
	"shrub": ["shrub_01", [], 9, 0.17, 1.3, Color.WHITE, "farm_soil", Color(0.62, 0.52, 0.42)],
	"nettle": ["nettle_plant", [4, 5, 4, 5, 0, 1, 2], 34, 0.15, 1.25, Color.WHITE, "farm_soil", Color(0.58, 0.48, 0.4)],
	"mint": ["weed_plant_02", [0, 1, 0, 2, 1, 3], 22, 0.17, 1.2, Color.WHITE, "farm_soil", Color(0.62, 0.52, 0.42)],
	"hedge": ["shrub_02", [], 0, 0.0, 1.0, Color.WHITE, "dirt", Color(0.7, 0.62, 0.52)],
	"pine": ["pine_sapling_small", [1], 1, 0.0, 1.0, Color.WHITE, "dry_decay_leaves", Color(0.5, 0.5, 0.45)],
	"iceplant": ["crystalline_iceplant", [0, 1, 2, 3, 4], 17, 0.21, 1.2, Color.WHITE, "sand_01", Color(0.95, 0.76, 0.54)],
	"rooibos": ["wild_rooibos_bush", [0, 1, 2, 3], 5, 0.2, 1.0, Color(1.2, 0.86, 0.62), "sand_01", Color(0.95, 0.72, 0.5)],
	"ursinia": ["flower_ursinia", [0, 1, 2, 3], 12, 0.2, 1.1, Color.WHITE, "sand_01", Color(0.95, 0.76, 0.54)],
	"periwinkle": ["periwinkle_plant", [5, 3, 0, 2, 4, 1], 20, 0.17, 1.0, Color.WHITE, "farm_soil", Color(0.56, 0.5, 0.46)],
	"reed": ["grass_medium_01", [4, 3, 5, 8, 4, 3], 30, 0.17, 1.6, Color(0.92, 0.98, 0.86), "brown_mud_dry", Color(0.55, 0.5, 0.42)],
	"marsh_mint": ["weed_plant_02", [0, 1, 0, 2], 20, 0.17, 1.3, Color(0.86, 1.0, 0.98), "damp_sand", Color(0.72, 0.66, 0.56)],
}
const PLANT_AT: Dictionary = {"iceplant": "ochre", "rooibos": "ochre", "ursinia": "ochre", "periwinkle": "rime",
	"frost_moss": "rime", "reed": "tidewell", "marsh_mint": "tidewell"}
const LAND_AT: Dictionary = {"old_drill_press": "ochre", "old_military_compressor": "ochre", "ocean_buoy": "tidewell",
	"wooden_crate_02": "tidewell", "barrel_03": "ochre", "dead_quiver_trunk": "ochre", "namaqualand_rocks_01": "anvil",
	"small_lpg_tank": "rime", "portable_generator": "rime"}
const LAND_LOOK: Dictionary = {
	"covered_car": {"yaw": 0.0, "pitch": 14.0, "zoom": 1.45},
	"dead_tree_trunk": {"yaw": 0.0, "pitch": 20.0, "zoom": 1.85},
	"namaqualand_rocks_01": {"yaw": 0.0, "pitch": 17.0},
	"dead_quiver_trunk": {"pitch": 9.0, "zoom": 1.15},
	"tree_stump_01": {"pitch": 24.0, "zoom": 1.45},
	"ocean_buoy": {"yaw": 0.0, "pitch": 16.0, "zoom": 1.4},
}


static func keys() -> Array:
	var out: Array = []
	var data: Dictionary = Economy.read_json("res://data/codex.json")
	for c: String in ["junk", "plants", "landmarks"]:
		for id: String in data[c]:
			out.append(c + ":" + id)
	return out


static func make(key: String) -> Node3D:
	var id: String = key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"junk": return settle(heap(id)) if HEAPS.has(id) else null
		"plants": return settle(plant(id))
	return settle(_landmark(id))


static func look(key: String) -> Dictionary:
	var id: String = key.get_slice(":", 1)
	match key.get_slice(":", 0):
		"junk": return {"planet": "verdance", "yaw": 20.0, "pitch": 18.0, "zoom": 1.34}
		"plants": return {"planet": PLANT_AT.get(id, "verdance"), "yaw": 0.0, "pitch": 17.0, "zoom": {"pine": 1.2, "shrub": 1.25, "periwinkle": 1.25, "nettle": 1.3}.get(id, 1.42)}
	var at: Dictionary = {"planet": LAND_AT.get(id, "verdance"), "yaw": 24.0, "pitch": 14.0, "zoom": 1.25}
	at.merge(LAND_LOOK.get(id, {}), true)
	return at


## The studio lays its floor at the foot of the boxes round the meshes, and the box of a turned mesh
## reaches lower than the mesh: everything would hover. Turns such meshes for good.
static func settle(root: Node3D) -> Node3D:
	if root == null:
		return null
	var todo: Array = [[root, Transform3D.IDENTITY]]
	while not todo.is_empty():
		var e: Array = todo.pop_back()
		var at: Transform3D = e[1]
		for c: Node in (e[0] as Node).get_children():
			if c is Node3D and (c as Node3D).visible:
				todo.append([c, at * (c as Node3D).transform])
		var mi := e[0] as MeshInstance3D
		if mi == null or mi == root or mi.mesh == null or mi.skin != null or (at * mi.mesh.get_aabb()).position.y > -0.0008:
			continue
		var out := ArrayMesh.new()
		for s: int in mi.mesh.get_surface_count():
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.append_from(mi.mesh, s, Transform3D(at.basis, Vector3.ZERO))
			st.commit(out)
			out.surface_set_material(s, mi.mesh.surface_get_material(s))
		for c: Node in mi.get_children():
			if c is Node3D:
				(c as Node3D).transform = Transform3D(at.basis, Vector3.ZERO) * (c as Node3D).transform
		mi.mesh = out
		mi.transform.basis = mi.transform.basis * at.basis.inverse()
	return root


# --- Scanned models -------------------------------------------------------------------------------

## A scanned model, or some of its parts, with the middle of its box at the node's origin.
static func piece(id: String, only: Array = []) -> Node3D:
	var root := Node3D.new()
	var from: Node = (load(AssetLib.MODEL_DIR % [id, id]) as PackedScene).instantiate()
	var box := AABB()
	var todo: Array = [[from, Transform3D.IDENTITY]]
	while not todo.is_empty():
		var e: Array = todo.pop_back()
		var at: Transform3D = e[1]
		if e[0] is Node3D:
			at = at * (e[0] as Node3D).transform
		for c: Node in (e[0] as Node).get_children():
			todo.append([c, at])
		var mi := e[0] as MeshInstance3D
		if mi == null or mi.mesh == null or "_LOD" in String(mi.name) and not String(mi.name).ends_with("_LOD0"):
			continue
		if not only.is_empty() and not String(mi.name) in only:
			continue
		var n := MeshInstance3D.new()
		n.name = mi.name
		n.mesh = mi.mesh
		n.transform = at
		if id == "wine_bottles_01":
			_bottle_glass(n)
			var shade := MeshInstance3D.new()  # clear glass casts nothing by itself
			shade.mesh = mi.mesh
			shade.material_override = TreasureProps.mat(Color.BLACK)
			shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			n.add_child(shade)
		var b: AABB = at * mi.mesh.get_aabb()
		box = b if root.get_child_count() == 0 else box.merge(b)
		root.add_child(n)
	from.free()
	for n: Node3D in root.get_children():
		n.position -= box.get_center()
	root.set_meta("half", box.size * 0.5)
	return root


## The scan's glass needs a screen copy that the photo has none of: plain tinted glass, and no wine.
static func _bottle_glass(n: MeshInstance3D) -> void:
	for s: int in n.mesh.get_surface_count():
		var m: Material = n.mesh.surface_get_material(s)
		var nm: String = m.resource_name if m else ""
		if "_wine_" in nm:
			var none := StandardMaterial3D.new()
			none.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			none.albedo_color = Color(0, 0, 0, 0)
			n.set_surface_override_material(s, none)
		elif "glass" in nm:
			var col := Color(0.12, 0.24, 0.1, 0.8)
			if "orange" in nm:
				col = Color(0.36, 0.17, 0.05, 0.8)
			elif "yellow" in nm:
				col = Color(0.42, 0.42, 0.14, 0.62)
			elif "clear" in nm:
				col = Color(0.62, 0.76, 0.72, 0.42)
			var g: StandardMaterial3D = Mats.glass(col, 0.06).duplicate()
			g.cull_mode = BaseMaterial3D.CULL_BACK
			n.set_surface_override_material(s, g)


## The studio's lamps bleach white things: takes their paint (and any glow) down.
static func dim(n: Node, k: float, glow: float = 1.0) -> void:
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false) + ([n] if n is MeshInstance3D else []):
		for s: int in mi.mesh.get_surface_count() if mi.mesh else 0:
			var m := mi.get_active_material(s) as BaseMaterial3D if mi.is_inside_tree() else (mi.material_override if mi.material_override else (mi.get_surface_override_material(s) if mi.get_surface_override_material(s) else mi.mesh.surface_get_material(s))) as BaseMaterial3D
			if m == null:
				continue
			m = m.duplicate()
			m.albedo_color = Color(m.albedo_color.r * k, m.albedo_color.g * k, m.albedo_color.b * k, m.albedo_color.a)
			m.emission_energy_multiplier *= glow
			if mi.material_override:
				mi.material_override = m
			else:
				mi.set_surface_override_material(s, m)


## A model standing on the ground at `pos`. tilt: degrees about x and z, before it is put down.
static func stand(parent: Node3D, id: String, pos: Vector3, yaw: float = 0.0, size: float = 1.0, only: Array = [], tilt: Vector2 = Vector2.ZERO) -> Node3D:
	var n: Node3D = piece(id, only)
	n.basis = Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_euler(Vector3(deg_to_rad(tilt.x), 0, deg_to_rad(tilt.y))) * Basis.from_scale(Vector3.ONE * size)
	var low: float = INF
	for mi: MeshInstance3D in n.get_children():
		if tilt == Vector2.ZERO:
			low = minf(low, (Transform3D(n.basis, Vector3.ZERO) * mi.transform * mi.mesh.get_aabb()).position.y)
			continue
		var at: Transform3D = Transform3D(n.basis, Vector3.ZERO) * mi.transform
		for v: Vector3 in mi.mesh.get_faces():
			low = minf(low, (at * v).y)
	n.position = pos - Vector3.UP * low
	parent.add_child(n)
	return n


static func heap(id: String) -> Node3D:
	var root := Node3D.new()
	for e: Array in HEAPS[id]:
		var n: Node3D = piece(e[0], [e[1]] if e[1] != "" else [])
		n.transform = Transform3D(Basis(Quaternion(e[6], e[7], e[8], e[9]).normalized()).scaled(Vector3.ONE * float(e[2])), Vector3(e[3], e[4], e[5]))
		root.add_child(n)
	if id == "glass" or id == "paper":
		dim(root, 0.8)
	return root


# --- Earth ----------------------------------------------------------------------------------------

## A low mound of earth, sand or snow with a ragged edge, its foot at y 0.
static func ground(rx: float, rz: float, h: float, tex: String, tint: Color, seed_: int) -> MeshInstance3D:
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.frequency = 0.9
	const N: int = 72
	const R: int = 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j: int in R + 1:
		for i: int in N:
			var a: float = TAU * i / N
			var d := Vector2(cos(a), sin(a))
			var t: float = j / float(R)
			var edge: float = 1.0 + 0.13 * nz.get_noise_2d(d.x * 1.3, d.y * 1.3) + 0.09 * nz.get_noise_2d(d.x * 5.0 + 9.0, d.y * 5.0)
			var y: float = h * (1.0 - t * t) * (1.0 + 0.22 * nz.get_noise_2d(d.x * t * 5.0, d.y * t * 5.0 + 30.0))
			st.add_vertex(Vector3(d.x * t * rx * edge, maxf(y, 0.0), d.y * t * rz * edge))
	for j: int in R:
		for i: int in N:
			var a: int = j * N + i
			var b: int = j * N + (i + 1) % N
			for q: int in [a, a + N, b, b, a + N, b + N]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: StandardMaterial3D = AssetLib.pbr_material(tex, 1.0 / clampf(maxf(rx, rz) * 1.6, 0.25, 1.4), tint, true)
	m.metallic_texture = null
	m.metallic = 0.0
	m.metallic_specular = 0.25
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	return mi


## How high such a mound is at a spot.
static func _rise(p: Vector3, rx: float, rz: float, h: float) -> float:
	return h * maxf(0.0, 1.0 - pow(p.x / rx, 2.0) - pow(p.z / rz, 2.0))


## A pebble or clod about 1 m across.
static func _lump(seed_: int) -> ArrayMesh:
	var nz := FastNoiseLite.new()
	nz.seed = seed_
	nz.frequency = 1.4
	var arr: Array = ProcMesh.sphere(0.5, 14, 8).get_mesh_arrays()
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i: int in pts.size():
		pts[i] = pts[i] * Vector3(1.0, 0.8, 0.92) * (1.0 + 0.32 * nz.get_noise_3dv(pts[i] * 2.0))
	arr[Mesh.ARRAY_VERTEX] = pts
	arr[Mesh.ARRAY_TANGENT] = null
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(raw, 0)
	st.generate_normals()
	return st.commit()


## Clods strewn over a mound.
static func crumbs(parent: Node3D, rx: float, rz: float, h: float, size: float, n: int, col: Color, seed_: int = 1) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var lumps: Array = [_lump(seed_), _lump(seed_ + 1), _lump(seed_ + 2)]
	for i: int in n:
		var a: float = rng.randf() * TAU
		var t: float = sqrt(rng.randf()) * 1.02
		var p := Vector3(cos(a) * t * rx, 0, sin(a) * t * rz)
		var s: float = size * rng.randf_range(0.35, 1.0)
		p.y = _rise(p, rx, rz, h) + s * 0.24
		var mi := MeshInstance3D.new()
		mi.mesh = lumps[i % 3]
		mi.material_override = TreasureProps.mat(col * [0.85, 1.0, 1.15][i % 3], 0.95)
		mi.transform = Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s)), p)
		parent.add_child(mi)


# --- Plants ---------------------------------------------------------------------------------------

static var _plants: Dictionary = {}  # model -> its single plants, upright, root at the origin


static func _variant(model: String, i: int) -> Mesh:
	if not _plants.has(model):
		var out: Array = []
		var from: Node = (load(AssetLib.MODEL_DIR % [model, model]) as PackedScene).instantiate()
		for mi: MeshInstance3D in from.find_children("*", "MeshInstance3D", true, false):
			if "_LOD" in String(mi.name) and not String(mi.name).ends_with("_LOD0"):
				continue
			if model == "shrub_01":
				out.append_array(_shrub_plants(mi.mesh))
			else:
				out.append(_upright(mi.mesh, mi.transform.basis))
		from.free()
		_plants[model] = out
	var all: Array = _plants[model]
	return all[i % all.size()]


## The mesh turned and sized as its file lays it out; what is under the ground is pressed flat.
static func _upright(m: Mesh, b: Basis) -> ArrayMesh:
	var out := ArrayMesh.new()
	var nb: Basis = b.inverse().transposed()
	for s: int in m.get_surface_count():
		var arr: Array = m.surface_get_arrays(s)
		var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		for i: int in pts.size():
			pts[i] = b * pts[i]
			pts[i].y = maxf(pts[i].y, 0.0)
			nor[i] = (nb * nor[i]).normalized()
		arr[Mesh.ARRAY_VERTEX] = pts
		arr[Mesh.ARRAY_NORMAL] = nor
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(s, m.surface_get_material(s))
	return out


## The shrub's file is one mesh of a whole row: each triangle goes to the stem it stands nearest to.
static func _shrub_plants(m: Mesh) -> Array:
	const STEMS: Array[float] = [-2.39, -2.01, -1.59, -1.3, -1.1, -0.9, -0.61, -0.32, 0.0]
	var arr: Array = m.surface_get_arrays(0)
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nor: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var tools: Array = []
	for x: float in STEMS:
		tools.append(SurfaceTool.new())
		(tools[-1] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for t: int in range(0, idx.size(), 3):
		var x: float = (pts[idx[t]].x + pts[idx[t + 1]].x + pts[idx[t + 2]].x) / 3.0
		var k: int = 0
		for j: int in range(1, STEMS.size()):
			if absf(STEMS[j] - x) < absf(STEMS[k] - x):
				k = j
		var st: SurfaceTool = tools[k]
		for i: int in [idx[t], idx[t + 1], idx[t + 2]]:
			st.set_normal(nor[i])
			st.set_uv(uv[i])
			st.add_vertex(Vector3(pts[i].x - STEMS[k], maxf(pts[i].y, 0.0), pts[i].z))
	var out: Array = []
	for st: SurfaceTool in tools:
		st.index()
		st.generate_tangents()
		var one: ArrayMesh = st.commit()
		one.surface_set_material(0, m.surface_get_material(0))
		out.append(one)
	out.sort_custom(func(a: Mesh, b: Mesh) -> bool: return a.get_aabb().size.length() > b.get_aabb().size.length())
	return out


static var _cuts: Dictionary = {}  # texture path -> the same with its black background cut away


## The plant scans come as JPEGs on black. blue: pale petals turn blue.
static func _cut(t: Texture2D, blue: bool) -> Texture2D:
	if _cuts.has(t.resource_path):
		return _cuts[t.resource_path]
	var img: Image = t.get_image()
	if img.is_compressed():
		img.decompress()
	img.clear_mipmaps()
	img.convert(Image.FORMAT_RGBA8)
	var d: PackedByteArray = img.get_data()
	for i: int in range(0, d.size(), 4):
		var hi: int = maxi(d[i], maxi(d[i + 1], d[i + 2]))
		d[i + 3] = clampi((hi - 7) * 18, 0, 255)
		if blue and hi > 110 and d[i + 2] > hi * 0.72:
			d[i] = int(d[i] * 0.4)
			d[i + 1] = int(d[i + 1] * 0.52)
	img = Image.create_from_data(img.get_width(), img.get_height(), false, Image.FORMAT_RGBA8, d)
	img.fix_alpha_edges()
	img.generate_mipmaps()
	_cuts[t.resource_path] = ImageTexture.create_from_image(img)
	return _cuts[t.resource_path]


static var _leaves: Dictionary = {}  # "mesh|tint" -> Mesh


## The garden's brighter copy of a plant, with clean leaf edges.
static func _leafy(m: Mesh, tint: Color = Color.WHITE) -> Mesh:
	var key: String = "%d|%s" % [m.get_instance_id(), tint.to_html()]
	if not _leaves.has(key):
		var out: Mesh = Garden._vivid(m).duplicate()
		for s: int in out.get_surface_count():
			var b: BaseMaterial3D = (out.surface_get_material(s) as BaseMaterial3D).duplicate()
			b.albedo_color *= tint
			if b.albedo_texture != null and not "pine" in b.albedo_texture.resource_path:
				b.albedo_texture = _cut(b.albedo_texture, "heliophila" in b.albedo_texture.resource_path)
				b.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				b.alpha_scissor_threshold = 0.4
				b.cull_mode = BaseMaterial3D.CULL_DISABLED
			out.surface_set_material(s, b)
		_leaves[key] = out
	return _leaves[key]


static func _grow(parent: Node3D, m: Mesh, pos: Vector3, yaw: float, size: float, lean: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.transform = Transform3D(Basis.from_euler(lean) * Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_scale(Vector3.ONE * size), pos)
	parent.add_child(mi)
	return mi


static func tuft(parent: Node3D, pos: Vector3, size: float, seed_: int, tint: Color = Color.WHITE) -> void:
	for k: int in 3:
		var a: float = seed_ * 1.7 + k * 2.1
		var m: Mesh = _leafy(_variant("grass_medium_01", [4, 8, 3, 9, 5][(seed_ + k) % 5]), tint)
		_grow(parent, m, pos + Vector3(cos(a), 0, sin(a)) * 0.045 * size * k, a * 57.0, size * (1.0 - 0.16 * k))


## A cushion of moss: a soft green lump thick with sprigs.
static func moss(parent: Node3D, pos: Vector3, rx: float, rz: float, h: float, sprig: float, n: int, seed_: int, tint: Color = Color.WHITE) -> void:
	var bed: MeshInstance3D = ground(rx * 0.94, rz * 0.94, h, "leafy_grass", Color(0.36, 0.5, 0.2) * tint, seed_)
	bed.position = pos
	parent.add_child(bed)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	for i: int in n:
		var a: float = i * 2.39996
		var t: float = sqrt((i + 0.5) / n)
		var p := Vector3(cos(a) * t * rx, 0, sin(a) * t * rz) + Vector3(rng.randf() - 0.5, 0, rng.randf() - 0.5) * sprig * 0.02
		p.y = _rise(p, rx, rz, h) * 0.96
		var out := Vector3(sin(a) * t * 0.6, 0, -cos(a) * t * 0.6)
		_grow(parent, _leafy(_variant("moss_01", i % 7), tint), pos + p, rng.randf() * 360.0, sprig * rng.randf_range(0.75, 1.15), out)


static func plant(id: String) -> Node3D:
	var root := Node3D.new()
	if id == "frost_moss":
		_frost_moss(root)
		return root
	if not PLANTS.has(id):
		root.free()
		return null
	var e: Array = PLANTS[id]
	var tint: Color = e[5]
	if id == "hedge":
		root.add_child(ground(1.05, 0.5, 0.07, e[6], e[7], 5))
		crumbs(root, 1.0, 0.48, 0.07, 0.05, 40, Color(0.3, 0.22, 0.15), 3)
		for k: int in 24:
			var m: Mesh = _leafy(_variant("shrub_02", k), tint)
			var turn: float = k * 77.0
			var big: float = [0.72, 0.82, 0.76, 0.86][k % 4]
			var mid: Vector3 = Basis(Vector3.UP, deg_to_rad(turn)) * (m.get_aabb().get_center() * big)
			_grow(root, m, Vector3(-0.66 + 1.32 * (k % 12) / 11.0 - mid.x, 0.02, (-0.1 if k < 12 else 0.1) - mid.z), turn, big)
		for k: int in 7:
			tuft(root, Vector3(-0.84 + k * 0.28, 0.01, 0.36 + 0.05 * (k % 2)), 0.8, k + 2)
		return root
	var wide: float = maxf(float(e[3]) * 1.35, 0.2)
	var h: float = wide * 0.2
	root.add_child(ground(wide, wide * 0.86, h, e[6], e[7], id.hash() % 100))
	crumbs(root, wide * 0.98, wide * 0.84, h, wide * 0.085, 34, Color(0.72, 0.52, 0.34) if e[6] == "sand_01" else Color(0.26, 0.19, 0.13), 7)
	var rng := RandomNumberGenerator.new()
	rng.seed = id.hash()
	var n: int = e[2]
	for i: int in n:
		var a: float = i * 2.39996 + 0.7
		var t: float = sqrt(i / float(maxi(n - 1, 1)))
		var p := Vector3(cos(a), 0, sin(a) * 0.82) * t * float(e[3])
		p.y = _rise(p, wide, wide * 0.86, h) * 0.9
		var which: int = (e[1] as Array)[i % (e[1] as Array).size()] if not (e[1] as Array).is_empty() else i
		var size: float = float(e[4]) * rng.randf_range(0.88, 1.12) * (1.08 - 0.25 * t)
		_grow(root, _leafy(_variant(e[0], which), tint), p, rng.randf() * 360.0, size, Vector3(sin(a) * t * 0.14, 0, -cos(a) * t * 0.14))
	match id:
		"pine":
			for k: int in 5:
				tuft(root, Vector3(cos(k * 1.3 + 0.3) * 0.17, 0.0, sin(k * 1.3 + 0.3) * 0.15), 0.55, k + 3)
		"periwinkle":  # the last of the snow
			for q: Array in [[-0.2, 0.12, 0.11, 0.045], [0.19, 0.15, 0.13, 0.05], [0.02, 0.2, 0.07, 0.025]]:
				var snow: MeshInstance3D = ground(q[2], float(q[2]) * 0.7, q[3], "snow_02", Color(0.92, 0.96, 1.0), int(float(q[1]) * 100.0))
				snow.position = Vector3(q[0], 0.0, q[1])
				root.add_child(snow)
		"iceplant", "ursinia", "rooibos":
			for q: Array in [["namaqualand_rocks_02_b", -0.24, 0.12, 0.42, 40.0], ["namaqualand_rocks_02_d", 0.25, 0.1, 0.32, 10.0]]:
				stand(root, "namaqualand_rocks_01", Vector3(q[1], 0, q[2]), q[4], q[3], [q[0]])
		"reed", "marsh_mint":
			for q: Array in [[-0.2, 0.12, 0.05, 11], [0.17, 0.16, 0.036, 12], [0.23, 0.12, 0.024, 13], [-0.14, 0.17, 0.022, 14]]:
				var peb := MeshInstance3D.new()
				peb.mesh = _lump(q[3])
				peb.material_override = TreasureProps.mat(Color(0.3, 0.33, 0.32), 0.35)
				peb.transform = Transform3D(Basis.from_scale(Vector3(1, 0.6, 0.9) * float(q[2])), Vector3(q[0], float(q[2]) * 0.24, q[1]))
				root.add_child(peb)
	return root


## Cushions on cold stones, with a little snow left between them.
static func _frost_moss(root: Node3D) -> void:
	stand(root, "namaqualand_rocks_01", Vector3(0.0, 0, 0.0), 20.0, 1.0, ["namaqualand_rocks_02_c"])
	stand(root, "namaqualand_rocks_01", Vector3(-0.15, 0, 0.03), 80.0, 0.55, ["namaqualand_rocks_02_d"])
	stand(root, "namaqualand_rocks_01", Vector3(0.13, 0, 0.07), 150.0, 0.45, ["namaqualand_rocks_02_b"])
	var cold := Color(0.86, 1.0, 0.94)
	moss(root, Vector3(0.0, 0.055, 0.012), 0.075, 0.055, 0.036, 0.62, 230, 3, cold)
	moss(root, Vector3(-0.075, 0.0, 0.082), 0.052, 0.042, 0.032, 0.6, 130, 4, cold)
	moss(root, Vector3(0.055, 0.0, 0.098), 0.038, 0.03, 0.024, 0.55, 90, 5, cold)
	for q: Array in [[-0.01, 0.115, 0.05, 0.016], [0.13, 0.11, 0.045, 0.014], [-0.15, 0.09, 0.045, 0.02]]:
		var snow: MeshInstance3D = ground(q[2], float(q[2]) * 0.6, q[3], "snow_02", Color(0.92, 0.96, 1.0), int(float(q[2]) * 1000.0))
		snow.position = Vector3(q[0], 0, q[1])
		root.add_child(snow)


# --- Landmarks ------------------------------------------------------------------------------------

static func _landmark(id: String) -> Node3D:
	var root := Node3D.new()
	var soil := Color(0.72, 0.64, 0.55)
	var sand := Color(0.95, 0.76, 0.54)
	var snow := Color(0.92, 0.96, 1.0)
	var tufts: Array = []  # [x, z, size]
	var rock := func(which: String, x: float, z: float, s: float, yaw: float) -> void:
		stand(root, "namaqualand_rocks_01", Vector3(x, 0, z), yaw, s, ["namaqualand_rocks_02_" + which])
	match id:
		"covered_car":
			stand(root, id, Vector3.ZERO, 50.0)
			root.add_child(ground(2.4, 1.8, 0.09, "dirt", soil, 3))
			tufts = [[-2.0, 0.5, 1.7], [-0.9, 1.5, 1.3], [0.3, 1.62, 1.6], [1.6, 1.4, 1.8], [2.1, 0.2, 1.5], [0.8, 1.4, 1.1], [-2.2, 0.1, 1.4]]
			stand(root, "old_tyre", Vector3(-1.35, 0.03, 1.4), 20.0, 0.95, [], Vector2(-90, 0))
			stand(root, "metal_jerrycan", Vector3(-0.45, 0.03, 1.5), 24.0)
		"concrete_road_barrier":
			stand(root, id, Vector3.ZERO)
			root.add_child(ground(1.0, 0.52, 0.07, "dirt", soil, 4))
			moss(root, Vector3(-0.42, 0.0, 0.36), 0.26, 0.12, 0.13, 1.7, 150, 2)
			moss(root, Vector3(0.36, 0.0, 0.38), 0.15, 0.09, 0.08, 1.6, 80, 6)
			tufts = [[-0.78, 0.2, 1.1], [0.72, 0.3, 1.2], [0.05, 0.42, 0.8], [0.86, -0.1, 1.3]]
			stand(root, "can_rusted", Vector3(0.56, 0.03, 0.46), 70.0, 1.0, [], Vector2(88, 0))
		"exterior_aircon_unit":
			var unit := MeshInstance3D.new()  # it hung on a wall once: its drain pipe folds under it
			var scan: Node3D = piece(id, ["exterior_aircon_unit_rusted"])
			unit.mesh = _upright((scan.get_child(0) as MeshInstance3D).mesh, Basis.IDENTITY)
			scan.free()
			root.add_child(unit)
			root.add_child(ground(0.62, 0.42, 0.05, "dirt", soil, 5))
			tufts = [[-0.45, 0.22, 0.9], [0.44, 0.24, 1.0], [0.52, -0.05, 1.2], [-0.12, 0.33, 0.6]]
			stand(root, "plastic_bottle_gallon", Vector3(0.24, 0.02, 0.4), 40.0, 0.9, [], Vector2(0, 86))
		"electric_stove":
			var stove: Node3D = stand(root, id, Vector3.ZERO)
			(stove.get_node("door_top") as Node3D).rotate_x(deg_to_rad(34.0))
			root.add_child(ground(0.52, 0.5, 0.04, "dirt", soil, 6))
			tufts = [[-0.34, 0.3, 0.8], [0.36, 0.1, 1.1], [-0.36, -0.1, 1.2], [0.34, 0.33, 0.6]]
			stand(root, "russian_food_cans_01", Vector3(0.12, 0.02, 0.46), 20.0, 1.5, ["russian_food_cans_01_can_cond"], Vector2(88, 0))
			stand(root, "long_life_food", Vector3(-0.17, 0.02, 0.46), 50.0, 0.9, ["long_life_food_milk"], Vector2(88, 0))
		"Barrel_01":
			stand(root, id, Vector3.ZERO, 40.0)
			root.add_child(ground(0.52, 0.46, 0.05, "dirt", soil, 7))
			tufts = [[-0.32, 0.16, 1.1], [0.3, 0.22, 0.9], [0.38, -0.05, 1.2], [-0.12, 0.36, 0.6]]
			stand(root, "dirty_football", Vector3(0.18, 0.02, 0.4), 10.0)
		"metal_trash_can":
			stand(root, id, Vector3.ZERO, 0.0, 1.0, ["metal_trash_can_rust", "metal_trash_can_rust_lid", "metal_trash_can_rust_handle_left", "metal_trash_can_rust_handle_right"])
			root.add_child(ground(0.72, 0.5, 0.04, "dirt", soil, 8))
			stand(root, "trashbag", Vector3(-0.56, 0.02, -0.08), 30.0, 0.85)
			stand(root, "bleach_bottle", Vector3(0.46, 0.02, 0.3), 40.0, 1.0, [], Vector2(90, 0))
			stand(root, "can_rusted", Vector3(0.12, 0.03, 0.42), 20.0, 1.1, [], Vector2(88, 0))
			stand(root, "cardboard_box_01", Vector3(0.62, 0.01, -0.02), 24.0, 0.72)
			stand(root, "plastic_bottle_gallon", Vector3(-0.42, 0.02, 0.36), 130.0, 1.0, [], Vector2(0, 86))
			tufts = [[-0.2, 0.34, 0.7], [0.36, 0.1, 0.8]]
		"propane_tank":
			stand(root, id, Vector3.ZERO, 30.0)
			root.add_child(ground(0.36, 0.32, 0.03, "dirt", soil, 9))
			stand(root, "garden_gloves_01", Vector3(0.2, 0.012, 0.22), 40.0, 0.9)
			tufts = [[-0.19, 0.12, 0.8], [0.22, -0.02, 0.9], [-0.1, 0.24, 0.5]]
		"plastic_monobloc_chair_01":
			stand(root, id, Vector3.ZERO, 0.0)
			root.add_child(ground(0.5, 0.46, 0.03, "dirt", soil, 10))
			tufts = [[-0.32, 0.1, 0.9], [0.32, 0.3, 0.7], [0.36, -0.12, 1.1], [-0.3, -0.24, 1.2]]
			stand(root, "rubber_boots", Vector3(-0.08, 0.02, 0.42), 14.0, 0.85, ["rubber_boots_dirty_l"])
			stand(root, "rubber_boots", Vector3(0.09, 0.02, 0.4), -8.0, 0.85, ["rubber_boots_dirt_r"])
		"dead_tree_trunk":
			stand(root, id, Vector3.ZERO, 40.0)
			root.add_child(ground(1.55, 0.6, 0.07, "dry_decay_leaves", Color(0.5, 0.5, 0.45), 11))
			(root.get_child(-1) as Node3D).rotation_degrees.y = 40.0
			moss(root, Vector3(-0.32, 0.03, 0.55), 0.24, 0.13, 0.12, 1.8, 130, 2)
			_grow(root, _leafy(_variant("fern_02", 1)), Vector3(0.62, 0.05, -0.1), 30.0, 0.7)
			_grow(root, _leafy(_variant("fern_02", 3)), Vector3(-0.8, 0.03, 0.42), 90.0, 0.8)
			tufts = [[1.12, -0.3, 1.2], [0.15, 0.35, 0.9], [-0.75, 0.05, 1.3], [0.45, -0.6, 1.5], [-0.2, -0.3, 1.5], [0.3, 0.3, 0.8]]
		"old_drill_press":
			var slab := AssetLib.pbr_material("concrete_floor_worn_001", 1.4, Color(0.82, 0.74, 0.64), true)
			slab.metallic_texture = null
			slab.metallic = 0.0
			TreasureProps._part(root, ProcMesh.rounded_box(Vector3(0.8, 0.09, 0.8), 0.015, 2), slab, Vector3(0, 0.045, 0), Vector3(0, 4, 0))
			stand(root, id, Vector3(0, 0.09, 0), 0.0, 1.0, ["old_drill_press"])
			for q: Array in [[-0.42, 0.2, 0.26], [0.42, -0.1, 0.3], [0.1, 0.42, 0.22]]:
				var drift: MeshInstance3D = ground(q[2], float(q[2]) * 0.7, 0.11, "sand_01", sand, int(float(q[2]) * 100.0))
				drift.position = Vector3(q[0], 0, q[1])
				root.add_child(drift)
			stand(root, "oil_tin", Vector3(-0.27, 0.09, 0.16), 30.0)
			stand(root, "can_rusted", Vector3(0.28, 0.1, 0.28), 60.0, 0.8, [], Vector2(88, 0))
		"old_military_compressor":
			stand(root, id, Vector3.ZERO, 40.0)
			root.add_child(ground(1.05, 0.85, 0.07, "sand_01", sand, 12))
			stand(root, "old_tyre", Vector3(0.78, 0.02, 0.5), 20.0, 0.9, [], Vector2(-90, 0))
			rock.call("b", -0.72, 0.5, 0.9, 30.0)
			rock.call("d", -0.5, 0.66, 0.5, 80.0)
		"tree_stump_01":
			stand(root, id, Vector3(0, -0.0, 0), 20.0)
			root.add_child(ground(0.95, 0.9, 0.16, "dry_decay_leaves", Color(0.5, 0.5, 0.45), 13))
			moss(root, Vector3(-0.3, 0.05, 0.52), 0.24, 0.16, 0.14, 1.8, 140, 2)
			moss(root, Vector3(0.36, 0.05, 0.5), 0.14, 0.1, 0.1, 1.6, 80, 5)
			_grow(root, _leafy(_variant("fern_02", 3)), Vector3(0.68, 0.05, 0.2), 0.0, 0.9)
			tufts = [[-0.72, 0.25, 1.1], [0.1, 0.74, 0.8], [0.6, 0.52, 0.9]]
		"ocean_buoy":
			stand(root, id, Vector3.ZERO, 14.0, 1.0, [], Vector2(0, -74))
			root.add_child(ground(1.35, 0.85, 0.2, "damp_sand", Color(0.95, 0.88, 0.76), 14))
			rock.call("b", 0.72, 0.62, 1.1, 30.0)
			rock.call("d", -0.88, 0.55, 0.9, 80.0)
			stand(root, "plastic_bottle_gallon", Vector3(0.3, 0.05, 0.68), 30.0, 1.0, [], Vector2(0, 86))
			tufts = [[-1.05, 0.2, 1.6], [1.12, 0.1, 1.5]]
		"wooden_crate_02":
			var crate: Node3D = stand(root, id, Vector3.ZERO, 74.0)
			var lid := crate.get_node("wooden_crate_02_lid") as Node3D
			lid.position += Vector3(0.1, 0.0, 0.03)
			lid.rotate_y(deg_to_rad(7.0))
			root.add_child(ground(0.86, 0.6, 0.06, "damp_sand", Color(0.95, 0.88, 0.76), 15))
			rock.call("d", -0.66, 0.34, 0.6, 30.0)
			tufts = [[0.68, 0.22, 1.2], [-0.7, -0.05, 1.4]]
		"barrel_03":
			var drum: Node3D = stand(root, id, Vector3.ZERO, 0.0, 1.0, [], Vector2(-3, 5))
			for mi: MeshInstance3D in drum.get_children():  # scoured to bare steel
				var steel: BaseMaterial3D = (mi.mesh.surface_get_material(0) as BaseMaterial3D).duplicate()
				steel.albedo_texture = null
				steel.albedo_color = Color(0.74, 0.72, 0.68)
				steel.metallic_texture = null
				steel.metallic = 0.5
				steel.metallic_specular = 0.8
				steel.roughness_texture = null
				steel.roughness = 0.24
				mi.material_override = steel
			root.add_child(ground(0.72, 0.58, 0.17, "sand_01", sand, 16))
			rock.call("b", 0.46, 0.36, 0.7, 30.0)
			rock.call("d", -0.48, 0.32, 0.5, 80.0)
		"dead_quiver_trunk":
			stand(root, id, Vector3.ZERO, 30.0)
			root.add_child(ground(0.72, 0.55, 0.09, "sand_01", sand, 17))
			rock.call("a", -0.34, 0.18, 1.1, 30.0)
			rock.call("b", 0.32, 0.26, 1.0, 110.0)
			rock.call("d", 0.5, 0.06, 0.6, 20.0)
		"namaqualand_rocks_01":
			var dust := Color(0.6, 0.5, 0.45)
			root.add_child(ground(0.4, 0.27, 0.025, "dry_ground_rocks", dust, 18))
			rock.call("a", -0.1, -0.05, 1.15, 20.0)
			rock.call("d", 0.13, -0.02, 1.1, 100.0)
			rock.call("b", 0.03, 0.13, 0.75, 60.0)
			rock.call("c", -0.22, 0.1, 0.6, 170.0)
			rock.call("d", 0.25, 0.1, 0.42, 10.0)
		"small_lpg_tank":
			stand(root, id, Vector3.ZERO, 20.0)
			for q: Array in [[0.0, 0.0, 0.46, 0.4, 0.1], [-0.2, 0.12, 0.2, 0.16, 0.13]]:
				var heap_: MeshInstance3D = ground(q[2], q[3], q[4], "snow_02", snow, int(float(q[2]) * 100.0))
				heap_.position = Vector3(q[0], 0, q[1])
				root.add_child(heap_)
			stand(root, "garden_gloves_01", Vector3(0.24, 0.05, 0.22), 40.0, 0.85)
		"portable_generator":
			stand(root, id, Vector3.ZERO)
			for q: Array in [[0.0, 0.0, 0.66, 0.52, 0.08], [-0.36, 0.26, 0.24, 0.16, 0.13], [0.42, 0.2, 0.2, 0.15, 0.11]]:
				var heap_: MeshInstance3D = ground(q[2], q[3], q[4], "snow_02", snow, int(float(q[2]) * 100.0))
				heap_.position = Vector3(q[0], 0, q[1])
				root.add_child(heap_)
			stand(root, "metal_jerrycan", Vector3(0.5, 0.05, -0.02), 60.0, 0.95)
		"utility_box_01":
			stand(root, id, Vector3.ZERO)
			_marker(root, Vector3(0.0, 0.72, 0.2235))
			root.add_child(ground(0.46, 0.4, 0.04, "dirt", soil, 19))
			tufts = [[-0.31, 0.12, 1.0], [0.3, 0.2, 0.8], [0.34, -0.08, 1.2], [-0.1, 0.3, 0.5]]
		"concrete_road_barrier_02":
			stand(root, id, Vector3.ZERO)
			root.add_child(ground(1.0, 0.46, 0.06, "dirt", soil, 20))
			tufts = [[-0.7, 0.26, 1.1], [0.66, 0.3, 0.9], [0.86, -0.02, 1.3], [-0.2, 0.36, 0.7], [0.24, 0.34, 0.6]]
			stand(root, "plastic_bottle_gallon", Vector3(0.42, 0.03, 0.42), 40.0, 0.9, [], Vector2(0, 86))
		_:
			if not AssetLib.has_model(id):
				root.free()
				return null
			stand(root, id, Vector3.ZERO)
	if id in ["concrete_road_barrier", "concrete_road_barrier_02", "exterior_aircon_unit", "electric_stove", "plastic_monobloc_chair_01", "dead_quiver_trunk", "namaqualand_rocks_01"]:
		dim(root, 0.76)
	for k: int in tufts.size():
		tuft(root, Vector3(tufts[k][0], 0.0, tufts[k][1]), tufts[k][2], k * 3 + id.length())
	return root


## Good luck in marker pen, without the words: a rocket going up, and a star.
static func _marker(parent: Node3D, pos: Vector3) -> void:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.05, 0.06, 0.1, 0.0))
	var lines: Array = [
		[Vector2(96, 176), Vector2(92, 120), Vector2(100, 76), Vector2(118, 44), Vector2(137, 78), Vector2(144, 122), Vector2(140, 176), Vector2(96, 175)],
		[Vector2(94, 140), Vector2(70, 176), Vector2(72, 192), Vector2(97, 172)], [Vector2(142, 138), Vector2(166, 174), Vector2(165, 192), Vector2(140, 172)],
		[Vector2(106, 188), Vector2(102, 214)], [Vector2(119, 188), Vector2(118, 228)], [Vector2(132, 188), Vector2(137, 212)],
		[Vector2(108, 104), Vector2(118, 94), Vector2(129, 104), Vector2(120, 115), Vector2(108, 105)],
		[Vector2(186, 84), Vector2(202, 36), Vector2(215, 84), Vector2(176, 54), Vector2(226, 52), Vector2(187, 84)]]
	for l: Array in lines:
		for i: int in l.size() - 1:
			var n: int = int((l[i] as Vector2).distance_to(l[i + 1]))
			for k: int in n + 1:
				var c: Vector2 = (l[i] as Vector2).lerp(l[i + 1], k / float(maxi(n, 1))) + Vector2(sin(k * 0.11 + i), cos(k * 0.09 + i)) * 0.8
				for y: int in range(int(c.y) - 5, int(c.y) + 6):
					for x: int in range(int(c.x) - 5, int(c.x) + 6):
						var a: float = clampf(4.4 - Vector2(x, y).distance_to(c), 0.0, 1.0) * 0.86
						if a > img.get_pixel(x, y).a:
							img.set_pixel(x, y, Color(0.05, 0.06, 0.1, a))
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.5
	var q := QuadMesh.new()
	q.size = Vector2(0.24, 0.24)
	TreasureProps._part(parent, q, m, pos).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
