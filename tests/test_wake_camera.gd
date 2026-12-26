extends GutTest

## Inspect a freshly woken level-two base. Lumi can approach from any side of the console.
## Record even the candidates that WORLD would normally reject. A ray which
## misses the site can still leave the held camera in a PROP or a mesh.
const Stage := preload("res://tests/support/wake_stage.gd")


class CampaignStage extends Stage:
	# Stage normally uses Verdance's seed. Rime's snow is site-specific.
	func raise(level: int) -> SitePrefab:
		var root := Node3D.new()
		add_child(root)
		var info := HubPlan.entry(sm.planet_id, hub)
		var spec := GlobeSpec.of(sm.planet_id)
		var site := {
			"planet": sm.planet_id, "hub_index": hub, "transform": sm.sites[hub]["transform"],
			"seed": int(spec.get("seed", 4471)), "name": str(info.get("name", "")),
		}
		var p := PlanetEnvs.build_site(root, site, level, 0.0)
		sm.prefabs[hub] = p
		if not p.is_built:
			await p.rebuilt
		sm.site_built.emit(hub, p)
		return p


class Probe extends WakeView:
	var eyes := PackedVector3Array()

	func _clear(a: Vector3, b: Vector3) -> bool:
		# WakeView.start holds 94% of the way from aim to the probe point.
		eyes.append(a.lerp(b, 0.94))
		return false


var _orbit: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _currencies: Dictionary
var _active: String
var _scale: float


func before_each() -> void:
	_orbit = GameState.orbit
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_currencies = GameState.currencies.duplicate(true)
	_active = HubPlan.active_planet
	_scale = Engine.time_scale
	GameState.orbit = {"schema": 1}
	WakeMoment.forget_files()


func after_each() -> void:
	GameState.orbit = _orbit
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.currencies = _currencies
	HubPlan.active_planet = _active
	Engine.time_scale = _scale
	WakeMoment.forget_files()
	HubPlan.reload()


# Signed point clearance in metres. Dimensions include roof overhangs.
func _box(p: Vector3, centre: Vector3, size: Vector3) -> float:
	var d := (p - centre).abs() - size * 0.5
	return d.max(Vector3.ZERO).length() + minf(0.0, maxf(d.x, maxf(d.y, d.z)))


func _column(p: Vector3, x: float, z: float, radius: float, top: float) -> float:
	var d := Vector2(Vector2(p.x - x, p.z - z).length() - radius, p.y - top)
	return d.max(Vector2.ZERO).length() + minf(0.0, maxf(d.x, d.y))


func _rig(id: String, p: Vector3) -> float:
	# TideProps.rig rolls the 28 x 22 platform by 2.5 degrees before yaw.
	var bs := Basis(Vector3.UP, 0.4) * Basis(Vector3.FORWARD, deg_to_rad(2.5))
	var at := bs.inverse() * p
	var gap := INF
	if id == "corran_rig":
		for x: float in [-11.8, 11.8]:
			for z: float in [-8.8, 8.8]:
				# Top of each triangular leg, including its outer chords.
				gap = minf(gap, _column(at, x, z, 1.83, 26.67))
	else:
		# Far Rig passes over the two crossed slabs of the helipad.
		for angle: float in [22.5, 67.5]:
			var q := (at - Vector3(-18.5, 21.6, -5.5)).rotated(Vector3.UP, -deg_to_rad(angle))
			gap = minf(gap, _box(q, Vector3.ZERO, Vector3(8.4, 0.5, 8.4)))
	return gap


func _footprint(id: String, p: Vector3) -> float:
	# Independent of collision layers. Each check uses the site-local frame.
	match id:
		"fallen_wheel":
			# OchreSites._toppled, OchreExcavator._wheel_block, at 0.9 scale.
			var hub := Vector3((5.0 + 14.0 * cos(PI / 15.0) + 21.5) * 0.9, 10.59, -15.37)
			return _box(p, hub, Vector3(20.34, 20.34, 3.42))
		"spring_terraces":
			# OchreSites.greenhouse, 1.45 scale including the roof vent.
			return _column(p, -27, 13, 11.68, 11.87)
		"bench_cut":
			# OchreHubs.bench_wall, three four-metre rises and a top rail.
			return p.y - 13.25 if p.z < 0.0 and Vector2(p.x, p.z).length() >= 32.0 else p.y
		"mirror_field":
			return _box((p - Vector3(-20, 4.55, -15)).rotated(Vector3.UP, -PI / 12.0), Vector3.ZERO, Vector3(22.4, 9.1, 19.6))
		"truck_stop":
			var yaw := atan2(-30.0, -8.0) + 0.5
			return _box((p - Vector3(30, 6.825, 8)).rotated(Vector3.UP, -yaw), Vector3.ZERO, Vector3(6.4, 13.65, 0.5))
		"slag_dunes":
			var cabin := (p - Vector3(-21, 5.2, -14)).rotated(Vector3.UP, -PI / 12.0)
			return minf(p.y - 7.5, _box(cabin, Vector3.ZERO, Vector3(15.6, 10.4, 13)))
		"glass_flats":
			var gap := INF
			for k: int in 3:
				var a := TAU * k / 3.0 + 0.5
				var at := Vector3(cos(a) * 24.0, 4.3, sin(a) * 24.0 + 0.5)
				gap = minf(gap, _box(p, at, Vector3(6, 1.4, 5)))
			return gap
		"north_quay":
			var local := p.rotated(Vector3.UP, -0.3)
			return _column(local, 8, 0, 0.1, 7.65)
		"corran_rig", "far_rig":
			return _rig(id, p)
		"ore_barge", "sunk_pier":
			var bs := Basis(Vector3.UP, 0.7) * Basis(Vector3.RIGHT, deg_to_rad(5.0)) * Basis(Vector3.FORWARD, deg_to_rad(7.0))
			var local := bs.inverse() * (p + Vector3(0, 2.3, 0))
			var gap := _box(local, Vector3(0, 3.7, 0), Vector3(12, 7.4, 52))
			if id == "sunk_pier":
				gap = minf(gap, _box(p, Vector3(-26, 3.5, 14), Vector3(20, 7, 20)))
			return gap
		"coral_reach":
			return _column(p, 17, 18, 10, 0.75)
		"bell_moorings":
			return _box(p, Vector3(0, 0.65, 0), Vector3(48, 1.3, 37))
		"pims_hill":
			# TideSiteLooks.bed: bound positive noise by +25% and omit edge falloff.
			var distance := Vector2(p.x - 29.5, p.z - 3.0).length()
			var hill := 6.6 * 1.25 * smoothstep(0.0, 1.0, 1.0 - distance / 15.5) - 0.5
			return minf(p.y - maxf(0.63, hill), _column(p, 3, 25, 10, 0.75))
		"ferry_dock":
			var local := p.rotated(Vector3.UP, -0.3)
			return _box(local, Vector3(-4.5, 2.56, -2.5), Vector3(7.4, 5.12, 5.6))
		"kelp_shallows":
			return minf(_box(p, Vector3(-22, 1.55, 7.5), Vector3(8, 3.1, 5)),
					_box(p, Vector3(25, 1.55, -25), Vector3(8, 3.1, 5)))
		"tern_rocks":
			return _column(p, -25, 4, 7.5, 0.14 + 4.6 * 1.2)
		"thaw_springs", "derrick_nine", "snowcat_depot":
			var gap := INF
			for k: int in 4:
				var a := PI * (k + 0.5) * 0.5
				gap = minf(gap, _column(p, 11 * cos(a), 11 * sin(a), 0.15, 3.8))
			return gap
		"lantern_lake":
			return _column(p, 9.5, -13, 1.5, 14.93)
		"melt_works":
			# RimeBases._melt, tanks and catwalk.
			return _box(p, Vector3(0, 4.9, -21), Vector3(17, 9.8, 5))
		"the_borehole":
			return _box((p - Vector3(-17, 2.42, -6)).rotated(Vector3.UP, -1.0), Vector3.ZERO, Vector3(7.6, 4.84, 5.6))
		"glasshouse_ridge":
			return _box(p, Vector3(3, 2.1125, -20), Vector3(14.6, 4.225, 6.4))
		"relay_ridge":
			return _box((p - Vector3(16, 1.82, 8)).rotated(Vector3.UP, 1.3), Vector3.ZERO, Vector3(7.1, 3.64, 4.2))
		"cold_store":
			# RimeMoreBases._coldstore, including snow on the pitched roof.
			return _box(p, Vector3(-1, 3.6, -22.5), Vector3(24.5, 7.2, 7.9))
		"mess_hall":
			return _box(p, Vector3(0, 4.05, -21.5), Vector3(18.2, 8.1, 9.8))
		"ice_road":
			# RimeMoreBases._halt, the pump canopy and its sign.
			return _box(p, Vector3(-1, 5.4, -16.2), Vector3(11.68, 2, 5.68))
		"north_shaft":
			return _box(p, Vector3(-12.5, 1.7, -22.8), Vector3(6.2, 3.4, 5.2))
		"ferry_cut":
			return _column(p, 26.6, 3.5, 0.12, 8.3)
		"weather_hut":
			return _box(p, Vector3(-18.5, 3.5625, 6), Vector3(5.7, 7.125, 5.8))
		"pipe_bend":
			return minf(_box(p, Vector3(-8, 3.13, -35), Vector3(1.6, 1.6, 11.6)),
					_box(p, Vector3(14.5, 3.13, -21), Vector3(28.6, 1.6, 1.6)))
	# New camera plans need a corresponding obstacle here.
	return -INF


func _sweep(s: CampaignStage, id: String, look: Dictionary) -> void:
	var where := s.purpose.built_landmark(s.hub)
	assert_false(where.is_empty(), id)
	if where.is_empty():
		return
	var p := s.sm.prefab(s.hub)
	var inv := p.global_transform.affine_inverse()
	var snow := p.content.get_child(0) as RimeHubSite
	if s.sm.planet_id == "rime":
		assert_not_null(snow, id)
	var probe := Probe.new()
	s.add_child(probe)
	var up: Vector3 = where["up"]
	var side := p.global_transform.basis.x
	# The seven bearings include a 25-degree offset, filling the intervening
	# five-degree headings on each ring. Sample the narrow rig braces at 1 degree.
	var slices := 180 if id in ["corran_rig", "far_rig"] else 36
	for k: int in slices:
		s.world.patch.global_position = (where["pos"] as Vector3) + side.rotated(up, TAU * k / slices) * 3.0
		probe.over = false
		probe.start(s.purpose, where, look)
	assert_eq(probe.eyes.size(), slices * WakeView.BEARINGS.size() * WakeView.LIFTS.size(), id)
	if probe.eyes.is_empty():
		return
	var gap := INF
	var closest := Vector3.ZERO
	for eye: Vector3 in probe.eyes:
		var pos := inv * eye
		var d := _footprint(id, pos)
		if snow != null and Vector2(pos.x, pos.z).length() < snow.radius:
			d = minf(d, pos.y - snow.ground_y(pos.x, pos.z))
		if d < gap:
			gap = d
			closest = pos
	print("[wake] %s: %.3f m from the checked footprint or ground at %s" % [id, gap, closest])
	assert_gt(gap, 0.05, "%s eye at %s, %.3f m clear" % [id, closest, gap])


func _world(planet: String, expected: int) -> void:
	var views := 0
	for e: Dictionary in HubPlan.entries(planet):
		var i := int(e["site"])
		if HubPlan.is_home(planet, i):
			continue
		var id := str(e["id"])
		var plan := WakeMoment.plan_of(planet, i)
		assert_true(plan.get("look") is Dictionary, id)
		if not plan.get("look") is Dictionary:
			continue
		var s := CampaignStage.new()
		add_child(s)
		await s.setup(planet, i, 2)
		_sweep(s, id, plan["look"])
		s.free()
		views += 1
	assert_eq(views, expected, planet)


func test_ochre() -> void:
	await _world("ochre", 7)


func test_tidewell() -> void:
	await _world("tidewell", 11)


func test_rime() -> void:
	await _world("rime", 15)


func test_anvil_wakes_leave_the_view_with_lumi() -> void:
	var spoken := 0
	for e: Dictionary in HubPlan.entries("anvil"):
		var i := int(e["site"])
		if HubPlan.is_home("anvil", i):
			continue
		var plan := WakeMoment.plan_of("anvil", i)
		# WakeMoment also supplies a default view for sound or acts.
		assert_true(plan.has("chat"), str(e["id"]))
		assert_false(plan.has("look") or plan.has("sound"), str(e["id"]))
		assert_true((plan.get("acts", []) as Array).is_empty(), str(e["id"]))
		spoken += 1
	assert_eq(spoken, 19)
