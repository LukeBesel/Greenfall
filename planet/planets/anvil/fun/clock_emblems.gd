extends RefCounted
## The stamp picture of each of Anvil's 20 bases (fun/clock.gd). One list of simple shapes per base, used
## twice: inked on the works card (ink) and as brass relief on that base's clock (relief).
## Coordinates run from -1 to 1, y up. Shapes: ["l", [x, y, ..], width] a bent line, ["o", x, y, r, width] a
## ring, ["c", x, y, r] a disc, ["p", [x, y, ..]] a filled shape (a fan from its first corner).

const SHAPES: Dictionary = {
	# The gate with a fire behind it.
	"cinder_gate": [["l", [-0.72, -0.7, -0.72, 0.2, -0.5, 0.58, 0, 0.74, 0.5, 0.58, 0.72, 0.2, 0.72, -0.7], 0.17], ["l", [-0.95, -0.76, 0.95, -0.76], 0.13],
		["p", [0, -0.6, 0.3, -0.42, 0.34, -0.12, 0.16, 0.06, 0.06, 0.4, -0.12, 0.14, -0.32, -0.08, -0.3, -0.42]]],
	# A coil on its cradle.
	"coilworks": [["o", 0, 0.14, 0.7, 0.13], ["o", 0, 0.14, 0.45, 0.11], ["o", 0, 0.14, 0.2, 0.11], ["l", [0.7, 0.14, 0.92, -0.4], 0.12], ["p", [0, -0.62, 0.62, -0.5, 0.8, -0.84, -0.8, -0.84, -0.62, -0.5]]],
	# Soup of the day.
	"furnace_row": [["p", [0, -0.1, 0.82, -0.1, 0.7, -0.42, 0.4, -0.68, -0.4, -0.68, -0.7, -0.42, -0.82, -0.1]], ["l", [-0.4, -0.8, 0.4, -0.8], 0.12],
		["l", [-0.4, 0.1, -0.5, 0.3, -0.32, 0.5, -0.42, 0.74], 0.1], ["l", [0, 0.1, -0.1, 0.3, 0.08, 0.5, -0.02, 0.74], 0.1], ["l", [0.4, 0.1, 0.3, 0.3, 0.48, 0.5, 0.38, 0.74], 0.1]],
	# A signal with its arm up.
	"tipple_junction": [["l", [-0.3, -0.72, -0.3, 0.8], 0.15], ["p", [-0.28, 0.42, -0.2, 0.62, 0.72, 0.9, 0.8, 0.66]], ["c", -0.3, -0.05, 0.2], ["l", [-0.75, -0.8, 0.75, -0.8], 0.13], ["l", [0.1, -0.5, 0.7, -0.5], 0.1]],
	# Terraces, and a pot on the top one.
	"slagback": [["p", [-0.9, -0.8, 0.9, -0.8, 0.9, -0.52, -0.9, -0.52]], ["p", [-0.9, -0.44, 0.45, -0.44, 0.45, -0.16, -0.9, -0.16]], ["p", [-0.9, -0.08, 0.02, -0.08, 0.02, 0.18, -0.9, 0.18]],
		["p", [-0.56, 0.24, -0.32, 0.24, -0.24, 0.5, -0.64, 0.5]], ["l", [-0.44, 0.5, -0.44, 0.76], 0.07], ["c", -0.44, 0.82, 0.14]],
	# A cooling tower over still water.
	"stillwater": [["p", [0, 0.2, 0.36, 0.72, 0.28, 0.2, 0.62, -0.42, -0.62, -0.42, -0.28, 0.2, -0.36, 0.72, 0.36, 0.72]], ["l", [-0.8, -0.6, -0.4, -0.52, 0, -0.6, 0.4, -0.52, 0.8, -0.6], 0.09], ["l", [-0.6, -0.8, -0.2, -0.72, 0.2, -0.8, 0.6, -0.72], 0.09]],
	# A loaded barge.
	"barge_cut": [["p", [0, -0.12, 0.95, -0.12, 0.66, -0.5, -0.66, -0.5, -0.95, -0.12]], ["p", [-0.52, -0.04, 0.02, -0.04, -0.24, 0.42]], ["p", [-0.02, -0.04, 0.6, -0.04, 0.3, 0.56]], ["l", [-0.85, -0.72, -0.45, -0.62, 0, -0.72, 0.45, -0.62, 0.85, -0.72], 0.1]],
	# The Pour: a ladle tipping.
	"the_pour": [["p", [-0.66, 0.66, 0.34, 0.86, 0.46, 0.2, 0.1, 0.0, -0.5, 0.12]], ["l", [0.42, 0.62, 0.6, 0.44, 0.62, -0.5], 0.15], ["p", [0.1, -0.6, 0.95, -0.6, 0.8, -0.84, -0.8, -0.84, -0.6, -0.66]], ["o", -0.1, 0.44, 0.16, 0.07]],
	# A leaning frame with a leaf on it.
	"old_smelt": [["l", [-0.78, -0.8, -0.5, 0.6, 0.62, 0.36, 0.8, -0.8], 0.13], ["l", [-0.62, 0.0, 0.7, -0.12], 0.1], ["l", [-0.3, -0.8, -0.1, -0.3, 0.12, 0.02], 0.07], ["p", [0.1, 0.0, 0.42, -0.02, 0.5, 0.26, 0.2, 0.24]], ["p", [-0.12, -0.34, -0.42, -0.34, -0.5, -0.1, -0.24, -0.12]]],
	# The tall one, with its lit window.
	"tallstack": [["p", [-0.34, -0.8, 0.34, -0.8, 0.17, 0.62, -0.17, 0.62]], ["l", [-0.27, 0.68, 0.27, 0.68], 0.13], ["c", 0.55, 0.5, 0.14], ["l", [0.55, 0.76, 0.55, 0.88], 0.06], ["l", [0.8, 0.5, 0.92, 0.5], 0.06], ["l", [0.73, 0.68, 0.82, 0.77], 0.06], ["l", [-0.7, -0.8, 0.7, -0.8], 0.12]],
	# A zig-zag, a wagon at the top.
	"switchback_yard": [["l", [0.8, -0.8, -0.7, -0.52, 0.66, -0.22, -0.62, 0.08, 0.2, 0.26], 0.12], ["p", [-0.12, 0.42, 0.5, 0.54, 0.58, 0.9, -0.24, 0.74]], ["c", 0.02, 0.36, 0.09], ["c", 0.38, 0.43, 0.09]],
	# A funnel and what it waits for.
	"raincatch": [["p", [0, -0.1, 0.8, 0.3, 0.8, 0.42, -0.8, 0.42, -0.8, 0.3]], ["l", [0, -0.05, 0, -0.8], 0.15], ["l", [-0.4, -0.8, 0.4, -0.8], 0.11], ["l", [-0.42, 0.58, -0.36, 0.8], 0.09], ["l", [0, 0.6, 0.06, 0.86], 0.09], ["l", [0.42, 0.58, 0.48, 0.8], 0.09]],
	# A bottle kiln.
	"kiln_street": [["p", [0, 0.1, 0.2, -0.36, 0.2, -0.8, 0.62, -0.8, 0.66, -0.36, 0.5, 0.02, 0.2, 0.36, 0.16, 0.76, -0.16, 0.76, -0.2, 0.36, -0.5, 0.02, -0.66, -0.36, -0.62, -0.8, -0.2, -0.8, -0.2, -0.36, 0.2, -0.36]], ["l", [-0.26, 0.84, 0.26, 0.84], 0.1]],
	# The bucket wheel.
	"bucket_bend": [["o", 0, 0, 0.56, 0.13], ["c", 0, 0, 0.17], ["l", [-0.5, 0, 0.5, 0], 0.08], ["l", [-0.25, -0.43, 0.25, 0.43], 0.08], ["l", [-0.25, 0.43, 0.25, -0.43], 0.08],
		["p", [0.6, -0.12, 0.94, -0.06, 0.9, 0.2, 0.6, 0.16]], ["p", [0.36, 0.5, 0.5, 0.8, 0.26, 0.92, 0.12, 0.6]], ["p", [-0.24, 0.6, -0.44, 0.86, -0.66, 0.7, -0.46, 0.44]], ["p", [-0.6, 0.12, -0.94, 0.06, -0.9, -0.2, -0.6, -0.16]],
		["p", [-0.36, -0.5, -0.5, -0.8, -0.26, -0.92, -0.12, -0.6]], ["p", [0.24, -0.6, 0.44, -0.86, 0.66, -0.7, 0.46, -0.44]]],
	# Two stacks and the bridge between them.
	"twin_flues": [["p", [-0.72, -0.8, -0.3, -0.8, -0.38, 0.8, -0.64, 0.8]], ["p", [0.3, -0.8, 0.72, -0.8, 0.64, 0.8, 0.38, 0.8]], ["l", [-0.4, 0.3, 0.4, 0.3], 0.13], ["l", [-0.36, 0.02, 0, 0.26, 0.36, 0.02], 0.08]],
	# Strip steel looping between two rolls.
	"ribbon_mill": [["l", [-0.95, 0, 0.12, 0, 0.36, 0.34, 0.62, 0.3, 0.6, -0.04, 0.34, -0.36, 0.5, -0.72, 0.9, -0.66], 0.12], ["o", -0.42, 0.38, 0.24, 0.11], ["o", -0.42, -0.38, 0.24, 0.11]],
	# A splinter of black glass.
	"blackglass_cut": [["p", [-0.1, 0.88, 0.34, 0.3, 0.2, -0.8, -0.34, -0.8, -0.44, 0.1]], ["p", [0.46, 0.14, 0.72, -0.2, 0.62, -0.8, 0.32, -0.8]], ["l", [-0.8, 0.5, -0.56, 0.62], 0.07], ["l", [-0.86, 0.2, -0.62, 0.24], 0.07]],
	# An engine on its way home.
	"roundhouse_end": [["p", [-0.7, -0.36, 0.44, -0.36, 0.44, 0.12, -0.7, 0.12]], ["p", [0.4, -0.36, 0.86, -0.36, 0.86, 0.6, 0.4, 0.6]], ["p", [-0.56, 0.1, -0.32, 0.1, -0.26, 0.56, -0.62, 0.56]], ["o", -0.46, -0.56, 0.2, 0.1], ["o", 0.04, -0.56, 0.2, 0.1], ["o", 0.58, -0.56, 0.2, 0.1], ["l", [0.34, 0.66, 0.94, 0.66], 0.1]],
	# A pipe that thinks it is a tree.
	"pipe_orchard": [["l", [0, -0.8, 0, 0.62], 0.16], ["l", [0, -0.2, -0.56, -0.2, -0.56, 0.3], 0.13], ["l", [0, 0.1, 0.56, 0.1, 0.56, 0.46], 0.13], ["c", -0.56, 0.5, 0.2], ["c", 0, 0.76, 0.2], ["c", 0.56, 0.66, 0.2], ["l", [-0.4, -0.8, 0.4, -0.8], 0.12]],
	# A lantern on its hook.
	"lantern_court": [["l", [-0.3, 0.56, -0.2, 0.82, 0.2, 0.82, 0.3, 0.56], 0.09], ["p", [-0.4, 0.4, 0.4, 0.4, 0.26, 0.58, -0.26, 0.58]], ["l", [-0.38, 0.4, -0.46, -0.5], 0.1], ["l", [0.38, 0.4, 0.46, -0.5], 0.1], ["p", [-0.56, -0.54, 0.56, -0.54, 0.46, -0.78, -0.46, -0.78]], ["p", [0, -0.36, 0.2, -0.2, 0.12, 0.02, 0, 0.24, -0.12, 0.02, -0.2, -0.2]]],
}


## Draws the picture on a control, r = half its size, turned a little like a hand-held stamp.
static func ink(on: CanvasItem, id: String, at: Vector2, r: float, color: Color, turn: float = 0.0) -> void:
	var xf := Transform2D(turn, at) * Transform2D(0.0, Vector2(r, -r), 0.0, Vector2.ZERO)
	for s: Array in SHAPES.get(id, []):
		match str(s[0]):
			"l":
				var pts: PackedVector2Array = xf * _points(s[1])
				on.draw_polyline(pts, color, float(s[2]) * r, true)
			"p":
				var fan: PackedVector2Array = xf * _points(s[1])
				for k: int in range(1, fan.size() - 1):  # a fan, like the relief: its corners may be concave
					if absf((fan[k] - fan[0]).cross(fan[k + 1] - fan[0])) > 0.01:
						on.draw_colored_polygon(PackedVector2Array([fan[0], fan[k], fan[k + 1]]), color)
			"o":
				on.draw_arc(xf * Vector2(s[1], s[2]), float(s[3]) * r, 0.0, TAU, 40, color, float(s[4]) * r, true)
			"c":
				on.draw_circle(xf * Vector2(s[1], s[2]), float(s[3]) * r, color)


## The same picture standing proud of a plate: at faces +Z, r = half its size in metres.
static func relief(b: KitMesh.Builder, key: String, id: String, at: Transform3D, r: float, depth: float = 0.02) -> void:
	for s: Array in SHAPES.get(id, []):
		match str(s[0]):
			"l":
				var pts: PackedVector2Array = _points(s[1])
				for k: int in pts.size() - 1:
					var a: Vector2 = pts[k] * r
					var c: Vector2 = pts[k + 1] * r
					var w: float = float(s[2]) * r
					b.box(key, Vector3(a.distance_to(c) + w * 0.7, w, depth), at * Transform3D(Basis(Vector3.BACK, (c - a).angle()), Vector3((a.x + c.x) * 0.5, (a.y + c.y) * 0.5, 0)), 0.003)
			"p":
				var poly := PackedVector2Array()
				for p: Vector2 in _points(s[1]):
					poly.append(p * r)
				b.add(key, AnvilHubs.prism(poly, depth), at)
			"o":
				var rim := PackedVector3Array()
				for k: int in 25:
					var turn: float = TAU * k / 24.0
					rim.append(at * Vector3((float(s[1]) + cos(turn) * float(s[3])) * r, (float(s[2]) + sin(turn) * float(s[3])) * r, 0))
				b.tube(key, rim, float(s[4]) * r * 0.55, 6)
			"c":
				b.cyl(key, float(s[3]) * r, depth, at * KitMesh.xf(Vector3(float(s[1]) * r, float(s[2]) * r, -depth * 0.5), Vector3(90, 0, 0)), 0.003, 14)


static func _points(flat: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k: int in range(0, flat.size(), 2):
		out.append(Vector2(flat[k], flat[k + 1]))
	return out
