extends SceneTree
## O052: entry for split_bench.gd. Loads it after the first frame so the project's autoloads
## (DevHooks, Economy, GameState ...) exist when its production dependencies compile.

func _initialize() -> void:
	process_frame.connect(_go, CONNECT_ONE_SHOT)


func _go() -> void:
	var b: RefCounted = load("res://tools/opus/o052/split_bench.gd").new()
	b.main(root)
	quit(0)
