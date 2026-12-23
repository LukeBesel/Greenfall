extends GutTest
## [art3] Junk looks (planet/junk_looks.gd, data/junk_looks.json) only change what is drawn. These
## pin what the rest of the game relies on: every look names a real junk model and a real kit
## piece, a look is fitted onto its host's base (so the piece's own seat holds), the pick is the
## same from run to run, and the litter carpet's kinds match its atlas.


func test_every_look_names_a_junk_model_and_a_kit_piece() -> void:
	var looks: Dictionary = JunkLooks.data().get("looks", {})
	assert_gt(looks.size(), 5, "looks are listed")
	for model: String in looks:
		assert_true(AssetLib.has_model(model), "host model exists: " + model)
		var total: float = 0.0
		for v: Dictionary in looks[model]:
			total += float(v.get("share", 0.0))
			assert_not_null(JunkLooks.kit_mesh(str(v["mesh"]), 0), "kit piece lod0: " + str(v["mesh"]))
			assert_not_null(JunkLooks.kit_mesh(str(v["mesh"]), 1), "kit piece lod1: " + str(v["mesh"]))
		assert_lte(total, 1.0, "shares of %s leave room for the model itself or fill it" % model)


## [junk2] Two kits: every piece of each is used by a look, comes with both LODs and its kit's
## three maps, and the colony kit has its own tone (its hull white blows out at the old kit's).
func test_both_kits_are_whole_and_used() -> void:
	var used: Dictionary = {}
	for look: String in JunkLooks.all_looks():
		used[str(JunkLooks.spec(look).get("mesh", ""))] = true
	JunkLooks.kit_mesh("", 0)
	var per_kit: Dictionary = {}
	for piece: String in JunkLooks._kit_of:
		var kit: String = JunkLooks.kit_of(piece)
		per_kit[kit] = int(per_kit.get(kit, 0)) + 1
		assert_true(used.has(piece), "kit piece %s (%s) is shown by a look" % [piece, kit])
		assert_not_null(JunkLooks.kit_mesh(piece, 1), piece + " has a far mesh")
	for kit: String in JunkLooks.KITS:
		assert_gt(int(per_kit.get(kit, 0)), 5, kit + " holds its pieces")
		for t: String in ["albedo", "orm", "normal"]:
			assert_true(ResourceLoader.exists("%s%s_%s.png" % [JunkLooks.KIT_DIR, kit, t]), "%s %s map" % [kit, t])
	assert_eq(JunkLooks.kit_of("power_cell"), "junk_kit_b")
	assert_eq(JunkLooks.kit_of("crt_monitor"), "junk_kit")
	assert_true((JunkLooks.data().get("tone", {}) as Dictionary).has("kit_b"), "the colony kit has a tone")
	var m: ShaderMaterial = JunkLooks.look_mesh("oil_tin#0", 0).surface_get_material(0)
	assert_eq((m.get_shader_parameter("albedo_tex") as Texture2D).resource_path, "res://art/models/junk/junk_kit_b_albedo.png", "a colony look wears the colony atlas")


func test_a_look_sits_on_its_hosts_base_and_centre_or_pickup_pivot() -> void:
	for look: String in JunkLooks.all_looks():
		var host: AABB = AssetLib.model_aabb(JunkLooks.host(look))
		var box: AABB = JunkLooks.look_aabb(look, "")
		var center := Vector3.ZERO if JunkLooks.host(look) == "wine_bottles_01" else host.get_center()
		assert_almost_eq(box.position.y, host.position.y, 0.002, look + " stands on the host's base")
		assert_almost_eq(box.get_center().x, center.x, 0.002, look + " centred in x")
		assert_almost_eq(box.get_center().z, center.z, 0.002, look + " centred in z")
		var large: bool = JunkLooks.is_large(str(JunkLooks.spec(look)["mesh"]))
		var litter: bool = large or JunkLooks.is_litter(str(JunkLooks.spec(look)["mesh"]))
		if not litter:  # a litter piece is seated on its own side instead (test_litter_lies_on_the_ground)
			assert_gte(JunkLooks.lie_drop(look), 0.0, look + " is never pushed up")
		var limit: float = maxf(host.size.length() * 0.577, JunkLooks.MAX_SIZE)
		if not large:  # true size (test_large_junk_stays_out_of_the_start_area)
			assert_lte(box.size.length() * 0.577, limit + 0.001, look + " is drawn no bigger than its model (StartArea's 0.6 m rule, with the 1.1 scale jitter)")
		var near: Mesh = JunkLooks.look_mesh(look, 0)
		var far: Mesh = JunkLooks.look_mesh(look, 1)
		assert_eq(near.get_surface_count(), 1, look + " is one draw")
		var budget: int = JunkLooks.litter_tris(str(JunkLooks.spec(look)["mesh"]), 0) if litter else 359
		assert_lte(JunkLod._tris(near), budget, look + " near mesh stays within its budget")
		assert_lt(JunkLod._tris(far), JunkLod._tris(near), look + " far mesh is lighter")


func test_pick_is_stable_and_follows_the_shares() -> void:
	var n: Dictionary = {}
	for k: int in 4000:
		var a: String = JunkLooks.pick("Television_01", k)
		assert_eq(a, JunkLooks.pick("Television_01", k))
		n[a] = int(n.get(a, 0)) + 1
	var share: float = float(JunkLooks.variants("Television_01")[3]["share"])
	assert_almost_eq(float(n.get("Television_01#3", 0)) / 4000.0, share, 0.04)
	assert_eq(JunkLooks.pick("cement_bag", 5), "", "a model without looks draws as itself")


func test_open_shipping_cartons_and_crates_keep_their_bases_down() -> void:
	var grid := SphereGrid.for_freq(2)
	var field := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.setup(field)
	var up := grid.centers[0]
	var turned := SphereGrid.frame(up) * Basis(Vector3.UP, 0.72)
	var rolled := turned * Basis(Vector3.RIGHT, PI * 0.5)
	for row: Array in [["cardboard_box_01#0", "paper", 1.0], ["plastic_crate_01#0", "plastic", 2.0]]:
		var look: String = row[0]
		var model := JunkLooks.host(look)
		var kind := Economy.junk_ids.find(row[1])
		var pid := field._add_piece(0, up, rolled, field._lifts(model)[1], kind, model, 1, row[2], 1.0, 0.0)
		view._grow_pid_arrays()
		var group := view._group_for(model, row[2], look)
		view._grp[pid] = group
		view._build_far(group)
		for band: int in [1, 2]:
			view._append(pid, band)
			var batch := view._g_mm[2 * group + band - 1]
			var lift := view.piece_transform(pid)
			var base := batch.mesh.get_aabb().position.y
			assert_true(lift.basis.is_equal_approx(turned), "undo only the roll, preserve the seeded turn")
			assert_almost_eq((lift.origin - field.terrain.ground(up)).dot(up) + base, 0.0, 0.002)
			assert_same(view.piece_mesh(pid), JunkLooks.look_mesh(look, 0))
			assert_eq(field.piece_pose[pid], 1, "the saved piece still has its original pose")
			view.hide_piece(pid)
			assert_eq(batch.visible_instance_count, 0)


func test_glass_and_drive_bays_follow_the_fitted_mesh_at_both_distances() -> void:
	for look: String in JunkLooks.all_looks():
		var item: String = JunkLooks.spec(look)["mesh"]
		if item not in ["crt_monitor", "pc_case"]:
			continue
		var finish := JunkLooks.Finish.MONITOR if item == "crt_monitor" else JunkLooks.Finish.TOWER
		for band: int in 2:
			var mesh := JunkLooks.look_mesh(look, band)
			var mat := mesh.surface_get_material(0) as ShaderMaterial
			assert_eq(mat.get_shader_parameter("finish"), finish, look)
			assert_eq(mesh.get_surface_count(), 1)


func test_dressed_scan_keeps_its_shape() -> void:
	var src: Mesh = AssetLib.model_mesh_lite("trashbag", 320)
	var out: Mesh = JunkLooks.dressed(src, "trashbag")
	assert_eq(out.get_surface_count(), src.get_surface_count())
	assert_eq(JunkLod._tris(out), JunkLod._tris(src))
	assert_true(out.get_aabb().is_equal_approx(src.get_aabb()))
	assert_true(out.surface_get_material(0) is ShaderMaterial)


func test_litter_kinds_match_the_atlas() -> void:
	assert_eq(SphereLitter.KINDS.size(), 16, "4 x 4 atlas cells")
	assert_eq(SphereLitter.ITEM_SLOTS.size(), SphereLitter.LOGIC_MESHES - 4, "nine tiny-item draws map onto the item meshes")
	for s: int in SphereLitter.ITEM_SLOTS:
		assert_between(s, 1, 3)


## The litter pieces (assets/litter): all of them turn up, in the shared atlas and the piece
## shader, with their own hand-built reductions at every quality preset.
func test_every_litter_piece_is_shown_in_one_atlas_at_every_quality() -> void:
	var was: int = Settings.quality
	var used: Dictionary = {}
	for look: String in JunkLooks.all_looks():
		var piece: String = str(JunkLooks.spec(look)["mesh"])
		if not JunkLooks.is_litter(piece):
			continue
		used[piece] = true
		for q: int in 4:
			Settings.quality = q
			for lod: int in 2:
				var mesh: Mesh = JunkLooks.look_mesh(look, lod)
				var tris: int = JunkLod._tris(mesh)
				var budget: int = JunkLooks.litter_tris(piece, lod)
				var least: int = int(budget * 0.8) if lod == 0 or JunkLod.FAR_OFF_M[q] <= 0.0 else JunkLod.LEAST_TRIS  # Low's far shapes go on down (test_low_tris)
				assert_between(tris, least, budget, "%s lod %d at quality %d" % [look, lod, q])
				var m: ShaderMaterial = mesh.surface_get_material(0)
				assert_eq(m.shader.resource_path, JunkLooks.PIECE_SHADER)
				assert_eq((m.get_shader_parameter("albedo_tex") as Texture2D).resource_path, "res://assets/litter/litter_color.png")
				assert_almost_eq(mesh.get_aabb().position.y, JunkLooks.look_aabb(look, "").position.y, 0.004, look + " keeps its foot in every reduction")
	Settings.quality = was
	assert_eq(used.size(), JunkLooks.LITTER.size(), str(used.keys()))
	for piece: String in JunkLooks.LITTER:
		assert_true(ResourceLoader.exists(JunkLooks.litter_path(piece)), piece)


func test_thin_litter_is_not_swallowed_by_a_street() -> void:
	for look: String in JunkLooks.all_looks():
		var piece: String = str(JunkLooks.spec(look)["mesh"])
		var height: float = JunkLooks.look_aabb(look, "").size.y
		var overlap: float = JunkLooks.street_overlap(look, height)
		if piece.get_slice("_", 0) in ["can", "bottle", "cardboard", "glass", "food", "scrap"] and JunkLooks.is_litter(piece):
			assert_between(overlap, 0.002, 0.004, look)
		else:
			assert_almost_eq(overlap, clampf(height * 0.1, 0.002, 0.018), 0.0001, look)


func test_feet_find_the_lowest_point_in_any_pose() -> void:
	for look: String in ["Barrel_01#0", "Barrel_01#1", "old_tyre#2", "cardboard_box_01#3"]:
		var points: PackedVector3Array = JunkLooks.look_mesh(look, 0).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for k: int in 12:
			var b := Basis.from_euler(Vector3(k * 0.9, k * 1.7, k * 0.4))
			var low: float = INF
			for v: Vector3 in points:
				low = minf(low, (b * v).y)
			var found: float = INF
			for v: Vector3 in JunkLooks.feet(JunkLooks.host(look), look):
				found = minf(found, (b * v).y)
			assert_between(found - low, -0.0001, 0.014, look)


## Lying or standing, a litter piece's lowest point is where its host's was: neither floating nor buried.
func test_litter_lies_on_the_ground() -> void:
	var grid := SphereGrid.for_freq(2)
	var field := SphereField.new(grid, SphereTerrain.new(grid), SphereCells.new(grid.cell_count()))
	var view := SphereJunkView.new()
	add_child_autofree(view)
	view.set_process(false)
	view.setup(field)
	var up: Vector3 = grid.centers[0]
	for look: String in JunkLooks.all_looks():
		var piece: String = str(JunkLooks.spec(look)["mesh"])
		if not (JunkLooks.is_litter(piece) or JunkLooks.is_large(piece)):
			continue
		var model: String = JunkLooks.host(look)
		for pose: int in 2:
			if model == "trashbag" and pose == 1:
				continue  # bags never lie on their side (junk.json lie 0)
			var frame: Basis = SphereGrid.frame(up) * Basis(Vector3.UP, 0.72) * Basis(Vector3.RIGHT, pose * PI * 0.5)
			var pid: int = field._add_piece(0, up, frame, field._lifts(model)[pose], 0, model, pose, 0.5, 1.0, 0.0)
			view._grow_pid_arrays()
			view._grp[pid] = view._group_for(model, 0.5, look)
			var xf: Transform3D = view._xf(pid)
			var low: float = INF
			for v: Vector3 in JunkLooks.look_mesh(look, 0).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				low = minf(low, (xf * v - field.terrain.ground(up)).dot(up))
			assert_almost_eq(low, 0.0, 0.004, "%s pose %d" % [look, pose])


## Cars, trolleys and washing machines: true size, each in its own maps, on the ground at every
## quality and distance, as a loose piece and as a landmark.
func test_large_junk_is_whole_at_every_quality() -> void:
	var was: int = Settings.quality
	var used: Dictionary = {}
	for look: String in JunkLooks.all_looks():
		var piece: String = str(JunkLooks.spec(look)["mesh"])
		if not JunkLooks.is_large(piece):
			continue
		used[piece] = true
		for q: int in 4:
			Settings.quality = q
			for lod: int in 2:
				var mesh: Mesh = JunkLooks.look_mesh(look, lod)
				var budget: int = JunkLooks.litter_tris(piece, lod)
				assert_between(JunkLod._tris(mesh), int(budget * 0.8), budget, "%s lod %d at quality %d" % [look, lod, q])
				var m: ShaderMaterial = mesh.surface_get_material(0)
				assert_eq((m.get_shader_parameter("albedo_tex") as Texture2D).resource_path, "res://assets/junk/%s/%s_color.png" % [piece, piece])
			var tris: int = SphereJunkView.LANDMARK_TRIS[q]
			var art: Dictionary = JunkLooks.landmark(look, tris)
			assert_between(JunkLod._tris(art["mesh"]), mini(int(tris * 0.6), 10000), tris, look + " as a landmark")
			assert_almost_eq((art["box"] as AABB).position.y, 0.0, 0.001)
	Settings.quality = was
	assert_eq(used.size(), JunkLooks.LARGE.size(), str(used.keys()))


## Large junk is over the start area's 0.6 m: only models too heavy to be laid there wear it.
func test_large_junk_stays_out_of_the_start_area() -> void:
	for look: String in JunkLooks.all_looks():
		if not JunkLooks.is_large(str(JunkLooks.spec(look)["mesh"])):
			continue
		var model: String = JunkLooks.host(look)
		for t: Dictionary in Economy.junk_types.values() if Economy.junk_types is Dictionary else Economy.junk_types:
			for m: Dictionary in t["models"]:
				assert_true(str(m["id"]) != model or float(m["vol"]) >= Pace.MEDIUM_VOL, model + " is never laid in the start area")


func test_neighbours_take_different_cars() -> void:
	assert_eq(JunkLooks.large_choices("covered_car").size(), 6)
	var rare: int = 0
	for k: int in 2000:
		rare += 1 if JunkLooks.is_rare(JunkLooks.pick_apart("covered_car", k, PackedStringArray(["covered_car#0", "covered_car#1"]))) else 0
	assert_between(rare, 100, 220, "the hatchback stays rare where neighbours take other cars")
	assert_eq(JunkLooks.large_choices("old_tyre").size(), 0, "nothing large")
	var taken := PackedStringArray()
	for k: int in 5:
		var look: String = JunkLooks.pick_apart("covered_car", 77, taken)
		assert_false(taken.has(look))
		taken.append(look)
	assert_eq(JunkLooks.pick_apart("covered_car", 77, taken), JunkLooks.pick("covered_car", 77), "none left: its own")


func test_a_long_thing_follows_the_slope() -> void:
	var up := Vector3(0.0, 500.0, 0.0)
	var ground := func(d: Vector3) -> Vector3: return d * ((500.0 + d.x * 500.0 * 0.2) / d.y)
	var box := AABB(Vector3(-1, 0, -2), Vector3(2, 1, 4))
	var xf: Transform3D = JunkLooks.on_slope(Transform3D(Basis(Vector3.UP, 1.1), up), box, ground)
	for k: int in 4:
		var foot: Vector3 = xf * Vector3(-1.0 + 2.0 * (k % 2), 0.0, -2.0 + 4.0 * float(k > 1))
		assert_almost_eq(foot.y, 500.0 + foot.x * 0.2, 0.02)


## A dumpster is only ever a landmark, and a place too small for large junk gets a small look.
func test_landmark_looks_and_small_looks() -> void:
	var seen: Dictionary = {}
	for k: int in 400:
		assert_eq(JunkLooks.pick("metal_trash_can", k), "", "never a loose piece")
		seen[JunkLooks.pick("metal_trash_can", k, 0.0, true)] = true
		for model: String in ["vintage_microwave", "rusted_wheel_rim_01"]:
			var small: String = JunkLooks.pick_small(model, k)
			assert_false(JunkLooks.spec(small).has("room"), small)
			if not JunkLooks.spec(JunkLooks.pick(model, k)).has("room"):
				assert_eq(small, JunkLooks.pick(model, k), "what fits anyway stays")
	assert_true(seen.has("metal_trash_can#0"))


## Anything taller or wider than its model by far says how much room it wants.
func test_large_loose_looks_ask_for_room() -> void:
	for look: String in JunkLooks.all_looks():
		var sp: Dictionary = JunkLooks.spec(look)
		if JunkLooks.is_large(str(sp["mesh"])) and not sp.has("landmark") and JunkLooks.host(look) not in ["covered_car", "electric_stove"] and JunkLooks.look_aabb(look, "").size.length() > 1.2:
			assert_gt(float(sp.get("room", 0.0)), 1.0, look)
