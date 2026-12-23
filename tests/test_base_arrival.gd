extends GutTest
## [arrival] What the player sees when the rocket sets a base down (planet/sites/base_character.gd
## frame_heading / arrival_heading, the touchdown in planet/sites/hub_hop.gd): each base's showpiece
## is found, stands off the yard, and the touchdown heading frames it and the landmark with the
## rocket off to one side, never in front of them. The yard's dressing (planet/street_dressing.gd)
## reads its per-base look from data/base_looks.json "yard".

## [hub index, site prefab, base id]: every Verdance base.
const HUBS: Array = [[0, "start_yard", "landing_yard"], [1, "ruin_block", "crane_court"], [2, "ruin_block", "fairground"],
	[3, "ruin_block", "tank_hill"], [4, "ruin_block", "stack_works"], [5, "ruin_block", "bus_depot"], [6, "ruin_block", "lake_light"],
	[7, "ruin_block", "gantry_works"], [8, "ruin_block", "signal_heights"], [9, "ruin_block", "garden_row"]]


func _site(hub: int, prefab: String) -> SitePrefab:
	var root := Node3D.new()
	add_child_autofree(root)
	var p: SitePrefab = PlanetEnvs.build_site(root, {"planet": "verdance", "prefab": prefab, "transform": Transform3D.IDENTITY, "hub_index": hub, "seed": 4471}, 1, 0.0)
	if not p.is_built:
		await p.rebuilt
	return p


func test_heaviest_group_joins_near_boxes() -> void:
	# A crane: two tall legs 6 m apart with a plate stack between them, and a lone kiosk far off.
	var boxes: Array = [
		[Vector3(30, 0, 0), Vector3(1.2, 12.0, 8.0), 0.0], [Vector3(36, 0, 0), Vector3(1.2, 12.0, 8.0), 0.0],
		[Vector3(33, 0, 0), Vector3(2.6, 1.0, 6.0), 0.0],
		[Vector3(-40, 0, 10), Vector3(4.0, 3.0, 4.0), 0.0]]
	var c: Vector3 = BaseCharacter.heaviest_group(boxes)
	assert_almost_eq(c.x, 33.0, 0.5, "the crane group's centre")
	assert_almost_eq(c.z, 0.0, 0.5)
	assert_almost_eq(c.y, 6.0, 0.1, "framed at half the group's height")
	assert_eq(BaseCharacter.heaviest_group([]), Vector3.INF)


func test_frame_heading_turns_to_the_aims_and_keeps_the_rocket_aside() -> void:
	# A flat patch far out on a big sphere: up is +Y, north is -Z.
	var R: float = 20000.0
	var at := Vector3(0, R, 0)
	var rocket: Vector3 = at + Vector3(-4.5, 0, -3.0)
	var north := Vector3(0, 0, -1)
	# Showpiece and landmark both due east, 60 m out.
	var aims: Array = [[at + Vector3(60, 6, -8), 1.2], [at + Vector3(55, 12, 12), 1.0]]
	var f: Vector3 = BaseCharacter.frame_heading(at, rocket, aims, north)
	assert_gt(f.dot(Vector3(1, 0, 0)), 0.8, "faces east, toward them (%s)" % str(f))
	# Aims north behind the rocket's line: the rocket must not stand in front of the showpiece.
	var aims2: Array = [[at + Vector3(-45, 6, -30), 1.2]]
	var f2: Vector3 = BaseCharacter.frame_heading(at, rocket, aims2, north)
	var half_h: float = atan(tan(deg_to_rad(35.0)) * 16.0 / 9.0)
	var focus: Vector3 = at + Vector3.UP * 1.1
	var cam: Vector3 = focus + (-f2 * cos(-0.32) - Vector3.UP * sin(-0.32)) * 6.2
	var look: Vector3 = (focus - cam).normalized()
	var right: Vector3 = look.cross(Vector3.UP).normalized()
	var sp_v: Vector3 = (aims2[0][0] as Vector3) - cam
	var b_sp: float = atan2(sp_v.dot(right), sp_v.dot(look))
	var b_rk: float = atan2((rocket + Vector3.UP * 1.6 - cam).dot(right), (rocket + Vector3.UP * 1.6 - cam).dot(look))
	assert_lt(absf(b_sp), half_h * 0.8, "the showpiece is in the frame")
	assert_gt(absf(b_sp - b_rk), deg_to_rad(12.0), "the rocket is not in front of it (%.0f vs %.0f deg)" % [rad_to_deg(b_sp), rad_to_deg(b_rk)])
	# Nothing to frame: the old heading.
	assert_almost_eq(BaseCharacter.frame_heading(at, rocket, [], north).dot(north), 1.0, 0.001)


# [first-hour] test_yard_looks_are_data was written ahead of its feature (per-base yard paint and
# sign styles in data/base_looks.json + StreetDressing.SIGN_STYLES), which the paused arrival work
# never reached. It comes back with that feature (PR 59 next steps, item 1).


func test_every_base_frames_its_showpiece_on_arrival() -> void:
	for h: Array in HUBS:
		var p: SitePrefab = await _site(int(h[0]), str(h[1]))
		var c: BaseCharacter = BaseCharacter.of_prefab(p)
		assert_not_null(c, "%s has its character layer" % h[2])
		if c == null:
			continue
		var sp: Vector3 = c.showpiece_local()
		assert_ne(sp, Vector3.INF, "%s has a showpiece" % h[2])
		if sp == Vector3.INF:
			continue
		var d: float = Vector2(sp.x, sp.z).length()
		assert_gt(d, BaseCharacter.YARD_R, "%s showpiece off the yard (%.0f m)" % [h[2], d])
		assert_lt(d, c.town_r + 10.0, "%s showpiece on the pad (%.0f m)" % [h[2], d])
		var pts: Dictionary = BaseCharacter.arrival_points(p)
		assert_true(pts.has("landmark"), "%s landmark found" % h[2])
		# The touchdown heading from the rocket pad anchor's step-off spot (site-local = world here).
		var pad: Transform3D = p.anchor_xf("rocket_pad")
		var step: Vector3 = pad * Vector3(4.5, 0, 3.0)
		var R: float = 20000.0
		var lift := Vector3(0, R, 0)
		var aims: Array = [[(pts["showpiece"] as Vector3) + lift, 1.2]]
		if pts.has("landmark"):
			aims.append([(pts["landmark"] as Vector3) + lift, 1.0])
		var f: Vector3 = BaseCharacter.frame_heading(step + lift, pad.origin + lift, aims, Vector3(0, 0, -1))
		var to_sp: Vector3 = ((pts["showpiece"] as Vector3) - step)
		to_sp.y = 0.0
		gut.p("[arrival] %s showpiece at (%.0f, %.0f) h %.1f, %.0f m; landmark %s; heading %.0f deg (0 = north, + east); showpiece %.0f deg off it" % [
			h[2], sp.x, sp.z, sp.y, d, str((pts.get("landmark", Vector3.ZERO) as Vector3).snapped(Vector3.ONE)),
			rad_to_deg(atan2(f.x, -f.z)), rad_to_deg(f.angle_to(to_sp.normalized()))])
		assert_lt(rad_to_deg(f.angle_to(to_sp.normalized())), 55.0, "%s: Lumi faces toward the showpiece" % h[2])


# [h4] At Crane Court the camera stood over the ship and its hull filled the picture.
func test_no_base_opens_on_the_ships_hull() -> void:
	for h: Array in HUBS:
		var p: SitePrefab = await _site(int(h[0]), str(h[1]))
		var pts: Dictionary = BaseCharacter.arrival_points(p)
		var lift := Vector3(0, 20000.0, 0)
		var pad: Transform3D = p.anchor_xf("rocket_pad").translated(lift)
		var aims: Array = [[(pts["showpiece"] as Vector3) + lift, 1.2], [(pts["landmark"] as Vector3) + lift, 1.0]]
		var faces: Array[Vector3] = []
		for off: Vector3 in [HubHop.STEP_OFF, HubHop.STEP_OFF * Vector3(-1, 1, 1)]:
			faces.append(BaseCharacter.frame_heading(pad * off, pad.origin, aims, Vector3(0, 0, -1), 8.6, -0.34))
		var back: float = 8.6 * cos(0.34)
		var side: Vector3 = HubHop.clear_side(pad, faces[0], faces[1], back)
		var face: Vector3 = faces[0] if side == HubHop.STEP_OFF else faces[1]
		var cam: Vector3 = pad * side - face * back
		assert_gt(cam.distance_to(pad.origin), HubHop.VIEW_CLEAR_M, "%s: the camera stands clear of the ship" % h[2])
		assert_eq(side == HubHop.STEP_OFF, h[2] != "crane_court", "%s: the side he climbs out on" % h[2])
