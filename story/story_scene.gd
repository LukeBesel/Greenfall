class_name StoryScene
extends RefCounted
## The one question every film, memory, vision and story beat asks before it starts: does another
## story picture own the screen now? And the one way they take Lumi's controls and the camera.
## Each beat used to keep its own list of the others, and an old TV's vision was on none of them:
## the ending began behind it, and Esc on the vision skipped the ending unseen.

## A Cine is in this group from begin() until it is freed (story/cine.gd).
const FILMS: StringName = &"story_film"


static func busy(w: Node) -> bool:
	if VisionPlayer.playing() or VerdanceEnding.playing or BloomFinale.playing or CradleAnswers.playing or Homecoming.playing:
		return true
	if not is_instance_valid(w):
		return false
	if w.is_inside_tree():
		for n: Node in w.get_tree().get_nodes_in_group(FILMS):
			if not n.is_queued_for_deletion():
				return true
	var film: Variant = w.get("intro")
	if film is Intro and (film as Intro).busy():
		return true
	var core: Node = w.get_node_or_null("CoreCharge")
	if core == null and w.get("core_charge") is Node:
		core = w.get("core_charge")
	if core != null and bool(core.get("_busy")):
		return true
	var seed_scene: Variant = w.get("first_seed")
	if seed_scene is FirstSeed and bool((seed_scene as FirstSeed).get("_active")):
		return true
	var eggs: Variant = w.get("eggs")  # the last broadcast on the old set, and WREN's telescope
	return is_instance_valid(eggs) and (is_instance_valid(eggs.get("_tv")) or is_instance_valid(eggs.get("_peek")))


## A screen is up that leaves the game running: the map, the rocket's list, or one of Juno's pages (the
## goals, the robots from above). No picture starts over it: it kept its keys and tabs in the middle
## of the film, and closing it gave Lumi's controls back there.
static func screen_up(w: Node) -> bool:
	if not is_instance_valid(w):
		return false
	var orbit: Variant = w.get("orbit")
	if orbit is SliceOrbit and (orbit as SliceOrbit).overlay_open():
		return true
	var juno := JunoHub.of(w)
	return juno != null and juno.is_open


## Lumi's controls and the camera, together. On the round world the camera is the orbit's: scenes
## that only looked for `world.cam` (the flat game's, null here) left it turning behind the picture.
static func set_input(w: Node, on: bool) -> void:
	if not is_instance_valid(w):
		return
	var patch: Variant = w.get("patch")
	if is_instance_valid(patch) and patch.get("input") is PlayerInput:
		(patch.get("input") as PlayerInput).enabled = on
	var cam: Variant = w.get("cam")
	if is_instance_valid(cam):
		cam.set("input_enabled", on)
	var orbit: Variant = w.get("orbit")
	if is_instance_valid(orbit) and (orbit as Object).has_method("set_input"):
		(orbit as Object).call("set_input", on)


## A screen opened from the pause menu over a picture (the Codex does not stop the game): the presses
## are that screen's, and the picture waits.
static func screen_over(w: Node) -> bool:
	var so: Variant = w.get("orbit") if is_instance_valid(w) else null
	return is_instance_valid(so) and (so as Object).has_method("any_screen_open") and bool((so as Object).call("any_screen_open"))


## A press the world must not see behind a picture. Some come as actions.
static func is_press(event: InputEvent) -> bool:
	return (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventAction) and event.is_pressed()


## Keeps presses from the world, but not a controller's Start: the pause menu opens over the picture.
static func swallow(vp: Viewport, event: InputEvent) -> void:
	if is_press(event) and not (event.is_action_pressed("pause") and not event.is_action_pressed("ui_cancel")):
		vp.set_input_as_handled()
