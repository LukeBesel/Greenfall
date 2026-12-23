extends "res://planet/sites/character/green_look.gd"
## Lake Light (hub 6, suburb): a quiet lakeside village under the Lighthouse. Where the pad meets
## the water: a timber shore path with a rope rail, a jetty on piles out into the lake with rowing
## boats moored along it, boathouses and a concrete slipway, nets drying on poles, buoys and lobster
## pots, and a row of cottages facing the water. Broken: rust, faded paint, gaps in the boards and
## fences, one boat swamped at the jetty, dry gardens. Woken in play, the swamped boat is bailed out
## and comes up level at its mooring (lake_light_boat.gd, issue 98 V07). Repaired: whole boards and
## fences, the boat afloat. Restored: clean paint, flower boxes, bunting, the day's catch in crates on
## the jetty, warm lamps (the jetty's end lit first) and lit cottage windows.
##
## [V07] Pieces that differ between broken and mended are built both ways and swapped by the level
## (they used to be baked in the state the base had when it was built, so a base woken in play kept
## its gaps and its sunk boat until it was next loaded).

const WATER_Y: float = -0.25  # the lake surface in site metres (StreetFurniture.WATER_Y)
const HULLS: Array[String] = ["paint:#2f4f6a", "paint:#a8452e", "paint:#d8d0bc", "paint:#3d5a3a", "paint:#c8963a"]

var water: Dictionary = {}
var wa: float = -PI * 0.5
var near: bool = false
var village: Array[Vector2i] = []
## Where the jetty leaves the shore and the way it runs out (site metres), for tools and the wake.
var jetty_base: Vector3 = Vector3.INF
var jetty_dir: Vector3 = Vector3.FORWARD
## [V07] The swamped boat's wake (lake_light_boat.gd).
var wake: LakeLightBoat
var _last_state: String = ""
## [V07] Structure shown by level: "b" broken only (1), "m" repaired only (2-3), "r" mended (2-5).
var _by_level: Array = []  # [MeshInstance3D, lo, hi]


func plan(c: BaseCharacter) -> void:
	water = K.nearest_water(c, 20.0, 400.0)
	if not water.is_empty():
		wa = float(water["a"])
		near = float(water["r"]) < c.town_r + 40.0
	# the blocks on the water side nearest the shore become the village's cottage rows
	var wd := Vector2(cos(wa), sin(wa))
	var cand: Array = []
	for key: Vector2i in c.blocks():
		var ring: int = maxi(absi(key.x), absi(key.y))
		if key == Vector2i.ZERO or ring > 2:
			continue
		var dp: float = Vector2(key).normalized().dot(wd)
		if dp < 0.55:
			continue
		cand.append([-float(ring) - dp, key])
	cand.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for e: Array in cand.slice(0, 2):
		c.clear_block(e[1], CityLayout.Block.BUILDINGS)
		village.append(e[1])


func build(c: BaseCharacter) -> void:
	for key: Vector2i in village:
		var bd: Dictionary = c.blocks().get(key, {})
		if not bd.is_empty():
			_cottages(c, bd["rect"])
			await BuildBudget.check("site:character")
	_shore(c)
	print("[base-look] lake_light: water %s, village %s, %s" % [
		"none" if water.is_empty() else "%.0f m at %.0f deg" % [float(water["r"]), rad_to_deg(wa)], str(village), str(stats)] + " tris %d" % _tris())


## A row of cottages along the block's water side, facing the water, small gardens in front; a
## boathouse-style shed and an upturned boat behind.
func _cottages(c: BaseCharacter, r: Rect2) -> void:
	var bc: Vector2 = r.get_center()
	var wd := Vector2(cos(wa), sin(wa))
	var f: Vector2 = Vector2(signf(wd.x), 0.0) if absf(wd.x) > absf(wd.y) else Vector2(0.0, signf(wd.y))
	var tb := Transform3D(Basis(Vector3.UP, atan2(f.x, f.y)), Vector3(bc.x, 0, bc.y))  # +z faces the water
	var bs: Dictionary = _builders(c.rng.randi() % 9000 + 77)
	var s: KitMesh.Builder = bs["s"]
	var sp: Dictionary = _split(c.hub_index * 31 + int(bc.x * 7.0 + bc.y * 3.0))
	var h: float = r.size.x * 0.5 - 0.6
	K.bx(bs["d"], "paint:#5e5236", Vector3(h * 2.0 + 0.6, 0.04, h * 2.0 + 0.6), K.x(Vector3(0, 0.02, 0)))
	K.bx(bs["g"], "leaves", Vector3(h * 2.0 + 0.6, 0.04, h * 2.0 + 0.6), K.x(Vector3(0, 0.02, 0)))
	var n: int = 3
	var cw: float = (h * 2.0 - 2.0) / n
	var zrow: float = h - 6.0
	for k: int in n:
		var xc: float = -h + 1.0 + (k + 0.5) * cw
		if not c.is_free(_site_rect(tb, Vector2(xc, zrow), Vector2(cw - 1.2, 5.6)), -0.3):
			continue
		var wall: String = ["paint:#d4c4a0", "paint:#9aa4a8", "paint:#c49a84", "paint:#8d9a78"][(k + c.rng.randi() % 2) % 4]
		K.cottage(s, K.x(Vector3(xc, 0, zrow)), cw - 1.4, 5.2, 3.2, wall, K.ROOF if k % 2 else K.ROOF_TILE, true)
		_solid(c, tb, Vector2(xc, zrow), Vector3(cw - 1.2, 4.0, 5.4))
		_bump("cottages")
		for k2: String in ["b", "r"]:  # [V07] gappy and tilted while broken, whole once mended
			K.picket(sp[k2], Vector3(xc - cw * 0.5 + 0.3, 0, h - 0.4), Vector3(xc + cw * 0.5 - 0.3, 0, h - 0.4), 0.8, 1.1, k2 == "b")
		# [V07] the window box: dry soil while broken, green when repaired, in flower when restored
		# (one box at a time: the broken one used to stay under the restored one)
		KitProps.planter(sp["b"], K.x(Vector3(xc + cw * 0.25, 0, zrow + 3.4)), 1.4, "broken")
		KitProps.planter(sp["m"], K.x(Vector3(xc + cw * 0.25, 0, zrow + 3.4)), 1.4, "repaired")
		KitProps.planter(bs["f"], K.x(Vector3(xc + cw * 0.25, 0, zrow + 3.4)), 1.4, "restored")
		# [V07] lit windows when restored: a warm pane on the front window's glass, inside its frame
		K.bx(bs["f"], "trim:warm", Vector3(1.0, 0.9, 0.02), K.x(Vector3(xc + (cw - 1.4) * 0.22, 1.75, zrow + 2.6 + 0.06)))
	# behind the row: a net shed, an upturned boat on trestles, lobster pots, a bench
	K.shed(s, K.x(Vector3(-h + 3.0, 0, -h + 3.0), Vector3(0, 180, 0)), 3.6, 2.6, 2.5, K.TIMBER, K.ROOF)
	_solid(c, tb, Vector2(-h + 3.0, -h + 3.0), Vector3(3.8, 2.7, 2.8))
	for x: float in [2.0, 4.6]:
		K.bx(s, K.TIMBER_DARK, Vector3(0.12, 0.7, 1.4), K.x(Vector3(x, 0.35, -h + 3.5)))
	K.boat(s, K.x(Vector3(3.3, 1.35, -h + 3.5), Vector3(180, 90, 0)), 4.2, HULLS[c.rng.randi() % HULLS.size()])
	_solid(c, tb, Vector2(3.3, -h + 3.5), Vector3(4.6, 1.4, 1.6))
	for k: int in 4:
		_pot(s, K.x(Vector3(-2.0 + (k % 2) * 0.8, (k / 2) * 0.5, -h + 2.2)))
	_bench(s, K.x(Vector3(0, 0, h - 2.0), Vector3(0, 180, 0)))
	c.keep_off(r.grow(0.2))
	_commit(c, bs, tb, "LakeCottages")
	_commit_split(c, sp, tb, "LakeCottages")


## A lobster pot: a slatted timber half-barrel.
func _pot(b: KitMesh.Builder, t: Transform3D) -> void:
	K.bx(b, K.TIMBER_DARK, Vector3(0.7, 0.06, 0.5), t * K.x(Vector3(0, 0.03, 0)))
	for k: int in 4:
		var a: float = PI * (k + 0.5) / 4.0
		K.bx(b, K.TIMBER, Vector3(0.7, 0.04, 0.12), t * K.x(Vector3(0, 0.05 + sin(a) * 0.4, cos(a) * 0.25), Vector3(rad_to_deg(a) - 90.0, 0, 0)))


## The waterfront: a shore path with a rope rail along the water, a jetty out into the lake with
## boats, two boathouses and a slipway, net poles, buoys.
func _shore(c: BaseCharacter) -> void:
	var bs: Dictionary = _builders(c.rng.randi() % 9000 + 301)
	var s: KitMesh.Builder = bs["s"]
	var sp: Dictionary = _split(c.hub_index * 31 + 501)
	# the shore path covers ~70 m of the water's edge, whatever its distance
	var span: float = clampf(35.0 / maxf(float(water.get("r", 100.0)), 40.0), 0.3, 0.85)
	var n: int = 24
	var pts: Array[Vector3] = []
	var shore: Array[float] = []
	for k: int in n + 1:
		var a: float = wa - span + 2.0 * span * float(k) / n
		var re: float = c.town_r - 6.0
		var rs: float = -1.0
		if near:
			rs = K.shore_r(c, a, 20.0, c.town_r + 40.0)
			if rs > 0.0:
				re = minf(re, rs - 3.2)
		shore.append(rs)
		pts.append(Vector3(cos(a) * re, 0.15, sin(a) * re))
	# shore path: runs of free points, a timber path with a rope on posts on the water side
	var run := PackedVector3Array()
	var lamp_tops: Array[Vector3] = []
	for k: int in pts.size():
		var p: Vector3 = pts[k]
		var ok: bool = c.is_free(Rect2(Vector2(p.x, p.z) - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), 0.0)
		if ok:
			run.append(p)
		if (not ok or k == pts.size() - 1) and run.size() >= 2:
			for k2: String in ["b", "r"]:  # [V07] missing boards while broken, whole once mended
				K.boardwalk(sp[k2], run, 2.6, -3.5, 0.0, k2 == "b")
			_bump("path_m", run[0].distance_to(run[run.size() - 1]))
			for i: int in run.size():
				var q: Vector3 = run[i]
				var out: Vector3 = Vector3(q.x, 0, q.z).normalized()
				var post: Vector3 = q + out * 1.5
				s.rod(K.TIMBER_DARK, Vector3(post.x, -1.0, post.z), Vector3(post.x, 1.0, post.z), 0.08, 5)
				if i < run.size() - 1:
					var nx: Vector3 = run[i + 1] + Vector3(run[i + 1].x, 0, run[i + 1].z).normalized() * 1.5
					var mid: Vector3 = (post + nx) * 0.5 + Vector3(0, 0.75, 0)
					s.rod("paint:#b8a27a", post + Vector3(0, 0.9, 0), mid, 0.025, 4)
					s.rod("paint:#b8a27a", mid, nx + Vector3(0, 0.9, 0), 0.025, 4)
				if i % 4 == 2:
					var lp: Vector3 = q - out * 1.2
					KitProps.lamp_post(s, Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), Vector3(lp.x, 0.0, lp.z)), 4.0, "repaired")
					lamp_tops.append(Vector3(lp.x, 4.1, lp.z))
			run = PackedVector3Array()
		elif not ok:
			run = PackedVector3Array()
	# the jetty straight out from the middle of the shore
	var mid_k: int = n / 2
	var base: Vector3 = pts[mid_k]
	var out_d := Vector3(cos(wa), 0, sin(wa))
	var side := Vector3(-out_d.z, 0, out_d.x)
	var jl: float = 26.0
	jetty_base = base
	jetty_dir = out_d
	var jp := PackedVector3Array([base + out_d * 1.0, base + out_d * (1.0 + jl)])
	jp[0].y = 0.3
	jp[1].y = 0.3
	for k2: String in ["b", "r"]:
		K.boardwalk(sp[k2], jp, 2.8, -4.5, 0.0, k2 == "b")
		K.boardwalk(sp[k2], PackedVector3Array([jp[1] - side * 5.0, jp[1] + side * 5.0]), 2.8, -4.5, 0.0, k2 == "b")
	_bump("jetty_m", jl)
	# cleats, a lamp at the end, boats moored along both sides
	for k: int in 5:
		var cp: Vector3 = base + out_d * (5.0 + k * 5.0)
		for sd: float in [-1.0, 1.0]:
			var cl: Vector3 = cp + side * sd * 1.25
			s.cyl("dark_steel", 0.09, 0.25, K.x(Vector3(cl.x, 0.3, cl.z)), 0.02, 6)
			if (k + (1 if sd > 0.0 else 0)) % 2 == 0 and k < 4:
				var bp: Vector3 = cp + side * sd * 2.7
				var y: float = WATER_Y - 0.12
				var yaw: float = atan2(out_d.x, out_d.z) + c.rng.randf_range(-0.08, 0.08)
				var bl: float = c.rng.randf_range(3.8, 4.8)
				var hull: String = HULLS[(k * 2 + int(sd > 0.0)) % HULLS.size()]
				if k == 1 and wake == null:
					# [V07] the swamped boat: its own node, bailed out on the wake (lake_light_boat.gd)
					_make_wake(c, Transform3D(Basis(Vector3.UP, yaw), Vector3(bp.x, y, bp.z)), bl, hull, sd, Vector3(cl.x, 0.42, cl.z), out_d)
				else:
					K.boat(s, Transform3D(Basis(Vector3.UP, yaw), Vector3(bp.x, y, bp.z)), bl, hull)
					s.rod("paint:#b8a27a", Vector3(cl.x, 0.42, cl.z), bp + out_d * 1.8 + Vector3(0, 0.25, 0), 0.02, 3)
				_bump("boats")
	var end: Vector3 = jp[1]
	KitProps.lamp_post(s, Transform3D(Basis(Vector3.UP, atan2(out_d.x, out_d.z)), end + side * 4.2 + Vector3(0, 0.0, 0)), 3.6, "repaired")
	lamp_tops.append(end + side * 4.2 + Vector3(0, 3.7, 0))
	# [V07] the jetty's end lamp is the one seen from the water and the yard: it takes the first of
	# the four lights (it came last and went unlit whenever the shore path had four lamps)
	if s.lights.size() > 1:
		s.lights.push_front(s.lights.pop_back())
	lights.append_array(K.lamps(c, s, Transform3D.IDENTITY, 4))
	# bunting along the jetty (restored): poles at both ends
	var fb: KitMesh.Builder = bs["f"]
	# [V07] the day's catch (restored): fish crates stacked by the bailed boat's cleat, a coil of rope,
	# a net heaped on the boards; all on the deck (y 0.3), clear of the walkway's middle
	var cp2: Vector3 = base + out_d * 8.6 + side * 0.75
	for k: int in 3:
		var q2: Vector3 = cp2 + out_d * (float(k % 2) * 0.62) + Vector3(0, 0.3 + float(k / 2) * 0.3, 0)
		K.box(fb, K.TIMBER, Vector3(0.55, 0.28, 0.4), Transform3D(Basis(Vector3.UP, atan2(out_d.x, out_d.z)), q2 + Vector3(0, 0.14, 0)), 0.01)
		for j: int in 5:
			fb.add("paint:#b8c4c8", KitMesh.pebble(j % 4), Transform3D(Basis(Vector3.UP, j * 1.3).scaled(Vector3(0.09, 0.045, 0.2)), q2 + side * (-0.16 + j * 0.08) + Vector3(0, 0.27, 0)), -1.0, 0.0)
	fb.add("paint:#b8a27a", KitMesh.lathe(PackedVector3Array([Vector3(0.12, 0, 0), Vector3(0.32, 0.02, 1), Vector3(0.34, 0.12, 1), Vector3(0.14, 0.12, 0)]), 10), Transform3D(Basis(), cp2 + out_d * 2.0 + Vector3(0, 0.3, 0)))
	K.box(fb, "paint:#4a5a4e", Vector3(0.9, 0.16, 0.7), Transform3D(Basis(Vector3.UP, 0.4), cp2 - out_d * 1.2 + Vector3(0, 0.38, 0)), 0.06, 2)
	var a0: Vector3 = base + out_d * 2.0 + side * 1.4
	var a1: Vector3 = end - out_d * 1.0 + side * 1.4
	for p: Vector3 in [a0, a1]:
		fb.rod("paint:#d8d2c4", p + Vector3(0, 0.3, 0), p + Vector3(0, 3.6, 0), 0.05, 5)
	var m: int = int(a0.distance_to(a1) / 0.7)
	for k: int in m:
		var t: float = (k + 0.5) / m
		var p2: Vector3 = a0.lerp(a1, t) + Vector3(0, 3.5 - sin(t * PI) * 1.2, 0)
		var col: String = ["paint:#c4452e", "paint:#e8c25a", "paint:#f0e6cc", "paint:#3d6a8a"][k % 4]
		K.bx(fb, col, Vector3(0.3, 0.34, 0.02), Transform3D(Basis(Vector3.UP, atan2(-out_d.z, out_d.x)) * Basis(Vector3(0, 0, 1), PI * 0.25), p2 - Vector3(0, 0.2, 0)))
	# boathouses either side of the jetty, on the land at the water's edge, and a slipway
	for sd: float in [-1.0, 1.0]:
		var bk: int = clampi(mid_k + int(sd * 5.0), 0, n)
		var q: Vector3 = pts[bk]
		var o: Vector3 = Vector3(q.x, 0, q.z).normalized()
		var hp: Vector3 = q - o * 6.5
		hp.y = 0.0
		var yaw2: float = atan2(o.x, o.z)
		var r2 := Rect2(Vector2(hp.x, hp.z) - Vector2(4.5, 4.5), Vector2(9.0, 9.0))
		if not c.is_free(r2, 0.0):
			continue
		var bt := Transform3D(Basis(Vector3.UP, yaw2), hp)
		K.cottage(s, bt * K.x(Vector3.ZERO, Vector3(0, 90, 0)), 9.0, 6.0, 3.0, K.TIMBER, K.ROOF, false)
		K.box(s, K.TIMBER_DARK, Vector3(3.6, 2.6, 0.1), bt * K.x(Vector3(0, 1.6, 3.05)))
		c.solid(hp, Vector3(6.2, 4.0, 9.2), yaw2)
		_bump("boathouses")
		# slipway from its doors down into the water
		var slip: Vector3 = hp + o * 6.5
		K.box(s, "concrete", Vector3(3.6, 0.3, 7.0), Transform3D(Basis(Vector3.UP, yaw2) * Basis(Vector3(1, 0, 0), deg_to_rad(7.0)), slip + Vector3(0, -0.35, 0)), 0.04)
		# nets drying on poles beside it
		var np: Vector3 = hp - Basis(Vector3.UP, yaw2) * Vector3(4.8, 0, 0) * sd
		for k: int in 2:
			var pp: Vector3 = np + Basis(Vector3.UP, yaw2) * Vector3(0, 0, -2.0 + k * 4.0)
			s.rod(K.TIMBER_DARK, pp, pp + Vector3(0, 2.4, 0), 0.06, 5)
		var na: Vector3 = np + Basis(Vector3.UP, yaw2) * Vector3(0, 2.0, -2.0)
		var nb: Vector3 = np + Basis(Vector3.UP, yaw2) * Vector3(0, 2.0, 2.0)
		K.bx(s, "paint:#4a5a4e", Vector3(0.03, 1.6, 4.0), Transform3D(Basis(Vector3.UP, yaw2), (na + nb) * 0.5 - Vector3(0, 0.7, 0)))
		c.solid(np, Vector3(0.5, 2.4, 4.2), yaw2)
	# buoys and old piles in the water
	if near:
		for k: int in n + 1:
			if shore[k] < 0.0 or k % 3 != 0:
				continue
			var a2: float = wa - span + 2.0 * span * float(k) / n
			var o2 := Vector2(cos(a2), sin(a2))
			var d2: float = shore[k] + c.rng.randf_range(6.0, 16.0)
			var bp2: Vector2 = o2 * d2
			if not c.wet(bp2.x, bp2.y):
				continue
			if k % 2 == 0:
				s.add("paint:#d0582c", KitMesh.pebble(k % 4), K.x(Vector3(bp2.x, WATER_Y - 0.1, bp2.y)) * Transform3D(Basis().scaled(Vector3(0.5, 0.6, 0.5)), Vector3.ZERO))
				_bump("buoys")
			else:
				s.rod(K.TIMBER_DARK, Vector3(bp2.x, -6.0, bp2.y), Vector3(bp2.x + c.rng.randf_range(-0.4, 0.4), c.rng.randf_range(0.6, 1.4), bp2.y), 0.16, 6)
				_bump("piles")
	_commit(c, bs, Transform3D.IDENTITY, "Lakeside")
	_commit_split(c, sp, Transform3D.IDENTITY, "Lakeside")


# --- [V07] Pieces by level, the swamped boat's wake ---------------------------------------------

func _split(seed_v: int) -> Dictionary:
	return {"b": KitMesh.Builder.new(seed_v + 11), "m": KitMesh.Builder.new(seed_v + 12), "r": KitMesh.Builder.new(seed_v + 13)}


func _commit_split(c: BaseCharacter, sp: Dictionary, xf: Transform3D, tag: String) -> void:
	var span: Dictionary = {"b": [1, 1], "m": [2, 3], "r": [2, 5]}
	for k: String in ["b", "m", "r"]:
		var b: KitMesh.Builder = sp[k]
		if b.surf.is_empty():
			continue
		var mi: MeshInstance3D = c.add_kit(b, xf, c.state)
		K.apply(mi, c.state, c.level >= 2)
		mi.name = "%s_%s" % [tag, k]
		mis.append(mi)  # structure: the state's paint applies (green_look.set_state)
		_by_level.append([mi, span[k][0], span[k][1]])
		mi.visible = c.level >= int(span[k][0]) and c.level <= int(span[k][1])


func set_state(c: BaseCharacter, state: String, level: int) -> void:
	super.set_state(c, state, level)
	for e: Array in _by_level:
		var mi: MeshInstance3D = e[0]
		if is_instance_valid(mi):
			mi.visible = level >= int(e[1]) and level <= int(e[2])
	# The boat: bailed out once on a live broken -> powered change (the base woken in play); a load, a
	# base streamed back in or a repeated update shows it afloat at once.
	if is_instance_valid(wake):
		var powered: bool = level >= 2
		var live: bool = _last_state == "broken" and powered and wake.is_inside_tree()
		if not powered:
			wake.show_swamped()
		elif live:
			wake.play()
		elif not wake.playing:
			wake.show_settled()
		wake.refresh(state, powered)
	_last_state = state


## The swamped boat as a moving part, moored to its cleat on the jetty.
func _make_wake(c: BaseCharacter, xf: Transform3D, l: float, hull: String, sd: float, cleat: Vector3, out_d: Vector3) -> void:
	wake = LakeLightBoat.new()
	wake.name = "SwampedBoat"
	c.add_child(wake)
	wake.setup(xf, l, hull, sd, cleat, out_d, WATER_Y, c.hub_index * 31 + 907, c.state, c.level >= 2)
	wake.show_swamped()
