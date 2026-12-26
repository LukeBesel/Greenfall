class_name SceneCue
extends RefCounted
## A sound, floating caption or spoken line belongs to the place that scheduled it.
## A SceneTreeTimer survives a scene switch. The loader can also leave the old
## scene in the tree, disabled, after the next planet's flags have been loaded.
## Use this only for presentation. Rewards and saved events need their own receipts.


static func after(owner: Node, seconds: float, cue: Callable) -> void:
	if not owner.is_inside_tree():
		return
	var timer := owner.get_tree().create_timer(seconds, false)
	timer.timeout.connect(_deliver.bind(weakref(owner), cue))


static func _deliver(watch: WeakRef, cue: Callable) -> void:
	var owner := watch.get_ref() as Node
	if owner == null or not owner.is_inside_tree() or owner.is_queued_for_deletion():
		return
	if owner.can_process() and cue.is_valid():
		cue.call()
