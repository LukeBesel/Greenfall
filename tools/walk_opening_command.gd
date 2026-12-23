extends RefCounted
## --walk-opening --walk-opening-full --walk-opening-command
## An earned Verdance copy at Stack Works with at least two cleaners
## and no painted zone. Use =hold to save a pending assignment, then =resume
## on that copy. The default run finishes the block and clears the paint.
## Only input events edit the order. The regular crew buys nothing here.

const Towns := preload("res://tools/walk_opening_garden.gd")


static func run() -> void:
	await Towns.run(6, _command, true)


static func _command(fleet: SphereFleet) -> void:
	var cmd := WalkOpening._w.get_node_or_null("SphereCommand") as SphereCommand
	var hub := Towns._local_cell
	var crew := fleet.crew
	# Continue mounts the world behind the loading screen. A player can only
	# point at the live map after the curtain releases mouse input.
	await WalkOpening._wait(func() -> bool: return not Loader.active and crew._t > 0.0, 12.0)
	WalkOpening._check(not Loader.active and crew._t > 0.0, "crew active and loading screen gone before Command")
	var cleaners := crew.hub_robots(hub).filter(func(u: Dictionary) -> bool: return u.role == "clean")
	WalkOpening._check(cmd != null and cleaners.size() >= 2 and fleet.here_hub() == hub,
		"at least two earned local cleaners at Stack Works")
	if not WalkOpening._fails.is_empty():
		return
	await WalkOpening._tap(JunoHub.ask("robots"))
	await WalkOpening._secs(0.9)
	WalkOpening._check(cmd.is_active() and cmd.view_hub() == hub and not WalkOpening._input_on(),
		"Command opens on the current base and parks Lumi")
	if not WalkOpening._fails.is_empty():
		return
	var initial := crew.zone_for("clean", hub)
	if DevHooks.get_s("walk-opening-command", "") == "resume":
		# Crew ticks are suspended during the loader fade. Capture the painted set
		# immediately above, then allow dispatch to run before testing the live unit.
		await WalkOpening._wait(func() -> bool: return int(crew.zone_crew("clean", hub).called) == 1, 5.0)
		print("[resume] tick=", crew._t, " pending=", crew._assign_dirty, " zone=", initial, " counts=", cmd.count_now(), " cleaners=", cleaners.size(), " dispatch=", crew.zone_crew("clean", hub))
		WalkOpening._check(initial.size() == 1 and cmd.count_now() == [1, cleaners.size()]
			and int(crew.zone_crew("clean", hub).called) == 1, "one cleaner and the painted cell survived Continue")
		await WalkOpening._tap_ui("ui_right")
		WalkOpening._check(crew.zone_count("clean", hub) == (0 if cleaners.size() == 2 else 2), "D-pad right adds one cleaner")
	else:
		WalkOpening._check(initial.is_empty(), "the viewed base has no prior work area")
		var screen := Vector2.ZERO
		var cell := -1
		for attempt: int in 11:
			cell = _visible_target(cmd, hub)
			if cell >= 0:
				screen = cmd.cam.camera.unproject_position(cmd.surface.ground(cmd.grid.centers[cell]))
				break
			await WalkOpening._tap("zoom_out")
			await WalkOpening._secs(0.2)
		WalkOpening._check(cell >= 0, "a dirty, unclaimed block is visible to the player")
		if not WalkOpening._fails.is_empty():
			return
		var distances := {}
		var soonest := INF
		for u: Dictionary in cleaners:
			var distance := crew.zone_dist_m(u, {cell: true})
			distances[u.name] = distance
			soonest = minf(distance, soonest)
		var vp := cmd.get_viewport()
		# A complete tap in one frame, then select one cleaner before dispatch.
		for down: bool in [true, false]:
			var click := InputEventMouseButton.new()
			click.position = screen
			click.global_position = screen
			click.button_index = MOUSE_BUTTON_LEFT
			click.pressed = down
			vp.push_input(click, true)
		WalkOpening._check(crew.zone_for("clean", hub).has(cell) and cmd.painted_now == 1,
			"a single click reached the same visible block %d" % cell)
		for k: int in cleaners.size() - 1:
			await WalkOpening._tap_ui("ui_left")
		WalkOpening._check(cmd.count_now() == [1, cleaners.size()], "the D-pad calls only one local cleaner")
		if not WalkOpening._fails.is_empty():
			return
		await WalkOpening._wait(func() -> bool: return int(crew.zone_crew("clean", hub).called) == 1, 2.0)
		var called := cleaners.filter(crew.is_called)
		WalkOpening._check(called.size() == 1 and float(distances[called[0].name]) <= soonest + 0.01,
			"the crew called the closest by route %s" % str(distances))
		if not WalkOpening._fails.is_empty():
			return
		var worker: Dictionary = called[0]
		var start := Towns._now()
		print("[command] %s called, mode=%s job=%d target=%d, owner=%s" % [worker.name,worker.mode,worker.job,cell,str(crew._claimed.get(cell,""))])
		await WalkOpening._wait(func() -> bool: return int(worker.job) == cell, 6.0)
		print("[command] %s now mode=%s job=%d target=%d, owner=%s reason=%s" % [worker.name,worker.mode,worker.job,cell,str(crew._claimed.get(cell,"")),worker.idle])
		WalkOpening._check(int(worker.job) == cell, "%s accepted the marked block" % worker.name)
		if DevHooks.get_s("walk-opening-command", "") != "hold":
			await WalkOpening._wait(func() -> bool: return int(worker.job) == cell and worker.mode == "work", 95.0)
			WalkOpening._check(int(worker.job) == cell and worker.mode == "work",
				"%s reached the marked block in %.1f s" % [worker.name, Towns._now() - start])
			await WalkOpening._wait(func() -> bool: return not crew.cells.is_dirty(cell), 95.0)
			WalkOpening._check(not crew.cells.is_dirty(cell), "crew cleaned it in %.1f s" % (Towns._now() - start))
			await WalkOpening._wait(func() -> bool: return crew.zone_for("clean", hub).is_empty(), 2.0)
			WalkOpening._check(crew.zone_for("clean", hub).is_empty(), "the finished work area cleared from Juno")
	await WalkOpening._tap_ui("ui_cancel")
	await WalkOpening._secs(0.6)
	WalkOpening._check(not cmd.is_active() and WalkOpening._input_on(), "B returns control to Lumi")


static func _visible_target(cmd: SphereCommand, hub: int) -> int:
	var rect := cmd.get_viewport().get_visible_rect().grow(-50.0)
	var cam := cmd.cam.camera
	var crew := cmd.crew
	for c: int in cmd.grid.cells_around(hub, 11):
		if not cmd.can_highlight(c) or crew._claimed.has(c):
			continue
		var point := cmd.surface.ground(cmd.grid.centers[c])
		var screen := cam.unproject_position(point)
		if not rect.has_point(screen) or screen.x < rect.size.x * 0.3 or cam.is_position_behind(point):
			continue
		if cmd._over_controls(screen) or (cmd.overlay and not cmd.overlay.worker_at(screen).is_empty()):
			continue
		if SphereCommand.pick_cell(cam, screen, cmd.surface, cmd.grid) != c:
			continue
		if crew.haul_land(hub, c).has(c):
			return c
	return -1
