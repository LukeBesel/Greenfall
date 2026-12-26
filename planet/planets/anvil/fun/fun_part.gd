class_name FunPart
extends Node3D
## One of Anvil's small surprises (anvil_fun.gd). Override what it needs. A base's things are made
## in on_arrive() and given to keep(): they go when Lumi leaves.

var fun: AnvilFun
var world: Node
var _kept: Array[Node] = []


## Lumi is at base i and everything there stands (also after a load).
func on_arrive(_i: int) -> void:
	pass


## He left base i. What was given to keep() is freed right after.
func on_leave(_i: int) -> void:
	pass


## Base i was woken just now, with Lumi beside it.
func on_woke(_i: int) -> void:
	pass


## The clean share of the base Lumi is at changed (0..1), and once on arriving.
func on_share(_i: int, _share: float) -> void:
	pass


## Every 0.4 s while play is free.
func tick(_dt: float) -> void:
	pass


## Whether something of this part is moving right now that Lumi should be let look at (AnvilFun.surprise_on).
func showing() -> bool:
	return false


## Whether base i stands complete. A wake or a new level builds it anew, over many frames.
func standing(i: int) -> bool:
	var base: SitePrefab = fun.purpose.sm.prefab(i)
	return base != null and base.is_built


## The director follows the current site on a poll. The yard can change before that poll.
func still_here(i: int) -> bool:
	return is_inside_tree() and not is_queued_for_deletion() and is_instance_valid(fun) and fun.site == i \
		and is_instance_valid(fun.purpose) and fun.purpose.site == i and is_instance_valid(fun.purpose.sm)


## A wake or an upgrade can rebuild the landmark during a search. Only leaving cancels it.
func wait_for_landmark(i: int) -> Dictionary:
	while still_here(i):
		var mark: Dictionary = fun.landmark(i)
		if not mark.is_empty():
			return mark
		await get_tree().process_frame
	return {}


## Dev: shows the part at the base Lumi is at, as a player would meet it, and returns what failed.
## snap.call("name") saves a picture of what Lumi sees (headless: does nothing). Await it.
func play_through(_i: int, _snap: Callable) -> Array[String]:
	return []


## Adds a node of this base and frees it when Lumi leaves.
func keep(node: Node3D, at: Transform3D) -> Node3D:
	add_child(node)
	node.global_transform = at
	_kept.append(node)
	return node


func drop_kept() -> void:
	for node: Node in _kept:
		if is_instance_valid(node):
			node.queue_free()
	_kept.clear()


## Registers E on a node (prompt: text or Callable, without the key: "ring the bell"). low: a bale,
## a build spot or anything of the job in reach goes first.
func on_use(node: Node3D, reach_m: float, prompt: Variant, use: Callable, enabled: Callable = Callable(), low: bool = true) -> Dictionary:
	var things: Interactables = world.get("interactables") as Interactables
	var line: Callable = func() -> String:
		return "E   " + str((prompt as Callable).call() if prompt is Callable else prompt)
	var entry: Dictionary = things.register(node, reach_m, line, use, enabled)
	entry["low"] = low
	return entry
