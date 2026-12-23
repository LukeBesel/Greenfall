extends "res://planet/sites/character/green_look.gd"
## Garden Row (hub 9, suburb): the Settlers' gardens on the sea shore. The blocks between the yard
## and the sea are opened into allotments in rows (beds, low picket fences, sheds, water butts),
## glasshouses, an orchard and the seed store, each block edged with a clipped hedge, so the base
## reads as gardens from the pad and as a patchwork of plots from the rocket. On the sea side the
## pad ends in a promenade: a timber boardwalk on piles behind a concrete sea wall with a railing,
## lamp posts and benches, and old piles and mooring posts standing in the water.
## Broken: dry hedges, bare dead fruit trees, weeds in the beds, grimy glass. Repaired: green
## crops and leafy trees. Restored: blossom and fruit, flowers, bunting, warm lamps.

const ROLES: Array[String] = ["store", "allot", "glass", "allot", "orchard", "allot", "glass", "orchard"]

var sea: Dictionary = {}
var sea_a: float = -PI * 0.5  # no water found (the preview): the sea is to the north
var gardens: Array[Vector2i] = []


func plan(c: BaseCharacter) -> void:
	sea = K.nearest_water(c)
	if not sea.is_empty():
		sea_a = float(sea["a"])
	var sd := Vector2(cos(sea_a), sin(sea_a))
	var cand: Array = []
	for key: Vector2i in c.blocks():
		if key == Vector2i.ZERO or maxi(absi(key.x), absi(key.y)) > 2:
			continue
		var kc := Vector2(key)
		var dp: float = kc.normalized().dot(sd)
		if dp < 0.3:
			continue
		cand.append([kc.length() - dp * 0.8, key])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for e: Array in cand.slice(0, 7):
		# An empty building block: no lot dressing, no chain-link fence, no rows of wrecks.
		c.clear_block(e[1], CityLayout.Block.BUILDINGS)
		gardens.append(e[1])


func build(c: BaseCharacter) -> void:
	for i: int in gardens.size():
		var key: Vector2i = gardens[i]
		var bd: Dictionary = c.blocks().get(key, {})
		if bd.is_empty():
			continue
		var r: Rect2 = bd["rect"]
		_block(c, r, ROLES[i % ROLES.size()], i)
		await BuildBudget.check("site:character")
	_seafront(c)
	_beach_pier(c)
	print("[base-look] garden_row: sea %s, gardens %s, %s" % [
		"none" if sea.is_empty() else "%.0f m at %.0f deg" % [float(sea["r"]), rad_to_deg(sea_a)], str(gardens), str(stats)] + " tris %d" % _tris())


## One garden block. Local frame: +z faces the yard (the block's front), x along the front.
func _block(c: BaseCharacter, r: Rect2, role: String, i: int) -> void:
	var tb: Transform3D = _block_xf(r)
	var bs: Dictionary = _builders(c.rng.randi() % 9000 + i * 17)
	var s: KitMesh.Builder = bs["s"]
	var h: float = r.size.x * 0.5 - 0.6
	# lawn under the whole block (dry khaki while broken, green from repaired)
	K.bx(bs["g"], K.LAWN, Vector3(h * 2.0 + 0.6, 0.04, h * 2.0 + 0.6), K.x(Vector3(0, 0.02, 0)))
	K.bx(bs["d"], K.STRAW, Vector3(h * 2.0 + 0.6, 0.04, h * 2.0 + 0.6), K.x(Vector3(0, 0.02, 0)))  # rank dry grass
	_hedge_ring(s, bs["g"], h, 3.4, c.state == "broken")
	match role:
		"store":
			_store(c, tb, bs, h)
		"glass":
			_glass(c, tb, bs, h)
		"orchard":
			_orchard(c, tb, bs, h)
		_:
			_allotments(c, tb, bs, h)
	# a fruit tree in each corner, inside the hedge: tall enough to read from the pad
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		var tp: Vector2 = q * (h - 0.2)
		if role == "store" and q.y > 0.0:
			continue
		if c.is_free(_site_rect(tb, tp, Vector2(0.6, 0.6)), 0.0):
			K.fruit_tree(s, bs["g"], bs["f"], K.x(Vector3(tp.x, 0, tp.y), Vector3(0, c.rng.randf() * 360.0, 0)), c.rng.randf_range(1.2, 1.45))
			_solid(c, tb, tp, Vector3(0.45, 2.0, 0.45))
			_bump("trees")
	c.keep_off(r.grow(0.2))
	_commit(c, bs, tb, "Garden")


## Allotments: a gravel path down the middle, three plots a side with beds, low picket fences to the
## path, a shed or water butts and a compost bin at the far end of each.
func _allotments(c: BaseCharacter, tb: Transform3D, bs: Dictionary, h: float) -> void:
	var s: KitMesh.Builder = bs["s"]
	K.bx(s, "concrete", Vector3(2.2, 0.05, h * 2.0), K.x(Vector3(0, 0.045, 0)))
	var depth: float = (h * 2.0 - 1.2) / 3.0
	for col: float in [-1.0, 1.0]:
		for row: int in 3:
			var zc: float = -h + 0.6 + (row + 0.5) * depth
			var x0: float = col * 1.5
			var x1: float = col * (h - 1.0)
			var xc: float = (x0 + x1) * 0.5
			var w: float = absf(x1 - x0)
			if not c.is_free(_site_rect(tb, Vector2(xc, zc), Vector2(w, depth - 0.4)), -0.6):
				continue
			_bump("plots")
			# dug soil and two raised beds
			K.bx(s, "dirt", Vector3(w - 0.3, 0.05, depth - 0.5), K.x(Vector3(xc, 0.055, zc)))
			var crop: int = c.rng.randi() % 4
			for k: int in 2:
				K.bed(s, bs["g"], bs["d"], bs["f"], K.x(Vector3(xc + col * 0.6, 0, zc - depth * 0.22 + k * depth * 0.44)), w - 2.6, depth * 0.34, crop + k)
			# picket fence to the path with a gate, rails between plots
			K.picket(s, Vector3(x0, 0, zc - depth * 0.5), Vector3(x0, 0, zc + depth * 0.5), 0.85, 1.0, c.state == "broken")
			K.picket(s, Vector3(x0, 0, zc + depth * 0.5), Vector3(x1, 0, zc + depth * 0.5), 0.7, 0.0, c.state == "broken", K.PICKET, false)
			# far end: a shed or water butts and a compost bin
			var far: float = x1 - col * 0.9
			if c.rng.randf() < 0.55:
				K.shed(s, K.x(Vector3(far, 0, zc), Vector3(0, -col * 90.0, 0)), 1.9, 1.5, 2.1, K.TIMBER if c.rng.randf() < 0.6 else "paint:#5f6e58")
				K.water_butt(s, K.x(Vector3(far - col * 0.2, 0.1, zc + 1.4)))
				_solid(c, tb, Vector2(far, zc), Vector3(1.6, 2.2, 2.0))
				_bump("sheds")
			else:
				K.water_butt(s, K.x(Vector3(far, 0.1, zc - 0.8)))
				K.water_butt(s, K.x(Vector3(far, 0.1, zc + 0.1)))
				K.box(s, K.TIMBER_DARK, Vector3(1.0, 0.8, 1.0), K.x(Vector3(far, 0.4, zc + 1.3)))
				_solid(c, tb, Vector2(far, zc), Vector3(1.0, 1.2, 3.2))


## Glasshouses: two long houses side by side, a potting shed, cold frames, water butts.
func _glass(c: BaseCharacter, tb: Transform3D, bs: Dictionary, h: float) -> void:
	var s: KitMesh.Builder = bs["s"]
	var broken: bool = c.state == "broken"
	for gx: float in [-4.6, 4.6]:
		var at := Vector2(gx, -2.6)
		if not c.is_free(_site_rect(tb, at, Vector2(4.4, 9.0)), -0.5):
			continue
		K.glasshouse(s, bs["g"], K.x(Vector3(at.x, 0, at.y), Vector3(0, 90, 0)), 8.6, 4.2, broken)
		_solid(c, tb, at, Vector3(4.3, 3.2, 8.7))
		_bump("glasshouses")
	K.bx(s, "concrete", Vector3(2.0, 0.05, h * 2.0), K.x(Vector3(0, 0.045, 0)))
	var sp := Vector2(-6.2, 6.3)
	K.shed(s, K.x(Vector3(sp.x, 0, sp.y), Vector3(0, 180, 0)), 3.2, 2.4, 2.4, K.TIMBER)
	_solid(c, tb, sp, Vector3(3.3, 2.6, 2.6))
	K.water_butt(s, K.x(Vector3(sp.x + 2.1, 0.1, sp.y + 0.6)))
	K.water_butt(s, K.x(Vector3(sp.x + 2.1, 0.1, sp.y - 0.4)))
	_bump("sheds")
	# potting bench and pots outside the shed
	K.box(s, K.TIMBER, Vector3(2.2, 0.06, 0.7), K.x(Vector3(sp.x, 0.9, sp.y - 1.9)))
	for k: int in 4:
		s.cyl(K.POT, 0.16, 0.24, K.x(Vector3(sp.x - 0.8 + k * 0.5, 0.93, sp.y - 1.9)), 0.02, 6)
	# cold frames: low timber boxes with sloping glass lids
	for k: int in 3:
		var cp := Vector3(2.2 + k * 2.4, 0, 6.6)
		K.box(s, K.TIMBER, Vector3(2.0, 0.45, 1.2), K.x(cp + Vector3(0, 0.22, 0)))
		K.bx(s, "glasshouse", Vector3(2.0, 0.03, 1.25), K.x(cp + Vector3(0, 0.55, 0), Vector3(12, 0, 0)))
		K.bx(s, "dirt", Vector3(1.8, 0.04, 1.0), K.x(cp + Vector3(0, 0.44, 0)))
		KitProps.bush(bs["g"], K.x(cp + Vector3(-0.4, 0.42, 0)), 0.22)
		KitProps.bush(bs["g"], K.x(cp + Vector3(0.45, 0.42, 0)), 0.2)
	_solid(c, tb, Vector2(4.6, 6.6), Vector3(7.3, 0.7, 1.3))


## Orchard: fruit trees on grass, a bench, beehives.
func _orchard(c: BaseCharacter, tb: Transform3D, bs: Dictionary, h: float) -> void:
	var s: KitMesh.Builder = bs["s"]
	var sp: float = (h * 2.0 - 3.0) / 3.0
	for ix: int in 3:
		for iz: int in 3:
			var p := Vector2(-sp + ix * sp + c.rng.randf_range(-0.6, 0.6), -sp + iz * sp + c.rng.randf_range(-0.6, 0.6))
			if ix == 1 and iz == 2:
				continue  # the way in from the yard side stays open
			if not c.is_free(_site_rect(tb, p, Vector2(0.6, 0.6)), 0.3):
				continue
			K.fruit_tree(s, bs["g"], bs["f"], K.x(Vector3(p.x, 0, p.y), Vector3(0, c.rng.randf() * 360.0, 0)), c.rng.randf_range(1.25, 1.55))
			_solid(c, tb, p, Vector3(0.4, 2.0, 0.4))
			_bump("trees")
			# fallen fruit / dry leaves under the tree
			K.bx(bs["d"], "paint:#7a6038", Vector3(2.4, 0.02, 2.4), K.x(Vector3(p.x, 0.05, p.y), Vector3(0, 30, 0)))
	# beehives at the back, a bench at the front
	for k: int in 3:
		var hp := Vector3(-3.0 + k * 1.6, 0, -h + 1.6)
		K.box(s, "paint:#d8cfb4", Vector3(0.6, 0.65, 0.55), K.x(hp + Vector3(0, 0.55, 0)))
		K.box(s, K.ROOF, Vector3(0.72, 0.08, 0.66), K.x(hp + Vector3(0, 0.92, 0)))
		K.bx(s, K.TIMBER_DARK, Vector3(0.5, 0.22, 0.45), K.x(hp + Vector3(0, 0.11, 0)))
	_solid(c, tb, Vector2(-1.4, -h + 1.6), Vector3(4.0, 1.0, 0.8))
	_bench(s, K.x(Vector3(3.2, 0, h - 2.2), Vector3(0, 180, 0)))


## The seed store uses the same footprint as the other brick cottages.
## Build the loading doors clear of the cottage sill and drain the canopy
## away from the facade. Keep the hatch fittings in the existing batches.
func _loading_bay(s: KitMesh.Builder, z: float) -> void:
	var timber := "paint:#745138"
	var frame := "paint:#52695f"
	var cream := "paint:#d6c9ac"
	# Two boarded leaves with steel straps, pull handles and a header.
	K.bx(s, K.TIMBER_DARK, Vector3(2.55, 2.52, 0.18), K.x(Vector3(2.4, 1.53, z + 0.07)))
	for side: float in [-1.0, 1.0]:
		var x := 2.4 + side * 0.61
		for k in 6:
			K.bx(s, timber, Vector3(0.187, 2.35, 0.05), K.x(Vector3(x + (k - 2.5) * 0.2, 1.51, z + 0.18)))
		for y: float in [0.56, 2.45]:
			K.bx(s, "dark_steel", Vector3(0.74, 0.08, 0.04), K.x(Vector3(x + side * 0.25, y, z + 0.22)))
		K.bx(s, "steel", Vector3(0.045, 0.36, 0.09), K.x(Vector3(2.4 + side * 0.13, 1.42, z + 0.24)))
		K.bx(s, frame, Vector3(0.13, 2.6, 0.16), K.x(Vector3(2.4 + side * 1.29, 1.55, z + 0.13)))
	K.bx(s, frame, Vector3(2.79, 0.14, 0.24), K.x(Vector3(2.4, 2.79, z + 0.13)))
	# Recessed six-pane window over the seed crates.
	K.bx(s, "glass", Vector3(2.1, 1.23, 0.06), K.x(Vector3(-3.63, 2.13, z + 0.02)))
	for i in 4:
		K.bx(s, frame, Vector3(0.07, 1.3, 0.12), K.x(Vector3(-4.68 + 0.7 * i, 2.13, z + 0.06)))
	for i in 3:
		K.bx(s, frame, Vector3(2.2, 0.065, 0.12), K.x(Vector3(-3.63, 1.51 + i * 0.62, z + 0.06)))
	K.bx(s, cream, Vector3(2.32, 0.105, 0.24), K.x(Vector3(-3.63, 1.43, z + 0.1)))
	# Folded metal drip edge and seams on the sloping awning.
	var awning := K.x(Vector3(1.6, 2.91, z + 0.84), Vector3(10, 0, 0))
	K.bx(s, frame, Vector3(6.0, 0.08, 1.8), awning)
	K.bx(s, "dark_steel", Vector3(6.04, 0.13, 0.07), awning * K.x(Vector3(0, -0.025, 0.9)))
	for i in 11:
		K.bx(s, "dark_steel", Vector3(0.024, 0.04, 1.8), awning * K.x(Vector3(i * 0.59 - 2.95, 0.05, 0)))
	for x: float in [-1.2, 4.4]:
		s.rod("dark_steel", Vector3(x, 1.9, z), Vector3(x, 2.77, z + 1.42), 0.04, 6)


## The seed store: a brick store with a tiled roof facing the yard, a canopy over its doors, sacks on
## pallets and seed trays; raised beds and water butts behind it.
func _store(c: BaseCharacter, tb: Transform3D, bs: Dictionary, h: float) -> void:
	var s: KitMesh.Builder = bs["s"]
	var at := Vector2(0, 1.2)
	K.cottage(s, K.x(Vector3(at.x, 0, at.y)), 10.0, 6.4, 3.8, K.BRICK, K.ROOF_TILE, false)
	_solid(c, tb, at, Vector3(10.2, 6.0, 6.6))
	var original := s.rng.state
	_loading_bay(s, at.y + 3.2)
	# Preserve the six previous facade draws for sacks and lamps.
	s.rng.state = original
	for i in 6:
		s.rng.randf()
	# sacks on pallets, trays of seedlings, a hand cart
	for k: int in 2:
		var pp := Vector3(-3.4 + k * 1.5, 0, at.y + 4.4)
		K.box(s, K.TIMBER, Vector3(1.2, 0.14, 1.0), K.x(pp + Vector3(0, 0.07, 0)))
		for m: int in 4:
			s.add("paint:#c4ae84", KitMesh.pebble(m), K.x(pp + Vector3(-0.3 + (m % 2) * 0.6, 0.3 + (m / 2) * 0.32, 0)) * Transform3D(Basis().scaled(Vector3(0.32, 0.22, 0.42)), Vector3.ZERO))
	_solid(c, tb, Vector2(-2.65, at.y + 4.4), Vector3(2.8, 0.9, 1.1))
	K.box(s, K.TIMBER, Vector3(1.6, 0.7, 0.6), K.x(Vector3(5.6, 0.35, at.y + 4.0)))
	for k: int in 6:
		bs["g"].add("leaves", KitMesh.pebble(k % 4), K.x(Vector3(5.0 + (k % 3) * 0.5, 0.72, at.y + 3.9 + (k / 3) * 0.3)) * Transform3D(Basis().scaled(Vector3(0.18, 0.14, 0.14)), Vector3.ZERO), -1.0, 0.6)
	_solid(c, tb, Vector2(5.6, at.y + 4.0), Vector3(1.7, 0.8, 0.7))
	# lamp by the door
	KitProps.lamp_post(s, K.x(Vector3(-5.4, 0, at.y + 4.6)), 4.2, "repaired")
	lights.append_array(K.lamps(c, s, tb, 1))
	# behind: raised beds and butts on the store's downpipes
	for k: int in 3:
		K.bed(s, bs["g"], bs["d"], bs["f"], K.x(Vector3(-5.0 + k * 5.0, 0, -h + 2.2)), 3.8, 1.4, k + 1)
	K.water_butt(s, K.x(Vector3(-5.3, 0.1, at.y - 3.7)))
	K.water_butt(s, K.x(Vector3(5.3, 0.1, at.y - 3.7)))
	for x: float in [-5.3, 5.3]:
		s.rod("dark_steel", Vector3(x, 1.2, at.y - 3.35), Vector3(x, 3.8, at.y - 3.25), 0.05, 6)
	_solid(c, tb, Vector2(0, -h + 2.2), Vector3(14.0, 0.5, 1.6))
	_bump("sheds")


## The sea side of the pad: a timber promenade on piles behind a concrete sea wall with a railing,
## lamp posts, benches and bunting; old piles and mooring posts in the water where the sea is near.
func _seafront(c: BaseCharacter) -> void:
	var bs: Dictionary = _builders(c.rng.randi() % 9000 + 501)
	var s: KitMesh.Builder = bs["s"]
	var broken: bool = c.state == "broken"
	var near_sea: bool = not sea.is_empty() and float(sea["r"]) < c.town_r + 60.0
	var span: float = 0.62
	var n: int = 30
	var run := PackedVector3Array()
	var runs: Array[PackedVector3Array] = []
	var shore: Array[float] = []
	for k: int in n + 1:
		var a: float = sea_a - span + 2.0 * span * float(k) / n
		var re: float = c.town_r - 6.0
		var rs: float = -1.0
		if near_sea:
			rs = K.shore_r(c, a, c.town_r - 40.0, c.town_r + 60.0)
			if rs > 0.0:
				re = minf(re, rs - 3.0)
		shore.append(rs)
		var p := Vector2(cos(a), sin(a)) * re
		var ok: bool = c.is_free(Rect2(p - Vector2(2.2, 2.2), Vector2(4.4, 4.4)), 0.0)
		if ok:
			run.append(Vector3(p.x, 0.22, p.y))
		if (not ok or k == n) and run.size() >= 2:
			runs.append(run)
			run = PackedVector3Array()
		elif not ok:
			run = PackedVector3Array()
	var lamp_i: int = 0
	var lamp_tops: Array[Vector3] = []
	for rp: PackedVector3Array in runs:
		K.boardwalk(s, rp, 3.6, -5.0, 0.0, broken)
		for i: int in rp.size():
			var p: Vector3 = rp[i]
			var out: Vector3 = Vector3(p.x, 0, p.z).normalized()
			var yaw: float = atan2(out.x, out.z)
			# sea wall: a concrete wall falling away on the sea side, a coping stone, a railing on it
			var seg: float = rp[mini(i + 1, rp.size() - 1)].distance_to(rp[maxi(i - 1, 0)]) * (0.5 if i > 0 and i < rp.size() - 1 else 1.0)
			var wp: Vector3 = p + out * 2.15
			K.bx(s, "concrete", Vector3(seg + 0.3, 5.6, 0.7), Transform3D(Basis(Vector3.UP, yaw), Vector3(wp.x, -2.4, wp.z)))
			K.box(s, "concrete", Vector3(seg + 0.3, 0.2, 0.9), Transform3D(Basis(Vector3.UP, yaw), Vector3(wp.x, 0.55, wp.z)), 0.04)
			if i < rp.size() - 1:
				var q: Vector3 = rp[i + 1] + Vector3(rp[i + 1].x, 0, rp[i + 1].z).normalized() * 2.15
				KitProps.railing(s, Transform3D.IDENTITY, Vector3(wp.x, 0.65, wp.z), Vector3(q.x, 0.65, q.z), 1.0, "paint:#5a3a2e", "broken" if broken else "repaired")
			c.solid(Vector3(wp.x, -0.2, wp.z), Vector3(seg + 0.2, 1.85, 0.7), yaw)
			# lamp posts on the land side, a bench between, bollards
			if i % 3 == 1:
				var lp: Vector3 = p - out * 1.6
				KitProps.lamp_post(s, Transform3D(Basis(Vector3.UP, yaw), Vector3(lp.x, 0.2, lp.z)), 4.4, "repaired")
				lamp_tops.append(Vector3(lp.x, 4.5, lp.z))
				lamp_i += 1
			elif i % 3 == 2:
				_bench(s, Transform3D(Basis(Vector3.UP, yaw + PI), p + out * 0.6))
		_bump("walk_m", rp[0].distance_to(rp[rp.size() - 1]))
	lights.append_array(K.lamps(c, s, Transform3D.IDENTITY, 4))
	# bunting between neighbouring lamps (restored)
	var fb: KitMesh.Builder = bs["f"]
	for i: int in lamp_tops.size() - 1:
		var a: Vector3 = lamp_tops[i]
		var e: Vector3 = lamp_tops[i + 1]
		if a.distance_to(e) > 20.0:
			continue
		var m: int = int(a.distance_to(e) / 0.7)
		for k: int in m:
			var t: float = (k + 0.5) / m
			var p: Vector3 = a.lerp(e, t) - Vector3(0, sin(t * PI) * 0.9, 0)
			var d: Vector3 = (e - a).normalized()
			var col: String = ["paint:#c4452e", "paint:#e8c25a", "paint:#f0e6cc", "paint:#3d6a8a"][k % 4]
			K.bx(fb, col, Vector3(0.32, 0.36, 0.02), Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)) * Basis(Vector3(0, 0, 1), PI * 0.25), p - Vector3(0, 0.2, 0)))
		fb.rod("dark_steel", a, a.lerp(e, 0.5) - Vector3(0, 0.95, 0), 0.01, 3)
		fb.rod("dark_steel", a.lerp(e, 0.5) - Vector3(0, 0.95, 0), e, 0.01, 3)
	# old piles and mooring posts in the water
	if near_sea:
		var dk: KitMesh.Builder = bs["s"]
		for k: int in n + 1:
			var rs: float = shore[k]
			if rs < 0.0 or k % 2 == 1:
				continue
			var a2: float = sea_a - span + 2.0 * span * float(k) / n
			var o := Vector2(cos(a2), sin(a2))
			for m: int in 2:
				var d2: float = rs + 3.0 + m * c.rng.randf_range(3.0, 7.0)
				var pp := o * d2 + Vector2(-o.y, o.x) * c.rng.randf_range(-1.5, 1.5)
				if not c.wet(pp.x, pp.y):
					continue
				if m == 0 and k % 6 == 0:
					K.dolphin(dk, Vector3(pp.x, 0, pp.y), -8.0, 1.6)
				else:
					var lean := Vector3(c.rng.randf_range(-0.5, 0.5), 0, c.rng.randf_range(-0.5, 0.5))
					dk.rod(K.TIMBER_DARK, Vector3(pp.x, -8.0, pp.y), Vector3(pp.x, c.rng.randf_range(0.4, 1.6), pp.y) + lean, 0.17, 6)
				_bump("piles")
	_commit(c, bs, Transform3D.IDENTITY, "Seafront")


## On the globe, where the sea lies past the pad: the street that runs towards it ends at the beach
## in a timber pier on piles, with rows of old piles beside it in the water. The pier's frame follows
## the ground there (the planet curves away ~1 degree every 32 m).
func _beach_pier(c: BaseCharacter) -> void:
	var g: Dictionary = c.site.globe_ctx if c.site else {}
	if g.is_empty() or sea.is_empty() or float(sea["r"]) > 470.0 or float(sea["r"]) < c.town_r + 8.0:
		return
	var terrain: SphereTerrain = g.get("terrain")
	if terrain == null:
		return
	var xf: Transform3D = g["xf"]
	var inv: Transform3D = xf.affine_inverse()
	var R: float = terrain.R
	var up0: Vector3 = xf.basis.y.normalized()
	var fx: Vector3 = xf.basis.x.normalized()
	var fz: Vector3 = xf.basis.z.normalized()
	var to_local := func(x: float, z: float) -> Vector3:
		var dd: float = sqrt(x * x + z * z)
		var dir: Vector3 = up0
		if dd > 0.001:
			var a: float = dd / R
			dir = (up0 * cos(a) + (fx * x + fz * z) / dd * sin(a)).normalized()
		return inv * terrain.ground(dir)
	var sd := Vector2(cos(sea_a), sin(sea_a))
	var ax: Vector2 = Vector2(signf(sd.x), 0.0) if absf(sd.x) >= absf(sd.y) else Vector2(0.0, signf(sd.y))
	var lat := Vector2(-ax.y, ax.x)
	var lat_d: float = sd.dot(lat) * float(sea["r"])
	var off: float = roundf((lat_d - 18.0) / 36.0) * 36.0 + 18.0 + 6.5  # beside the street nearest the water
	var shore: float = -1.0
	var d: float = c.town_r
	while d < 520.0:
		var q: Vector2 = ax * d + lat * off
		if c.wet(q.x, q.y):
			shore = d
			break
		d += 2.0
	if shore < 0.0:
		return
	var sp: Vector2 = ax * shore + lat * off
	var o: Vector3 = to_local.call(sp.x, sp.y)
	var o_in: Vector3 = to_local.call(sp.x - ax.x * 4.0, sp.y - ax.y * 4.0)
	var up_l: Vector3 = (inv.basis * (xf.basis * Vector3.UP)).normalized()
	var up_here: Vector3 = (o - inv * Vector3.ZERO).normalized()  # the radial direction at the shore
	if up_here.length() > 0.5:
		up_l = up_here
	var fwd := Vector3(ax.x, 0, ax.y)
	fwd = (fwd - up_l * fwd.dot(up_l)).normalized()
	var fr := Transform3D(Basis(fwd, up_l, fwd.cross(up_l)), o + up_l * maxf(0.0, (o_in - o).dot(up_l)))
	var bs: Dictionary = _builders(c.rng.randi() % 9000 + 911)
	var b: KitMesh.Builder = bs["s"]
	var broken: bool = c.state == "broken"
	var pts := PackedVector3Array()
	for k: int in 11:
		pts.append(Vector3(-10.0 + k * 3.8, 0.9, 0))
	K.boardwalk(b, pts, 3.0, -7.0, 1.0, broken)
	K.boardwalk(b, PackedVector3Array([Vector3(28.0, 0.9, -6.0), Vector3(28.0, 0.9, 6.0)]), 3.0, -7.0, 0.0, broken)
	for k: int in 6:
		K.dolphin(b, Vector3(6.0 + k * 4.2, 0, -3.2 if k % 2 else 3.2), -7.0, 1.9)
	# the old pier beside it: two rows of leaning stumps
	for k: int in 9:
		for sdz: float in [-8.0, -10.5]:
			if c.rng.randf() < 0.25:
				continue
			var pp := Vector3(2.0 + k * 3.4, 0, sdz)
			var top: float = c.rng.randf_range(0.2, 1.8)
			b.rod(K.TIMBER_DARK, Vector3(pp.x, -7.0, pp.z), Vector3(pp.x + c.rng.randf_range(-0.4, 0.4), top, pp.z + c.rng.randf_range(-0.4, 0.4)), 0.17, 6)
	KitProps.lamp_post(b, K.x(Vector3(28.0, 0.9, 5.0)), 3.8, "repaired")
	KitProps.lamp_post(b, K.x(Vector3(-8.0, 0.9, 2.0)), 3.8, "repaired")
	lights.append_array(K.lamps(c, b, fr, 2))
	_bump("pier_m", 38.0)
	stats["pier_at"] = "%.0f m" % shore
	_commit(c, bs, fr, "BeachPier")
