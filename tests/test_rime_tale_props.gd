extends "res://tests/support/rime_pieces.gd"
## Everything Rime's four tales are built of, piece by piece and without a planet (planet/planets/rime/tales/
## *_props.gd): the ice hall, the lake, the long night and the tracks. Each piece stands on the ice, has only
## finite numbers, stays light and is gone once it is freed. The tales themselves: test_rime_hall.gd,
## test_rime_lake.gd, test_rime_night.gd and test_rime_tracks.gd.

const Hall := preload("res://planet/planets/rime/tales/hall_props.gd")
const Lake := preload("res://planet/planets/rime/tales/lake_props.gd")
const Night := preload("res://planet/planets/rime/tales/night_props.gd")
const Tracks := preload("res://planet/planets/rime/tales/tracks_props.gd")

const HALL_MOST: int = 160000   # the whole hall with its five lamps: the one big building of the tale
const EDGE: float = 20.0        # metres from the middle of a field to its edge
const NEAREST: float = EDGE - 2.5  # what lies round a field comes no nearer than this


# --- the hall of ice --------------------------------------------------------------------------------

func test_what_the_hall_is_built_with() -> void:
	for kind: String in ["block", "long", "key"]:
		_piece("block " + kind, Hall.block.bind(kind), -0.1)
		for filled: bool in [false, true]:
			_piece("mark %s %s" % [kind, filled], Hall.mark.bind(kind, filled), -0.1)
	_piece("stake", Hall.stake, -0.1)
	_piece("rough ice", Hall.rough.bind(Vector2(2.4, 2.4)), -0.05, SMALL)
	for filled: bool in [false, true]:
		_piece("melt hole %s" % filled, Hall.hole.bind(filled), -0.1, SMALL)
		_piece("lamp %s" % filled, Hall.lamp.bind(filled), -0.1)
	_piece("kerb", Hall.kerb.bind(Vector2(8.4, 7.2)), -0.2)
	_piece("bell", Hall.bell, -0.1, THING, [func(n: Node3D) -> void: (n.get_node("Swing") as Node3D).rotation.x = 0.6])
	_piece("sign", Hall.sign_board, -0.5)
	_piece("supper table", Hall.table, -0.1)


func test_the_hall_at_every_stage() -> void:
	for stage: int in Hall.STAGES + 1:
		# What one stage adds may hang high up, over what was built before it.
		_piece("course %d" % stage, Hall.course.bind(stage), HELD, BIG)
	var light: Array[Callable] = [Hall.set_hall_light.bind(0.0), Hall.set_hall_light.bind(0.5), Hall.set_lamp_light.bind(4, 1.0), Hall.set_hall_light.bind(1.0)]
	for stage: int in [0, 1, 4, 7, Hall.STAGES]:
		_piece("hall %d" % stage, Hall.hall.bind(stage), -0.2, HALL_MOST, light)


func test_the_hall_glows_by_as_much_as_its_lamps() -> void:
	var hall: Node3D = autofree(Hall.hall(Hall.STAGES))
	var door: OmniLight3D = hall.get_node("DoorLight")
	assert_eq(Hall.lamp_spots().size(), 5)
	Hall.set_hall_light(hall, 0.0)
	assert_false(door.visible, "a dark hall lets nothing out at its door")
	Hall.set_lamp_light(hall, 2, 1.0)
	var one: float = door.light_energy
	assert_true(door.visible and one > 0.0, "one lamp is seen from outside")
	Hall.set_hall_light(hall, 7.0)
	assert_almost_eq(door.light_energy, one * 5.0, 0.001, "five lamps shine five times as bright, and no brighter")


# --- the lake --------------------------------------------------------------------------------------

func test_what_stands_on_the_lake() -> void:
	_piece("skate rack", Lake.skate_rack, -0.6)
	_piece("skates", Lake.skates, HELD)
	for on: bool in [false, true]:
		_piece("pole %s" % on, Lake.pole.bind(on), -0.6)
		_piece("ice hole %s" % on, Lake.hole.bind(on), -0.6)
	_piece("lake bench", Lake.bench, -0.6)
	for size: float in [0.6, 1.6, 2.8]:
		_piece("snow heap %.1f" % size, Lake.heap.bind(size), -0.6)
	var line := PackedVector2Array([Vector2(6, -2), Vector2(9, -1), Vector2(12, 1.5), Vector2(13, 4)])
	_piece("pressure ridge", Lake.ridge.bind(line), -1.0)
	var ridge: Node3D = autofree(Lake.ridge(line))
	assert_lt(_reach(ridge).end.y, 1.0, "a ridge never hides what is behind it")


func test_what_lies_flat_on_the_lake() -> void:
	var way := PackedVector2Array([Vector2(-6, 0), Vector2(-2, 1.5), Vector2(3, 1), Vector2(7, -3)])
	_piece("ferrymen's line", Lake.line_mesh.bind(way, 0.4), 0.0, SMALL, [
		Lake.set_line.bind(PackedByteArray([0, 0, 0]), 1.0), Lake.set_line.bind(PackedByteArray([1, 0, 0]), 0.5),
		Lake.set_line.bind(PackedByteArray([1, 1, 1]), 1.0), Lake.set_line.bind(PackedByteArray(), 0.0)] as Array[Callable])
	_piece("skate trace", Lake.trace.bind(way), 0.0, SMALL, [Lake.set_trace.bind(way.slice(0, 2)), Lake.set_trace.bind(PackedVector2Array())] as Array[Callable])
	_piece("black and white ice", Lake.patches.bind([[Vector2(-9, -1), 4.0, "black"], [Vector2(-8, 6), 3.2, "white"]], EDGE), 0.0, SMALL)
	_piece("channel", Lake.channel.bind(way, 3.0), 0.0, SMALL, [Lake.set_channel.bind(0.0), Lake.set_channel.bind(0.6, 4.0), Lake.set_channel.bind(1.0)] as Array[Callable])
	assert_almost_eq(Lake.length_of(PackedVector2Array([Vector2.ZERO, Vector2(3, 4), Vector2(3, 6)])), 7.0, 0.001)
	assert_eq(Lake.length_of(PackedVector2Array()), 0.0, "no way at all is no metres long")


# --- the long night -------------------------------------------------------------------------------

func test_what_leads_the_light_through_the_long_night() -> void:
	var lamp: Array[Callable] = [Night.set_lantern.bind(0.0), Night.set_lantern.bind(0.5), Night.set_lantern.bind(1.0)]
	for lit: bool in [false, true]:
		_piece("lantern %s" % lit, Night.lantern.bind(lit), -0.1, THING, lamp)
	_piece("turntable", Night.turntable, -0.1)
	var shine: Array[Callable] = []
	for kind: String in Night.TINT:
		shine.append(Night.set_lit.bind(kind, 1.0))
		shine.append(Night.set_lit.bind(kind, 0.0))
		_piece("beam " + kind, Night.beam.bind(kind, 6.0), HELD, SMALL, [Night.set_beam.bind(0.0), Night.set_beam.bind(12.5, 0.4), Night.set_beam.bind(3.0, 0.0)] as Array[Callable])
	_piece("lens", Night.lens, -0.1, THING, shine)
	_piece("splitter", Night.splitter, -0.1, THING, shine)
	shine.append_array([Night.set_melt.bind(0.5), Night.set_melt.bind(1.0)])
	_piece("block across the way", Night.wall, -0.3, THING, shine)


func test_what_the_light_wakes_in_the_long_night() -> void:
	for want: String in ["green", "violet", "white"]:
		_piece("bed " + want, Night.bed.bind(want), -0.15, THING, [Night.set_bed.bind(0.0), Night.set_bed.bind(0.5), Night.set_bed.bind(1.0)] as Array[Callable])
	var house: Array[Callable] = [Night.set_glasshouse.bind(1.0), Night.set_glasshouse.bind(0.4), Night.set_glasshouse.bind(0.0)]
	for lit: float in [0.0, 1.0]:
		_piece("glasshouse %.0f" % lit, Night.glasshouse.bind(lit), -0.3, BIG, house)


# --- the tracks -----------------------------------------------------------------------------------

func test_the_prints_and_the_snow_they_are_in() -> void:
	var steps: Array = []
	for i: int in 24:
		var sole: String = Tracks.SOLES[i % Tracks.SOLES.size()]
		if i > 12 and sole != "paw":
			sole += "_drag"
		steps.append([Vector3(i * 0.4, sin(i * 0.3), 0.1 * i), i % 2 == 0, sole, (i % 5) / 4.0, 1.0 + 0.1 * (i % 3)])
	_piece("prints", Tracks.prints.bind(steps), HELD, BIG, [Tracks.set_glow.bind(0, 23, 1.0), Tracks.set_glow.bind(-3, 99, 0.0), Tracks.set_over.bind(4, 1.0), Tracks.set_over.bind(99, 1.0)] as Array[Callable])
	var way := PackedVector2Array([Vector2(-6, 0), Vector2(-2, 1.5), Vector2(3, 1), Vector2(7, -3)])
	_piece("sledge runners", Tracks.runners.bind(way), -0.05, SMALL)
	_piece("stick holes", Tracks.stick_holes.bind(way), HELD, SMALL)
	var mask := ImageTexture.create_from_image(Image.create_empty(16, 16, false, Image.FORMAT_L8))
	_piece("loose snow", Tracks.powder.bind(EDGE), HELD, THING, [Tracks.set_powder.bind(mask)] as Array[Callable])
	assert_not_null((Tracks.snow() as ShaderMaterial).shader, "the packed snow of a field")
	for empty: Node3D in [Tracks.runners(PackedVector2Array()), Tracks.prints([])]:
		assert_eq(empty.get_child_count(), 0, "%s: nobody was here" % empty.name)
		empty.free()


func test_a_breath_of_snow_blows_once_and_goes() -> void:
	var loose: int = _loose()
	var nodes: int = get_tree().get_node_count()
	var puff: CPUParticles3D = Tracks.puff()
	add_child(puff)
	assert_true(puff.one_shot and puff.emitting, "it blows once")
	assert_true(puff.finished.is_connected(puff.queue_free), "and goes by itself")
	assert_not_null(puff.mesh)
	assert_lte(puff.amount, 60, "flakes")
	_goes(puff, "puff", loose, nodes)


func test_what_stands_along_the_tracks() -> void:
	for kind: String in Tracks.SOLES:
		_piece("boots " + kind, Tracks.boots.bind(kind), -0.2)
		_piece("boots %s in the rack" % kind, Tracks.boots.bind(kind, false), -0.2)
	_piece("boot rack", Tracks.boot_rack, -0.3, THING, [Tracks.set_tag.bind(0, "Ada"), Tracks.set_tag.bind(2, "")] as Array[Callable])
	assert_eq(Tracks.rack_slots().size(), 3, "a place for each pair")
	for up: bool in [false, true]:
		_piece("flag pole %s" % up, Tracks.flag_pole.bind(up), -0.5, THING, [Tracks.set_flag.bind(0.0), Tracks.set_flag.bind(0.5), Tracks.set_flag.bind(2.0)] as Array[Callable])
		_piece("snow shelter %s" % up, Tracks.shelter.bind(up), -0.6, BIG, [Tracks.set_shelter_light.bind(1.0), Tracks.set_shelter_light.bind(0.0)] as Array[Callable])
		_piece("fiddle case %s" % up, Tracks.fiddle_case.bind(up), -0.05, THING, [Tracks.set_case.bind(0.0), Tracks.set_case.bind(0.5), Tracks.set_case.bind(1.0)] as Array[Callable])
	for kind: String in ["mitten", "lid", "fort", "scarf", "mug", "sled"]:
		_piece("find " + kind, Tracks.finds.bind(kind), -0.3)
	_piece("hut", Tracks.hut, -0.6, BIG)


# --- round the edge of a field ----------------------------------------------------------------------

## Two layouts of each: the middle, where the player works, stays free.
func test_what_lies_round_a_field_leaves_its_middle_free() -> void:
	for sd: int in [3, 7]:
		for row: Array in [["ice crew's things", Hall.dress], ["ferry landing", Lake.dress], ["night camp", Night.dress], ["edge of the tracks", Tracks.dress]]:
			var what: String = "%s %d" % [row[0], sd]
			var make: Callable = (row[1] as Callable).bind(EDGE, sd)
			_piece(what, make, -1.0, BIG)
			var n: Node3D = autofree(make.call())
			assert_gt(_nearest(n), NEAREST, what + ": metres from the middle to the nearest of it")


static func _nearest(root: Node3D) -> float:
	var near: float = INF
	for m: MeshInstance3D in _meshes(root):
		if m.name in LIGHT_PARTS:
			continue
		var at: Transform3D = _in(root, m)
		for i: int in m.mesh.get_surface_count():
			for p: Vector3 in at * (m.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				near = minf(near, Vector2(p.x, p.z).length())
	return near
