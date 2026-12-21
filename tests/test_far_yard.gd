extends GutTest
## [v10base] Owner playtest 3 #100-104: every far base's own yard (planet/sites/far_yard.gd), the
## junk round its pad (YardKeepOut.add_pad) and the ship's heading in the hop (HubHop.nose_along).

var _orbit: Dictionary
var _flags: Dictionary
var _active: String


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	_active = HubPlan.active_planet
	GameState.orbit = {"schema": 1}
	HubPlan.active_planet = "verdance"


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	HubPlan.active_planet = _active
	HubPlan.reload()


func test_every_far_base_asks_for_its_own_workbench_before_the_wake() -> void:
	for e: Dictionary in HubPlan.entries("verdance"):
		var s: int = int(e["site"])
		if HubPlan.is_home("verdance", s):
			continue
		var does: Array = HubPlan.chain("verdance", s).map(func(d: Dictionary) -> String: return str(d["do"]))
		assert_eq(does[0], "clean", "base %d starts with its junk" % s)
		assert_true(does.has("build"), "base %d has a build step (%s)" % [s, str(does)])
		assert_lt(does.find("build"), does.find("wake"), "base %d: the bench before the wake" % s)
		assert_eq(does[does.size() - 1], "wake")


func test_the_spots_have_prices_and_signs() -> void:
	for id: String in FarYard.ORDER:
		var c: Dictionary = FarYard.cost("verdance", id)
		assert_gt(float(c.get("cubes", 0)), 0.0, "%s has a price" % id)
		var sign_id: String = str((FarYard.SPOTS[id] as Array)[3])
		assert_ne(str(MachineArt.sign_def(sign_id).get("icon", "")), "", "%s has a picture sign" % id)
		assert_ne(FarYard.title(id), id)
	assert_gt(MachineArt.sign_post("locker", 2.1).mi(0.12, "S").mesh.get_surface_count(), 0, "the locker's sign draws")


func test_built_state_is_per_base_and_saved_in_the_orbit() -> void:
	assert_false(FarYard.is_built(9, "bench"))
	FarYard.mark_built(9, "bench")
	assert_true(FarYard.is_built(9, "bench"))
	assert_false(FarYard.is_built(7, "bench"), "another base's bench is its own")
	assert_false(FarYard.is_built(9, "locker"))
	FarYard.mark_built(9, "bot_bay")
	assert_true(BotBay.built("9"), "the Bot Bay's own store knows")
	assert_false(BotBay.built("7"))
	assert_true(bool(((GameState.orbit["hub_plan"] as Dictionary)["9"] as Dictionary)["yard"]["bench"]), "kept in the orbit save")
	FarYard.mark_built(9, "locker")
	assert_true(bool(GameState.flags.get("locker_owned", false)), "a locker at any base counts as owning one")


func test_an_older_saves_woken_base_keeps_its_bench() -> void:
	HubPlan.state(7)["woken"] = true
	assert_true(FarYard.is_built(7, "bench"), "the free field bench of an older save")
	assert_false(FarYard.is_built(7, "locker"))
	FarYard.mark_built(7, "locker")
	assert_true(FarYard.is_built(7, "bench"), "still there once the yard's own state exists")


func test_a_far_pad_keeps_junk_and_parts_off_itself_only() -> void:
	var ko := YardKeepOut.new()
	ko.radius = 1800.0
	ko.xf_inv = Transform3D(Basis(), Vector3(0, -1800.0, 0)).affine_inverse()
	var dir := Vector3(1, 0.4, 0.2).normalized()
	var xf := Transform3D(SphereGrid.frame(dir), dir * 1800.0)
	ko.add_pad(4, xf)
	var at := func(x: float, z: float) -> Vector3: return (xf * Vector3(x, 0, z)).normalized()
	assert_true(ko.blocks(at.call(0.0, 0.0)), "the pad's middle")
	assert_true(ko.blocks(at.call(9.5, -9.5)), "its corner")
	assert_false(ko.blocks(at.call(12.0, 0.0)), "junk lies 1.5 m off the pad's edge")
	assert_false(ko.in_building(at.call(0.0, 0.0)), "Lumi walks on the pad")
	assert_true(ko.near_e_point(at.call(14.0, 3.0)), "no buried part by the pad's machines")
	assert_false(ko.near_e_point(at.call(20.0, 3.0)), "parts lie further out")
	assert_false(ko.near_e_point(-dir), "nor on the far side of the planet")


func test_the_ship_flies_nose_first() -> void:
	var up := Vector3(0.2, 1.0, 0.1).normalized()
	for fwd: Vector3 in [Vector3(1, 0, 0), Vector3(0, 0, -1), Vector3(-0.6, 0.3, 0.7)]:
		var b: Basis = HubHop.nose_along(fwd, up)
		var flat: Vector3 = (fwd - up * fwd.dot(up)).normalized()
		assert_gt(b.z.dot(flat), 0.99, "the nose (+Z) leads along %s" % str(fwd))
		assert_gt(b.y.dot(up), 0.99, "the right way up")
		assert_almost_eq(b.determinant(), 1.0, 0.001, "not mirrored")


# --- Prefab planets (Ochre, Tidewell, Rime, Anvil): the yard from the prefab's anchors ----------

## SiteReach.audit's walk grid, all reached (3) but the boxes given ([x0, z0, x1, z1], site-local m).
func _grid(blocked: Array) -> Array:
	var n: int = int(SiteReach.HALF_M * 2.0 / SiteReach.STEP) + 1
	var st := PackedByteArray()
	st.resize(n * n)
	st.fill(3)
	for b: Array in blocked:
		for iz: int in n:
			for ix: int in n:
				var x: float = ix * SiteReach.STEP - SiteReach.HALF_M
				var z: float = iz * SiteReach.STEP - SiteReach.HALF_M
				if x >= float(b[0]) and x <= float(b[2]) and z >= float(b[1]) and z <= float(b[3]):
					st[iz * n + ix] = 2
	return [st, n]


## SitePrefab's default anchors for a 12 m clear core.
func _anchors() -> Array:
	var r: float = 12.0
	return [Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(r * 0.5, 0, r * 0.3)),
		Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-r * 0.5, 0, r * 0.3)),
		Transform3D(Basis(), Vector3(0, 0, -r * 0.65))]


func _free_under(st: PackedByteArray, n: int, c: Vector3, rad: float) -> bool:
	var at := func(l: Vector3) -> bool:
		var ix: int = int(round((l.x + SiteReach.HALF_M) / SiteReach.STEP))
		var iz: int = int(round((l.z + SiteReach.HALF_M) / SiteReach.STEP))
		return st[iz * n + ix] == 3
	return SiteReach._all_reach(at, c, rad)


func _check_layout(lay: Dictionary, st: PackedByteArray, n: int, core: float, pad: Vector3) -> void:
	var ids: Array[String] = ["depot", "bin", "bench", "locker", "bot_bay"]
	for a: int in ids.size():
		var pa: Vector3 = (lay[ids[a]] as Transform3D).origin
		assert_lte(Vector2(pa.x, pa.z).length(), core + 0.01, "%s inside the clear core" % ids[a])
		assert_true(_free_under(st, n, pa, FarYard.spot_r(ids[a])), "%s stands on open, reachable ground" % ids[a])
		assert_gte(Vector2(pa.x - pad.x, pa.z - pad.z).length(), FarYard.ROCKET_R + FarYard.spot_r(ids[a]), "%s off the rocket" % ids[a])
		if FarYard.SPOTS.has(ids[a]):
			var e: Vector3 = (lay[ids[a]] as Transform3D) * Vector3(0, 0, ((FarYard.SPOTS[ids[a]] as Array)[2] as Vector2).y * 0.5 + 0.9)
			assert_true(_free_under(st, n, e, 0.0), "%s's E point on open ground" % ids[a])
		for b: int in range(a + 1, ids.size()):
			if ids[a] == "depot" and ids[b] == "bin":
				continue  # the bin is the depot's own
			var pb: Vector3 = (lay[ids[b]] as Transform3D).origin
			assert_gte(Vector2(pa.x - pb.x, pa.z - pb.z).length(), FarYard.spot_r(ids[a]) + FarYard.spot_r(ids[b]) + SiteReach.LANE_M - 0.01,
				"a walking lane between %s and %s" % [ids[a], ids[b]])
	assert_eq((lay["far"] as PackedStringArray).size(), 0, "all of it inside the core (%s)" % str(lay["far"]))


func test_a_prefab_yard_on_open_ground_keeps_to_the_anchors() -> void:
	var g: Array = _grid([])
	var a: Array = _anchors()
	var lay: Dictionary = await FarYard.pick_spots(a[0], a[1], a[2], [[Vector3(0, 0, 8.4), 0.5]], g[0], g[1], 12.0)
	_check_layout(lay, g[0], g[1], 12.0, (a[2] as Transform3D).origin)
	assert_eq(lay["depot"], a[0], "the bin bay on the depot anchor")
	assert_eq(lay["bench"], a[1], "the workbench's spot on the bench anchor")
	assert_eq((lay["moved"] as PackedStringArray).size(), 0)


func test_a_prefab_yard_moves_out_of_buildings_and_stays_in_the_core() -> void:
	# A building over the depot anchor and another where the Locker would go beside the bench.
	var g: Array = _grid([[3.0, 0.5, 10.0, 7.0], [-10.0, -3.0, -3.5, 1.0]])
	var a: Array = _anchors()
	var lay: Dictionary = await FarYard.pick_spots(a[0], a[1], a[2], [[Vector3(0, 0, 8.4), 0.5]], g[0], g[1], 12.0)
	_check_layout(lay, g[0], g[1], 12.0, (a[2] as Transform3D).origin)
	assert_true((lay["moved"] as PackedStringArray).has("depot"), "the depot left the building")
	assert_eq(lay["bench"], a[1], "the bench anchor was open: it stays")


func test_a_prefab_yard_with_no_room_in_the_core_says_so() -> void:
	var g: Array = _grid([[-12.5, -12.5, 12.5, 12.5]])
	var a: Array = _anchors()
	var lay: Dictionary = await FarYard.pick_spots(a[0], a[1], a[2], [], g[0], g[1], 12.0)
	assert_gt((lay["far"] as PackedStringArray).size(), 0, "a cramped core is reported, not hidden")
	for id: String in ["depot", "bench", "locker", "bot_bay"]:
		var o: Vector3 = (lay[id] as Transform3D).origin
		if not (lay["far"] as PackedStringArray).has(id + "(no room)"):
			assert_true(_free_under(g[0], g[1], o, FarYard.spot_r(id)), "%s past the core still on open ground" % id)
