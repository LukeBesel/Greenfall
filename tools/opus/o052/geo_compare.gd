extends SceneTree
## O052: compares GeoSphere.generate(lv) with GeoSphere.from_grid(SphereGrid.generate(lv)):
## ids, CSR offsets, neighbour sets, neighbour order (cyclic rotation), triangles (as sets).
##   godot --headless --path . -s res://tools/opus/o052/geo_compare.gd -- --levels=4,7

func _initialize() -> void:
	var lvs := "4"
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("--levels="):
			lvs = a.substr(9)
	for s: String in lvs.split(","):
		var lv: int = int(s)
		var geo := GeoSphere.new(lv)
		geo.generate()
		var sg := SphereGrid.new()
		sg.generate(lv)
		var d: GeoSphere = GeoSphere.from_grid(sg)
		var same_set: int = 0
		var same_order: int = 0
		var rotated: int = 0
		var reversed_: int = 0
		var n: int = geo.cell_count()
		for i: int in n:
			var a: PackedInt32Array = geo.neighbors(i)
			var b: PackedInt32Array = d.neighbors(i)
			var sa := Array(a); sa.sort()
			var sb := Array(b); sb.sort()
			if sa == sb:
				same_set += 1
			if a == b:
				same_order += 1
			elif sa == sb:
				var k: int = Array(b).find(a[0])
				var rot := PackedInt32Array()
				for j: int in b.size():
					rot.append(b[(k + j) % b.size()])
				if rot == a:
					rotated += 1
				else:
					reversed_ += 1
		var ta := {}
		for t: int in range(0, geo.tris.size(), 3):
			var tri := [geo.tris[t], geo.tris[t + 1], geo.tris[t + 2]]
			tri.sort()
			ta[str(tri)] = true
		var tb_same: int = 0
		for t: int in range(0, d.tris.size(), 3):
			var tri := [d.tris[t], d.tris[t + 1], d.tris[t + 2]]
			tri.sort()
			if ta.has(str(tri)):
				tb_same += 1
		print("[o052-geo] " + JSON.stringify({"level": lv, "cells": n, "centers_equal": geo.centers == d.centers,
			"start_equal": geo.neighbor_start == d.neighbor_start, "same_neighbour_set": same_set,
			"same_order": same_order, "rotated_order": rotated, "other_order": reversed_,
			"tris_equal": geo.tris == d.tris, "tris_same_set": tb_same, "tris": geo.tris.size() / 3}))
	quit(0)
