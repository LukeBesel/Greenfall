extends "res://tests/support/rime_pieces.gd"
## What the jobs at Rime's bases are built of, piece by piece and without a base (planet/planets/rime/jobs/
## *_props.gd): balloons, baths, fishing, memos, scales, sledges, the snowcat and the soup. Each piece stands
## where it should, has only finite numbers, stays light and is gone once it is freed. The jobs themselves:
## the test_rime_job_*.gd files.

const Balloons := preload("res://planet/planets/rime/jobs/balloons_props.gd")
const Baths := preload("res://planet/planets/rime/jobs/baths_props.gd")
const Fishing := preload("res://planet/planets/rime/jobs/fishing_props.gd")
const Memos := preload("res://planet/planets/rime/jobs/memos_props.gd")
const Scales := preload("res://planet/planets/rime/jobs/scales_props.gd")
const Sledges := preload("res://planet/planets/rime/jobs/sledges_props.gd")
const Lead := preload("res://planet/planets/rime/jobs/sledges_lead.gd")
const Snowcat := preload("res://planet/planets/rime/jobs/snowcat_props.gd")
const Soup := preload("res://planet/planets/rime/jobs/soup_props.gd")


static func _of(parts: Dictionary) -> Node3D:
	return parts["root"]


static func _under_one(parts: Array) -> Node3D:
	var root := Node3D.new()
	for p: Node in parts:
		root.add_child(p)
	return root


## Lettering has no shape of its own to look at: it says what it should, from a place that is one.
func _reads(l: Label3D, text: String) -> void:
	assert_eq(l.text, text)
	assert_true(l.transform.is_finite(), "'%s' has a place" % text)
	assert_between(l.pixel_size, 0.0002, 0.05, "'%s': metres a pixel" % text)
	l.free()


# --- the weather balloons ---------------------------------------------------------------------------

func test_the_weather_balloons() -> void:
	for kind: String in Balloons.SKINS:
		for fill: float in [0.0, 0.5, 1.0]:
			_piece("balloon %s %.1f" % [kind, fill], Balloons.skin.bind(kind, fill), HELD, SMALL)
	_piece("ribbon", Balloons.ribbon, HELD, SMALL)
	for lamp: bool in [false, true]:
		_piece("weather box %s" % lamp, Balloons.box.bind(lamp))
	_piece("parachute", Balloons.chute)
	_piece("launch stand", Balloons.stand, -0.7)
	_piece("gas bottle", Balloons.gas.bind(Vector3(-2.2, 1.0, 0.4)), -0.3)
	_piece("balloon table", Balloons.table, -0.3)
	_piece("streamers", Balloons.streamers, -0.7)
	for k: int in 3:
		_piece("snow pole %d" % k, Balloons.pole.bind(k), -0.7)
	_piece("lookout bench", Balloons.bench, -0.5)
	var table: Node3D = autofree(Balloons.table())
	var top: AABB = _reach(table).grow(0.05)
	for k: int in 3:
		var at: Vector3 = Balloons.shelf(k)
		assert_true(at.x > top.position.x and at.x < top.end.x and at.z > top.position.z and at.z < top.end.z, "box %d lies on the table" % k)


# --- the baths --------------------------------------------------------------------------------------

func test_the_baths() -> void:
	var words := PackedStringArray(["Hot", "Cold", "Heat", "Water"])
	for k: int in 3:
		_piece("bath stand %d" % k, Baths.stand.bind(k, 5, 4, k == 0, words), -0.5)
	for hot: bool in [false, true]:
		_piece("tap wheel %s" % hot, Baths.wheel.bind(hot), HELD, SMALL)
		_piece("tap stem %s" % hot, Baths.stem.bind(hot, 8), HELD, SMALL)
		_piece("gauge marker %s" % hot, Baths.marker.bind(hot), HELD, SMALL)
	_piece("gauge column", Baths.column.bind(Color.RED), HELD, SMALL)
	_piece("gauge lens", func() -> Node3D:  # the job itself paints it
		var l: MeshInstance3D = Baths.lens()
		l.material_override = Baths.plain(Color.GREEN, 1.0)
		return l, HELD, SMALL)
	_piece("stream", Baths.stream.bind(Baths.plain(Color.SKY_BLUE)), HELD, SMALL)
	_piece("steam", Baths.steam.bind(14, Vector2(2.0, 1.5)), HELD, SMALL)
	var over: Array[Vector3] = [Vector3(-6, 2.9, 3), Vector3(-1.5, 2.4, 1.2)]
	var to: Array[Vector3] = [Vector3(-1.5, 0.42, 1.2), Vector3(0.85, 0.42, 0.45), Vector3(0.85, 0.42, 0), Vector3(0.85, 0.7, 0)]
	var legs: Array[Vector3] = [Vector3(-4, 2.3, 2.2)]
	_piece("pipe between two baths", func() -> Node3D:
		var root := Node3D.new()
		Baths.draw_pipe(root, Vector3(-6, 0.6, 3), over, to, legs)
		return root, -0.7)
	if AssetLib.has_model("rubber_duck_toy"):
		_piece("duck", Baths.duck.bind(0.5), -0.1)
	assert_true(Baths.board_xf().is_finite())
	for m: int in 8:
		assert_lt(Baths.mark_y(m), Baths.mark_y(m + 1), "mark %d is under the next" % m)


# --- fishing under the ice ---------------------------------------------------------------------------

func test_the_magnet_fishing() -> void:
	var ice := StandardMaterial3D.new()
	for row: Array in [["rod", Fishing.rod], ["line", Fishing.line], ["magnet", Fishing.magnet], ["float", Fishing.bob], ["flame", Fishing.flame], ["shade", Fishing.shade]]:
		_piece(row[0], row[1], HELD, SMALL)
	for k: int in Fishing.TALL.size():
		_piece("lost thing %d" % k, Fishing.thing.bind(k), -0.1)
	_piece("shelf of finds", func() -> Node3D:
		var root := Node3D.new()
		Fishing.shelf(root)
		return root, -0.2)
	var holes: Array[Vector2] = [Vector2(0, 0), Vector2(4, -1), Vector2(2, 5)]
	var lump := SphereMesh.new()
	lump.radial_segments = 10
	lump.rings = 5
	_piece("rims of three holes", func() -> Node3D:
		var root := Node3D.new()
		Fishing.rims(root, holes, 0.0, ice, [lump, lump])
		return root, -0.25)
	_piece("water in a hole", func() -> Node3D:
		var mi := MeshInstance3D.new()
		mi.mesh = Fishing.water()
		mi.material_override = Fishing.water_mat()
		return mi, HELD, SMALL)
	_piece("lid of new ice", func() -> Node3D: return _under_one(Fishing.lid(ice)), -0.02, SMALL)
	for points: bool in [false, true]:
		_piece("marking ribbon %s" % points, Fishing.ribbon.bind(points), -0.2, SMALL)
	_piece("ice lantern", Fishing.lantern.bind(ice), -0.1, SMALL)
	var plain := ShaderMaterial.new()
	plain.shader = Fishing.WATER
	var lit: ShaderMaterial = Fishing.lit_ice(plain)
	assert_ne(lit, plain, "the bases' own ice stays unlit")
	assert_gt(float(lit.get_shader_parameter("glow")), 0.0)
	assert_null(plain.get_shader_parameter("glow"))


# --- the memos --------------------------------------------------------------------------------------

func test_the_dishes_and_the_receiver_of_the_memos() -> void:
	for k: int in 3:
		_piece("dish %d" % k, func() -> Node3D: return _of(Memos.dish(k)), -0.5)
	_piece("receiver", func() -> Node3D: return _of(Memos.receiver()), -0.7)
	for down: float in [0.5, 2.0]:  # its legs reach the snow on a slope
		_piece("sky dish %.1f" % down, func() -> Node3D: return _of(Memos.sky_dish(down)), -down - 0.3)
	for make: Callable in [Memos.dish.bind(1), Memos.receiver, Memos.sky_dish.bind(1.0)]:
		var parts: Dictionary = make.call()
		var root: Node3D = autofree(parts["root"])
		for nm: String in parts:
			assert_not_null(parts[nm], "%s: %s" % [root.name, nm])
			if parts[nm] is Node and nm != "root":
				assert_true(root.is_ancestor_of(parts[nm]), "%s: %s goes when it goes" % [root.name, nm])
	var at: Array[Transform3D] = []
	var path := PackedVector3Array()
	for i: int in 6:
		at.append(Transform3D(Basis(), Vector3(i * 1.5, 0.7, sin(i))))
		path.append(Vector3(i * 1.5, 0.05, sin(i)))
	_piece("lamps along the cable", Memos.lamp_row.bind(at), HELD, SMALL)
	_piece("cable", Memos.cable.bind(path, at), -0.2, SMALL)
	assert_lt(Memos.strip_at(0.0).x, Memos.strip_at(100.0).x, "the hand goes to the right")
	assert_almost_eq(Memos.strip_at(100.0).x - Memos.strip_at(0.0).x, Memos.SCALE_W, 0.001, "over the whole strip")
	var l: Label3D = Memos.words(0.004, Color.ORANGE)
	assert_not_null(l.font, "the machines' lettering")
	_reads(l, "")


# --- the scales -------------------------------------------------------------------------------------

func test_the_great_scales() -> void:
	_piece("scales", Scales.stand.bind([0.1, 0.3, 0.5], [0.2, 0.4]), -0.6)
	for row: Array in [["beam", Scales.beam], ["needle", Scales.needle], ["pan", Scales.pan], ["bell of the scales", Scales.bell], ["tick", Scales.tick.bind(0.26)], ["list", Scales.board.bind(0.0)], ["strip light", Scales.hall_light.bind(21.0)]]:
		_piece(row[0], row[1])
	_piece("rack", Scales.rack.bind(5), -0.6)
	for id: String in ["jars", "tins", "flour", "cheese", "herring"]:
		_piece(id, Scales.good.bind(id), -0.05)
	for k: int in Scales.CRATES.size():
		_piece("crate sledge %d" % k, Scales.sledge.bind(k), -0.05)
		_piece("its lamp %d" % k, Scales.lamp.bind(k), HELD, SMALL)
		var crate: Node3D = autofree(Scales.sledge(k))
		assert_true(_reach(crate).grow(0.03).has_point(Scales.tick_on_crate(k)), "the chalk mark is on crate %d" % k)
	for k: int in 4:
		var box: Vector3 = Scales.board_box(k)
		assert_true(absf(box.x) < Scales.BOARD.x * 0.5 and absf(box.y) < Scales.BOARD.y * 0.5, "line %d is on the slate" % k)
	for row: int in [-1, 0, 3]:
		_reads(Scales.words("Flour, two sacks and a half", row), "Flour, two sacks and a half")


# --- the ice sledges -------------------------------------------------------------------------------

func test_the_ice_sledges() -> void:
	var base: RimeHubSite = autofree(RimeHubSite.new())  # it only lends its lumps, floes and ice
	_piece("winch", Sledges.winch, -0.3)
	_piece("winch drum", Sledges.drum)
	_piece("lever", Sledges.lever, -0.2)
	var flat := func(_p: Vector2) -> float: return 0.0
	var hilly := func(p: Vector2) -> float: return 0.15 * sin(p.x * 0.4)
	assert_almost_eq(Sledges.beam_y(flat), Sledges.BEAM_Y, 0.001)
	for flip: float in [1.0, -1.0]:
		_piece("dock %.0f" % flip, Sledges.dock.bind(flat, flip), -0.4)
		_piece("dock %.0f on uneven snow" % flip, Sledges.dock.bind(hilly, flip), -0.6)
	for on: bool in [false, true]:
		_piece("bay lamp %s" % on, Sledges.bay_lamp.bind(on), HELD, SMALL)
	for k: int in 4:
		_piece("ice sledge %d" % (k + 1), Sledges.sledge.bind(k + 1, base, false, k == 3), -0.1, BIG)
		_piece("ice sledge %d, frozen in" % (k + 1), Sledges.sledge.bind(k + 1, base, true, k == 3), -0.7, BIG)
		var way: PackedVector2Array = Lead.path(k, Lead.ROADS[k])
		assert_gt(way.size(), 10, "the way of sledge %d" % (k + 1))
		_piece("track %d" % (k + 1), Sledges.ribbon.bind([way], func(p: Vector2) -> Vector3: return Vector3(p.x, 0, p.y), 1.2, k % 2 == 0), 0.0, SMALL)
	_piece("drawbar", Sledges.drawbar.bind(1.4), HELD, SMALL)
	_piece("hook", Sledges.hook, HELD, SMALL)
	_piece("cable of the winch", Sledges.cable.bind(40), HELD, SMALL)
	_piece("post and flag", func() -> Node3D:
		var b: KitMesh.Builder = Sledges.builder(950)
		Sledges.post(b, Vector3.ZERO)
		Sledges.flag(b, Vector3(2, 0, 1), 0.6)
		return KitMesh.instance(b, "repaired"), -0.45)
	for r: Vector3 in Lead.RIDGES:
		_piece("ice ridge %.1f" % r.z, func() -> Node3D:
			var b: KitMesh.Builder = Sledges.builder(951)
			var shards: Array = []
			Sledges.ridge(b, shards, base, Vector3.ZERO, r.z, int(r.z * 10.0))
			return _under_one([KitMesh.instance(b, "repaired"), Sledges.ice(shards, base._ice_mat("clear"))]), -2.0)
	var lamp: OmniLight3D = Sledges.dock_light()
	assert_true(lamp.light_energy > 0.0 and lamp.omni_range > 0.0 and not lamp.shadow_enabled, "one plain light over the dock")
	lamp.free()


# --- the snowcat -----------------------------------------------------------------------------------

func test_the_snowcat() -> void:
	_piece("snowcat", Snowcat.body, -0.1, BIG)
	for row: Array in [["its lamps", Snowcat.lamps], ["its blade", Snowcat.blade], ["its comb", Snowcat.comb], ["its lid", Snowcat.lid], ["its pull cord", Snowcat.pull], ["its cell lamp", Snowcat.cell_lamp],
			["its belts", Snowcat.belts], ["warm socket", Snowcat.socket], ["plug", Snowcat.plug], ["cable of the plug", Snowcat.cable]]:
		_piece(row[0], row[1])
	for all: Array in [Snowcat.SNOW_ON_LID, Snowcat.SNOW_ON_ROOF]:
		for i: int in all.size():
			_piece("snow cushion %s" % all[i][1], Snowcat.cushion.bind(all[i][1], i), -0.1, SMALL)
	for side: int in 2:
		_piece("track flag %d" % side, Snowcat.flag.bind(side), -0.7, SMALL)
		_piece("drift %d" % side, Snowcat.drift.bind(side * 5, 8.5, 1.15), -0.2, SMALL)


# --- the soup --------------------------------------------------------------------------------------

func test_the_outdoor_kitchen() -> void:
	for row: Array in [["stove", Soup.stove], ["slate", Soup.board], ["kitchen bench", Soup.bench], ["jar shelf", Soup.shelf.bind(6)], ["note", Soup.note], ["log rack", Soup.log_rack],
			["carrot bed", Soup.bed], ["onion post", Soup.onion_post], ["pump", Soup.pump], ["smokehouse", Soup.smokehouse], ["long table", Soup.table], ["jar", Soup.jar.bind(Color.ORANGE)]]:
		_piece(row[0], row[1], -0.35)
	_piece("bucket", Soup.bucket, -0.05, SMALL, [Soup.fill.bind(0.0), Soup.fill.bind(0.5), Soup.fill.bind(1.0)])
	for row: Array in [["glow of the fire", Soup.shine.bind(Vector2(0.6, 0.4), 1.0, 0.8)], ["broth", Soup.broth], ["ladle", Soup.ladle], ["bed lid", Soup.bed_lid], ["pump handle", Soup.pump_handle],
			["smokehouse door", Soup.smoke_door], ["scratches in the table", Soup.scratches], ["what is laid", Soup.laid], ["bell rope", Soup.bell_rope]]:
		_piece(row[0], row[1])
	for slot: int in Soup.SLOTS.size():
		_piece("chalk tick %d" % slot, Soup.tick.bind(slot), HELD, SMALL)
	for k: int in 3:
		_piece("snow on the table %d" % k, Soup.table_snow.bind(k))
	_reads(Soup.chalk_line("Potatoes", -0.6, 1.2, 0.12, 1.2, 0.02), "Potatoes")


func test_the_places_in_the_kitchen_are_on_its_furniture() -> void:
	var bench: AABB = _reach(autofree(Soup.bench()))
	for id: String in ["carrots", "onions", "water", "potatoes", "herring", "jar"]:
		assert_true(_over(bench, Soup.bench_slot(id)), "%s on the bench" % id)
	var shelf: AABB = _reach(autofree(Soup.shelf(6)))
	for k: int in 6:
		assert_true(_over(shelf, Soup.jar_at(k, 6)), "jar %d on the shelf" % k)
	var table: AABB = _reach(autofree(Soup.table()))
	for k: int in 10:
		assert_true(_over(table, Soup.seat(k)), "bowl %d on the table" % k)


static func _over(box: AABB, p: Vector3) -> bool:
	return p.x > box.position.x and p.x < box.end.x and p.z > box.position.z and p.z < box.end.z and p.y > box.position.y


func test_the_soup_steams_a_little() -> void:
	var loose: int = _loose()
	var nodes: int = get_tree().get_node_count()
	var steam: CPUParticles3D = Soup.steam(12, 0.5, 0.8, Color.WHITE)
	add_child(steam)
	assert_eq(steam.amount, 12)
	assert_not_null(steam.mesh)
	assert_true(steam.local_coords and steam.transform.is_finite(), "it stays over its pot")
	_goes(steam, "steam", loose, nodes)
