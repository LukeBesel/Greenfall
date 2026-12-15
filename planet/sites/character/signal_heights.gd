extends "res://planet/sites/character/town_look.gd"
## Signal Heights: tall downtown with the sky full of antennas. The towers round the yard carry
## lattice masts and dishes on their roofs (leaning and drooping while broken, upright and aimed,
## red lamps on top, when repaired). One block beside the yard is opened for the old star-chart
## house: a stone drum under a patina dome with its observing slit, a portico facing the yard and a
## star map set in the paving in front. Asleep, the dome is parked with its slit turned away and the
## shutter shut; woken in play, it turns its slit out over the yard, rolls the shutter back and lowers
## the telescope to its sightline (signal_dome.gd, issue 98 V01). Repaired or restored, it stands open.

var _obs: Vector2i = Vector2i(99, 99)
## The observatory's dome, shutter and telescope (signal_dome.gd): parked while the base sleeps,
## turned open to its sightline on the wake.
var dome: SignalDome
var _last_state: String = ""


func plan(c: BaseCharacter) -> void:
	for key: Vector2i in [Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1)]:
		var b: Variant = c.blocks().get(key)
		if not b is Dictionary:
			continue
		var r: Rect2 = (b as Dictionary)["rect"]
		var dry: bool = true
		for p: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
			if c.wet(p.x, p.y):
				dry = false
		if dry:
			_obs = key
			c.clear_block(key)
			(c.blocks()[key] as Dictionary)["character"] = true  # StreetFurniture dumps no wrecks here
			return


func build(c: BaseCharacter) -> void:
	var bl: Dictionary = c.blocks()
	if bl.has(_obs):
		var bt := Batch.new(c.rng.seed + 23)
		_observatory(c, bt, (bl[_obs] as Dictionary)["rect"])
		flush(c, bt, "observatory")
		await BuildBudget.check("site:character")
	var bt2 := Batch.new(c.rng.seed + 31)
	_roof_masts(c, bt2)
	flush(c, bt2, "roofs")
	print("[base-look] signal_heights: star-chart house on block %s, %d solids" % [str(_obs), c.foot.size()])


## Masts and dishes on the roofs of the tall, unbroken towers near the yard.
func _roof_masts(c: BaseCharacter, bt: Batch) -> void:
	var roofs: Array = []
	for key: Vector2i in c.blocks():
		if maxi(absi(key.x), absi(key.y)) > 2 or key == _obs:
			continue
		for bd: Dictionary in (c.blocks()[key] as Dictionary).get("buildings", []):
			if int(bd.get("floors", 0)) >= 6 and not bool(bd.get("ruined", false)):
				roofs.append(bd)
	roofs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["floors"]) > int(b["floors"]))
	var n: int = 0
	for bd: Dictionary in roofs:
		if n >= 14:
			break
		var r: Rect2 = bd["rect"]
		if r.size.x < 6.0 or r.size.y < 6.0:
			continue
		var y: float = float(bd["floors"]) * 3.0
		var ctr: Vector2 = r.get_center()
		var off := Vector2(c.rng.randf_range(-0.25, 0.25) * r.size.x, c.rng.randf_range(-0.25, 0.25) * r.size.y)
		var t := Transform3D(_yaw(c.rng.randf() * TAU), Vector3(ctr.x + off.x, y, ctr.y + off.y))
		var dish_first: bool = n % 3 == 1
		for grp: String in ["alive", "broken"]:
			var st: String = "repaired" if grp == "alive" else "broken"
			var g: KitMesh.Builder = bt.g(grp)
			if dish_first:
				g.box("concrete", Vector3(1.6, 0.3, 1.6), t * _x(Vector3(0, 0.15, 0)), 0.04)
				KitProps.dish(g, t * _x(Vector3(0, 0.3, 0)), c.rng.randf_range(1.0, 1.5) if grp == "alive" else 1.25, st, true)
			else:
				KitProps.antenna(g, t, 5.0 + float(n % 3) * 1.5, st)
		n += 1


func _observatory(c: BaseCharacter, bt: Batch, r: Rect2) -> void:
	var ctr: Vector2 = r.get_center()
	var to_yard: Vector2 = (-ctr).normalized()
	if absf(to_yard.x) > absf(to_yard.y):
		to_yard = Vector2(signf(to_yard.x), 0.0)
	else:
		to_yard = Vector2(0.0, signf(to_yard.y))
	var yaw: float = atan2(to_yard.x, to_yard.y)
	var p: Vector2 = ctr - to_yard * 3.6
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	var R: float = 5.4
	var H: float = 5.2
	# plinth, drum, pilasters, cornice
	b.cyl("stone", R + 0.6, 0.45, t, 0.06, 32)
	b.cyl("paint:awn_cream", R, H, t * _x(Vector3(0, 0.45, 0)), 0.06, 32)
	for k: int in 16:
		var a: float = TAU * (k + 0.5) / 16.0
		b.box("stone", Vector3(0.5, H, 0.25), t * Transform3D(_yaw(a), Vector3(0, 0.45 + H * 0.5, 0)) * _x(Vector3(0, 0, R + 0.05)), 0.03)
		if k % 2 == 0:
			b.box("glass", Vector3(0.6, 1.6, 0.05), t * Transform3D(_yaw(a + TAU / 32.0), Vector3(0, 3.6, 0)) * _x(Vector3(0, 0, R + 0.02)), 0.01)
	b.cyl("stone", R + 0.35, 0.5, t * _x(Vector3(0, 0.45 + H, 0)), 0.06, 32)
	# The dome, its shutter and the telescope move (signal_dome.gd, issue 98 V01): the drum carries
	# the eight bogies the dome's ring rides on.
	var y0: float = 0.95 + H
	for k: int in 16:  # rollers on axles, a short block under each
		var a: float = TAU * k / 16.0 + PI / 16.0
		var rt: Transform3D = t * Transform3D(_yaw(a), Vector3(0, y0, R + 0.06))
		b.cyl("dark_steel", 0.12, 0.2, rt * Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, -0.1)), 0.02, 10)
		b.box("paint:iron", Vector3(0.32, 0.08, 0.28), rt * _x(Vector3(0, -0.02, 0)), 0.01)
	_make_dome(c, t, R, y0 + 0.12)  # the dome's ring rides on the rollers' tops
	# portico facing the yard
	b = bt.g("all")
	var pz: float = R + 1.4
	b.box("stone", Vector3(6.0, 0.5, 3.2), t * _x(Vector3(0, 0.0, pz - 0.6)), 0.04, 2)
	for k: int in 3:
		b.box("stone", Vector3(6.0 - k * 0.0, 0.16, 0.4), t * _x(Vector3(0, 0.0 + k * 0.16, pz + 1.0 + (2 - k) * 0.4)), 0.02)
	for x: float in [-2.4, -0.8, 0.8, 2.4]:
		b.cyl("paint:awn_cream", 0.28, 3.6, t * _x(Vector3(x, 0.5, pz + 0.5)), 0.04, 12)
	b.box("paint:awn_cream", Vector3(6.2, 0.7, 2.6), t * _x(Vector3(0, 4.1, pz - 0.4)), 0.05, 2)
	b.box("stone", Vector3(6.4, 0.25, 2.8), t * _x(Vector3(0, 4.85, pz - 0.4)), 0.03)
	b.box("paint:dome", Vector3(1.4, 2.4, 0.1), t * _x(Vector3(0, 0.5, R + 0.05)), 0.02)
	b.box("trim:warm", Vector3(0.3, 0.3, 0.1), t * _x(Vector3(0, 3.5, pz - 1.6)), 0.03)
	# the star map in the paving in front
	var mp: Vector3 = t * Vector3(0, 0, pz + 4.7)
	var mt := Transform3D(t.basis, mp)
	b.cyl("stone", 2.7, 0.06, mt, 0.02, 32)
	for k: int in 3:
		var rr: float = 0.9 + k * 0.78
		for j: int in 24:
			var a: float = TAU * j / 24.0
			b.box("paint:awn_ochre", Vector3(0.05, 0.015, TAU * rr / 24.0), mt * Transform3D(_yaw(a), Vector3(0, 0.065, 0)) * _x(Vector3(rr, 0, 0)), 0.002)
	for j: int in 8:
		var a: float = TAU * j / 8.0
		b.box("paint:awn_ochre", Vector3(0.06, 0.015, 2.5), mt * Transform3D(_yaw(a), Vector3(0, 0.065, 0)) * _x(Vector3(0, 0, 1.25)), 0.002)
	for j: int in 14:
		var a: float = c.rng.randf() * TAU
		var rr: float = c.rng.randf_range(0.4, 2.4)
		b.cyl("paint:clock", 0.07, 0.02, mt * _x(Vector3(cos(a) * rr, 0.06, sin(a) * rr)), 0.005, 6)
	# a small garden round the star map: trees, planters and two lanterns
	for s: float in [-1.0, 1.0]:
		var tp: Vector2 = first_free(c, [Vector2((t * Vector3(s * 6.8, 0, pz + 3.2)).x, (t * Vector3(s * 6.8, 0, pz + 3.2)).z)], Vector2(1.5, 1.5), 0.3)
		if tp != Vector2.INF:
			tree(c, bt, tp, 7.5)
		var pp3: Vector3 = t * Vector3(s * 4.6, 0, pz + 5.4)
		var pp: Vector2 = first_free(c, [Vector2(pp3.x, pp3.z)], Vector2(2.4, 2.4), 0.2)
		if pp != Vector2.INF:
			planter(c, bt, pp, yaw + PI * 0.5, 2.0)
		var lp3: Vector3 = t * Vector3(s * 3.6, 0, pz + 2.4)
		var lp: Vector2 = first_free(c, [Vector2(lp3.x, lp3.z)], Vector2(0.5, 0.5), 0.3)
		if lp != Vector2.INF:
			lantern(c, bt, lp, 4.8, yaw + (PI if s > 0.0 else 0.0))
	c.solid(Vector3(p.x, 0, p.y), Vector3(R * 1.78, H, R * 1.78), yaw)
	c.solid(t * Vector3(0, 0, pz - 0.6), Vector3(6.0, 0.5, 3.2), yaw)


## The moving dome in the observatory's frame `t`, its meshes in this base's level groups.
func _make_dome(c: BaseCharacter, t: Transform3D, R: float, y0: float) -> void:
	dome = SignalDome.new()
	dome.name = "StarDome"
	dome.radius = R
	dome.base_y = y0
	dome.transform = t
	c.add_child(dome)
	var sd: int = c.hub_index * 17 + 61
	dome.setup(func(s: int) -> KitMesh.Builder: return KitMesh.Builder.new(s, PALETTE),
		func(bb: KitMesh.Builder, lo: int, hi: int) -> MeshInstance3D:
			var mi: MeshInstance3D = c.add_kit(bb, Transform3D.IDENTITY)
			_parts.append([mi, lo, hi, "", -1])  # town_look.gd parts carry a foliage surface index now: none here
			return mi, sd)
	dome.show_parked()


## The town pieces' levels (town_look.gd), then the dome: played once on a live broken -> powered
## change (the base woken in play); a load, a base streamed back in or a repeated update shows the
## settled pose at once.
func set_state(c: BaseCharacter, state: String, level: int) -> void:
	super.set_state(c, state, level)
	if is_instance_valid(dome):
		var powered: bool = level >= 2
		var live: bool = _last_state == "broken" and powered and dome.is_inside_tree()
		if not powered:
			dome.show_parked()
		elif live:
			dome.play()
		elif not dome.playing:
			dome.show_settled()
	_last_state = state
