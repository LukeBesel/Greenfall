class_name OchreHinterProps
extends RefCounted
## [ochre-land] The things that stand in the desert between Ochre's bases (OchreHinter places
## them): miners' shacks and tin sheds, water tanks, half-buried machines, power pylons, haul-road
## furniture, cairns and survey gear, and a few curiosities. Built from the art kit (KitMesh,
## KitProps) in Ochre's palette, like the bases (OchreSites, OchreHubs).
##   OchreHinterProps.mesh(kind, tidy) -> ArrayMesh with its materials baked in (for a MultiMesh)
## Every kind has two looks: ruined (the kit's "broken" state: rust, dust, sheets missing, things
## fallen over, sand drifted against it) and tidy (the "repaired" state: patched, swept, standing
## straight), which OchreHinter shows once the ground round it is clean.
## Local frame: +Y up, the origin on the ground at the middle of the footprint, the front on +Z.

## kind -> [footprint x, footprint z, collider height (0 = none), seen from (m), lean when ruined
## (degrees), sunk when ruined (m), scale (optional: the camp buildings are built a third larger
## than drawn here, to hold their own beside the junk heaps)]
const KINDS: Dictionary = {
	"shack_a": [4.6, 3.8, 2.8, 520.0, 2.5, 0.12, 1.3],
	"shack_b": [6.4, 4.0, 3.2, 520.0, 2.0, 0.1, 1.3],
	"shed": [6.8, 7.8, 4.2, 640.0, 1.5, 0.1, 1.3],
	"tank": [2.8, 2.8, 4.6, 520.0, 3.0, 0.1, 1.3],
	"outhouse": [1.4, 1.4, 2.4, 260.0, 9.0, 0.1, 1.3],
	"fence": [6.0, 0.4, 1.7, 260.0, 4.0, 0.1],
	"stores": [2.8, 2.4, 1.5, 220.0, 0.0, 0.08],
	"dozer_blade": [5.2, 2.6, 1.8, 420.0, 7.0, 0.32],
	"conveyor": [1.9, 9.0, 1.4, 520.0, 3.0, 0.3],
	"conveyor_high": [1.9, 9.0, 3.4, 520.0, 2.0, 0.15],
	"ore_cart": [2.0, 4.4, 1.6, 320.0, 0.0, 0.2],
	"pipe_stack": [3.2, 6.6, 1.5, 320.0, 0.0, 0.25],
	"drill_rig": [4.6, 5.6, 4.0, 760.0, 5.0, 0.3],
	"tyre": [3.4, 1.3, 2.6, 320.0, 9.0, 0.7],
	"pylon": [3.2, 3.2, 6.0, 900.0, 2.5, 0.0],
	"pylon_down": [3.6, 15.0, 1.6, 760.0, 0.0, 0.2],
	"marker": [0.3, 0.3, 0.0, 150.0, 16.0, 0.05],
	"sign": [1.3, 0.3, 2.3, 220.0, 10.0, 0.05],
	"lamp": [0.4, 0.4, 0.0, 420.0, 0.0, 0.0],
	"culvert": [9.6, 2.4, 0.0, 240.0, 0.0, 0.0],
	"cairn": [1.6, 1.6, 1.1, 260.0, 0.0, 0.0],
	"stake": [0.3, 0.3, 0.0, 120.0, 14.0, 0.0],
	"tripod": [0.9, 0.9, 1.4, 160.0, 7.0, 0.0],
	"foreman": [0.6, 0.6, 2.0, 220.0, 6.0, 0.0],
	"flamingos": [3.2, 2.2, 0.9, 220.0, 0.0, 0.0],
	"boots": [1.8, 0.5, 0.5, 120.0, 0.0, 0.0],
	"bathtub": [2.4, 1.6, 0.9, 200.0, 0.0, 0.05],
	# The desert's own (OchreHinterRocks) and the mine's big works and wrecks (OchreHinterWorks).
	"spire_a": [8.0, 7.6, 14.0, 620.0, 0.0, 0.0],
	"spire_b": [10.4, 6.8, 14.0, 680.0, 0.0, 0.0],
	"spire_c": [6.2, 6.0, 9.0, 480.0, 0.0, 0.0],
	"butte": [12.4, 11.0, 13.0, 560.0, 0.0, 0.0],
	"arch": [6.0, 24.0, 0.0, 560.0, 0.0, 0.0],
	"arch_foot": [5.6, 5.8, 8.0, 420.0, 0.0, 0.0],
	"rocks_a": [3.8, 3.4, 1.3, 260.0, 0.0, 0.0],
	"rocks_b": [3.8, 3.2, 1.0, 240.0, 0.0, 0.0],
	"slabs": [4.6, 5.2, 0.9, 240.0, 0.0, 0.0],
	"stones": [6.4, 5.4, 0.0, 130.0, 0.0, 0.0],
	"dead_tree": [1.4, 1.4, 3.0, 300.0, 0.0, 0.0],
	"dead_tree_b": [1.2, 1.2, 2.4, 260.0, 0.0, 0.0],
	"scrub_a": [1.2, 1.2, 0.0, 130.0, 0.0, 0.0],
	"scrub_b": [0.8, 0.8, 0.0, 95.0, 0.0, 0.0],
	"fossil": [5.4, 12.8, 1.6, 260.0, 0.0, 0.0],
	"headframe": [5.8, 13.6, 12.0, 680.0, 1.0, 0.0],
	"dragline": [8.4, 9.6, 6.0, 680.0, 1.5, 0.15],
	"ore_bin": [5.6, 14.4, 11.0, 620.0, 0.8, 0.0],
	"spoil": [13.6, 11.6, 5.0, 480.0, 0.0, 0.0],
	"bucket": [4.0, 5.2, 2.2, 320.0, 0.0, 0.1],
	"dump_body": [5.0, 8.0, 2.8, 380.0, 0.0, 0.1],
	"boiler": [2.6, 6.0, 2.8, 340.0, 2.0, 0.1],
	# Cacti (OchreHinterCacti); their flowers are OchreLandBlooms'.
	"cactus_tall": [1.3, 1.1, 2.9, 300.0, 5.0, 0.06],
	"cactus_pear": [1.7, 1.5, 0.9, 200.0, 0.0, 0.05],
}
## Rock and dead wood look the same whether the ground is clean or not: one mesh, never asked about.
const STILL: Array[String] = ["spire_a", "spire_b", "spire_c", "butte", "arch", "arch_foot", "rocks_a", "rocks_b", "slabs", "stones", "dead_tree", "dead_tree_b", "spoil"]
## Where a pylon holds its three lines (metres in its frame), for the wire spans.
const WIRE_AT: Array[Vector3] = [Vector3(-3.6, 13.1, 0), Vector3(3.6, 13.1, 0), Vector3(0, 17.2, 0)]
const WIRE_SAG_M: float = 2.4
const SAND := Color(0.83, 0.56, 0.36)
const TIN_A: String = "tin:b3a283"
const TIN_B: String = "tin:9c6d53"
const DOOR: String = "paint:#2f7f7c"
const TIN_ROOF: String = "tin:8f9292"
const TIN_OLD: String = "tin:86604a"
const TIMBER: String = "wood:#7a6044"
const RIG: String = "paint:#d99a1c"
const DOWN_STEEL: String = "rust_flat"  # a fallen pylon's lattice: plain weathered brown (on thin rods the kit's edge wear takes over and the whole lattice reads cream)

## Far meshes (mesh_far): the most triangles one may have, and where they take over.
const FAR_TRIS: int = 320
const FAR_TRIS_BIG: int = 620  # what stands on the horizon in several parts (over FAR_TRIS a whole part would go: a cap without its stem)
const BIG: Array[String] = ["headframe", "dragline", "ore_bin", "spire_b", "spire_c"]
const LOD_BASE_M: float = 85.0
const LOD_PER_M: float = 9.0
const LOD_MAX_M: float = 190.0

## True while a far mesh is being built: a builder may then use fewer sides for a round shape.
static var far: bool = false
static var _cache: Dictionary = {}
static var _sand_mat: StandardMaterial3D
static var _rock_mat: StandardMaterial3D
static var _rust_mat: StandardMaterial3D


static func footprint(kind: String) -> Vector2:
	var k: Array = KINDS[kind]
	return Vector2(float(k[0]), float(k[1])) * (float(k[6]) if k.size() > 6 else 1.0)


static func mesh(kind: String, tidy: bool) -> ArrayMesh:
	var key: String = kind + (":t" if tidy else ":r")
	if _cache.has(key):
		return _cache[key]
	var state: String = "repaired" if tidy else "broken"
	var b := OchreHinterKit.new(hash(kind) & 0xFFFF, OchreSites.KIT_PALETTE, state)
	_build(kind, b, not tidy)
	var m: ArrayMesh = _bake(b, state)
	_cache[key] = m
	return m


## The cheap far version of a kind (OchreHinterFar): the same build calls, one surface, one
## material, at most FAR_TRIS triangles. OchreHinter draws it beyond lod_m(kind).
static func mesh_far(kind: String, tidy: bool) -> ArrayMesh:
	var key: String = kind + (":tf" if tidy else ":rf")
	if _cache.has(key):
		return _cache[key]
	var state: String = "repaired" if tidy else "broken"
	var b := OchreHinterFar.new(hash(kind) & 0xFFFF, OchreSites.KIT_PALETTE, state)
	far = true
	_build(kind, b, not tidy)
	far = false
	var m: ArrayMesh = b.far_mesh(FAR_TRIS_BIG if kind in BIG else FAR_TRIS)
	_cache[key] = m
	return m


## Beyond this many metres from the camera a kind is drawn as its far mesh. Big things keep the
## full mesh further out; the land refills every OchreHinter.REBUILD_M, so the far mesh has to
## hold up from that much nearer.
static func lod_m(kind: String) -> float:
	if not KINDS.has(kind):
		return INF
	var k: Array = KINDS[kind]
	var big: float = maxf(maxf(float(k[0]), float(k[1])), float(k[2])) * (float(k[6]) if k.size() > 6 else 1.0)
	return clampf(LOD_BASE_M + big * LOD_PER_M, LOD_BASE_M, LOD_MAX_M)


static func _build(kind: String, b: KitMesh.Builder, r: bool) -> void:
	if OchreHinterRocks.build(kind, b, r) or OchreHinterWorks.build(kind, b, r) or OchreHinterCacti.build(kind, b, r):
		return
	match kind:
		"shack_a": _shack(b, r, 4.2, 3.4, false)
		"shack_b": _shack(b, r, 6.0, 3.6, true)
		"shed": _shed(b, r)
		"tank": _tank(b, r)
		"outhouse": _outhouse(b, r)
		"fence": _fence(b, r)
		"stores": _stores(b, r)
		"dozer_blade": _dozer_blade(b, r)
		"conveyor": _conveyor(b, r, 0.25, 1.75)
		"conveyor_high": _conveyor(b, r, 1.75, 3.25)
		"ore_cart": _ore_cart(b, r)
		"pipe_stack": _pipe_stack(b, r)
		"drill_rig": _drill_rig(b, r)
		"tyre": _tyre(b, r)
		"pylon": _pylon(b, r)
		"pylon_down": _pylon_down(b, r)
		"marker": _marker(b, r)
		"sign": _sign(b, r)
		"lamp": _lamp(b, r)
		"culvert": _culvert(b, r)
		"cairn": _cairn(b, r)
		"stake": _stake(b, r)
		"tripod": _tripod(b, r)
		"foreman": _foreman(b, r)
		"flamingos": _flamingos(b, r)
		"boots": _boots(b, r)
		"bathtub": _bathtub(b, r)
		"wire": _wire(b, false)
		"wire_down": _wire(b, true)


## The kit's materials go into the mesh (a MultiMesh has no per-surface overrides); "sand" is the
## desert's own ground.
static func _bake(b: KitMesh.Builder, state: String) -> ArrayMesh:
	var mi: MeshInstance3D = KitMesh.instance(b, state, false)
	var m: ArrayMesh = mi.mesh
	for s: int in m.get_surface_count():
		if m.surface_get_name(s) in OchreHinterKit.OWN:
			m.surface_set_material(s, OchreHinterKit.material(m.surface_get_name(s), state == "broken"))
		elif m.surface_get_name(s) == "rock":
			m.surface_set_material(s, rock_mat())
		elif m.surface_get_name(s) == "rust_flat":
			m.surface_set_material(s, rust_mat())
		else:
			m.surface_set_material(s, mi.get_surface_override_material(s))
	mi.free()
	return m


static func sand_mat() -> StandardMaterial3D:
	if _sand_mat == null:
		_sand_mat = StandardMaterial3D.new()
		_sand_mat.albedo_texture = AssetLib.tex("red_laterite_soil_stones", "diff")
		_sand_mat.uv1_triplanar = true
		_sand_mat.uv1_world_triplanar = true
		_sand_mat.uv1_scale = Vector3.ONE * 0.18
		_sand_mat.albedo_color = Color(0.38, 0.29, 0.25)  # a shade under the open ground, so a drift never glows against dirty sand
		_sand_mat.roughness = 1.0
		_sand_mat.metallic_specular = 0.1
	return _sand_mat


static func rust_mat() -> StandardMaterial3D:
	if _rust_mat == null:
		_rust_mat = StandardMaterial3D.new()
		_rust_mat.albedo_texture = AssetLib.tex("rusty_metal_02", "diff")
		_rust_mat.uv1_triplanar = true
		_rust_mat.uv1_scale = Vector3.ONE * 0.6
		_rust_mat.albedo_color = Color(0.45, 0.33, 0.28)
		_rust_mat.roughness = 0.9
		_rust_mat.metallic_specular = 0.15
	return _rust_mat


static func rock_mat() -> StandardMaterial3D:
	if _rock_mat == null:
		_rock_mat = StandardMaterial3D.new()
		_rock_mat.albedo_texture = AssetLib.tex("quarry_wall", "diff")
		_rock_mat.uv1_triplanar = true
		_rock_mat.uv1_scale = Vector3.ONE * 0.5
		_rock_mat.albedo_color = Color(1.0, 0.8, 0.64)
		_rock_mat.roughness = 0.95
	return _rock_mat


static func X(pos: Vector3, rot: Vector3 = Vector3.ZERO) -> Transform3D:
	return KitMesh.xf(pos, rot)


## A boulder as kit arrays (KitMesh.Builder.add wants vertices, normals, colours, UVs, indices).
static func _rock_prim(seed_v: int) -> Array:
	var key: String = "rockprim%d" % seed_v
	if not _cache.has(key):
		var arr: Array = OchreProps.boulder(seed_v).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var cols := PackedColorArray()
		cols.resize(v.size())
		cols.fill(Color(0, 1, 0.5, 1))
		var uv := PackedVector2Array()
		uv.resize(v.size())
		_cache[key] = [v, arr[Mesh.ARRAY_NORMAL], cols, uv, arr[Mesh.ARRAY_INDEX]]
	return _cache[key]


## Sand the wind has banked against something: a low smooth mound, size (x, height, z), its
## long slope to one side (the lee).
static func _drift(b: KitMesh.Builder, pos: Vector3, size: Vector3, yaw: float = 0.0, seed_v: int = 8) -> void:
	var key: String = "driftprim"
	if not _cache.has(key):
		var prof := PackedVector3Array()
		for k: int in 8:
			var t: float = k / 7.0
			prof.append(Vector3(t * 1.12, pow(cos(t * PI * 0.5), 1.6) * 1.03 - 0.03, clampf((1.0 - t) * 2.4, 0.0, 1.0)))
		prof.reverse()
		_cache[key] = KitMesh.lathe(prof, 14)
	var sk := Basis(Vector3(1, 0, 0), Vector3(0.0, 1, 0), Vector3(0.25 if seed_v % 2 == 0 else -0.2, 0, 1))
	b.add("sand", _cache[key], Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * sk * Basis.from_scale(Vector3(size.x * 0.62, size.y, size.z * 0.62)), pos), 0.5, 0.0)


static func _stone(b: KitMesh.Builder, pos: Vector3, s: float, yaw: float, seed_v: int, key: String = "rock") -> void:
	b.add(key, _rock_prim(seed_v), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis.from_scale(Vector3.ONE * s), pos), 0.5, 0.0)


## A wall of upright tin sheets from a to c (on the ground), h0 high at a and h1 at c. Ruined:
## some sheets gone, some slipped.
static func _tin_wall(b: KitMesh.Builder, a: Vector3, c: Vector3, h0: float, h1: float, ruined: bool, gaps: Array = [], miss: float = 0.12) -> void:
	var d: Vector3 = c - a
	var n: int = maxi(1, int(round(d.length() / 0.72)))
	var yaw: float = rad_to_deg(atan2(-d.z, d.x))
	var w: float = d.length() / n
	for i: int in n:
		var t: float = (i + 0.5) / n
		if gaps.has(i):
			continue
		var roll: float = b.rng.randf()
		if ruined and roll < miss:
			continue
		var h: float = lerpf(h0, h1, t)
		var tilt: float = b.rng.randf_range(-5.0, 5.0) if ruined and roll > 0.8 else 0.0
		var key: String = TIN_A if roll < 0.62 else (TIN_B if roll < 0.86 else TIN_ROOF)  # mostly one lot of tin, a few sheets from another
		b.box(key, Vector3(w + 0.05, h, 0.035 + 0.012 * (i % 2)), X(a + d * t + Vector3(0, h * 0.5, 0), Vector3(0, yaw, tilt)), 0.012)
	# The rails the sheets are nailed to.
	for y: float in [0.25, minf(h0, h1) - 0.2]:
		b.rod(TIMBER, a + Vector3(0, y, 0) - d.normalized().cross(Vector3.UP) * 0.05, c + Vector3(0, y, 0) - d.normalized().cross(Vector3.UP) * 0.05, 0.05, 5)


## A roof of overlapping tin sheets: `w` wide (X), from the front eave (z0, y0) up or down to the
## back (z1, y1). Ruined: a sheet missing, one lifted.
static func _tin_roof(b: KitMesh.Builder, w: float, z0: float, y0: float, z1: float, y1: float, ruined: bool) -> void:
	var run: float = Vector2(z1 - z0, y1 - y0).length()
	var pitch: float = rad_to_deg(atan2(y1 - y0, z1 - z0))
	var n: int = maxi(2, int(round(w / 0.9)))
	var sw: float = w / n
	var mid := Vector3(0, (y0 + y1) * 0.5, (z0 + z1) * 0.5)
	for i: int in n:
		var x: float = -w * 0.5 + sw * (i + 0.5)
		var roll: float = b.rng.randf()
		if ruined and roll < 0.14:
			continue
		var lift: float = b.rng.randf_range(4.0, 11.0) if ruined and roll > 0.86 else 0.0
		var key: String = TIN_OLD if (ruined and roll > 0.6) else TIN_ROOF
		b.box(key, Vector3(sw + 0.06, 0.035 + 0.01 * (i % 2), run), X(mid + Vector3(x, 0.02 * (i % 2) + lift * 0.02, 0), Vector3(-pitch - lift, 0, 0)), 0.01)
	for t: float in [0.12, 0.88]:  # purlins under the sheets
		b.box(TIMBER, Vector3(w - 0.1, 0.1, 0.08), X(Vector3(0, lerpf(y0, y1, t) - 0.07, lerpf(z0, z1, t))), 0.01)


## A miner's shack: tin sheets on a timber frame, a mono-pitch roof falling to the back, a door
## and a shuttered window on the front, a stovepipe, a porch on two posts. `big`: two rooms, a
## bench and a rain barrel.
static func _shack(b: KitMesh.Builder, r: bool, w: float, d: float, big: bool) -> void:
	var hw: float = w * 0.5
	var hd: float = d * 0.5
	var hf: float = 2.55
	var hb: float = 2.05
	# Skids and a plank floor, and a plinth below so a slope never shows under it.
	b.box("wood:#5c4a38", Vector3(w + 0.3, 1.0, d + 0.3), X(Vector3(0, -0.38, 0)), 0.04)
	for sx: float in [-hw + 0.3, hw - 0.3]:
		b.box(TIMBER, Vector3(0.22, 0.2, d + 0.7), X(Vector3(sx, 0.1, 0)), 0.03)
	# Corner posts.
	for sx2: float in [-hw, hw]:
		b.box(TIMBER, Vector3(0.12, hf, 0.12), X(Vector3(sx2, hf * 0.5, hd)), 0.015)
		b.box(TIMBER, Vector3(0.12, hb, 0.12), X(Vector3(sx2, hb * 0.5, -hd)), 0.015)
	var door_i: int = 1 if not big else 3
	var n_front: int = maxi(1, int(round(w / 0.72)))
	var win_i: int = n_front - 2
	_tin_wall(b, Vector3(-hw, 0, hd), Vector3(hw, 0, hd), hf, hf, r, [door_i, win_i], 0.06)
	_tin_wall(b, Vector3(hw, 0, -hd), Vector3(-hw, 0, -hd), hb, hb, r)
	_tin_wall(b, Vector3(hw, 0, hd), Vector3(hw, 0, -hd), hf, hb, r)
	_tin_wall(b, Vector3(-hw, 0, -hd), Vector3(-hw, 0, hd), hb, hf, r)
	var sw: float = w / n_front
	var door_x: float = -hw + sw * (door_i + 0.5)
	var win_x: float = -hw + sw * (win_i + 0.5)
	# The door (ajar and off a hinge when ruined) and the dark inside behind it.
	b.box("paint:#1c1814", Vector3(sw, 2.0, 0.04), X(Vector3(door_x, 1.0, hd - 0.06)), 0.0)
	b.box(DOOR, Vector3(sw - 0.06, 1.95, 0.05), X(Vector3(door_x + (0.22 if r else 0.0), 0.98, hd + (0.2 if r else 0.03)), Vector3(0, -38.0 if r else 0.0, 3.0 if r else 0.0)), 0.012)
	b.box("dark_steel", Vector3(0.05, 0.14, 0.05), X(Vector3(door_x + sw * 0.3, 1.0, hd + 0.07)), 0.01)
	# The window: a dark pane, a frame, a shutter propped open (hanging when ruined).
	b.box("paint:#1c1814", Vector3(sw, 0.75, 0.04), X(Vector3(win_x, 1.55, hd - 0.05)), 0.0)
	b.box(TIMBER, Vector3(sw + 0.1, 0.07, 0.1), X(Vector3(win_x, 1.14, hd + 0.02)), 0.01)
	b.box(TIMBER, Vector3(sw + 0.1, 0.07, 0.1), X(Vector3(win_x, 1.96, hd + 0.02)), 0.01)
	b.box(TIN_B, Vector3(sw, 0.72, 0.04), X(Vector3(win_x, 2.1 if not r else 1.05, hd + (0.3 if not r else 0.12)), Vector3(-55.0 if not r else 12.0, 0, 0 if not r else 14.0)), 0.01)
	b.box(TIN_A, Vector3(sw, 1.1, 0.05), X(Vector3(win_x, 0.55, hd)), 0.012)
	b.box(TIN_A, Vector3(sw, hf - 1.98, 0.05), X(Vector3(win_x, (hf + 1.98) * 0.5, hd)), 0.012)
	b.box(TIN_A, Vector3(sw, hf - 2.02, 0.05), X(Vector3(door_x, (hf + 2.02) * 0.5, hd)), 0.012)
	_tin_roof(b, w + 0.7, hd + 0.5, hf + 0.14, -hd - 0.35, hb + 0.02, r)
	# Stovepipe with a rain cap.
	var px: float = hw - 0.9
	b.cyl("dark_steel", 0.09, 1.3, X(Vector3(px, hb + 0.2, -hd + 0.8), Vector3(0, 0, 9.0 if r else 0.0)), 0.01, 8)
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.2, 0, 1), Vector3(0, 0.12, 1)]), 8), X(Vector3(px - (0.2 if r else 0.0), hb + 1.52, -hd + 0.8)))
	# The porch: a strip of roof over the door on two posts (one down when ruined), a step.
	b.box(TIMBER, Vector3(1.5, 0.12, 0.9), X(Vector3(door_x, 0.06, hd + 0.5)), 0.02)
	b.box(TIN_OLD if r else TIN_ROOF, Vector3(1.9, 0.04, 1.2), X(Vector3(door_x, hf - 0.22, hd + 0.62), Vector3(14.0 if not r else 24.0, 0, 0)), 0.01)
	b.rod(TIMBER, Vector3(door_x - 0.85, 0, hd + 1.1), Vector3(door_x - 0.85, hf - 0.4, hd + 1.1), 0.05, 6)
	if r:
		b.rod(TIMBER, Vector3(door_x + 0.7, 0.06, hd + 1.0), Vector3(door_x + 2.6, 0.1, hd + 1.7), 0.05, 6)
	else:
		b.rod(TIMBER, Vector3(door_x + 0.85, 0, hd + 1.1), Vector3(door_x + 0.85, hf - 0.4, hd + 1.1), 0.05, 6)
	if big:
		# A bench under the window and a rain barrel at the corner with a downpipe.
		b.box(TIMBER, Vector3(1.5, 0.06, 0.36), X(Vector3(win_x - 0.4, 0.46, hd + 0.34)), 0.01)
		for bx: float in [-0.6, 0.6]:
			b.box(TIMBER, Vector3(0.07, 0.44, 0.3), X(Vector3(win_x - 0.4 + bx, 0.22, hd + 0.34)), 0.01)
		KitProps.barrel(b, X(Vector3(hw + 0.45, 0, hd - 0.4)), "paint:#3b6f8a", false)
		b.rod("dark_steel", Vector3(hw + 0.45, 0.9, hd - 0.4), Vector3(hw + 0.3, hf - 0.1, hd + 0.3), 0.035, 6)
	if r:
		_drift(b, Vector3(-hw - 0.2, 0, -0.3), Vector3(2.4, 0.7, d + 1.4), 90, 8)
		_drift(b, Vector3(0.3, 0, -hd - 0.3), Vector3(w * 0.8, 0.55, 2.2), 0, 9)
		b.box(TIN_OLD, Vector3(0.8, 0.03, 1.9), X(Vector3(hw + 0.9, 0.12, -0.5), Vector3(4, 24, 3)), 0.01)  # a roof sheet in the sand
	else:
		KitProps.barrel(b, X(Vector3(-hw - 0.45, 0, hd - 0.3)), "paint:barrel", false)


## A machine shed: steel posts, tin on three sides, open to the front, a low gable roof; a
## workbench and a drum inside.
static func _shed(b: KitMesh.Builder, r: bool) -> void:
	var hw: float = 3.2
	var hd: float = 3.7
	var he: float = 3.3
	var hr: float = 4.3
	b.box("concrete", Vector3(hw * 2.0 + 0.4, 1.0, hd * 2.0 + 0.4), X(Vector3(0, -0.42, 0)), 0.05)
	for sx: float in [-hw, hw]:
		for k: int in 3:
			b.box("dark_steel", Vector3(0.16, he, 0.16), X(Vector3(sx, he * 0.5, -hd + k * hd)), 0.02)
	_tin_wall(b, Vector3(hw, 0, -hd), Vector3(-hw, 0, -hd), he, he, r)
	_tin_wall(b, Vector3(hw, 0, hd), Vector3(hw, 0, -hd), he, he, r, [], 0.2)
	_tin_wall(b, Vector3(-hw, 0, -hd), Vector3(-hw, 0, hd), he, he, r, [], 0.2)
	# The gable: two slopes over trusses (ridge along Z), sheets missing when ruined.
	for k2: int in 3:
		var z: float = -hd + k2 * hd
		b.rod("dark_steel", Vector3(-hw, he, z), Vector3(0, hr, z), 0.05, 6)
		b.rod("dark_steel", Vector3(hw, he, z), Vector3(0, hr, z), 0.05, 6)
		b.rod("dark_steel", Vector3(-hw, he, z), Vector3(hw, he, z), 0.04, 6)
	var run: float = Vector2(hw + 0.35, hr - he).length()
	var pitch: float = rad_to_deg(atan2(hr - he, hw + 0.35))
	for sgn: float in [-1.0, 1.0]:
		for i: int in 8:
			var roll: float = b.rng.randf()
			if r and roll < 0.2:
				continue
			var z2: float = -hd - 0.3 + (hd * 2.0 + 0.6) * (i + 0.5) / 8.0
			var key: String = TIN_OLD if (r and roll > 0.6) else TIN_ROOF
			b.box(key, Vector3(run, 0.04, (hd * 2.0 + 0.6) / 8.0 + 0.05), X(Vector3(sgn * (hw + 0.35) * 0.5, (he + hr) * 0.5 + 0.06 + 0.012 * (i % 2), z2), Vector3(0, 0, -sgn * pitch)), 0.01)
	b.box("dark_steel", Vector3(0.3, 0.08, hd * 2.0 + 0.7), X(Vector3(0, hr + 0.1, 0)), 0.02)
	# Back gable end.
	b.box(TIN_A, Vector3(hw * 1.1, hr - he - 0.1, 0.05), X(Vector3(0, he + (hr - he) * 0.42, -hd)), 0.01)
	# Inside: a workbench with a vice, a drum, a tyre against the wall.
	b.box(TIMBER, Vector3(2.4, 0.08, 0.8), X(Vector3(-hw + 1.5, 0.9, -hd + 0.6)), 0.01)
	for lx: float in [-1.05, 1.05]:
		b.box("dark_steel", Vector3(0.08, 0.9, 0.7), X(Vector3(-hw + 1.5 + lx, 0.45, -hd + 0.6)), 0.01)
	b.box("dark_steel", Vector3(0.22, 0.2, 0.3), X(Vector3(-hw + 0.8, 1.04, -hd + 0.6)), 0.02)
	KitProps.barrel(b, X(Vector3(hw - 0.6, 0, -hd + 0.6)), "paint:barrel", false)
	KitProps.barrel(b, X(Vector3(hw - 0.6, 0, -hd + 1.4)), "paint:#3b6f8a", r)
	b.add("rubber", KitMesh.lathe(_circle(0.62, 0.2, 8), 14), X(Vector3(hw - 0.35, 0.82, 1.0), Vector3(0, 0, 80)))
	b.decal("num_0%d" % (1 + b.rng.randi() % 6), Vector2(0.9, 0.9), X(Vector3(hw + 0.07, 2.2, 1.2), Vector3(0, 90, 0)))
	if r:
		_drift(b, Vector3(0, 0, 0.4), Vector3(hw * 1.5, 0.6, hd * 1.4), 20, 10)
		_drift(b, Vector3(-hw - 0.3, 0, -1.0), Vector3(2.6, 0.9, 5.0), 90, 8)
		b.box(TIN_OLD, Vector3(1.0, 0.03, 2.3), X(Vector3(1.2, 0.5, hd + 0.8), Vector3(-12, 40, 0)), 0.01)


## A ring profile for a lathe: a circle of radius `tube` at `ring` from the axis (a torus).
static func _circle(ring: float, tube: float, steps: int, squash: float = 1.0) -> PackedVector3Array:
	var p := PackedVector3Array()
	for k: int in steps + 1:
		var a: float = -TAU * k / steps
		p.append(Vector3(ring + cos(a) * tube, sin(a) * tube * squash, 1))
	return p


## The camp's water tank on a braced stand, a ladder, a tap and a hose.
static func _tank(b: KitMesh.Builder, r: bool) -> void:
	var h: float = 2.0
	for k: int in 4:
		var a: float = TAU * (k + 0.5) / 4.0
		var p := Vector3(cos(a), 0, sin(a)) * 1.25
		var q := Vector3(cos(a), 0, sin(a)) * 0.95
		b.box("concrete", Vector3(0.5, 0.5, 0.5), X(p + Vector3(0, -0.1, 0)), 0.04)
		b.rod("dark_steel", p, q + Vector3(0, h, 0), 0.07, 6)
		var a2: float = TAU * (k + 1.5) / 4.0
		var p2 := Vector3(cos(a2), 0, sin(a2)) * 1.25
		var q2 := Vector3(cos(a2), 0, sin(a2)) * 0.95
		b.rod("dark_steel", p + Vector3(0, 0.2, 0), q2 + Vector3(0, h - 0.1, 0), 0.03, 5)
		b.rod("dark_steel", q + Vector3(0, h, 0), q2 + Vector3(0, h, 0), 0.05, 6)
		b.rod("dark_steel", p.lerp(q, 0.5) + Vector3(0, h * 0.5, 0), p2.lerp(q2, 0.5) + Vector3(0, h * 0.5, 0), 0.035, 5)
	b.box(TIMBER, Vector3(2.3, 0.1, 2.3), X(Vector3(0, h + 0.05, 0)), 0.02)
	b.cyl("rusty" if r else "paint:#b9b4a6", 1.1, 2.0, X(Vector3(0, h + 0.1, 0)), 0.06, 18)
	for y: float in [0.5, 1.1, 1.7]:
		b.add("dark_steel", KitMesh.bevel_cylinder(1.13, 0.06, 0.015, 18), X(Vector3(0, h + 0.1 + y, 0)))
	b.add("rusty" if r else "paint:#8a8f90", KitMesh.lathe(PackedVector3Array([Vector3(1.2, 0, 1), Vector3(0.1, 0.42, 1), Vector3(0, 0.42, 1)]), 18), X(Vector3(0.0, h + 2.1, 0), Vector3(7.0 if r else 0.0, 0, 0)))
	KitProps.ladder(b, X(Vector3(0, 0, 1.3)), h + 1.9, "dark_steel")
	b.rod("dark_steel", Vector3(0.7, h, 0.7), Vector3(0.7, 0.7, 0.9), 0.035, 6)
	b.box("paint:accent", Vector3(0.12, 0.08, 0.16), X(Vector3(0.7, 0.72, 0.98)), 0.01)
	b.decal("label_water", Vector2(1.3, 0.42), X(Vector3(0, h + 1.2, 1.115)))
	if r:
		_drift(b, Vector3(0.2, 0, -0.4), Vector3(3.2, 0.5, 3.0), 30, 9)
	else:
		b.tube("rubber", PackedVector3Array([Vector3(0.7, 0.68, 1.0), Vector3(0.8, 0.05, 1.3), Vector3(1.3, 0.04, 1.2), Vector3(1.5, 0.04, 0.6)]), 0.03, 6, 0.1)


static func _outhouse(b: KitMesh.Builder, r: bool) -> void:
	b.box(TIMBER, Vector3(1.25, 2.1, 1.25), X(Vector3(0, 1.05, 0)), 0.02)
	for k: int in 4:
		b.box("wood:#6a523a", Vector3(0.03, 2.0, 0.02), X(Vector3(-0.45 + 0.3 * k, 1.05, 0.63)), 0.0)
	b.box(DOOR, Vector3(0.8, 1.8, 0.04), X(Vector3(0.05 + (0.3 if r else 0.0), 0.95, 0.65 + (0.25 if r else 0.0)), Vector3(0, -50.0 if r else 0.0, 0)), 0.01)
	b.box(TIN_OLD if r else TIN_ROOF, Vector3(1.6, 0.04, 1.7), X(Vector3(0, 2.2, 0.05), Vector3(-10, 0, 0)), 0.01)
	b.cyl("dark_steel", 0.05, 1.0, X(Vector3(-0.4, 2.0, -0.4)), 0.01, 6)
	b.box(TIMBER, Vector3(1.3, 0.8, 1.3), X(Vector3(0, -0.38, 0)), 0.02)
	if r:
		_drift(b, Vector3(-0.5, 0, -0.5), Vector3(1.8, 0.5, 1.8), 0, 9)


## A windbreak: tin sheets on a line of posts, 6 m.
static func _fence(b: KitMesh.Builder, r: bool) -> void:
	for px: float in [-2.9, -0.97, 0.97, 2.9]:
		b.box(TIMBER, Vector3(0.11, 2.3, 0.11), X(Vector3(px, 0.75, -0.06), Vector3(b.rng.randf_range(-4, 4) if r else 0.0, 0, b.rng.randf_range(-5, 5) if r else 0.0)), 0.012)
	for i: int in 8:
		var roll: float = b.rng.randf()
		if (r and roll < 0.3) or (not r and i == 5):
			continue
		var h: float = 1.5 + 0.08 * float(i % 3)
		var key: String = TIN_OLD if (r and roll > 0.75) else (TIN_A if roll < 0.6 or not r and i % 3 else TIN_B)
		b.box(key, Vector3(0.76, h, 0.04), X(Vector3(-2.63 + 0.75 * i, h * 0.5 - 0.05, 0.0), Vector3(0, 0, b.rng.randf_range(-6, 6) if r else 0.0)), 0.01)
	b.rod(TIMBER, Vector3(-2.95, 1.25, -0.03), Vector3(2.95, 1.25, -0.03), 0.04, 5)
	if r:
		b.box(TIN_OLD, Vector3(0.76, 0.03, 1.5), X(Vector3(1.0, 0.06, 0.9), Vector3(3, 30, 0)), 0.01)
		_drift(b, Vector3(-1.2, 0, -0.3), Vector3(3.6, 0.45, 1.6), 0, 10)


## Stores left by the track: crates, drums, a jerry can.
static func _stores(b: KitMesh.Builder, r: bool) -> void:
	KitProps.crate_stack(b, X(Vector3(-0.5, 0, 0)), 4, b.state)
	KitProps.barrel(b, X(Vector3(0.9, 0, -0.5)), "paint:barrel", false)
	KitProps.barrel(b, X(Vector3(1.0, 0, 0.35)), "paint:#3b6f8a", r)
	b.box("paint:#6b7a3a", Vector3(0.18, 0.46, 0.34), X(Vector3(0.3, 0.23, 0.85), Vector3(0, 20, 0)), 0.03)
	if r:
		_drift(b, Vector3(-0.2, 0, -0.5), Vector3(2.8, 0.4, 2.0), 15, 8)
	else:
		b.box("paint:#3c5a78", Vector3(2.0, 0.03, 1.5), X(Vector3(-0.5, 0.92, 0.0), Vector3(3, 0, 2)), 0.01)  # a tarp over the crates


## A bulldozer's blade on its push frame, the tractor long gone (or under the sand). 4.8 m wide
## and 1.7 m high: the blade of a mine dozer, a little over twice Lumi's height. The curved
## mouldboard is one plate (overlapping strakes), scoured to bare steel where the dirt ran; a
## bolted cutting edge in three lengths with a corner bit at each end; a spill guard along the
## top; box stiffeners, ribs and trunnion lugs on the back; two box push arms to their trunnion
## caps, a diagonal brace on one and a tilt ram with its hoses on the other.
static func _dozer_blade(b: KitMesh.Builder, r: bool) -> void:
	var rad: float = 1.3
	var cy: float = 1.02
	var cz: float = 1.6
	var n: int = 5 if far else 11
	var a0: float = -48.0
	var a1: float = 46.0
	var chord: float = 2.0 * rad * sin(deg_to_rad((a1 - a0) / n) * 0.5) + 0.03
	for k: int in n:
		var a: float = deg_to_rad(lerpf(a0, a1, (k + 0.5) / n))
		# The lower third is worn bright, the band above it is half worn (primer showing).
		var key: String = "paint:#5e5a54" if k * 3 < n else ("paint:#b9862a" if k * 2 < n else RIG)
		b.box(key, Vector3(4.6, chord, 0.07), X(Vector3(0, cy + sin(a) * rad, cz - cos(a) * rad), Vector3(rad_to_deg(a), 0, 0)), 0.012)
	# The cutting edge: three bolted lengths and two corner bits, proud of the plate.
	var e_a: float = deg_to_rad(a0 - 2.0)
	var e_y: float = cy + sin(e_a) * rad - 0.05
	var e_z: float = cz - cos(e_a) * rad + 0.02
	for i: int in 3:
		var ex: float = (i - 1) * 1.36
		b.box("paint:#77736b", Vector3(1.33, 0.3, 0.06), X(Vector3(ex, e_y, e_z), Vector3(a0 - 4.0, 0, 0)), 0.01)
		for j: int in 3:
			b.cyl("dark_steel", 0.035, 0.03, X(Vector3(ex + (j - 1) * 0.42, e_y + 0.07, e_z + 0.06), Vector3(90.0 + a0 - 4.0, 0, 0)), 0.005, 6)
	for sx: float in [-1.0, 1.0]:
		b.box("dark_steel", Vector3(0.36, 0.42, 0.08), X(Vector3(sx * 2.2, e_y + 0.04, e_z + 0.01), Vector3(a0 - 4.0, 0, sx * -8.0)), 0.012)
		# End plates: the blade's side walls, a taller rear part and a nose that follows the curve.
		b.box(RIG, Vector3(0.09, 1.55, 0.5), X(Vector3(sx * 2.33, 0.95, 0.42), Vector3(-6, 0, 0)), 0.02)
		b.box(RIG, Vector3(0.09, 0.6, 0.34), X(Vector3(sx * 2.33, 0.42, 0.74), Vector3(-40, 0, 0)), 0.02)
		b.box(RIG, Vector3(0.09, 0.42, 0.3), X(Vector3(sx * 2.33, 1.56, 0.66), Vector3(40, 0, 0)), 0.02)
	# Spill guard along the top, and its gussets.
	var t_a: float = deg_to_rad(a1)
	var t_y: float = cy + sin(t_a) * rad
	var t_z: float = cz - cos(t_a) * rad
	b.box(RIG, Vector3(4.7, 0.2, 0.16), X(Vector3(0, t_y + 0.08, t_z - 0.04), Vector3(a1, 0, 0)), 0.03)
	# The back: two box stiffeners, ribs between them, lugs for the arms and the rams.
	b.box(RIG, Vector3(4.5, 0.22, 0.2), X(Vector3(0, 1.38, 0.21)), 0.03)
	b.box(RIG, Vector3(4.5, 0.26, 0.22), X(Vector3(0, 0.55, 0.25)), 0.03)
	for sx2: float in [-1.85, -0.62, 0.62, 1.85]:
		b.box(RIG, Vector3(0.07, 0.72, 0.2), X(Vector3(sx2, 0.97, 0.18)), 0.015)
	for sx3: float in [-1.0, 1.0]:
		for off: float in [-0.14, 0.14]:
			b.box(RIG, Vector3(0.05, 0.44, 0.36), X(Vector3(sx3 * 1.7 + off, 0.5, 0.06), Vector3(-10, 0, 0)), 0.015)   # push-arm lugs
			b.box(RIG, Vector3(0.05, 0.3, 0.3), X(Vector3(sx3 * 0.62 + off * 0.8, 1.5, 0.08), Vector3(20, 0, 0)), 0.015)  # lift-ram ears
		b.cyl("steel", 0.06, 0.4, X(Vector3(sx3 * 1.7 - 0.2, 0.5, 0.02), Vector3(0, 0, -90)), 0.01, 8)  # the arm's pin
		b.cyl("steel", 0.05, 0.34, X(Vector3(sx3 * 0.62 - 0.17, 1.52, 0.02), Vector3(0, 0, -90)), 0.01, 8)
		# Push arm: a box section running back and down to its trunnion cap.
		b.box(RIG, Vector3(0.24, 0.32, 2.5), X(Vector3(sx3 * 1.7, 0.36, -1.22), Vector3(-6.5, 0, 0)), 0.04)
		b.box("paint:#b9862a", Vector3(0.245, 0.1, 2.2), X(Vector3(sx3 * 1.7, 0.535, -1.2), Vector3(-6.5, 0, 0)), 0.01)  # the top face, scuffed by boots
		b.cyl("dark_steel", 0.2, 0.3, X(Vector3(sx3 * 1.7 - 0.15, 0.24, -2.4), Vector3(0, 0, -90)), 0.03, 10)
		b.cyl("steel", 0.09, 0.36, X(Vector3(sx3 * 1.7 - 0.18, 0.24, -2.4), Vector3(0, 0, -90)), 0.01, 8)
	# One side: a fixed diagonal brace from the arm to the blade's top stiffener.
	b.rod(RIG, Vector3(-1.7, 0.5, -1.5), Vector3(-1.15, 1.36, 0.1), 0.065, 8)
	# The other: the tilt ram. Barrel, bright rod, gland, and two hoses sagging back along the arm.
	b.rod("dark_steel", Vector3(1.7, 0.56, -1.6), Vector3(1.38, 1.02, -0.62), 0.095, 10)
	b.rod("steel", Vector3(1.38, 1.02, -0.62), Vector3(1.15, 1.36, 0.1), 0.045, 8)
	b.rod(RIG, Vector3(1.4, 0.99, -0.68), Vector3(1.36, 1.05, -0.56), 0.11, 10)
	for h: int in 2:
		var hx: float = 1.56 + 0.07 * h
		b.tube("rubber", PackedVector3Array([Vector3(hx, 0.66, -1.5), Vector3(hx, 0.6, -1.9), Vector3(hx + 0.02, 0.52, -2.2), Vector3(hx + (0.25 if r else 0.0), 0.3 if r else 0.46, -2.5)]), 0.022, 6)
	# A lift ram broke off at its ear on the ruined one: the stub of its rod is still pinned.
	if r:
		b.rod("rusty", Vector3(-0.62, 1.52, 0.0), Vector3(-0.7, 1.75, -0.55), 0.04, 6)
	b.decal("num_0%d" % (1 + b.rng.randi() % 6), Vector2(0.62, 0.62), X(Vector3(-1.22, 0.97, 0.1), Vector3(-4, 180, 0)))
	b.decal("warn", Vector2(0.34, 0.34), X(Vector3(1.2, 0.98, 0.1), Vector3(-4, 180, 0)))
	if r:
		# Sand banked into one end of the blade and over one arm: the face and the edge still show.
		_drift(b, Vector3(1.5, 0, 1.3), Vector3(3.4, 0.75, 2.4), 5, 9)
		_drift(b, Vector3(-1.4, 0, -1.7), Vector3(3.2, 0.55, 2.4), 0, 10)
	else:
		_drift(b, Vector3(0.3, 0, 1.2), Vector3(4.0, 0.3, 1.6), 5, 9)


## One 9 m length of the ore conveyor, climbing from y0 to y1 along +Z: stringers, idlers, the
## belt (torn when ruined), a trestle at each end.
static func _conveyor(b: KitMesh.Builder, r: bool, y0: float, y1: float) -> void:
	var l: float = 9.0
	var a := Vector3(0, y0, -l * 0.5)
	var c := Vector3(0, y1, l * 0.5)
	var pitch: float = rad_to_deg(atan2(y1 - y0, l))
	var run: float = a.distance_to(c)
	var mid: Vector3 = (a + c) * 0.5
	for sx: float in [-0.62, 0.62]:
		b.box(RIG, Vector3(0.1, 0.24, run), X(mid + Vector3(sx, 0, 0), Vector3(-pitch, 0, 0)), 0.02)
		b.box(RIG, Vector3(0.06, 0.06, run), X(mid + Vector3(sx, 0.75, 0), Vector3(-pitch, 0, 0)), 0.01)  # hand rail
	for k: int in 9:
		var t: float = (k + 0.5) / 9.0
		var p: Vector3 = a.lerp(c, t)
		b.cyl("steel", 0.07, 1.14, X(p + Vector3(0.57, 0.1, 0), Vector3(0, 0, 90)), 0.01, 8)
		if k % 2 == 0:
			for sx2: float in [-0.62, 0.62]:
				b.rod(RIG, p + Vector3(sx2, 0.1, 0), p + Vector3(sx2, 0.75, 0), 0.03, 5)
	# The belt: whole, or torn with one end hanging.
	if r:
		b.box("rubber", Vector3(1.0, 0.03, run * 0.5), X(a.lerp(c, 0.27) + Vector3(0, 0.2, 0), Vector3(-pitch, 0, 0)), 0.008)
		b.box("rubber", Vector3(1.0, 0.03, run * 0.28), X(a.lerp(c, 0.84) + Vector3(0, 0.2, 0), Vector3(-pitch, 0, 0)), 0.008)
		b.box("rubber", Vector3(0.98, 0.03, 1.3), X(a.lerp(c, 0.55) + Vector3(0, -0.36, 0), Vector3(-pitch + 62.0, 0, 4)), 0.008)
	else:
		b.box("rubber", Vector3(1.0, 0.03, run + 0.1), X(mid + Vector3(0, 0.2, 0), Vector3(-pitch, 0, 0)), 0.008)
	# Trestles: an A-frame under each end (a low end rests on a sleeper).
	for e: Array in [[a, y0], [c, y1]]:
		var p2: Vector3 = (e[0] as Vector3) + Vector3(0, 0, 0.5 if e[0] == a else -0.5)
		p2.y = lerpf(y0, y1, (p2.z + l * 0.5) / l)
		if float(e[1]) < 0.6:
			b.box(TIMBER, Vector3(1.7, 0.22, 0.26), X(Vector3(0, p2.y - 0.22, p2.z)), 0.02)
			continue
		for sx3: float in [-1.0, 1.0]:
			b.rod("dark_steel", Vector3(sx3 * 0.95, -0.3, p2.z), Vector3(sx3 * 0.62, p2.y - 0.1, p2.z), 0.06, 6)
			b.box("concrete", Vector3(0.42, 0.3, 0.42), X(Vector3(sx3 * 0.95, 0.0, p2.z)), 0.03)
		b.rod("dark_steel", Vector3(-0.95, 0.1, p2.z), Vector3(0.62, p2.y - 0.2, p2.z), 0.03, 5)
		b.rod("dark_steel", Vector3(-0.62, p2.y - 0.1, p2.z), Vector3(0.62, p2.y - 0.1, p2.z), 0.05, 6)
	if r:
		_drift(b, Vector3(0.2, 0, -l * 0.3), Vector3(2.8, 0.5 + y0 * 0.3, 4.4), 0, 10)


## An ore cart on a few metres of narrow rail: a tipping tub on a chassis. Ruined: off the rails
## on its side, its ore spilled.
static func _ore_cart(b: KitMesh.Builder, r: bool) -> void:
	for sx: float in [-0.45, 0.45]:
		b.box("rusty" if r else "steel", Vector3(0.07, 0.1, 4.3), X(Vector3(sx, 0.1, 0)), 0.01)
	for k: int in 7:
		b.box(TIMBER, Vector3(1.4, 0.1, 0.2), X(Vector3(0, 0.03, -1.95 + 0.65 * k), Vector3(0, b.rng.randf_range(-4, 4), 0)), 0.015)
	var t: Transform3D = X(Vector3(0.55, 0.38, 0.5), Vector3(0, 14, -62)) if r else X(Vector3(0, 0.15, 0.4))
	b.box("dark_steel", Vector3(0.9, 0.14, 1.7), t * X(Vector3(0, 0.3, 0)), 0.02)
	for sz: float in [-0.55, 0.55]:
		for sx2: float in [-0.45, 0.45]:
			b.cyl("steel", 0.2, 0.08, t * X(Vector3(sx2 - 0.04, 0.2, sz), Vector3(0, 0, -90)), 0.015, 10)
	# The tub: a floor and four leaning sides.
	b.box(RIG, Vector3(0.7, 0.06, 1.6), t * X(Vector3(0, 0.5, 0)), 0.01)
	for sx3: float in [-1.0, 1.0]:
		b.box(RIG, Vector3(0.06, 0.8, 1.86), t * X(Vector3(sx3 * 0.56, 0.86, 0), Vector3(0, 0, -sx3 * 22.0)), 0.015)
		b.box("dark_steel", Vector3(0.05, 0.05, 1.9), t * X(Vector3(sx3 * 0.71, 1.23, 0)), 0.01)
	for sz2: float in [-1.0, 1.0]:
		b.box(RIG, Vector3(1.1, 0.78, 0.06), t * X(Vector3(0, 0.86, sz2 * 0.86), Vector3(sz2 * 8.0, 0, 0)), 0.015)
	b.box("dark_steel", Vector3(0.12, 0.1, 0.4), t * X(Vector3(0, 0.3, 1.05)), 0.02)
	if r:
		for k2: int in 7:
			_stone(b, Vector3(1.2 + b.rng.randf_range(-0.5, 0.9), 0.02, 0.5 + b.rng.randf_range(-0.9, 0.9)), b.rng.randf_range(0.22, 0.42), b.rng.randf() * 360.0, 3 + k2 % 4)
		_drift(b, Vector3(-0.3, 0, -0.9), Vector3(2.4, 0.35, 3.4), 0, 9)
	else:
		for k3: int in 6:
			_stone(b, Vector3(b.rng.randf_range(-0.25, 0.25), 1.2, 0.4 + b.rng.randf_range(-0.6, 0.6)), b.rng.randf_range(0.24, 0.36), b.rng.randf() * 360.0, 3 + k3 % 4)


## A stack of water pipes on timber bearers, chocked. Ruined: the top one has rolled off.
static func _pipe_stack(b: KitMesh.Builder, r: bool) -> void:
	var rad: float = 0.42
	var l: float = 6.0
	var rows: Array = [[-0.86, 0.0, 0.86], [-0.43, 0.43], [0.0]]
	for z: float in [-2.2, 0.0, 2.2]:
		b.box(TIMBER, Vector3(3.0, 0.16, 0.2), X(Vector3(0, 0.08, z)), 0.02)
		for sx: float in [-1.36, 1.36]:
			b.box(TIMBER, Vector3(0.2, 0.3, 0.22), X(Vector3(sx, 0.26, z), Vector3(0, 0, -sx * 20.0)), 0.02)
	for row: int in rows.size():
		for x: float in rows[row]:
			if r and row == 2:
				continue
			_pipe(b, X(Vector3(x, 0.16 + rad + row * rad * 1.74, 0)), rad, l, r)
	if r:
		_pipe(b, X(Vector3(2.3, 0.2, 0.6), Vector3(0, 17, 0)), rad, l, r)
		_drift(b, Vector3(-1.5, 0, 0.5), Vector3(2.2, 0.6, 5.4), 0, 10)
		_drift(b, Vector3(2.0, 0, -1.0), Vector3(2.0, 0.4, 3.0), 0, 8)


## A pipe lying along Z through t, with a dark bore at each end.
static func _pipe(b: KitMesh.Builder, t: Transform3D, rad: float, l: float, r: bool) -> void:
	var lay: Transform3D = t * X(Vector3(0, 0, -l * 0.5), Vector3(90, 0, 0))
	b.add("rusty" if r else "paint:#5e7f8a", KitMesh.bevel_cylinder(rad, l, 0.03, 14), lay)
	for y: float in [-0.012, l - 0.008]:
		b.add("paint:#14110e", KitMesh.bevel_cylinder(rad - 0.06, 0.02, 0.004, 14), lay * X(Vector3(0, y, 0)))
	for y2: float in [0.25, l - 0.33]:
		b.add("dark_steel", KitMesh.bevel_cylinder(rad + 0.03, 0.08, 0.015, 14), lay * X(Vector3(0, y2, 0)))


## An exploration drill on skids: engine house, a lattice mast with a crown block, the drill
## string down a collar, a rack of rods, a mud tank.
static func _drill_rig(b: KitMesh.Builder, r: bool) -> void:
	for sx: float in [-1.5, 1.5]:
		b.box("dark_steel", Vector3(0.3, 0.3, 5.4), X(Vector3(sx, 0.15, 0)), 0.05)
	b.box("dark_steel", Vector3(3.4, 0.1, 4.4), X(Vector3(0, 0.34, -0.2)), 0.02)
	# Engine house at the back, exhaust, a fuel drum.
	b.box(RIG, Vector3(2.2, 1.4, 1.8), X(Vector3(0.3, 1.1, -1.6)), 0.06)
	b.box("dark_steel", Vector3(1.6, 0.7, 0.05), X(Vector3(0.3, 1.2, -0.68)), 0.01)
	b.cyl("dark_steel", 0.07, 1.2, X(Vector3(1.1, 1.8, -2.1), Vector3(0, 0, 6.0 if r else 0.0)), 0.01, 8)
	KitProps.barrel(b, X(Vector3(-1.1, 0.39, -1.9)), "paint:barrel", false)
	b.decal("warn", Vector2(0.5, 0.5), X(Vector3(1.41, 1.3, -1.6), Vector3(0, 90, 0)))
	# The mast: four chords, braced, 10.5 m, standing over the collar at the front.
	var mz: float = 1.3
	var top: float = 10.8
	var c0: Array[Vector3] = []
	var c1: Array[Vector3] = []
	for k: int in 4:
		var sx2: float = -1.0 if k % 2 == 0 else 1.0
		var sz: float = -1.0 if k < 2 else 1.0
		c0.append(Vector3(sx2 * 0.7, 0.38, mz + sz * 0.7))
		c1.append(Vector3(sx2 * 0.32, top, mz + sz * 0.32))
		b.rod(RIG, c0[k], c1[k], 0.06, 6)
	var order: Array[int] = [0, 1, 3, 2]
	for lv: int in 6:
		var t0: float = lv / 6.0
		var t1: float = (lv + 1) / 6.0
		for f: int in 4:
			var i0: int = order[f]
			var i1: int = order[(f + 1) % 4]
			b.rod(RIG, c0[i0].lerp(c1[i0], t1), c0[i1].lerp(c1[i1], t1), 0.03, 5)
			if lv % 2 == f % 2:
				b.rod(RIG, c0[i0].lerp(c1[i0], t0), c0[i1].lerp(c1[i1], t1), 0.025, 5)
			else:
				b.rod(RIG, c0[i1].lerp(c1[i1], t0), c0[i0].lerp(c1[i0], t1), 0.025, 5)
	b.box("dark_steel", Vector3(0.9, 0.3, 0.9), X(Vector3(0, top + 0.15, mz)), 0.04)
	b.cyl("steel", 0.3, 0.14, X(Vector3(-0.07, top + 0.6, mz), Vector3(0, 0, -90)), 0.02, 12)
	# The drill string, the swivel, the collar and a little heap of cuttings.
	b.rod("steel", Vector3(0, top + 0.3, mz), Vector3(0, 6.3, mz), 0.02, 5)
	b.box(RIG, Vector3(0.4, 0.6, 0.4), X(Vector3(0, 6.0, mz)), 0.05)
	b.rod("steel", Vector3(0, 5.7, mz), Vector3(0, 0.2, mz), 0.06, 8)
	b.cyl("dark_steel", 0.28, 0.5, X(Vector3(0, 0.3, mz)), 0.04, 12)
	_drift(b, Vector3(0.9, 0, mz + 1.5), Vector3(2.0, 0.5, 1.6), 0, 9)
	# Guys from the crown back to the skids.
	for sx3: float in [-1.5, 1.5]:
		b.rod("dark_steel", Vector3(sx3 * 0.2, top, mz - 0.3), Vector3(sx3, 0.3, -2.6), 0.015, 4)
	# The rod rack beside the mast.
	for sz2: float in [-0.9, 0.9]:
		b.box("dark_steel", Vector3(0.08, 0.9, 0.08), X(Vector3(-1.9, 0.45, 0.4 + sz2)), 0.01)
		b.box("dark_steel", Vector3(0.9, 0.08, 0.08), X(Vector3(-2.2, 0.7, 0.4 + sz2)), 0.01)
	for k2: int in 4:
		if r and k2 == 2:
			b.rod("steel", Vector3(-2.9, 0.08, -1.2), Vector3(-2.5, 0.08, 2.4), 0.05, 6)
			continue
		b.rod("steel", Vector3(-2.5 + 0.17 * k2, 0.8, -1.6), Vector3(-2.5 + 0.17 * k2, 0.8, 2.4), 0.05, 6)
	# Mud tank.
	b.box("rusty" if r else "paint:#5e7f8a", Vector3(1.1, 0.8, 1.6), X(Vector3(2.1, 0.4, 0.3)), 0.05)
	b.rod("rubber", Vector3(2.1, 0.8, 0.9), Vector3(0.3, 0.5, mz), 0.05, 6)
	if r:
		_drift(b, Vector3(-0.4, 0, -2.4), Vector3(4.6, 0.8, 2.6), 0, 10)
		_drift(b, Vector3(1.9, 0, 0.6), Vector3(2.4, 0.6, 3.4), 0, 8)


## A haul truck's tyre standing in the sand, 3.3 m across and 1.1 m wide: half again Lumi's
## height above its hub. A real section (flat tread, square shoulders, bulged sidewalls, beads),
## deep cross lugs that wrap onto the shoulders, a raised band on each sidewall, and the wheel
## still in it: a dished steel rim with its lock ring, a hub plate with a ring of studs and the
## hole you can see sky through.
static func _tyre(b: KitMesh.Builder, r: bool) -> void:
	var t: Transform3D = X(Vector3(0, 1.58, 0), Vector3(90, 0, 0))
	var prof := PackedVector3Array([Vector3(1.6, 0, 1), Vector3(1.6, -0.4, 1), Vector3(1.52, -0.52, 1), Vector3(1.3, -0.56, 1), Vector3(1.02, -0.52, 1),
		Vector3(0.84, -0.42, 1), Vector3(0.8, -0.3, 1), Vector3(0.86, 0, 1), Vector3(0.8, 0.3, 1), Vector3(0.84, 0.42, 1), Vector3(1.02, 0.52, 1),
		Vector3(1.3, 0.56, 1), Vector3(1.52, 0.52, 1), Vector3(1.6, 0.4, 1), Vector3(1.6, 0, 1)])
	b.add("rubber", KitMesh.lathe(prof, 12 if far else 28), t)
	# Tread: lugs from the middle out to each shoulder, staggered side to side, raked like a rock tyre's.
	var lugs: int = 0 if far else 18
	for k: int in lugs * 2:
		var side: float = -1.0 if k % 2 == 0 else 1.0
		var a: float = TAU * (k * 0.5) / lugs
		var at: Transform3D = t * X(Vector3(cos(a) * 1.615, side * 0.22, sin(a) * 1.615), Vector3(0, -rad_to_deg(a) + 90.0, side * 16.0))
		b.box("rubber", Vector3(0.24, 0.46, 0.07), at, 0.0)
		b.box("rubber", Vector3(0.24, 0.2, 0.07), t * X(Vector3(cos(a) * 1.565, side * 0.49, sin(a) * 1.565), Vector3(0, -rad_to_deg(a) + 90.0, side * 52.0)), 0.0)  # onto the shoulder
	# Sidewalls: a raised band (where the maker's name was) and a scuff ring nearer the bead.
	for sy: float in [-1.0, 1.0]:
		b.add("rubber", KitMesh.lathe(PackedVector3Array([Vector3(1.36, sy * 0.555, 1), Vector3(1.36, sy * 0.585, 1), Vector3(1.2, sy * 0.585, 1), Vector3(1.2, sy * 0.545, 1)] if sy < 0.0 else [Vector3(1.2, 0.545, 1), Vector3(1.2, 0.585, 1), Vector3(1.36, 0.585, 1), Vector3(1.36, 0.555, 1)]), 10 if far else 24), t)
	# The wheel: rim barrel, lock ring on the outer face, dished disc, hub plate with studs.
	var rim: String = "rusty" if r else "paint:#c9c2ae"
	b.add(rim, KitMesh.lathe(PackedVector3Array([Vector3(0.87, 0.44, 1), Vector3(0.9, 0.4, 1), Vector3(0.82, 0.36, 1), Vector3(0.8, -0.36, 1), Vector3(0.9, -0.4, 1), Vector3(0.87, -0.44, 1), Vector3(0.76, -0.4, 1), Vector3(0.74, 0.4, 1), Vector3(0.87, 0.44, 1)]), 10 if far else 28), t)
	b.add("steel" if not r else "rusty", KitMesh.lathe(PackedVector3Array([Vector3(0.93, -0.43, 1), Vector3(0.93, -0.47, 1), Vector3(0.86, -0.47, 1), Vector3(0.86, -0.43, 1)]), 10 if far else 28), t)  # the lock ring
	b.add(rim, KitMesh.lathe(PackedVector3Array([Vector3(0.76, -0.2, 1), Vector3(0.5, -0.06, 1), Vector3(0.34, -0.05, 1), Vector3(0.34, 0.0, 1), Vector3(0.5, -0.01, 1), Vector3(0.76, -0.14, 1)]), 10 if far else 24), t)  # the dished disc, open in the middle
	b.add("dark_steel", KitMesh.lathe(PackedVector3Array([Vector3(0.5, -0.1, 1), Vector3(0.34, -0.1, 1), Vector3(0.34, -0.06, 1), Vector3(0.5, -0.06, 1)]), 8 if far else 20), t)  # hub plate
	for k2: int in 0 if far else 12:
		var a2: float = TAU * k2 / 12.0
		b.cyl("steel" if not r else "rusty", 0.028, 0.07, t * X(Vector3(cos(a2) * 0.42, -0.16, sin(a2) * 0.42)), 0.006, 6)
	# Hand holes in the disc read as dark ovals.
	for k3: int in 0 if far else 5:
		var a3: float = TAU * (k3 + 0.5) / 5.0
		b.add("paint:#14110e", KitMesh.bevel_cylinder(0.075, 0.012, 0.003, 10), t * X(Vector3(cos(a3) * 0.63, -0.142, sin(a3) * 0.63), Vector3(-28.0 * 0.0, 0, 0)))
	# A valve stem, and on the ruined one a gash in the sidewall with the cords showing.
	b.rod("steel", t * Vector3(0.78, -0.3, 0.1), t * Vector3(0.7, -0.46, 0.1), 0.018, 6)
	if r:
		b.box("paint:#5a4028", Vector3(0.5, 0.012, 0.09), t * X(Vector3(-0.9, -0.553, 0.75), Vector3(0, 38, 3)), 0.002)
		b.box("paint:#14110e", Vector3(0.56, 0.01, 0.14), t * X(Vector3(-0.9, -0.55, 0.75), Vector3(0, 38, 3)), 0.002)
	_drift(b, Vector3(0.2, 0, 0.1), Vector3(4.2, 0.55 if r else 0.3, 2.4), 0, 9)


## A lattice power pylon, 17.5 m: four legs on concrete feet, two cross-arms with insulators, an
## earth-wire peak.
static func _pylon(b: KitMesh.Builder, r: bool) -> void:
	var key: String = "rusty" if r else "steel"
	var lv_y: Array[float] = [0.0, 3.4, 6.6, 9.6, 12.2, 14.4]
	var lv_h: Array[float] = [1.5, 1.22, 0.96, 0.72, 0.52, 0.4]
	var order: Array[int] = [0, 1, 3, 2]
	for k: int in 4:
		var sx: float = -1.0 if k % 2 == 0 else 1.0
		var sz: float = -1.0 if k < 2 else 1.0
		b.box("concrete", Vector3(0.6, 1.0, 0.6), X(Vector3(sx * 1.5, -0.2, sz * 1.5)), 0.04)
		for lv: int in lv_y.size() - 1:
			b.rod(key, Vector3(sx * lv_h[lv], lv_y[lv], sz * lv_h[lv]), Vector3(sx * lv_h[lv + 1], lv_y[lv + 1], sz * lv_h[lv + 1]), 0.07, 5)
	for lv2: int in lv_y.size() - 1:
		for f: int in 4:
			var i0: int = order[f]
			var i1: int = order[(f + 1) % 4]
			var p00: Vector3 = _corner(i0, lv_h[lv2], lv_y[lv2])
			var p01: Vector3 = _corner(i0, lv_h[lv2 + 1], lv_y[lv2 + 1])
			var p10: Vector3 = _corner(i1, lv_h[lv2], lv_y[lv2])
			var p11: Vector3 = _corner(i1, lv_h[lv2 + 1], lv_y[lv2 + 1])
			b.rod(key, p01, p11, 0.035, 4)
			b.rod(key, p00, p11, 0.03, 4)
			if lv2 < 3:
				b.rod(key, p10, p01, 0.03, 4)
	# The peak and the cross-arms.
	b.rod(key, Vector3(0, 14.4, 0), Vector3(0, 17.3, 0), 0.08, 5)
	for k2: int in 4:
		b.rod(key, _corner(k2, 0.4, 14.4), Vector3(0, 16.6, 0), 0.03, 4)
	for sx2: float in [-1.0, 1.0]:
		for sz2: float in [-0.4, 0.4]:
			b.rod(key, Vector3(sx2 * 0.4, 13.6, sz2), Vector3(sx2 * 3.7, 13.9, 0), 0.04, 4)
			b.rod(key, Vector3(sx2 * 0.4, 14.4, sz2), Vector3(sx2 * 3.7, 13.9, 0), 0.03, 4)
		b.cyl("paint:#d8d2c4", 0.09, 0.8, X(Vector3(sx2 * 3.6, 13.1, 0)), 0.02, 8)
		for y: float in [13.25, 13.5, 13.75]:
			b.add("paint:#d8d2c4", KitMesh.bevel_cylinder(0.16, 0.05, 0.02, 8), X(Vector3(sx2 * 3.6, y, 0)))
	b.decal("warn", Vector2(0.6, 0.6), X(Vector3(0, 2.2, 1.34), Vector3(-5, 0, 0)))
	b.box("paint:#d8d2c4", Vector3(0.7, 0.7, 0.02), X(Vector3(0, 2.2, 1.33), Vector3(-5, 0, 0)), 0.0)
	if r:
		_drift(b, Vector3(0.6, 0, -0.5), Vector3(4.6, 0.6, 4.2), 0, 10)


static func _corner(k: int, half: float, y: float) -> Vector3:
	return Vector3((-1.0 if k % 2 == 0 else 1.0) * half, y, (-1.0 if k < 2 else 1.0) * half)


## A pylon the wind brought down: its feet still in the concrete, the tower lying along +Z,
## buckled, half under a dune.
static func _pylon_down(b: KitMesh.Builder, _r: bool) -> void:
	for k: int in 4:
		b.box("concrete", Vector3(0.6, 1.0, 0.6), X(_corner(k, 1.5, -0.2) + Vector3(0, 0, -6.0)), 0.04)
		b.rod(DOWN_STEEL, _corner(k, 1.5, 0.0) + Vector3(0, 0, -6.0), _corner(k, 1.35, 1.2 + 0.3 * (k % 2)) + Vector3(0, 0, -5.8 + 0.5 * (k % 2)), 0.07, 5)
	var t: Transform3D = X(Vector3(0, 0.75, -5.0), Vector3(84, 0, 6))
	var lv_y: Array[float] = [1.4, 4.4, 7.4, 10.2, 12.6]
	var lv_h: Array[float] = [1.25, 0.98, 0.74, 0.54, 0.4]
	var order: Array[int] = [0, 1, 3, 2]
	for lv: int in lv_y.size() - 1:
		for f: int in 4:
			var i0: int = order[f]
			var i1: int = order[(f + 1) % 4]
			b.rod(DOWN_STEEL, t * _corner(i0, lv_h[lv], lv_y[lv]), t * _corner(i0, lv_h[lv + 1], lv_y[lv + 1]), 0.07, 5)
			b.rod(DOWN_STEEL, t * _corner(i0, lv_h[lv + 1], lv_y[lv + 1]), t * _corner(i1, lv_h[lv + 1], lv_y[lv + 1]), 0.035, 4)
			b.rod(DOWN_STEEL, t * _corner(i0, lv_h[lv], lv_y[lv]), t * _corner(i1, lv_h[lv + 1], lv_y[lv + 1]), 0.03, 4)
	for sx: float in [-1.0, 1.0]:
		b.rod(DOWN_STEEL, t * Vector3(sx * 0.4, 12.4, 0), t * Vector3(sx * 3.4, 12.2, 0.3 * sx), 0.04, 4)
		b.cyl("paint:#d8d2c4", 0.09, 0.7, t * X(Vector3(sx * 3.3, 11.6, 0)), 0.02, 8)
	_drift(b, Vector3(0.5, 0, 2.5), Vector3(6.5, 1.0, 9.0), 10, 10)
	_drift(b, Vector3(-0.6, 0, -3.0), Vector3(4.0, 0.7, 5.0), 0, 8)


## A haul-road edge marker: a white post with a red reflector band.
static func _marker(b: KitMesh.Builder, _r: bool) -> void:
	b.box("paint:#d8d2c4", Vector3(0.12, 1.5, 0.05), X(Vector3(0, 0.55, 0)), 0.01)
	b.box("paint:#b3271c", Vector3(0.125, 0.16, 0.055), X(Vector3(0, 1.08, 0)), 0.005)
	b.box("paint:#1c1814", Vector3(0.125, 0.3, 0.055), X(Vector3(0, 0.1, 0)), 0.005)


## A haul-road sign on two posts: a hazard board and a number plate.
static func _sign(b: KitMesh.Builder, r: bool) -> void:
	for sx: float in [-0.5, 0.5]:
		b.rod("dark_steel", Vector3(sx, -0.4, 0), Vector3(sx, 2.3, 0), 0.04, 6)
	b.box("paint:#d8d2c4", Vector3(1.3, 0.9, 0.04), X(Vector3(0, 1.8, 0.04)), 0.01)
	b.decal("arrow" if b.rng.randf() < 0.5 else "warn", Vector2(0.7, 0.7), X(Vector3(0, 1.8, 0.065)))
	b.box("hazard", Vector3(1.3, 0.22, 0.04), X(Vector3(0, 1.18, 0.04)), 0.01)
	if r:
		_drift(b, Vector3(0, 0, -0.2), Vector3(1.8, 0.3, 1.2), 0, 9)


## A lamp of Sam's line (OchreLampLine): a rig-yellow post, an arm over the road's edge (+Z) and a
## caged lamp. The light itself is OchreLampLine's glow at LAMP_AT.
const LAMP_AT := Vector3(0, 3.05, 0.82)


static func _lamp(b: KitMesh.Builder, _r: bool) -> void:
	b.box("dark_steel", Vector3(0.42, 0.24, 0.42), X(Vector3(0, 0.06, 0)), 0.03)
	b.rod(RIG, Vector3(0, -0.3, 0), Vector3(0, 3.1, 0), 0.06, 8)
	b.rod(RIG, Vector3(0, 3.1, 0), Vector3(0, 3.45, 0.42), 0.05, 8)
	b.rod(RIG, Vector3(0, 3.45, 0.42), Vector3(0, 3.4, 0.82), 0.045, 8)
	b.cyl("dark_steel", 0.27, 0.07, X(Vector3(0, 3.36, 0.82)), 0.01, 12)
	b.cyl("dark_steel", 0.13, 0.12, X(Vector3(0, 3.3, 0.82)), 0.01, 10)
	b.box("paint:#d8d2c4", Vector3(0.26, 0.34, 0.03), X(Vector3(0, 1.75, 0.07)), 0.005)  # the number plate
	for k: int in 4:
		var a: float = TAU * k / 4.0 + 0.4
		var at := Vector3(cos(a) * 0.17, 0, sin(a) * 0.17 + 0.82)
		b.rod("dark_steel", at + Vector3(0, 3.3, 0), at + Vector3(0, 2.82, 0), 0.012, 4)
	b.cyl("dark_steel", 0.18, 0.025, X(Vector3(0, 2.81, 0.82)), 0.005, 10)


## A culvert under the road (the road runs along Z): a pipe end and a stone headwall at each
## shoulder, a guard post at each corner, a dry wash of stones running away on both sides.
static func _culvert(b: KitMesh.Builder, r: bool) -> void:
	for sx: float in [-1.0, 1.0]:
		var hx: float = sx * 3.7
		b.box("concrete", Vector3(0.36, 1.2, 2.2), X(Vector3(hx, 0.05, 0)), 0.04)
		b.box("concrete", Vector3(0.5, 0.14, 2.4), X(Vector3(hx, 0.7, 0)), 0.03)
		b.add("rusty", KitMesh.bevel_cylinder(0.55, 0.9, 0.03, 14), X(Vector3(hx + sx * 0.95, 0.05, 0), Vector3(0, 0, 90)))
		b.add("paint:#14110e", KitMesh.bevel_cylinder(0.47, 0.03, 0.004, 14), X(Vector3(hx + sx * (0.96 if sx > 0.0 else 0.02) + (0.0 if sx > 0.0 else -0.95), 0.05, 0), Vector3(0, 0, 90)))
		for sz: float in [-1.25, 1.25]:
			b.box("hazard", Vector3(0.14, 1.1, 0.14), X(Vector3(hx - sx * 0.1, 0.9, sz), Vector3(0, 0, sx * (9.0 if r and sz > 0.0 else 0.0))), 0.015)
		for k: int in 7:
			_stone(b, Vector3(hx + sx * (1.3 + 0.55 * k) + b.rng.randf_range(-0.2, 0.2), -0.06, b.rng.randf_range(-0.8, 0.8) * (1.0 + 0.1 * k)), b.rng.randf_range(0.28, 0.6), b.rng.randf() * 360.0, 3 + k % 4)
		if r:
			_drift(b, Vector3(hx + sx * 1.0, 0, 0.6), Vector3(2.0, 0.5, 2.0), 0, 9)


## A surveyor's cairn: stones stacked by hand, a painted one on top.
static func _cairn(b: KitMesh.Builder, r: bool) -> void:
	var y: float = 0.0
	var sizes: Array[float] = [0.62, 0.5, 0.42, 0.33, 0.24]
	for k: int in sizes.size():
		var s: float = sizes[k]
		if k == 0:
			for j: int in 3:
				var a: float = TAU * j / 3.0 + 0.4
				_stone(b, Vector3(cos(a) * 0.4, 0.0, sin(a) * 0.4), s, 120.0 * j + 20.0, 3 + j)
			y += 0.42
			continue
		if r and k == sizes.size() - 1:
			_stone(b, Vector3(0.8, 0.0, 0.35), s, 40, 5, "paint:#c8743a")  # the top stone fell off
			continue
		_stone(b, Vector3(b.rng.randf_range(-0.05, 0.05), y, b.rng.randf_range(-0.05, 0.05)), s, 77.0 * k, 3 + k % 4, "paint:#c8743a" if k == sizes.size() - 1 else "rock")
		y += s * 0.62


## A survey stake with a strip of flagging tape.
static func _stake(b: KitMesh.Builder, _r: bool) -> void:
	b.box(TIMBER, Vector3(0.05, 1.3, 0.03), X(Vector3(0, 0.45, 0)), 0.004)
	b.box("paint:#e8641c", Vector3(0.3, 0.07, 0.008), X(Vector3(0.14, 1.0, 0.0), Vector3(0, 0, -14)), 0.0)
	b.box("paint:#e8641c", Vector3(0.2, 0.06, 0.008), X(Vector3(0.1, 0.9, 0.012), Vector3(0, 12, -38)), 0.0)


## A surveyor's tripod and level, left where the last sight was taken.
static func _tripod(b: KitMesh.Builder, r: bool) -> void:
	var top := Vector3(0, 1.35, 0)
	for k: int in 3:
		var a: float = TAU * k / 3.0 + 0.3
		b.rod(RIG, Vector3(cos(a) * 0.55, 0, sin(a) * 0.55), top, 0.025, 5)
	b.cyl("dark_steel", 0.1, 0.05, X(top), 0.01, 10)
	if not r:
		b.box("paint:#d8d2c4", Vector3(0.16, 0.14, 0.3), X(top + Vector3(0, 0.14, 0)), 0.03)
		b.cyl("dark_steel", 0.045, 0.1, X(top + Vector3(0, 0.14, 0.14), Vector3(90, 0, 0)), 0.01, 8)
	else:
		b.box("paint:#d8d2c4", Vector3(0.16, 0.14, 0.3), X(Vector3(0.5, 0.07, 0.3), Vector3(0, 40, 0)), 0.03)


## Curiosity: "the foreman". A scarecrow in a hi-vis vest and a hard hat, a clipboard on a
## string, still watching the road.
static func _foreman(b: KitMesh.Builder, r: bool) -> void:
	b.box(TIMBER, Vector3(0.09, 2.3, 0.09), X(Vector3(0, 0.85, 0)), 0.01)
	b.box(TIMBER, Vector3(1.5, 0.08, 0.07), X(Vector3(0, 1.45, 0.02), Vector3(0, 0, 8.0 if r else 0.0)), 0.01)
	b.box("paint:#e8641c", Vector3(0.62, 0.72, 0.3), X(Vector3(0, 1.2, 0)), 0.08)
	for y: float in [1.02, 1.32]:
		b.box("paint:#e6df7a", Vector3(0.64, 0.07, 0.32), X(Vector3(0, y, 0)), 0.02)
	b.cyl("paint:#b9a37e", 0.16, 0.3, X(Vector3(0, 1.62, 0)), 0.07, 10)  # a sack for a head
	b.add("paint:#e9b21a", KitMesh.lathe(PackedVector3Array([Vector3(0.24, 0, 1), Vector3(0.24, 0.02, 1), Vector3(0.18, 0.04, 1), Vector3(0.17, 0.13, 1), Vector3(0.1, 0.2, 1), Vector3(0, 0.22, 1)]), 12), X(Vector3(0, 1.88, 0.02), Vector3(-8.0 if r else 0.0, 0, 6.0 if r else 0.0)))
	for sx: float in [-0.72, 0.72]:
		b.box("paint:#c8a05a", Vector3(0.14, 0.24, 0.1), X(Vector3(sx, 1.36 + (0.1 * sx if r else 0.0), 0.02)), 0.03)  # work gloves
	b.rod("dark_steel", Vector3(0.6, 1.4, 0.06), Vector3(0.56, 1.0, 0.1), 0.006, 3)
	b.box("paint:#d8d2c4", Vector3(0.22, 0.3, 0.02), X(Vector3(0.56, 0.86, 0.1), Vector3(0, 0, 5)), 0.004)


## Curiosity: somebody's day off. A deck chair under a parasol, a cool box, and two plastic
## flamingos a long way from any lawn.
static func _flamingos(b: KitMesh.Builder, r: bool) -> void:
	# Deck chair: a folding frame and a striped sling.
	var cx: float = -0.7
	for sx: float in [-0.3, 0.3]:
		b.rod(TIMBER, Vector3(cx + sx, 0, 0.55), Vector3(cx + sx, 0.95, -0.5), 0.022, 5)
		b.rod(TIMBER, Vector3(cx + sx, 0, -0.35), Vector3(cx + sx, 0.42, 0.5), 0.022, 5)
	for k: int in 5:
		b.box("paint:#b3271c" if k % 2 == 0 else "paint:#e6dfd0", Vector3(0.118, 0.02, 1.1), X(Vector3(cx - 0.24 + 0.12 * k, 0.5, -0.02), Vector3(-42, 0, 0)), 0.003)
	# Parasol (blown inside out and down when ruined).
	var pp := Vector3(0.1, 0, -0.3)
	if r:
		b.rod("steel", pp, pp + Vector3(1.6, 0.5, 0.5), 0.02, 5)
		b.add(DOOR, KitMesh.lathe(PackedVector3Array([Vector3(0.0, 0.0, 1), Vector3(0.9, 0.35, 1), Vector3(0.92, 0.36, 1)]), 10), X(pp + Vector3(1.6, 0.5, 0.5), Vector3(0, 0, -70)))
	else:
		b.rod("steel", pp, pp + Vector3(0, 2.1, 0), 0.02, 5)
		b.add(DOOR, KitMesh.lathe(PackedVector3Array([Vector3(1.15, 0, 1), Vector3(1.13, 0.02, 1), Vector3(0.0, 0.42, 1)]), 10), X(pp + Vector3(0, 1.75, 0), Vector3(0, 0, 6)))
	# Cool box.
	b.box("paint:#3b6f8a", Vector3(0.5, 0.32, 0.34), X(Vector3(0.75, 0.16, 0.35), Vector3(0, 20, 0)), 0.03)
	b.box("paint:#e6dfd0", Vector3(0.52, 0.07, 0.36), X(Vector3(0.75, 0.355, 0.35), Vector3(0, 20, 0)), 0.02)
	# The flamingos: a body on a wire leg, an S of neck, a black-tipped bill.
	for f: int in 2:
		var o := Vector3(1.0 + 0.55 * f, 0, -0.75 + 0.5 * f)
		var lean: float = 20.0 if (r and f == 1) else 0.0
		var t: Transform3D = X(o, Vector3(0, 30.0 - 70.0 * f, lean))
		b.rod("steel", t * Vector3(0, 0, 0), t * Vector3(0, 0.62, 0), 0.008, 3)
		b.add("paint:#ee7fa0", KitMesh.lathe(_egg(0.15, 0.13), 10), t * X(Vector3(0, 0.74, 0), Vector3(0, 0, 90)))
		b.tube("paint:#ee7fa0", PackedVector3Array([t * Vector3(0.14, 0.78, 0), t * Vector3(0.24, 0.95, 0), t * Vector3(0.16, 1.1, 0), t * Vector3(0.24, 1.2, 0)]), 0.028, 6, 0.06)
		b.box("paint:#ee7fa0", Vector3(0.09, 0.07, 0.06), X(t * Vector3(0.27, 1.2, 0), Vector3(0, 30.0 - 70.0 * f, lean)), 0.02)
		b.box("paint:#1c1814", Vector3(0.07, 0.03, 0.03), X(t * Vector3(0.34, 1.17, 0), Vector3(0, 30.0 - 70.0 * f, lean - 30.0)), 0.008)


static func _egg(r: float, squash: float) -> PackedVector3Array:
	var p := PackedVector3Array()
	for k: int in 7:
		var a: float = PI * k / 6.0 - PI * 0.5
		p.append(Vector3(cos(a) * squash, sin(a) * r * 1.5, 1))
	return p


## Curiosity: three old work boots on a plank, each with a small cactus growing out of it.
static func _boots(b: KitMesh.Builder, r: bool) -> void:
	b.box(TIMBER, Vector3(1.7, 0.05, 0.34), X(Vector3(0, 0.24, 0)), 0.01)
	for sx: float in [-0.7, 0.7]:
		b.box("concrete", Vector3(0.22, 0.24, 0.3), X(Vector3(sx, 0.1, 0)), 0.02)
	for k: int in 3:
		var o := Vector3(-0.55 + 0.55 * k, 0.265, 0)
		var yaw: float = [-18.0, 6.0, 24.0][k]
		var fell: bool = r and k == 2
		var t: Transform3D = X(o + (Vector3(0.05, 0.07, 0.12) if fell else Vector3.ZERO), Vector3(80.0 if fell else 0.0, yaw, 0))
		b.box("paint:#5a4028", Vector3(0.14, 0.08, 0.34), t * X(Vector3(0, 0.04, 0.05)), 0.03)
		b.cyl("paint:#5a4028", 0.075, 0.26, t * X(Vector3(0, 0.02, -0.05)), 0.02, 8)
		b.box("paint:#1c1814", Vector3(0.15, 0.03, 0.36), t * X(Vector3(0, 0.0, 0.05)), 0.01)
		if not fell:
			b.add("paint:#5f8a45", KitMesh.lathe(_egg(0.09, 0.085), 8), t * X(Vector3(0, 0.36, -0.05)))
			b.add("paint:#e86a3a", KitMesh.lathe(_egg(0.02, 0.025), 5), t * X(Vector3(0, 0.5, -0.05)))


## Curiosity: the camp bath. A tin tub on bricks out in the open, a shower rose on a pipe, a
## towel on a post.
static func _bathtub(b: KitMesh.Builder, r: bool) -> void:
	for sx: float in [-0.6, 0.6]:
		for sz: float in [-0.25, 0.25]:
			b.box("paint:#a8563a", Vector3(0.22, 0.2, 0.12), X(Vector3(sx, 0.1, sz)), 0.015)
	b.box("paint:#d8d2c4", Vector3(1.7, 0.5, 0.78), X(Vector3(0, 0.45, 0)), 0.12)
	b.box("paint:#d8d2c4", Vector3(1.8, 0.05, 0.86), X(Vector3(0, 0.71, 0)), 0.02)
	if r:
		b.add("sand", _rock_prim(9), Transform3D(Basis.from_scale(Vector3(0.8, 0.25, 0.34)), Vector3(0, 0.62, 0)), 0.5, 0.0)
	else:
		b.box("paint:#2f6f7c", Vector3(1.6, 0.02, 0.66), X(Vector3(0, 0.69, 0)), 0.0)
	b.rod("steel", Vector3(-1.0, 0, 0), Vector3(-1.0, 2.0, 0), 0.025, 6)
	b.rod("steel", Vector3(-1.0, 2.0, 0), Vector3(-0.6, 2.05, 0), 0.025, 6)
	b.add("steel", KitMesh.lathe(PackedVector3Array([Vector3(0.02, 0.1, 1), Vector3(0.12, 0, 1), Vector3(0, 0, 1)]), 8), X(Vector3(-0.6, 1.93, 0)))
	b.box(TIMBER, Vector3(0.06, 1.5, 0.06), X(Vector3(1.05, 0.6, 0.3), Vector3(0, 0, 4.0 if r else 0.0)), 0.01)
	b.box("paint:#3b6f8a" if not r else "paint:#8a7a64", Vector3(0.05, 0.5, 0.3), X(Vector3(1.08, 1.1, 0.3)), 0.02)
	if r:
		_drift(b, Vector3(0.2, 0, -0.5), Vector3(2.6, 0.4, 1.6), 0, 8)


## One power line from one pylon's insulator to the next: it starts at the origin and ends at
## Z = 1 (OchreHinter stretches Z over the span), sagging WIRE_SAG_M (Y in metres). `down`: the
## line has parted and hangs from the origin to the ground, Y = -1 (OchreHinter stretches Y to
## the insulator's height), then trails off along the ground.
static func _wire(b: KitMesh.Builder, down: bool) -> void:
	var pts := PackedVector3Array()
	if down:
		for k: int in 9:
			var t: float = k / 8.0
			pts.append(Vector3(0.3 * t, -pow(t, 1.7), t * 0.3))
		pts.append(Vector3(0.9, -1.0, 0.38))
	else:
		for k2: int in 9:
			var t2: float = k2 / 8.0
			pts.append(Vector3(0, -WIRE_SAG_M * 4.0 * t2 * (1.0 - t2), t2))
	for k3: int in pts.size() - 1:
		# Flat ribbons (two crossed quads): a tube would be squashed by the span's stretch.
		b.add("paint:#1c1814", _ribbon(pts[k3], pts[k3 + 1], Vector3(0.035, 0, 0)), Transform3D.IDENTITY, 0.5, 0.0)
		b.add("paint:#1c1814", _ribbon(pts[k3], pts[k3 + 1], Vector3(0, 0.0025 if down else 0.035, 0)), Transform3D.IDENTITY, 0.5, 0.0)


static func _ribbon(a: Vector3, c: Vector3, half: Vector3) -> Array:
	var n: Vector3 = half.cross(c - a).normalized()
	var v := PackedVector3Array([a - half, a + half, c + half, c - half, a - half, a + half, c + half, c - half])
	var nn := PackedVector3Array([n, n, n, n, -n, -n, -n, -n])
	var cols := PackedColorArray()
	cols.resize(8)
	cols.fill(Color(0, 1, 0.5, 1))
	var uv := PackedVector2Array()
	uv.resize(8)
	return [v, nn, cols, uv, PackedInt32Array([0, 1, 2, 0, 2, 3, 4, 6, 5, 4, 7, 6])]
