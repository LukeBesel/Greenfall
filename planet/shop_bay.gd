class_name ShopBay
extends RefCounted
## The Quay shop in a town's near streets: a door Lumi can walk through, the shop window beside it
## and two flats above, in place of four bays of an ordinary apartment house (CityView). The house
## keeps its own random draws, so everything round the shop stays as it was.
## The two by two bays are one piece in CityView's facade batches: all shops of a town cost two draw
## calls (stone and glass), and on Low they go into the merged facades like the rest.

const KIT: String = "quay_shop"
## Before and after a crew has cleaned the block: broken panes and boards, then ivy.
const STATES: Array[String] = ["Ruined", "Overgrown"]
const PARTS: Array = [["shop_entry", "Entry", 0, 0], ["shop_window", "Window", 1, 0], ["shop_flat", "Flat", 0, 1], ["shop_flat", "Flat", 1, 1]]
const FILE: String = "res://assets/buildings/%s.glb"
const FILES: Array[String] = ["shop_entry", "shop_window", "shop_flat"]
## At most this many in a town, each in a block of its own, nearest to the yard first.
const MOST: int = 2
## The house bay the door stands in. The bays at the ends carry the downpipe and the iron balcony.
const DOOR_BAY: int = 1
## Behind the door, metres from that bay's start and from the front of the house: the room's sides, its back wall
## (a kit wall with a shut door) and ceiling, and the clear way through the doorway.
const ROOM := Vector2(0.3, 2.85)
const ROOM_BACK: float = 3.2
const ROOM_TOP: float = 2.9
const WAY := Vector2(0.66, 2.2)

static var _mats: Dictionary = {}  # glass or not -> its material
static var _solids: Array = []  # [shape, transform] of the wall round the door, from the entrance's file


## {a building's Rect2: true} for the houses with a shop.
static func houses(layout: CityLayout, ring: int = 1) -> Dictionary:
	if DevHooks.has("no-shops"):
		return {}
	var fits: Array = []
	for key: Vector2i in layout.blocks:
		if layout.wild or maxi(absi(key.x), absi(key.y)) > ring:
			continue
		for bd: Dictionary in layout.blocks[key].get("buildings", []):
			if bd["style"] == "factory" or bd.get("ruined", false) or int(bd["bays"]) < DOOR_BAY + 2 or int(bd["floors"]) < 2:
				continue
			var at: Vector2 = door(bd)
			# One facing the yard counts as nearer.
			fits.append([at.length() - 14.0 * (bd["face"] as Vector2).dot(-at.normalized()), key, bd["rect"]])
	fits.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var out: Dictionary = {}
	var used: Dictionary = {}
	for f: Array in fits:
		if out.size() < MOST and not used.has(f[1]):
			used[f[1]] = true
			out[f[2]] = true
	return out


## The middle of the doorway, on the front of house `bd`.
static func door(bd: Dictionary) -> Vector2:
	var frame: Array = BuildingDetail.facade_frame(bd["rect"], bd["face"])
	return frame[0] + (frame[1] as Vector2) * (DOOR_BAY * CityView.BAY + (WAY.x + WAY.y) * 0.5)


## [middle of the doorway, along the street] for each shop: nothing is put down in front of them.
static func doors(layout: CityLayout) -> Array:
	var out: Array = []
	var with: Dictionary = houses(layout)
	for bd: Dictionary in layout.all_buildings():
		if with.has(bd["rect"]):
			out.append([door(bd), BuildingDetail.facade_frame(bd["rect"], bd["face"])[1]])
	return out


## A pot or crate at p, moved along the wall if it stood in a shop's way in.
static func clear_of(at: Array, p: Vector3, room: float = 1.5) -> Vector3:
	for d: Array in at:
		var off := Vector2(p.x, p.z) - (d[0] as Vector2)
		var along: Vector2 = d[1]
		var s: float = off.dot(along)
		if absf(s) < room and (off - along * s).length() < 2.5:
			var to: Vector2 = along * ((room if s >= 0.0 else -room) - s)
			return p + Vector3(to.x, 0.0, to.y)
	return p


## The middle of a sign at p: on the plain bay beside the shop if it would hang in front of the way in.
static func sign_at(at: Array, p: Vector3) -> Vector3:
	for d: Array in at:
		var along: Vector2 = d[1]
		var off := Vector2(p.x, p.z) - (d[0] as Vector2)
		var s: float = off.dot(along)
		if absf(s) < 2.6 and (off - along * s).length() < 1.5:
			var to: Vector2 = along * (-(WAY.x + WAY.y) * 0.5 - CityView.BAY * 0.5 - s)
			return p + Vector3(to.x, 0.0, to.y)
	return p


## True where the shop stands instead of the kit's wall.
static func covers(bay: int, storey: int) -> bool:
	return storey < 2 and (bay == DOOR_BAY or bay == DOOR_BAY + 1)


## The shop as one mesh a state: {"Ruined": Mesh, "Overgrown": Mesh}. Its origin is the door bay's.
static func load_kit() -> Dictionary:
	var detail: String = "Low" if Settings.quality == Settings.Quality.LOW else ""
	var found: Dictionary = {}
	for f: String in FILES:
		await BuildBudget.check("city:shop")
		var got: Resource = await BuildBudget.fetch(FILE % f)
		var scene: PackedScene = got if got is PackedScene else load(FILE % f)
		var root: Node = scene.instantiate()
		for n: Node in root.find_children("*", "MeshInstance3D", true, false):
			found[str(n.name)] = (n as MeshInstance3D).mesh
		if f == "shop_entry":
			_solids.clear()
			for n: Node in root.find_children("*", "CollisionShape3D", true, false):
				_solids.append([(n as CollisionShape3D).shape, (n.get_parent() as Node3D).transform * (n as Node3D).transform])
		root.free()
	var out: Dictionary = {}
	for state: String in STATES:
		var tools: Array[SurfaceTool] = [SurfaceTool.new(), SurfaceTool.new()]
		var mats: Array[Material] = [null, null]
		for p: Array in PARTS:
			var mesh: Mesh = found[p[1] + state + detail]
			for s: int in 2:
				tools[s].append_from(MeshData.source(mesh), s, Transform3D(Basis.IDENTITY, Vector3(-CityView.BAY * p[2], CityView.FLOOR_H * p[3], 0.0)))
				mats[s] = _finish(mesh.surface_get_material(s) as BaseMaterial3D)
		var whole := ArrayMesh.new()
		for s: int in 2:
			tools[s].commit(whole)
			whole.surface_set_material(s, mats[s])
		out[state] = whole
	return out


## The files' stone or glass in settings other materials of the game have, so the shop brings no new
## shader (data/shader_preheat.json).
static func _finish(from: BaseMaterial3D) -> StandardMaterial3D:
	var glass: bool = from.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED
	if _mats.has(glass):
		return _mats[glass]
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = from.albedo_color
	mat.albedo_texture = from.albedo_texture
	if glass:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.12
	else:
		mat.normal_enabled = true
		mat.normal_texture = from.normal_texture
		mat.ao_enabled = true
		mat.ao_texture = from.orm_texture
		mat.roughness_texture = from.orm_texture
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		mat.metallic = 1.0
		mat.metallic_texture = from.orm_texture
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	_mats[glass] = mat
	return mat


## The room behind the door. `at`: the front of the house at the door bay, x along the street, z out of the house.
static func room(g: BuildingDetail.Geo, at: Transform3D, tex: int) -> void:
	var a: float = ROOM.x
	var b: float = ROOM.y
	var x: Vector3 = at.basis.x
	var z: Vector3 = at.basis.z
	var pt := func(s: float, y: float, d: float) -> Vector3: return at * Vector3(s, y, -d)
	var save: Vector2 = g.uv
	g.uv = Vector2(0.0, BuildingDetail.NO_WALL)  # indoors: no ivy or street grime
	g.mat(BuildingDetail.K_PLAIN, Color(0.62, 0.55, 0.44), tex)
	g.quad(pt.call(a, 0, 0.3), pt.call(a, 0, ROOM_BACK), pt.call(a, ROOM_TOP, ROOM_BACK), pt.call(a, ROOM_TOP, 0.3), x)
	g.quad(pt.call(b, 0, 0.3), pt.call(b, 0, ROOM_BACK), pt.call(b, ROOM_TOP, ROOM_BACK), pt.call(b, ROOM_TOP, 0.3), -x)
	g.quad(pt.call(a, ROOM_TOP, 0.3), pt.call(b, ROOM_TOP, 0.3), pt.call(b, ROOM_TOP, ROOM_BACK), pt.call(a, ROOM_TOP, ROOM_BACK), Vector3.DOWN)
	# Behind the bricks round the door, so the sun only comes in through the opening (the facade casts none).
	g.mat(BuildingDetail.K_DARK, Color(0.05, 0.045, 0.045))
	for r: Array in [[0.0, WAY.x, 0.0, 3.0], [WAY.y, 3.0, 0.0, 3.0], [WAY.x, WAY.y, 2.75, 3.0]]:
		for side: float in [1.0, -1.0]:
			var d: float = 0.294 if side > 0.0 else 0.298
			g.quad(pt.call(r[0], r[2], d), pt.call(r[1], r[2], d), pt.call(r[1], r[3], d), pt.call(r[0], r[3], d), z * side)
	# Boards run into the room.
	g.uv = Vector2(z.x, z.z)
	var n: int = 9
	var w: float = (b - a) / n
	for i: int in n:
		g.mat(BuildingDetail.K_TIMBER, Color(0.33, 0.23, 0.15).darkened(0.1 * float((i * 5) % 4)))
		var mid: Vector3 = pt.call(a + w * (i + 0.5), 0.005, (0.28 + ROOM_BACK) * 0.5)
		g.box(Transform3D(at.basis, mid), Vector3(w - 0.012, 0.03, ROOM_BACK - 0.28))
	g.uv = save


## The house's colliders with the way in left open: [shape, transform], for a body at the origin.
static func solids(bd: Dictionary, height: float) -> Array:
	var r: Rect2 = bd["rect"]
	var frame: Array = BuildingDetail.facade_frame(r, bd["face"])
	var o: Vector2 = frame[0]
	var along: Vector2 = frame[1]
	var back: Vector2 = -(bd["face"] as Vector2)
	var width: float = absf(along.dot(r.size))
	var depth: float = absf(back.dot(r.size))
	var s0: float = DOOR_BAY * CityView.BAY
	var out: Array = []
	for part: Array in [
			[0.0, s0 + ROOM.x, 0.0, depth, 0.0, ROOM_TOP],            # beside the room
			[s0 + ROOM.y, width, 0.0, depth, 0.0, ROOM_TOP],
			[s0 + ROOM.x, s0 + ROOM.y, ROOM_BACK, depth, 0.0, ROOM_TOP],  # behind it
			[0.0, width, 0.0, depth, ROOM_TOP, height]]:             # and over it
		var box := BoxShape3D.new()
		var size: Vector2 = (along * (part[1] - part[0]) + back * (part[3] - part[2])).abs()
		var mid: Vector2 = o + along * (part[0] + part[1]) * 0.5 + back * (part[2] + part[3]) * 0.5
		box.size = Vector3(size.x, part[5] - part[4], size.y)
		out.append([box, Transform3D(Basis.IDENTITY, Vector3(mid.x, (part[4] + part[5]) * 0.5, mid.y))])
	var kit := Transform3D(Basis(-Vector3(along.x, 0, along.y), Vector3.UP, -Vector3(back.x, 0, back.y)), Vector3(o.x + along.x * s0, 0.0, o.y + along.y * s0))
	for s: Array in _solids:
		out.append([s[0], kit * (s[1] as Transform3D)])
	return out
