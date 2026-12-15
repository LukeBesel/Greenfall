extends "res://planet/sites/character/green_look.gd"
## Tank Hill (hub 3, suburb): the town's water works on its hill. A cluster of riveted water towers on
## braced legs with ladders and catwalks, a covered reservoir (a grassed concrete roof with mushroom
## vents and hatches) and its brick pump house, pipe runs between them, and terraces of cottages
## with front gardens round them. Broken: rust and faded paint, dry grass on the reservoir, bare
## gardens. Restored: clean paint, a green roof, flowers by the doors, warm lamps.
## [V03] The reservoir's float gauge and the valve on its main (tank_hill_gauge.gd): woken in play,
## the valve is opened, the dial comes up and the gauge's pointer creeps down into the green: full.

const TANK_PAINT: Array[String] = ["paint:#8e9786", "paint:#9a5a3e", "paint:#c9bfa4"]

var picks: Dictionary = {}  # role -> Array[Vector2i]
## [V03] The reservoir's gauge and main valve: plays once on a live wake.
var gauge: TankHillGauge
var _last_state: String = ""


func plan(c: BaseCharacter) -> void:
	var bl: Dictionary = c.blocks()
	var used: Dictionary = {}
	var want: Array = [
		["towers", [Vector2i(0, -2), Vector2i(1, -2), Vector2i(-1, -2), Vector2i(0, 2)], 1],
		["reservoir", [Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 1), Vector2i(-1, 1)], 1],
		["terrace", [Vector2i(-1, -1), Vector2i(-1, 1), Vector2i(1, 1), Vector2i(-2, -1), Vector2i(2, -1), Vector2i(-2, 0), Vector2i(2, 0)], 3],
	]
	for w: Array in want:
		var role: String = w[0]
		picks[role] = []
		for key: Vector2i in w[1]:
			if (picks[role] as Array).size() >= int(w[2]):
				break
			if bl.has(key) and not used.has(key):
				used[key] = true
				(picks[role] as Array).append(key)
				c.clear_block(key, CityLayout.Block.BUILDINGS)


func build(c: BaseCharacter) -> void:
	for role: String in picks:
		for key: Vector2i in picks[role]:
			var bd: Dictionary = c.blocks().get(key, {})
			if bd.is_empty():
				continue
			var r: Rect2 = bd["rect"]
			var tb: Transform3D = _block_xf(r)
			var bs: Dictionary = _builders(c.rng.randi() % 9000 + key.x * 31 + key.y * 7)
			var h: float = r.size.x * 0.5 - 0.6
			match role:
				"towers":
					_towers(c, tb, bs, h)
				"reservoir":
					_reservoir(c, tb, bs, h)
				_:
					_terraces(c, tb, bs, h)
			c.keep_off(r.grow(0.2))
			_commit(c, bs, tb, "TankHill")
			await BuildBudget.check("site:character")
	print("[base-look] tank_hill: %s, %s" % [str(picks), str(stats)] + " tris %d" % _tris())


## A riveted water tower: four braced legs, a cylindrical tank with a conical roof, a catwalk with a
## railing round its foot, a ladder, the fall pipe down the middle.
static func water_tower(b: KitMesh.Builder, t: Transform3D, legs_h: float, r: float, tank_h: float, paint: String, broken: bool) -> void:
	var lr: float = r * 0.78
	var corners: Array[Vector3] = []
	for k: int in 4:
		var a: float = PI * 0.25 + k * PI * 0.5
		corners.append(Vector3(cos(a) * lr, 0, sin(a) * lr))
	for k: int in 4:
		var p: Vector3 = corners[k]
		var foot: Vector3 = p * 1.25
		b.rod("steel", t * foot, t * (p + Vector3(0, legs_h, 0)), 0.16, 6)
		b.box("concrete", Vector3(0.9, 0.5, 0.9), t * K.x(foot + Vector3(0, 0.25, 0)), 0.05)
		var q: Vector3 = corners[(k + 1) % 4]
		for lv: float in [0.3, 0.62]:
			var y0: float = legs_h * lv
			var y1: float = legs_h * (lv + 0.3)
			var pa: Vector3 = foot.lerp(p, lv) + Vector3(0, y0, 0)
			var qb: Vector3 = (q * 1.25).lerp(q, lv + 0.3) + Vector3(0, y1, 0)
			if not (broken and b.rng.randf() < 0.2):
				b.rod("steel", t * pa, t * qb, 0.05, 4)
			b.rod("steel", t * pa, t * ((q * 1.25).lerp(q, lv) + Vector3(0, y0, 0)), 0.06, 4)
	b.rod("paint:#5a5f60", t * Vector3(0, 0.0, 0), t * Vector3(0, legs_h, 0), 0.24, 8)
	# tank, rivet bands, roof, finial
	b.cyl(paint, r, tank_h, t * K.x(Vector3(0, legs_h, 0)), 0.08, 20)
	for k: int in 3:
		b.add(paint, KitMesh.bevel_cylinder(r + 0.04, 0.08, 0.02, 20), t * K.x(Vector3(0, legs_h + tank_h * (k + 1) / 4.0, 0)))
	var roof := PackedVector3Array([Vector3(0, 0, 0), Vector3(r + 0.25, 0, 1), Vector3(r + 0.2, 0.15, 1), Vector3(0.25, r * 0.55, 0), Vector3(0, r * 0.6, 0)])
	b.add(paint, KitMesh.lathe(roof, 20), t * K.x(Vector3(0, legs_h + tank_h, 0)))
	b.cyl("dark_steel", 0.12, 0.6, t * K.x(Vector3(0, legs_h + tank_h + r * 0.58, 0)), 0.02, 6)
	# catwalk ring and railing
	b.add("dark_steel", KitMesh.bevel_cylinder(r + 0.9, 0.08, 0.02, 20), t * K.x(Vector3(0, legs_h - 0.1, 0)))
	var n: int = 16
	for k: int in n:
		var a0: float = TAU * k / n
		var a1: float = TAU * (k + 1) / n
		var p0 := Vector3(cos(a0), 0, sin(a0)) * (r + 0.85) + Vector3(0, legs_h, 0)
		var p1 := Vector3(cos(a1), 0, sin(a1)) * (r + 0.85) + Vector3(0, legs_h, 0)
		b.rod("paint:rail", t * p0, t * (p0 + Vector3(0, 1.0, 0)), 0.025, 4)
		if not (broken and k % 5 == 2):
			b.rod("paint:rail", t * (p0 + Vector3(0, 1.0, 0)), t * (p1 + Vector3(0, 1.0, 0)), 0.03, 4)
	K.ladder(b, t * K.x(Vector3(0, 0, r * 1.05 + 0.4)), legs_h, "paint:rail")
	K.ladder(b, t * K.x(Vector3(0, legs_h, r + 0.05)), tank_h, "paint:rail")


func _towers(c: BaseCharacter, tb: Transform3D, bs: Dictionary, h: float) -> void:
	var s: KitMesh.Builder = bs["s"]
	K.bx(bs["d"], "paint:#5e5236", Vector3(h * 2.0 + 0.6, 0.04, h * 2.0 + 0.6), K.x(Vector3(0, 0.02, 0)))
	K.bx(bs["g"], "leaves", Vector3(h * 2.0 + 0.6, 0.04, h * 2.0 + 0.6), K.x(Vector3(0, 0.02, 0)))
	var spots: Array = [[Vector2(-4.5, -3.5), 13.0, 3.2], [Vector2(5.0, -4.0), 10.5, 2.6], [Vector2(0.5, 5.0), 8.0, 2.2]]
	for i: int in spots.size():
		var sp: Vector2 = spots[i][0]
		var lh: float = spots[i][1]
		var rr: float = spots[i][2]
		if not c.is_free(_site_rect(tb, sp, Vector2(rr * 2.2, rr * 2.2)), 0.0):
			continue
		water_tower(s, K.x(Vector3(sp.x, 0, sp.y)), lh, rr, rr * 1.3, TANK_PAINT[i % TANK_PAINT.size()], c.state == "broken")
		_solid(c, tb, sp, Vector3(rr * 2.0, lh + rr * 2.0, rr * 2.0))
		_bump("towers")
		# fall pipe out along the ground to the block's back edge
		KitProps.pipe_run(s, Transform3D.IDENTITY, PackedVector3Array([Vector3(sp.x, 0.35, sp.y), Vector3(sp.x, 0.35, -h + 0.8), Vector3(0, 0.35, -h + 0.8)]), 0.22, "paint:#4c5558")
	# a chain-link-free low wall round the works, a valve hut
	K.shed(s, K.x(Vector3(6.5, 0, 6.0), Vector3(0, 180, 0)), 3.0, 2.6, 2.6, K.BRICK, K.ROOF)
	_solid(c, tb, Vector2(6.5, 6.0), Vector3(3.2, 2.8, 2.8))
	_hedge_ring(s, h, 4.0)
	KitProps.lamp_post(s, K.x(Vector3(-2.5, 0, h - 1.4)), 4.4, "repaired")
	lights.append_array(K.lamps(c, s, tb, 1))


## The covered reservoir: a long low concrete box with a grass roof, mushroom vents and hatches, a
## railing round the roof, steps up; the brick pump house in front with pipes into it.
func _reservoir(c: BaseCharacter, tb: Transform3D, bs: Dictionary, h: float) -> void:
	var s: KitMesh.Builder = bs["s"]
	var w: float = h * 2.0 - 2.0
	var d: float = h * 2.0 - 8.0
	var zc: float = -3.0
	s.box("concrete", Vector3(w, 1.9, d), K.x(Vector3(0, 0.95, zc)), 0.12, 2)
	K.bx(bs["g"], "leaves", Vector3(w - 0.4, 0.12, d - 0.4), K.x(Vector3(0, 1.95, zc)))
	K.bx(bs["d"], "paint:#5e5236", Vector3(w - 0.4, 0.12, d - 0.4), K.x(Vector3(0, 1.95, zc)))
	for ix: int in 4:
		for iz: int in 2:
			var vp := Vector3(-w * 0.375 + ix * w * 0.25, 1.9, zc - d * 0.25 + iz * d * 0.5)
			s.cyl("concrete", 0.22, 0.9, K.x(vp), 0.03, 8)
			s.add("dark_steel", KitMesh.bevel_cylinder(0.5, 0.18, 0.04, 10), K.x(vp + Vector3(0, 0.9, 0)))
	K.box(s, "dark_steel", Vector3(1.2, 0.5, 1.2), K.x(Vector3(w * 0.3, 2.15, zc + d * 0.1)))
	K.box(s, "dark_steel", Vector3(1.2, 0.5, 1.2), K.x(Vector3(-w * 0.3, 2.15, zc - d * 0.1)))
	var hw: float = w * 0.5 - 0.15
	var hd: float = d * 0.5 - 0.15
	var st: String = "broken" if c.state == "broken" else "repaired"
	for e: Array in [[Vector3(-hw, 1.9, zc - hd), Vector3(hw, 1.9, zc - hd)], [Vector3(hw, 1.9, zc - hd), Vector3(hw, 1.9, zc + hd)],
			[Vector3(hw, 1.9, zc + hd), Vector3(-hw, 1.9, zc + hd)], [Vector3(-hw, 1.9, zc + hd), Vector3(-hw, 1.9, zc - hd)]]:
		KitProps.railing(s, Transform3D.IDENTITY, e[0], e[1], 1.0, "paint:rail", st)
	KitProps.stairs(s, K.x(Vector3(-w * 0.5 + 2.0, 0, zc + d * 0.5 + 0.1)), 1.9, 2.6, 1.0, "paint:rail", st)
	_solid(c, tb, Vector2(0, zc), Vector3(w, 2.0, d))
	# pump house
	var ph := Vector2(3.5, h - 3.6)
	K.cottage(s, K.x(Vector3(ph.x, 0, ph.y)), 6.0, 4.4, 3.2, K.BRICK, K.ROOF, true)
	_solid(c, tb, ph, Vector3(6.3, 4.0, 4.6))
	for px: float in [1.6, 5.4]:
		KitProps.pipe_run(s, Transform3D.IDENTITY, PackedVector3Array([Vector3(px, 0.6, zc + d * 0.5), Vector3(px, 0.6, ph.y - 2.3)]), 0.24, "paint:#4c5558")
	K.water_butt(s, K.x(Vector3(-0.2, 0.1, ph.y + 1.5)))
	_make_gauge(c, tb, w, d, zc, ph)
	# planters by the door (flowers when restored)
	KitProps.planter(bs["f"], K.x(Vector3(-4.0, 0, h - 1.8)), 2.4, "restored")
	KitProps.planter(s, K.x(Vector3(-4.0, 0, h - 1.8)), 2.4, "broken")
	_solid(c, tb, Vector2(-4.0, h - 1.8), Vector3(2.4, 0.6, 0.8))
	_bump("reservoir")


## [V03] The float gauge on the ground at the reservoir's front-west corner, its back to the wall
## (facing the street to the west, the yard on the slant), the valve on the west main between the
## reservoir and the pump house.
func _make_gauge(c: BaseCharacter, tb: Transform3D, w: float, d: float, zc: float, ph: Vector2) -> void:
	if gauge != null:
		return  # one reservoir per base
	var gp := Vector3(-w * 0.5 - 0.45, 0.0, zc + d * 0.5 - 1.6)
	var front: float = zc + d * 0.5
	gauge = TankHillGauge.new()
	gauge.name = "ReservoirGauge"
	gauge.transform = tb
	c.add_child(gauge)
	gauge.sleeve = Vector3(0.3, 1.9, -1.2)  # on the roof, 0.75 m in from the wall
	gauge.setup(c.hub_index * 37 + 11, Transform3D(Basis(Vector3.UP, -PI * 0.5), gp), Transform3D(Basis(), Vector3(1.6, 0.6, (front + ph.y - 2.3) * 0.5)))
	_solid(c, tb, Vector2(gp.x - 0.05, gp.z), Vector3(0.6, TankHillGauge.PULLEY_Y + 0.3, 1.3))
	gauge.show_broken()


func set_state(c: BaseCharacter, state: String, level: int) -> void:
	super.set_state(c, state, level)
	# [V03] Played once on a live broken -> powered change; a load, the base streamed back in or a
	# repeated update shows the reservoir full at once.
	if is_instance_valid(gauge):
		var on: bool = state != "broken"
		var live: bool = _last_state == "broken" and on and gauge.is_inside_tree()
		gauge.set_look(state)
		if not on:
			gauge.show_broken()
		elif live:
			gauge.play()
		elif not gauge.playing:
			gauge.show_settled()
	_last_state = state


## Two terraces of cottages back to back: a row facing the yard-side street and a row facing away,
## each with front gardens behind low picket fences, back gardens with sheds between.
func _terraces(c: BaseCharacter, tb: Transform3D, bs: Dictionary, h: float) -> void:
	var s: KitMesh.Builder = bs["s"]
	K.bx(bs["d"], "paint:#5e5236", Vector3(h * 2.0, 0.04, 6.0), K.x(Vector3(0, 0.02, 0)))
	K.bx(bs["g"], "leaves", Vector3(h * 2.0, 0.04, 6.0), K.x(Vector3(0, 0.02, 0)))
	var n: int = 4
	var cw: float = (h * 2.0 - 1.0) / n
	for side: float in [1.0, -1.0]:
		var rt: Transform3D = K.x(Vector3.ZERO, Vector3(0, 0.0 if side > 0.0 else 180.0, 0))
		var zrow: float = h - 5.2
		if not c.is_free(_site_rect(tb * rt, Vector2(0, zrow), Vector2(h * 2.0 - 1.0, 5.6)), -0.5):
			continue
		for k: int in n:
			var xc: float = -h + 0.5 + (k + 0.5) * cw
			var wall: String = K.WALLS[(k + (0 if side > 0.0 else 2) + c.rng.randi() % 2) % K.WALLS.size()]
			K.cottage(s, rt * K.x(Vector3(xc, 0, zrow)), cw - 0.02, 5.4, 3.4 + (k % 2) * 0.3, wall, K.ROOF if k % 3 else K.ROOF_TILE, k % 2 == 0)
			_bump("cottages")
			# front garden: picket fence with a gate, a planter by the door
			var fz: float = zrow + 2.7 + 2.2
			K.picket(s, rt * Vector3(xc - cw * 0.5 + 0.1, 0, fz), rt * Vector3(xc + cw * 0.5 - 0.1, 0, fz), 0.8, 1.1, c.state == "broken")
			KitProps.planter(bs["f"], rt * K.x(Vector3(xc + cw * 0.22, 0, zrow + 3.6)), 1.4, "restored")
			KitProps.planter(s, rt * K.x(Vector3(xc + cw * 0.22, 0, zrow + 3.6)), 1.4, "broken")
			K.bx(bs["g"], "leaves", Vector3(cw - 0.4, 0.04, 1.9), rt * K.x(Vector3(xc, 0.03, zrow + 3.8)))
			K.bx(bs["d"], "paint:#5e5236", Vector3(cw - 0.4, 0.04, 1.9), rt * K.x(Vector3(xc, 0.03, zrow + 3.8)))
		var st := rt * K.x(Vector3(0, 0, zrow))
		var p: Vector3 = st.origin
		c.solid(tb * p, Vector3(h * 2.0 - 1.0, 4.0, 5.6), tb.basis.get_euler().y + (0.0 if side > 0.0 else PI))
		# back gardens: a shed and a washing line
		var bz: float = zrow - 4.2
		K.shed(s, rt * K.x(Vector3(-h + 3.0, 0, bz), Vector3(0, 180, 0)), 2.0, 1.6, 2.1)
		_solid(c, tb, Vector2((rt * Vector3(-h + 3.0, 0, bz)).x, (rt * Vector3(-h + 3.0, 0, bz)).z), Vector3(2.1, 2.2, 1.8))
		for k: int in 2:
			var lx: float = -2.0 + k * 6.0
			s.rod("dark_steel", rt * Vector3(lx, 0, bz), rt * Vector3(lx, 2.0, bz), 0.04, 4)
		s.rod("paint:#d8d2c4", rt * Vector3(-2.0, 1.95, bz), rt * Vector3(4.0, 1.85, bz), 0.012, 3)
		for k: int in 5:
			var cx: float = -1.3 + k * 1.1
			var col: String = ["paint:#e8e2d4", "paint:#a34a3a", "paint:#5a7a96", "paint:#e8e2d4", "paint:#d4b45a"][k]
			K.bx(bs["f"], col, Vector3(0.6, 0.7, 0.02), rt * K.x(Vector3(cx, 1.5, bz)))
