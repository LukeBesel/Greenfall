extends GutTest
## The eight decorations made of scrap (art/decor_scrap.gd, data/decor.json): bought, placed, turned, moved,
## saved and loaded; inside their own cells and solid where they are seen; cheap to draw; Lumi walks at them,
## hops at them and stands on the low ones without ending up inside; and he does not climb out of the rocket
## into one. (On the real home base: test_decor_scrap_world.gd.)

const R: float = 1840.0
const DT: float = 1.0 / 60.0
const LOW: Array[String] = ["truck_bench", "dinghy_bed"]  # what he can step up onto


class FakeWorld extends Node3D:
	var field: HexField
	var layout: CityLayout


var _cur: Dictionary
var _flags: Dictionary
var _stats: Dictionary
var _world: Dictionary
var _motion: bool


func before_each() -> void:
	_cur = GameState.currencies.duplicate()
	_flags = GameState.flags.duplicate(true)
	_stats = GameState.stats.duplicate(true)
	_world = GameState.world
	_motion = Settings.reduced_motion


func after_each() -> void:
	GameState.currencies = _cur
	GameState.flags = _flags
	GameState.stats = _stats
	GameState.world = _world
	Settings.reduced_motion = _motion


# --- In the garden -----------------------------------------------------------------------

func _garden() -> FakeWorld:
	GameState.currencies = {}
	GameState.flags = {}
	GameState.stats = {}
	GameState.world = {}
	var kinds: Array = []
	for id: String in Economy.junk_ids:
		kinds.append(Economy.junk_types[id])
	var w := FakeWorld.new()
	w.field = HexField.new(3, 10.0, 4471, null)
	w.field.generate(kinds, Vector2i(4, 6))
	for h: int in w.field.hex_count():
		for pid: int in w.field.hex_pieces[h]:
			w.field.remove_piece(pid)
		w.field.hex_clean[h] = 1
	add_child_autofree(w)
	return w


func _decor(w: FakeWorld) -> Decor:
	var d := Decor.new()
	w.add_child(d)
	d.setup(w)
	return d


func test_each_is_bought_turned_moved_saved_and_loaded() -> void:
	var w: FakeWorld = _garden()
	var d: Decor = _decor(w)
	var found: Array = []
	for t: Dictionary in Collection.defs().slice(0, 4):
		found.append(str(t["id"]))
	var at: Dictionary = {}
	for i: int in DecorScrap.KINDS.size():
		var id: String = DecorScrap.KINDS[i]
		var cell := Vector2i(-11 + (i % 4) * 5, 28 + floori(i / 4.0) * 5)
		var price: float = float(Decor.cost(id)["cubes"])
		GameState.flags["trinkets"] = found if int(Decor.def(id).get("needs_finds", 0)) > 0 else []
		assert_false(d.place(id, cell, 1), "%s: not without the cubes" % id)
		GameState.add_currency("cubes", BigNum.from_float(price))
		assert_true(d.place(id, cell, 1), "%s: bought and placed (%s)" % [id, d.place_block_reason(id, cell, 1)])
		assert_almost_eq(GameState.get_currency("cubes").to_float(), 0.0, 0.01, "%s: for its price" % id)
		assert_ne(d.place_block_reason("path", cell, 0), "", "%s: nothing else goes on its cells" % id)
		assert_eq(str(d.remove(d.item_at(cell)).get("t", "")), id)
		assert_almost_eq(GameState.get_currency("cubes").to_float(), price, 0.01, "%s: picked up, everything back" % id)
		cell += Vector2i(1, 1)
		assert_true(d.place(id, cell, i % 4), "%s: put down elsewhere" % id)
		at[id] = [cell, i % 4]
	assert_eq(GameState.stats["decor_kinds"], float(DecorScrap.KINDS.size()))
	d.persist_save()
	var charm: float = d.charm()
	d.free()
	GameState.world = JSON.parse_string(JSON.stringify(GameState.world))  # as a save file does
	var again: Decor = _decor(w)
	assert_eq(again.nodes.size(), DecorScrap.KINDS.size(), "all of them are there after a load")
	assert_almost_eq(again.charm(), charm, 0.001)
	for id: String in at:
		var i: int = again.item_at(at[id][0])
		assert_eq(str(again.items[i]["t"]) if i >= 0 else "nothing", id, "%s: on its cell after a load" % id)
		if i >= 0:
			assert_eq(int(again.items[i]["r"]), at[id][1], "%s: turned as before" % id)
			assert_true(again.nodes[i].is_in_group("decor_" + id))


func test_prices_are_in_line_with_the_first_ten() -> void:
	var least: float = INF
	var most: float = 0.0
	for t: Dictionary in Decor.types():
		if not str(t["id"]) in DecorScrap.KINDS and str(t["id"]) != "path":
			var worth: float = float(t["charm"]) / float(t["cost"]["cubes"])
			least = minf(least, worth)
			most = maxf(most, worth)
	for id: String in DecorScrap.KINDS:
		var t: Dictionary = Decor.def(id)
		assert_false(t.is_empty(), "the catalogue has %s" % id)
		assert_between(float(t["charm"]) / float(t["cost"]["cubes"]), least, most, "%s: charm for its cubes" % id)


func test_the_full_catalogue_asks_for_every_kind() -> void:
	for a: Dictionary in Achievements.defs():
		if str(a["id"]) == "late_decor_all":
			assert_eq(int(a["cond"]["target"]), Decor.types().size())
			return
	fail_test("no achievement for every kind")


# --- Their shapes ------------------------------------------------------------------------

## Every point of what is drawn, in the decoration's own frame.
func _points(n: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for c: Node in n.find_children("*", "MeshInstance3D", true, false):
		var mi := c as MeshInstance3D
		var xf: Transform3D = mi.transform
		var up: Node = mi.get_parent()
		while up != n:
			xf = (up as Node3D).transform * xf
			up = up.get_parent()
		out.append_array(xf * (MeshData.plain(mi.mesh, 0)[Mesh.ARRAY_VERTEX] as PackedVector3Array))
	return out


func test_each_stays_on_its_cells_and_is_solid_where_it_is_seen() -> void:
	for id: String in DecorScrap.KINDS:
		var n: Node3D = DecorProps.build(id)
		autofree(n)
		var size: Array = Decor.def(id)["size"]
		var half := Vector2(float(size[0]), float(size[1])) * 0.5 * Decor.grid()
		var boxes: Array = Decor.solid_boxes(id)
		assert_gt(boxes.size(), 0, "%s is solid" % id)
		var seen := AABB(Vector3(0, 0.3, 0), Vector3.ZERO)
		var off_cells: float = -INF
		var bare: float = -INF  # how far something at Lumi's height sticks out of what is solid
		for p: Vector3 in _points(n):
			seen = seen.expand(p)
			off_cells = maxf(off_cells, maxf(absf(p.x) - half.x, absf(p.z) - half.y))
			if p.y < 0.25 or p.y > 1.2:
				continue
			var out: float = INF
			for b: Array in boxes:
				var l: Vector3 = (b[0] as Transform3D).affine_inverse() * p
				out = minf(out, maxf(absf(l.x) - b[1].x * 0.5, absf(l.z) - b[1].z * 0.5))
			bare = maxf(bare, out)
		assert_lte(off_cells, 0.0, "%s stays on its own cells" % id)
		assert_gt(seen.position.y, -0.01, "%s does not reach into the ground" % id)
		assert_lt(bare, 0.1, "%s: nothing beside Lumi that he could stand in" % id)
		var solid := AABB((boxes[0][0] as Transform3D).origin, Vector3.ZERO)
		for b: Array in boxes:
			solid = solid.merge((b[0] as Transform3D) * AABB(-(b[1] as Vector3) * 0.5, b[1]))
		for i: int in [0, 2]:
			assert_gt(solid.position[i], seen.position[i] - 0.05, "%s: no wall where nothing is seen" % id)
			assert_lt(solid.end[i], seen.end[i] + 0.05, "%s: no wall where nothing is seen" % id)
		assert_lt(solid.end.y, seen.end.y + 0.05)


## (The headless renderer keeps no instance data: ask how wide one plant is when it is as tall as in the boat.)
func test_the_boats_flowers_are_single_plants_that_fit_in_it() -> void:
	var n: Node3D = DecorProps.build("dinghy_bed")
	autofree(n)
	var beds: Array[Node] = n.find_children("*", "MultiMeshInstance3D", true, false)
	assert_eq(beds.size(), 2, "two kinds of flowers")
	for c: Node in beds:
		var mm: MultiMesh = (c as MultiMeshInstance3D).multimesh
		var size: Vector3 = mm.mesh.get_aabb().size
		assert_eq(mm.instance_count, 5)
		assert_lt(maxf(size.x, size.z) / size.y * 0.31, 0.5, "not a clump that hangs over its sides")


func test_cheap_to_draw_and_shared() -> void:
	for id: String in DecorScrap.KINDS:
		var n: Node3D = DecorProps.build(id)
		var twin: Node3D = DecorProps.build(id)
		autofree(n)
		autofree(twin)
		var a: Array[Node] = n.find_children("*", "MeshInstance3D", true, false)
		var b: Array[Node] = twin.find_children("*", "MeshInstance3D", true, false)
		var tris: int = 0
		for i: int in a.size():
			assert_eq((a[i] as MeshInstance3D).mesh, (b[i] as MeshInstance3D).mesh, "%s: a second one shares its meshes" % id)
			assert_eq((a[i] as MeshInstance3D).material_override, (b[i] as MeshInstance3D).material_override)
			tris += AutoLod.triangles(MeshData.plain((a[i] as MeshInstance3D).mesh, 0))
		assert_lte(a.size(), 7, "%s: few draws" % id)
		assert_between(tris, 500, 9000, "%s: triangles" % id)
		for l: Node in n.find_children("*", "Light3D", true, false):
			assert_false((l as Light3D).shadow_enabled, "%s: its light casts no shadow" % id)


func test_the_spoons_hang_still_with_reduced_motion() -> void:
	var n: Node3D = DecorProps.build("spoon_chime")
	add_child_autofree(n)
	var cam := Camera3D.new()
	add_child_autofree(cam)
	cam.position = Vector3(0, 1.5, 4)
	cam.make_current()
	var swing: Node3D = n.find_child("Swing1", true, false)
	assert_not_null(swing)
	Settings.reduced_motion = false
	swing.call("_process", 0.4)
	assert_ne(swing.rotation, Vector3.ZERO, "they sway")
	Settings.reduced_motion = true
	swing.call("_process", 0.4)
	assert_eq(swing.rotation, Vector3.ZERO, "and hang still")


# --- Lumi beside them and on them ---------------------------------------------------------

func _lumi() -> Patch:
	var lumi := Patch.new()
	lumi.input = FeelProbe.FeelInput.new()
	lumi.enable_sphere(SphereSurface.new(R), null)
	add_child_autofree(lumi)
	lumi.set_physics_process(false)  # the test moves him, step by step
	return lumi


## How far a drawn point is inside his body (a 0.5 m round column from 0.25 to 1.2 m over his foot).
func _inside(lumi: Patch, pts: Array[Vector3]) -> float:
	var foot: Vector3 = lumi.global_position - Vector3(0, R + lumi.sphere_motor.ride_height, 0)
	var deep: float = 0.0
	for p: Vector3 in pts:
		if p.y > foot.y + 0.3 and p.y < foot.y + 1.15:
			deep = maxf(deep, Patch.BODY_R - Vector2(p.x - foot.x, p.z - foot.z).length())
	return deep


func test_lumi_walks_and_hops_at_each_and_stands_on_the_low_ones() -> void:
	var lumi: Patch = _lumi()
	var m: SphereMotor = lumi.sphere_motor
	for id: String in DecorScrap.KINDS:
		var n: Node3D = DecorProps.build(id)
		add_child(n)
		n.global_position = Vector3(0, R, 0)
		var known: Dictionary = {}
		for p: Vector3 in _points(n):
			known[Vector3i((p * 25.0).round())] = p
		var pts: Array[Vector3] = []
		pts.assign(known.values())
		await wait_physics_frames(3)
		for way: Vector3 in [Vector3.BACK, Vector3.FORWARD, Vector3.RIGHT, Vector3.LEFT]:
			for hop: bool in [false, true]:
				var tag: String = "%s from %s%s" % [id, str(way), ", hopping" if hop else ""]
				lumi.place_on_sphere(Vector3(0, R, 0) + way * 2.5, -way)
				var deep: float = 0.0
				var high: float = 0.0
				for i: int in 150:
					var to: Vector3 = Vector3(0, R, 0) - lumi.global_position  # always at its middle, slower when near it
					m.step(lumi, (Vector3(to.x, 0, to.z) * 1.2).limit_length(1.0), DT, false, hop and i == 18)
					high = maxf(high, lumi.sphere.altitude(lumi.global_position) - m.ride_height)
					if i % 5 == 0:
						deep = maxf(deep, _inside(lumi, pts))
				for i: int in 60:
					m.step(lumi, Vector3.ZERO, DT)
				deep = maxf(deep, _inside(lumi, pts))
				assert_lt(deep, 0.13, "%s: not inside it" % tag)
				var at: Vector3 = lumi.global_position
				var least: float = INF
				var most: float = -INF
				for i: int in 60:
					m.step(lumi, Vector3.ZERO, DT)
					least = minf(least, lumi.sphere.altitude(lumi.global_position))
					most = maxf(most, lumi.sphere.altitude(lumi.global_position))
				assert_lt(most - least, 0.02, "%s: he stands still, no bouncing" % tag)
				assert_lt(lumi.global_position.distance_to(at), 0.05, "%s: and does not slide off" % tag)
				if not id in LOW:
					assert_lt(most - m.ride_height, 0.05, "%s: he stands beside it, on the ground" % tag)
					if not hop:
						assert_lt(high, 0.1, "%s: and was not lifted" % tag)
				elif id == "truck_bench" and way == Vector3.FORWARD and not hop:
					assert_lt(high, 0.1, "%s: the door stops him, it does not lift him" % tag)
				elif way == Vector3.BACK and not hop:
					assert_between(most - m.ride_height, 0.38, 0.5, "%s: he stands on it" % tag)
				for i: int in 90:
					m.step(lumi, way, DT)
				var gone: Vector3 = lumi.global_position - Vector3(0, R, 0)
				assert_gt(gone.dot(way), 2.0, "%s: he walks away again" % tag)
		n.free()
		await wait_physics_frames(1)


## The Bench of the first ten had nothing solid in its back: he walked up through it from behind.
func test_the_first_bench_stops_him_from_behind_and_is_still_a_seat() -> void:
	var lumi: Patch = _lumi()
	var m: SphereMotor = lumi.sphere_motor
	var n: Node3D = DecorProps.build("bench")
	add_child_autofree(n)
	n.global_position = Vector3(0, R, 0)
	await wait_physics_frames(3)
	for way: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		lumi.place_on_sphere(Vector3(0, R, 0) + way * 2.5, -way)
		for i: int in 180:
			var to: Vector3 = Vector3(0, R, 0) - lumi.global_position
			m.step(lumi, (Vector3(to.x, 0, to.z) * 1.2).limit_length(1.0), DT)
		var high: float = lumi.sphere.altitude(lumi.global_position) - m.ride_height
		if way == Vector3.FORWARD:
			assert_lt(lumi.global_position.z, -0.7, "he stops behind its back")
			assert_lt(high, 0.1, "on the ground")
		else:
			assert_between(high, 0.38, 0.5, "from the front he steps up on it, as before")
	assert_eq(Decor.solid_boxes("bench").size(), 1, "the robots' way round it is what it was")


## By day the old Garden Lamp and the new lantern are faint, as the yard's own lamps.
func test_the_lamps_are_bright_at_night_only() -> void:
	var was: Vector3 = YardArt._to_sun
	for id: String in ["lamp", "drum_lantern"]:
		var n: Node3D = DecorProps.build(id)
		add_child_autofree(n)
		var l := n.find_child("Light", true, false) as Light3D
		YardArt.drive_night_lights(get_tree(), Vector3.UP)
		var noon: float = l.light_energy
		YardArt.drive_night_lights(get_tree(), Vector3.DOWN)
		assert_gt(l.light_energy, 0.5, "%s: lit at night" % id)
		assert_lt(noon, l.light_energy * 0.2, "%s: hardly by day" % id)
	YardArt._to_sun = was


# --- Out of the rocket --------------------------------------------------------------------

## A base with nothing on it but a decoration where Lumi climbs out (as test_hunt_travel_step_out).
func test_lumi_does_not_climb_out_of_the_rocket_into_one() -> void:
	Settings.reduced_motion = true  # his body is on the ground at once: no show
	for id: String in DecorScrap.KINDS:
		var place := Node3D.new()
		add_child(place)
		var hop := HubHop.new()
		var lumi := Patch.new()
		var cam := SphereCam.new()
		var sm := SiteManager.new()
		for n: Node in [hop, lumi, cam]:
			place.add_child(n)
		lumi.set_physics_process(false)
		lumi.enable_sphere(cam.surface, cam)
		var grid := SphereGrid.new()
		grid.radius_m = cam.surface.radius
		var terrain := SphereTerrain.new(grid)
		terrain.macro_amp = 0.0
		terrain.detail_amp = 0.0
		var up := Vector3(0.38, 0.44, -0.81).normalized()
		sm.sites.append({"transform": Transform3D(SphereGrid.frame(up), terrain.ground(up))})
		var pad: Transform3D = sm.pad_xf(0)
		var thing: Node3D = DecorProps.build(id)
		place.add_child(thing)
		thing.global_transform = Transform3D(pad.basis.orthonormalized(), terrain.ground((pad * HubHop.STEP_OFF).normalized()))
		await wait_physics_frames(3)
		hop.flying = true
		hop._board(pad, lumi, cam)
		hop.cancel_departure(sm, lumi, cam, terrain, 0)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = lumi._shape.shape
		q.transform = lumi._shape.global_transform
		q.collision_mask = PhysLayers.SOLID
		q.exclude = [lumi.get_rid()]
		assert_true(lumi.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty(), "%s: he is not inside it" % id)
		var at: Vector3 = pad.affine_inverse() * lumi.global_position
		assert_lt(Vector2(at.x, at.z).length(), 6.5, "%s: he is at the rocket" % id)
		place.free()
		sm.free()
		await wait_physics_frames(1)
