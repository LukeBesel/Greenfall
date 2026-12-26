extends RefCounted
## A riveted stand of its own, then one mesh for the current work. The
## handle row faces the pad (+Z). The steel feet reach into uneven ground.
## KitMesh supplies the worn edges and distance meshes.

const Rules := preload("res://planet/planets/anvil/fun/favour_rules.gd")
const SPACING := 1.58
const BLUE := "paint:#2c6371"
const RED := "paint:#b94b2c"
const BRASS := "paint:#dca554"
const IVORY := "paint:#f0dfbe"
const INK := "paint:#25333b"
const FIR := "wood:#8d6946"
const SOOT := "paint:#292528"
const LEAVES := ["paint:#537f43", "paint:#82ab51"]


static func _mesh(b: KitMesh.Builder) -> MeshInstance3D:
	var out := KitMesh.instance(b)
	out.visibility_range_end = 135.0
	return out


static func bench() -> Node3D:
	var b := KitMesh.Builder.new(4319, {}, "restored")
	for x: float in [-1.98, 1.98]:
		for z: float in [-0.44, 0.44]:
			b.box_on(BLUE, Vector3(0.18, 1.2, 0.18), Vector3(x, -0.35, z))
			b.box_on("dark_steel", Vector3(0.23, 0.47, 0.23), Vector3(x, -0.34, z))
			b.rod("steel", Vector3(x, 0.31, z), Vector3(x * 0.72, 0.84, z), 0.046)
		b.rod("dark_steel", Vector3(x, 0.3, -0.49), Vector3(x, 0.3, 0.49), 0.065)
	b.box_on("dark_steel", Vector3(4.63, 0.16, 1.14), Vector3(0, 0.7, 0))
	for z: float in [-0.43, 0.0, 0.43]:
		b.box_on(FIR, Vector3(4.72, 0.14, 0.42), Vector3(0, 0.86, z))
	for k: int in 3:
		var x: float = SPACING * (k - 1)
		b.box_on(BLUE, Vector3(0.64, 0.34, 0.17), Vector3(x, 0.68, 0.62))
		for s: float in [-0.2, 0.2]:
			b.rod("steel", Vector3(x + s, 0.85, 0.68), Vector3(x + s, 1.02, 0.85), 0.04)
		b.rod(BRASS, Vector3(x - 0.24, 1.02, 0.85), Vector3(x + 0.24, 1.02, 0.85), 0.063)
		for j: int in k + 1:
			b.box_on(IVORY, Vector3(0.046, 0.1, 0.025), Vector3(x + 0.085 * (j - k * 0.5), 0.74, 0.714))
	# A clipped sheet on the back.
	b.box_on(BLUE, Vector3(0.66, 0.73, 0.075), Vector3(0, 0.54, -0.65))
	b.box_on(IVORY, Vector3(0.54, 0.58, 0.025), Vector3(0, 0.61, -0.7))
	b.box_on("steel", Vector3(0.25, 0.095, 0.055), Vector3(0, 1.15, -0.72))
	for k: int in 4:
		b.box_on(INK, Vector3(0.39 if k < 3 else 0.24, 0.02, 0.015), Vector3(0, 1.04 - 0.09 * k, -0.72))
	return _mesh(b)


static func work(i: int, p: Array, done: bool) -> Node3D:
	var b := KitMesh.Builder.new(4350 + i, {}, "restored")
	if not done:
		b.rod("steel", Vector3(-2.2, 0.92, -0.49), Vector3(-2.2, 3.94, -0.49), 0.042)
		# Three enamel stripes on a tin flag, the middle stripe cut shorter.
		for j: int in 3:
			var w: float = 0.91 if j == 1 else 1.16
			b.box_on(IVORY if j == 1 else RED, Vector3(w, 0.23, 0.045), Vector3(-2.2 + w * 0.5, 3.13 + j * 0.23, -0.49))
	else:
		# Fold the flag away and leave the maker's brass tick.
		b.box_on(BLUE, Vector3(0.5, 0.52, 0.05), Vector3(-2.12, 0.55, 0.65))
		b.rod(BRASS, Vector3(-2.29, 0.82, 0.7), Vector3(-2.17, 0.69, 0.7), 0.036)
		b.rod(BRASS, Vector3(-2.17, 0.69, 0.7), Vector3(-1.96, 0.95, 0.7), 0.036)
	match i:
		Rules.QUARRY: _stones(b, p[0])
		Rules.CUT: _barges(b, p)
		Rules.SMELT: _vine(b, p[0])
		Rules.STACK: _clock(b, p[0])
		Rules.RAIN: _cans(b, p)
		Rules.FLUES: _flues(b, p)
	return _mesh(b)


static func _stones(b: KitMesh.Builder, count: int) -> void:
	b.cyl(RED, 0.44, 0.2, KitMesh.xf(Vector3(0, 1, 0)))
	b.cyl("steel", 0.64, 0.09, KitMesh.xf(Vector3(0, 1.2, 0)))
	for j: int in count:
		var at := Vector3((j % 2 - 0.5) * 0.46, 1.29 + floori(j / 2.0) * 0.185, 0)
		b.box_on("concrete", Vector3(0.45, 0.185, 0.55), at, Vector3(0, sin(j * 3.5) * 4, 0), 0.033)
	for n: int in [2, 5]:
		var x: float = -SPACING if n == 2 else SPACING
		var wide: float = 0.32 if n == 2 else 0.51
		b.cyl(BLUE, wide, 0.5, KitMesh.xf(Vector3(x, 1, 0)))
		b.cyl("steel", wide + 0.025, 0.065, KitMesh.xf(Vector3(x, 1.49, 0)))
		b.rod(FIR, Vector3(x, 1.26, -0.18), Vector3(x, 1.92, -0.51), 0.06)
		for j: int in n:
			var a: float = (j - (n - 1) * 0.5) * 0.32
			b.rod(IVORY, Vector3(x, 1.27, 0), Vector3(x + wide * sin(a), 1.27, (wide + 0.02) * cos(a)), 0.042)


static func _barges(b: KitMesh.Builder, p: Array) -> void:
	b.box_on(BLUE, Vector3(4.43, 0.08, 0.91), Vector3(0, 1, 0))
	for k: int in 3:
		var x: float = SPACING * (k - 1)
		var n: int = p[k]
		var length_m: float = 0.42 + n * 0.31
		b.box_on(RED, Vector3(length_m, 0.32, 0.63), Vector3(x, 1.08, 0), Vector3.ZERO, 0.11)
		b.box_on(INK, Vector3(length_m + 0.03, 0.07, 0.69), Vector3(x, 1.36, 0))
		b.box_on(IVORY, Vector3(0.27, 0.29, 0.48), Vector3(x + 0.18 - length_m * 0.5, 1.43, 0))
		b.box_on(BLUE, Vector3(0.36, 0.055, 0.56), Vector3(x + 0.18 - length_m * 0.5, 1.72, 0))
		for j: int in n:
			b.box_on(FIR, Vector3(0.26, 0.24, 0.39), Vector3(x + length_m * 0.5 - 0.2 - j * 0.29, 1.43, 0))
		b.cyl("steel", 0.05, 0.27, KitMesh.xf(Vector3(x, 1.08, 0.41)))
		if p[3] == 1:
			b.rod(BRASS, Vector3(x, 1.28, 0.41), Vector3(x + 0.19, 1.43, 0.29), 0.023)


static func _vine(b: KitMesh.Builder, stage: int) -> void:
	for x: float in [-SPACING, SPACING]:
		b.cyl(RED, 0.33, 0.41, KitMesh.xf(Vector3(x, 1, 0)))
		b.cyl(RED, 0.39, 0.09, KitMesh.xf(Vector3(x, 1.37, 0)))
		b.cyl(SOOT, 0.35, 0.02, KitMesh.xf(Vector3(x, 1.45, 0)))
		b.rod(FIR, Vector3(x, 1.46, -0.11), Vector3(x, 2.82, -0.11), 0.033)
		var count: int = 7 if x < 0 else [0, 0, 3, 5][stage]
		for j: int in count:
			var side: float = -1.0 if j % 2 == 0 else 1.0
			var h: float = 1.47 + 0.18 * j
			b.rod(LEAVES[0], Vector3(x, h, -0.08), Vector3(x + side * 0.16, h + 0.14, -0.08), 0.023)
			b.box(LEAVES[j % 2], Vector3(0.37, 0.13, 0.18), KitMesh.xf(Vector3(x + side * 0.21, h + 0.15, -0.06), Vector3(10, 17 * j, 24 * side)), 0.058)
		if count > 0:
			b.rod(LEAVES[0], Vector3(x, 1.45, -0.07), Vector3(x, 1.45 + 0.18 * count, -0.07), 0.028)
	if stage == 1:
		b.rod(LEAVES[0], Vector3(0.66, 1.04, 0.4), Vector3(1.44, 1.04, 0.36), 0.03)
		b.box_on(LEAVES[1], Vector3(0.27, 0.09, 0.14), Vector3(1.26, 1.02, 0.33), Vector3(0, -33, 0))
	if stage >= 2:
		b.cyl(BRASS, 0.084, 0.06, KitMesh.xf(Vector3(SPACING, 1.72, -0.09)))
	b.cyl(BLUE, 0.32, 0.51, KitMesh.xf(Vector3(0, 1, 0)))
	b.rod("steel", Vector3(0.18, 1.13, 0), Vector3(0.71, 1.62, 0), 0.058)
	b.tube("steel", PackedVector3Array([Vector3(-0.28, 1.12, 0), Vector3(-0.56, 1.12, 0), Vector3(-0.56, 1.51, 0), Vector3(-0.26, 1.43, 0)]), 0.032, 7, 0.08)


static func _clock(b: KitMesh.Builder, quarters: int) -> void:
	b.box_on(INK, Vector3(1.56, 0.43, 0.7), Vector3(0, 1, 0))
	b.cyl(BRASS, 0.81, 0.3, KitMesh.xf(Vector3(0, 1.97, -0.18), Vector3(90, 0, 0)), 0.04, 32)
	b.cyl(IVORY, 0.725, 0.048, KitMesh.xf(Vector3(0, 1.97, 0.12), Vector3(90, 0, 0)), 0.009, 32)
	for j: int in 12:
		var a: float = j * TAU / 12.0
		var at := Vector3(0.61 * sin(a), 1.97 + 0.61 * cos(a), 0.18)
		b.box(INK, Vector3(0.05, 0.18 if j % 3 == 0 else 0.1, 0.025), KitMesh.xf(at, Vector3(0, 0, -j * 30)))
	var hour: float = TAU * quarters / 48.0
	var minute: float = TAU * quarters / 4.0
	var pivot := Vector3(0, 1.97, 0.24)
	b.rod(INK, pivot, pivot + Vector3(sin(hour), cos(hour), 0) * 0.38, 0.052)
	b.rod(RED, pivot, pivot + Vector3(sin(minute), cos(minute), 0) * 0.6, 0.026)
	for x: float in [-SPACING, SPACING]:
		b.box_on(FIR, Vector3(0.8, 0.1, 0.61), Vector3(x, 1, 0))
		b.rod("steel", Vector3(x, 1.1, -0.21), Vector3(x, 1.83, -0.21), 0.048)
		b.cyl(BRASS, 0.31, 0.32, KitMesh.xf(Vector3(x, 1.43, 0)), 0.14)
		b.cyl(BRASS, 0.37, 0.085, KitMesh.xf(Vector3(x, 1.39, 0)))
		b.cyl("steel", 0.058, 0.12, KitMesh.xf(Vector3(x, 1.28, 0)))


static func _cans(b: KitMesh.Builder, p: Array) -> void:
	for k: int in 2:
		var x: float = -SPACING if k == 0 else SPACING
		var capacity: int = 5 if k == 0 else 3
		var height: float = capacity * 0.21 + 0.21
		b.cyl("steel", 0.42, height, KitMesh.xf(Vector3(x, 1, 0)))
		b.cyl(BLUE, 0.445, 0.1, KitMesh.xf(Vector3(x, 0.97 + height, 0)))
		b.box_on(INK, Vector3(0.32, height - 0.09, 0.08), Vector3(x, 1.045, 0.41))
		for j: int in capacity:
			b.box_on(IVORY, Vector3(0.11, 0.03, 0.05), Vector3(x + 0.1, 1.26 + 0.21 * j, 0.46))
			if j < p[k]:
				b.box_on("paint:#7ed7dc", Vector3(0.17, 0.177, 0.04), Vector3(x - 0.052, 1.08 + 0.21 * j, 0.455))
		b.rod(BRASS, Vector3(x * 0.78, 1.17, 0), Vector3(x * 0.78, 1.39, 0), 0.067)
	b.tube("steel", PackedVector3Array([Vector3(-1.18, 1.29, 0), Vector3(0, 1.29, 0), Vector3(0, 2.21, 0), Vector3(SPACING, 2.21, 0), Vector3(SPACING, 1.95, 0)]), 0.084, 10, 0.15)
	b.rod(BRASS, Vector3(0, 1.68, 0), Vector3(0, 1.68, 0.31), 0.07)
	b.rod(RED, Vector3(-0.25, 1.68, 0.31), Vector3(0.25, 1.68, 0.31), 0.054)


static func _flues(b: KitMesh.Builder, p: Array) -> void:
	b.rod("dark_steel", Vector3(-SPACING, 1.56, 0), Vector3(SPACING, 1.56, 0), 0.15, 12)
	for k: int in 2:
		var x: float = -SPACING if k == 0 else SPACING
		b.cyl(RED, 0.38, 1.4, KitMesh.xf(Vector3(x, 1, 0)))
		for h: float in [1.11, 1.86, 2.32]:
			b.cyl("dark_steel", 0.41, 0.095, KitMesh.xf(Vector3(x, h, 0)))
		b.cyl(INK, 0.31, 0.047, KitMesh.xf(Vector3(x, 2.39, 0)))
		for j: int in p[k]:
			b.cyl(SOOT, 0.31 - 0.016 * j, 0.13, KitMesh.xf(Vector3(x, 2.43 + 0.13 * j, 0)), 0.035, 9)
		b.rod(FIR, Vector3(x * 0.65, 1.01, 0.49), Vector3(x * 0.82, 2.02, 0.49), 0.035)
		b.cyl("rubber", 0.12, 0.27, KitMesh.xf(Vector3(x * 0.82, 1.98, 0.49)), 0.018, 9)
	b.box_on(BLUE, Vector3(0.6, 0.77, 0.48), Vector3(0, 1, 0))
	b.rod(BRASS, Vector3(0, 1.47, 0.31), Vector3(0, 1.47, 0.19), 0.09)
	var tip := Vector3(0.5 if p[2] == 1 else 0, 1.47 if p[2] == 1 else 2.06, 0.3)
	b.rod("steel", Vector3(0, 1.47, 0.3), tip, 0.033)
	b.cyl(RED, 0.072, 0.18, KitMesh.xf(tip - Vector3.UP * 0.09))
