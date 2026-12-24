extends "res://tools/rime_tale_stage.gd"
## Dev: pictures of Rime's two passing pieces (planet/planets/rime/fun/sky_ice.gd, lights.gd) in a bare
## world with real terrain, seconds a picture. Under xvfb on a server:
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/rime_sky_stage.tscn -- \
##       --fresh --quality=2 --out=/abs/DIR [--only=finds,ice_day,ice_night,fall,open,lights]

const SkyIce := preload("res://planet/planets/rime/fun/sky_ice.gd")
const Lights := preload("res://planet/planets/rime/fun/lights.gd")
const Finds := preload("res://planet/planets/rime/fun/sky_finds.gd")

var _world: StageWorld
var _ctx: Dictionary
var _land: Node3D
var _cam: Camera3D
var _out: String
var _f: Basis
var _at: Vector3


func _go() -> void:
	PlanetCfg.current = "rime"
	_out = DevHooks.get_s("out", "/tmp")
	var grid: SphereGrid = SphereGrid.for_freq(205)
	_terrain = SphereTerrain.new(grid, 4471)
	var cells := SphereCells.new(grid.cell_count())
	cells.junk.fill(0.0)
	cells.state.fill(1)
	cells.refresh_all()
	var hubs: Array[Vector3] = []
	for site: int in 16:
		hubs.append(Vector3.UP.rotated(Vector3.RIGHT, site * 1100.0 / _terrain.R))
	_world = StageWorld.new()
	add_child(_world)
	_world.interactables = Interactables.new()
	_world.add_child(_world.interactables)
	_world.objectives = Card.new()
	_world.add_child(_world.objectives)
	_world.patch = PatchModel.new()
	_world.add_child(_world.patch)
	var spot: Vector3 = hubs[0].rotated(Vector3.BACK, 330.0 / _terrain.R).normalized()
	_f = SphereGrid.frame(spot)
	_at = _terrain.ground(spot)
	_world.patch.global_transform = Transform3D(_f, _at)
	_ctx = {"planet": "rime", "grid": grid, "terrain": _terrain, "cells": cells, "hubs": hubs, "seed": 4471, "keep_out": null, "focus": _world.patch}
	_land = Outskirts.build(_world, _ctx)
	_land.call("_plan_all")
	_ground(spot)
	_cam = Camera3D.new()
	_cam.far = 3000.0
	_cam.fov = 58.0
	add_child(_cam)
	_cam.make_current()
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	for shot: String in ["finds", "ice_day", "ice_night", "fall", "open", "lights"]:
		if only.is_empty() or shot in only:
			await call("_shot_" + shot)
	get_tree().quit()


func _on(q: Vector3) -> Vector3:
	return _terrain.ground((_at + _f * Vector3(q.x, 0, q.z)).normalized()) + _f.y * q.y


## Lumi's own camera: six metres behind him, a little over his head.
func _behind(look: Vector3, back: float = 6.0, high: float = 2.4) -> void:
	var l: Vector3 = _world.patch.global_position
	var away: Vector3 = (look - l).slide(_f.y).normalized()
	_world.patch.global_basis = Basis.looking_at(away, _f.y)
	_cam.look_at_from_position(l - away * back + _f.y * high, look, _f.y)


func _snap(shot: String) -> void:
	for k: int in 3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [_out, shot])
	print("[stage] %s" % shot)


func _piece(script: GDScript, id: String) -> Node3D:
	var p: Node3D = script.new()
	p.call("setup", id, _ctx, _land)
	_world.add_child(p)
	p.set_process(false)
	p.call("open_in", _world, {})
	return p


func _shot_finds() -> void:
	_light(false)
	for half: int in 4:
		var made: Array[Node3D] = []
		for k: int in 3:
			var n: Node3D = Finds.build(Finds.KINDS[half * 3 + k])
			add_child(n)
			n.global_transform = Transform3D(_f.rotated(_f.y, 0.35), _on(Vector3(-1.9 + k * 1.9, 0, -4.0)))
			made.append(n)
		_world.patch.global_position = _on(Vector3(-3.3, 0, -3.6))
		_cam.look_at_from_position(_on(Vector3(0, 1.7, 0.6)), _on(Vector3(0, 0.95, -4.0)), _f.y)
		await _snap("finds_%d" % half)
		for n: Node3D in made:
			n.free()
	_world.patch.global_position = _at


func _lay(p: Node3D, kind: String, q: Vector3, yaw: float) -> int:
	var d: Vector3 = _on(q).normalized()
	var list: Array = p.get("state")["list"]
	list.append({"k": kind, "p": [d.x, d.y, d.z], "yaw": yaw, "hits": 0, "open": false})
	p.call("_put_up", list.size() - 1)
	return list.size() - 1


func _shot_ice_day() -> void:
	await _ices(false, ["bath", "vending", "gnome"])


func _shot_ice_night() -> void:
	await _ices(true, ["traffic", "door", "bath"])


func _ices(night: bool, kinds: Array) -> void:
	_light(night)
	for kind: String in kinds:
		var p: Node3D = _piece(SkyIce, "sky_ice")
		_lay(p, kind, Vector3(2.4, 0, -4.2), 0.35)
		_behind(_on(Vector3(1.3, 0.8, -4.6)))
		await get_tree().create_timer(2.0).timeout
		await _snap("ice_%s_%s" % ["night" if night else "day", kind])
		p.free()


func _shot_open() -> void:
	_light(false)
	var p: Node3D = _piece(SkyIce, "sky_ice")
	var i: int = _lay(p, "bath", Vector3(2.4, 0, -4.2), 0.35)
	_behind(_on(Vector3(1.3, 0.8, -4.6)))
	p.call("_strike", i)
	p.call("_strike", i)
	await _snap("open_0")
	p.set_process(true)
	p.set("_wait", 1.0e9)
	p.call("_strike", i)
	for t: float in [0.35, 1.2, 12.0]:
		while not (p.get("_opening") as Dictionary).is_empty() and float(p.get("_opening")["t"]) < t:
			await get_tree().process_frame
		await _snap("open_%.1f" % t)
	p.free()


func _shot_fall() -> void:
	for night: bool in [false, true]:
		_light(night)
		var p: Node3D = _piece(SkyIce, "sky_ice")
		var at: Vector3 = _on(Vector3(8.0, 0, -60.0))
		_behind(_on(Vector3(8.0, 5.0, -60.0)))
		p.call("_fall", at, "vending")
		var done: float = 0.0
		for t: float in [4.0, 8.0, 12.0, 14.4]:
			while done < t:
				p.call("_fall_step", 0.05)
				done += 0.05
			if t > 14.0:
				await get_tree().create_timer(0.5).timeout
			await _snap("fall_%s_%.0f" % ["night" if night else "day", t])
		p.free()


func _shot_lights() -> void:
	_light(true)
	var surface := SphereSurface.new(_terrain.R)
	var grid: SphereGrid = _ctx["grid"]
	surface.height_fn = _terrain.height
	surface.cell_fn = func(p: Vector3, _h: int) -> int: return grid.cell_at(p)
	surface.center_fn = func(c: int) -> Vector3: return grid.centers[c]
	var crew := SphereCrew.new()
	_world.add_child(crew)
	crew.setup(grid, _ctx["cells"], null, surface, SphereSwarm.new(surface))
	crew.hub_cell = grid.cell_at(_at.normalized())
	crew.depot_cell = crew.hub_cell
	crew.focus = _world.patch
	for q: Vector3 in [Vector3(-3.4, 0, -4.0), Vector3(2.8, 0, -5.0), Vector3(5.4, 0, -9.0), Vector3(-7.0, 0, -11.0)]:
		var u: Dictionary = crew.spawn("scoopie" if q.x < 0.0 else "haulbug", 1, grid.cell_at(_on(q).normalized()), -1, "", "", _on(q).normalized())
		(u["bot"] as SphereBot).heading = _f.x
	_behind(_on(Vector3(0.0, 9.0, -30.0)))
	var p: Node3D = _piece(Lights, "lights")
	p.call("start")
	p.set_process(true)
	Engine.time_scale = 4.0
	for t: float in [14.0, 30.0, 70.0]:
		while float(p.get("_t")) < t:
			await get_tree().process_frame
		_behind(_on(Vector3(0.0, 9.0, -30.0)))
		await _snap("lights_%.0f" % t)
		if t == 30.0:
			_cam.look_at_from_position(_on(Vector3(0.5, 1.6, 4.0)), _on(Vector3(0.0, 24.0, -30.0)), _f.y)
			await _snap("lights_up")
			_cam.look_at_from_position(_on(Vector3(0.5, 1.4, -9.0)), _on(Vector3(-1.5, 1.6, -2.0)), _f.y)
			await _snap("lights_faces")
	Engine.time_scale = 1.0
	p.free()
	crew.free()
