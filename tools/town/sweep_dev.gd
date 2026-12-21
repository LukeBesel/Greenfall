class_name TownSweepDev
extends RefCounted
## [a2] Dev: --town-sweep=x0,z0,x1,z1[,width] takes every junk piece within width/2 m (default 4) of a
## line on the ground (metres from the start cell), the quiet way a scoop pass would, so a render
## shows what a swept strip looks like (the effects track's trail map, CleanTrail, is drawn from the
## dead pieces). Several strips: separate with ';'. Prints a [town-sweep] line. Renders only: the
## frame-burst tool that plays a real scoop pass needs minutes of game time, hours here.


static func run(so: Node) -> void:
	var globe: OrbitPlanet = so.get("globe")
	var w: Node = so.get("w")
	var f: SphereField = globe.field
	var litter: Variant = w.get("litter")
	var jv: Variant = globe.get("junk_view")
	for one: String in DevHooks.get_s("town-sweep", "").split(";", false):
		var a: PackedStringArray = one.split(",")
		if a.size() < 4:
			continue
		var half: float = (float(a[4]) if a.size() > 4 else 4.0) * 0.5
		var p0: Vector3 = globe.terrain.ground(globe.terrain.local_to_dir(globe.start_cell(), float(a[0]), float(a[1])))
		var p1: Vector3 = globe.terrain.ground(globe.terrain.local_to_dir(globe.start_cell(), float(a[2]), float(a[3])))
		var steps: int = maxi(1, int(p0.distance_to(p1) / 2.0))
		var taken: int = 0
		var cells: Dictionary = {}
		for k: int in steps + 1:
			var p: Vector3 = p0.lerp(p1, float(k) / steps)
			for c: int in f.hexes_near(p, 1):
				cells[c] = true
			if litter is SphereLitter:
				(litter as SphereLitter).sweep(p, half + 0.5)
		for c: int in cells:
			for pid: int in f.pieces_in(c):
				if f.piece_alive[pid] == 0:
					continue
				var q: Vector3 = f.piece_pos[pid]
				var t: float = clampf((q - p0).dot(p1 - p0) / maxf((p1 - p0).length_squared(), 0.001), 0.0, 1.0)
				if q.distance_to(p0.lerp(p1, t)) > half:
					continue
				f.remove_piece(pid)
				if jv != null and (jv as Object).has_method("hide_piece"):
					(jv as Object).call("hide_piece", pid)
				taken += 1
			globe.call("write_cell", c)
		print("[town-sweep] %s: %d pieces taken over %d cells" % [one, taken, cells.size()])
