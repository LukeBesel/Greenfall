extends GutTest
## The real SphereBales mesh pair goes from forks to bed. Loading, swapping a look or switching
## the distant model must never duplicate a bale or leave its strap behind.

const DT := 1.0 / 60.0
var _reduced: bool
var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary


func before_each() -> void:
	_flags = GameState.flags
	_stats = GameState.stats
	_world = GameState.world
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	_reduced = Settings.reduced_motion
	Settings.reduced_motion = false


func after_each() -> void:
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	Settings.reduced_motion = _reduced


func _bot(kind: String, look: String = "salvage") -> SphereBot:
	var bot := SphereBot.new()
	add_child_autofree(bot)
	bot.add_visual(kind, look)
	var v := bot.visual as RobotVisual
	v._lod_t = 10.0  # no viewport camera or ground ray needed in these clips
	v._bump_t = 20.0  # level road for repeatable suspension measurements
	v._seed = 0.0
	return bot


func test_distinct_tools_and_travel_poses() -> void:
	var loader := _bot("scoopie").visual as RobotVisual
	var hauler := _bot("haulbug").visual as RobotVisual
	assert_gt(BotBadge.top_of(loader), BotBadge.top_of(hauler) + 0.1)
	assert_eq(loader._wheels.size(), 4)
	assert_eq(hauler._wheels.size(), 6)
	assert_eq(hauler._feelers.size(), 2)
	for mesh: MeshInstance3D in [loader._bucket.get_child(0), hauler._arm.get_child(0)]:
		assert_eq(mesh.mesh.get_surface_count(), 2, "the painted tool and its bare steel")
		assert_eq((mesh.get_active_material(0) as ShaderMaterial).shader, RobotVisual.WORKER_TOOL)
		assert_eq(mesh.get_active_material(1).resource_name, "Forge")
	for i: int in 60:
		loader.animate(1.6, false, DT)
		hauler.animate(3.6, false, DT)
	assert_gt(loader._arm.rotation.x, 0.18, "the shovel rides clear of the ground")
	assert_lt(hauler._arm.position.y, 0.26, "the fork rides low")
	for i: int in 95:
		loader.animate(0.0, true, DT)
	assert_gt(loader._arm.rotation.x, 1.9)
	assert_gt(loader._antenna.rotation.x, 0.5, "the whip folds under the raised bucket")


func test_tyres_counter_rotate_in_a_pivot_turn() -> void:
	for kind: String in ["scoopie", "haulbug"]:
		var bot := _bot(kind)
		var v := bot.visual as RobotVisual
		v.animate(0.0, false, DT)
		bot.rotate_y(0.04)
		v.animate(0.0, false, DT)
		assert_gt(v._wheels[0].rotation.x, 0.05, kind)
		assert_almost_eq(v._wheels[0].rotation.x, -v._wheels[1].rotation.x, 0.001)


func test_real_pickup_lifts_one_strapped_bale_and_catches_its_weight() -> void:
	var bot := _bot("haulbug")
	var v := bot.visual as RobotVisual
	v.animate(0.0, false, DT)
	SphereBales.dress_cargo(bot, 1)
	var cargo: Node3D = bot.get_node("Cargo")
	var bale: Node3D = cargo.get_child(0)
	var strap: Node3D = cargo.get_child(1)
	var rest: Transform3D = bale.transform
	v.animate(0.0, false, DT)
	assert_lt(bale.position.z, -1.0, "the bale starts at the tines")
	var peak: float = 0.0
	var fork_high: float = 0.0
	var low: float = 0.0
	for i: int in 120:
		v.animate(0.0, false, DT)
		peak = maxf(peak, bale.position.y)
		fork_high = maxf(fork_high, v._arm.position.y)
		low = minf(low, v._body.position.y)
		assert_eq(bale.transform, strap.transform)
	assert_eq(cargo.get_child_count(), 2)
	assert_gt(peak, 1.2, "clears the cab")
	assert_gt(fork_high, 0.28)
	assert_lt(low, -0.02, "the suspension compresses on landing")
	assert_eq(bale.transform, rest, "back in the exact slot supplied by SphereBales")
	assert_gt(v._clamps[1].rotation.z, 0.0)


## The eighth bale lands while the Haul Bug drives off: the deck stays clear of the tyres.
func test_the_deck_never_sinks_onto_the_tyres() -> void:
	for look: String in ["salvage", "restored", "modern"]:
		var bot := _bot("haulbug")
		var v := bot.visual as RobotVisual
		v.build("haulbug", look)
		v._lod_t = 10.0
		v._bump_t = 20.0
		v._seed = 0.0
		SphereBales.dress_cargo(bot, 7)
		var deepest := 0.0
		for tick: int in 260:
			if tick == 88:
				SphereBales.dress_cargo(bot, 8)
			if tick > 170:
				bot.rotate_y(0.03)
			v.animate(2.55 if tick >= 94 else 0.0, false, DT)
			for x: float in [-0.44, 0.44]:
				for z: float in [-0.52, 0.52]:
					deepest = maxf(deepest, -(v._body.transform * Vector3(x, 0.0, z)).y)
		gut.p("%s: deepest at the wheels %.1f mm" % [look, deepest * 1000.0])
		assert_gt(deepest, 0.04, "the weight still shows")
		assert_lt(deepest, 0.0635)
		var gap := INF  # the top of a tyre under the deck's bales, at the deepest drop
		for w: Node3D in v._wheels:
			gap = minf(gap, v._bed_at.y - 0.0635 - (w.position.y + float(w.get_meta("r"))))
		assert_gt(gap, 0.0)


## A bale is taken from any side and thrown onto the bed without passing through the head.
func test_a_lifted_bale_goes_round_and_over_the_cab() -> void:
	var worst := INF
	var at := ""
	var box: AABB = JunkCube.bale_mesh().get_aabb()
	for look: String in ["restored", "hover"]:
		for big: float in [0.46, 0.6]:
			for gap: float in [1.55, 2.5]:
				for turn: int in range(0, 360, 15):
					var bot := _bot("haulbug")
					var v := bot.visual as RobotVisual
					v.build("haulbug", look)
					v._lod_t = 10.0
					v._seed = 0.0
					v.animate(0.0, false, DT)
					SphereBales.dress_cargo(bot, 1)
					var src := MeshInstance3D.new()
					add_child_autofree(src)
					src.global_transform = bot.global_transform * Transform3D(Basis.from_scale(Vector3.ONE * big / box.size.x), Vector3(0, big * 0.5, 0) + Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(turn)) * gap)
					var cargo: Node3D = bot.get_node("Cargo")
					v.lift_bale(cargo, src)
					var shell := _head_points(v)
					for tick: int in 75:
						v.animate(0.0, false, DT)
						if v._lift_time < 0.0:
							break
						var bale: Node3D = cargo.get_child(0)
						var into := bale.global_transform.affine_inverse() * v._head.global_transform
						var size := bale.global_basis.get_scale().x
						for p: Vector3 in shell:
							var q := (into * p - box.get_center()).abs() - box.size * 0.5
							var out := maxf(q.x, maxf(q.y, q.z)) * size
							if out < worst:
								worst = out
								at = "%s, %.2f m bale %.2f m away at %d deg, tick %d" % [look, big, gap, turn, tick]
					bot.free()
	gut.p("nearest to the head: %.0f mm (%s)" % [worst * 1000.0, at])
	assert_gt(worst, 0.0, "the bale stays outside the visor and its guard")


func _head_points(v: RobotVisual) -> PackedVector3Array:
	var out := PackedVector3Array()
	for part: Node in v._head.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = part
		if mi.get_parent() in v._feelers or not mi.visible:
			continue
		var at := v._head.global_transform.affine_inverse() * mi.global_transform
		for i: int in mi.mesh.get_surface_count():
			var points: PackedVector3Array = mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for k: int in range(0, points.size(), 5):
				out.append(at * points[k])
	return out


func test_the_far_mesh_shows_wheels_or_pods_and_an_empty_or_full_bed() -> void:
	for look: String in ["restored", "hover"]:
		var tail := "_hover" if look == "hover" else ""
		var loader := RobotVisual.new()
		add_child_autofree(loader)
		loader.build("scoopie", look)
		assert_same(loader._far.mesh, RobotVisual._wparts["sc_far" + tail])
		var bot := _bot("haulbug")
		var v := bot.visual as RobotVisual
		v.build("haulbug", look)
		var part := "hb_far_hover%s" if look == "hover" else "hb_far%s"
		var empty := "" if look == "hover" else "_open"
		v._slow_tick()
		assert_same(v._far.mesh, RobotVisual._wparts[part % empty])
		SphereBales.dress_cargo(bot, 2)
		v._slow_tick()
		assert_same(v._far.mesh, RobotVisual._wparts[part % "_carry"])
		SphereBales.dress_cargo(bot, 0)
		v._slow_tick()
		assert_same(v._far.mesh, RobotVisual._wparts[part % empty])


func test_restored_and_distant_bales_stay_on_the_deck() -> void:
	var bot := _bot("haulbug")
	var v := bot.visual as RobotVisual
	SphereBales.dress_cargo(bot, 1)
	var cargo: Node3D = bot.get_node("Cargo")
	var first: Node3D = cargo.get_child(0)
	var start: Transform3D = first.transform
	v.animate(0.0, false, DT)
	assert_eq(first.transform, start, "no pickup on load")
	SphereBales.dress_cargo(bot, 2)
	var second: Node3D = cargo.get_child(-2)
	var rest: Transform3D = second.transform
	v.animate(0.0, false, DT)
	assert_eq(v._load, 2, "the old meshes awaiting deletion do not add weight")
	assert_ne(second.transform, rest)
	v._is_far = true
	v.animate(0.0, false, DT)
	assert_eq(second.transform, rest, "the cheap distant model cannot leave a bale in midair")
	v._is_far = false
	v.animate(0.0, false, DT)
	assert_eq(second.transform, rest)


func test_reduced_motion_seats_the_load_at_once() -> void:
	Settings.reduced_motion = true
	var bot := _bot("haulbug")
	var v := bot.visual as RobotVisual
	v.animate(0.0, false, DT)
	SphereBales.dress_cargo(bot, 1)
	var bale: Node3D = bot.get_node("Cargo").get_child(0)
	var rest: Transform3D = bale.transform
	v.animate(0.0, false, DT)
	assert_eq(bale.transform, rest)
	assert_eq(v._lift_time, -1.0)


func test_locker_hides_unearned_designs_and_rejects_an_early_equip() -> void:
	assert_false(RobotDesign.set_theme(null, "scoopie", "aurora"))
	assert_false(RobotDesign.set_field(null, "scoopie", "glow", "cyan"))
	assert_false(RobotDesign.set_field(null, "scoopie", "livery", "livery_neon"))
	assert_ne(RobotDesign.set_part(null, "scoopie", "mobility", ""), "")
	assert_false(GameState.flags.has("robot_designs"))
	YardBuilds.mark_built("locker")
	assert_true(RobotDesign.set_theme(null, "scoopie", "aurora"))
	assert_false(RobotDesign.set_theme(null, "scoopie", "bolt"))
	assert_false(RobotDesign.set_field(null, "scoopie", "glow", "amber"))
	assert_false(RobotDesign.set_field(null, "scoopie", "glow", "missing"))
	assert_false(RobotDesign.set_field(null, "scoopie", "livery", "livery_neon"))
	assert_false(RobotDesign.set_field(null, "scoopie", "parts", {"mobility":"treads"}))
	assert_false(RobotDesign.set_field(null, "scoopie", "theme", "missing"))
	assert_eq(RobotDesign.theme_for("scoopie"), "aurora")
	var hidden := 0
	for row: Dictionary in LockerEditors.bot_rows(null, "scoopie"):
		if row["cat"] not in ["theme", "glow"] or row["state"] != "locked":
			continue
		hidden += 1
		assert_eq(row["name"], "???")
		assert_ne(row["requires"], "")
		assert_false(row.has("act"), "no action on a locked row")
		# Since the Locker silhouettes (15 Dec) a locked row has a picture, but only a dark shape.
		var picture := (row["custom"] as Callable).call(null) as SubViewportContainer
		assert_not_null(picture.material, "the model is masked")
		picture.free()
	assert_eq(hidden, 10, "five suits and their matching light choices")


func test_six_suits_and_lights_open_with_their_milestones_and_reach_later_hires() -> void:
	var goals := {"bolt": ["robots_built", 15], "sprout": ["plants_bloomed", 80],
		"pixel": ["trinkets_found", 12], "nova": ["research_done", 10], "patch": ["outposts_repaired", 3]}
	for item: Array in goals.values():
		GameState.stats[item[0]] = int(item[1]) - 1
	assert_true(Designs.check_unlocks(true).is_empty())
	YardBuilds.mark_built("locker")
	assert_true(Designs.check_unlocks(true).is_empty())
	var hooks := SphereFleet.new()
	add_child_autofree(hooks)
	for glow: String in RobotDesign.GLOW_THEMES:
		var id := str(RobotDesign.GLOW_THEMES[glow])
		if goals.has(id):
			assert_false(RobotDesign.glow_unlocked(glow))
			GameState.inc_stat(goals[id][0])
			assert_eq(Array(Designs.check_unlocks(true)), [id])
		assert_true(RobotDesign.set_theme(null, "scoopie", id))
		assert_true(RobotDesign.set_field(null, "scoopie", "glow", glow))
		var hire := _bot("scoopie", "restored")
		SphereCrew.dress(hire, "scoopie", 1)  # Mk I garbage takes no paint
		var v := hire.visual as RobotVisual
		assert_eq(v.theme_id, id)
		assert_eq(v._eye_mat.emission, RobotDesign.glow_color(glow))
		assert_eq(v._far_mat.get_shader_parameter("glow"), RobotDesign.glow_color(glow))
		assert_eq(RobotDesign.theme_for("haulbug"), "")
		assert_eq(Designs.current(), "aurora")
	assert_true(Designs.check_unlocks(true).is_empty())


func test_six_worker_looks_keep_the_eyes_and_tool_and_share_the_ear_surface() -> void:
	GameState.flags = {"locker_owned": true, "skins_unlocked": Designs.ids()}
	var v := RobotVisual.new()
	add_child_autofree(v)
	v.build("scoopie", "restored")
	var stock := v._near.size()
	for id: String in Designs.ids():
		v.build("scoopie", "restored", id)
		assert_eq(v.theme_id, id)
		var idle := "happy" if id in ["bolt", "pixel"] else "open"
		assert_eq(PlanetRobots.expression(v), idle)
		PlanetRobots.feel(v, true, 0.42)
		assert_eq(PlanetRobots.expression(v), "focus")
		PlanetRobots.feel(v, false, 0.42)
		assert_eq(PlanetRobots.expression(v), idle)
		assert_eq(v._near.size(), stock)
		assert_not_null(v._bucket)
		assert_eq(v._eye.get_child_count(), 2)
		var fitting := v._eye.get_parent().get_node("ThemeFitting") as MeshInstance3D
		assert_eq(fitting.mesh.get_surface_count(), 1)
		assert_eq(fitting.visibility_range_end, RobotVisual.FAR_M)
		assert_eq(fitting.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		var palette: Dictionary = PatchModel.VARIANTS[id]
		assert_eq(v._eye_mat.emission, palette["glow"])
		assert_eq(v._far_mat.get_shader_parameter("paint"), (palette["paint"] as Color).lerp(RobotVisual.IRON_TOOL, RobotVisual.FAR_RUST["restored"]))
		# The Mk III Haul Bug has the most triangles in the stock fleet.
		v.build("haulbug", "modern", id)
		var triangles := 0
		for mesh: MeshInstance3D in v._near:
			for i: int in mesh.mesh.get_surface_count():
				triangles += mesh.mesh.surface_get_array_index_len(i) / 3
		assert_lte(triangles, 10500, id)
	assert_eq(RobotDesign.theme_for("scoopie"), "", "trying a design on never wears it")
	await get_tree().process_frame  # let the previous rigs queued by build() leave the tree


func test_locker_applies_to_flat_job_and_new_builds_without_touching_lumi() -> void:
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["sprout"], "patch_skin": "aurora"}
	var fleet := Fleet.new()
	add_child_autofree(fleet)
	var old := fleet.spawn("scoopie", 1, Vector3.ZERO, 0.0, "Sprig")
	var other := fleet.spawn("haulbug", 1, Vector3.RIGHT, 0.0, "Carry")
	for row: Dictionary in LockerEditors.bot_rows(fleet, "scoopie"):
		if row["id"] == "theme_sprout":
			assert_true((row["act"] as Callable).call())
	assert_eq(old.visual.theme_id, "sprout")
	assert_eq(other.visual.theme_id, "")
	var fresh := fleet.spawn("scoopie", 1, Vector3.LEFT, 0.0, "Shoot")
	assert_eq(fresh.visual.theme_id, "sprout")
	assert_eq(Designs.current(), "aurora")
	assert_true(RobotDesign.set_theme(fleet, "scoopie", ""))
	assert_eq(old.visual.theme_id, "")
	assert_eq(fresh.visual.theme_id, "")
	assert_null(fresh.visual._eye.get_parent().get_node_or_null("ThemeFitting"))
	await get_tree().process_frame


func test_globe_job_refreshes_in_place_and_new_promotions_inherit_the_same_look() -> void:
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["nova", "sprout"]}
	var fleet := SphereFleet.new()
	fleet.crew = SphereCrew.new()
	fleet.crew.process_mode = Node.PROCESS_MODE_DISABLED
	fleet.add_child(fleet.crew)
	add_child_autofree(fleet)
	var bot := _bot("haulbug", "restored")
	var rv := bot.visual as RobotVisual
	# Every real crew unit carries its far record (SphereCrew._add_unit and demotion).
	fleet.crew.units.append({"bot": bot, "type": "haulbug", "tier": 1, "rec": {}})
	fleet.crew.units.append({"bot": null, "type": "haulbug", "tier": 1, "rec": {}})
	rv.animate(0.0, false, DT)
	SphereBales.dress_cargo(bot, 1)
	var bale := bot.get_node("Cargo").get_child(0) as Node3D
	var seat := bale.transform
	rv.animate(0.0, false, DT)
	assert_ne(bale.transform, seat)
	assert_true(RobotDesign.set_theme(fleet, "haulbug", "nova"))
	assert_eq(bot.visual, rv, "the live bot and its rig remain in place")
	assert_eq(rv.theme_id, "nova")
	assert_eq(bale.transform, seat, "a Locker change mid-lift seats the real cargo")
	assert_eq(rv._clamps.size(), 2)
	RobotDesign.set_field(fleet, "haulbug", "glow", "mint")
	var promoted := _bot("haulbug", "restored")
	SphereCrew.dress(promoted, "haulbug", 1)
	var v := promoted.visual as RobotVisual
	assert_eq(v.theme_id, "nova")
	assert_eq(v._eye_mat.emission, RobotDesign.glow_color("mint"))
	RobotDesign.set_field(fleet, "haulbug", "glow", "")
	assert_eq(rv._eye_mat.emission, PatchModel.VARIANTS["nova"]["glow"])
	await get_tree().process_frame


func test_later_planet_tools_keep_their_own_finish_and_themes_survive_travel() -> void:
	GameState.flags = {"locker_owned": true, "skins_unlocked": ["pixel"]}
	for kind: String in ["skimmer", "dredger", "sand_sifter", "scrap_cutter", "frost_plow"]:
		assert_true(RobotDesign.set_theme(null, kind, "pixel"))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(GameState.flags))
	saved.erase("locker_owned")  # newly arrived at another planet
	GameState.flags = saved
	for kind: String in ["skimmer", "dredger", "sand_sifter", "scrap_cutter", "frost_plow"]:
		var v := _bot(kind, "restored").visual as RobotVisual
		assert_eq(v.theme_id, "pixel")
		assert_eq(v._eye.get_child_count(), 2)
		assert_eq(v._eye_mat.emission, PatchModel.VARIANTS["pixel"]["glow"])
		var shell := v._eye.get_parent().get_child(0) as MeshInstance3D
		var paint := shell.material_override as ShaderMaterial
		assert_eq(paint.get_shader_parameter("paint_color"), PatchModel.VARIANTS["pixel"]["paint"])
		assert_not_null(v._far)
