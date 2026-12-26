extends RefCounted
## Old things small enough to clip behind the top slat of a Verdance bench.
## Metres, +Z toward the seat. The two straps straddle the slat at y=.78.
## The seat itself stays clear, including the cat's place on it.
const Town := preload("res://planet/sites/town_gardens.gd")
const RAIL := "paint:#353d42"
const TIN := "steel"
const ASH := "wood:#866248"
const DARK := "wood:#523f34"
const SOIL := 0.217
const BOARD := 0.25


static func body(row: Dictionary, low: bool) -> MeshInstance3D:
	var key := "paint:#" + str(row["enamel"])
	var b := KitMesh.Builder.new(int(row["site"]) * 17 + int(row["slot"]) + 39)
	var kind := str(row["pot"])
	_hanger(b, low)
	match kind:
		"crate", "tray", "box":
			_case(b, key, kind, low)
		"wheel", "reel", "flue":
			_works(b, key, kind, low)
		_:
			_round(b, key, kind, low)
	if row["id"] == "vg_heights_receiver":
		# Dark ceramic sockets, with the stems poking through their brass lips.
		for i: int in (3 if low else 6):
			var root := _holes(i, low)
			b.cyl("paint:#bc8d51", 0.031, 0.017, KitMesh.xf(root + Vector3.UP * 0.216), 0.003, 10)
			b.cyl(RAIL, 0.022, 0.006, KitMesh.xf(root + Vector3.UP * 0.229), 0.001, 10)
	elif row["id"] == "vg_stack_mould":
		b.box(ASH, Vector3(0.336, 0.02, 0.012), KitMesh.xf(Vector3(0, 0.221, 0)), 0.002)
		if not low:
			for side: float in [-1.0, 1.0]:
				b.box(ASH, Vector3(0.012, 0.028, 0.252), KitMesh.xf(Vector3(0.052 * side, 0.22, 0)), 0.002)
	elif row["id"] == "vg_lake_lamp":
		for i: int in 12:
			var a := TAU * (float(i) + 0.5) / 12.0
			var ray := Vector3(cos(a), 0, sin(a))
			b.rod("paint:#fff5d8", ray * 0.145 + Vector3.UP * 0.111, ray * 0.155 + Vector3.UP * 0.111, 0.014, 8)
	var mi := KitMesh.instance(b)
	mi.name = "Salvage"
	mi.visibility_range_end = 48.0
	return mi


static func _hanger(b: KitMesh.Builder, low: bool) -> void:
	# A shallow folded cradle, two return hooks, rubber pads and fixing heads.
	b.box(RAIL, Vector3(0.33, 0.016, 0.315), KitMesh.xf(Vector3(0, -0.008, 0.009)), 0.003)
	for x: float in [-0.107, 0.107]:
		b.box(RAIL, Vector3(0.032, 0.273, 0.016), KitMesh.xf(Vector3(x, 0.122, 0.173)), 0.002)
		b.box(TIN, Vector3(0.032, 0.014, 0.128), KitMesh.xf(Vector3(x, 0.253, 0.229)), 0.003)
		b.box(TIN, Vector3(0.032, 0.084, 0.014), KitMesh.xf(Vector3(x, 0.21, 0.286)), 0.002)
		if not low:
			b.box(RAIL, Vector3(0.029, 0.011, 0.052), KitMesh.xf(Vector3(x, 0.241, BOARD)), 0.002)
			b.rod("steel", Vector3(x, 0.197, 0.292), Vector3(x, 0.197, 0.299), 0.008, 6)
			b.rod(RAIL, Vector3(x, -0.009, 0.035), Vector3(x, 0.12, 0.173), 0.009, 6)


## A fruit crate, a shallow enamel tray on a folded stand, and a latched fare box.
static func _case(b: KitMesh.Builder, key: String, kind: String, low: bool) -> void:
	var crate := kind == "crate"
	var lift := 0.108 if kind == "tray" else 0.0
	var h := 0.232 - lift
	b.box(DARK if crate else key, Vector3(0.348, h - 0.022, 0.264), KitMesh.xf(Vector3(0, lift + (h - 0.022) * 0.5, 0)), 0.006)
	b.box("dirt", Vector3(0.332, 0.018, 0.25), KitMesh.xf(Vector3(0, SOIL - 0.009, 0)), 0.004)
	for side: float in [-1.0, 1.0]:
		var band := ASH if crate else TIN
		b.box(band, Vector3(0.38, 0.026, 0.024), KitMesh.xf(Vector3(0, 0.22, side * 0.137)), 0.004)
		b.box(band, Vector3(0.024, 0.026, 0.25), KitMesh.xf(Vector3(side * 0.178, 0.22, 0)), 0.004)
		if crate:
			for slat: int in 3:
				b.box(ASH if slat != 1 else key, Vector3(0.37, 0.055, 0.012),
					KitMesh.xf(Vector3(0, 0.042 + slat * 0.066, side * 0.136)), 0.003)
		elif lift > 0.0:
			b.box(ASH, Vector3(0.032, lift, 0.25), KitMesh.xf(Vector3(side * 0.13, lift * 0.5, 0)), 0.004)
			b.rod(TIN, Vector3(side * 0.182, 0.22, -0.072), Vector3(side * 0.182, 0.22, 0.072), 0.015)
		else:
			b.box(RAIL, Vector3(0.127, 0.026, 0.009), KitMesh.xf(Vector3(0, 0.153, side * 0.132)), 0.004)
			b.box(TIN, Vector3(0.062, 0.055, 0.011), KitMesh.xf(Vector3(0, 0.071, side * 0.134)), 0.004)
		if not low:
			for x: float in [-0.146, 0.146]:
				b.rod(TIN, Vector3(x, 0.174, side * 0.127), Vector3(x, 0.174, side * 0.146), 0.007, 6)


## A section of kiln flue, a cast cog with a half tooth, a spool with a copper winding.
static func _works(b: KitMesh.Builder, key: String, kind: String, low: bool) -> void:
	var sides := 10 if low else 20
	var reel := kind == "reel"
	var r := 0.117 if reel else 0.143
	b.cyl(key, r, 0.217, Transform3D.IDENTITY, 0.008, sides)
	for y: float in [0.0, 0.199]:
		b.cyl(RAIL if kind == "flue" else TIN, 0.158, 0.028, KitMesh.xf(Vector3.UP * y), 0.004, sides)
	b.cyl("dirt", r - 0.012, 0.013, KitMesh.xf(Vector3.UP * 0.217), 0.002, sides)
	if reel:
		for j: int in (5 if low else 9):
			var dy := 0.033 if low else 0.018
			b.cyl("paint:#a75130", r + 0.007, dy, KitMesh.xf(Vector3.UP * (0.029 + dy * j)), 0.005, sides)
	elif kind == "wheel":
		for i: int in 14:
			var a := TAU * i / 14.0
			var t := Transform3D(Basis(Vector3.UP, a), Vector3.ZERO)
			var tooth := 0.03 if i == 7 else 0.048
			b.box(RAIL, Vector3(0.04, 0.086, tooth), t.translated_local(Vector3(0, 0.114, 0.131 + tooth * 0.5)), 0.004)
	else:
		for y: float in [0.057, 0.132]:
			b.cyl(key, 0.151, 0.014, KitMesh.xf(Vector3.UP * y), 0.003, sides)


## The turned rim and the foot are part of the profile. Handles are bent
## around the outside so the flowers can come through an open top.
static func _round(b: KitMesh.Builder, key: String, kind: String, low: bool) -> void:
	var sides := 12 if low else 20
	var cup := kind == "cup"
	var foot := 0.075 if cup else 0.121
	var belly := 0.098 if cup else (0.126 if kind == "pail" else 0.148)
	var neck := 0.157 if kind == "pail" else 0.132
	var profile := PackedVector3Array([
		Vector3(foot, 0, 0), Vector3(foot, 0.027, 1), Vector3(belly, 0.063, 0),
		Vector3(belly, 0.15, 0), Vector3(neck - 0.01, 0.20, 0),
		Vector3(neck, 0.211, 1), Vector3(neck, 0.228, 1),
		Vector3(neck - 0.011, 0.228, 1), Vector3(neck - 0.013, 0.196, 0)])
	b.add(key, KitMesh.lathe(profile, sides))
	b.cyl(TIN, foot + 0.006, 0.014, Transform3D.IDENTITY, 0.003, sides)
	b.cyl("dirt", neck - 0.008, 0.018, KitMesh.xf(Vector3.UP * (SOIL - 0.018)), 0.002, sides)
	if kind == "lamp":
		for i: int in 6:
			var a := TAU * i / 6
			var ray := Vector3(cos(a), 0, sin(a))
			b.rod(TIN, ray * 0.144 + Vector3.UP * 0.062, ray * 0.13 + Vector3.UP * 0.213, 0.008, 6)
		b.cyl("paint:#d0a266", 0.15, 0.048, KitMesh.xf(Vector3.UP * 0.087), 0.005, sides)
		return
	if kind == "pail":
		b.tube(TIN, PackedVector3Array([Vector3(-0.137, 0.18, 0), Vector3(-0.17, 0.14, -0.092),
			Vector3(-0.097, 0.07, -0.152), Vector3(0.097, 0.07, -0.152),
			Vector3(0.17, 0.14, -0.092), Vector3(0.137, 0.18, 0)]), 0.006, 6, 0.018)
		b.rod(ASH, Vector3(-0.062, 0.07, -0.152), Vector3(0.062, 0.07, -0.152), 0.013)
		return
	b.tube(TIN, PackedVector3Array([Vector3(-belly + 0.01, 0.08, 0), Vector3(-0.192, 0.062, 0),
		Vector3(-0.201, 0.179, 0), Vector3(-neck + 0.01, 0.19, 0)]), 0.011, 7, 0.022)
	if not cup:
		var tip := Vector3(0.214, 0.217, 0.0)
		var base := Vector3(0.122, 0.065, 0)
		b.rod(key, base, tip, 0.028 if kind == "kettle" else 0.016)
		if kind == "can":
			b.rod(TIN, tip, tip + Vector3(0.011, 0.02, 0), 0.038, 10)


## The bus ticket sticks out of a brass clip. The punches and little stripes
## are geometry, so the card is legible from either side of the street.
static func ticket(row: Dictionary, low: bool) -> MeshInstance3D:
	var b := KitMesh.Builder.new(71)
	var ink := "paint:#" + str(row["enamel"])
	b.box(ASH, Vector3(0.017, 0.098, 0.01), KitMesh.xf(Vector3(0, 0.035, -0.003)), 0.002)
	for sd: float in [-1.0, 1.0]:
		var z := 0.009 + sd * 0.005
		b.box(ink, Vector3(0.161, 0.016, 0.003), KitMesh.xf(Vector3(0, 0.143, z)), 0.0005)
		if not low:
			for i: int in int(row["slot"]) + 1:
				var dot := Vector3(-0.055 + i * 0.024, 0.105, z)
				b.rod(RAIL, dot, dot + Vector3(0, 0, sd * 0.003), 0.006, 6)
	b.box("paint:#bd8746", Vector3(0.033, 0.029, 0.024), KitMesh.xf(Vector3(0, 0.077, 0.006)), 0.003)
	var label := KitMesh.instance(b)
	label.name = "Ticket"
	label.visibility_range_end = 28.0
	# The worn metal shader darkens a face this thin. Use matte card stock.
	var sheet := MeshInstance3D.new()
	sheet.name = "Stock"
	var card := BoxMesh.new()
	card.size = Vector3(0.162, 0.096, 0.009)
	var stock := StandardMaterial3D.new()
	stock.albedo_color = Color("#e2cea0")
	stock.roughness = 0.87
	card.material = stock
	sheet.mesh = card
	sheet.position = Vector3(0, 0.116, 0.009)
	sheet.visibility_range_end = label.visibility_range_end
	label.add_child(sheet)
	return label


## Two rows in the old brick mould and the radio's open sockets.
static func _holes(i: int, low: bool) -> Vector3:
	if low:
		return Vector3((i - 1) * 0.095, 0, 0.05 if i == 1 else -0.05)
	return Vector3((i % 3 - 1) * 0.104, 0, 0.052 if i >= 3 else -0.052)


## The same planted meshes, petal colours, wind and small-instance rendering
## as Verdance's town gardens. All variation comes from the stop and slot.
static func flowers(row: Dictionary, low: bool) -> MultiMeshInstance3D:
	var kind := "flower_" + str(row["flower"])
	var tint: Color = Town.PETAL[int(row["colour"])]
	var heads := []
	var spin := 1.27 * int(row["site"]) + int(row["slot"])
	for i: int in (3 if low else 6):
		var angle := spin + 2.4 * i
		var h := 0.68 - i * 0.046
		var t := Basis(Vector3.UP, angle).scaled(Vector3.ONE * h)
		var root := Vector3(cos(angle), 0, sin(angle)) * (0.033 * sqrt(float(i)))
		if row["id"] in ["vg_stack_mould", "vg_heights_receiver"]:
			root = _holes(i, low)
		heads.append([Transform3D(t, root), Color(tint.r, tint.g, tint.b, fposmod(angle * 0.37, 1.0))])
	return Town._flower_heads(kind, heads)
