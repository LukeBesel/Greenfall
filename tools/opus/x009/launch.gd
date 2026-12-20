extends SceneTree
## [X009] Starts the game as `--fresh --orbit --no-intro --autoplay` does, then swaps the shipped
## AutoplayBot for tools/opus/x009/bellford_bot.gd (the shipped bot plus Bellford's bridge and east
## bank, by input only). Re-installs it if the scene is rebuilt. The bot prints [x009-min] lines
## every game minute. Untyped on purpose: a -s script compiles before the autoloads exist.
##   XDG_...=... godot --headless --path . -s res://tools/opus/x009/launch.gd -- --fresh --orbit --no-intro \
##       --autoplay --time-scale=8 --save-dir=x009 --quit-after=WALL_S

const BOT := "res://tools/opus/x009/bellford_bot.gd"


func _initialize() -> void:
	change_scene_to_file.call_deferred(str(ProjectSettings.get_setting("application/run/main_scene")))


func _process(_d: float) -> bool:
	var sc = current_scene
	if sc == null or sc.get("patch") == null:
		return false
	var bot = sc.get("bot")
	if bot == null or bot.get_script() == null or str(bot.get_script().resource_path) == BOT:
		return false
	if not bot.has_method("write_report"):
		return false
	bot.call("_unhook")
	var cb := Callable(bot, "write_report")
	if sc.tree_exiting.is_connected(cb):
		sc.tree_exiting.disconnect(cb)
	var nb = load(BOT).new(sc)
	nb.set("world_space", true)
	sc.get("patch").set("input", nb)
	sc.set("bot", nb)
	print("[x009] bot installed")
	return false
