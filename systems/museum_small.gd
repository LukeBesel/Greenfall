class_name MuseumSmall
extends RefCounted
## The small finds in the Museum's cases (systems/museum_hall.gd): the trinkets of data/events.json,
## which have no model anywhere else, the animal photos in their frames, and the records on the wall.
## Everything is a few plain shapes baked into one mesh.

const WHITE := Color("d9d2c4")
const DARK := Color("2b2d30")
const ORANGE := Color("c96a2a")
const BRASS := Color(0.66, 0.53, 0.3)
const STEEL := Color(0.55, 0.57, 0.58)
const WOOD := Color(0.42, 0.29, 0.18)
const GREEN := Color(0.33, 0.42, 0.24)
const RED := Color(0.55, 0.2, 0.15)
const PALE := Color(0.62, 0.74, 0.78)
const PAPER := Color(0.8, 0.76, 0.66)

const MATTE := "v_matte"
const METAL := "v_metal"
const GLOW := "v_glow"

## [shape, size, place, turn, colour, finish]. Shapes: "b" box (x, y, z), "c" cylinder or cone (top
## radius, height, bottom radius), "s" ball (radius, height, -). Sizes in units of about 10 cm; every
## model is fitted to its shelf.
const SHAPES: Dictionary = {
	"brass_compass": [["c", Vector3(1.0, 0.3, 1.0), Vector3(0, 0.15, 0), Vector3.ZERO, BRASS, METAL], ["c", Vector3(0.84, 0.04, 0.84), Vector3(0, 0.31, 0), Vector3.ZERO, WHITE, MATTE],
		["b", Vector3(0.1, 0.03, 1.2), Vector3(0, 0.35, 0), Vector3(0, 35, 0), RED, MATTE], ["c", Vector3(1.0, 0.12, 1.0), Vector3(0, 1.0, -1.05), Vector3(75, 0, 0), BRASS, METAL]],
	"tin_robot": [["b", Vector3(1.0, 1.1, 0.7), Vector3(0, 1.2, 0), Vector3.ZERO, STEEL, METAL], ["b", Vector3(0.7, 0.6, 0.6), Vector3(0, 2.1, 0), Vector3.ZERO, RED, MATTE],
		["b", Vector3(0.34, 0.65, 0.5), Vector3(-0.27, 0.32, 0.05), Vector3.ZERO, DARK, MATTE], ["b", Vector3(0.34, 0.65, 0.5), Vector3(0.27, 0.32, 0.05), Vector3.ZERO, DARK, MATTE],
		["b", Vector3(0.2, 0.9, 0.25), Vector3(-0.65, 1.25, 0), Vector3(0, 0, -10), STEEL, METAL], ["b", Vector3(0.2, 0.9, 0.25), Vector3(0.65, 1.25, 0), Vector3(0, 0, 10), STEEL, METAL],
		["b", Vector3(0.5, 0.16, 0.05), Vector3(0, 2.15, 0.31), Vector3.ZERO, WHITE, MATTE], ["c", Vector3(0.3, 0.1, 0.3), Vector3(0.7, 1.2, -0.45), Vector3(90, 0, 0), BRASS, METAL]],
	"seed_locket": [["s", Vector3(0.7, 0.45, 0), Vector3(0, 0.75, 0), Vector3(80, 0, 0), BRASS, METAL], ["s", Vector3(0.7, 0.4, 0), Vector3(1.1, 0.72, 0.1), Vector3(80, 0, -20), BRASS, METAL],
		["s", Vector3(0.2, 0.34, 0), Vector3(0, 0.75, 0.24), Vector3.ZERO, WOOD, MATTE], ["b", Vector3(2.6, 0.12, 1.2), Vector3(0.5, 0.06, 0), Vector3.ZERO, DARK, MATTE]],
	"snow_globe": [["c", Vector3(0.75, 0.5, 0.95), Vector3(0, 0.25, 0), Vector3.ZERO, WOOD, MATTE], ["s", Vector3(0.95, 1.9, 0), Vector3(0, 1.3, 0), Vector3.ZERO, PALE, METAL],
		["b", Vector3(0.24, 0.7, 0.2), Vector3(-0.2, 1.1, 0.82), Vector3.ZERO, WHITE, MATTE], ["b", Vector3(0.2, 0.45, 0.2), Vector3(0.12, 1.0, 0.86), Vector3.ZERO, ORANGE, MATTE]],
	"crate_stencil": [["b", Vector3(2.2, 1.6, 0.06), Vector3(0, 0.85, 0), Vector3(-14, 0, 0), STEEL, METAL], ["b", Vector3(1.4, 0.18, 0.08), Vector3(0, 1.2, -0.08), Vector3(-14, 0, 0), DARK, MATTE],
		["b", Vector3(1.4, 0.18, 0.08), Vector3(0, 0.8, 0.02), Vector3(-14, 0, 0), DARK, MATTE], ["b", Vector3(0.8, 0.18, 0.08), Vector3(-0.3, 0.42, 0.12), Vector3(-14, 0, 0), ORANGE, MATTE]],
	"golden_bolt": [["c", Vector3(0.32, 1.7, 0.32), Vector3(0, 1.05, 0), Vector3.ZERO, Color(0.8, 0.6, 0.22), METAL], ["c6", Vector3(0.66, 0.4, 0.66), Vector3(0, 0.2, 0), Vector3.ZERO, Color(0.8, 0.6, 0.22), METAL]],
	"glow_shard": [["c4", Vector3(0.05, 1.5, 0.4), Vector3(0, 0.95, 0), Vector3(0, 20, 12), Color(0.95, 0.8, 0.5), GLOW], ["b", Vector3(1.0, 0.2, 0.8), Vector3(0, 0.1, 0), Vector3.ZERO, DARK, MATTE]],
	"rain_jar": [["c", Vector3(0.62, 1.2, 0.62), Vector3(0, 0.6, 0), Vector3.ZERO, PALE, METAL], ["c", Vector3(0.64, 0.24, 0.64), Vector3(0, 1.34, 0), Vector3.ZERO, WOOD, MATTE], ["b", Vector3(0.7, 0.4, 0.04), Vector3(0, 0.6, 0.62), Vector3.ZERO, PAPER, MATTE]],
	"paper_boat": [["c4", Vector3(1.0, 0.6, 0.55), Vector3(0, 0.3, 0), Vector3(0, 45, 0), PAPER, MATTE], ["c4", Vector3(0.02, 1.0, 0.62), Vector3(0, 1.0, 0), Vector3(0, 45, 0), WHITE, MATTE]],
	"lucky_spanner": [["b", Vector3(0.3, 2.0, 0.16), Vector3(0, 1.2, 0), Vector3(0, 0, -12), STEEL, METAL], ["b", Vector3(0.22, 0.6, 0.2), Vector3(-0.05, 2.35, 0), Vector3(0, 0, -12), STEEL, METAL], ["b", Vector3(0.22, 0.6, 0.2), Vector3(0.45, 2.25, 0), Vector3(0, 0, -12), STEEL, METAL],
		["c6", Vector3(0.36, 0.2, 0.36), Vector3(-0.22, 0.25, 0), Vector3(90, 0, 0), STEEL, METAL], ["b", Vector3(1.0, 0.16, 0.7), Vector3(-0.2, 0.0, 0), Vector3.ZERO, DARK, MATTE]],
	"hiccup_tape": [["c", Vector3(0.6, 0.55, 0.6), Vector3(-0.4, 0.6, 0), Vector3(90, 0, 0), PAPER, MATTE], ["b", Vector3(1.9, 0.04, 0.5), Vector3(0.6, 0.05, 0), Vector3.ZERO, PAPER, MATTE], ["b", Vector3(1.4, 0.05, 0.06), Vector3(0.7, 0.07, 0.0), Vector3(0, 8, 0), RED, MATTE]],
	"crumb_bag": [["b", Vector3(1.0, 1.3, 0.6), Vector3(0, 0.65, 0), Vector3.ZERO, Color(0.6, 0.47, 0.32), MATTE], ["b", Vector3(1.05, 0.25, 0.3), Vector3(0, 1.4, 0), Vector3(20, 0, 0), Color(0.54, 0.42, 0.29), MATTE],
		["s", Vector3(0.12, 0.2, 0), Vector3(0.8, 0.1, 0.4), Vector3.ZERO, WOOD, MATTE], ["s", Vector3(0.1, 0.16, 0), Vector3(1.0, 0.08, 0.1), Vector3.ZERO, WOOD, MATTE]],
	"maker_badge": [["c", Vector3(0.8, 0.1, 0.8), Vector3(0, 0.95, 0), Vector3(78, 0, 0), WHITE, METAL], ["c", Vector3(0.6, 0.12, 0.6), Vector3(0, 0.95, 0.03), Vector3(78, 0, 0), ORANGE, MATTE], ["b", Vector3(0.5, 0.9, 0.3), Vector3(0, 0.35, -0.35), Vector3(-20, 0, 0), DARK, MATTE]],
	"signal_crystal": [["c6", Vector3(0.05, 0.6, 0.42), Vector3(0, 1.75, 0), Vector3.ZERO, PALE, GLOW], ["c6", Vector3(0.42, 1.0, 0.34), Vector3(0, 0.95, 0), Vector3.ZERO, PALE, METAL], ["c", Vector3(0.5, 0.45, 0.7), Vector3(0, 0.22, 0), Vector3.ZERO, DARK, MATTE]],
	"streak_medal": [["c", Vector3(0.6, 0.12, 0.6), Vector3(0, 0.62, 0.05), Vector3(82, 0, 0), BRASS, METAL], ["b", Vector3(0.36, 1.1, 0.06), Vector3(-0.2, 1.6, 0), Vector3(0, 0, 14), ORANGE, MATTE], ["b", Vector3(0.36, 1.1, 0.06), Vector3(0.2, 1.6, 0), Vector3(0, 0, -14), WHITE, MATTE]],
	"lumi_lens_cap": [["c", Vector3(0.9, 0.24, 0.9), Vector3(0, 0.9, 0), Vector3(76, 0, 0), DARK, MATTE], ["c", Vector3(0.62, 0.26, 0.62), Vector3(0, 0.92, 0.03), Vector3(76, 0, 0), WHITE, MATTE], ["b", Vector3(0.6, 0.12, 0.5), Vector3(0, 0.06, -0.1), Vector3.ZERO, STEEL, METAL]],
	"lumi_seed_pin": [["b", Vector3(1.3, 1.5, 0.1), Vector3(0, 0.78, -0.1), Vector3(-10, 0, 0), DARK, MATTE], ["b", Vector3(0.08, 0.7, 0.08), Vector3(0, 0.7, 0.04), Vector3(-10, 0, 0), BRASS, METAL],
		["s", Vector3(0.26, 0.14, 0), Vector3(-0.2, 1.1, 0), Vector3(80, 0, 30), GREEN, MATTE], ["s", Vector3(0.26, 0.14, 0), Vector3(0.2, 1.1, 0), Vector3(80, 0, -30), GREEN, MATTE]],
	"lumi_tread_charm": [["c", Vector3(0.24, 0.9, 0.7), Vector3(0, 0.6, 0), Vector3.ZERO, BRASS, METAL], ["s", Vector3(0.16, 0.3, 0), Vector3(0, 0.12, 0), Vector3.ZERO, DARK, METAL], ["b", Vector3(0.12, 0.7, 0.12), Vector3(0, 1.35, 0), Vector3.ZERO, ORANGE, MATTE]],
	"lumi_star_chart": [["b", Vector3(2.0, 1.5, 0.05), Vector3(0, 0.78, 0), Vector3(-16, 0, 0), Color(0.15, 0.2, 0.28), MATTE], ["b", Vector3(0.09, 0.09, 0.06), Vector3(-0.6, 1.1, -0.06), Vector3(-16, 0, 0), WHITE, MATTE],
		["b", Vector3(0.09, 0.09, 0.06), Vector3(0.1, 0.8, 0.02), Vector3(-16, 0, 0), WHITE, MATTE], ["b", Vector3(0.12, 0.12, 0.06), Vector3(0.6, 0.45, 0.12), Vector3(-16, 0, 0), ORANGE, MATTE], ["b", Vector3(1.5, 0.03, 0.055), Vector3(0, 0.78, 0.02), Vector3(-16, 0, -28), PALE, MATTE]],
	"lumi_glow_ribbon": [["c", Vector3(0.45, 0.7, 0.45), Vector3(0, 0.45, 0), Vector3(90, 0, 0), Color(0.95, 0.82, 0.55), GLOW], ["c", Vector3(0.6, 0.1, 0.6), Vector3(0, 0.45, 0.38), Vector3(90, 0, 0), WOOD, MATTE], ["c", Vector3(0.6, 0.1, 0.6), Vector3(0, 0.45, -0.38), Vector3(90, 0, 0), WOOD, MATTE]],
	"contract_pen": [["c", Vector3(0.12, 1.7, 0.12), Vector3(0, 0.95, 0), Vector3(0, 0, -24), DARK, METAL], ["c", Vector3(0.12, 0.3, 0.02), Vector3(-0.41, 0.05, 0), Vector3(0, 0, -24), BRASS, METAL], ["b", Vector3(1.5, 0.2, 0.6), Vector3(0, 0.0, 0), Vector3.ZERO, WOOD, MATTE]],
	"contract_clipboard": [["b", Vector3(1.3, 1.8, 0.08), Vector3(0, 0.92, 0), Vector3(-12, 0, 0), WOOD, MATTE], ["b", Vector3(1.1, 1.45, 0.09), Vector3(0, 0.84, 0.03), Vector3(-12, 0, 0), PAPER, MATTE], ["b", Vector3(0.5, 0.2, 0.16), Vector3(0, 1.72, -0.14), Vector3(-12, 0, 0), STEEL, METAL],
		["b", Vector3(0.7, 0.06, 0.1), Vector3(0.05, 1.2, -0.03), Vector3(-12, 0, 0), GREEN, MATTE], ["b", Vector3(0.7, 0.06, 0.1), Vector3(0.05, 0.9, 0.03), Vector3(-12, 0, 0), GREEN, MATTE], ["b", Vector3(0.7, 0.06, 0.1), Vector3(0.05, 0.6, 0.09), Vector3(-12, 0, 0), GREEN, MATTE]],
	"contract_crown": [["c", Vector3(0.85, 0.5, 0.75), Vector3(0, 0.25, 0), Vector3.ZERO, STEEL, METAL], ["c4", Vector3(0.0, 0.55, 0.22), Vector3(0, 0.75, 0.75), Vector3.ZERO, STEEL, METAL], ["c4", Vector3(0.0, 0.55, 0.22), Vector3(0.71, 0.75, 0.23), Vector3.ZERO, STEEL, METAL],
		["c4", Vector3(0.0, 0.55, 0.22), Vector3(-0.71, 0.75, 0.23), Vector3.ZERO, STEEL, METAL], ["c4", Vector3(0.0, 0.55, 0.22), Vector3(0.44, 0.75, -0.6), Vector3.ZERO, STEEL, METAL], ["c4", Vector3(0.0, 0.55, 0.22), Vector3(-0.44, 0.75, -0.6), Vector3.ZERO, STEEL, METAL], ["c", Vector3(0.87, 0.14, 0.85), Vector3(0, 0.2, 0), Vector3.ZERO, RED, MATTE]],
	"capsule_rubber_frog": [["s", Vector3(0.8, 0.9, 0), Vector3(0, 0.45, 0), Vector3.ZERO, GREEN, MATTE], ["s", Vector3(0.22, 0.4, 0), Vector3(-0.36, 0.9, 0.35), Vector3.ZERO, GREEN, MATTE], ["s", Vector3(0.22, 0.4, 0), Vector3(0.36, 0.9, 0.35), Vector3.ZERO, GREEN, MATTE],
		["s", Vector3(0.1, 0.18, 0), Vector3(-0.36, 0.95, 0.53), Vector3.ZERO, DARK, MATTE], ["s", Vector3(0.1, 0.18, 0), Vector3(0.36, 0.95, 0.53), Vector3.ZERO, DARK, MATTE], ["s", Vector3(0.36, 0.3, 0), Vector3(-0.7, 0.15, 0.3), Vector3.ZERO, GREEN, MATTE], ["s", Vector3(0.36, 0.3, 0), Vector3(0.7, 0.15, 0.3), Vector3.ZERO, GREEN, MATTE]],
	"capsule_tiny_cactus": [["c", Vector3(0.55, 0.7, 0.4), Vector3(0, 0.35, 0), Vector3.ZERO, Color(0.58, 0.33, 0.22), MATTE], ["s", Vector3(0.36, 1.3, 0), Vector3(0, 1.2, 0), Vector3.ZERO, GREEN, MATTE], ["s", Vector3(0.17, 0.6, 0), Vector3(0.42, 1.35, 0), Vector3(0, 0, -20), GREEN, MATTE], ["s", Vector3(0.12, 0.16, 0), Vector3(0, 1.88, 0), Vector3.ZERO, ORANGE, MATTE]],
	"capsule_holo_koi": [["s", Vector3(0.36, 1.6, 0), Vector3(0, 1.1, 0), Vector3(0, 0, 78), Color(0.85, 0.5, 0.3), GLOW], ["c4", Vector3(0.0, 0.7, 0.4), Vector3(0.95, 1.28, 0), Vector3(0, 0, 90), WHITE, GLOW], ["c", Vector3(0.5, 0.3, 0.7), Vector3(0, 0.15, 0), Vector3.ZERO, DARK, METAL], ["b", Vector3(0.05, 0.6, 0.05), Vector3(0, 0.55, 0), Vector3.ZERO, STEEL, METAL]],
	"capsule_moon_rock": [["s6", Vector3(0.9, 1.3, 0), Vector3(0, 0.75, 0), Vector3(12, 30, 8), Color(0.5, 0.49, 0.47), MATTE], ["s6", Vector3(0.5, 0.8, 0), Vector3(0.55, 0.55, 0.25), Vector3(0, 10, 30), Color(0.44, 0.43, 0.42), MATTE], ["c", Vector3(1.0, 0.16, 1.1), Vector3(0, 0.08, 0), Vector3.ZERO, WOOD, MATTE]],
}

## The animal in each photo (fauna/fauna_models.gd) and the fur it is printed with; the rare
## visitors of data/events.json are cousins of the common ones.
const VISITORS: Dictionary = {
	"glowtail_fox": ["fox", Color(1.0, 0.95, 0.85)], "moss_deer": ["deer_stag", Color(0.75, 0.9, 0.65)],
	"lantern_hedgehog": ["mossback_tuck", Color(1.0, 0.8, 0.6)], "prism_heron": ["heron", Color(0.85, 0.95, 1.0)],
	"velvet_hare": ["rabbit", Color(0.8, 0.75, 0.9)],
}
const SKIES: Array[Color] = [Color(0.38, 0.45, 0.48), Color(0.5, 0.44, 0.34), Color(0.35, 0.42, 0.36), Color(0.44, 0.39, 0.37)]
const FLYERS: Array[String] = ["glasswing", "gull"]

## The printed covers of the receiver's records.
const Art := preload("res://ui/album_art.gd")

static var _made: Dictionary = {}
static var _prints: Dictionary = {}  # a sheet of covers -> its material


static func is_photo(id: String) -> bool:
	return id.begins_with("pic_") or id.begins_with("photo_")


## A trinket's own small model.
static func trinket(id: String) -> MuseumHall.Baked:
	if not _made.has(id):
		var own: Node3D = TreasureProps.build(id)  # story/things: the full model, at its own size
		if own.has_meta("made"):
			_made[id] = MuseumHall.bake(own, true)
			own.free()
			return _made[id]
		own.free()
		_made[id] = _shapes(SHAPES.get(id, [["b", Vector3(1.2, 0.8, 0.8), Vector3(0, 0.4, 0), Vector3.ZERO, WOOD, MATTE], ["b", Vector3(1.24, 0.1, 0.84), Vector3(0, 0.55, 0), Vector3.ZERO, BRASS, METAL]]))
	return _made[id]


## How much larger than life a trinket may stand on its shelf. SHAPES are drawn six times too large.
static func most(id: String) -> float:
	return 1.4 if trinket(id).box.size.length() < 0.9 else 0.17


static func _shapes(parts: Array) -> MuseumHall.Baked:
	var sets: Dictionary = {}
	for p: Array in parts:
		var size: Vector3 = p[1]
		var m: Mesh
		match str(p[0]):
			"b": m = ProcMesh.box(size)
			"c": m = ProcMesh.cyl(size.x, size.z, size.y, 16)
			"c4": m = ProcMesh.cyl(size.x, size.z, size.y, 4)
			"c6": m = ProcMesh.cyl(size.x, size.z, size.y, 6)
			"s6": m = _ball(size, 7, 4)
			_: m = _ball(size, 14, 8)
		MuseumHall.add_to(sets, str(p[5]), (m as PrimitiveMesh).get_mesh_arrays(), ProcMesh.xf(p[2], p[3]), p[4], false)
	return MuseumHall.finish(sets)


static func _ball(size: Vector3, segs: int, rings: int) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = size.x
	m.height = size.y
	m.radial_segments = segs
	m.rings = rings
	return m


## A framed photo, 0.5 x 0.4 m, standing on y 0 and facing +z: the animal itself, pressed nearly flat
## before a plain sky and ground, so it reads as a print. have false: the empty frame.
static func photo(id: String, have: bool) -> MuseumHall.Baked:
	var key: String = "%s|%s" % [id, have]
	if _made.has(key):
		return _made[key]
	var sets: Dictionary = {}
	var box := func(size: Vector3, pos: Vector3, col: Color) -> void:
		MuseumHall.add_to(sets, MATTE, ProcMesh.box(size).get_mesh_arrays(), ProcMesh.xf(pos), col, false)
	box.call(Vector3(0.5, 0.4, 0.018), Vector3(0, 0.2, 0), DARK)
	box.call(Vector3(0.46, 0.36, 0.02), Vector3(0, 0.2, 0.001), Color(0.62, 0.6, 0.55) if have else Color(0.3, 0.3, 0.3))
	if have:
		var n: int = absi(id.hash())
		box.call(Vector3(0.4, 0.3, 0.022), Vector3(0, 0.2, 0.001), SKIES[n % SKIES.size()])
		box.call(Vector3(0.4, 0.09, 0.024), Vector3(0, 0.095, 0.001), Color(0.24, 0.25, 0.17))
		var who: Array = VISITORS.get(id.trim_prefix("photo_"), [id.trim_prefix("pic_"), Color.WHITE])
		var species: String = str(who[0])
		var ink: Color = who[1]
		var lk: Dictionary = FaunaRules.look(species, "")
		if not lk.is_empty():
			ink = Color.WHITE.lerp(Color.html(str(lk["tint"])), float(lk.get("amount", 0.7)))
		var flies: bool = species in FLYERS or not FaunaModels.has(species)
		var m: Mesh = FaunaModels.painted(FaunaModels.mesh(species + "_fly" if flies else species))
		# Side on, a little towards the camera. A flyer is seen from above instead.
		var turn := Basis.from_euler(Vector3(deg_to_rad(62.0), 0, 0) if flies else Vector3(0, deg_to_rad(68.0 if n % 2 == 0 else -68.0), 0))
		var bb: AABB = Transform3D(turn, Vector3.ZERO) * m.get_aabb()
		var s: float = minf(0.34 / maxf(bb.size.x, 0.01), 0.25 / maxf(bb.size.y, 0.01))
		var c: Vector3 = bb.get_center()
		var y: float = 0.2 - c.y * s if flies else 0.075 - bb.position.y * s
		var flat := Transform3D(Basis.from_scale(Vector3(s, s, 0.012 / maxf(bb.size.z, 0.01))) * turn, Vector3(-c.x * s, y, 0.02 - c.z * 0.012 / maxf(bb.size.z, 0.01)))
		for i: int in m.get_surface_count():
			MuseumHall.add_to(sets, MATTE, MuseumHall._arrays(m, i), flat, ink, true, true)
	_made[key] = MuseumHall.finish(sets)
	return _made[key]


## A record in its sleeve, 0.3 m, its face to +z. have false: the peg it will hang on.
static func record(song: String, have: bool) -> MuseumHall.Baked:
	var key: String = "cd|%s" % (song if have else "")
	if _made.has(key):
		return _made[key]
	var sets: Dictionary = {}
	if not have:
		MuseumHall.add_to(sets, MATTE, ProcMesh.box(Vector3(0.29, 0.29, 0.012)).get_mesh_arrays(), Transform3D.IDENTITY, Color(0.52, 0.5, 0.46), false)
		MuseumHall.add_to(sets, METAL, ProcMesh.cyl(0.012, 0.012, 0.05, 8).get_mesh_arrays(), ProcMesh.xf(Vector3(0, 0.08, 0.02), Vector3(90, 0, 0)), DARK, false)
	elif Art.sleeve(song) != null:
		return _printed(key, Art.sleeve(song))
	else:
		# One muted ink per artist on plain card, laid out four ways, so a singer's records belong together.
		var a: int = absi(str(Tunes.song(song).get("artist", "")).hash())
		var h: float = fposmod(a * 0.618034, 1.0)
		var ink := Color.from_hsv(h, 0.45, 0.32)
		var paper := Color(0.56, 0.53, 0.47).lerp(ink, 0.12)
		var put := func(size: Vector3, pos: Vector3, col: Color) -> void:
			MuseumHall.add_to(sets, MATTE, ProcMesh.box(size).get_mesh_arrays(), ProcMesh.xf(pos), col, false)
		put.call(Vector3(0.29, 0.29, 0.02), Vector3.ZERO, paper)
		match absi(song.hash()) % 4:
			0: put.call(Vector3(0.29, 0.11, 0.022), Vector3(0, -0.06, 0), ink)
			1: put.call(Vector3(0.1, 0.29, 0.022), Vector3(-0.06, 0, 0), ink)
			2:
				for i: int in 3:
					put.call(Vector3(0.22, 0.022, 0.022), Vector3(0, -0.02 - i * 0.04, 0), ink)
			_: put.call(Vector3(0.18, 0.18, 0.022), Vector3(0.02, -0.02, 0), ink)
		MuseumHall.add_to(sets, METAL, ProcMesh.cyl(0.075, 0.075, 0.026, 20).get_mesh_arrays(), ProcMesh.xf(Vector3(0.03, 0.03, 0), Vector3(90, 0, 0)), Color(0.42, 0.44, 0.46), false)
		MuseumHall.add_to(sets, MATTE, ProcMesh.cyl(0.026, 0.026, 0.028, 12).get_mesh_arrays(), ProcMesh.xf(Vector3(0.03, 0.03, 0), Vector3(90, 0, 0)), ink, false)
	_made[key] = MuseumHall.finish(sets)
	return _made[key]


## A record with a printed cover: the picture on its card, the disc looking out at the side. All
## covers of a sheet share one material, so the whole wall adds two surfaces.
static func _printed(key: String, cover: AtlasTexture) -> MuseumHall.Baked:
	var sets: Dictionary = {}
	MuseumHall.add_to(sets, MATTE, ProcMesh.box(Vector3(0.29, 0.29, 0.02)).get_mesh_arrays(), Transform3D.IDENTITY, WHITE, false)
	MuseumHall.add_to(sets, METAL, ProcMesh.cyl(0.13, 0.13, 0.008, 24).get_mesh_arrays(), ProcMesh.xf(Vector3(0.042, 0, 0), Vector3(90, 0, 0)), Color(0.42, 0.44, 0.46), false)
	var out: MuseumHall.Baked = MuseumHall.finish(sets)
	var quad := QuadMesh.new()
	quad.size = Vector2(0.278, 0.278)
	quad.center_offset = Vector3(0, 0, 0.0125)
	var arr: Array = quad.get_mesh_arrays()
	var sheet: Vector2 = cover.atlas.get_size()
	var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	for i: int in uv.size():
		uv[i] = (cover.region.position + uv[i] * cover.region.size) / sheet
	arr[Mesh.ARRAY_TEX_UV] = uv
	out.surfaces.append([_print_mat(cover.atlas), arr])
	_made[key] = out
	return out


static func _print_mat(sheet: Texture2D) -> StandardMaterial3D:
	if not _prints.has(sheet):
		var m := StandardMaterial3D.new()
		m.albedo_texture = sheet
		m.albedo_color = Color(0.86, 0.86, 0.86)
		m.roughness = 0.6
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		_prints[sheet] = m
	return _prints[sheet]
