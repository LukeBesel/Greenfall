extends GutTest
## Juno's own pings (Auto-Scan) and what he keeps doing beside them.

const GuideLight := preload("res://systems/glim/glim_projection.gd")


## A cue that is always ready, so only the director's own rules decide.
class Talker extends "res://systems/glim/glim_guide.gd":
	func tick(_delta: float, _world: Node) -> String:
		return "This way."


class Mission extends Objectives:
	var spot: Variant

	func current() -> Dictionary:
		return {}

	func guide_target() -> Variant:
		return spot

	func guide_off() -> bool:
		return false

	var metal := -1

	func parts_metal() -> int:
		return metal


class Pilot extends Patch:
	func _ready() -> void:
		pass


class Yard extends Node3D:
	var objectives: Mission
	var field: SphereField
	var patch: Node3D
	var hud: CanvasLayer
	var orbit: SliceOrbit
	var menu := false
	var looks := 0

	func any_screen_open() -> bool:
		looks += 1
		return menu


var yard: Yard
var director: GlimDirector
var light: GuideLight
var _saved: Dictionary
var _hud: int
var _reduced: bool
var _radius: float


func before_each() -> void:
	_saved = GameState.to_dict()
	_hud = Settings.hud_mode
	_reduced = Settings.reduced_motion
	_radius = JunkCube.planet_radius
	GameState.new_game()
	Settings.hud_mode = Settings.HudMode.MINIMAL
	Settings.reduced_motion = false
	JunkCube.planet_radius = 0.0
	Glim.set_found()
	yard = Yard.new()
	add_child_autofree(yard)
	yard.patch = Node3D.new()
	yard.add_child(yard.patch)
	yard.patch.position = Vector3.UP * 1840.0
	var cam := Camera3D.new()
	yard.add_child(cam)
	cam.current = true
	cam.position = yard.patch.position + Vector3(1, 4, 8)
	yard.objectives = autofree(Mission.new())
	yard.objectives.spot = yard.patch.position + Vector3(2, 0, -5)
	# One block with one light piece in it.
	var field := HexField.new()
	field.hex_axial.append(Vector2i.ZERO)
	field.axial_to_id[Vector2i.ZERO] = 0
	field.hex_clean.append(0)
	field.hex_hub.append(0)
	field.hex_pieces.append(PackedInt32Array([0]))
	field.piece_pos.append(yard.patch.position + Vector3.RIGHT)
	field.piece_alive.append(1)
	field.piece_size.append(Pace.SIZE_SMALL)
	field.piece_vol.append(0.2)
	director = autofree(GlimDirector.new())
	director.world = yard
	director.guide = Talker.new()
	director.bot = GlimBot.new()
	yard.add_child(director.bot)
	director.bot.target = yard.patch
	director.bot.snap_to_target()
	director.scan = GlimScan.new()
	director.scan.field = field
	yard.add_child(director.scan)
	light = GuideLight.new()
	light.setup(director)


func after_each() -> void:
	Input.action_release("glim_scan")
	GameState.from_dict(_saved)
	Settings.hud_mode = _hud
	Settings.reduced_motion = _reduced
	JunkCube.planet_radius = _radius


func test_only_an_asked_scan_holds_junos_next_line() -> void:
	var heard: Array[String] = []
	director.guide_spoke.connect(func(line: String) -> void: heard.append(line))
	assert_eq(director.do_scan(false), 1)
	assert_true(director.scan.active())
	director._guide_tick(0.1)
	assert_eq(heard.size(), 1, "his own ping leaves him free to speak")
	assert_eq(director.do_scan(true), 1)
	director._guide_tick(0.1)
	assert_eq(heard.size(), 1, "a scan the player asked for comes first")


func test_only_an_asked_scan_puts_the_guide_light_out() -> void:
	light._process(0.1)
	light._process(0.3)
	assert_true(light.visible)
	assert_eq(director.do_scan(false), 1)
	light._process(0.02)
	assert_true(light.visible, "his own ping leaves the light on")
	assert_eq(director.do_scan(true), 1)
	light._process(0.02)
	assert_false(light.visible)


func test_only_an_asked_scan_holds_the_tip_about_metal() -> void:
	var pilot := Pilot.new()
	pilot.process_mode = Node.PROCESS_MODE_DISABLED
	yard.add_child(pilot)
	pilot.position = yard.patch.position
	yard.patch = pilot
	yard.objectives.metal = Economy.junk_ids.find("metal")
	director.scan.field.piece_type.append(yard.objectives.metal)
	assert_true(director.parts_scan_ready(yard.objectives))
	assert_eq(director.do_scan(false), 1)
	assert_true(director.scan.active())
	assert_true(director.parts_scan_ready(yard.objectives), "his own ping leaves the tip ready")
	assert_eq(director.do_scan(true), 1)
	director._process(director._cooldown)  # the wait runs out while the marks still stand
	assert_true(director.scan.active())
	assert_false(director.parts_scan_ready(yard.objectives), "the player is looking at a scan already")


func test_auto_scan_waits_for_a_film_and_for_the_map() -> void:
	Glim.st()["tiers"] = {"auto": 1}
	var every := Glim.value("auto", "every") + 0.1
	var film := Node.new()
	film.add_to_group(StoryScene.FILMS)
	yard.add_child(film)
	director._process(every)
	assert_false(director.scan.active(), "no ring through a film")
	film.free()
	yard.menu = true
	director._process(every)
	assert_false(director.scan.active(), "nor under the map")
	yard.menu = false
	director._process(every)
	assert_true(director.scan.active(), "and he goes on afterwards")


func _tap_scan() -> void:
	Input.action_press("glim_scan")
	director._input_poll(0.02)
	Input.action_release("glim_scan")
	director._input_poll(0.02)


func test_the_scan_key_waits_for_a_film_and_for_the_map() -> void:
	var film := Node.new()
	film.add_to_group(StoryScene.FILMS)
	yard.add_child(film)
	_tap_scan()
	assert_false(director.scan.active(), "no ring through a film")
	film.free()
	yard.menu = true
	_tap_scan()
	assert_false(director.scan.active(), "nor under the map")
	Input.action_press("glim_scan")
	director._input_poll(0.02)
	yard.menu = false
	director._input_poll(0.02)
	Input.action_release("glim_scan")
	director._input_poll(0.02)
	assert_false(director.scan.active(), "a press from under the map is spent")
	_tap_scan()
	assert_true(director.scan.active(), "the next one scans")


func test_auto_scan_and_the_scan_key_wait_for_a_flight_between_bases() -> void:
	Glim.st()["tiers"] = {"auto": 1}
	var every := Glim.value("auto", "every") + 0.1
	var hop := HubHop.new()
	add_child_autofree(hop)
	hop.flying = true
	assert_true(SaveManager.in_flight())
	director._process(every)
	assert_false(director.scan.active(), "no ring round the shuttle")
	_tap_scan()
	assert_false(director.scan.active(), "nor by the key")
	hop.flying = false
	_tap_scan()
	assert_true(director.scan.active(), "after the landing it scans")


func test_a_frame_without_the_scan_key_looks_nothing_up() -> void:
	director._input_poll(0.02)
	assert_eq(yard.looks, 0)
	_tap_scan()
	assert_gt(yard.looks, 0)
	assert_true(director.scan.active(), "press and release still scan")
