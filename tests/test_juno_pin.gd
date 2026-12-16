extends GutTest


func test_pin_tracks_one_block_without_changing_painted_orders() -> void:
	var prior := Waypoint.personal_point()
	Waypoint.set_personal(Vector3.ZERO)
	var cmd := SphereCommand.new()
	autofree(cmd)
	cmd.grid = SphereGrid.new()
	cmd.grid.generate(3)
	cmd.surface = SphereSurface.new(1000)
	cmd.crew = autofree(SphereCrew.new())
	cmd.crew.zones = {"clean": {10: true}}
	cmd._set_pin(14)
	assert_eq(cmd.pin_cell(), 14)
	cmd._set_pin(18)
	assert_eq(cmd.pin_cell(), 18)
	cmd.coverage = SphereCommand.SignalMask.new(cmd.grid)
	cmd.coverage.add_source(cmd.grid.centers[18], 1.0, 18)
	cmd._set_pin(14)
	assert_eq(cmd.pin_cell(), 18, "no remote overwrite beyond signal")
	cmd._set_pin(-1)
	assert_eq(cmd.pin_cell(), 18, "sky is not a waypoint")
	cmd.coverage = SphereCommand.SignalMask.new(cmd.grid)
	cmd.coverage.add_source(cmd.grid.centers[14], 1.0, 14)
	assert_false(cmd.in_signal(18))
	cmd._set_pin(18)
	assert_eq(cmd.pin_cell(), -1, "same block toggles off")
	assert_eq(cmd.crew.zones, {"clean": {10: true}})
	Waypoint.set_personal(prior)


func test_map_shortcuts_leave_dispatch_and_paint_available() -> void:
	var pin := SphereCommand.pin_binding(false)
	assert_not_null(pin)
	assert_false(Settings.same_event(pin, SphereCommand.dispatch_binding(false)))
	for action: String in ["scoop", "cube"]:
		assert_false(Settings.same_event(pin, SphereCommand.paint_binding(action)))
	var pad := SphereCommand.pin_binding(true)
	assert_not_null(pad)
	assert_false(Settings.same_event(pad, SphereCommand.dispatch_binding(true)))


func test_pet_flag_shortens_at_an_edge_or_beside_a_panel() -> void:
	var font := ThemeDB.fallback_font
	var at := Vector2(160,100)
	var view := Vector2(320,180)
	assert_eq(CommandOverlay.flag_label(font,"Pip","42 m",at,view,[]),"Pip  42 m")
	assert_eq(CommandOverlay.flag_label(font,"Pip","42 m",Vector2(12,100),view,[]),"42 m")
	var panels: Array[Rect2] = [Rect2(180,120,60,30)]
	assert_eq(CommandOverlay.flag_label(font,"Pip","42 m",at,view,panels),"42 m")
