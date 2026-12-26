extends RefCounted
## The same tins, mugs, canvas sacks and worn paint as the miners' other notes.
## Permanent numbered signs, no light, collision, floating UI or per-frame animation.
const Kit := preload("res://planet/planets/ochre/marks/marks_late_props.gd")
const Rules := preload("res://planet/planets/ochre/favours/favour_rules.gd")
const TOP := 0.78


static func stand(k: int, note: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "Note" if note else "Stand%d" % (k + 1)
	# Far: only the enamel sign and pole. Low: the rack too. Small things cut at 19 m.
	var post := Kit.kit(71 + k, func(b: KitMesh.Builder) -> void:
		b.box_on(Kit.PLANK_DARK, Vector3(0.115, 2.6, 0.07), Vector3(0, -0.18, -0.28), Vector3.ZERO, 0)
		b.box_on(Kit.TEAL if note else Kit.RIG, Vector3(0.77, 0.73, 0.09), Vector3(0, 1.78, -0.28), Vector3.ZERO, 0.03)
	)
	post.visibility_range_end = 82
	root.add_child(post)
	for side: int in [-1, 1]:
		var xf := Kit.X(Vector3(0, 2.145, -0.28 + 0.054 * side), Vector3(0, 180 if side < 0 else 0, 0))
		Kit.words(root, "!" if note else str(k + 1), xf, 0.73, Kit.PAPER if note else Kit.INK, 82)
	var rack := Kit.kit(81 + k, func(b: KitMesh.Builder) -> void:
		b.box_on(Kit.PLANK, Vector3(1.16, 0.1, 0.68), Vector3(0, TOP - 0.1, 0), Vector3.ZERO, 0.015)
		for side: int in [-1, 1]:
			var x := side * 0.44
			b.box_on(Kit.PLANK_DARK, Vector3(0.095, 0.86, 0.3), Vector3(x, -0.18, 0), Vector3.ZERO, 0)
			b.box_on("steel", Vector3(0.1, 0.08, 0.705), Vector3(x, TOP - 0.08, 0), Vector3.ZERO, 0)
	)
	rack.visibility_range_end = 42
	root.add_child(rack)
	return root


## Only rebuild the parts that actually changed. A kiln has four different
## tools but its three saved values describe the current batch.
static func changed(site: int, old: Array, p: Array, k: int) -> bool:
	match site:
		Rules.ROPES: return true
		Rules.BUTTONS:
			match k:
				0: return (old[1] == 0) != (p[1] == 0)
				1: return old[2] != p[2]
				2: return (old[1] == 2) != (p[1] == 2)
				3: return old[0] != p[0]
		Rules.LENSES: return old[k] != p[k] or old[4] == k or p[4] == k
	return old[k] != p[k]


static func display(site: int, p: Array, k: int) -> Node3D:
	var tray := Node3D.new()
	tray.name = "Tray"
	tray.position.y = TOP
	if k == Rules.stands(site):
		_note(tray, Rules.done(site, p))
	elif site == Rules.BAGS:
		_bags(tray, p[k])
	else:
		var piece := Kit.kit(100 + 5 * site + k, func(b: KitMesh.Builder) -> void:
			match site:
				Rules.MUGS: _mugs(b, p, k)
				Rules.LENSES: _lenses(b, p, k)
				Rules.SPARE: _spare(b, p[k])
				Rules.BUTTONS: _buttons(b, p, k)
				Rules.ROPES: _cart(b, p, k)
		)
		piece.visibility_range_end = 19
		tray.add_child(piece)
	return tray


static func _note(tray: Node3D, done: bool) -> void:
	var pad := Kit.kit(131, func(b: KitMesh.Builder) -> void:
		b.box_on(Kit.PLANK_DARK, Vector3(0.48, 0.66, 0.05), Vector3(0, 0, -0.18))
		b.box_on("steel", Vector3(0.16, 0.045, 0.024), Vector3(0, 0.57, -0.14))
		for i: int in 5:
			b.box_on(Kit.BLUE, Vector3(0.3 - 0.025 * (i % 3), 0.014, 0.01), Vector3(0, 0.46 - i * 0.065, -0.137))
		if done:
			Kit.tin(b, Kit.X(Vector3(0, 0, 0.15)), Kit.TEAL)
			Kit.mug(b, Kit.X(Vector3(0.36, 0, 0.14)), Kit.CREAM)
	)
	pad.visibility_range_end = 26
	tray.add_child(pad)
	# The worn paint of the kit turns nearly black on something this thin, so the paper has a coat of its own.
	var paper := MeshInstance3D.new()
	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.41, 0.53, 0.012)
	sheet.material = Kit.colour_mat(Kit.PAPER)
	paper.mesh = sheet
	paper.position = Vector3(0, 0.325, -0.148)
	paper.visibility_range_end = 26
	tray.add_child(paper)


static func _mugs(b: KitMesh.Builder, p: Array, k: int) -> void:
	if k == 0:
		b.cyl(Kit.BLUE, 0.18, 0.32, Kit.X(Vector3(0, 0, 0.03)), 0.01, 12)
		b.tube("steel", PackedVector3Array([Vector3(-0.18, 0.28, 0), Vector3(-0.16, 0.5, 0), Vector3(0.16, 0.5, 0), Vector3(0.18, 0.28, 0)]), 0.012, 5)
		for j: int in p[0]:
			b.box_on(Kit.CREAM, Vector3(0.1, 0.025, 0.02), Vector3(0, 0.06 + j * 0.08, 0.21))
	else:
		for j: int in k + 1:
			var at := Vector3((j - k * 0.5) * 0.27, 0, 0.04)
			Kit.mug(b, Kit.X(at), Kit.TIN if j < p[k] else Kit.TEAL)
			if j < p[k]:
				b.cyl(Kit.RIG, 0.044, 0.012, Kit.X(at + Vector3.UP * 0.1), 0, 8)


static func _bags(tray: Node3D, n: int) -> void:
	var sacks := MultiMesh.new()
	if n > 0:
		sacks.transform_format = MultiMesh.TRANSFORM_3D
		sacks.mesh = OchreProps.junk_meshes()["ochre_ore_sack"]
		sacks.instance_count = n
		for j: int in n:
			var xf := Kit.X(Vector3((j % 3 - 1) * 0.35, 0, 0.12 if j < 3 else -0.12), Vector3(0, 13 * j - 30, 0))
			xf.basis = xf.basis.scaled(Vector3.ONE * 0.49)
			sacks.set_instance_transform(j, xf)
		var bags := MultiMeshInstance3D.new()
		bags.multimesh = sacks
		bags.visibility_range_end = 22
		tray.add_child(bags)
	if n == 3:
		var lunch := Kit.kit(132, func(b: KitMesh.Builder) -> void:
			Kit.tin(b, Kit.X(Vector3(0, 0, -0.1)), Kit.RED)
		)
		lunch.visibility_range_end = 19
		tray.add_child(lunch)


static func _lenses(b: KitMesh.Builder, p: Array, k: int) -> void:
	b.box_on(Kit.PLANK_DARK, Vector3(0.65, 0.045, 0.51), Vector3.ZERO)
	for j: int in range(p[k], 2):
		var z := 0.16 if j == p[k] else -0.09
		var here := Vector3(0, 0.245, z)
		var face := Kit.X(here, Vector3(90, 0, 0))
		b.cyl(Kit.RIG if p[4] == k and j == p[k] else "dark_steel", 0.203, 0.04, face, 0.008, 16)
		b.cyl(Kit.TEAL, 0.166, 0.05, face, 0.008, 16)
		var n: int = Rules.GLASS[k][j]
		for i: int in n:
			b.box_on(Kit.CREAM, Vector3(0.026, 0.11, 0.015), here + Vector3((i - (n - 1) * 0.5) * 0.06, -0.055, 0.053))


static func _spare(b: KitMesh.Builder, turns: int) -> void:
	b.cyl("rubber", 0.3, 0.15, Kit.X(Vector3.ZERO), 0.02, 20)
	b.cyl(Kit.RIG, 0.2, 0.05, Kit.X(Vector3.UP * 0.15), 0.01, 16)
	b.cyl("dark_steel", 0.058, 0.27, Kit.X(Vector3.UP * 0.2), 0.01, 12)
	var h := 0.36 - turns * 0.08
	b.cyl("steel", 0.12, 0.1, Kit.X(Vector3.UP * h, Vector3(0, turns * 20, 0)), 0.01, 6)
	b.box_on(Kit.CREAM, Vector3(0.05, 0.008, 0.028), Vector3(0, h + 0.1, 0.081))


static func _buttons(b: KitMesh.Builder, p: Array, k: int) -> void:
	match k:
		0:
			b.box_on(Kit.PLANK_DARK, Vector3(0.64, 0.115, 0.43), Vector3.ZERO)
			b.box_on(Kit.TIN, Vector3(0.6, 0.035, 0.39), Vector3.UP * 0.11)
			if p[1] > 0:
				b.cyl(Kit.PLANK, 0.085 + p[0] * 0.035, 0.008, Kit.X(Vector3.UP * 0.145), 0, 12)
		1:
			Kit.tin(b, Kit.X(Vector3(-0.27, 0, 0)), Kit.TEAL)
			for j: int in p[2]:
				b.box_on(Kit.BLUE, Vector3(0.13, 0.045, 0.13), Vector3(0.12 * j, 0.03 * j, 0.1), Vector3(0, 36 * j, 0))
		2:
			b.box_on("dark_steel", Vector3(0.51, 0.41, 0.39), Vector3.ZERO)
			b.box_on(Kit.RED if p[1] == 2 else "steel", Vector3(0.34, 0.21, 0.04), Vector3(0, 0.09, 0.2))
		3:
			b.box_on(Kit.PLANK, Vector3(0.9, 0.04, 0.38), Vector3.ZERO)
			for j: int in p[0]:
				var at := Vector3(-0.3 + 0.29 * j, 0.04, 0.02)
				b.cyl(Kit.TEAL, 0.081 + j * 0.033, 0.045, Kit.X(at), 0.01, 12)
				for dx: float in [-0.033, 0.033]:
					b.cyl("dark_steel", 0.016, 0.006, Kit.X(at + Vector3(dx, 0.044, 0)), 0, 6)


static func _peg(i: int) -> Vector3:
	var a := TAU * i / 5
	return Vector3(0.29 * sin(a), 0.4 + 0.29 * cos(a), 0.09)


## Each peg carries a small copy of the truck rack, including the complete
## path so far. No rope runs through the road or across another interaction.
static func _cart(b: KitMesh.Builder, p: Array, k: int) -> void:
	b.box_on(Kit.PLANK_DARK, Vector3(0.81, 0.81, 0.05), Vector3.ZERO)
	b.box_on(Kit.TEAL, Vector3(0.71, 0.71, 0.025), Vector3(0, 0.05, 0.037))
	for j: int in 5:
		var here := _peg(j)
		b.rod(Kit.RIG if j == k else "steel", here - Vector3.BACK * 0.05, here + Vector3.BACK * 0.035, 0.048 if j == k else 0.032)
		if j == p.back():
			b.rod(Kit.RED, here + Vector3.BACK * 0.035, here + Vector3.BACK * 0.07, 0.058)
	for j: int in range(1, p.size()):
		b.rod(Kit.CREAM, _peg(p[j - 1]), _peg(p[j]), 0.015, 5)
