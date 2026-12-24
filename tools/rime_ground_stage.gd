extends "res://tools/rime_tale_stage.gd"
## Dev: pictures and numbers of the warm vents and the singing ice (planet/planets/rime/fun/geysers.gd,
## ice_song.gd) on Rime's real globe, trash and all, but without the game round it. About a minute to stand up:
##   godot --headless --path . res://tools/rime_ground_stage.tscn -- --fresh --count       where they lie, and test flights
##   godot --path . --rendering-driver opengl3 --resolution 960x540 res://tools/rime_ground_stage.tscn -- \
##       --fresh --quality=1 --out=/abs/DIR [--only=name,name]
## Lumi is the real one, driven by a test input.

const FunVents := preload("res://planet/planets/rime/fun/geysers.gd")
const FunIce := preload("res://planet/planets/rime/fun/ice_song.gd")


class Orbit extends Node:
	var globe: OrbitPlanet
	var cam: Node


class GroundWorld extends Node3D:
	var patch: Patch
	var objectives: Objectives
	var interactables: Interactables
	var orbit: Orbit
	var field: SphereField
	var view: Node


var world_: GroundWorld
var land_: Node3D
var vents_: Node3D
var ice_: Node3D
var inp_: FeelProbe.FeelInput
var cam_: Camera3D
var globe_: OrbitPlanet


func _go() -> void:
	PlanetCfg.current = "rime"
	var spec: Dictionary = GlobeSpec.of("rime")
	world_ = GroundWorld.new()
	add_child(world_)
	globe_ = OrbitPlanet.new()
	world_.add_child(globe_)
	globe_.mix = PlanetCfg.block("rime", "mix")
	await globe_.build(int(spec["seed"]), spec)
	_terrain = globe_.terrain
	print("[stage] globe up after %d s, %d bases" % [Time.get_ticks_msec() / 1000, globe_.sites.size()])
	world_.field = globe_.field
	world_.view = globe_.junk_view
	world_.orbit = Orbit.new()
	world_.add_child(world_.orbit)
	world_.orbit.globe = globe_
	world_.interactables = Interactables.new()
	world_.add_child(world_.interactables)
	world_.objectives = Card.new()
	world_.add_child(world_.objectives)
	world_.objectives.chain.clear()
	inp_ = FeelProbe.FeelInput.new()
	inp_.world_space = true
	world_.patch = Patch.new()
	world_.patch.input = inp_
	world_.patch.enable_sphere(globe_.surface, null)
	world_.add_child(world_.patch)
	world_.patch.world = world_
	var hubs: Array[Vector3] = []
	for s: Dictionary in globe_.sites:
		hubs.append((s["dir"] as Vector3).normalized())
	world_.patch.place_on_sphere(hubs[0] * _terrain.R, SphereMath.any_perpendicular(hubs[0]))
	var ctx: Dictionary = {"planet": "rime", "grid": globe_.grid, "terrain": _terrain, "cells": globe_.cells, "hubs": hubs, "seed": globe_.seed_value, "keep_out": globe_.outskirts_keep_out(), "focus": world_.patch}
	land_ = Outskirts.build(world_, ctx)
	globe_.field.pile_block = Callable(land_, "is_track_cell")
	globe_.field.before_lay = Callable(land_, "ensure_decided")
	land_.call("_plan_all")
	var fun := Node3D.new()
	world_.add_child(fun)
	vents_ = FunVents.new()
	vents_.call("setup", "geysers", ctx, land_)
	fun.add_child(vents_)
	ice_ = FunIce.new()
	ice_.call("setup", "ice_song", ctx, land_)
	fun.add_child(ice_)
	for p: Node3D in [vents_, ice_]:
		p.call("open_in", world_)
		var t0: int = Time.get_ticks_usec()
		p.call("place_all")
		print("[stage] %s placed in %.1f ms" % [p.name, (Time.get_ticks_usec() - t0) / 1000.0])
	globe_.track("lumi", world_.patch)
	if DevHooks.has("count"):
		await _numbers()
		get_tree().quit()
		return
	cam_ = Camera3D.new()
	cam_.far = 3000.0
	cam_.fov = 58.0
	add_child(cam_)
	cam_.make_current()
	await _shots()
	get_tree().quit()


func _numbers() -> void:
	var lens: Array = []
	for e: Dictionary in land_.get("_edges"):
		lens.append(int(e["len"]))
	print("[stage] runs (m): %s" % str(lens))
	var vents: Array = vents_.get("vents")
	var rows: Dictionary = {}
	for v: Dictionary in vents:
		rows[v["row"]] = int(rows.get(v["row"], 0)) + 1
	print("[stage] %d vents in %d rows %s, %d poor, %d with toys" % [vents.size(), rows.size(), str(rows.values()), vents.filter(func(v: Dictionary) -> bool: return v["poor"]).size(), vents.filter(func(v: Dictionary) -> bool: return v["toys"]).size()])
	print("[stage] %d rows of plates" % (ice_.get("rows") as Array).size())
	var bad: Dictionary = {}
	var lie: Array = []  # the drawn ground (its collision mesh) over the terrain's own height, cm, at the vents and 1.5 m round them
	var far: Array = []
	var highs: Array = []
	for k: int in range(0, vents.size(), maxi(1, int(DevHooks.get_f("every", 3.0)))):
		var v: Dictionary = vents[k]
		if v["poor"]:
			continue
		var at: Vector3 = _terrain.ground(v["dir"])
		var way: Vector3 = SphereGrid.frame(v["dir"]).x.rotated(v["dir"], k * 1.7)
		await _stand(at - way * 3.0, way)
		for j: int in 4:
			var q: Vector3 = _terrain.ground(at + (way.rotated(v["dir"], j * TAU / 3.0) * 1.5 if j > 0 else Vector3.ZERO))
			var ray := PhysicsRayQueryParameters3D.create(q * (1.0 + 2.0 / _terrain.R), q * (1.0 - 2.0 / _terrain.R), 1, [world_.patch.get_rid()])
			var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
			lie.append(int(_terrain.altitude(hit["position"]) * 100.0) if not hit.is_empty() else -999)
		var from: Vector3 = world_.patch.global_position
		inp_.stick = way
		var peak: float = 0.0
		var ended: String = "never lifted"
		var air: float = 0.0
		for i: int in 900:
			await get_tree().physics_frame
			var ride: Dictionary = vents_.get("ride")
			if not ride.is_empty():
				ended = ""
				air += get_physics_process_delta_time()
				peak = maxf(peak, _terrain.altitude(world_.patch.global_position))
				inp_.stick = Vector3.ZERO
			elif ended == "":
				break
		inp_.stick = Vector3.ZERO
		var to: Vector3 = world_.patch.global_position
		far.append(snappedf(to.distance_to(at), 0.1))
		highs.append(snappedf(peak, 0.1))
		if ended == "" and not world_.patch.sphere_motor.grounded:
			ended = "in the air after"
		if ended == "" and _terrain.altitude(to) > 0.7:
			ended = "stands %.1f m up" % _terrain.altitude(to)
		if ended == "" and globe_.cells.state[globe_.grid.cell_at(to)] == 5:
			ended = "in water"
		if ended == "" and absf(peak - float(v["up"])) > 0.6:
			ended = "rose %.1f of %.1f in %.1f s" % [peak, v["up"], air]
		if ended != "":
			bad[k] = "%s (from %.1f m, now %.1f m)" % [ended, from.distance_to(at), to.distance_to(at)]
	print("[stage] ground (cm): %s" % str(lie))
	print("[stage] flights: far %s\n[stage] high %s\n[stage] bad: %s" % [str(far), str(highs), str(bad)])


## Lumi at a place, the ground, the trash and the pieces standing round him.
func _stand(at: Vector3, way: Vector3) -> void:
	inp_.stick = Vector3.ZERO
	get_viewport().disable_3d = true  # (nothing is drawn while it stands up: a picture takes a second here)
	world_.patch.place_on_sphere(_terrain.ground(at), way)
	for i: int in 400:
		await get_tree().process_frame
		if i > 90 and bool(land_.call("is_settled")):
			break


func _look(back: float, high: float, ahead: float = 3.0, side: float = 0.0) -> void:
	var p: Patch = world_.patch
	var u: Vector3 = p.global_position.normalized()
	var g: Vector3 = p.global_position
	var f: Vector3 = p.forward()
	cam_.look_at_from_position(g - f * back + u * high + f.cross(u) * side, g + f * ahead + u * 0.9, u)


func _snap(shot: String) -> void:
	get_viewport().disable_3d = false
	for k: int in 2:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [DevHooks.get_s("out", "/tmp"), shot])
	print("[stage] %s" % shot)


func _wants(shot: String) -> bool:
	var only: PackedStringArray = DevHooks.get_s("only", "").split(",", false)
	return only.is_empty() or shot in only


func _shots() -> void:
	var vents: Array = vents_.get("vents")
	var row: Array = vents.filter(func(v: Dictionary) -> bool: return int(v["row"]) == int(DevHooks.get_f("row", 0.0)))
	var a: Vector3 = _terrain.ground(row[0]["dir"])
	var way: Vector3 = (_terrain.ground(row[1]["dir"]) - a).normalized()
	var plates: Array = (ice_.get("rows") as Array)[int(DevHooks.get_f("plates", 0.0))]["plates"]
	var pa: Vector3 = (plates[0][0] as Transform3D).origin
	var pway: Vector3 = ((plates[plates.size() - 1][0] as Transform3D).origin - pa).normalized()
	for night: bool in [false, true]:
		var tag: String = "night" if night else "day"
		_light(night)
		if _wants("vents_" + tag):
			await _stand(a - way * 3.6, way)
			await get_tree().create_timer(1.5).timeout
			_look(6.0, 2.7)
			await _snap("vents_" + tag)
		if _wants("vent_close_" + tag):
			await _stand(a - way * 2.0, way)
			await get_tree().create_timer(1.5).timeout
			_look(1.0, 1.9, 2.0, 1.4)
			await _snap("vent_close_" + tag)
		if _wants("lift_" + tag):
			await _stand(a - way * 0.2, way)
			vents_.call("throw_toy", vents.find(row[0]), "duck")
			for i: int in 600:
				await get_tree().physics_frame
				if float((vents_.get("ride") as Dictionary).get("t", 0.0)) > 0.62:
					break
			_look(7.0, 0.4, 0.0, 2.5)
			await _snap("lift_" + tag)
		if _wants("toys_" + tag):
			await _stand(a - way * 3.0, way)
			for kind: String in ["boot", "duck", "kettle"]:
				vents_.call("throw_toy", vents.find(row[0]), kind)
			await get_tree().create_timer(4.0).timeout
			_look(5.0, 2.6)
			await _snap("toys_" + tag)
			for n: int in (vents_.get("toys") as Dictionary).keys():
				print("[stage] %s at %.1f m" % [vents_.get("toys")[n]["kind"], (vents_.get("toys")[n]["node"] as Node3D).global_position.distance_to(world_.patch.global_position)])
				vents_.call("_drop_toy", n)
		if _wants("poor_" + tag):
			for v: Dictionary in vents:
				if v["poor"]:
					await _stand(_terrain.ground(v["dir"]) - way * 2.6, way)
					await get_tree().create_timer(1.5).timeout
					_look(4.0, 2.2)
					await _snap("poor_" + tag)
					break
		if _wants("plates_" + tag):
			await _stand(pa - pway * 1.5, pway)
			inp_.stick = pway
			for i: int in 900:
				await get_tree().physics_frame
				if world_.patch.global_position.distance_to(pa) > 6.4:
					break
			inp_.stick = Vector3.ZERO
			for i: int in 3:
				await get_tree().process_frame
			_look(5.0, 3.0, 2.0)
			await _snap("plates_" + tag)
		if _wants("ring_" + tag):
			await _stand((plates[2][0] as Transform3D).origin - pway * 0.5, pway)
			await get_tree().create_timer(0.6).timeout
			ice_.call("_ring", 2, (plates[2][0] as Transform3D).origin + pway * 0.2, 0.0)
			ice_.call("_fade_rings", 0.35)
			ice_.call("_ring", 3, (plates[3][0] as Transform3D).origin, 0.0)
			ice_.call("_fade_rings", 0.2)
			ice_.set_process(false)
			_look(3.6, 3.0, 2.0)
			await _snap("ring_" + tag)
			ice_.set_process(true)
		if _wants("icicles_" + tag) or _wants("icefall_" + tag):
			await _stand(pa, pway)
			await get_tree().create_timer(0.7).timeout
			var best := Transform3D()
			for key: Vector3i in ice_.get("_frames"):
				var at: Transform3D = ice_.get("_frames")[key]["at"]
				if best.origin == Vector3.ZERO or at.origin.distance_to(pa) < best.origin.distance_to(pa):
					best = at
			var z: Vector3 = best.basis.z.normalized()
			await _stand(best.origin - z * 3.4, z)
			_look(5.0, 2.3, 4.0)
			if _wants("icicles_" + tag):
				await _snap("icicles_" + tag)
			inp_.stick = z
			for i: int in 900:
				await get_tree().physics_frame
				if not (ice_.get("_falls") as Array).is_empty() and float((ice_.get("_falls") as Array)[0]["v"]) > 3.0:
					break
			_look(5.0, 2.3, 3.0)
			await _snap("icefall_" + tag)
			inp_.stick = Vector3.ZERO
