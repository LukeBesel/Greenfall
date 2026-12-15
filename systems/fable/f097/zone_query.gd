extends RefCounted
## F097: what the Command map pays per frame for painted tiles and crew marks, split by stage, and
## a bounded query that returns the same tiles. Uses the real SphereGrid, SphereSurface,
## CommandOverlay.screen_of and CommandOverlay.cluster. Draws nothing and changes nothing.
##
## The live loop (robots/sphere/command_overlay.gd _draw) visits every painted cell every frame:
## corners (geometry), six screen_of calls (projection), then a screen test on the first corner.
## A cell far off screen costs as much as one that is drawn. It stops only after DRAW_CAP polygons.

const Overlay := preload("res://robots/sphere/command_overlay.gd")
const Command := preload("res://robots/sphere/sphere_command.gd")
const DRAW_CAP := 900   # command_overlay.gd: `if drawn > 900: break`
const MARGIN := 80.0    # command_overlay.gd: the screen rect grown by 80 px


## The live rule for one cell: its screen polygon, or empty when it is not drawn.
static func live_poly(cam: Camera3D, surf: SphereSurface, grid: SphereGrid, c: int, size: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for d: Vector3 in grid.corners(c):
		var sp: Variant = Overlay.screen_of(cam, surf, surf.ground(d))
		if sp == null:
			return PackedVector2Array()
		out.append(sp)
	if out.size() < 3 or not Rect2(Vector2(-MARGIN, -MARGIN), size + Vector2(MARGIN, MARGIN) * 2.0).has_point(out[0]):
		return PackedVector2Array()
	return out


## The live pass over a painted zone, in the zone's own order. Returns the cells it would draw.
static func live_pass(cam: Camera3D, surf: SphereSurface, grid: SphereGrid, zone: Dictionary, size: Vector2) -> PackedInt32Array:
	var drawn := PackedInt32Array()
	for c: int in zone:
		if drawn.size() > DRAW_CAP:
			break
		if live_poly(cam, surf, grid, c, size).size() >= 3:
			drawn.append(c)
	return drawn


## Stage costs in microseconds for one frame over `zone`: geometry (corners and ground points),
## projection (screen_of on those points), and the whole live pass.
static func stage_costs(cam: Camera3D, surf: SphereSurface, grid: SphereGrid, zone: Dictionary, size: Vector2) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var points: Array[PackedVector3Array] = []
	for c: int in zone:
		var ring := grid.corners(c)
		for i: int in ring.size():
			ring[i] = surf.ground(ring[i])
		points.append(ring)
	var t1 := Time.get_ticks_usec()
	for ring: PackedVector3Array in points:
		for p: Vector3 in ring:
			Overlay.screen_of(cam, surf, p)
	var t2 := Time.get_ticks_usec()
	var drawn := live_pass(cam, surf, grid, zone, size)
	var t3 := Time.get_ticks_usec()
	return {"geometry_us": t1 - t0, "projection_us": t2 - t1, "live_us": t3 - t2, "drawn": drawn.size(), "cells": zone.size()}


## The bounded query: start at the cell in the middle of the screen and spread over neighbours
## while a cell's centre is on screen (with room for the live margin and one hex). Only cells that
## are both reached and painted get the live rule. Cost follows what is on screen, not what is painted.
static func bounded_pass(cam: Camera3D, surf: SphereSurface, grid: SphereGrid, zone: Dictionary, size: Vector2, stats: Dictionary = {}) -> PackedInt32Array:
	var drawn := PackedInt32Array()
	var start: int = Command.pick_cell(cam, size * 0.5, surf, grid)
	if start < 0:
		return drawn
	# One hex on screen, measured where it is largest (under the camera), for the spread margin.
	var hex_px := 0.0
	var mid: Variant = Overlay.screen_of(cam, surf, surf.ground(grid.centers[start]))
	if mid != null:
		for d: Vector3 in grid.corners(start):
			var sp: Variant = Overlay.screen_of(cam, surf, surf.ground(d))
			if sp != null:
				hex_px = maxf(hex_px, ((sp as Vector2) - (mid as Vector2)).length())
	var grow: float = MARGIN + hex_px * 4.0 + 8.0
	var rect := Rect2(Vector2(-grow, -grow), size + Vector2(grow, grow) * 2.0)
	var seen := {start: true}
	var queue := PackedInt32Array([start])
	var head := 0
	while head < queue.size():
		var c: int = queue[head]
		head += 1
		if zone.has(c):
			if live_poly(cam, surf, grid, c, size).size() >= 3:
				drawn.append(c)
		for k: int in grid.nbr_count[c]:
			var n: int = grid.nbr[c * 6 + k]
			if n < 0 or seen.has(n):
				continue
			seen[n] = true
			var sp: Variant = Overlay.screen_of(cam, surf, surf.ground(grid.centers[n]))
			if sp != null and rect.has_point(sp):
				queue.append(n)
	stats["visited"] = queue.size()
	return drawn


## Painted cells: a filled disc of `n` cells around `home` (how a player paints: one area).
static func disc(grid: SphereGrid, home: int, n: int) -> Dictionary:
	var out := {home: true}
	var queue := PackedInt32Array([home])
	var head := 0
	while head < queue.size() and out.size() < n:
		var c: int = queue[head]
		head += 1
		for k: int in grid.nbr_count[c]:
			var m: int = grid.nbr[c * 6 + k]
			if m >= 0 and not out.has(m) and out.size() < n:
				out[m] = true
				queue.append(m)
	return out


## Places the camera `height` m above the ground at `dir`, tilted like the Command view.
static func aim(cam: Camera3D, surf: SphereSurface, dir: Vector3, height: float, tilt: float = 0.35) -> void:
	var up := dir.normalized()
	var ground := surf.ground(up)
	var side := up.cross(Vector3(0.3, 0.2, 0.93)).normalized()
	var fwd := side.cross(up).normalized()
	cam.global_position = ground + up * height * cos(tilt) - fwd * height * sin(tilt)
	cam.look_at(ground, fwd)


## Crew marks: `n` robots spread over `spread_px` of screen, through the real cluster().
static func cluster_cost(n: int, size: Vector2, seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pts: Array = []
	for i: int in n:
		pts.append({"unit": {}, "pos": Vector2(rng.randf() * size.x, rng.randf() * size.y), "role": ["clean", "haul", "plant"][i % 3], "state": i % 3})
	var t0 := Time.get_ticks_usec()
	var groups: Array = Overlay.cluster(pts, Overlay.CLUSTER_PX)
	return {"cluster_us": Time.get_ticks_usec() - t0, "robots": n, "marks": groups.size()}
