extends RefCounted
## The test player on a parcel between worlds (story/world_parcels.gd), started by tools/whole_game.gd:
##   XDG_DATA_HOME=/tmp/run godot --headless --path . -- --orbit --no-intro --save-dir=whole --whole-game=parcel --parcels
##     [--parcel=ochre_trees]        which one (the first)
##     [--parcel-shots=/abs/dir]     pictures, in a rendered run
##     [--parcel-anew]               new places for the pieces to choose from, and he is asked again after three "Not now"
## The save must have opened the way on from the parcel's planet; a save in the middle goes on from there.
## The question, the flight to the old world, the pieces and the flight back are the same for all. What there
## is to do on the new planet is played by tools/parcels/<id>.gd: static func play(so, d) -> SliceOrbit
## (null: it failed), which also checks what stays after the last quit and Continue.

const Whole := preload("res://tools/whole_game.gd")
const PLAY: String = "res://tools/parcels/%s.gd"


static func run(so: SliceOrbit) -> void:
	var tree: SceneTree = so.w.get_tree()
	var id: String = DevHooks.get_s("parcel", str(WorldParcels.all()[0]["id"]))
	var found: Array = WorldParcels.all().filter(func(e: Dictionary) -> bool: return str(e["id"]) == id)
	WalkPlanets._check(not found.is_empty(), "a parcel called %s" % id)
	if found.is_empty():
		return
	var d: Dictionary = found[0]
	var to: int = Homeward.planet_index(str(d["to"]))
	if DevHooks.has("parcel-anew"):
		WorldParcels.state(id).erase("spots")
		WorldParcels.state(id).erase("no")  # "Not now" three times: nobody asks again
	if WorldParcels.at(d) == "":
		so = await _asked(so, d)
	if so != null and WorldParcels.at(d) == "go":
		so = await _choose(so, d)
	if so == null or stuck():
		return
	if Homeward.current_planet() != to:
		so = await go_to(so, to)
		if so == null:
			return
	await WalkPlanets._wait(tree, 1.5)
	if so.sites.purpose.site != int(d["base"]):
		var ob: Objectives = so.w.get("objectives")
		WalkPlanets._check(ob.flight_destination(ob.current()) == HubPlan.hub_name(str(d["to"]), int(d["base"])), "the rocket's list opens on %s" % ob.flight_destination(ob.current()))
		WalkPlanets._check(await so.sites.hop_to(int(d["base"])), "the flight to %s" % HubPlan.hub_name(str(d["to"]), int(d["base"])))
	so = await (load(PLAY % id) as GDScript).call("play", so, d)
	if so != null:
		WalkPlanets._check(WorldParcels.at(d) == "done" and WorldParcels.due().is_empty(), "it is done and nobody asks again")
		Whole._say("end", so)


static func _asked(so: SliceOrbit, d: Dictionary) -> SliceOrbit:
	var tree: SceneTree = so.w.get_tree()
	var to: int = Homeward.planet_index(str(d["to"]))
	var from: int = Homeward.planet_index(str(d["from"]))
	if Homeward.current_planet() != to:
		so = await go_to(so, to)
		if so == null:
			return null
	WorldParcels.here._landed = WorldParcels.SETTLE_S  # the player's time to look round is not waited out here
	for i: int in 180:
		if WorldParcels.here._asking:
			break
		await WalkPlanets._wait(tree, 0.5)
	WalkPlanets._check(WorldParcels.here._asking, "in a quiet moment Lumi is asked")
	await shot(tree, "1_ask")
	var yes: Button = WalkPlanets._find_button(tree.root, WalkPlanets.tr_(str(d["yes"])))
	WalkPlanets._check(yes != null, "with a button to go")
	if yes == null:
		return null
	await WalkPlanets._click(tree, yes)
	await WalkPlanets._wait(tree, 1.5)
	WalkPlanets._check(card(so) == "parcel_fly", "the card sends him to %s: %s" % [Homeward.planet_name(from), card(so)])
	return await go_to(so, from)


## The pieces, with quit and Continue before the last one.
static func _choose(so: SliceOrbit, d: Dictionary) -> SliceOrbit:
	var tree: SceneTree = so.w.get_tree()
	var from: int = Homeward.planet_index(str(d["from"]))
	if Homeward.current_planet() != from:
		so = await go_to(so, from)
		if so == null:
			return null
	for k: int in range(WorldParcels.taken(d).size(), int(d["picks"])):
		if k == int(d["picks"]) - 1:
			so = await Whole._again(so)
			if so == null:
				return null
			WalkPlanets._check(WorldParcels.taken(d).size() == k, "%d are still in their boxes after Continue" % k)
		await until_target(tree)
		var w: ParcelWork = WorldParcels.here.work(d)
		if k == 0:
			await picture(so, "2_packing", w._box.global_transform * Vector3(-5.0, 2.6, -6.5), w._box.global_transform * Vector3(0.0, 0.8, 1.0))
			for t: int in w._offers.size():
				if w._offers[t] != null:
					var x: Transform3D = w._offers[t].global_transform.orthonormalized()
					await picture(so, "2_offer_%d" % t, x * Vector3(3.5, 2.2, 5.0), x.origin + x.basis.y * 0.8)
		await press_there(so)
		if w._held < 0:  # a parcel may have him look at a piece first
			await WalkPlanets._wait(tree, 1.5)
			await shot(tree, "2_first_press_%d" % k)
			await press_there(so)
		WalkPlanets._check(w._held >= 0, "piece %d is in his arms" % (k + 1))
		var own: GDScript = load(PLAY % str(d["id"])) as GDScript
		if own.has_method("held"):  # what this parcel does with a piece in his arms
			await own.call("held", so, d)
		await shot(tree, "3_carried_%d" % k)
		if stuck():
			return null
		await WalkPlanets._wait(tree, 0.6)
		await press_there(so)
		WalkPlanets._check(WorldParcels.taken(d).size() == k + 1, "piece %d is in its box" % (k + 1))
		await shot(tree, "4_boxes_%d" % k)
		if stuck():
			return null
		await WalkPlanets._wait(tree, 0.6)
	WalkPlanets._check(WorldParcels.at(d) == "back" and card(so) == "parcel_fly", "the card sends him back: %s" % card(so))
	return so


## Until the closing scene is over.
static func until_done(tree: SceneTree, d: Dictionary) -> void:
	for i: int in 160:
		if WorldParcels.at(d) == "done" and not WorldParcels.here.work(d).busy:
			break
		await WalkPlanets._wait(tree, 0.5)
	WalkPlanets._check(WorldParcels.at(d) == "done" and not WorldParcels.here.work(d).busy, "the closing scene is over")


static func go_to(so: SliceOrbit, to: int) -> SliceOrbit:
	var tree: SceneTree = so.w.get_tree()
	if not await WalkPlanets._choose_flight(so, to):
		return null
	var there: SliceOrbit = await WalkPlanets._next_world(tree, Homeward.planet_name(to))
	if there != null:
		await WalkPlanets._close_docs(there)
	return there


static func card(so: SliceOrbit) -> String:
	return str((so.w.get("objectives") as Objectives).current().get("id", ""))


static func until_target(tree: SceneTree) -> void:
	for i: int in 120:
		if is_instance_valid(WorldParcels.here) and WorldParcels.here.work(WorldParcels.here.def) != null and WorldParcels.here.target() is Vector3:
			return
		await WalkPlanets._wait(tree, 0.5)


## Lumi stands before what the card's marker shows, and E is pressed.
static func press_there(so: SliceOrbit) -> void:
	if await walk_there(so):
		await WalkPlanets._tap(so.w.get_tree(), "interact")
		await WalkPlanets._wait(so.w.get_tree(), 0.4)


## Lumi stands before what the card's marker shows and nothing holds him.
static func walk_there(so: SliceOrbit) -> bool:
	var tree: SceneTree = so.w.get_tree()
	var spot: Variant = WorldParcels.here.target()
	WalkPlanets._check(spot is Vector3, "the marker shows where")
	if not spot is Vector3:
		return false
	var at: Vector3 = spot
	var lumi: Patch = so.w.get("patch")
	var side: Vector3 = (lumi.global_position - at).slide(at.normalized()).normalized()
	if side.length() < 0.5:
		side = SphereGrid.frame(at.normalized()).x
	for i: int in 40:  # a letter that comes a while after the landing is closed first
		WalkPlanets._stand(so, lumi, so.globe.terrain.ground((at + side * 1.6).normalized()), at)
		await WalkPlanets._wait(tree, 1.0)
		if lumi.input.enabled and WorldParcels.here._quiet():
			break
		if bool(so.w.call("any_modal_open")) or StoryScene.busy(so.w):  # or a film of Verdance's own story
			await WalkPlanets._tap(tree, "ui_cancel")
	return true


## What follows a failure here would only repeat it.
static func stuck() -> bool:
	return not WalkPlanets._fails.is_empty()


## A picture from a place of its own, by day.
static func picture(so: SliceOrbit, what: String, from: Vector3, at: Vector3) -> void:
	if DevHooks.get_s("parcel-shots", "") == "":
		return
	var tree: SceneTree = so.w.get_tree()
	var sky: SkyDirector = so.w.get("sky_director") as SkyDirector
	var cam := Camera3D.new()
	so.w.add_child(cam)
	cam.far = 5000.0
	cam.look_at_from_position(from, at, at.normalized())
	var before: Camera3D = tree.root.get_camera_3d()
	cam.current = true
	if sky != null:
		sky.time_of_day = 0.42
		sky.spin = sky.phase_for(0.42, at)
		sky.frozen = true
	await WalkPlanets._wait(tree, 1.0)
	await shot(tree, what)
	if sky != null:
		sky.frozen = false
	before.current = true
	cam.queue_free()


static func shot(tree: SceneTree, what: String) -> void:
	var dir: String = DevHooks.get_s("parcel-shots", "")
	if dir == "":
		return
	await RenderingServer.frame_post_draw
	tree.root.get_texture().get_image().save_png("%s/%s.png" % [dir, what])
