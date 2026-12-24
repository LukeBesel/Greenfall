extends "res://tools/rime_tale_stage.gd"
## Dev: pictures of Rime's frozen moments (planet/planets/rime/fun/ice_blocks.gd) without the globe:
##   godot --path . --rendering-driver opengl3 --resolution 640x400 res://tools/rime_ice_stage.tscn -- \
##       --fresh --quality=0 --out=/abs/DIR [--only=cake,bath] [--shots=day,night,melt,t0.5,t1.2close,end,close]
## t0.5 is that many seconds into the moment. Seen from Lumi's camera, 6 m behind him; "close" from
## his nose; "far" from 30 m.

const Blocks := preload("res://planet/planets/rime/fun/ice_blocks.gd")


class StageLumi extends Node3D:
	var model: PatchModel


class IceWorld extends StageWorld:
	pass


func _go() -> void:
	PlanetCfg.current = "rime"
	var out: String = DevHooks.get_s("out", "/tmp")
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	var shots: PackedStringArray = DevHooks.get_s("shots", "day,night,melt,end").split(",", false)
	var grid: SphereGrid = SphereGrid.for_freq(205)
	_terrain = SphereTerrain.new(grid, 4471)
	var world := IceWorld.new()
	add_child(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	var me := StageLumi.new()
	world.patch = me
	world.add_child(me)
	me.model = PatchModel.new()
	me.add_child(me.model)
	var piece: Node3D = Blocks.new()
	piece.call("setup", "ice_blocks", {"hubs": [], "grid": grid, "terrain": _terrain, "cells": SphereCells.new(grid.cell_count())}, null)
	world.add_child(piece)
	piece.set_process(false)
	piece.call("open_in", world)
	piece.set("land", Bare.new())
	var cam := Camera3D.new()
	cam.far = 3000.0
	cam.fov = 58.0
	add_child(cam)
	cam.make_current()
	var dir := Vector3(0.1, 1.0, 0.16).normalized()
	_ground(dir)
	var night: Variant = null
	for shot: String in shots:
		var dark: bool = shot.begins_with("night")
		if night == null or bool(night) != dark:
			night = dark
			_light(dark)
			if not dark:  # the bare snow here has no trash and no shade: the game's day is dimmer
				(_air.get_child(0) as WorldEnvironment).environment.tonemap_exposure = 0.42
		for what: String in (piece.get("_makers") as Dictionary):
			if not only.is_empty() and what not in only:
				continue
			var half: Vector3 = piece.call("_size_of", what)
			var spot: Transform3D = piece.call("_frame_at", dir, Vector3.BACK, half)
			(piece.get("_spots") as Dictionary)[what] = spot
			piece.call("_put_up", what)
			var b: Node3D = (piece.get("_blocks") as Dictionary)[what]
			var t0: int = Time.get_ticks_usec()
			var worst: int = 0
			while not b.visible:
				var t1: int = Time.get_ticks_usec()
				b.call("work")
				worst = maxi(worst, Time.get_ticks_usec() - t1)
			if shot == shots[0]:
				print("[ice] %s: made in %.0f ms, longest part %.0f ms" % [what, (Time.get_ticks_usec() - t0) / 1000.0, worst / 1000.0])
			var at: Vector3 = _terrain.ground((spot * Vector3(-half.x * 0.75, 0, half.z + 0.9)).normalized())
			me.global_transform = Transform3D(spot.basis, at)
			var eye: Vector3 = at + spot.basis * Vector3(1.5, 2.3, 5.0)
			var look: Vector3 = spot * Vector3(0.1, half.y * 0.9, 0)
			if shot.contains("close"):
				me.visible = false
				eye = spot * Vector3(0.5, half.y * 1.65, half.z + 1.7)
				look = spot * Vector3(0, half.y * 0.8, 0)
			elif shot.contains("far"):
				eye = spot * Vector3(4.0, 3.0, 30.0)
			elif shot.contains("side"):
				eye = spot * Vector3(4.6, 2.4, -2.6)
			if shot.begins_with("melt"):
				piece.call("_lean_on", what)
				piece.set("_k", 1.0)
				piece.call("_lean_model", 1.0)
				b.call("set_warmth", 1.0)
				b.call("set_melt", shot.trim_prefix("melt").to_float() if shot.length() > 4 else 0.5)
			elif shot.begins_with("t") or shot.begins_with("end"):  # t1.5 or, near by, t1.5close
				b.call("let_go")
				b.get("moment").call("pose", shot.trim_prefix("t").trim_suffix("close").to_float() if shot.begins_with("t") else float(b.get("moment").get("length")))
			cam.look_at_from_position(eye, look, spot.basis.y)
			for k: int in (14 if shot.begins_with("melt") else 4):
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, what, shot])
			me.visible = true
			piece.call("_walk_off")
			piece.set("_k", 0.0)
			piece.call("_lean_model", 0.0)
			(piece.get("state") as Dictionary).clear()
			piece.call("_take_down", what)
			await get_tree().process_frame
	print("[ice] done")
	get_tree().quit()


## No land here: only what the piece asks of it.
class Bare extends Node3D:
	func clear_disc(_d: Vector3, _r: float) -> void:
		pass
