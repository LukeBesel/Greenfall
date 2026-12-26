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
	if core != null and core.get("_busy") == true:
		return true
	var seed_scene: Variant = w.get("first_seed")
	if seed_scene is FirstSeed and bool((seed_scene as FirstSeed).get("_active")):
		return true
	var eggs: Variant = w.get("eggs")  # the last broadcast on the old set, and WREN's telescope
	return is_instance_valid(eggs) and (is_instance_valid(eggs.get("_tv")) or is_instance_valid(eggs.get("_peek")))


## Lumi stands still from now on. Without his controls he only brakes, and from the boost or the sled he slides 8 to
## 100 m out of a shot that looks at the spot where he was.
static func stand_still(w: Node) -> void:
	var patch: Variant = w.get("patch") if is_instance_valid(w) else null
	var motor: Variant = patch.get("sphere_motor") if is_instance_valid(patch) else null
	if motor is SphereMotor:
		(motor as SphereMotor).hv = Vector3.ZERO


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


## Juno's pages are up. The goals and the robots page don't pause: a film that began under them lay behind the
## tabs, and the page's end and the film's end each gave the picture and the controls back under the other.
static func juno_open(w: Node) -> bool:
	var hub: JunoHub = JunoHub.of(w) if is_instance_valid(w) and w.is_inside_tree() else null
	return hub != null and hub.is_open


## A menu, the map, one of Juno's pages or a film is up.
static func taken(w: Node) -> bool:
	return screen_over(w) or juno_open(w) or busy(w)


## `await StoryScene.screen_free(self, world)` before a page that opens a while after the press, not on it.
## The map or the pause menu may have come up meanwhile: the page lay on top, and putting it away let the
## game run on under the menu.
static func screen_free(n: Node, w: Node) -> void:
	while n.is_inside_tree() and taken(w):
		await frame(n)


## A press the world must not see behind a picture. Some come as actions.
static func is_press(event: InputEvent) -> bool:
	return (event is InputEventKey or event is InputEventMouseButton or event is InputEventJoypadButton or event is InputEventAction) and event.is_pressed()


## Keeps presses from the world, but not a controller's Start: the pause menu opens over the picture.
static func swallow(vp: Viewport, event: InputEvent) -> void:
	if is_press(event) and not (Settings.just_pressed(event, "pause") and not Settings.just_pressed(event, "ui_cancel")):
		vp.set_input_as_handled()


## `await StoryScene.frame(self)`: the next drawn frame, `await StoryScene.wait(self, s)`: s seconds.
## Both end with the node. When the world is left in the middle of a scene, a wait on the tree's own
## frame or timer wakes a script that has no tree any more, or is gone.
const FRAME: StringName = &"story_frame"


static func frame(n: Node) -> Signal:
	if not n.has_meta(FRAME):
		n.add_user_signal(FRAME)
		n.set_meta(FRAME, n.emit_signal.bind(FRAME))
	var wake: Callable = n.get_meta(FRAME)
	var each: Signal = n.get_tree().process_frame
	if not each.is_connected(wake):
		each.connect(wake)
		n.tree_exiting.connect(each.disconnect.bind(wake), CONNECT_ONE_SHOT)
	return Signal(n, FRAME)


## `paused_too`: runs on behind the pause menu, as the tree's own timers do.
static func wait(n: Node, s: float, paused_too: bool = true) -> Signal:
	var tw: Tween = n.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS if paused_too else Tween.TWEEN_PAUSE_STOP)
	tw.tween_interval(s)
	return tw.finished
