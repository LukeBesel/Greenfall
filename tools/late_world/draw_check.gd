extends Node
## Do the animals still stand where they should? Fauna._draw_all keeps the instances of an animal
## that has not moved. This moves, hides, adds, removes and re-models random animals for 400 rounds
## and compares every MultiMesh with one where everything was drawn afresh.
## Needs a renderer (the headless one keeps no instances):
##   xvfb-run -a godot --rendering-driver opengl3 --path . res://tools/late_world/draw_check.tscn

class World:
	extends Node3D
	var field := HexField.new(1, 10.0, 3)
	var patch: Node3D

const KINDS: Dictionary = {"sparrow": "bird", "songbird": "bird", "rabbit": "hopper", "mossback": "quad", "rat": "quad", "bee": "swarm", "firefly": "swarm", "duck": "swim"}

var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.seed = 5
	var w := World.new()
	add_child(w)
	var fa := Fauna.new()
	fa.world = w
	w.add_child(fa)
	fa.set_process(false)
	fa.set("_night", 1.0)
	var bad := 0
	var compared := 0
	var kept := 0
	for i: int in 30:
		_add(fa)
	for step: int in 400:
		for a: Fauna.Animal in fa.animals:
			if _rng.randf() < 0.3:
				a.pos += Vector3(_rng.randf_range(-1, 1), 0, _rng.randf_range(-1, 1))
				a.yaw += 0.3
				a.fade = 0.0 if _rng.randf() < 0.1 else 1.0
				if a.kind == "bird":
					a.state = Fauna.St.FLY if _rng.randf() < 0.3 else Fauna.St.PECK
				elif a.sp == "mossback":
					a.state = Fauna.St.TUCK if _rng.randf() < 0.3 else Fauna.St.GRAZE
				a.fresh = true
			else:
				kept += 1
		if _rng.randf() < 0.3:
			_add(fa)
		if _rng.randf() < 0.15:
			fa.call("_remove", fa.animals[_rng.randi() % fa.animals.size()])
		fa.call("_draw_all")
		var got := _read(fa)
		for a: Fauna.Animal in fa.animals:
			a.fresh = true
		fa.call("_draw_all")
		var want := _read(fa)
		for m: String in want:
			var g: Array = got.get(m, [])
			var e: Array = want[m]
			if m == "(glow)" and absi(g.size() - e.size()) <= 1:
				continue  # one lit up, or went dark, between the two drawings
			if g.size() != e.size():
				bad += 1
				print("[draw-check] round %d: %s has %d instances, wants %d" % [step, m, g.size(), e.size()])
				continue
			for k: int in e.size():
				compared += 1
				# Bees and fireflies move with the clock between the two drawings.
				var near: float = 0.15 if m in ["bee", "(glow)"] else 0.0001
				var gx: Transform3D = g[k][0]
				var ex: Transform3D = e[k][0]
				if gx.origin.distance_to(ex.origin) > near or (near < 0.01 and (not gx.basis.is_equal_approx(ex.basis) or not (g[k][1] as Color).is_equal_approx(e[k][1]) or g[k][2] != Color.WHITE)):
					bad += 1
					print("[draw-check] round %d: %s %d stands at %s, wants %s" % [step, m, k, gx, ex])
	print("[draw-check] %s: %d instances compared, %d differ, %d kept from the frame before, %d animals at the end" % ["PASS" if bad == 0 and compared > 1000 else "FAIL", compared, bad, kept, fa.animals.size()])
	get_tree().quit(0 if bad == 0 and compared > 1000 else 1)


func _add(fa: Fauna) -> void:
	var a := Fauna.Animal.new()
	a.sp = KINDS.keys()[_rng.randi() % KINDS.size()]
	a.kind = KINDS[a.sp]
	a.key = "%s|%d" % [a.sp, _rng.randi()]
	a.hex = 0
	a.fade = 1.0
	a.pos = Vector3(_rng.randf_range(-20, 20), 0, _rng.randf_range(-20, 20))
	a.phase = _rng.randf() * TAU
	if a.kind == "swarm":
		for i: int in _rng.randi_range(3, 9):
			a.members.append([Vector3(_rng.randf(), 0.5, _rng.randf()), _rng.randf() * TAU])
	fa.animals.append(a)


func _read(fa: Fauna) -> Dictionary:
	var out: Dictionary = {}
	var all: Dictionary = (fa.get("_batches") as Dictionary).duplicate()
	if fa.get("_glow"):
		all["(glow)"] = fa.get("_glow")
	for m: String in all:
		var mm: MultiMesh = (all[m] as MultiMeshInstance3D).multimesh
		var list: Array = []
		for k: int in mm.visible_instance_count:
			list.append([mm.get_instance_transform(k), mm.get_instance_custom_data(k) if mm.use_custom_data else Color.WHITE, Color.WHITE if m == "(glow)" else mm.get_instance_color(k)])
		out[m] = list
	return out
