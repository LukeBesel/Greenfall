extends "res://planet/sites/character/town_look.gd"
## Bus Depot: an old bus station off the route. Two blocks beside the yard are opened: on one a long
## brick garage with a sawtooth roof (north lights) and four open bays with buses parked nose out,
## a fuel island on its apron; on the other a bus park, a row of buses, with shelters and a
## timetable board on its edge facing the yard. Faded, rusty and dark while broken; clean livery,
## lit signs and canopy when restored.
## [V02] One bay, the third in local x (clear of the fuel island), is the one the depot comes back through
## (bus_depot_bay.gd): asleep, its roller door hangs jammed askew over a dark bus; woken in play,
## the door catches level and rolls up, the bay and the bench in front of it light, then the bus.

var _garage: Vector2i = Vector2i(99, 99)
var _park: Vector2i = Vector2i(99, 99)
## [V02] The repaired bay (door, bench, bus): plays once on a live wake.
var bay: BusDepotBay
var _last_state: String = ""
const BAY: int = 2  # which bay (local x order) is repaired: clear of the fuel island's canopy


func plan(c: BaseCharacter) -> void:
	var picks: Array[Vector2i] = []
	for key: Vector2i in [Vector2i(0, -1), Vector2i(1, -1), Vector2i(-1, -1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(-1, 1)]:  # north first: in the play camera's view
		if picks.size() >= 2:
			break
		if _dry_block(c, key):
			picks.append(key)
	if picks.size() >= 1:
		_garage = picks[0]
		c.clear_block(_garage, CityLayout.Block.PARKING)
		(c.blocks()[_garage] as Dictionary)["character"] = true  # StreetFurniture parks no wrecks here
	if picks.size() >= 2:
		_park = picks[1]
		c.clear_block(_park, CityLayout.Block.PARKING)
		(c.blocks()[_park] as Dictionary)["character"] = true


func _dry_block(c: BaseCharacter, key: Vector2i) -> bool:
	var b: Variant = c.blocks().get(key)
	if not b is Dictionary:
		return false
	var r: Rect2 = (b as Dictionary)["rect"]
	for p: Vector2 in [r.position, r.end, Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.position.y), r.get_center()]:
		if c.wet(p.x, p.y):
			return false
	return true


func build(c: BaseCharacter) -> void:
	var bl: Dictionary = c.blocks()
	if bl.has(_garage):
		var bt := Batch.new(c.rng.seed + 11)
		_garage_block(c, bt, (bl[_garage] as Dictionary)["rect"])
		flush(c, bt, "garage")
		await BuildBudget.check("site:character")
	if bl.has(_park):
		var bt := Batch.new(c.rng.seed + 17)
		_park_block(c, bt, (bl[_park] as Dictionary)["rect"])
		flush(c, bt, "bus_park")
	print("[base-look] bus_depot: garage on block %s, bus park on %s, %d solids" % [str(_garage), str(_park), c.foot.size()])


## Local frame of a block: origin at its centre, +Z towards the yard.
func _frame(r: Rect2) -> Transform3D:
	var ctr: Vector2 = r.get_center()
	var to_yard: Vector2 = (-ctr).normalized()
	# snap to the block's axis so the garage lines up with the streets
	if absf(to_yard.x) > absf(to_yard.y):
		to_yard = Vector2(signf(to_yard.x), 0.0)
	else:
		to_yard = Vector2(0.0, signf(to_yard.y))
	return Transform3D(_yaw(atan2(to_yard.x, to_yard.y)), Vector3(ctr.x, 0, ctr.y))


func _site2(t: Transform3D, local: Vector3) -> Vector2:
	var p: Vector3 = t * local
	return Vector2(p.x, p.z)


func _garage_block(c: BaseCharacter, bt: Batch, r: Rect2) -> void:
	var t: Transform3D = _frame(r)
	var yaw: float = t.basis.get_euler().y
	var half: float = minf(r.size.x, r.size.y) * 0.5
	var gw: float = half * 2.0 - 1.0  # garage width (local x)
	var gd: float = 11.5              # depth (local z)
	var z0: float = -half + 0.3       # back wall
	var z1: float = z0 + gd           # front
	var h: float = 5.2
	var b: KitMesh.Builder = bt.g("all")
	# walls: brick back and sides on a stone plinth
	b.box("paint:brick", Vector3(gw, h, 0.4), t * _x(Vector3(0, h * 0.5, z0 + 0.2)), 0.04, 2)
	for s: float in [-1.0, 1.0]:
		b.box("paint:brick", Vector3(0.4, h, gd), t * _x(Vector3(s * (gw * 0.5 - 0.2), h * 0.5, z0 + gd * 0.5)), 0.04, 2)
		for k: int in 3:
			b.box(PANE, Vector3(0.06, 1.4, 1.8), t * _x(Vector3(s * (gw * 0.5 + 0.01), 3.2, z0 + 2.2 + k * 3.4)), 0.01)
			var frame := t * _x(Vector3(s * (gw * 0.5 + 0.05), 3.2, z0 + 2.2 + k * 3.4))
			b.box("paint:iron", Vector3(0.06, 1.42, 0.07), frame, 0.01)
			b.box("paint:iron", Vector3(0.06, 0.07, 1.82), frame * _x(Vector3(0, 0.28, 0)), 0.01)
			b.box("stone", Vector3(0.12, 0.14, 2.0), t * _x(Vector3(s * (gw * 0.5 + 0.03), 2.45, z0 + 2.2 + k * 3.4)), 0.01)
	# front: piers between four bays, a fascia band
	var bays: int = 4
	var bw: float = gw / bays
	for k: int in bays + 1:
		var x: float = -gw * 0.5 + k * bw
		b.box("paint:brick", Vector3(0.9, h, 0.7), t * _x(Vector3(clampf(x, -gw * 0.5 + 0.45, gw * 0.5 - 0.45), h * 0.5, z1 - 0.35)), 0.04, 2)
		b.box("stone", Vector3(1.0, 0.3, 0.8), t * _x(Vector3(clampf(x, -gw * 0.5 + 0.45, gw * 0.5 - 0.45), 0.15, z1 - 0.35)), 0.03)
	b.box("paint:awn_cream", Vector3(gw + 0.2, 0.9, 0.8), t * _x(Vector3(0, h - 0.45, z1 - 0.35)), 0.04, 2)
	b.box("paint:awn_red", Vector3(gw + 0.22, 0.14, 0.82), t * _x(Vector3(0, h - 0.95, z1 - 0.35)), 0.01)
	# bay numbers: a lit lamp over each bay
	for k: int in bays:
		if k == BAY:
			continue  # [V02] the repaired bay's lamp and door move: bus_depot_bay.gd
		var x: float = -gw * 0.5 + (k + 0.5) * bw
		b.box("dark_steel", Vector3(0.5, 0.2, 0.35), t * _x(Vector3(x, h - 1.2, z1 - 0.1)), 0.02)
		b.box("trim:warm", Vector3(0.4, 0.04, 0.25), t * _x(Vector3(x, h - 1.31, z1 - 0.1)), 0.01)
		# roller door: half down on one bay
		if k == 1:
			b.box("steel", Vector3(bw - 0.95, 1.4, 0.12), t * _x(Vector3(x, h - 1.75 - 0.7, z1 - 0.5)), 0.01, 2)
	# sawtooth roof: ridges run front to back, so the street sees the teeth; the glazed faces of
	# the north lights are the steep sides
	var teeth: int = 5
	var tw: float = gw / teeth
	var th: float = 1.9
	var slope: float = atan2(th, tw)
	var ln: float = sqrt(tw * tw + th * th)
	for k: int in teeth:
		var xa: float = -gw * 0.5 + k * tw
		var xb: float = xa + tw
		b.box("steel", Vector3(ln, 0.12, gd + 0.5), t * _x(Vector3((xa + xb) * 0.5, h + th * 0.5, z0 + gd * 0.5), Vector3(0, 0, rad_to_deg(slope))), 0.02, 3)
		b.box(PANE, Vector3(0.06, th - 0.2, gd - 0.4), t * _x(Vector3(xb - 0.03, h + th * 0.5 - 0.05, z0 + gd * 0.5)), 0.01)
		for j: int in range(1, 7):
			b.box("paint:iron", Vector3(0.1, th, 0.1), t * _x(Vector3(xb, h + th * 0.5, z0 + gd * j / 7.0)), 0.01)
		b.box("paint:iron", Vector3(0.16, th, 0.16), t * _x(Vector3(xb - 0.06, h + th * 0.5, z1 + 0.15)), 0.01)
		b.box("paint:iron", Vector3(0.16, 0.16, gd + 0.5), t * _x(Vector3(xb - 0.06, h + th, z0 + gd * 0.5)), 0.01)
		for zz: float in [z1 - 0.1, z0 + 0.1]:
			b.add("paint:brick", _tri(Vector2(xa, h), Vector2(xb, h), Vector2(xb, h + th)), t * _x(Vector3(0, 0, zz)))
	# inside: a dark floor and buses nose out in two bays
	b.box("dirt", Vector3(gw - 0.8, 0.03, gd - 0.8), t * _x(Vector3(0, 0.015, z0 + gd * 0.5)), 0.01)
	for k: int in [0, 2, 3]:
		if k == BAY:
			continue  # [V02] the repaired bay's bus stands deep inside, behind its door (_make_bay)
		var x: float = -gw * 0.5 + (k + 0.5) * bw
		var zc: float = [z1 - 5.6, 0.0, z1 - 2.6, z1 - 0.2][k]  # one in, one half out, one on the apron
		bus(c, bt, _site2(t, Vector3(x, 0, zc)), yaw, k)
	# solids: back, sides, the piers (the bays stay open to walk into)
	c.solid(t * Vector3(0, 0, z0 + 0.2), Vector3(gw, h, 0.4), yaw)
	for s: float in [-1.0, 1.0]:
		c.solid(t * Vector3(s * (gw * 0.5 - 0.2), 0, z0 + gd * 0.5), Vector3(0.4, h, gd), yaw)
	for k: int in bays + 1:
		var x: float = clampf(-gw * 0.5 + k * bw, -gw * 0.5 + 0.45, gw * 0.5 - 0.45)
		c.solid(t * Vector3(x, 0, z1 - 0.35), Vector3(0.9, h, 0.7), yaw)
	# apron: a fuel island to one side, the middle left open
	fuel_island(c, bt, _site2(t, Vector3(-gw * 0.5 + 4.6, 0, z1 + 4.4)), yaw)
	_make_bay(c, t, -gw * 0.5 + (BAY + 0.5) * bw, z1, bw - 0.9)


## [V02] The repaired bay: its door, the bench in front and the bus behind (bus_depot_bay.gd).
func _make_bay(c: BaseCharacter, t: Transform3D, x: float, z1: float, open_w: float) -> void:
	var yaw: float = t.basis.get_euler().y
	var bxf: Transform3D = t * Transform3D(Basis(), Vector3(x, 0, z1))
	# The bus parked deep in the bay, nose to the door (its own mesh: its lights come on last).
	var bbt := Batch.new(c.rng.seed + 23)
	bus(c, bbt, _site2(t, Vector3(x, 0, z1 - 5.95)), yaw, 0)
	var bus_mi: MeshInstance3D = c.add_kit(bbt.g("all"), Transform3D.IDENTITY)
	bus_mi.name = "garage_baybus"
	bay = BusDepotBay.new()
	bay.name = "RepairedBay"
	bay.open_w = open_w
	bay.transform = bxf
	c.add_child(bay)
	bay.setup(PALETTE, c.rng.seed + 29, bus_mi)
	var bb: Array = bay.bench_box()
	c.solid(bxf * (bb[0] as Vector3), bb[1], yaw)
	bay.show_broken()


func set_state(c: BaseCharacter, state: String, level: int) -> void:
	super.set_state(c, state, level)
	# [V02] The bay: played once on a live broken -> powered change (the base woken in play); a load,
	# a base streamed back in or a repeated update shows the settled pose at once.
	if is_instance_valid(bay):
		var powered: bool = state != "broken"
		var live: bool = _last_state == "broken" and powered and bay.is_inside_tree()
		bay.set_look(state, level)
		if not powered:
			bay.show_broken()
		elif live:
			bay.play()
		elif not bay.playing:
			bay.show_settled()
	_last_state = state


func _park_block(c: BaseCharacter, bt: Batch, r: Rect2) -> void:
	var t: Transform3D = _frame(r)
	var yaw: float = t.basis.get_euler().y
	var half: float = minf(r.size.x, r.size.y) * 0.5
	var b: KitMesh.Builder = bt.g("all")
	# bay lines and a row of buses parked side by side, noses to the yard
	var n: int = 5
	var pitch: float = 3.6
	for k: int in n + 1:
		var x: float = (k - n * 0.5) * pitch
		b.box("paint:awn_cream", Vector3(0.12, 0.012, 11.5), t * _x(Vector3(x, 0.01, -half + 7.2)), 0.002)
	for k: int in n:
		if k == 3:
			continue  # an empty bay
		var x: float = (k - n * 0.5 + 0.5) * pitch
		bus(c, bt, _site2(t, Vector3(x, 0, -half + 7.0)), yaw, k + 5)
	# shelters and the timetable on the edge facing the yard
	for s: float in [-1.0, 1.0]:
		var p: Vector2 = _site2(t, Vector3(s * 5.5, 0, half - 1.6))
		if c.is_free(Rect2(p - Vector2(2.2, 2.2), Vector2(4.4, 4.4)), 0.3):
			shelter(c, bt, p, yaw)
	var tp: Vector2 = _site2(t, Vector3(0, 0, half - 1.2))
	if c.is_free(Rect2(tp - Vector2(1.2, 1.2), Vector2(2.4, 2.4)), 0.3):
		timetable(c, bt, tp, yaw)
	# street trees on the corners, planters by the timetable (dead while broken)
	for s: float in [-1.0, 1.0]:
		var p: Vector2 = first_free(c, [_site2(t, Vector3(s * (half - 1.2), 0, half - 1.2)), _site2(t, Vector3(s * (half - 2.0), 0, half - 1.2))], Vector2(1.5, 1.5), 0.3)
		if p != Vector2.INF:
			tree(c, bt, p, 7.0)
		var q: Vector2 = first_free(c, [_site2(t, Vector3(s * 2.0, 0, half - 1.0))], Vector2(1.8, 1.8), 0.2)
		if q != Vector2.INF:
			planter(c, bt, q, yaw, 1.6)


## The old fleet's two-digit route display and a line of stops. Flat
## segments share the lamp surface and light up when the yard wakes.
const DIGITS := ["abcdef", "bc", "abdeg", "abcdg", "bcfg", "acdfg", "acdefg", "abc", "abcdefg", "abcdfg"]
const PANE := "paint:#193748"


func _route_display(b: KitMesh.Builder, t: Transform3D, route: int) -> void:
	b.box("rubber", Vector3(1.58, 0.32, 0.1), t, 0.04)
	var points := [Vector2(0, 2), Vector2(1, 1), Vector2(1, -1), Vector2(0, -2),
		Vector2(-1, -1), Vector2(-1, 1), Vector2.ZERO]
	for i: int in 2:
		var digit: String = DIGITS[int(route / 10.0) if i == 0 else route % 10]
		for k: int in points.size():
			if not digit.contains("abcdefg"[k]):
				continue
			var p: Vector2 = points[k]
			var size := Vector2(0.094, 0.029) if p.x == 0 else Vector2(0.029, 0.083)
			b.add("trim:#ff931f", KitMesh.quad(size), t * _x(Vector3(-0.61 + i * 0.2 + p.x * 0.06, p.y * 0.054, 0.056)))
	for i: int in 5:
		var x := -0.18 + i * 0.205
		b.add("trim:warm", KitMesh.quad(Vector2(0.072, 0.092)), t * _x(Vector3(x, 0, 0.056)))
		if i < 4:
			b.add("trim:#ff931f", KitMesh.quad(Vector2(0.115, 0.025)), t * _x(Vector3(x + 0.1025, 0, 0.056)))


## Front details sit inside the bumper. The gasket wraps around the cab
## and closes the gap between the side windows and the split windscreen.
func _cab(b: KitMesh.Builder, nose: Transform3D, seed_: int) -> void:
	_route_display(b, nose * _x(Vector3(0, 2.68, 0.036)), 2 + seed_)
	b.box("rubber", Vector3(2.38, 1.14, 0.09), nose * _x(Vector3(0, 1.95, 0.008)), 0.04)
	for s: float in [-1.0, 1.0]:
		var x := s * 0.565
		b.add(PANE, KitMesh.quad(Vector2(1.065, 1.0)), nose * _x(Vector3(x, 1.95, 0.06)))
		b.add("paint:#396074", KitMesh.quad(Vector2(1.065, 0.17)), nose * _x(Vector3(x, 2.35, 0.068)))
		b.add("paint:#648596", KitMesh.quad(Vector2(0.035, 0.46)), nose * _x(Vector3(x + 0.25, 2.15, 0.075), Vector3(0, 0, -26)))
		# A pair of articulated wipers, stopped partway on the tilted buses.
		var angle := 26.0 if seed_ % 3 == 1 else 9.0
		b.rod("rubber", nose * Vector3(x - 0.27, 1.42, 0.087), nose * Vector3(x, 1.6, 0.087), 0.018, 4)
		b.add("rubber", KitMesh.quad(Vector2(0.82, 0.037)), nose * _x(Vector3(x, 1.6, 0.108), Vector3(0, 0, angle)))
		b.box("rubber", Vector3(0.55, 0.27, 0.085), nose * _x(Vector3(s * 0.87, 0.94, 0.012)), 0.04)
		b.box("trim:white", Vector3(0.31, 0.15, 0.045), nose * _x(Vector3(s * 0.81, 0.94, 0.064)), 0.02)
		b.add("trim:#ff780e", KitMesh.quad(Vector2(0.09, 0.15)), nose * _x(Vector3(s * 1.055, 0.94, 0.07)))
		b.add("trim:#ff931f", KitMesh.quad(Vector2(0.16, 0.055)), nose * _x(Vector3(s * 0.97, 2.67, 0.02)))
	for k: int in 4:
		b.add("rubber", KitMesh.quad(Vector2(0.8 - k * 0.055, 0.045)), nose * _x(Vector3(0, 1.05 - k * 0.082, 0.012)))
	b.add("paint:awn_ochre", KitMesh.quad(Vector2(0.46, 0.12)), nose * _x(Vector3(0, 0.43, 0.126)))


## A single-deck bus, front +Z: red skirt, cream body, a band of windows, a lit destination blind.
func bus(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float, seed_: int) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	if seed_ % 3 == 1:
		t = t * Transform3D(Basis(Vector3.BACK, deg_to_rad(2.5)), Vector3.ZERO)  # a flat tyre
	var b: KitMesh.Builder = bt.g("all")
	var L: float = 10.4
	var W: float = 2.5
	b.box("paint:awn_red", Vector3(W, 0.95, L), t * _x(Vector3(0, 0.85, 0)), 0.08, 2)
	b.box("paint:awn_cream", Vector3(W, 0.3, L), t * _x(Vector3(0, 1.47, 0)), 0.03)
	b.box("rubber", Vector3(W - 0.04, 0.96, L - 0.04), t * _x(Vector3(0, 2.07, 0)), 0.035)
	for s: float in [-1.0, 1.0]:
		var side := t * _x(Vector3(s * W * 0.5, 0, 0), Vector3(0, s * 90, 0))
		for k: int in 7:
			var x := (k - 3) * 1.45
			b.add(PANE, KitMesh.quad(Vector2(1.32, 0.8)), side * _x(Vector3(x, 2.07, 0)))
			b.add("paint:#396074", KitMesh.quad(Vector2(1.32, 0.14)), side * _x(Vector3(x, 2.38, 0.008)))
			if k < 6:
				b.add("paint:awn_cream", KitMesh.quad(Vector2(0.062, 0.89)), side * _x(Vector3(x + 0.725, 2.07, 0.007)))
		b.add("paint:awn_ochre", KitMesh.quad(Vector2(L - 0.2, 0.072)), side * _x(Vector3(0, 1.18, 0.012)))
		b.add("paint:awn_cream", KitMesh.quad(Vector2(L - 0.2, 0.037)), side * _x(Vector3(0, 1.09, 0.012)))
	b.box("paint:awn_cream", Vector3(W, 0.42, L), t * _x(Vector3(0, 2.72, 0)), 0.16, 2)
	_cab(b, t * _x(Vector3(0, 0, L * 0.5)), seed_)
	b.box("dark_steel", Vector3(W + 0.06, 0.28, 0.2), t * _x(Vector3(0, 0.42, L * 0.5 + 0.02)), 0.03)
	b.box("dark_steel", Vector3(W + 0.06, 0.28, 0.2), t * _x(Vector3(0, 0.42, -L * 0.5 - 0.02)), 0.03)
	for s: float in [-1.0, 1.0]:
		for z: float in [L * 0.5 - 2.0, -L * 0.5 + 2.3]:
			var wt: Transform3D = t * _x(Vector3(s * (W * 0.5 - 0.12), 0.5, z), Vector3(0, 0, 90))
			b.cyl("rubber", 0.5, 0.32, wt * _x(Vector3(0, -0.16, 0)), 0.06, 14)
			b.cyl("steel", 0.26, 0.34, wt * _x(Vector3(0, -0.17, 0)), 0.03, 10)
	c.solid(Vector3(p.x, 0, p.y), Vector3(W + 0.1, 3.0, L + 0.2), yaw)


## A fuel island: a raised plinth with two pumps under a flat canopy with downlights.
func fuel_island(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	b.box("stone", Vector3(1.6, 0.2, 6.0), t * _x(Vector3(0, 0.1, 0)), 0.04)
	b.box("hazard", Vector3(1.62, 0.06, 0.2), t * _x(Vector3(0, 0.2, 2.95)), 0.01)
	b.box("hazard", Vector3(1.62, 0.06, 0.2), t * _x(Vector3(0, 0.2, -2.95)), 0.01)
	for z: float in [-1.5, 1.5]:
		b.box("paint:awn_red", Vector3(0.7, 1.6, 0.5), t * _x(Vector3(0, 1.0, z)), 0.06, 2)
		b.box("paint:awn_cream", Vector3(0.72, 0.3, 0.52), t * _x(Vector3(0, 1.95, z)), 0.04)
		b.box("glass", Vector3(0.74, 0.28, 0.3), t * _x(Vector3(0, 1.5, z)), 0.01)
		b.rod("rubber", t * Vector3(0.36, 1.3, z + 0.1), t * Vector3(0.5, 0.6, z + 0.25), 0.03, 5)
	for z: float in [-2.6, 2.6]:
		b.cyl("paint:iron", 0.14, 4.4, t * _x(Vector3(0, 0.2, z)), 0.02, 10)
	b.box("paint:awn_cream", Vector3(4.6, 0.6, 7.6), t * _x(Vector3(0, 4.9, 0)), 0.05, 2)
	b.box("paint:awn_red", Vector3(4.62, 0.14, 7.62), t * _x(Vector3(0, 4.75, 0)), 0.01)
	for x: float in [-1.4, 1.4]:
		for z: float in [-2.4, 0.0, 2.4]:
			b.box("trim:warm", Vector3(0.6, 0.03, 0.6), t * _x(Vector3(x, 4.59, z)), 0.01)
	c.solid(Vector3(p.x, 0, p.y), Vector3(1.6, 2.2, 6.0), yaw)


## A bus shelter (front +Z): glass back and ends, a roof, a bench.
func shelter(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	b.box("glasshouse", Vector3(3.2, 2.0, 0.05), t * _x(Vector3(0, 1.2, -0.6)), 0.01)
	for s: float in [-1.0, 1.0]:
		b.box("glasshouse", Vector3(0.05, 2.0, 1.1), t * _x(Vector3(s * 1.6, 1.2, -0.05)), 0.01)
		for z: float in [-0.62, 0.5]:
			b.box("paint:iron", Vector3(0.08, 2.5, 0.08), t * _x(Vector3(s * 1.62, 1.25, z)), 0.01)
	b.box("paint:iron", Vector3(3.5, 0.12, 1.5), t * _x(Vector3(0, 2.55, -0.05)), 0.02)
	b.box("paint:awn_red", Vector3(3.52, 0.2, 0.06), t * _x(Vector3(0, 2.5, 0.7)), 0.01)
	b.box("paint:wood", Vector3(2.4, 0.08, 0.4), t * _x(Vector3(0, 0.48, -0.35)), 0.01)
	c.solid(Vector3(p.x, 0, p.y) + Vector3(t.basis * Vector3(0, 0, -0.6)), Vector3(3.3, 2.5, 0.3), yaw)


## The timetable board: a framed sheet of departures on two posts, lit at night.
func timetable(c: BaseCharacter, bt: Batch, p: Vector2, yaw: float) -> void:
	var t := Transform3D(_yaw(yaw), Vector3(p.x, 0, p.y))
	var b: KitMesh.Builder = bt.g("all")
	for s: float in [-1.0, 1.0]:
		b.box("paint:iron", Vector3(0.1, 2.4, 0.1), t * _x(Vector3(s * 0.85, 1.2, 0)), 0.01)
	b.box("paint:iron", Vector3(1.8, 1.25, 0.12), t * _x(Vector3(0, 1.75, 0)), 0.02)
	b.box("paint:clock", Vector3(1.6, 1.05, 0.02), t * _x(Vector3(0, 1.75, 0.065)), 0.003)
	for k: int in 7:
		b.box("dark_steel", Vector3(1.3 - (k % 3) * 0.2, 0.035, 0.01), t * _x(Vector3(-0.05, 2.15 - k * 0.12, 0.08)), 0.002)
	b.box("paint:awn_red", Vector3(1.8, 0.22, 0.14), t * _x(Vector3(0, 2.48, 0)), 0.02)
	b.box("trim:warm", Vector3(1.4, 0.03, 0.05), t * _x(Vector3(0, 2.36, 0.09)), 0.005)
	c.solid(Vector3(p.x, 0, p.y), Vector3(1.9, 2.5, 0.3), yaw)
