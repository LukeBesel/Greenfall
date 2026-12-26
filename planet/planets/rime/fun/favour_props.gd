extends RefCounted
## The old crew set out their things on trestles. Each foot is on the yard's own snow.
## Keep the numbered stands and their colliders while the player moves things on top.

const Kitchen := preload("res://planet/planets/rime/jobs/soup_props.gd")
const Food := preload("res://planet/planets/rime/jobs/soup_food.gd")
const Baths := preload("res://planet/planets/rime/jobs/baths_props.gd")
const Beans := preload("res://planet/planets/rime/jobs/beds_plants.gd")
const Night := preload("res://planet/planets/rime/tales/night_props.gd")
const Tracks := preload("res://planet/planets/rime/tales/tracks_props.gd")
const Chalk := preload("res://planet/planets/rime/marks/kettle_props.gd")
const Rules := preload("res://planet/planets/rime/fun/favour_rules.gd")
const TOP: float = 0.78


static func _put(parent: Node3D, part: Node3D, at: Vector3, size: float = 1.0) -> void:
	part.position = at
	part.scale = Vector3.ONE * size
	parent.add_child(part)


static func post() -> Node3D:
	var flag := Tracks.flag_pole(true)
	flag.rotation.y = 0.36  # the unfurled pennant points along the row of tables
	var root := Node3D.new()
	root.add_child(flag)
	_put(root, Kitchen.note(), Vector3(0.25, 0, 0.15), 1.16)
	return root


static func set_done(root: Node3D, done: bool) -> void:
	Tracks.set_flag(root.get_child(0) as Node3D, 0.0 if done else 1.0)


static func carried(key: String, row: Array) -> Node3D:
	if key == "brood" and Rules.count(row) == 1:
		return Baths.duck(0.36)
	if key == "crates":
		var hand := Rules.crate_at(row, -1)
		if hand >= 0:
			return _crate(hand)
	return null


static func stand(k: int) -> Node3D:
	var n := Node3D.new()
	var b := Kitchen.kit(174 + k)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.29, 0.29]:
			Kitchen.box(b, Vector3(side * 0.55, 0.27, z), Vector3(0.09, 0.96, 0.09), "timber2")
		Kitchen.box(b, Vector3(side * 0.55, 0.22, 0), Vector3(0.08, 0.09, 0.76), "timber")
		Kitchen.box(b, Vector3(0, 0.62, side * 0.35), Vector3(1.31, 0.22, 0.05), "navy")
		for x: float in [-0.55, 0.55]:
			Kitchen.bar(b, Vector3(x, 0.62, side * 0.37), Vector3(x, 0.62, side * 0.39), 0.025, "steel")
		var plate := Chalk.words(str(k + 1), 0.19, 0.3)
		plate.rotation.y = PI if side < 0.0 else 0.0
		_put(n, plate, Vector3(0, 0.62, side * 0.38))
	for i: int in 3:
		Kitchen.box(b, Vector3(0, TOP - 0.035, (i - 1) * 0.29), Vector3(1.45, 0.07, 0.28), "timber")
	n.add_child(Kitchen.up(b))
	TideProps.solid_box(n, Vector3.ZERO, Basis.IDENTITY, Vector3(0, TOP / 2.0, 0), Vector3(1.44, TOP, 0.86))
	return n


## Every prop can be rebuilt straight from the checkpoint.
static func tray(key: String, row: Array, k: int) -> Node3D:
	var n := Node3D.new()
	n.position.y = TOP
	var amount := int(row[k])
	match key:
		"brood":
			if k == 1:
				var tub := Kitchen.bucket()
				Kitchen.fill(tub, 1.0)
				tub.rotation.y = PI * 0.5
				_put(n, tub, Vector3(0, 0, -0.04), 1.6)
				_put(n, Baths.duck(0.32), Vector3(-0.12, 0.45, -0.06))
				for i: int in amount:
					_put(n, Baths.duck(0.18), Vector3(0.12, 0.45, -0.16 + i * 0.23))
			elif amount > 0:
				var duck := Baths.duck(0.36)
				duck.rotation.y = (1 - k) * 0.8
				n.add_child(duck)
		"lamps":
			_put(n, Night.lantern(amount == 1), Vector3.ZERO, 0.72)
		"beans":
			for i: int in amount:
				var x: float = (i % 3 - 1) * 0.43
				_put(n, Beans.instance(3, "pot"), Vector3(x, 0, -0.18 if i < 3 else 0.18))
		"crates":
			var h: float = 0.0
			for size: int in [2, 1, 0]:
				if int(row[size]) == k:
					_put(n, _crate(size), Vector3(0, h, 0))
					h += 0.29
		"supper":
			var dish: String = ["loaf", "bowl", "carrots"][k]
			_put(n, Food.node(dish), Vector3(0, 0, -0.1), 1.3)
			if amount > 0:
				var marks := Kitchen.kit(202)
				for i: int in amount:
					Kitchen.box(marks, Vector3(-0.14 + i * 0.28, 0.012, 0.32), Vector3(0.19, 0.024, 0.09), "cream")
				n.add_child(Kitchen.up(marks))
		"vanes":
			var arrow := _vane()
			arrow.rotation.y = float(amount) * PI * 0.5
			n.add_child(arrow)
	return n


static func _crate(size: int) -> MeshInstance3D:
	var b := Kitchen.kit(53 + size)
	var width: float = 0.55 + size * 0.34
	var depth: float = 0.38 + size * 0.16
	for i: int in 3:
		Kitchen.box(b, Vector3(0, 0.048 + 0.095 * i, 0), Vector3(width, 0.091, depth), "timber")
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			Kitchen.box(b, Vector3(x * (width * 0.5 - 0.065), 0.145, z * depth * 0.5), Vector3(0.07, 0.29, 0.04), "timber2")
	for z: float in [-1.0, 1.0]:
		Kitchen.box(b, Vector3(0, 0.16, z * depth * 0.5), Vector3(0.18, 0.05, 0.03), "dark")
	return Kitchen.up(b)


static func _vane() -> MeshInstance3D:
	var b := Kitchen.kit(221)
	Kitchen.bar(b, Vector3.ZERO, Vector3(0, 0.11, 0), 0.18, "dark", 12)
	Kitchen.bar(b, Vector3.ZERO, Vector3(0, 0.87, 0), 0.048, "steel")
	Kitchen.bar(b, Vector3(-0.52, 0.72, 0), Vector3(0.63, 0.72, 0), 0.045, "cream")
	Kitchen.box(b, Vector3(-0.43, 0.72, 0), Vector3(0.24, 0.3, 0.04), "navy")
	for side: float in [-1.0, 1.0]:
		Kitchen.bar(b, Vector3(0.31, 0.72 + 0.2 * side, 0), Vector3(0.63, 0.72, 0), 0.065, "orange")
	return Kitchen.up(b)
