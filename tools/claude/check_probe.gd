extends SceneTree
## CHECK-verdance-* (issue #98): one Verdance base in one state (sleeping / live / restored /
## reloaded), traced headless: the bin, every build spot's E point, the landmark console, the rocket
## pad and its approach, and a Scoopie + Haul Bug lane. This file only boots the game and hands over
## to check_steps.gd (a -s script cannot name autoloads; the steps script is loaded once they exist).
## Run (headless), e.g. Garden Row restored, saved, then Continued:
##   godot --headless --path . -s res://tools/claude/check_probe.gd -- --fresh --orbit --no-intro --hop-skip \
##     --save-dir=chk_gr --chk-site=9 --chk-state=restored --chk-save
##   godot --headless --path . -s res://tools/claude/check_probe.gd -- --orbit --no-intro --hop-skip \
##     --save-dir=chk_gr --chk-site=9 --chk-state=reloaded
## Lines: [chk] ...; exit 0 when the trace ran (faults are listed, not the exit code), 2 when it could not.


func _initialize() -> void:
	change_scene_to_file(str(ProjectSettings.get_setting("application/run/main_scene")))
	_go.call_deferred()


var steps: RefCounted  # held here: a RefCounted dropped mid-await ends its coroutine


func _go() -> void:
	steps = (load("res://tools/claude/check_steps.gd") as GDScript).new()
	steps.call("run", self)
