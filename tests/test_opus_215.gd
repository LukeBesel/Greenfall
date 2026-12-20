extends GutTest
## O215: focus and control hand-back when an arrival flight is skipped, and the input that follows
## at once. Fixture-level (the HubHop.arrive_with component, as tests/test_orbit_handoff.gd); the
## real-game reproduction of the defect pinned below is tools/opus/o215/arrive_probe.gd.
##
## Pass on base 6762a034. The two `defect pin` tests assert today's behaviour; they are meant to
## flip (and be inverted) if Codex accepts the hand-back change described in docs/opus/O215.md.

var _profile: Dictionary
var _motion: bool
var _defaults: Dictionary


func before_each() -> void:
	_profile = CradleMode.profile
	CradleMode.profile = CradleMode.default_profile()
	Homeward.state()["drive"] = 5
	_motion = Settings.reduced_motion
	Settings.reduced_motion = false
	_defaults = HubPlan._data
	HubPlan._data = {"_default": {"hub_defaults": {"hop": {"spool_s": 0.0, "leg_s": 1.0, "land_s": 0.4, "fade_s": 0.3}}}}


func after_each() -> void:
	HubPlan._data = _defaults
	CradleMode.profile = _profile
	Settings.reduced_motion = _motion
	for a: String in ["interact", "jump", "ui_accept", "move_forward"]:
		Input.action_release(a)


## One skipped arrival. `skip_actions` are pressed together on the first frame the skip is live
## (pad A is interact + jump + ui_accept). Returns what the hand-back looked like.
func _skipped_arrival(skip_actions: Array) -> Dictionary:
	var hop: HubHop = add_child_autofree(HubHop.new())
	var cam: SphereCam = add_child_autofree(SphereCam.new())
	var lumi: Patch = add_child_autofree(Patch.new())
	lumi.set_physics_process(false)
	lumi.input = SphereInput.new()
	lumi.enable_sphere(cam.surface, cam)
	var grid := SphereGrid.new()
	grid.radius_m = cam.surface.radius
	var terrain := SphereTerrain.new(grid)
	terrain.macro_amp = 0.0
	terrain.detail_amp = 0.0
	var sm: SiteManager = add_child_autofree(SiteManager.new())
	sm.set_process(false)
	sm.planet_id = "ochre"
	var yard: SitePrefab = add_child_autofree(SitePrefab.new())
	var up := Vector3(0.38, 0.44, -0.81).normalized()
	yard.global_transform = Transform3D(SphereGrid.frame(up), terrain.ground(up))
	yard.is_built = true
	sm.prefabs.append(yard)
	sm.sites.append({"transform": yard.global_transform})
	var out := {}
	var watch := func() -> void:
		if hop._skip_hint and hop._skip_in <= 0.0 and not out.has("pressed_at"):
			out.pressed_at = hop.progress
			for a: String in skip_actions:
				Input.action_press(a)
	get_tree().process_frame.connect(watch)
	hop.hopped.connect(func(_i: int) -> void:
		out.veil_at_control = hop._veil.color.a if is_instance_valid(hop._veil) else 0.0
		out.lumi_live = lumi.can_process() and cam.target == lumi
		out.fresh = (lumi.input as SphereInput)._fresh(), CONNECT_ONE_SHOT)
	var landed: bool = await hop.arrive_with(sm, lumi, cam, terrain, 0)
	get_tree().process_frame.disconnect(watch)
	out.landed = landed
	out.skipped = hop._skipped
	out.hop = hop
	out.lumi = lumi
	out.hint_gone = hop._skip_hint == null
	return out


func _assert_skip_press_consumed(actions: Array, label: String) -> void:
	var r := await _skipped_arrival(actions)
	assert_true(r.landed and r.skipped, "%s skips the approach" % label)
	assert_true(r.lumi_live, "%s: Lumi and the chase camera are back at touchdown" % label)
	assert_true(r.hint_gone, "%s: the skip prompt is gone" % label)
	assert_false(r.fresh, "%s: the touchdown tick reads no new press" % label)
	var controls := (r.lumi as Patch).input as SphereInput
	controls.update(1.0 / 60.0)
	assert_false(controls.interact_pressed(), "%s: the skip press does not also interact" % label)
	assert_false(controls.jump_pressed(), "%s: the skip press does not also hop" % label)
	assert_null(get_viewport().gui_get_focus_owner(), "%s: no control holds GUI focus after the flight" % label)
	assert_eq(Engine.time_scale, 1.0)
	assert_false(get_tree().paused)


func test_keyboard_e_skip_is_consumed_by_the_flight() -> void:
	await _assert_skip_press_consumed(["interact"], "E")


func test_space_skip_is_consumed_by_the_flight() -> void:
	await _assert_skip_press_consumed(["jump", "ui_accept"], "Space")


func test_enter_skip_is_consumed_by_the_flight() -> void:
	await _assert_skip_press_consumed(["ui_accept"], "Enter")


func test_pad_a_skip_is_consumed_by_the_flight() -> void:
	await _assert_skip_press_consumed(["interact", "jump", "ui_accept"], "pad A")


## Defect pin (O215-1): a skipped flight hands control back with the screen still fully veiled
## (story/intro.gd waits for a three-quarter reveal before _give_control).
func test_defect_pin_skipped_arrival_returns_control_under_full_cover() -> void:
	var r := await _skipped_arrival(["interact"])
	assert_true(r.skipped)
	assert_true(r.lumi_live)
	assert_almost_eq(float(r.veil_at_control), 1.0, 0.001, "control is live while the veil is opaque")


## Defect pin (O215-2): the swallow covers two physics ticks. A second, distinct A (or E) three
## ticks after a skipped touchdown is a live interact while the veil is still mostly opaque; next
## to the parked ship that opens the rocket list (real game: tools/opus/o215, mash_pad_a_*).
func test_defect_pin_a_mashed_press_after_the_skip_interacts_under_the_veil() -> void:
	var r := await _skipped_arrival(["interact", "jump", "ui_accept"])
	var hop: HubHop = r.hop
	var controls := (r.lumi as Patch).input as SphereInput
	for a: String in ["interact", "jump", "ui_accept"]:
		Input.action_release(a)
	for i: int in 3:
		await get_tree().physics_frame
	Input.action_press("interact")
	await get_tree().physics_frame
	controls.update(1.0 / 60.0)
	var veil: float = hop._veil.color.a if is_instance_valid(hop._veil) else 0.0
	assert_true(controls.interact_pressed(), "the mashed press is a live interact")
	assert_gt(veil, 0.5, "while the arrival is still mostly hidden")
