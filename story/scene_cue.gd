class_name SceneCue
extends RefCounted
## A sound, floating caption or spoken line belongs to the place that scheduled it.
## A SceneTreeTimer survives a scene switch. The loader can also leave the old
## scene in the tree, disabled, after the next planet's flags have been loaded.
## Use this only for presentation. Rewards and saved events need their own receipts.


static func after(owner: Node, seconds: float, cue: Callable, world: Node = null) -> void:
	var watch: WeakRef = weakref(owner)
	# The incoming slice is disabled too, sometimes for longer than the delay.
	# Its built signal fires just after it starts processing (scenes/slice.gd).
	if world and world.has_signal(&"built") and world.get("building") == true:
		# Bound arguments do not distinguish two connections to the same method.
		world.connect(&"built", func() -> void: _start(watch, seconds, cue), CONNECT_ONE_SHOT)
	else:
		_start(watch, seconds, cue)


static func _start(watch: WeakRef, seconds: float, cue: Callable) -> void:
	var owner := watch.get_ref() as Node
	if owner == null or not owner.is_inside_tree():
		return
	var timer := owner.get_tree().create_timer(seconds, false)
	timer.timeout.connect(_deliver.bind(watch, cue))


static func _deliver(watch: WeakRef, cue: Callable) -> void:
	var owner := watch.get_ref() as Node
	if owner == null or not owner.is_inside_tree() or owner.is_queued_for_deletion():
		return
	if owner.can_process() and cue.is_valid():
		cue.call()
