extends "res://tools/rime_tale_stage.gd"
## Dev: pictures of the snow robots and the frosted robot of planet/planets/rime/fun/ without the globe:
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/rime_bots_stage.tscn -- \
##       --fresh --quality=2 --out=/abs/DIR [--only=name,name]

const Look := preload("res://planet/planets/rime/fun/snow_look.gd")
const Bits := preload("res://planet/planets/rime/fun/scrap_bits.gd")
const SHAPES: String = "res://planet/planets/rime/fun/shapes/"

var _cam: Camera3D


func _go() -> void:
	PlanetCfg.current = "rime"
	var out: String = DevHooks.get_s("out", "/tmp")
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	_cam = Camera3D.new()
	_cam.fov = 58.0
	add_child(_cam)
	_cam.make_current()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300, 300)
	var ground := MeshInstance3D.new()
	ground.mesh = plane
	var gm: StandardMaterial3D = Ice.snow().duplicate()
	gm.uv1_scale = Vector3.ONE * 100.0
	ground.material_override = gm
	add_child(ground)
	for nm: String in ["sheet_a", "sheet_b", "sheet_night"]:
		if not only.is_empty() and nm not in only:
			continue
		_light(nm == "sheet_night")
		if nm != "sheet_night":
			_sun_to(Vector3(-38, 35, 0))
		var all := Node3D.new()
		add_child(all)
		var ids: Array = _ids()
		var from: int = 0 if nm != "sheet_b" else 7
		for k: int in 7:
			var mi := MeshInstance3D.new()
			mi.mesh = load(SHAPES + "snow_%s.res" % ids[from + k])
			mi.set_surface_override_material(0, Look.snow())
			mi.set_surface_override_material(1, Bits.material())
			mi.position = Vector3((k % 4 - 1.5) * 2.1 + (1.0 if k >= 4 else 0.0), 0, -0.2 if k < 4 else -2.6)
			mi.rotation.y = PI + 0.35 * (1 if k % 2 == 0 else -1)
			all.add_child(mi)
		_cam.look_at_from_position(Vector3(0, 2.3, 5.2), Vector3(0, 0.6, -1.0))
		await _shoot(out, nm)
		all.free()
	await _in_place(out, only)
	get_tree().quit()


## The pieces themselves on Rime's real ground, from Lumi's own camera.
func _in_place(out: String, only: PackedStringArray) -> void:
	for c: Node in get_children():
		if c is MeshInstance3D:
			c.free()
	var grid: SphereGrid = SphereGrid.for_freq(205)
	_terrain = SphereTerrain.new(grid, 4471)
	var cells := SphereCells.new(grid.cell_count())
	cells.state.fill(1)
	var hub: Vector3 = Vector3(0.2, 1.0, 0.3).normalized()
	var world := StageWorld.new()
	add_child(world)
	world.interactables = Interactables.new()
	world.add_child(world.interactables)
	var look := PatchModel.new()
	world.patch = look
	world.add_child(look)
	var at: Vector3 = _terrain.ground(hub)
	look.global_transform = Transform3D(SphereGrid.frame(hub), at)
	_ground(hub)
	var ctx: Dictionary = {"planet": "rime", "grid": grid, "terrain": _terrain, "cells": cells, "hubs": [hub], "keep_out": null}
	var up: Vector3 = hub
	var fwd: Vector3 = -look.global_basis.z
	for night: bool in [false, true]:
		_light(night)
		if not night:
			for n: Node in _air.get_children():
				if n is DirectionalLight3D:
					(n as DirectionalLight3D).global_basis = Basis.looking_at((-up * 0.7 + fwd * 0.5 + fwd.cross(up) * 0.5).normalized(), up)
		var tag: String = "_night" if night else "_day"
		_cam.look_at_from_position(at - fwd * 5.4 + up * 2.6, at + fwd * 2.0 + up * 0.9, up)
		for id: String in ["snow_bots", "iced_bot"]:
			if not only.is_empty() and id not in only:
				continue
			var piece: Node3D = (load("res://planet/planets/rime/fun/%s.gd" % id) as GDScript).new()
			piece.call("setup", id, ctx, null)
			world.add_child(piece)
			piece.set_process(false)
			piece.call("open_in", world, {})
			piece.call("dev_show")
			for k: int in 4:
				piece.call("_tend")
			piece.set_process(true)
			piece.set("_wait", 1.0e9)
			await _shoot(out, id + tag)
			if id == "iced_bot":
				_cam.look_at_from_position(at + fwd * 1.2 + up * 1.3 - fwd.cross(up) * 0.6, at + fwd * 3.6 + fwd.cross(up) * 0.7 + up * 0.6, up)
				await _shoot(out, id + tag + "_near")
				piece.call("_thaw")
				for k: int in 4:
					await _shoot(out, "%s%s_thaw%d" % [id, tag, k], [0.5, 0.35, 0.5, 1.2][k])
			else:
				for i: int in 2:
					for k: int in 3:
						piece.call("_use", i)
				_cam.look_at_from_position(at + fwd * 0.8 + up * 1.5, at + fwd * 4.5 + up * 0.7, up)
				await _shoot(out, id + tag + "_dressed", 0.8)
			piece.free()


func _sun_to(deg: Vector3) -> void:
	for n: Node in _air.get_children():
		if n is DirectionalLight3D:
			(n as DirectionalLight3D).rotation_degrees = deg


func _ids() -> Array:
	return ["pan", "upside", "juno", "backwards", "tall", "melted", "three", "arms", "tiny", "heads", "bale", "lean", "big", "half"]


func _shoot(out: String, nm: String, wait: float = 0.5) -> void:
	await get_tree().create_timer(wait).timeout
	for k: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, nm])
	print("[stage] %s" % nm)
