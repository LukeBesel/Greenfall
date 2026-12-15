extends SceneTree
## [claude Q01] The unstaged first hour, timed. Issue #98 Q01; findings in docs/qa/claude/q01.md.
## Starts the game as usual and adds tools/claude/q01_watch.gd under the root: it times the first
## pickup, bale, sale, upgrade, robot and crew sale, samples what the workbench offers, and writes
## a JSON report. The play itself is the autoplay bot (tools/autoplay.gd), unchanged.
## Run (headless, about 25-40 min wall clock at --time-scale=4 for 60 game minutes):
##   godot --headless --path . -s res://tools/claude/q01_probe.gd -- --fresh --orbit --autoplay \
##     --time-scale=4 --clarity-log --game-minutes=60 --quit-after=1000 --q01-out=docs/qa/claude/q01_logs/run1.json

func _initialize() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	_go.call_deferred()


func _go() -> void:
	var w: Node = (load("res://tools/claude/q01_watch.gd") as GDScript).new()
	w.name = "Q01Watch"
	root.add_child(w)
