extends Node3D
## One real far base on flat ground, with as much of the game round it as a wake asks for
## (planet/sites/wake/): the site manager's lists, a HubPurpose that wakes it, Lumi's place and a camera.
## Freeing it is a quit: build another on the same GameState.orbit and it is the save loaded again.
## Use: var s := Stage.new(); add_child(s); await s.setup("rime", 3); s.purpose.wake(3, true); await s.play().

const SPOTS := preload("res://planet/sites/wake/wake_spots.gd")
const FAST: float = 5.0  # a moment of 15 seconds in 3


class World extends Node3D:
	var patch: Node3D
	var field: SphereField
	var screen: bool = false  # a map or a menu is open

	func any_screen_open() -> bool:
		return screen


## The real one's wake() and landmark(), without its cards, its marks and the rocket.
class Purpose extends HubPurpose:
	func _ready() -> void:
		HubPlan.active_planet = planet
		moment = WakeMoment.attach(self)

	func _process(_delta: float) -> void:
		pass

	func _refresh() -> void:
		pass


var world: World
var sm: SiteManager
var purpose: Purpose
var hub: int = 0
var eye: Camera3D
var _loose: Array[Node] = []


func setup(planet: String, p_hub: int, level: int = 1) -> void:
	hub = p_hub
	var grid := SphereGrid.for_freq(2)
	grid.radius_m = float(PlanetEnvs.globe(planet)["radius_m"])
	var terrain := SphereTerrain.new(grid)
	terrain.set_noise(0.0, 1.0, 0.0, 1.0)
	world = World.new()
	add_child(world)
	world.field = SphereField.new(grid, terrain, SphereCells.new(grid.cell_count()))
	var up := Vector3(0.3, 0.8, 0.2).normalized()
	var xf := Transform3D(SphereGrid.frame(up), up * terrain.R)
	sm = SiteManager.new()
	_loose.append(sm)
	sm.planet_id = planet
	for e: Dictionary in HubPlan.entries(planet):
		while sm.sites.size() <= int(e["site"]):
			sm.sites.append({"transform": xf, "cell": 0, "cells": []})
	sm.prefabs.resize(sm.sites.size())
	sm.built.resize(sm.sites.size())
	sm.levels.resize(sm.sites.size())
	sm.levels.fill(level)
	world.patch = Node3D.new()
	world.add_child(world.patch)
	world.patch.global_position = sm.pad_xf(hub).origin
	eye = Camera3D.new()
	world.add_child(eye)
	eye.global_transform = sm.pad_xf(hub).translated_local(Vector3(0, 3, 8))
	eye.current = true
	var so := SliceOrbit.new()
	so.w = world
	var sites := OrbitSites.new()
	sites.hop = HubHop.new()
	_loose.append_array([sites.hop, sites, so])
	purpose = Purpose.new()
	purpose.sm = sm
	purpose.so = so
	purpose.sites = sites
	purpose.planet = planet
	purpose.site = hub
	add_child(purpose)
	await raise(level)


## Builds the base as SiteManager.build_hub does.
func raise(level: int) -> SitePrefab:
	var root := Node3D.new()
	add_child(root)
	var p := PlanetEnvs.build_site(root, {"planet": sm.planet_id, "hub_index": hub, "transform": sm.sites[hub]["transform"],
		"seed": 4471, "name": str(HubPlan.entry(sm.planet_id, hub).get("name", ""))}, level, 0.0)
	sm.prefabs[hub] = p
	if not p.is_built:
		await p.rebuilt
	sm.site_built.emit(hub, p)
	return p


## A few robots standing round the landmark.
func add_crew(types: Array[String]) -> Array[SphereBot]:
	var where: Dictionary = purpose.landmark(hub)
	var surface := SphereSurface.new(world.field.terrain.R)
	surface.height_fn = world.field.terrain.height
	var crews := OrbitCrews.new()
	crews.crew = SphereCrew.new()
	_loose.append_array([crews.crew, crews])
	purpose.so.crews = crews
	var out: Array[SphereBot] = []
	for i: int in types.size():
		var b := SphereBot.new()
		b.name = "Bot%d" % i
		world.add_child(b)
		var side: Vector3 = (where["up"] as Vector3).cross(Vector3.RIGHT).normalized().rotated(where["up"], 1.1 * i)
		b.setup(surface, (where["pos"] as Vector3) + side * 14.0)
		b.add_visual(types[i])
		crews.crew._near_list.append({"bot": b, "mode": "work", "type": types[i], "name": "Unit %d" % i})
		out.append(b)
	return out


## Until the acts may begin (WakeMoment.BODIES_IN): the view is on its way then.
func starts() -> void:
	for k: int in WakeMoment.BODIES_IN + 3:
		await get_tree().physics_frame
	await get_tree().process_frame
	await get_tree().process_frame


## Waits until the moment is over, or until it has run `until` seconds. Returns how long that was, in its own time.
func play(until: float = 60.0) -> float:
	var m: WakeMoment = purpose.moment
	var secs: float = 0.0
	Engine.time_scale = FAST
	while m.playing() and secs < until:
		await get_tree().process_frame
		secs += get_process_delta_time()
	Engine.time_scale = 1.0
	return secs


## Frames enough for what stands from a wake to find its places.
func settle() -> void:
	for k: int in 20:
		await get_tree().physics_frame
	for k: int in 900:
		await get_tree().process_frame
		if not purpose.moment.find_children("*", "", true, false).any(func(n: Node) -> bool: return n.get_script() == SPOTS):
			break
	await get_tree().physics_frame
	await get_tree().physics_frame


## Where the drawn things of a wake stand now, in the order they were made.
func places() -> PackedVector3Array:
	var out := PackedVector3Array()
	for a: WakeAct in purpose.moment._stay.get(hub, []):
		for g: Node in a.find_children("*", "MeshInstance3D", true, false):
			if not g.is_queued_for_deletion():
				out.append((g as Node3D).global_position)
	return out


## What its wake left at the base: act name -> how many drawn things it has.
func left() -> Dictionary:
	var out: Dictionary = {}
	for a: WakeAct in purpose.moment._stay.get(hub, []):
		if is_instance_valid(a) and not a.is_queued_for_deletion():
			var name_: String = str(a.opts.get("do", ""))
			out[name_] = int(out.get(name_, 0)) + a.find_children("*", "GeometryInstance3D", true, false).size()
	out.sort()
	return out


func _exit_tree() -> void:  # after everything under it has left
	Engine.time_scale = 1.0
	for n: Node in _loose:
		n.free()
	_loose.clear()
