extends RefCounted
## Two stuffed toys lying across Juno's crown. Both have embroidered
## details on their backs as well as faces for the Locker turntable.

const Parts := preload("res://systems/glim/glim_parts.gd")
const INK := Color("291e30")
const CREAM := Color("fff0d3")
const ROSE := Color("ff8091")


static func _fin(p: Parts, s: float) -> void:
	# Each cross section stores distance from the centre, lift, sweep
	# and stuffing thickness. The rounded tips curl back up at the ends.
	var sections := [
		Vector4(0.35,0.21,0.07,0.245), Vector4(0.578,0.212,0.077,0.229),
		Vector4(0.764,0.158,0.112,0.206), Vector4(0.916,0.086,0.156,0.193),
		Vector4(1.05,0.022,0.204,0.159), Vector4(1.17,-0.012,0.241,0.112),
		Vector4(1.263,0.015,0.278,0.054), Vector4(1.299,0.048,0.296,0.007)]
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	var last := Vector3.ZERO
	for i: int in sections.size():
		var q: Vector4 = sections[i]
		var pos := Vector3(q.x * s, q.y, q.z)
		for j: int in n:
			var a := TAU * float(j) / n
			var point := pos + Vector3(0.0, sin(a), -2.41 * cos(a)) * q.w
			mesh.add_vertex(point)
			if i == 0:
				continue
			var k := n * (i - 1) + j
			var b := n * (i - 1) + (j + 1) % n
			var order := [k, k + n, b, b, k + n, b + n]
			if s < 0.0:
				order.reverse()
			for idx: int in order:
				mesh.add_index(idx)
		var front := pos + Vector3.FORWARD * (q.w * 2.41)
		if i > 1:
			p.thread(CREAM, last.lerp(front, 0.14), last.lerp(front, 0.75), 0.019)
		last = front
		if i in [2, 3, 4]:
			p.oval(Color("bcf3eb"), pos + Vector3.UP * q.w, Vector3(0.049, 0.015, 0.084),
				Vector3(0, 0, -21 * s), 8)
	mesh.generate_normals()
	p.add(mesh.commit(), Color("3797cb"), Vector3.ZERO)


static func manta(p: Parts) -> void:
	var ocean := Color("3189b7")
	var aqua := Color("56cee1")
	var blue := Color("185689")
	p.oval(blue, Vector3(0, 0.177, 0.085), Vector3(0.704, 0.309, 0.722), Vector3.ZERO, 24)
	p.oval(CREAM, Vector3(0, 0.054, -0.136), Vector3(0.711, 0.221, 0.632), Vector3.ZERO, 24)
	p.oval(ocean, Vector3(0, 0.256, -0.135), Vector3(0.754, 0.415, 0.669), Vector3.ZERO, 28)
	# A ribbon tail and a little heart at its tip.
	p.oval(ocean, Vector3(-0.116, 0.408, 0.642), Vector3(0.102, 0.111, 0.417), Vector3(-46, -24, 0))
	for s: float in [-1.0, 1.0]:
		_fin(p, s)
		p.oval(ROSE, Vector3(-0.244 + 0.071 * s, 0.751, 0.931), Vector3(0.078, 0.154, 0.07),
			Vector3(-20, 0, -39 * s))
		# Rolled cephalic fins, each with a pale lining.
		p.oval(aqua, Vector3(0.534 * s, 0.389, -0.516), Vector3(0.13, 0.234, 0.136), Vector3(-26, 0, -26 * s))
		p.oval(CREAM, Vector3(0.557 * s, 0.426, -0.615), Vector3(0.071, 0.127, 0.061), Vector3(-24, 0, -26 * s))
		var eye := Vector3(0.286 * s, 0.283, -0.751)
		p.oval(INK, eye, Vector3(0.098, 0.122, 0.049), Vector3(2, -19 * s, 0), 16)
		p.oval(Color.WHITE, eye + Vector3(0.021 + 0.015 * s, 0.039, -0.045), Vector3.ONE * 0.03, Vector3.ZERO, 8)
		p.oval(ROSE, Vector3(0.402 * s, 0.165, -0.685), Vector3(0.101, 0.042, 0.028), Vector3(0, -27 * s, 0))
		# A soft W mouth with a little tongue peeking out.
		p.thread(INK, Vector3(0, 0.204, -0.805), Vector3(0.064 * s, 0.158, -0.792), 0.022)
		p.thread(INK, Vector3(0.064 * s, 0.158, -0.792), Vector3(0.125 * s, 0.199, -0.794), 0.022)
		for i: int in 3:
			p.oval(aqua, Vector3((0.175 + i * 0.115) * s, 0.643 - i * i * 0.016, 0.033),
				Vector3(0.043, 0.025, 0.057), Vector3(0, 0, -14 * s), 8)
	p.oval(ROSE, Vector3(0, 0.131, -0.783), Vector3(0.069, 0.067, 0.023))


static func fox(p: Parts) -> void:
	var ginger := Color("ed7734")
	var chestnut := Color("973c2b")
	var biscuit := Color("ffb25c")
	var apricot := Color("de6045")
	p.oval(ginger, Vector3(0.036, 0.19, 0.225), Vector3(0.746, 0.404, 0.578), Vector3.ZERO, 20)
	# Curl the bushy tail around the body and up past one ear.
	p.oval(chestnut, Vector3(-0.49, 0.168, 0.414), Vector3(0.499, 0.249, 0.225), Vector3(0, -23, 0))
	p.oval(ginger, Vector3(-0.776, 0.264, 0.063), Vector3(0.265, 0.298, 0.452), Vector3(35, 16, 0), 20)
	p.oval(CREAM, Vector3(-0.788, 0.56, -0.163), Vector3(0.232, 0.282, 0.201), Vector3(-12, 0, -22), 18)
	p.oval(CREAM, Vector3(-0.694, 0.707, -0.139), Vector3(0.139, 0.22, 0.128), Vector3(-4, 0, -29))
	p.oval(CREAM, Vector3(0.433, 0.276, 0.697), Vector3(0.177, 0.158, 0.046), Vector3(-6, 24, 0))
	for s: float in [-1.0, 1.0]:
		p.thread(chestnut, Vector3(0.343, 0.274 - s * 0.068, 0.785), Vector3(0.502, 0.274 + s * 0.068, 0.715), 0.022)
	for i: int in 10:
		var a := 0.17 + i * 0.261
		var pos := Vector3(0.062, 0.191 + 0.405 * sin(a), 0.225 + 0.576 * cos(a))
		var dx := Vector3(0.018, 0.042 * cos(a), -0.061 * sin(a))
		p.thread(CREAM, pos - dx, pos + dx, 0.015)
	var head := Vector3(0.156, 0.29, -0.307)
	p.oval(ginger, head, Vector3(0.66, 0.444, 0.477), Vector3.ZERO, 26)
	for s: float in [-1.0, 1.0]:
		var ear := head + Vector3(0.455 * s, 0.353, -0.023)
		p.disc(ginger, ear, 0.064, 0.281, 0.51, Vector3(0, 0, -23 * s), 16)
		p.oval(chestnut, ear + Vector3(0.098 * s, 0.231, 0), Vector3(0.073, 0.097, 0.072), Vector3(0, 0, -23 * s))
		p.oval(CREAM, ear + Vector3(0.018 * s, 0.022, -0.147), Vector3(0.146, 0.19, 0.065), Vector3(-23, 0, -23 * s))
		p.oval(apricot, ear + Vector3(0.018 * s, 0.025, -0.184), Vector3(0.093, 0.134, 0.049), Vector3(-24, 0, -23 * s))
		p.oval(CREAM, head + Vector3(0.254 * s, -0.114, -0.312), Vector3(0.31, 0.181, 0.159), Vector3(0, -18 * s, 12 * s), 18)
		# Little dangling paws with brown toe stitches tucked over the brow.
		var paw := head + Vector3(0.337 * s, -0.384, -0.148)
		p.oval(biscuit, paw + Vector3.BACK * 0.115, Vector3(0.159, 0.153, 0.264), Vector3(-17, 0, 0))
		p.oval(CREAM, paw, Vector3(0.16, 0.135, 0.188), Vector3.ZERO, 16)
		for toe: float in [-0.041, 0.041]:
			p.thread(chestnut, paw + Vector3(toe, -0.063, -0.16), paw + Vector3(toe, -0.009, -0.184), 0.013)
		var eye := head + Vector3(0.262 * s, 0.045, -0.455)
		p.thread(INK, eye, eye + Vector3(0.103 * s, 0.058, 0.044), 0.024)
		p.thread(INK, eye, eye + Vector3(-0.103 * s, 0.041, -0.01), 0.024)
		p.oval(ROSE, eye + Vector3(0.123 * s, -0.07, 0.023), Vector3(0.088, 0.038, 0.027), Vector3(0, -26 * s, 0))
		for i: int in 4:
			var a := 0.53 + i * 0.211
			var edge := head + Vector3(0.547 * sin(a) * s, 0.369 * cos(a), -0.27)
			var dx := Vector3(0.029 * cos(a) * s, -0.025 * sin(a), 0)
			p.thread(CREAM, edge - dx, edge + dx, 0.015)
	p.oval(CREAM, head + Vector3(0, -0.103, -0.408), Vector3(0.197, 0.133, 0.151), Vector3.ZERO, 16)
	p.oval(INK, head + Vector3(0, -0.027, -0.534), Vector3(0.083, 0.054, 0.049))
	p.thread(INK, head + Vector3(0, -0.052, -0.551), head + Vector3(0, -0.124, -0.561), 0.017)
	p.oval(ROSE, head + Vector3(-0.028, -0.158, -0.55), Vector3(0.052, 0.053, 0.028))
