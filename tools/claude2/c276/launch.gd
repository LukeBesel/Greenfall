extends SceneTree
## [C276] Loads the game the normal way (main scene, DevHooks args) and hands the live SliceOrbit
## to a runner script once the world is built. Usage:
##   godot --headless --path . -s res://tools/claude2/c276/launch.gd -- --fresh --orbit --no-intro \
##       --time-scale=4 --c2-run=res://tools/claude2/c276/novice.gd [runner flags]
## The runner must have `static func run(so: SliceOrbit) -> void` and call tree.quit itself.

var _started := false
var _t := 0


func _initialize() -> void:
	change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _process(_d: float) -> bool:
	if _started:
		return false
	_t += 1
	if _t == 1:  # before the world: claim WalkOpening's hook so a Continue hands the new world over
		var dh0: Node = root.get_node("DevHooks")
		var path0 := str((dh0.get("args") as Dictionary).get("c2-run", "res://tools/claude2/c276/novice.gd"))
		var sc0: GDScript = load(path0)
		if sc0 == null or not sc0.can_instantiate():  # a broken runner must not hold a Godot slot
			print("[c276] FAIL: runner %s does not compile" % path0)
			quit(2)
			return false
		sc0.call("arm")
	if _t % 30 != 0:
		return false
	var so: Node = _find(root)
	if so == null or so.get("w") == null:
		return false
	_started = true
	var dh: Node = root.get_node("DevHooks")
	var path := str((dh.get("args") as Dictionary).get("c2-run", "res://tools/claude2/c276/novice.gd"))
	(load(path) as GDScript).call("run", so)
	return false


## Duck typed: a -s script cannot name the game's classes (they need the autoloads).
func _find(n: Node) -> Node:
	var sc: Script = n.get_script()
	if sc != null and sc.get_global_name() == &"SliceOrbit":
		return n
	for c: Node in n.get_children():
		var f: Node = _find(c)
		if f:
			return f
	return null
