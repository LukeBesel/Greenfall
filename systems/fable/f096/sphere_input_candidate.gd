extends SphereInput
## F096 candidate, not live: SphereInput with two more moments that count as "the keys were away".
## The pause menu only pauses the tree and a hold on Lumi (cine_hold) does not disable the input,
## so a toggled scoop survives both, and a tap made during a hold flips the toggle unseen. This
## drops what is held in memory when either begins and when it ends. Keys really held stay held.
## The proposed change to planet/sphere/sphere_input.gd is the body of _sync() below.

var _was_away: bool = false


func _sync() -> void:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	var away: bool = (tree != null and tree.paused) or (is_instance_valid(body) and body.get("cine_hold") == true)
	if away != _was_away:
		_was_away = away
		_drop_latched()
	super()
